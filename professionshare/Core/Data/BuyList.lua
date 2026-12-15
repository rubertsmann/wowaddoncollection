local addonName, addon = ...

-- Buy list from crafting orders and recipes: the reagents the chosen orders need (catalog reagents x reagent count x order
-- quantity, summed per item), optionally minus what the player already owns, as Auctionator search terms.
-- Pure: item names and owned counts come in through `options`; Core/Game/Auctionator.lua hands the list to Auctionator.

---@class BuyListItem
---@field itemID integer
---@field name string search name (separators removed)
---@field need integer total the orders need
---@field owned integer what the player holds (0 in full mode)
---@field buy integer what goes on the list

---@class BuyListResult
---@field items BuyListItem[] sorted by name
---@field missingRecipes string[] ids of chosen orders whose recipe has no reagent data
---@field unnamed integer[] item ids left out because no name is known yet
---@field orderCount integer chosen orders that still exist
---@field recipeCount integer valid recipe entries
---@field missingRecipeEntries integer[] recipe ids of entries without a crafted item ("item") or reagents ("mats")

---@class BuyListRecipeEntry
---@field r integer recipe id
---@field q integer crafts (1-99)
---@field m "item"|"mats" buy the crafted item, or the reagents to craft it

---@class BuyListOptions
---@field subtract? boolean buy only need - owned
---@field owned fun(itemID: integer): integer
---@field itemName fun(itemID: integer): string|nil

local BuyList = {}
addon.BuyList = BuyList

BuyList.MAXIMUM_RECIPE_QUANTITY = 99
local RECIPE_MODES = { item = true, mats = true }
local MAXIMUM_ID = 2 ^ 31 - 1

---@param entry any
---@return boolean
local function validRecipeEntry(entry)
    return type(entry) == "table" and RECIPE_MODES[entry.m] == true
        and addon.Utility.SafeInteger(entry.r, 1, MAXIMUM_ID) ~= nil
        and addon.Utility.SafeInteger(entry.q, 1, BuyList.MAXIMUM_RECIPE_QUANTITY) ~= nil
end

-- Auctionator splits search terms at ";", lists at "^" and marks exact searches with quotes; none of them may appear
-- inside a name.
---@param text any
---@return string|nil
local function searchName(text)
    if type(text) ~= "string" then return nil end
    local cleaned = addon.Utility.StripControlCharacters(text):gsub('[;%^"]', ""):match("^%s*(.-)%s*$")
    if cleaned == "" then return nil end
    return cleaned
end

---@param store table
---@param orderBoard OrderBoard
---@param orderIDs string[]
---@param options BuyListOptions
---@param recipeEntries? BuyListRecipeEntry[] recipes added from the Recipes tab (invalid entries are skipped)
---@return BuyListResult
function BuyList.Build(store, orderBoard, orderIDs, options, recipeEntries)
    local needByItem, scannedNames, itemOrder = {}, {}, {}
    local result = { items = {}, missingRecipes = {}, unnamed = {}, orderCount = 0, recipeCount = 0, missingRecipeEntries = {} }
    local function addNeed(itemID, count, scannedName)
        if not needByItem[itemID] then itemOrder[#itemOrder + 1] = itemID end
        needByItem[itemID] = (needByItem[itemID] or 0) + count
        scannedNames[itemID] = scannedNames[itemID] or scannedName
    end
    for _, orderID in ipairs(orderIDs) do
        local order = orderBoard:Get(orderID)
        if order then
            result.orderCount = result.orderCount + 1
            local catalogEntry = store.GetRecipe(order.recipeID)
            local reagents = catalogEntry and catalogEntry.reagents
            if not reagents or #reagents == 0 then
                result.missingRecipes[#result.missingRecipes + 1] = orderID
            else
                for _, reagent in ipairs(reagents) do addNeed(reagent.itemID, reagent.count * order.qty, reagent.name) end
            end
        end
    end
    for _, entry in ipairs(recipeEntries or {}) do
        if validRecipeEntry(entry) then
            result.recipeCount = result.recipeCount + 1
            local catalogEntry = store.GetRecipe(entry.r)
            local produces = catalogEntry and addon.Utility.SafeInteger(catalogEntry.produces, 1, MAXIMUM_ID)
            local reagents = catalogEntry and catalogEntry.reagents
            if entry.m == "item" and produces then
                addNeed(produces, entry.q, nil)
            elseif entry.m == "mats" and type(reagents) == "table" and #reagents > 0 then
                for _, reagent in ipairs(reagents) do addNeed(reagent.itemID, reagent.count * entry.q, reagent.name) end
            else
                result.missingRecipeEntries[#result.missingRecipeEntries + 1] = entry.r
            end
        end
    end
    for _, itemID in ipairs(itemOrder) do
        local need = needByItem[itemID]
        local owned = options.subtract and math.max(0, tonumber(options.owned(itemID)) or 0) or 0
        local buy = math.max(0, need - owned)
        if buy > 0 then
            local name = searchName(options.itemName(itemID)) or searchName(scannedNames[itemID])
            if name then
                result.items[#result.items + 1] = { itemID = itemID, name = name, need = need, owned = owned, buy = buy }
            else
                result.unnamed[#result.unnamed + 1] = itemID
            end
        end
    end
    table.sort(result.items, function(left, right)
        if left.name ~= right.name then return left.name < right.name end
        return left.itemID < right.itemID
    end)
    return result
end

-- An exact Auctionator search term with a quantity (the field layout of Auctionator.Search.ReconstituteAdvancedSearch:
-- query, category, item level min/max, level min/max, crafted level min/max, price min/max, quality, tier, expansion,
-- quantity).
---@param name string already cleaned by SearchName
---@param quantity integer
---@return string
function BuyList.SearchTerm(name, quantity)
    return table.concat({ '"' .. name .. '"', "", "", "", "", "", "", "", "", "", "", "#", "", tostring(quantity) }, ";")
end

-- The collected buy list: order ids gathered until the next auction house visit (db.ui.buyListOrders[character]).
---@param collection string[]
---@param orderID string
---@return boolean added false when it was already collected
function BuyList.CollectionAdd(collection, orderID)
    for _, collectedID in ipairs(collection) do if collectedID == orderID then return false end end
    collection[#collection + 1] = orderID
    return true
end

-- drops collected orders that are gone from the board; returns how many were dropped
---@param collection string[]
---@param orderBoard OrderBoard
---@return integer droppedCount
function BuyList.CollectionPrune(collection, orderBoard)
    local droppedCount = 0
    for index = #collection, 1, -1 do
        if type(collection[index]) ~= "string" or not orderBoard:Get(collection[index]) then
            table.remove(collection, index)
            droppedCount = droppedCount + 1
        end
    end
    return droppedCount
end

-- Adds a recipe to the collected buy list; the same recipe in the same mode adds up its quantity (capped).
---@param entries BuyListRecipeEntry[]
---@param recipeID integer
---@param mode "item"|"mats"
---@param quantity integer
---@return BuyListRecipeEntry|nil entry nil when the input is invalid
function BuyList.RecipeEntryAdd(entries, recipeID, mode, quantity)
    if not validRecipeEntry({ r = recipeID, q = quantity, m = mode }) then return nil end
    for _, entry in ipairs(entries) do
        if type(entry) == "table" and entry.r == recipeID and entry.m == mode and validRecipeEntry(entry) then
            entry.q = math.min(BuyList.MAXIMUM_RECIPE_QUANTITY, entry.q + quantity)
            return entry
        end
    end
    local entry = { r = recipeID, q = quantity, m = mode }
    entries[#entries + 1] = entry
    return entry
end

-- drops malformed entries and recipes gone from the catalog; returns how many were dropped
---@param entries any[]
---@param store table
---@return integer droppedCount
function BuyList.RecipeEntryPrune(entries, store)
    local droppedCount = 0
    for index = #entries, 1, -1 do
        local entry = entries[index]
        if not validRecipeEntry(entry) or not store.GetRecipe(entry.r) then
            table.remove(entries, index)
            droppedCount = droppedCount + 1
        end
    end
    return droppedCount
end

-- Auctionator's Shopping -> Import format: "List name^term^term" (one list per line).
---@param listName string
---@param searchTerms string[]
---@return string
function BuyList.ImportText(listName, searchTerms)
    local cleanName = tostring(listName):gsub("[%^\r\n]", "")
    if #searchTerms == 0 then return cleanName end
    return cleanName .. "^" .. table.concat(searchTerms, "^")
end
