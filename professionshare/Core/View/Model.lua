local addonName, addon = ...

-- Pure view-models for the UI (unit-testable without frames).
-- Everything a player reads is resolved HERE for the viewer's language (Names), never taken from the sender's text,
-- and compared through Utility.SearchKey so case and accents do not matter.
-- Names can come from another player's snapshot: escape "|" so they can never inject colour/texture/hyperlink codes into a
-- FontString. Every peer-originated string leaves this module through `escape`.
---@class ModelModule
local Model = {}
addon.Model = Model

local escape = addon.Utility.Escape

---@param texts string[]
---@return string[]
local function escapeAll(texts)
    local escapedTexts = {}
    for index, text in ipairs(texts) do escapedTexts[index] = escape(text) end
    return escapedTexts
end

-- A recipe's details in the catalog's shape: the catalog (recipes a member knows), else this client's recipe index (every
-- recipe the client knows: a recipe nobody in the guild has learned yet).
---@param store StoreModule
---@param recipeID integer
---@return CatalogEntry|nil
local function recipeDetails(store, recipeID)
    local catalogEntry = store.GetRecipe(recipeID)
    if catalogEntry then return catalogEntry end
    return addon.RecipeIndex and addon.RecipeIndex.AsCatalogEntry(recipeID) or nil
end
Model.RecipeDetails = recipeDetails

---@param store StoreModule
---@param recipeID integer
---@return string escaped
local function recipeName(store, recipeID)
    return escape(addon.Names.Recipe(recipeID, recipeDetails(store, recipeID)))
end
Model.RecipeName = recipeName

-- An order's recipe name: the catalog when the viewer has the recipe, else the snapshot the requester sent (2.2), and
-- only then a spell lookup by recipe id (unreliable on Forever: recipe ids are not spell ids).
---@param store StoreModule
---@param order Order
---@return string escaped
function Model.OrderRecipeName(store, order)
    if store.GetRecipe(order.recipeID) or not order.name then return recipeName(store, order.recipeID) end
    return escape(order.name)
end

---@param text string|nil
---@return string
local function sortKey(text) return addon.Utility.SearchKey(text or "") end

-- The words of a search text, each folded like Utility.SearchKey (case and accents do not matter). Shared by every list
-- with a free-text search: a row matches when EVERY word appears somewhere in its texts (Model.MatchesWords).
---@param text string|nil
---@return string[]
function Model.SearchWords(text)
    local searchWords = {}
    for searchWord in sortKey(text):gmatch("%S+") do searchWords[#searchWords + 1] = searchWord end
    return searchWords
end

-- Whether every search word appears in at least one of the texts (non-strings are skipped). No words match everything.
---@param searchWords string[]
---@param texts any[]
---@return boolean
function Model.MatchesWords(searchWords, texts)
    if #searchWords == 0 then return true end
    local searchKeys = {}
    for _, text in ipairs(texts) do
        if type(text) == "string" then searchKeys[#searchKeys + 1] = sortKey(text) end
    end
    local haystack = table.concat(searchKeys, "\n")
    for _, searchWord in ipairs(searchWords) do
        if not haystack:find(searchWord, 1, true) then return false end
    end
    return true
end

---@param left { name: string, key: any }
---@param right { name: string, key: any }
---@return boolean
local function byNameThenKey(left, right)
    local leftName, rightName = sortKey(left.name), sortKey(right.name)
    if leftName ~= rightName then return leftName < rightName end
    return tostring(left.key) < tostring(right.key)
end

-- The part of a filter set that names something still present; nil when nothing of it is (then the filter is off, so a
-- choice of a pruned member or a dropped profession never hides every row).
---@param wanted table|nil
---@param present table
---@return table|nil
local function liveFilter(wanted, present)
    if type(wanted) ~= "table" then return nil end
    local live
    for key in pairs(wanted) do
        if present[key] then live = live or {}; live[key] = true end
    end
    return live
end

---@class ProfessionChoice
---@field key integer|string canonical profession key
---@field name string escaped display name

-- Unique professions (that hold at least one recipe) across all cached characters, sorted by name.
-- 0.1.0 peers send name keys without an id; Names.ProfessionKey merges them with id-based entries ("Cooking" == "Kochkunst").
---@param store StoreModule
---@return ProfessionChoice[]
function Model.Professions(store)
    local seenKeys, professionChoices = {}, {}
    for _, characterRecord in pairs(store.db.chars) do
        for professionKey, profession in pairs(characterRecord.professions or {}) do
            if next(profession.recipes or {}) then
                local canonicalKey = addon.Names.ProfessionKey(professionKey, profession)
                if not seenKeys[canonicalKey] then
                    seenKeys[canonicalKey] = true
                    professionChoices[#professionChoices + 1] = { key = canonicalKey, name = escape(addon.Names.Profession(canonicalKey, profession)) }
                end
            end
        end
    end
    table.sort(professionChoices, byNameThenKey)
    return professionChoices
end

-- The part of a profession selection (set of canonical keys) that is still in the menu; nil when none of it is, so a
-- ticked profession whose last crafter left drops out instead of leaving an empty list.
---@param selection table<integer|string, boolean>|nil
---@param choices ProfessionChoice[] Model.Professions
---@return table<integer|string, boolean>|nil
function Model.LiveProfessions(selection, choices)
    local present = {}
    for _, choice in ipairs(choices) do present[choice.key] = true end
    return liveFilter(selection, present)
end

-- The profession filter button's text: "All professions", the one ticked profession's name, or "Professions (n)".
---@param selection table<integer|string, boolean>|nil live selection (Model.LiveProfessions)
---@param choices ProfessionChoice[]
---@return string
function Model.ProfessionFilterLabel(selection, choices)
    local count = addon.Utility.Count(selection or {})
    if count == 0 then return addon.Text["All professions"] end
    if count == 1 then
        for _, choice in ipairs(choices) do
            if selection[choice.key] then return choice.name end
        end
    end
    return addon.Locale.Format(addon.Text["Professions ({n})"], { n = count })
end

---@class OwnProfessionRow
---@field key integer|string
---@field id integer|nil skill line id
---@field spellName string the profession name as this client's spellbook spells it
---@field spells string[]
---@field icon any
---@field rank integer
---@field max integer
---@field name string display name
---@field count integer recipes already stored for it (0 = not scanned yet)

-- The player's own professions for the scan buttons (scanning needs the profession window to be opened by a real
-- click, see UI/Window.lua). Old name-keyed records are matched through Names.ProfessionKey.
---@param store StoreModule
---@param myName string|nil
---@param liveProfessions PlayerProfession[]|nil Api.GetPlayerProfessions()
---@return OwnProfessionRow[]
function Model.OwnProfessions(store, myName, liveProfessions)
    local myRecord = store.GetCharacter(myName or "")
    local recipeCountByKey = {}
    for professionKey, profession in pairs(myRecord and myRecord.professions or {}) do
        local canonicalKey = addon.Names.ProfessionKey(professionKey, profession)
        recipeCountByKey[canonicalKey] = (recipeCountByKey[canonicalKey] or 0) + addon.Utility.Count(profession.recipes or {})
    end
    local professionRows = {}
    for _, liveProfession in ipairs(liveProfessions or {}) do
        local canonicalKey = addon.Names.ProfessionKey(liveProfession.name, { id = liveProfession.id, name = liveProfession.name })
        professionRows[#professionRows + 1] = { key = canonicalKey, id = liveProfession.id, spellName = liveProfession.name,
            spells = liveProfession.spells, icon = liveProfession.icon, rank = liveProfession.rank, max = liveProfession.max,
            name = addon.Names.Profession(canonicalKey, { id = liveProfession.id, name = liveProfession.name, loc = addon.Locale.clientCode }),
            count = recipeCountByKey[canonicalKey] or 0 }
    end
    table.sort(professionRows, byNameThenKey)
    return professionRows
end

-- True while the player has professions but none of them has any stored recipe: the UI then shows a "<- CLICK HERE"
-- hint next to the profession buttons. It disappears as soon as one profession has been read.
---@param professionRows OwnProfessionRow[]
---@return boolean
function Model.NeedsScanHint(professionRows)
    if #professionRows == 0 then return false end
    for _, professionRow in ipairs(professionRows) do
        if professionRow.count > 0 then return false end
    end
    return true
end

-- Macro text of a profession button whose window spell is not known: "/cast <profession name>" (the client resolves the
-- name to its window spell). One line only: casting a second spell of the profession can toggle the window closed
-- again. Empty when the name is missing or has a line break (it comes from our own client, but is never trusted).
---@param professionRow { spellName: string|nil }
---@return string
function Model.CastMacro(professionRow)
    local spellName = professionRow.spellName
    if type(spellName) ~= "string" or spellName == "" or spellName:find("[\r\n]") then return "" end
    return "/cast " .. spellName
end

-- What a profession button does: cast the window spell by id (ProfessionSpells), or "/cast <name>" when it is not known.
---@param professionRow { id: integer|nil, spellName: string|nil }
---@return { type: "spell"|"macro", spell: integer|nil, macrotext: string|nil, source: string }
function Model.OpenAction(professionRow)
    local spellID = addon.ProfessionSpells.WindowSpellID(professionRow.id)
    if spellID then return { type = "spell", spell = spellID, source = "static" } end
    return { type = "macro", macrotext = Model.CastMacro(professionRow), source = "name" }
end

-- One line for the log: what the button casts.
---@param openAction { type: string, spell: integer|nil, macrotext: string|nil, source: string }
---@return string
function Model.DescribeOpenAction(openAction)
    if openAction.type == "spell" then return ("spell %d (%s)"):format(openAction.spell, openAction.source) end
    return "macro " .. (tostring(openAction.macrotext):gsub("\n", " / "))
end

------------------------------------------------------------------ item categories + free-text search
-- A recipe's category comes from the item it makes (catalog `produces`) and the CLIENT's item data (class, subclass,
-- equip slot); nothing about it is sent or stored. Recipes without an item (enchants, old catalog entries) are "none".
Model.CATEGORY_NONE = "none"
---@type table<string, string>
local EQUIP_SLOT_ALIAS = { INVTYPE_ROBE = "INVTYPE_CHEST" }
---@type table<string, integer>
local EQUIP_SLOT_ORDER = {}
for position, equipSlot in ipairs({ "INVTYPE_HEAD", "INVTYPE_NECK", "INVTYPE_SHOULDER", "INVTYPE_CLOAK", "INVTYPE_CHEST",
    "INVTYPE_BODY", "INVTYPE_TABARD", "INVTYPE_WRIST", "INVTYPE_HAND", "INVTYPE_WAIST", "INVTYPE_LEGS", "INVTYPE_FEET",
    "INVTYPE_FINGER", "INVTYPE_TRINKET", "INVTYPE_SHIELD", "INVTYPE_HOLDABLE" }) do EQUIP_SLOT_ORDER[equipSlot] = position end
-- group order: armor, weapons, consumables, containers, quivers, projectiles, trade goods, then by class id, "none" last
---@type table<integer, integer>
local GROUP_ORDER = { [4] = 1, [2] = 2, [0] = 3, [1] = 4, [11] = 5, [6] = 6, [7] = 7 }
local ARMOR_CLASS_ID = 4

-- client item data -> category key and group id (-1 = no item)
---@param classID any
---@param subclassID any
---@param equipLocation any
---@return string categoryKey
---@return integer groupID
function Model.CategoryKey(classID, subclassID, equipLocation)
    if type(classID) ~= "number" then return Model.CATEGORY_NONE, -1 end
    if classID == ARMOR_CLASS_ID and type(equipLocation) == "string" and equipLocation:find("^INVTYPE_")
        and equipLocation ~= "INVTYPE_NON_EQUIP_IGNORE" then
        return "slot:" .. (EQUIP_SLOT_ALIAS[equipLocation] or equipLocation), ARMOR_CLASS_ID
    end
    return ("class:%d:%d"):format(classID, tonumber(subclassID) or 0), classID
end

---@param groupID integer
---@return integer
local function groupRank(groupID)
    if groupID == -1 then return 100000 end
    return GROUP_ORDER[groupID] or (100 + groupID)
end

---@param store StoreModule
---@param recipeID integer
---@param itemClassFunction? fun(itemID: integer): any, any, any
---@return string categoryKey
---@return integer groupID
local function recipeCategory(store, recipeID, itemClassFunction)
    local catalogEntry = recipeDetails(store, recipeID)
    local producedItemID = catalogEntry and catalogEntry.produces
    if not producedItemID or not itemClassFunction then return Model.CATEGORY_NONE, -1 end
    local ok, classID, subclassID, equipLocation = pcall(itemClassFunction, producedItemID)
    if not ok then
        addon.Log.Warning("model.category", "reading an item's class failed", { itemID = producedItemID, error = tostring(classID) })
        return Model.CATEGORY_NONE, -1
    end
    return Model.CategoryKey(classID, subclassID, equipLocation)
end

-- Searchable text from tooltip lines (viewer's client, never a peer): drops the first line (the item name, searched
-- anyway) and every UI escape sequence, keeps at most maximumBytes (cut on a UTF-8 character boundary).
---@param tooltipLines any
---@param maximumBytes? integer
---@return string
function Model.TooltipSearchText(tooltipLines, maximumBytes)
    local cleanLines = {}
    for lineIndex, tooltipLine in ipairs(type(tooltipLines) == "table" and tooltipLines or {}) do
        if lineIndex > 1 and type(tooltipLine) == "string" then
            tooltipLine = tooltipLine:gsub("|4([^:;|]*):[^;|]*;", "%1")     -- plural "|4Sek.:Sek.;" -> "Sek."
                :gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:|]*:", ""):gsub("|r", "")
                :gsub("|A.-|a", ""):gsub("|T.-|t", ""):gsub("|H.-|h(.-)|h", "%1")
                :gsub("|", ""):gsub("%s+", " ")
            tooltipLine = tooltipLine:match("^%s*(.-)%s*$")
            if tooltipLine ~= "" then cleanLines[#cleanLines + 1] = tooltipLine end
        end
    end
    local searchText = table.concat(cleanLines, " ")
    if maximumBytes and #searchText > maximumBytes then searchText = addon.Utility.TruncateUtf8(searchText, maximumBytes) end
    return searchText
end

---@class RecipeFilterState
---@field professions? table<integer|string, boolean> ticked canonical profession keys; nil or empty = all
---@field text? string free-text search
---@field mineOnly? boolean
---@field me? string
---@field categories? table<string, boolean> nil or empty = all
---@field notLearned? boolean also the recipes proven to exist on Forever that nobody in scope knows (Discovery)
---@field players? table<string, boolean> checked character keys; nil, empty or only keys no longer stored = everybody

---@class RecipeLookups
---@field class? fun(itemID: integer): any, any, any classID, subclassID, equipLocation
---@field label? fun(categoryKey: string): string
---@field groupLabel? fun(groupID: integer): string
---@field text? fun(itemID: integer): string|nil effect/tooltip text
---@field itemDetails? fun(itemID: integer): integer|nil, integer|nil, integer|nil, integer|nil quality, item level, required level, vendor price
---@field auctionPrice? fun(itemID: integer): integer|nil the crafted item's auction price in copper (Auctionator)
---@field matPrice? fun(itemID: integer): integer|nil, integer|nil a mat's AH and vendor price in copper; given = craft costs are worked out
---@field effect? fun(recipeID: integer): string|nil effect text of a recipe without an item, e.g. an enchant

---@class RecipeRow
---@field recipeID integer
---@field name string escaped
---@field icon any
---@field professionKey integer|string
---@field profession string escaped
---@field crafters string[]
---@field crafterCount integer
---@field category string
---@field group integer
---@field categoryLabel string category in the viewer's language ("" without a label lookup)
---@field quality integer|nil crafted item's quality (nil: no item or not cached yet)
---@field itemLevel integer|nil
---@field requiredLevel integer|nil
---@field vendorPrice integer|nil copper a vendor pays for one crafted item
---@field auctionPrice integer|nil copper: one crafted item at the auction house (Auctionator)
---@field craftCost integer|nil copper: the recipe's mats for one craft at their buy price
---@field bestCost integer|nil copper: the mats for one craft, each bought or crafted, whichever is cheaper
---@field flip integer|nil copper: auctionPrice - craftCost
---@field bestFlip integer|nil copper: auctionPrice - bestCost
---@field skill integer|nil profession skill the recipe needs
---@field learned boolean false: nobody in scope knows it (a "Not learned" row)

-- Fills the item columns of a row from its crafted item (quality, levels, vendor and auction price) and, with `costs`,
-- the craft costs and flips.
---@param recipeRow RecipeRow
---@param catalogEntry CatalogEntry|nil
---@param lookups RecipeLookups
---@param costs? CraftCosts
local function fillItemColumns(recipeRow, catalogEntry, lookups, costs)
    if lookups.itemDetails and catalogEntry and catalogEntry.produces then
        recipeRow.quality, recipeRow.itemLevel, recipeRow.requiredLevel, recipeRow.vendorPrice = lookups.itemDetails(catalogEntry.produces)
    end
    if lookups.auctionPrice and catalogEntry and catalogEntry.produces then
        recipeRow.auctionPrice = lookups.auctionPrice(catalogEntry.produces)
    end
    if costs then
        recipeRow.craftCost, recipeRow.bestCost = costs.plain(recipeRow.recipeID), costs.best(recipeRow.recipeID)
        local itemPrice = recipeRow.auctionPrice
        recipeRow.flip = itemPrice and recipeRow.craftCost and itemPrice - recipeRow.craftCost or nil
        recipeRow.bestFlip = itemPrice and recipeRow.bestCost and itemPrice - recipeRow.bestCost or nil
    end
end

-- The character keys in scope for the Recipes tab: nil = everybody; with "Mine only" just me, with checked players those
-- of them still stored (a pruned member never hides every row), with both the overlap (possibly nobody).
---@param store StoreModule
---@param state RecipeFilterState
---@return table<string, boolean>|nil
local function recipeScopeOwners(store, state)
    local players = liveFilter(state.players, store.db.chars)
    if state.mineOnly then
        local mine = {}
        if state.me and (not players or players[state.me]) then mine[state.me] = true end
        return mine
    end
    return players
end

-- The ticked professions as a set, nil when none is ticked (= all).
---@param state RecipeFilterState
---@return table<integer|string, boolean>|nil
local function professionSet(state)
    return type(state.professions) == "table" and next(state.professions) and state.professions or nil
end

-- "Not learned" rows: every recipe proven to exist on Forever (dataset, a found fact, or a member knows it) that has no
-- row yet, i.e. nobody in scope knows it. With "Mine only" only my professions count. A recipe this client's index does
-- not hold is skipped (its profession is not known here). Checked players work the same way: their professions count.
---@param store StoreModule
---@param state RecipeFilterState
---@param lookups RecipeLookups
---@param rowByRecipe table<integer, RecipeRow>
---@param recipeRows RecipeRow[]
---@param costs? CraftCosts
---@param scopeOwners table<string, boolean>|nil recipeScopeOwners
---@param professions table|nil professionSet
local function addNotLearnedRows(store, state, lookups, rowByRecipe, recipeRows, costs, scopeOwners, professions)
    local RecipeIndex, Discovery = addon.RecipeIndex, addon.Discovery
    if not RecipeIndex or not Discovery then return end
    local scopeProfessions
    if scopeOwners then
        scopeProfessions = {}
        for owner in pairs(scopeOwners) do
            local characterRecord = store.db.chars[owner]
            for professionKey, profession in pairs(characterRecord and characterRecord.professions or {}) do
                scopeProfessions[addon.Names.ProfessionKey(professionKey, profession)] = true
            end
        end
    end
    local skillToLearn = Discovery.SkillMap()
    for recipeID in pairs(Discovery.ProvenRecipes(store)) do
        local indexEntry = not rowByRecipe[recipeID] and RecipeIndex.Get(recipeID)
        local professionID = indexEntry and RecipeIndex.Profession(indexEntry.s)
        if professionID and (not professions or professions[professionID])
            and (not scopeProfessions or scopeProfessions[professionID]) then
            local catalogEntry = recipeDetails(store, recipeID)
            local recipeRow = { recipeID = recipeID, name = recipeName(store, recipeID), icon = catalogEntry and catalogEntry.icon,
                professionKey = professionID, profession = escape(addon.Names.Profession(professionID)), crafters = {},
                learned = false, skill = skillToLearn[recipeID] }
            recipeRow.category, recipeRow.group = recipeCategory(store, recipeID, lookups.class)
            recipeRow.categoryLabel = lookups.label and lookups.label(recipeRow.category) or ""
            fillItemColumns(recipeRow, catalogEntry, lookups, costs)
            rowByRecipe[recipeID] = recipeRow
            recipeRows[#recipeRows + 1] = recipeRow
        end
    end
end

-- Search is free text: every word must appear somewhere in name, profession, reagents, category, the item's text or an
-- enchant's effect text.
---@param store StoreModule
---@param state RecipeFilterState
---@param itemNameFunction? fun(itemID: integer): string|nil cached item name (reagent search)
---@param lookups? RecipeLookups
---@return RecipeRow[]
function Model.BuildRecipeRows(store, state, itemNameFunction, lookups)
    lookups = lookups or {}
    local searchWords = Model.SearchWords(state.text)
    local selectedCategories = type(state.categories) == "table" and next(state.categories) and state.categories or nil
    local rowByRecipe, recipeRows = {}, {}
    local costs = lookups.matPrice and Model.CraftCosts(store, lookups.matPrice) or nil
    local scopeOwners = recipeScopeOwners(store, state)
    local professions = professionSet(state)
    for owner, characterRecord in pairs(store.db.chars) do
        for professionKey, profession in pairs(characterRecord.professions or {}) do
            local canonicalKey = addon.Names.ProfessionKey(professionKey, profession)
            if not professions or professions[canonicalKey] then
                for recipeID in pairs(profession.recipes or {}) do
                    if not scopeOwners or scopeOwners[owner] then
                        local recipeRow = rowByRecipe[recipeID]
                        if not recipeRow then
                            local catalogEntry = recipeDetails(store, recipeID)
                            recipeRow = { recipeID = recipeID, name = recipeName(store, recipeID), icon = catalogEntry and catalogEntry.icon,
                                professionKey = canonicalKey, profession = escape(addon.Names.Profession(canonicalKey, profession)), crafters = {},
                                learned = true }
                            recipeRow.category, recipeRow.group = recipeCategory(store, recipeID, lookups.class)
                            recipeRow.categoryLabel = lookups.label and lookups.label(recipeRow.category) or ""
                            recipeRow.skill = catalogEntry and catalogEntry.minSkill
                            fillItemColumns(recipeRow, catalogEntry, lookups, costs)
                            rowByRecipe[recipeID] = recipeRow
                            recipeRows[#recipeRows + 1] = recipeRow
                        end
                        recipeRow.crafters[#recipeRow.crafters + 1] = characterRecord.name
                    end
                end
            end
        end
    end
    if state.notLearned then addNotLearnedRows(store, state, lookups, rowByRecipe, recipeRows, costs, scopeOwners, professions) end
    local keptRows = {}
    for _, recipeRow in ipairs(recipeRows) do
        local keep = not selectedCategories or selectedCategories[recipeRow.category] == true
        if keep and #searchWords > 0 then
            local catalogEntry = recipeDetails(store, recipeRow.recipeID)
            local searchableTexts = { recipeRow.name, recipeRow.profession }
            for _, reagent in ipairs(catalogEntry and catalogEntry.reagents or {}) do
                searchableTexts[#searchableTexts + 1] = (itemNameFunction and itemNameFunction(reagent.itemID)) or reagent.name   -- the viewer's client first
            end
            if recipeRow.categoryLabel ~= "" then searchableTexts[#searchableTexts + 1] = recipeRow.categoryLabel end
            if lookups.text and catalogEntry and catalogEntry.produces then searchableTexts[#searchableTexts + 1] = lookups.text(catalogEntry.produces) end
            -- a recipe without an item (enchant) is searched by its spell's effect text
            if lookups.effect and not (catalogEntry and catalogEntry.produces) then searchableTexts[#searchableTexts + 1] = lookups.effect(recipeRow.recipeID) end
            keep = Model.MatchesWords(searchWords, searchableTexts)
        end
        if keep then
            recipeRow.crafterCount = #recipeRow.crafters
            keptRows[#keptRows + 1] = recipeRow
        end
    end
    table.sort(keptRows, function(left, right)
        local leftProfession, rightProfession = sortKey(left.profession), sortKey(right.profession)
        if leftProfession ~= rightProfession then return leftProfession < rightProfession end
        local leftName, rightName = sortKey(left.name), sortKey(right.name)
        if leftName ~= rightName then return leftName < rightName end
        return left.recipeID < right.recipeID
    end)
    return keptRows
end

---@class CategoryChoice
---@field key string
---@field label string
---@field count integer recipes in it

---@class CategoryGroup
---@field group integer
---@field label string
---@field categories CategoryChoice[]

-- The categories present for the ticked professions / "mine only" / players choice (ignores text and the category choice itself),
-- in display order.
---@param store StoreModule
---@param state RecipeFilterState
---@param lookups? RecipeLookups
---@return CategoryGroup[]
function Model.RecipeCategories(store, state, lookups)
    lookups = lookups or {}
    local recipeRows = Model.BuildRecipeRows(store, { professions = state.professions, mineOnly = state.mineOnly, me = state.me,
        notLearned = state.notLearned, players = state.players, text = "" }, nil, { class = lookups.class })
    local categoryGroups, groupByID, choiceByKey = {}, {}, {}
    for _, recipeRow in ipairs(recipeRows) do
        local categoryChoice = choiceByKey[recipeRow.category]
        if not categoryChoice then
            local categoryGroup = groupByID[recipeRow.group]
            if not categoryGroup then
                categoryGroup = { group = recipeRow.group,
                    label = tostring((lookups.groupLabel and lookups.groupLabel(recipeRow.group)) or recipeRow.group), categories = {} }
                groupByID[recipeRow.group] = categoryGroup
                categoryGroups[#categoryGroups + 1] = categoryGroup
            end
            categoryChoice = { key = recipeRow.category,
                label = tostring((lookups.label and lookups.label(recipeRow.category)) or recipeRow.category), count = 0 }
            choiceByKey[recipeRow.category] = categoryChoice
            categoryGroup.categories[#categoryGroup.categories + 1] = categoryChoice
        end
        categoryChoice.count = categoryChoice.count + 1
    end
    table.sort(categoryGroups, function(left, right)
        local leftRank, rightRank = groupRank(left.group), groupRank(right.group)
        if leftRank ~= rightRank then return leftRank < rightRank end
        return sortKey(left.label) < sortKey(right.label)
    end)
    for _, categoryGroup in ipairs(categoryGroups) do
        table.sort(categoryGroup.categories, function(left, right)
            local leftSlot = EQUIP_SLOT_ORDER[left.key:match("^slot:(.+)$") or ""] or 99
            local rightSlot = EQUIP_SLOT_ORDER[right.key:match("^slot:(.+)$") or ""] or 99
            if leftSlot ~= rightSlot then return leftSlot < rightSlot end
            local leftLabel, rightLabel = sortKey(left.label), sortKey(right.label)
            if leftLabel ~= rightLabel then return leftLabel < rightLabel end
            return left.key < right.key
        end)
    end
    return categoryGroups
end

---@class RecipePlayerChoice
---@field key string character key
---@field name string escaped short name
---@field count integer recipes this player knows in the ticked professions / "Mine only" scope

-- The players for the Recipes tab Players menu: everybody who knows a recipe in the ticked professions / "Mine only"
-- scope (search, Category, Not learned and the player choice itself ignored), with how many; a checked player without
-- one stays listed with 0 so it can be unchecked. Sorted by name.
---@param store StoreModule
---@param state RecipeFilterState
---@return RecipePlayerChoice[]
function Model.RecipePlayerChoices(store, state)
    local recipeRows = Model.BuildRecipeRows(store, { professions = state.professions, mineOnly = state.mineOnly, me = state.me,
        text = "" })
    local choiceByKey, choices = {}, {}
    local function choiceFor(owner)
        local choice = choiceByKey[owner]
        if not choice then
            choice = { key = owner, name = escape(addon.Utility.ShortName(owner) or owner), count = 0 }
            choiceByKey[owner] = choice
            choices[#choices + 1] = choice
        end
        return choice
    end
    for _, recipeRow in ipairs(recipeRows) do
        for _, owner in ipairs(recipeRow.crafters) do
            local choice = choiceFor(owner)
            choice.count = choice.count + 1
        end
    end
    if type(state.players) == "table" then
        for owner, checked in pairs(state.players) do
            if checked == true and type(owner) == "string" then choiceFor(owner) end
        end
    end
    table.sort(choices, byNameThenKey)
    return choices
end

---@class ReagentRow
---@field itemID integer
---@field count integer
---@field name string escaped
---@field have integer
---@field enough boolean

---@class RecipeDetail
---@field recipeID integer
---@field name string
---@field icon any
---@field produces integer|nil
---@field reagents ReagentRow[]
---@field crafters CrafterRow[] each with professionName (escaped); name stays raw (whisper target, never contains "|")

---@param store StoreModule
---@param recipeID integer
---@param heldCountFunction? fun(itemID: integer): integer
---@param itemNameFunction? fun(itemID: integer): string|nil
---@return RecipeDetail
function Model.RecipeDetail(store, recipeID, heldCountFunction, itemNameFunction)
    local catalogEntry = recipeDetails(store, recipeID)
    local recipeDetail = { recipeID = recipeID, name = recipeName(store, recipeID), icon = catalogEntry and catalogEntry.icon,
        produces = catalogEntry and catalogEntry.produces, reagents = {}, crafters = store.Crafters(recipeID) }
    for _, crafterRow in ipairs(recipeDetail.crafters) do
        crafterRow.professionName = escape(addon.Names.Profession(addon.Names.ProfessionKey(crafterRow.profession, crafterRow.pentry), crafterRow.pentry))
        -- crafterRow.name stays raw: it is also the whisper target, and character names never contain "|" (Utility.IsSafeName)
    end
    for _, reagent in ipairs(catalogEntry and catalogEntry.reagents or {}) do
        local heldCount = heldCountFunction and heldCountFunction(reagent.itemID) or 0
        recipeDetail.reagents[#recipeDetail.reagents + 1] = { itemID = reagent.itemID, count = reagent.count,
            name = escape((itemNameFunction and itemNameFunction(reagent.itemID)) or reagent.name
                or addon.Locale.Format(addon.Text["Item #{id}"], { id = reagent.itemID })),
            have = heldCount, enough = heldCount >= reagent.count }
    end
    return recipeDetail
end

---@alias OrderFilterKey "all"|"open"|"mine"|"crafting"|"can"|"mailed"

---@class OrderRow
---@field id string
---@field recipeID integer
---@field recipeName string escaped
---@field qty integer
---@field note string escaped
---@field requester string escaped
---@field status OrderStatus
---@field claimers string[] escaped
---@field claimersRaw string[]
---@field createdAt integer
---@field canClaim boolean
---@field canCraft boolean
---@field canWithdraw boolean
---@field canDone boolean
---@field canCancel boolean
---@field iClaimed boolean I have an active claim
---@field iKnow boolean I know the recipe
---@field unreadChat integer chat messages by others I have not read (only on orders I requested or claim)

-- One order as a row of the Orders tab; the order window uses the same action rules.
---@param store StoreModule
---@param orderBoard OrderBoard
---@param order Order
---@param myName string|nil
---@param chatSeen? table<string, integer> db.ui.chatSeen
---@return OrderRow
function Model.OrderRow(store, orderBoard, order, myName, chatSeen)
    local myRecord = store.GetCharacter(myName)
    local iKnow = addon.Store.Knows(myRecord, order.recipeID) and true or false
    local status = orderBoard:Status(order)
    local claimers = orderBoard:Claimers(order)
    local myClaim = order.claims[myName]
    local iClaimed = (myClaim and myClaim.state == "claimed") and true or false
    local isLive = Model.OrderIsLive(status)
    local catalogEntry = store.GetRecipe(order.recipeID)
    return { id = order.id, recipeID = order.recipeID, recipeName = Model.OrderRecipeName(store, order),
        hasReagents = catalogEntry ~= nil and #(catalogEntry.reagents or {}) > 0,
        qty = order.qty, note = escape(order.note), requester = escape(order.requester), status = status,
        claimers = escapeAll(claimers), createdAt = order.createdAt,
        canClaim = isLive and not iClaimed and iKnow,
        canCraft = isLive and iKnow or false,
        claimersRaw = claimers,
        canWithdraw = isLive and iClaimed or false,
        canDone = isLive and (order.requester == myName or iClaimed) or false,
        canCancel = isLive and order.requester == myName,
        iClaimed = iClaimed, iKnow = iKnow,
        unreadChat = addon.Notify.Involved(order, myName) and (addon.Notify.ChatUnread(order, myName, chatSeen)) or 0 }
end

-- The Orders tab rows. An order with chat I have not read is listed whatever the filter and showClosed, so the
-- unread count on the badge always has a row to open.
---@param store StoreModule
---@param orderBoard OrderBoard
---@param filterKey OrderFilterKey
---@param showClosed boolean
---@param myName string|nil
---@param chatSeen? table<string, integer> db.ui.chatSeen
---@return OrderRow[]
function Model.BuildOrderRows(store, orderBoard, filterKey, showClosed, myName, chatSeen)
    local orderRows = {}
    for _, order in ipairs(orderBoard:List({ showClosed = true })) do
        local row = Model.OrderRow(store, orderBoard, order, myName, chatSeen)
        local status = row.status
        local keep = showClosed or not (status == "done" or status == "cancelled")
        if keep then
            if filterKey == "open" then keep = status == "open"
            elseif filterKey == "mine" then keep = order.requester == myName
            elseif filterKey == "crafting" then keep = row.iClaimed
            elseif filterKey == "can" then keep = row.iKnow
            elseif filterKey == "mailed" then keep = status == "mailed" end
        end
        if keep or row.unreadChat > 0 then orderRows[#orderRows + 1] = row end
    end
    return orderRows
end

------------------------------------------------------------------ order window

-- open, claimed or mailed: the order can still be claimed, withdrawn, finished or cancelled
---@param status OrderStatus
---@return boolean
function Model.OrderIsLive(status) return status == "open" or status == "claimed" or status == "mailed" end

---@class OrderHistoryRow
---@field t integer server time
---@field kind "created"|"claim"|"withdraw"|"done"|"cancel"|"mail"|"pickup"
---@field who string raw canonical name (escape before display)
---@field mail? OrderMail|OrderPickup kind "mail": the entry (mode m, recipient r, items i, complete c, by hand h);
---  kind "pickup": the pickup (mode m, the mail's sender r, items i)

-- Every status change of an order, oldest first: the recorded events (protocol 2.9) plus what the order's own fields
-- show (creation, each crafter's last claim or withdrawal, the close), so changes made by older addon versions appear too.
---@param order Order
---@return OrderHistoryRow[]
function Model.OrderHistory(order)
    local historyRows, seenKeys = {}, {}
    local function add(eventTime, kind, who, mail)
        if type(eventTime) ~= "number" or type(who) ~= "string" then return end
        local key = kind .. "\0" .. who .. "\0" .. eventTime .. "\0" .. (mail and mail.m or "")
        if seenKeys[key] then return end
        seenKeys[key] = true
        historyRows[#historyRows + 1] = { t = eventTime, kind = kind, who = who, mail = mail }
    end
    add(order.createdAt, "created", order.requester)
    for _, event in ipairs(order.ev or {}) do add(event.t, event.k, event.b) end
    for _, mail in ipairs(order.ml or {}) do add(mail.t, "mail", mail.b, mail) end
    for _, pickup in ipairs(order.rcv or {}) do add(pickup.t, "pickup", pickup.b, pickup) end
    for crafter, claim in pairs(order.claims or {}) do   -- a claim state this build does not know is not shown
        if claim.state == "claimed" then add(claim.t, "claim", crafter)
        elseif claim.state == "withdrawn" then add(claim.t, "withdraw", crafter) end
    end
    if order.closed then add(order.closedAt, order.closed == "done" and "done" or "cancel", order.closedBy or order.requester) end
    table.sort(historyRows, function(left, right)
        if left.t ~= right.t then return left.t < right.t end
        if left.kind == "created" or right.kind == "created" then return left.kind == "created" and right.kind ~= "created" end
        if left.kind ~= right.kind then return left.kind < right.kind end
        if left.who ~= right.who then return left.who < right.who end
        return (left.mail and left.mail.m or "") < (right.mail and right.mail.m or "")
    end)
    return historyRows
end

---@class OrderChatRow
---@field t integer server time
---@field author string raw canonical name
---@field text string escaped
---@field mine boolean

---@param order Order
---@param myName string|nil
---@return OrderChatRow[]
function Model.OrderChatRows(order, myName)
    local chatRows = {}
    for index, message in ipairs(order.msgs or {}) do
        chatRows[index] = { t = message.t, author = message.b, text = escape(message.x), mine = message.b == myName }
    end
    return chatRows
end

---@class OrderOverview
---@field recipeName string escaped
---@field icon any
---@field qty integer
---@field status OrderStatus
---@field requester string raw
---@field claimers string[] raw
---@field createdAt integer
---@field closedAt integer|nil
---@field closedBy string|nil raw
---@field note string escaped
---@field reagents ReagentRow[] counts for the whole order (recipe count x quantity)
---@field tools string[] escaped; empty when unknown
---@field crafters CrafterRow[] guild members who know the recipe

---@param store StoreModule
---@param orderBoard OrderBoard
---@param order Order
---@param heldCountFunction? fun(itemID: integer): integer
---@param itemNameFunction? fun(itemID: integer): string|nil
---@return OrderOverview
function Model.OrderOverview(store, orderBoard, order, heldCountFunction, itemNameFunction)
    local recipeDetail = Model.RecipeDetail(store, order.recipeID, heldCountFunction, itemNameFunction)
    for _, reagentRow in ipairs(recipeDetail.reagents) do
        reagentRow.count = reagentRow.count * order.qty
        reagentRow.enough = reagentRow.have >= reagentRow.count
    end
    local catalogEntry = store.GetRecipe(order.recipeID)
    return { recipeName = Model.OrderRecipeName(store, order), icon = recipeDetail.icon, qty = order.qty,
        status = orderBoard:Status(order), requester = order.requester, claimers = orderBoard:Claimers(order),
        createdAt = order.createdAt, closedAt = order.closedAt, closedBy = order.closedBy, note = escape(order.note or ""),
        reagents = recipeDetail.reagents, tools = escapeAll(catalogEntry and catalogEntry.tools or {}),
        crafters = recipeDetail.crafters }
end

-- "6x Copper Bar, 3x Linen Cloth" (escaped) for a mail entry's flat item list; "" when it lists none
---@param items integer[]|nil
---@param itemName fun(itemID: integer): string|nil
---@return string
function Model.MailItemsText(items, itemName)
    if type(items) ~= "table" or #items == 0 then return "" end
    local itemMap = {}
    for index = 1, #items - 1, 2 do itemMap[items[index]] = (itemMap[items[index]] or 0) + items[index + 1] end
    return Model.ItemListText(itemMap, itemName)
end

-- Can I mark the order's mail by hand in the order window? The item: an active claimer (not the requester) while the
-- order is live and not yet mailed. Reagents: the requester while someone else claims it. Returns the recipient for
-- each (nil = not possible).
---@param orderBoard OrderBoard
---@param order Order
---@param myName string|nil
---@return string|nil itemRecipient
---@return string|nil matsRecipient
function Model.MarkMailTargets(orderBoard, order, myName)
    local status = orderBoard:Status(order)
    if not myName or not Model.OrderIsLive(status) then return nil, nil end
    local myClaim = order.claims[myName]
    local itemRecipient = (status ~= "mailed" and myClaim and myClaim.state == "claimed" and order.requester ~= myName)
        and order.requester or nil
    local matsRecipient
    if order.requester == myName then
        for _, crafter in ipairs(orderBoard:Claimers(order)) do
            if crafter ~= myName then matsRecipient = crafter; break end
        end
    end
    return itemRecipient, matsRecipient
end

-- Can I confirm in the order window that I have all reagents ("Mats complete")? An active claimer who is not the
-- requester, while the order is live and nobody confirmed yet. Returns the requester (nil = not possible).
---@param orderBoard OrderBoard
---@param order Order
---@param myName string|nil
---@return string|nil requester
function Model.MatsCompleteTarget(orderBoard, order, myName)
    if not myName or order.requester == myName or not Model.OrderIsLive(orderBoard:Status(order)) then return nil end
    local myClaim = order.claims[myName]
    if not (myClaim and myClaim.state == "claimed") then return nil end
    if addon.MailQueue.MatsConfirmedBy(order) then return nil end
    return order.requester
end

------------------------------------------------------------------ mail queue

---@class MailViewRow
---@field id string job id
---@field mode MailMode
---@field recipient string raw canonical name
---@field label string escaped recipe name
---@field qty integer
---@field itemsText string escaped "6x Copper Bar, 3x Linen Cloth"
---@field missingText string escaped, "" when the bags hold everything
---@field isCurrent boolean the job the open Send Mail form was filled for
---@field closed? MailJobClosed
---@field partial boolean something was sent already
---@field ready integer items the bags hold toward it (0 for a closed job)
---@field missingCount integer items the bags lack for it

-- "6x Copper Bar, 3x Linen Cloth" for an item map (sorted by name; unknown names as "item <id>")
---@param items table<integer, integer>
---@param itemName fun(itemID: integer): string|nil
---@return string
local function itemListText(items, itemName)
    local entries = {}
    for itemID, amount in pairs(items) do
        entries[#entries + 1] = { name = itemName(itemID) or ("item " .. itemID), amount = amount }
    end
    table.sort(entries, function(left, right) return left.name < right.name end)
    local parts = {}
    for index, entry in ipairs(entries) do parts[index] = entry.amount .. "x " .. entry.name end
    return escape(table.concat(parts, ", "))
end
Model.ItemListText = itemListText

-- A mail job's recipe name, raw (not escaped): looked up by recipe id in the catalog (in this client's language when
-- known), the job's own snapshot only when the catalog has no entry.
---@param store table|nil
---@param job MailJob
---@return string
function Model.MailJobRecipeName(store, job)
    local catalogEntry = store and store.GetRecipe(job.recipeID)
    if catalogEntry then return addon.Names.Recipe(job.recipeID, catalogEntry) end
    return job.label
end

-- Rows of the Mail tab and the mailbox panel: every queued job with what it carries and what the bags lack for it (the
-- bags are counted once for the open jobs, in queue order, so two jobs needing the same item do not both look
-- complete; a closed job counts nothing).
---@param jobs MailJob[]
---@param mailableCounts table<integer, integer> what the bags hold, bound items excluded
---@param itemName fun(itemID: integer): string|nil
---@param currentJobID string|nil
---@param store? table the recipe names are looked up by id there (else the jobs' snapshots)
---@return MailViewRow[]
function Model.BuildMailRows(jobs, mailableCounts, itemName, currentJobID, store)
    local left = {}
    for itemID, count in pairs(mailableCounts) do left[itemID] = count end
    local rows = {}
    for _, job in ipairs(jobs) do
        local missing, ready, missingCount = {}, 0, 0
        if not job.closed then
            for itemID, amount in pairs(job.items) do
                local have = left[itemID] or 0
                if have < amount then missing[itemID] = amount - have end
                ready, missingCount = ready + math.min(have, amount), missingCount + math.max(0, amount - have)
                left[itemID] = math.max(0, have - amount)
            end
        end
        rows[#rows + 1] = { id = job.id, mode = job.mode, recipient = job.recipient, label = escape(Model.MailJobRecipeName(store, job)), qty = job.qty,
            itemsText = itemListText(job.items, itemName), missingText = next(missing) and itemListText(missing, itemName) or "",
            isCurrent = job.id == currentJobID, closed = job.closed, partial = job.partial == true, ready = ready,
            missingCount = missingCount }
    end
    return rows
end

---@class MailPanelFilter
---@field mine boolean reagent mails for my requests
---@field claimed boolean item mails for my claims
---@field can boolean offers: orders of others I can craft
---@field all boolean offers: every live order of others
---@field sent boolean closed mails (sent, finished, confirmed)

Model.MAIL_PANEL_FILTER_KEYS = { "mine", "claimed", "can", "all", "sent" }

-- Whether a view of the panel next to the open mailbox is shown: "orders" (the order mails; db.ui.mailOrders, on
-- unless switched off) or "boxes" (the lockboxes, which also fill their return mail by themselves; db.ui.mailBoxes,
-- off unless switched on).
---@param ui table|nil
---@param view "orders"|"boxes"
---@return boolean
function Model.MailViewOn(ui, view)
    if view == "boxes" then return type(ui) == "table" and ui.mailBoxes == true end
    return not (type(ui) == "table" and ui.mailOrders == false)
end

---@param ui table
---@param view "orders"|"boxes"
---@param isOn boolean
function Model.SetMailViewOn(ui, view, isOn)
    if type(ui) ~= "table" then return end
    if view == "boxes" then ui.mailBoxes = isOn and true or nil
    elseif isOn then ui.mailOrders = nil else ui.mailOrders = false end
end

-- Whether lockbox mails sent to me to unlock are taken out of the open mailbox by themselves (db.ui.boxAutoTake; off
-- unless switched on).
---@param ui table|nil
---@return boolean
function Model.BoxAutoTakeOn(ui)
    return type(ui) == "table" and ui.boxAutoTake == true
end

---@param ui table
---@param isOn boolean
function Model.SetBoxAutoTake(ui, isOn)
    if type(ui) ~= "table" then return end
    ui.boxAutoTake = isOn and true or nil
end

-- The mailbox panel's filter from db.ui.mailPanelFilter: every key a boolean; missing keys take the default (all on,
-- "all" off).
---@param stored any
---@return MailPanelFilter
function Model.MailPanelFilter(stored)
    local filter = {}
    for _, key in ipairs(Model.MAIL_PANEL_FILTER_KEYS) do
        local value
        if type(stored) == "table" then value = stored[key] end
        if type(value) == "boolean" then filter[key] = value else filter[key] = key ~= "all" end
    end
    return filter
end

-- The jobs the mailbox panel lists under `filter`, in its order: open mails, then offers, then closed mails.
---@param jobs MailJob[] the queue (removed jobs already left out)
---@param offers MailJob[] MailQueue:Candidates for the filter
---@param filter MailPanelFilter
---@return MailJob[] listed
---@return table<string, MailJob> offerByID
function Model.MailPanelJobs(jobs, offers, filter)
    local listed, offerByID = {}, {}
    local function wanted(job) return (job.mode == "mats" and filter.mine) or (job.mode == "item" and filter.claimed) end
    for _, job in ipairs(jobs) do if not job.closed and wanted(job) then listed[#listed + 1] = job end end
    if filter.can or filter.all then
        for _, job in ipairs(offers) do listed[#listed + 1] = job; offerByID[job.id] = job end
    end
    if filter.sent then
        for _, job in ipairs(jobs) do if job.closed and wanted(job) then listed[#listed + 1] = job end end
    end
    return listed, offerByID
end

------------------------------------------------------------------ mail compose window

---@alias ComposeCategory "mats"|"crafted"|"other"

---@class ComposeEntry
---@field key string category .. ":" .. itemID
---@field itemID integer
---@field category ComposeCategory
---@field need integer what the order still needs of it (0 for "other")
---@field have integer mailable in the bags
---@field count integer what goes into the mail when it is selected: min(need, have)
---@field recommended boolean of the job's own kind (reagents for a reagent mail, the item for an item mail)
---@field depth integer 0 for the order's own reagents, n for a reagent of a reagent n levels down
---@field parentKey? string the line this one was broken down from
---@field path integer[] item ids from this line up to the order's crafted item
---@field expandable boolean a known recipe makes the item and the level is not too deep
---@field expanded? boolean its reagents are shown under it

local COMPOSE_MAX_DEPTH = 6

-- itemID -> the recipe ids in the guild catalog that make it, lowest id first.
---@param store table
---@return table<integer, integer[]>
local function producerIndex(store)
    local index = {}
    local catalog = store and store.db and store.db.catalog or {}
    for recipeID, catalogEntry in pairs(catalog) do
        local produces = type(catalogEntry) == "table" and catalogEntry.produces
        if type(produces) == "number" and type(recipeID) == "number" then
            index[produces] = index[produces] or {}
            table.insert(index[produces], recipeID)
        end
    end
    for _, recipeIDs in pairs(index) do table.sort(recipeIDs) end
    return index
end

---@param path integer[]
---@param itemID integer
---@return boolean
local function inPath(path, itemID)
    for _, pathItemID in ipairs(path) do if pathItemID == itemID then return true end end
    return false
end

-- The recipe used to break an item down: of the guild catalog's recipes that make it, the one the preferred crafter
-- knows, else the lowest id; nil when no known recipe makes it.
---@param store table
---@param itemID integer
---@param preferredCrafter? string
---@param index? table<integer, integer[]> producer index (built when absent)
---@return integer|nil recipeID
function Model.RecipeForItem(store, itemID, preferredCrafter, index)
    local recipeIDs = (index or producerIndex(store))[itemID]
    if not recipeIDs or #recipeIDs == 0 then return nil end
    local crafterRecord = preferredCrafter and store.GetCharacter and store.GetCharacter(preferredCrafter)
    if crafterRecord then
        for _, recipeID in ipairs(recipeIDs) do
            if store.Knows(crafterRecord, recipeID) then return recipeID end
        end
    end
    return recipeIDs[1]
end

-- The reagents a line breaks down into (item not already on its path, count >= 1), or nil.
---@param store table
---@param entry ComposeEntry
---@param crafter string|nil
---@param index table<integer, integer[]>
---@return integer|nil recipeID
---@return ReagentEntry[]|nil reagents
local function breakdown(store, entry, crafter, index)
    if entry.category ~= "mats" or entry.depth >= COMPOSE_MAX_DEPTH then return nil end
    local recipeID = Model.RecipeForItem(store, entry.itemID, crafter, index)
    local catalogEntry = recipeID and store.GetRecipe(recipeID)
    if not catalogEntry then return nil end
    local reagents = {}
    for _, reagent in ipairs(catalogEntry.reagents or {}) do
        if type(reagent.itemID) == "number" and type(reagent.count) == "number" and reagent.count >= 1
            and not inPath(entry.path, reagent.itemID) then
            reagents[#reagents + 1] = reagent
        end
    end
    if #reagents == 0 then return nil end
    return recipeID, reagents
end

---@param job MailJob
---@return string|nil the crafter whose recipes are preferred (the recipient of a reagent mail)
local function composeCrafter(job)
    return job.mode == "mats" and job.recipient or nil
end

-- The items the compose window offers for a mail job: the order's reagents ("mats") and its crafted item ("crafted"),
-- with what the order needs and what the bags hold. Needs come from the job for its own kind (what is still to send),
-- else from the recipe x quantity.
---@param store table
---@param job MailJob
---@param mailableCounts table<integer, integer>
---@return ComposeEntry[]
function Model.ComposeEntries(store, job, mailableCounts)
    local catalogEntry = store and store.GetRecipe(job.recipeID)
    local entries = {}
    local produces = catalogEntry and catalogEntry.produces
    local index, crafter = producerIndex(store), composeCrafter(job)
    local function add(category, itemID, need)
        local have = mailableCounts[itemID] or 0
        local entry = { key = category .. ":" .. itemID, itemID = itemID, category = category, need = need, have = have,
            count = math.min(need, have), recommended = (category == "mats") == (job.mode == "mats"), depth = 0,
            path = { itemID, produces }, expandable = false }
        entry.expandable = breakdown(store, entry, crafter, index) ~= nil
        entries[#entries + 1] = entry
    end
    if job.mode == "mats" then
        local itemIDs = {}
        for itemID in pairs(job.items) do itemIDs[#itemIDs + 1] = itemID end
        table.sort(itemIDs)
        for _, itemID in ipairs(itemIDs) do add("mats", itemID, job.items[itemID]) end
    else
        for _, reagent in ipairs(catalogEntry and catalogEntry.reagents or {}) do add("mats", reagent.itemID, reagent.count * job.qty) end
    end
    if job.mode == "item" then
        for itemID, amount in pairs(job.items) do add("crafted", itemID, amount) end
    elseif produces then
        add("crafted", produces, job.qty)
    end
    return entries
end

-- What the compose window starts with in "Items to send": every recommended item the bags hold, at most what the order
-- needs. Selection = { [entry key] = count }.
---@param entries ComposeEntry[]
---@return table<string, integer>
function Model.ComposeDefaultSelection(entries)
    local selection = {}
    for _, entry in ipairs(entries) do
        if entry.recommended and entry.count > 0 then selection[entry.key] = entry.count end
    end
    return selection
end

---@param entries ComposeEntry[]
---@param key string
---@return integer|nil index
local function entryIndex(entries, key)
    for index, entry in ipairs(entries) do if entry.key == key then return index end end
    return nil
end

-- What of an item the bags still hold after the selected lines of it.
---@param entries ComposeEntry[]
---@param selection table<string, integer>
---@param itemID integer
---@param have integer
---@return integer
local function bagsLeft(entries, selection, itemID, have)
    local left = have
    for _, entry in ipairs(entries) do
        if entry.itemID == itemID and selection[entry.key] then left = left - selection[entry.key] end
    end
    return math.max(left, 0)
end

-- Breaks a Mats line down one level: its recipe's reagents are inserted right under it. They cover what the line is
-- missing in the bags (all of its need when nothing is missing), one item per craft. In a reagent mail the ones the bags
-- hold go into "Items to send", never more than the bags hold over all lines. Returns true when lines were added.
---@param store table
---@param job MailJob
---@param entries ComposeEntry[]
---@param selection table<string, integer>
---@param key string
---@param mailableCounts? table<integer, integer> what the bags hold per item
---@return boolean
function Model.ComposeExpand(store, job, entries, selection, key, mailableCounts)
    local position = entryIndex(entries, key)
    local parent = position and entries[position]
    if not parent or parent.expanded or not parent.expandable then return false end
    local index, crafter = producerIndex(store), composeCrafter(job)
    local recipeID, reagents = breakdown(store, parent, crafter, index)
    if not recipeID or not reagents then parent.expandable = false return false end
    local missing = parent.need - parent.have
    local crafts = missing > 0 and missing or parent.need
    local haveOf = {}
    for itemID, count in pairs(mailableCounts or {}) do haveOf[itemID] = count end
    for _, entry in ipairs(entries) do haveOf[entry.itemID] = haveOf[entry.itemID] or entry.have end
    for offset, reagent in ipairs(reagents) do
        local path = { reagent.itemID }
        for _, itemID in ipairs(parent.path) do path[#path + 1] = itemID end
        local need = crafts * reagent.count
        local have = haveOf[reagent.itemID] or 0
        local child = { key = parent.key .. ">" .. reagent.itemID, itemID = reagent.itemID, category = "mats", need = need,
            have = have, count = math.min(need, have), recommended = parent.recommended, depth = parent.depth + 1,
            parentKey = parent.key, path = path, expandable = false }
        child.expandable = breakdown(store, child, crafter, index) ~= nil
        table.insert(entries, position + offset, child)
        if child.recommended then
            local amount = math.min(child.count, bagsLeft(entries, selection, child.itemID, have))
            if amount > 0 then selection[child.key] = amount end
        end
    end
    parent.expanded = true
    return true
end

-- Folds a broken-down line back: every line under it (all levels) leaves the list and the mail.
---@param entries ComposeEntry[]
---@param selection table<string, integer>
---@param key string
---@return boolean
function Model.ComposeCollapse(entries, selection, key)
    local position = entryIndex(entries, key)
    if not position or not entries[position].expanded then return false end
    local prefix = key .. ">"
    for index = #entries, 1, -1 do
        local entry = entries[index]
        if entry.key:sub(1, #prefix) == prefix then
            selection[entry.key] = nil
            table.remove(entries, index)
        end
    end
    entries[position].expanded = false
    return true
end

-- A click on an entry: a selected one goes back to its section, an unselected one with something in the bags goes to
-- "Items to send" (with its count). Returns true when the selection changed.
---@param entries ComposeEntry[]
---@param selection table<string, integer>
---@param key string
---@return boolean
function Model.ComposeToggle(entries, selection, key)
    if selection[key] then selection[key] = nil return true end
    for _, entry in ipairs(entries) do
        if entry.key == key and entry.count > 0 then selection[key] = entry.count return true end
    end
    return false
end

-- A shift-click on a bag stack: the stack goes to "Items to send". An item of the order counts toward its entry, any
-- other item is added as its own line; never more than the bags hold. Returns the key it went to, or nil.
---@param entries ComposeEntry[]
---@param selection table<string, integer>
---@param itemID integer
---@param stackCount integer
---@param bagTotal integer mailable count of the item in the bags
---@return string|nil key
function Model.ComposeAddFromBags(entries, selection, itemID, stackCount, bagTotal)
    if type(itemID) ~= "number" or (bagTotal or 0) <= 0 then return nil end
    local key = "other:" .. itemID
    for _, entry in ipairs(entries) do
        if entry.itemID == itemID then key = entry.key break end
    end
    selection[key] = math.min((selection[key] or 0) + math.max(stackCount or 1, 1), bagTotal)
    return key
end

-- "have/need" for a compose line, green when the bags hold all of it, yellow for a part, grey for none.
---@param have integer
---@param need integer
---@return string
function Model.ComposeCountText(have, need)
    local color = have >= need and "33ff33" or have > 0 and "ffd100" or "808080"
    return ("|cff%s%d/%d|r"):format(color, have, need)
end

---@class ComposeLine
---@field key string
---@field itemID integer
---@field category ComposeCategory
---@field name string escaped item name
---@field count integer in the mail when selected / available toward the need otherwise
---@field need integer
---@field have integer
---@field recommended boolean
---@field depth integer
---@field path integer[]
---@field expandable boolean
---@field expanded boolean
---@field value? integer copper: the stack's auction value (nil without a price)

---@class ComposeView
---@field mats ComposeLine[] reagents not in the mail
---@field crafted ComposeLine[] the crafted item when not in the mail
---@field send ComposeLine[] "Items to send"
---@field items table<integer, integer> what the mail gets, by item
---@field priced boolean a price source was given
---@field mailValue integer copper: the priced lines of "Items to send"
---@field unpriced integer lines in "Items to send" (with something in them) that have no price

-- "12g 30s 5c": copper as gold, silver and copper in the game's coin colours; zero units are left out ("16g", "1g 5c").
---@param copper integer
---@return string
function Model.MoneyText(copper)
    copper = math.max(math.floor(tonumber(copper) or 0), 0)
    local gold, silver, rest = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    if gold > 0 then parts[#parts + 1] = ("%d|cffffd100g|r"):format(gold) end
    if silver > 0 then parts[#parts + 1] = ("%d|cffc7c7cfs|r"):format(silver) end
    if rest > 0 or #parts == 0 then parts[#parts + 1] = ("%d|cffeda55fc|r"):format(rest) end
    return table.concat(parts, " ")
end

-- "+1g 2s" in green from 0 up, "-3s" in red below 0
---@param copper integer
---@return string
function Model.SignedMoneyText(copper)
    copper = math.floor(tonumber(copper) or 0)
    return (copper >= 0 and "|cff33ff33+" or "|cffff5555-") .. Model.MoneyText(math.abs(copper)) .. "|r"
end

-- The three sections of the compose window from the entries and the selection. With `priceOf` (copper per item, nil
-- without a price) every line gets `value`: what goes into the mail for "Items to send" lines, what the order needs
-- for the others; the view sums the mail's value.
---@param entries ComposeEntry[]
---@param selection table<string, integer>
---@param itemName fun(itemID: integer): string|nil
---@param mailableCounts table<integer, integer>
---@param priceOf? fun(itemID: integer): integer|nil
---@return ComposeView
function Model.ComposeView(entries, selection, itemName, mailableCounts, priceOf)
    local view = { mats = {}, crafted = {}, send = {}, items = {}, priced = priceOf ~= nil, mailValue = 0, unpriced = 0 }
    local priceCache = {}
    local function unitPrice(itemID)
        if not priceOf then return nil end
        if priceCache[itemID] == nil then priceCache[itemID] = priceOf(itemID) or false end
        return priceCache[itemID] or nil
    end
    local function line(key, itemID, category, count, need, have, recommended, entry, inSend)
        local price = unitPrice(itemID)
        local amount = inSend and count or need
        return { key = key, itemID = itemID, category = category, count = count, need = need, have = have, recommended = recommended,
            name = escape((itemName and itemName(itemID)) or addon.Locale.Format(addon.Text["Item #{id}"], { id = itemID })),
            depth = entry and entry.depth or 0, path = entry and entry.path or { itemID },
            expandable = entry and entry.expandable or false, expanded = entry and entry.expanded or false,
            value = price and amount > 0 and price * amount or nil }
    end
    local function addToMail(sendLine)
        if sendLine.count <= 0 then return end
        if sendLine.value then view.mailValue = view.mailValue + sendLine.value
        elseif priceOf then view.unpriced = view.unpriced + 1 end
    end
    -- the bags cap the mail per item over all lines that carry it
    local bagsLeftOf = {}
    local function take(itemID, wanted, have)
        if bagsLeftOf[itemID] == nil then bagsLeftOf[itemID] = have end
        local amount = math.min(wanted, bagsLeftOf[itemID])
        bagsLeftOf[itemID] = bagsLeftOf[itemID] - amount
        return amount
    end
    local known = {}
    for _, entry in ipairs(entries) do
        known[entry.key] = true
        local selected = selection[entry.key]
        if selected then
            local amount = take(entry.itemID, selected, entry.have)
            view.send[#view.send + 1] = line(entry.key, entry.itemID, entry.category, amount, entry.need, entry.have, entry.recommended, entry, true)
            addToMail(view.send[#view.send])
            if amount > 0 then view.items[entry.itemID] = (view.items[entry.itemID] or 0) + amount end
        else
            local section = entry.category == "mats" and view.mats or view.crafted
            section[#section + 1] = line(entry.key, entry.itemID, entry.category, entry.count, entry.need, entry.have, entry.recommended, entry)
        end
    end
    local others = {}
    for key in pairs(selection) do if not known[key] then others[#others + 1] = key end end
    table.sort(others)
    for _, key in ipairs(others) do
        local itemID = tonumber(key:match("^other:(%d+)$"))
        if itemID then
            local have = mailableCounts[itemID] or 0
            local amount = take(itemID, selection[key], have)
            view.send[#view.send + 1] = line(key, itemID, "other", amount, 0, have, false, nil, true)
            addToMail(view.send[#view.send])
            if amount > 0 then view.items[itemID] = (view.items[itemID] or 0) + amount end
        end
    end
    return view
end

------------------------------------------------------------------ reagent cost tree (Recipes tab)

---@class ReagentTreeLine
---@field key string "<itemID>" for the recipe's own reagents, "<parent key>><itemID>" for the lines under one
---@field itemID integer
---@field name string escaped
---@field depth integer
---@field need integer
---@field have integer what of the held count this line uses
---@field missing integer need - have
---@field covered boolean under a line held in full: shown, not counted in the totals
---@field expandable boolean a known recipe makes the item and the level is not too deep
---@field expanded boolean its reagents are shown under it
---@field buyValue integer|nil copper: missing x price (0 when nothing is missing, nil without a price)
---@field craftValue integer|nil copper: the sum of the lines under it (expanded lines only; nil when one has no price)
---@field value integer|nil copper: what the line costs as chosen (craftValue when expanded, else buyValue)

---@class ReagentTree
---@field lines ReagentTreeLine[] in display order, children right under their parent
---@field known boolean the catalog knows the recipe's reagents
---@field priced boolean a price source was given
---@field toBuy integer copper: missing x price over the counted lines that are not broken down
---@field unpriced integer counted lines with something missing and no price
---@field reagentValue integer|nil copper: the recipe's own reagents x quantity at the auction house (nil when one has no price)
---@field itemValue integer|nil copper: the crafted item x quantity (nil without an item or a price)
---@field produces integer|nil the crafted item

---@class ReagentTreeOptions
---@field heldCount? fun(itemID: integer): integer what I hold (bags and bank)
---@field itemName? fun(itemID: integer): string|nil
---@field priceOf? fun(itemID: integer): integer|nil copper per item
---@field me? string recipes this character knows are preferred for the breakdown

-- The reagents of a recipe for `quantity` crafts as a tree: the lines in `opened` (keys) are broken down into the
-- reagents of the recipe that makes their item, covering what the line is missing (its full need when nothing is
-- missing; those lines are `covered`). What I hold is used once over all lines, first line first. One item per craft.
---@param store table
---@param recipeID integer
---@param quantity integer|nil
---@param opened table<string, boolean>|nil
---@param options ReagentTreeOptions|nil
---@return ReagentTree
function Model.ReagentTree(store, recipeID, quantity, opened, options)
    options, opened = options or {}, opened or {}
    quantity = math.max(math.floor(tonumber(quantity) or 1), 1)
    local catalogEntry = store and recipeDetails(store, recipeID)
    local tree = { lines = {}, known = false, priced = options.priceOf ~= nil, toBuy = 0, unpriced = 0 }
    if not catalogEntry or type(catalogEntry.reagents) ~= "table" or #catalogEntry.reagents == 0 then return tree end
    tree.known = true
    local index, pool, prices = producerIndex(store), {}, {}
    local function held(itemID)
        if pool[itemID] == nil then
            pool[itemID] = math.max(math.floor(tonumber(options.heldCount and options.heldCount(itemID)) or 0), 0)
        end
        return pool[itemID]
    end
    local function price(itemID)
        if not options.priceOf then return nil end
        if prices[itemID] == nil then prices[itemID] = options.priceOf(itemID) or false end
        return prices[itemID] or nil
    end
    local function usable(reagents, path)
        local list = {}
        for _, reagent in ipairs(reagents or {}) do
            if type(reagent.itemID) == "number" and type(reagent.count) == "number" and reagent.count >= 1
                and not inPath(path, reagent.itemID) then
                list[#list + 1] = reagent
            end
        end
        return list
    end
    local add
    ---@return ReagentTreeLine
    add = function(itemID, need, depth, parentKey, path, covered)
        local key = parentKey and (parentKey .. ">" .. itemID) or tostring(itemID)
        local have = math.min(held(itemID), need)
        if not covered then pool[itemID] = pool[itemID] - have end
        local missing = need - have
        local unit = price(itemID)
        local line = { key = key, itemID = itemID, depth = depth, need = need, have = have, missing = missing, covered = covered,
            name = escape((options.itemName and options.itemName(itemID))
                or addon.Locale.Format(addon.Text["Item #{id}"], { id = itemID })),
            buyValue = missing == 0 and 0 or (unit and unit * missing) or nil, expandable = false, expanded = false }
        tree.lines[#tree.lines + 1] = line
        local childPath = { itemID }
        for _, pathItemID in ipairs(path) do childPath[#childPath + 1] = pathItemID end
        local makerID = depth < COMPOSE_MAX_DEPTH and Model.RecipeForItem(store, itemID, options.me, index)
        local maker = makerID and store.GetRecipe(makerID)
        local reagents = maker and usable(maker.reagents, childPath) or {}
        line.expandable = #reagents > 0
        if line.expandable and opened[key] then
            line.expanded = true
            local crafts = missing > 0 and missing or need
            local craftValue = 0
            for _, reagent in ipairs(reagents) do
                local child = add(reagent.itemID, crafts * reagent.count, depth + 1, key, childPath, covered or missing == 0)
                craftValue = (craftValue and child.value) and craftValue + child.value or nil
            end
            line.craftValue = craftValue
            line.value = missing == 0 and 0 or craftValue
        else
            line.value = line.buyValue
            if not covered and missing > 0 then
                if line.buyValue then tree.toBuy = tree.toBuy + line.buyValue elseif tree.priced then tree.unpriced = tree.unpriced + 1 end
            end
        end
        return line
    end
    local produces = catalogEntry.produces
    tree.produces = type(produces) == "number" and produces or nil
    local reagentValue = 0
    for _, reagent in ipairs(usable(catalogEntry.reagents, { produces })) do
        add(reagent.itemID, reagent.count * quantity, 0, nil, { produces }, false)
        local unit = price(reagent.itemID)
        reagentValue = (reagentValue and unit) and reagentValue + unit * reagent.count * quantity or nil
    end
    if tree.priced then
        tree.reagentValue = reagentValue
        local itemPrice = type(produces) == "number" and price(produces)
        tree.itemValue = itemPrice and itemPrice * quantity or nil
    end
    return tree
end

------------------------------------------------------------------ craft costs (Recipes table)

local MAX_REAGENT_COUNT = 1000

-- A recipe's reagents when every one has an item id and a whole count in 1..MAX_REAGENT_COUNT, else nil (catalog
-- entries come from peers).
---@param catalogEntry CatalogEntry|nil
---@return { itemID: integer, count: integer }[]|nil
local function pricedReagents(catalogEntry)
    local reagents = catalogEntry and catalogEntry.reagents
    if type(reagents) ~= "table" or #reagents == 0 then return nil end
    for _, reagent in ipairs(reagents) do
        local count = type(reagent) == "table" and reagent.count
        if type(reagent) ~= "table" or type(reagent.itemID) ~= "number" or type(count) ~= "number"
            or count < 1 or count > MAX_REAGENT_COUNT or count ~= math.floor(count) then
            return nil
        end
    end
    return reagents
end

---@class CraftCosts
---@field plain fun(recipeID: integer): integer|nil copper: the mats of one craft at their buy price (AH, else vendor)
---@field best fun(recipeID: integer): integer|nil copper: the mats of one craft, each at its cheapest way to get it
---@field bestItem fun(itemID: integer): integer|nil copper: the cheapest way to get one item

-- Craft costs for one table refresh; held items never count. `matPrice(itemID)` gives the AH and the vendor price.
-- Every price is asked once and every item's best cost worked out once (cached), whatever the number of recipes.
-- best: the cheapest of buying (AH or vendor) and of every guild catalog recipe that makes the item, each of its mats
-- again at its best, at most COMPOSE_MAX_DEPTH levels below the recipe. An item already being worked out higher up (a
-- loop, or a recipe that uses its own item) and an item at the depth limit count with their buy price only. A cached
-- value may come from such a cut-short path: it is then higher than the true best, never lower than a real way.
---@param store table
---@param matPrice fun(itemID: integer): integer|nil, integer|nil
---@return CraftCosts
function Model.CraftCosts(store, matPrice)
    local index = producerIndex(store)
    local ahPrices, vendorPrices, bestOf, inProgress = {}, {}, {}, {}
    local function pricesOf(itemID)
        if ahPrices[itemID] == nil then
            local ah, vendor = matPrice(itemID)
            ahPrices[itemID] = type(ah) == "number" and ah or false
            vendorPrices[itemID] = type(vendor) == "number" and vendor or false
        end
        return ahPrices[itemID] or nil, vendorPrices[itemID] or nil
    end
    local function plainPrice(itemID)
        local ah, vendor = pricesOf(itemID)
        return ah or vendor
    end
    local function buyPrice(itemID)
        local ah, vendor = pricesOf(itemID)
        if ah and vendor then return math.min(ah, vendor) end
        return ah or vendor
    end
    local bestItem
    local function recipeBest(catalogEntry, depth)
        local reagents = pricedReagents(catalogEntry)
        if not reagents then return nil end
        local total = 0
        for _, reagent in ipairs(reagents) do
            local unit = bestItem(reagent.itemID, depth)
            if not unit then return nil end
            total = total + unit * reagent.count
        end
        return total
    end
    bestItem = function(itemID, depth)
        if bestOf[itemID] ~= nil then return bestOf[itemID] or nil end
        if inProgress[itemID] or depth >= COMPOSE_MAX_DEPTH then return buyPrice(itemID) end
        inProgress[itemID] = true
        local best = buyPrice(itemID)
        for _, recipeID in ipairs(index[itemID] or {}) do
            local crafted = recipeBest(store.GetRecipe(recipeID), depth + 1)
            if crafted and (not best or crafted < best) then best = crafted end
        end
        inProgress[itemID] = nil
        bestOf[itemID] = best or false
        return best
    end
    local costs = {}
    function costs.plain(recipeID)
        local reagents = pricedReagents(recipeDetails(store, recipeID))
        if not reagents then return nil end
        local total = 0
        for _, reagent in ipairs(reagents) do
            local unit = plainPrice(reagent.itemID)
            if not unit then return nil end
            total = total + unit * reagent.count
        end
        return total
    end
    function costs.best(recipeID)
        local catalogEntry = recipeDetails(store, recipeID)
        local produces = catalogEntry and type(catalogEntry.produces) == "number" and catalogEntry.produces or nil
        if produces then inProgress[produces] = true end
        local total = recipeBest(catalogEntry, 1)
        if produces then inProgress[produces] = nil end
        return total
    end
    function costs.bestItem(itemID) return type(itemID) == "number" and bestItem(itemID, 0) or nil end
    return costs
end

------------------------------------------------------------------ recipe items board

-- "Bags x2", "Guild bank tab 3 x1": location label for the viewer's language (stored data holds only the location key)
---@param location string
---@param count integer
---@return string
function Model.LocationLabel(location, count)
    local Text = addon.Text
    local label
    if location == "bag" then label = Text["Bags"]
    elseif location == "bank" then label = Text["Bank"]
    elseif location == "reagent" then label = Text["Reagent bank"]
    elseif location == "mail" then label = Text["Mail"]
    elseif location == "auction" then label = Text["Auctions"]
    else label = addon.Locale.Format(Text["Guild bank tab {n}"], { n = tonumber(tostring(location):match("^gbank(%d)$")) or 0 }) end
    return label .. " x" .. tostring(count)
end

---@class OfferFilterState
---@field text? string
---@field myProfessionsOnly? boolean only items for my professions
---@field me? string

---@class OfferViewRow
---@field key string
---@field owner string raw
---@field ownerName string escaped
---@field itemID integer
---@field name string escaped
---@field icon any
---@field profession string|nil escaped
---@field locations string
---@field total integer
---@field dibs { who: string, whoRaw: string, t: integer, mine: boolean }[]
---@field dibCount integer
---@field mine boolean
---@field canDib boolean
---@field ownerRev integer

-- Everything that came from a peer (owner and dib holder names) is escaped; item names and icons come from THIS client,
-- and an id the client does not know or that is not a recipe item is not shown (a peer cannot list arbitrary things).
---@param store StoreModule
---@param state OfferFilterState
---@param itemClassFunction fun(itemID: integer): any, any, any classID, subclassID, icon (client item data, no loading)
---@param itemNameFunction? fun(itemID: integer): string|nil
---@return OfferViewRow[]
function Model.BuildOfferRows(store, state, itemClassFunction, itemNameFunction)
    local searchText = sortKey(state.text)
    local mySkillLines = {}
    local myRecord = store.GetCharacter(state.me or "")
    for professionKey, profession in pairs(myRecord and myRecord.professions or {}) do
        local canonicalKey = addon.Names.ProfessionKey(professionKey, profession)
        if type(canonicalKey) == "number" then mySkillLines[canonicalKey] = true end
    end
    local offerRows = {}
    for _, offerRow in ipairs(addon.Offers.List(state.me)) do
        local classID, subclassID, icon = itemClassFunction(offerRow.itemID)
        if classID == addon.Offers.RECIPE_CLASS then
            local skillLineID = addon.Offers.SUBCLASS_SKILL[subclassID]
            local keep = true
            if state.myProfessionsOnly and not (skillLineID and mySkillLines[skillLineID]) then keep = false end
            local itemName = escape((itemNameFunction and itemNameFunction(offerRow.itemID))
                or addon.Locale.Format(addon.Text["Item #{id}"], { id = offerRow.itemID }))
            local professionName = skillLineID and escape(addon.Names.Profession(skillLineID, { id = skillLineID })) or nil
            if keep and searchText ~= "" then
                keep = sortKey(itemName):find(searchText, 1, true) ~= nil or sortKey(offerRow.owner):find(searchText, 1, true) ~= nil
                    or (professionName ~= nil and sortKey(professionName):find(searchText, 1, true) ~= nil)
            end
            if keep then
                local locationLabels = {}
                for index, locationCount in ipairs(offerRow.locs) do
                    locationLabels[index] = Model.LocationLabel(locationCount.loc, locationCount.count)
                end
                local dibRows = {}
                for index, dibRow in ipairs(offerRow.dibs) do
                    dibRows[index] = { who = escape(dibRow.who), whoRaw = dibRow.who, t = dibRow.t, mine = dibRow.who == state.me }
                end
                offerRows[#offerRows + 1] = { key = offerRow.key, owner = offerRow.owner, ownerName = escape(offerRow.owner),
                    itemID = offerRow.itemID, name = itemName, icon = icon, profession = professionName,
                    locations = table.concat(locationLabels, ", "), total = offerRow.total, dibs = dibRows, dibCount = #dibRows,
                    mine = offerRow.mine, canDib = offerRow.owner ~= state.me, ownerRev = offerRow.ownerRev }
            end
        end
    end
    table.sort(offerRows, function(left, right)
        local leftProfession, rightProfession = sortKey(left.profession or ""), sortKey(right.profession or "")
        if leftProfession ~= rightProfession then return leftProfession < rightProfession end
        local leftName, rightName = sortKey(left.name), sortKey(right.name)
        if leftName ~= rightName then return leftName < rightName end
        if left.owner ~= right.owner then return left.owner < right.owner end
        return left.itemID < right.itemID
    end)
    return offerRows
end

------------------------------------------------------------------ dungeon keys and raid attunements

---@class AccessFilterState
---@field text? string
---@field me? string

---@class KeyHolderViewRow
---@field who string raw
---@field whoName string escaped short name
---@field locations string[]
---@field mine boolean

---@class KeyViewRow
---@field key integer the item id
---@field itemID integer
---@field name string escaped
---@field icon any
---@field instance string the instance it opens, viewer's language ("" when not known)
---@field holderCount integer
---@field holders KeyHolderViewRow[] sorted by name
---@field holderNames string escaped short names, comma separated
---@field mine boolean I hold it

-- escaped short names, comma separated
---@param playerNames string[]
---@return string
local function shortNameList(playerNames)
    local shortNames = {}
    for index, playerName in ipairs(playerNames) do shortNames[index] = escape(addon.Utility.ShortName(playerName) or playerName) end
    return table.concat(shortNames, ", ")
end

-- One row per key somebody in the guild holds, plus one per listed key nobody holds (holder count 0). Holder names
-- come from peers and are escaped; the item name, icon and class come from THIS client, and an id this client does not
-- take for a key is not shown (a peer cannot list arbitrary items).
---@param state AccessFilterState
---@param itemClassFunction fun(itemID: integer): any, any, any classID, subclassID, icon
---@param itemNameFunction? fun(itemID: integer): string|nil
---@return KeyViewRow[]
function Model.BuildKeyRows(state, itemClassFunction, itemNameFunction)
    local Access = addon.Access
    local searchText = sortKey(state.text)
    local keyRows = {}
    local holdersByItem = Access.KeyHolders()
    for itemID in pairs(Access.KEYS) do holdersByItem[itemID] = holdersByItem[itemID] or {} end
    for itemID, holderRows in pairs(holdersByItem) do
        local classID, _, icon = itemClassFunction(itemID)
        if Access.IsKey(itemID, classID) then
            local itemName = escape((itemNameFunction and itemNameFunction(itemID))
                or addon.Locale.Format(addon.Text["Item #{id}"], { id = itemID }))
            local instanceName = escape(Access.InstanceName(Access.KEYS[itemID]) or "")
            local holders, holderNames, mine = {}, {}, false
            for index, holderRow in ipairs(holderRows) do
                local isMine = holderRow.who == state.me
                if isMine then mine = true end
                holders[index] = { who = holderRow.who, whoName = escape(addon.Utility.ShortName(holderRow.who) or holderRow.who),
                    locations = holderRow.locations, mine = isMine }
                holderNames[index] = holderRow.who
            end
            local holderText = shortNameList(holderNames)
            local keep = searchText == "" or sortKey(itemName):find(searchText, 1, true) ~= nil
                or sortKey(instanceName):find(searchText, 1, true) ~= nil or sortKey(holderText):find(searchText, 1, true) ~= nil
            if keep then
                keyRows[#keyRows + 1] = { key = itemID, itemID = itemID, name = itemName, icon = icon, instance = instanceName,
                    holderCount = #holders, holders = holders, holderNames = holderText, mine = mine }
            end
        end
    end
    return keyRows
end

-- Whom a key row's whisper goes to: the first holder who is not me (nil when only I hold it).
---@param keyRow KeyViewRow
---@param myName string|nil
---@return string|nil raw player name
function Model.KeyContact(keyRow, myName)
    for _, holder in ipairs(keyRow and keyRow.holders or {}) do
        if holder.who ~= myName then return holder.who end
    end
    return nil
end

---@class AttunementViewRow
---@field key string attunement key
---@field name string instance name, viewer's language
---@field icon any
---@field attunedCount integer
---@field attuned string escaped short names of who holds it
---@field attunedRaw string[]
---@field missingCount integer
---@field missing string escaped short names of who is known not to hold it
---@field mine boolean|nil I hold it (nil: not known)

-- One row per attunement, always all of them (also with nobody attuned yet), so the list shows what can be tracked.
---@param state AccessFilterState
---@param itemClassFunction? fun(itemID: integer): any, any, any classID, subclassID, icon
---@return AttunementViewRow[]
function Model.BuildAttunementRows(state, itemClassFunction)
    local Access = addon.Access
    local searchText = sortKey(state.text)
    local statusByKey = Access.AttunementStatus()
    local myRecord = state.me and Access.Get(state.me)
    local attunementRows = {}
    for _, attunement in ipairs(Access.ATTUNEMENTS) do
        local status = statusByKey[attunement.key]
        local instanceName = escape(Access.InstanceName(attunement.instance) or attunement.key)
        local attunedText, missingText = shortNameList(status.yes), shortNameList(status.no)
        local keep = searchText == "" or sortKey(instanceName):find(searchText, 1, true) ~= nil
            or sortKey(attunedText):find(searchText, 1, true) ~= nil or sortKey(missingText):find(searchText, 1, true) ~= nil
        if keep then
            local icon = attunement.icon
            if attunement.item and itemClassFunction then icon = select(3, itemClassFunction(attunement.item)) or icon end
            local mine = nil
            if myRecord and myRecord.att[attunement.key] ~= nil then mine = myRecord.att[attunement.key] end
            attunementRows[#attunementRows + 1] = { key = attunement.key, name = instanceName, icon = icon,
                attunedCount = #status.yes, attuned = attunedText, attunedRaw = status.yes, missingCount = #status.no,
                missing = missingText, mine = mine }
        end
    end
    return attunementRows
end

------------------------------------------------------------------ faction standings

---@class ReputationFilterState
---@field text? string free-text search
---@field me? string
---@field faction? integer only this faction (nil: all)

---@class ReputationLookups
---@field factionName? fun(factionID: integer): string|nil the faction's name in the viewer's client
---@field standingLabel? fun(standing: integer): string|nil the client's label of a standing

---@class ReputationViewRow
---@field key string owner .. "#" .. faction id
---@field factionID integer
---@field name string faction name, viewer's language
---@field icon string
---@field who string raw owner name
---@field playerName string escaped short name
---@field standing integer 1 Hated .. 8 Exalted
---@field standingLabel string
---@field standingRank number sorts by level, then progress
---@field progress integer
---@field size integer
---@field progressText string "4200/12000"
---@field updated integer the record's revision (server time of its last shared change)
---@field mine boolean

-- this addon's standing labels in the viewer's language, used when the client has none (index = standing)
---@return string[]
local function standingLabels()
    local Text = addon.Text
    return { Text["Hated"], Text["Hostile"], Text["Unfriendly"], Text["Neutral"], Text["Friendly"], Text["Honored"],
        Text["Revered"], Text["Exalted"] }
end

-- The label of a standing in the viewer's language: the client's own label, else this addon's translation.
---@param standing integer
---@param lookups? ReputationLookups
---@return string
function Model.StandingLabel(standing, lookups)
    local label = lookups and lookups.standingLabel and lookups.standingLabel(standing)
    if type(label) == "string" and label ~= "" then return label end
    return standingLabels()[standing] or tostring(standing)
end

-- The faction's name in the viewer's language: the client's name, else the English name of the hint data.
---@param factionID integer
---@param lookups? ReputationLookups
---@return string
function Model.FactionName(factionID, lookups)
    local name = lookups and lookups.factionName and lookups.factionName(factionID)
    if type(name) == "string" and name ~= "" then return name end
    local faction = addon.FactionHints.Faction(factionID)
    return faction and faction.name or ("#" .. tostring(factionID))
end

-- One row per member and faction over every known record. Owner names come from peers and are escaped; faction names
-- and standing labels from this client or this addon. The search matches every word in faction (also its English
-- name), player and standing.
---@param state ReputationFilterState
---@param lookups? ReputationLookups
---@return ReputationViewRow[]
function Model.BuildReputationRows(state, lookups)
    local FactionHints = addon.FactionHints
    local searchWords = Model.SearchWords(state.text)
    local factionNames = {}
    local reputationRows = {}
    for owner, reputationRecord in pairs(addon.Store.db.rep) do
        local playerName = escape(addon.Utility.ShortName(owner) or owner)
        for factionID, standing in pairs(reputationRecord.f) do
            local faction = FactionHints.Faction(factionID)
            if faction and (state.faction == nil or state.faction == factionID) then
                factionNames[factionID] = factionNames[factionID] or escape(Model.FactionName(factionID, lookups))
                local standingLabel = escape(Model.StandingLabel(standing.s, lookups))
                if Model.MatchesWords(searchWords, { factionNames[factionID], faction.name, playerName, standingLabel }) then
                    reputationRows[#reputationRows + 1] = { key = owner .. "#" .. factionID, factionID = factionID,
                        name = factionNames[factionID], icon = faction.icon, who = owner, playerName = playerName,
                        standing = standing.s, standingLabel = standingLabel,
                        standingRank = standing.s + (standing.m > 0 and standing.v / standing.m or 0) * 0.999,
                        progress = standing.v, size = standing.m, progressText = standing.v .. "/" .. standing.m,
                        updated = reputationRecord.rev, mine = owner == state.me }
                end
            end
        end
    end
    return reputationRows
end

---@class FactionChoice
---@field id integer
---@field name string escaped

-- The factions somebody in the guild has a standing with, sorted by name (the faction filter dropdown).
---@param lookups? ReputationLookups
---@return FactionChoice[]
function Model.ReputationFactions(lookups)
    local seen, factionChoices = {}, {}
    for _, reputationRecord in pairs(addon.Store.db.rep) do
        for factionID in pairs(reputationRecord.f) do
            if not seen[factionID] and addon.FactionHints.Faction(factionID) then
                seen[factionID] = true
                factionChoices[#factionChoices + 1] = { id = factionID, name = escape(Model.FactionName(factionID, lookups)), key = factionID }
            end
        end
    end
    table.sort(factionChoices, byNameThenKey)
    return factionChoices
end

---@class ProfessionLevelViewRow
---@field key string "<owner>#<canonical profession key>"
---@field who string the stored player key
---@field playerName string short name, escaped
---@field professionKey integer|string canonical profession key (Names.ProfessionKey)
---@field profession string display name, viewer's language, escaped
---@field rank integer
---@field max integer
---@field recipeCount integer
---@field level integer|nil character level
---@field mine boolean

---@class ProfessionLevelFilterState
---@field text? string search words
---@field me? string
---@field players? table<string, boolean> player keys to show (none of them present: no player filter)
---@field professions? table<integer|string, boolean> canonical profession keys to show (none present: no filter)

-- Calls visit(owner, characterRecord, canonicalKey, profession) for every stored profession of every character.
---@param store table
---@param visit fun(owner: string, characterRecord: table, canonicalKey: integer|string, profession: table)
local function eachStoredProfession(store, visit)
    for owner, characterRecord in pairs(store.db.chars) do
        if type(characterRecord.professions) == "table" then
            for professionKey, profession in pairs(characterRecord.professions) do
                if type(profession) == "table" then
                    visit(owner, characterRecord, addon.Names.ProfessionKey(professionKey, profession), profession)
                end
            end
        end
    end
end

-- One row per character and profession with the skill rank, its cap and the number of known recipes. Player names come
-- from peers and are escaped; profession names from Names.Profession (viewer's language). The search matches every word
-- in player and profession.
---@param store table
---@param state ProfessionLevelFilterState
---@return ProfessionLevelViewRow[]
function Model.BuildProfessionLevelRows(store, state)
    local presentPlayers, presentProfessions = {}, {}
    eachStoredProfession(store, function(owner, _, canonicalKey)
        presentPlayers[owner], presentProfessions[canonicalKey] = true, true
    end)
    local players, professions = liveFilter(state.players, presentPlayers), liveFilter(state.professions, presentProfessions)
    local searchWords = Model.SearchWords(state.text)
    local professionNames = {}
    local levelRows = {}
    eachStoredProfession(store, function(owner, characterRecord, canonicalKey, profession)
        if (players and not players[owner]) or (professions and not professions[canonicalKey]) then return end
        professionNames[canonicalKey] = professionNames[canonicalKey] or escape(addon.Names.Profession(canonicalKey, profession))
        local playerName = escape(addon.Utility.ShortName(owner) or owner)
        if not Model.MatchesWords(searchWords, { playerName, professionNames[canonicalKey] }) then return end
        levelRows[#levelRows + 1] = { key = owner .. "#" .. tostring(canonicalKey), who = owner, playerName = playerName,
            professionKey = canonicalKey, profession = professionNames[canonicalKey],
            rank = tonumber(profession.rank) or 0, max = tonumber(profession.max) or 0,
            recipeCount = type(profession.recipes) == "table" and addon.Utility.Count(profession.recipes) or 0,
            level = tonumber(characterRecord.level), mine = owner == state.me }
    end)
    return levelRows
end

---@class ProfessionLevelChoice
---@field key string|integer player key or canonical profession key
---@field name string escaped
---@field count integer rows behind the choice

-- The players and professions present in the stored characters, each sorted by name (the two filter dropdowns).
---@param store table
---@return { players: ProfessionLevelChoice[], professions: ProfessionLevelChoice[] }
function Model.ProfessionLevelChoices(store)
    local playerByKey, professionByKey = {}, {}
    local playerChoices, professionChoices = {}, {}
    eachStoredProfession(store, function(owner, _, canonicalKey, profession)
        local playerChoice = playerByKey[owner]
        if not playerChoice then
            playerChoice = { key = owner, name = escape(addon.Utility.ShortName(owner) or owner), count = 0 }
            playerByKey[owner] = playerChoice
            playerChoices[#playerChoices + 1] = playerChoice
        end
        playerChoice.count = playerChoice.count + 1
        local professionChoice = professionByKey[canonicalKey]
        if not professionChoice then
            professionChoice = { key = canonicalKey, name = escape(addon.Names.Profession(canonicalKey, profession)), count = 0 }
            professionByKey[canonicalKey] = professionChoice
            professionChoices[#professionChoices + 1] = professionChoice
        end
        professionChoice.count = professionChoice.count + 1
    end)
    table.sort(playerChoices, byNameThenKey)
    table.sort(professionChoices, byNameThenKey)
    return { players = playerChoices, professions = professionChoices }
end

---@class FactionHintLine
---@field standing integer
---@field label string standing label, viewer's language
---@field text string hint text, viewer's language
---@field state "reached"|"next"|"later" relative to the given standing (nil standing: every line "later")
---@field items integer[]

-- The hint lines of a faction for the tooltip, marked against a player's standing.
---@param factionID integer
---@param standing integer|nil
---@param languageCode string|nil
---@param lookups? ReputationLookups
---@return FactionHintLine[]
function Model.FactionHintLines(factionID, standing, languageCode, lookups)
    local FactionHints = addon.FactionHints
    local faction = FactionHints.Faction(factionID)
    local nextHint = FactionHints.NextHint(factionID, standing)
    local hintLines = {}
    for _, hint in ipairs(faction and faction.hints or {}) do
        local state = "later"
        if standing and hint.standing <= standing then state = "reached" elseif hint == nextHint and standing then state = "next" end
        hintLines[#hintLines + 1] = { standing = hint.standing, label = Model.StandingLabel(hint.standing, lookups),
            text = FactionHints.HintText(hint, languageCode), state = state, items = hint.items or {} }
    end
    return hintLines
end

------------------------------------------------------------------ craft and whisper from lists

---@alias CraftRefusal "unknown"|"noprof"

-- The own profession that holds recipeID, as an OwnProfessions row (spellName/spells for CastMacro), or nil and why:
-- "unknown" (I do not know the recipe), "noprof" (my record has it, but the profession is not in my live spellbook).
---@param store StoreModule
---@param myName string|nil
---@param recipeID integer
---@param liveProfessions PlayerProfession[]|nil
---@return OwnProfessionRow|nil
---@return CraftRefusal|nil
function Model.CraftTarget(store, myName, recipeID, liveProfessions)
    local myRecord = store.GetCharacter(myName or "")
    local canonicalKey
    for professionKey, profession in pairs(myRecord and myRecord.professions or {}) do
        if profession.recipes and profession.recipes[recipeID] then canonicalKey = addon.Names.ProfessionKey(professionKey, profession) break end
    end
    if not canonicalKey then return nil, "unknown" end
    for _, professionRow in ipairs(Model.OwnProfessions(store, myName, liveProfessions)) do
        if professionRow.key == canonicalKey and type(professionRow.spellName) == "string" and professionRow.spellName ~= "" then
            return professionRow
        end
    end
    return nil, "noprof"
end

-- Whom an icon click on an order row whispers: the requester, or on my own order the first claimer (nil: nobody but me).
---@param orderRow OrderRow
---@param myName string|nil
---@return string|nil
function Model.OrderContact(orderRow, myName)
    if orderRow.requester ~= myName then return orderRow.requester end
    for _, crafter in ipairs(orderRow.claimersRaw or orderRow.claimers or {}) do
        if crafter ~= myName then return crafter end
    end
    return nil
end

-- Whom an icon click on a recipe row whispers: the first crafter (Store.Crafters order: highest rank) who is not me.
---@param crafters (CrafterRow|string)[]|nil
---@param myName string|nil
---@return string|nil
function Model.RecipeContact(crafters, myName)
    for _, crafter in ipairs(crafters or {}) do
        local crafterName = type(crafter) == "table" and crafter.name or crafter
        if crafterName ~= myName then return crafterName end
    end
    return nil
end

------------------------------------------------------------------ craft cooldowns (Misc Items, Cooldowns mode)

-- Short time left for a tile, like an action button: "2d", "5h", "12m", "40s".
---@param seconds number
---@return string
function Model.FormatCooldownShort(seconds)
    if seconds >= 86400 then return math.floor(seconds / 86400) .. "d" end
    if seconds >= 3600 then return math.floor(seconds / 3600) .. "h" end
    if seconds >= 60 then return math.ceil(seconds / 60) .. "m" end
    return math.max(math.ceil(seconds), 0) .. "s"
end

-- Time left for a tooltip: "2d 4h", "3h 12m", "12:30".
---@param seconds number
---@return string
function Model.FormatCooldownLong(seconds)
    seconds = math.max(math.floor(seconds + 0.5), 0)
    if seconds >= 86400 then return ("%dd %dh"):format(math.floor(seconds / 86400), math.floor(seconds % 86400 / 3600)) end
    if seconds >= 3600 then return ("%dh %dm"):format(math.floor(seconds / 3600), math.floor(seconds % 3600 / 60)) end
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

---@class CooldownLookups
---@field isOnline? fun(playerName: string): boolean|nil
---@field spellName? fun(spellID: integer): string|nil
---@field itemName? fun(itemID: integer): string|nil
---@field itemIcon? fun(itemID: integer): any

-- The craft's name in the viewer's language: "Transmute" for the shared transmute cooldown, else the recipe's or the
-- crafted item's name from this client, else the English name from the data file.
---@param group CraftCooldownGroup
---@param lookups? CooldownLookups
---@return string
function Model.CooldownGroupName(group, lookups)
    lookups = lookups or {}
    if group.key == "transmute" then return addon.Text["Transmute"] end
    local name = #group.recipes == 1 and lookups.spellName and lookups.spellName(group.recipes[1])
    name = name or (lookups.itemName and lookups.itemName(group.produces))
    return escape(name or group.name)
end

---@alias CooldownState "ready"|"cooling"|"unknown"

---@class CooldownCrafter
---@field who string raw player name
---@field playerName string escaped short name
---@field state CooldownState
---@field readyAt? integer my clock; nil when unknown
---@field remaining number seconds left (0 unless cooling)
---@field estimated boolean the ready time comes from a seen cast, not from the game's cooldown
---@field seen? integer my clock when the record was last received or read
---@field online boolean
---@field mine boolean

---@class CooldownTile
---@field key string group key (expanded tiles: group key .. "#" .. player)
---@field group CraftCooldownGroup
---@field name string escaped craft name, viewer's language
---@field profession string profession label, viewer's language
---@field icon any
---@field crafters CooldownCrafter[] best first
---@field best? CooldownCrafter whom a click whispers: online, not me, the best state
---@field readyCount integer crafters ready right now
---@field state "ready"|"cooling"|"unknown"|"none"
---@field remaining number seconds until the soonest crafter is ready (cooling tiles)
---@field duration number the length of the shown cooldown (for the sweep)
---@field estimated boolean the shown cooldown is an estimate
---@field mine boolean I am one of the crafters

local STATE_RANK = { ready = 0, unknown = 1, cooling = 2 }

---@param left CooldownCrafter
---@param right CooldownCrafter
---@return boolean
local function crafterOrder(left, right)
    if left.online ~= right.online then return left.online end
    if left.state ~= right.state then return STATE_RANK[left.state] < STATE_RANK[right.state] end
    if left.state == "cooling" and left.remaining ~= right.remaining then return left.remaining < right.remaining end
    return left.playerName < right.playerName
end

-- One tile per timegated craft, in the data file's order. Crafters are everyone whose synced recipes contain the craft,
-- plus everyone whose cooldown record lists it (item groups: whoever holds the item). Names come from peers and are
-- escaped; craft names and icons come from this client.
---@param state { text?: string, me?: string, now: integer }
---@param lookups? CooldownLookups
---@return CooldownTile[]
function Model.BuildCooldownTiles(state, lookups)
    lookups = lookups or {}
    local CraftCooldowns, database = addon.CraftCooldowns, addon.Store.db
    local now, searchWords = state.now, Model.SearchWords(state.text)
    local groupsByCharacter = {}
    for playerName, characterRecord in pairs(database.chars) do groupsByCharacter[playerName] = CraftCooldowns.GroupsOfCharacter(characterRecord) end
    local tiles = {}
    for _, group in ipairs(CraftCooldowns.GROUPS) do
        local crafterNames = {}
        for playerName, groups in pairs(groupsByCharacter) do if groups[group.key] then crafterNames[playerName] = true end end
        for playerName, cooldownRecord in pairs(database.cds) do
            if cooldownRecord.c[group.key] ~= nil then crafterNames[playerName] = true end
        end
        local crafters, readyCount, mine, allNames = {}, 0, false, {}
        for playerName in pairs(crafterNames) do
            local cooldownRecord = database.cds[playerName]
            local readyAt = cooldownRecord and cooldownRecord.c[group.key]
            local crafterState = readyAt == nil and "unknown" or (readyAt <= now and "ready") or "cooling"
            local isMine = playerName == state.me
            local crafter = { who = playerName, playerName = escape(addon.Utility.ShortName(playerName) or playerName),
                state = crafterState, readyAt = readyAt, remaining = crafterState == "cooling" and readyAt - now or 0,
                estimated = cooldownRecord and cooldownRecord.e[group.key] == true or false,
                seen = cooldownRecord and cooldownRecord.seen, mine = isMine,
                online = isMine or (lookups.isOnline and lookups.isOnline(playerName) == true) or false }
            if crafterState == "ready" then readyCount = readyCount + 1 end
            if isMine then mine = true end
            crafters[#crafters + 1] = crafter
            allNames[#allNames + 1] = crafter.playerName
        end
        table.sort(crafters, crafterOrder)
        local name = Model.CooldownGroupName(group, lookups)
        local profession = escape(addon.Names.Profession(group.skillLine))
        if Model.MatchesWords(searchWords, { name, group.name, profession, table.concat(allNames, " ") }) then
            local tile = { key = group.key, group = group, name = name, profession = profession, crafters = crafters,
                readyCount = readyCount, mine = mine, remaining = 0, duration = group.fallback, estimated = false,
                icon = lookups.itemIcon and lookups.itemIcon(group.produces) or nil }
            for _, crafter in ipairs(crafters) do
                if crafter.online and not crafter.mine then tile.best = crafter break end
            end
            if #crafters == 0 then tile.state = "none"
            elseif readyCount > 0 then tile.state = "ready"
            else
                -- the soonest cooldown among the crafters (online ones first: they are the ones who can be asked)
                local soonest
                for _, crafter in ipairs(crafters) do
                    if crafter.state == "cooling" and (not soonest or (crafter.online and not soonest.online)
                        or (crafter.online == soonest.online and crafter.remaining < soonest.remaining)) then
                        soonest = crafter
                    end
                end
                if soonest then
                    tile.state, tile.remaining, tile.estimated = "cooling", soonest.remaining, soonest.estimated
                    tile.duration = math.max(group.fallback, soonest.remaining)
                else
                    tile.state = "unknown"
                end
            end
            tiles[#tiles + 1] = tile
        end
    end
    return tiles
end

-- One tile per crafter instead of one per craft (the grid's "every crafter" view), crafters in the same order.
---@param tiles CooldownTile[]
---@return CooldownTile[]
function Model.ExpandCooldownTiles(tiles)
    local expanded = {}
    for _, tile in ipairs(tiles) do
        for _, crafter in ipairs(tile.crafters) do
            local crafterState = crafter.state
            expanded[#expanded + 1] = { key = tile.key .. "#" .. crafter.who, group = tile.group, name = tile.name,
                profession = tile.profession, icon = tile.icon, crafters = { crafter },
                best = (crafter.online and not crafter.mine) and crafter or nil, readyCount = crafterState == "ready" and 1 or 0,
                state = crafterState, remaining = crafter.remaining, estimated = crafter.estimated, mine = crafter.mine,
                duration = math.max(tile.group.fallback, crafter.remaining), crafter = crafter }
        end
    end
    return expanded
end

-- Text inserted into a whisper. link: a hyperlink built by THIS client (Api.RecipeLink), else the recipe name as plain
-- "[Name]" with every "|" and bracket removed, so text a peer sent can never become a link or escape code in chat.
---@param link string|nil
---@param plainName any
---@param quantity? integer
---@return string
function Model.ChatText(link, plainName, quantity)
    local chatText = link
    if type(chatText) ~= "string" or chatText == "" then
        chatText = "[" .. addon.Utility.ChatSafe(plainName or "?") .. "]"
    end
    if quantity and quantity > 1 then chatText = chatText .. " x" .. quantity end
    return chatText
end

------------------------------------------------------------------ member builds (live build, one viewer)

-- The "member builds" button (bottom left of the window) is for one maintainer character only. The repository is
-- public and holds no real character names, so the name is kept as a hash (djb2 of the lower-case name without realm).
-- Not a secret or a security boundary: the list only shows what this client already received.
Model.BUILD_VIEWER_HASHES = { [3558222112] = true }

-- djb2 (mod 2^32) of `text`
---@param text string
---@return integer
function Model.NameHash(text)
    local hash = 5381
    for index = 1, #text do hash = (hash * 33 + text:byte(index)) % 4294967296 end
    return hash
end

-- Whether `playerName` ("Name" or "Name-Realm") may see the member builds button.
---@param playerName any
---@return boolean
function Model.IsBuildViewer(playerName)
    if type(playerName) ~= "string" or playerName == "" then return false end
    local shortName = (playerName:match("^([^%-]+)") or playerName):lower():match("^%s*(.-)%s*$")
    return Model.BUILD_VIEWER_HASHES[Model.NameHash(shortName)] == true
end

---@class MemberBuildRow
---@field name string escaped player name
---@field ver string|nil the build from their last HELLO this session (nil: none seen, e.g. a build before 1.0.1)
---@field t integer last time a message from them arrived (or their HELLO)
---@field messages integer messages from them in the trace

-- Everyone who sent me an addon message (the trace's "in" entries, newest first as Trace.List gives them) and the build
-- each one announced (Channel.PeerVersions rows), most recent first. Pure.
---@param inboundEntries table[] TraceEntry list (dir "in")
---@param versionRows table[] { name, ver, t }
---@return MemberBuildRow[]
function Model.MemberBuilds(inboundEntries, versionRows)
    local byName, rows = {}, {}
    local function rowFor(playerName)
        local row = byName[playerName]
        if not row then
            row = { name = escape(playerName), t = 0, messages = 0 }
            byName[playerName] = row; rows[#rows + 1] = row
        end
        return row
    end
    for _, traceEntry in ipairs(inboundEntries or {}) do
        if type(traceEntry) == "table" and type(traceEntry.peer) == "string" and traceEntry.peer ~= "" then
            local row = rowFor(traceEntry.peer)
            row.messages = row.messages + 1
            if type(traceEntry.t) == "number" and traceEntry.t > row.t then row.t = traceEntry.t end
        end
    end
    for _, versionRow in ipairs(versionRows or {}) do
        if type(versionRow) == "table" and type(versionRow.name) == "string" and versionRow.name ~= "" then
            local row = rowFor(versionRow.name)
            row.ver = type(versionRow.ver) == "string" and escape(versionRow.ver) or nil
            if type(versionRow.t) == "number" and versionRow.t > row.t then row.t = versionRow.t end
        end
    end
    table.sort(rows, function(left, right)
        if left.t ~= right.t then return left.t > right.t end
        return left.name < right.name
    end)
    return rows
end

------------------------------------------------------------------ recipe discovery (Discovery.lua)

-- "Undercity 70.4, 57.9" (map name from the viewer's client), or "" when the place is not known
---@param place DiscoveryPlace|nil
---@param mapNameFunction? fun(mapID: integer): string|nil
---@return string escaped
function Model.PlaceText(place, mapNameFunction)
    if not place or not place.m then return "" end
    local mapName = (mapNameFunction and mapNameFunction(place.m)) or addon.Locale.Format(addon.Text["Map #{id}"], { id = place.m })
    if place.x and place.y then return escape(("%s %.1f, %.1f"):format(mapName, place.x, place.y)) end
    return escape(mapName)
end

-- One text per source, for a viewer: "Trainer Arthur Moore (Undercity 70.4, 57.9), skill 20". npc names are the finder's
-- (their client's language), escaped.
---@param source DiscoverySource
---@param itemNameFunction? fun(itemID: integer): string|nil
---@param mapNameFunction? fun(mapID: integer): string|nil
---@return string escaped
function Model.SourceText(source, itemNameFunction, mapNameFunction)
    local Text, Format = addon.Text, addon.Locale.Format
    local kind, text = source.kind, nil
    if kind == "t" or kind == "v" then
        local npcName = source.place and source.place.n and escape(source.place.n) or ("#" .. tostring(source.ref))
        text = Format(kind == "t" and Text["Trainer {name}"] or Text["Vendor {name}"], { name = npcName })
    elseif kind == "i" then
        local itemName = itemNameFunction and itemNameFunction(source.ref)
        text = Format(Text["Recipe item {name}"], { name = itemName and escape(itemName) or ("#" .. tostring(source.ref)) })
    elseif kind == "d" then
        local sourceName = source.place and source.place.n and escape(source.place.n)
        if source.from == "f" then text = Text["Fished up"]
        elseif source.from == "o" then
            text = sourceName and Format(Text["Found in {name}"], { name = sourceName }) or Text["Found in an object"]
        else
            text = Format(Text["Drops from {name}"], { name = sourceName or ("#" .. tostring(source.fromID)) })
        end
    elseif kind == "g" then
        text = Text["Learned elsewhere (quest or other)"]
    else
        return Format(Text["Known by {names}"], { names = table.concat(escapeAll(source.names or {}), ", ") })
    end
    local placeText = Model.PlaceText(source.place, mapNameFunction)
    if placeText ~= "" then text = text .. " (" .. placeText .. ")" end
    if source.l then text = text .. ", " .. Format(Text["skill {skill}"], { skill = source.l }) end
    return text
end

-- The source texts of a recipe (Discovery.Sources), without the "known by" line.
---@param store StoreModule
---@param recipeID integer
---@param itemNameFunction? fun(itemID: integer): string|nil
---@param mapNameFunction? fun(mapID: integer): string|nil
---@return string[] escaped
function Model.RecipeSourceLines(store, recipeID, itemNameFunction, mapNameFunction)
    local lines = {}
    for _, source in ipairs(addon.Discovery.Sources(store, recipeID)) do
        if source.kind ~= "k" then lines[#lines + 1] = Model.SourceText(source, itemNameFunction, mapNameFunction) end
    end
    return lines
end

Model.REQUEST_ROW_PANEL_WIDTH = 304

-- The request row at the bottom of the Recipes detail panel, left to right: quantity box, note box, Request icon and,
-- with Auctionator, the two buy-list icons. The icons sit at the panel's right edge and the note box takes the room
-- left between them and the quantity box.
-- Returns { key = { x, width } } with x from the panel's left edge, in drawing order under `order`.
---@param withBuyButtons boolean
---@return table<string, { x: number, width: number }>|{ order: string[] }
function Model.RequestRowLayout(withBuyButtons)
    local iconSize, edgeGap, iconGap, noteGap = 22, 4, 6, 8
    local order = withBuyButtons and { "quantity", "note", "request", "buyItem", "buyMats" } or { "quantity", "note", "request" }
    local layout = { order = order, quantity = { x = 6, width = 30 } }
    local right = Model.REQUEST_ROW_PANEL_WIDTH - edgeGap
    for index = #order, 3, -1 do
        right = right - iconSize
        layout[order[index]] = { x = right, width = iconSize }
        right = right - (index == 3 and noteGap or iconGap)
    end
    local noteX = layout.quantity.x + layout.quantity.width + 12
    layout.note = { x = noteX, width = right - noteX }
    return layout
end

-- The lines that fit in `room` lines: all of them, or the first ones and a last line from moreText(hidden count).
---@param lines string[]
---@param room integer
---@param moreText fun(hiddenCount: integer): string
---@return string[]
function Model.FitLines(lines, room, moreText)
    if room < 1 then return {} end
    if #lines <= room then return lines end
    local shown = {}
    for position = 1, room - 1 do shown[position] = lines[position] end
    shown[#shown + 1] = moreText(#lines - (room - 1))
    return shown
end

---@class FoundRecipeRow
---@field key string
---@field recipeID integer
---@field name string escaped recipe name
---@field icon? integer|string
---@field profession string escaped
---@field source string escaped source text
---@field finder string escaped
---@field finderRaw string
---@field place string escaped
---@field at integer
---@field when string

-- The Misc Items "Found recipes" rows: every found fact of the guild, newest first; `text` keeps the rows whose recipe,
-- profession, source, finder or place contain every word.
---@param store StoreModule
---@param text string|nil
---@param itemNameFunction? fun(itemID: integer): string|nil
---@param mapNameFunction? fun(mapID: integer): string|nil
---@param timeAgoFunction? fun(timestamp: integer): string
---@return FoundRecipeRow[]
function Model.FoundRecipeRows(store, text, itemNameFunction, mapNameFunction, timeAgoFunction)
    local rows, searchWords = {}, {}
    for word in addon.Utility.SearchKey(text or ""):gmatch("%S+") do searchWords[#searchWords + 1] = word end
    for _, historyRow in ipairs(addon.Discovery.History()) do
        local details = recipeDetails(store, historyRow.recipeID)
        local indexEntry = addon.RecipeIndex and addon.RecipeIndex.Get(historyRow.recipeID)
        local professionID = indexEntry and addon.RecipeIndex.Profession(indexEntry.s)
        local sourceText = Model.SourceText({ kind = historyRow.kind, ref = historyRow.ref, l = historyRow.l,
            from = historyRow.from, fromID = historyRow.fromID,
            place = historyRow.place and { n = historyRow.place.n } }, itemNameFunction, mapNameFunction)
        local row = { key = historyRow.finder .. "#" .. historyRow.key, recipeID = historyRow.recipeID,
            name = recipeName(store, historyRow.recipeID), icon = details and details.icon,
            profession = professionID and escape(addon.Names.Profession(professionID)) or "",
            source = sourceText, finder = escape(historyRow.finder), finderRaw = historyRow.finder,
            place = Model.PlaceText(historyRow.place, mapNameFunction), at = historyRow.at,
            when = timeAgoFunction and timeAgoFunction(historyRow.at) or "" }
        local haystack = addon.Utility.SearchKey(table.concat({ row.name, row.profession, row.source, row.finder, row.place }, " "))
        local keep = true
        for _, word in ipairs(searchWords) do if not haystack:find(word, 1, true) then keep = false break end end
        if keep then rows[#rows + 1] = row end
    end
    return rows
end

---@class TrainerViewRow
---@field key string "<npcID>#<profession key or ?>"
---@field npcID integer
---@field name string npc name as a finder's client showed it (escaped), else "#<npcID>"
---@field professionKey integer|string profession skill line, "?" when the recipe index does not know a recipe
---@field profession string display name (viewer's language), escaped; "?" for the unknown group
---@field place string zone and coordinates, escaped; "" when unknown
---@field recipes table<integer, integer|false> recipe id -> skill to learn (false: unknown)
---@field recipeCount integer
---@field skillMin integer|nil
---@field skillMax integer|nil
---@field skillText string "50-120", "95" or "-"
---@field finder string first finder's short name, escaped; "" for a dataset trainer
---@field finderRaw string|nil
---@field at integer|nil server time of the first fact
---@field mine boolean

---@class TrainerFilterState
---@field text? string
---@field me? string
---@field professions? table<integer, boolean> profession keys to show (none of them present: no filter)

-- The profession a recipe belongs to by the recipe index (skill line -> profession), or "?"
---@param recipeID integer
---@return integer|string
local function trainerProfessionKey(recipeID)
    local indexEntry = addon.RecipeIndex and addon.RecipeIndex.Get(recipeID)
    return indexEntry and indexEntry.s and addon.RecipeIndex.Profession(indexEntry.s) or "?"
end

-- Every trainer teaching (npcID, recipeID, skill, finder, at, place) from the shipped dataset and the found records,
-- grouped per npc and profession, before any filter.
---@param mapNameFunction? fun(mapID: integer): string|nil
---@param me? string
---@return TrainerViewRow[]
local function collectTrainerRows(mapNameFunction, me)
    local rowByKey, trainerRows = {}, {}
    local function add(npcID, recipeID, skill, finder, at, place)
        local professionKey = trainerProfessionKey(recipeID)
        local key = npcID .. "#" .. tostring(professionKey)
        local trainerRow = rowByKey[key]
        if not trainerRow then
            trainerRow = { key = key, npcID = npcID, professionKey = professionKey,
                profession = professionKey == "?" and "?" or escape(addon.Names.Profession(professionKey)),
                recipes = {}, recipeCount = 0, finder = "", mine = false }
            rowByKey[key] = trainerRow
            trainerRows[#trainerRows + 1] = trainerRow
        end
        if trainerRow.recipes[recipeID] == nil then trainerRow.recipeCount = trainerRow.recipeCount + 1 end
        trainerRow.recipes[recipeID] = skill or trainerRow.recipes[recipeID] or false
        if not trainerRow.placeSource and place then trainerRow.placeSource = place end
        if finder and (trainerRow.at == nil or at < trainerRow.at or (at == trainerRow.at and finder < trainerRow.finderRaw)) then
            trainerRow.finderRaw, trainerRow.at = finder, at
        end
    end
    local dataset = addon.RecipeDataset or { recipes = {} }
    for recipeID, entry in pairs(dataset.recipes or {}) do
        for _, sourceText in ipairs(entry.s or {}) do
            local npcID = tonumber(sourceText:match("^t:(%d+)$"))
            if npcID then add(npcID, recipeID, entry.l, nil, nil, addon.Discovery.Place(npcID)) end
        end
    end
    for finder, record in pairs(addon.Store.db.found) do
        for factKey, fact in pairs(record.f) do
            local recipeID, kind, npcID = addon.Discovery.ParseKey(factKey)
            if recipeID and kind == "t" and npcID then
                add(npcID, recipeID, fact.l, finder, fact.at or 0, addon.Discovery.Place(npcID, record.p and record.p[npcID]))
            end
        end
    end
    -- A trainer teaches one profession: what the index does not know (a skill rank such as Journeyman) belongs to the
    -- trainer's known profession. Only a trainer with no known profession (or, oddly, several) keeps a "?" row.
    local knownRowsByNpc = {}
    for _, trainerRow in ipairs(trainerRows) do
        if trainerRow.professionKey ~= "?" then
            knownRowsByNpc[trainerRow.npcID] = knownRowsByNpc[trainerRow.npcID] or {}
            table.insert(knownRowsByNpc[trainerRow.npcID], trainerRow)
        end
    end
    local mergedRows = {}
    for _, trainerRow in ipairs(trainerRows) do
        local knownRows = trainerRow.professionKey == "?" and knownRowsByNpc[trainerRow.npcID]
        if knownRows and #knownRows == 1 then
            local target = knownRows[1]
            for recipeID, skill in pairs(trainerRow.recipes) do
                if target.recipes[recipeID] == nil then target.recipeCount = target.recipeCount + 1 end
                target.recipes[recipeID] = skill or target.recipes[recipeID] or false
            end
            target.placeSource = target.placeSource or trainerRow.placeSource
            if trainerRow.finderRaw and (target.at == nil or trainerRow.at < target.at
                or (trainerRow.at == target.at and trainerRow.finderRaw < target.finderRaw)) then
                target.finderRaw, target.at = trainerRow.finderRaw, trainerRow.at
            end
        else
            mergedRows[#mergedRows + 1] = trainerRow
        end
    end
    trainerRows = mergedRows
    for _, trainerRow in ipairs(trainerRows) do
        local place = trainerRow.placeSource
        trainerRow.placeSource = nil
        trainerRow.name = place and place.n and escape(place.n) or ("#" .. trainerRow.npcID)
        trainerRow.place = Model.PlaceText(place, mapNameFunction)
        for _, skill in pairs(trainerRow.recipes) do
            if skill then
                trainerRow.skillMin = math.min(trainerRow.skillMin or skill, skill)
                trainerRow.skillMax = math.max(trainerRow.skillMax or skill, skill)
            end
        end
        if not trainerRow.skillMin then trainerRow.skillText = "-"
        elseif trainerRow.skillMin == trainerRow.skillMax then trainerRow.skillText = tostring(trainerRow.skillMin)
        else trainerRow.skillText = trainerRow.skillMin .. "-" .. trainerRow.skillMax end
        if trainerRow.finderRaw then
            trainerRow.finder = escape(addon.Utility.ShortName(trainerRow.finderRaw) or trainerRow.finderRaw)
            trainerRow.mine = trainerRow.finderRaw == me
        end
    end
    return trainerRows
end

-- One row per trainer npc and profession: who teaches what and where. Npc names are the finder's client's (escaped);
-- the search matches every word in trainer, profession and place.
---@param store StoreModule
---@param state TrainerFilterState
---@param mapNameFunction? fun(mapID: integer): string|nil
---@return TrainerViewRow[]
function Model.BuildTrainerRows(store, state, mapNameFunction)
    local allRows = collectTrainerRows(mapNameFunction, state.me)
    local present = {}
    for _, trainerRow in ipairs(allRows) do present[trainerRow.professionKey] = true end
    local professions = liveFilter(state.professions, present)
    local searchWords = Model.SearchWords(state.text)
    local trainerRows = {}
    for _, trainerRow in ipairs(allRows) do
        if (not professions or professions[trainerRow.professionKey])
            and Model.MatchesWords(searchWords, { trainerRow.name, trainerRow.profession, trainerRow.place }) then
            trainerRows[#trainerRows + 1] = trainerRow
        end
    end
    return trainerRows
end

---@class TrainerRecipeLine
---@field recipeID integer
---@field name string escaped
---@field l integer|nil skill to learn

-- The recipes a trainer row teaches, lowest skill first (unknown skill last), then by name.
---@param store StoreModule
---@param trainerRow TrainerViewRow
---@return TrainerRecipeLine[]
function Model.TrainerRecipes(store, trainerRow)
    local recipeLines = {}
    for recipeID, skill in pairs(trainerRow.recipes or {}) do
        recipeLines[#recipeLines + 1] = { recipeID = recipeID, name = recipeName(store, recipeID), l = skill or nil }
    end
    table.sort(recipeLines, function(left, right)
        if (left.l or math.huge) ~= (right.l or math.huge) then return (left.l or math.huge) < (right.l or math.huge) end
        if left.name ~= right.name then return left.name < right.name end
        return left.recipeID < right.recipeID
    end)
    return recipeLines
end

-- The professions some known trainer teaches, by name, with how many trainers (the Trainers filter menu). The "?" group
-- is no choice.
---@param store StoreModule
---@return ProfessionLevelChoice[]
function Model.TrainerProfessionChoices(store)
    local choiceByKey, choices = {}, {}
    for _, trainerRow in ipairs(collectTrainerRows(nil, nil)) do
        if trainerRow.professionKey ~= "?" then
            local choice = choiceByKey[trainerRow.professionKey]
            if not choice then
                choice = { key = trainerRow.professionKey, name = trainerRow.profession, count = 0 }
                choiceByKey[trainerRow.professionKey] = choice
                choices[#choices + 1] = choice
            end
            choice.count = choice.count + 1
        end
    end
    table.sort(choices, byNameThenKey)
    return choices
end
