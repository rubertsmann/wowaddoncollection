local addonName, addon = ...

-- The passive readers of recipe discovery (the data side is Core/Data/Discovery.lua). Nothing to click: they read when
-- the player meets the source anyway.
--   trainer window   every recipe the trainer teaches -> "t:<npc>" with the skill to learn and the trainer's place
--   vendor window    every recipe item it sells -> "v:<npc>" and "i:<item>" (item -> recipe by Discovery.MatchRecipeItem)
--   bags             recipe items that arrive (loot, mail, trade, auction house) -> "i:<item>"
--   learned recipe   NEW_RECIPE_LEARNED: a trainer open -> that trainer; a recipe item just used up -> that item (no
--                    name matching needed); neither -> "g" (quest or other) with the place
--   loot window      LOOT_OPENED: recipe items from a creature, an object or fishing -> a drop with the place
-- Each npc and item is read once per session. Only facts nobody has are recorded (Discovery.Record); new ones ask for a
-- HELLO soon (coalesced, at most one per 30 s), so the guild pulls the record.

---@class DiscoveryReadersModule
local DiscoveryReaders = { seenNpcs = {}, seenItems = {}, itemRecipes = {}, consumed = {} }
addon.DiscoveryReaders = DiscoveryReaders

local CONSUMED_SECONDS = 6       -- a recipe item gone from the bags this close to NEW_RECIPE_LEARNED taught that recipe
local ITEM_RETRY_SECONDS = 2     -- item data not loaded yet: read once more after this

local openTrainer   -- { npcID, name } while a trainer window is open
local bagCounts     -- itemID -> count of recipe items at the last bag read

---@return string|nil
local function me() return addon.Store.db and addon.Store.db.me end

---@return number
local function clock() return GetTime and GetTime() or 0 end

-- Records facts and tells the guild about new ones. Returns how many were new.
---@param facts DiscoveryFactInput[]
---@param places? table<integer, DiscoveryPlace>
---@param what string for the log and the chat line
---@return integer addedCount
function DiscoveryReaders.Record(facts, places, what)
    local myName = me()
    if not myName or #facts == 0 or (addon.db and addon.db.readonly) then return 0 end
    local addedCount = addon.Discovery.Record(addon.Store, myName, facts, places, addon.Utility.Now())
    if addedCount == 0 then return 0 end
    addon.Log.Information("discovery.record", "new recipe sources found", { count = addedCount, source = what })
    addon.Print(addon.Locale.Format(addon.Text["Found {count} new recipe sources: {source}."], { count = addedCount, source = what }))
    if addon.Events then addon.Events.Fire("DATA_CHANGED", "found-local") end
    if addon.Communication and addon.Communication.RequestHelloSoon then addon.Communication.RequestHelloSoon() end
    return addedCount
end

-- the place of the npc the player talks to now
---@param npcName string|nil
---@return DiscoveryPlace
local function npcPlace(npcName)
    local mapID, x, y = addon.Api.PlayerPlace()
    return { m = mapID, x = x, y = y, n = npcName, loc = npcName and addon.Locale.clientCode or nil }
end

------------------------------------------------------------------ recipe items

-- The recipe a recipe item teaches (cached per session), or nil; `retry` is true when the item was not loaded yet.
---@param itemID integer
---@return integer|nil recipeID
---@return boolean|nil retry
function DiscoveryReaders.RecipeOfItem(itemID)
    local cached = DiscoveryReaders.itemRecipes[itemID]
    if cached ~= nil then return cached or nil end
    local itemName = addon.Api.ItemName(itemID)
    local requirement = addon.Api.RecipeItemRequirement(itemID)
    if not itemName or not requirement then return nil, true end
    local recipeID, how = addon.Discovery.MatchRecipeItem(itemID, itemName, requirement.professionID, addon.Api.ItemName)
    local indexComplete = addon.RecipeIndex.Status().complete
    if recipeID or indexComplete then DiscoveryReaders.itemRecipes[itemID] = recipeID or false end
    if not recipeID then
        addon.Log.Debug("discovery.item", "a recipe item matched no recipe", { itemID = itemID, name = itemName, why = how,
            indexComplete = indexComplete })
    end
    return recipeID, nil
end

-- the skill a recipe item asks for (its tooltip), or nil
---@param itemID integer
---@return integer|nil
local function itemSkill(itemID)
    local requirement = addon.Api.RecipeItemRequirement(itemID)
    return requirement and requirement.skill
end

-- Facts for recipe items; items not loaded yet are read once more after ITEM_RETRY_SECONDS.
---@param itemIDs integer[]
---@param vendor? { npcID: integer, place: DiscoveryPlace }
---@param what string
---@param isRetry? boolean
local function readRecipeItems(itemIDs, vendor, what, isRetry)
    local facts, places, waiting = {}, {}, {}
    for _, itemID in ipairs(itemIDs) do
        local recipeID, retry = DiscoveryReaders.RecipeOfItem(itemID)
        if recipeID then
            local skill = itemSkill(itemID)
            facts[#facts + 1] = { recipeID = recipeID, kind = "i", ref = itemID, l = skill }
            if vendor then
                facts[#facts + 1] = { recipeID = recipeID, kind = "v", ref = vendor.npcID, l = skill }
                places[vendor.npcID] = vendor.place
            end
        elseif retry then
            waiting[#waiting + 1] = itemID
        end
    end
    DiscoveryReaders.Record(facts, places, what)
    if #waiting > 0 and not isRetry then
        C_Timer.After(ITEM_RETRY_SECONDS, function()
            addon.Log.Protected("discovery.items", "reading recipe items failed", readRecipeItems, waiting, vendor, what, true)
        end)
    end
end

------------------------------------------------------------------ window readers

function DiscoveryReaders.ReadTrainer()
    local npcID, npcName = addon.Api.TalkingNpc()
    openTrainer = npcID and { npcID = npcID, name = npcName } or nil
    if not npcID or DiscoveryReaders.seenNpcs[npcID] then return end
    local trainerRecipes = addon.Api.ReadTrainerRecipes()
    if not trainerRecipes then return end
    DiscoveryReaders.seenNpcs[npcID] = true
    local facts = {}
    for _, trainerRecipe in ipairs(trainerRecipes) do
        facts[#facts + 1] = { recipeID = trainerRecipe.recipeID, kind = "t", ref = npcID, l = trainerRecipe.skill }
    end
    DiscoveryReaders.Record(facts, { [npcID] = npcPlace(npcName) },
        addon.Locale.Format(addon.Text["trainer {name}"], { name = npcName or ("#" .. npcID) }))
end

function DiscoveryReaders.ReadVendor()
    local npcID, npcName = addon.Api.TalkingNpc()
    if not npcID or DiscoveryReaders.seenNpcs[npcID] then return end
    local itemIDs = addon.Api.MerchantRecipeItems()
    DiscoveryReaders.seenNpcs[npcID] = true
    if #itemIDs == 0 then return end
    readRecipeItems(itemIDs, { npcID = npcID, place = npcPlace(npcName) },
        addon.Locale.Format(addon.Text["vendor {name}"], { name = npcName or ("#" .. npcID) }))
end

-- recipe items in the bags: new ones are read; ones that left are remembered (NEW_RECIPE_LEARNED looks at them)
function DiscoveryReaders.ReadBags()
    local counts, newItems, now = {}, {}, clock()
    for _, bagItem in ipairs(addon.Api.BagRecipeItems()) do counts[bagItem.itemID] = (counts[bagItem.itemID] or 0) + 1 end
    for itemID, count in pairs(bagCounts or {}) do
        if (counts[itemID] or 0) < count then DiscoveryReaders.consumed[#DiscoveryReaders.consumed + 1] = { itemID = itemID, at = now } end
    end
    while #DiscoveryReaders.consumed > 10 do table.remove(DiscoveryReaders.consumed, 1) end
    bagCounts = counts
    for itemID in pairs(counts) do
        if not DiscoveryReaders.seenItems[itemID] then
            DiscoveryReaders.seenItems[itemID] = true
            newItems[#newItems + 1] = itemID
        end
    end
    table.sort(newItems)
    if #newItems > 0 then readRecipeItems(newItems, nil, addon.Text["recipe items in your bags"]) end
end

-- Recipe items in the open loot window: one drop per item and source (creature, object, fishing) with the place.
-- Items not loaded yet are read once more after ITEM_RETRY_SECONDS (the place is the one at the loot).
---@param looted? LootedRecipeItem[] given on the retry
---@param place? { m: integer|nil, x: number|nil, y: number|nil } given on the retry
function DiscoveryReaders.ReadLoot(looted, place)
    local isRetry = looted ~= nil
    looted = looted or addon.Api.LootRecipeItems()
    if #looted == 0 then return end
    if not place then
        local mapID, x, y = addon.Api.PlayerPlace()
        place = { m = mapID, x = x, y = y }
    end
    local drops, waiting = {}, {}
    for _, lootedItem in ipairs(looted) do
        local recipeID, retry = DiscoveryReaders.RecipeOfItem(lootedItem.itemID)
        if recipeID then
            drops[#drops + 1] = { recipeID = recipeID, itemID = lootedItem.itemID, from = lootedItem.from,
                fromID = lootedItem.fromID, m = place.m, x = place.x, y = place.y, n = lootedItem.name,
                loc = lootedItem.name and addon.Locale.clientCode or nil }
        elseif retry then
            waiting[#waiting + 1] = lootedItem
        end
    end
    local myName = me()
    if myName and #drops > 0 and not (addon.db and addon.db.readonly) then
        local addedCount = addon.Discovery.RecordDrops(myName, drops, addon.Utility.Now())
        if addedCount > 0 then
            local what = addon.Text["recipe item looted"]
            addon.Log.Information("discovery.record", "new recipe sources found", { count = addedCount, source = what })
            addon.Print(addon.Locale.Format(addon.Text["Found {count} new recipe sources: {source}."], { count = addedCount, source = what }))
            if addon.Events then addon.Events.Fire("DATA_CHANGED", "found-local") end
            if addon.Communication and addon.Communication.RequestHelloSoon then addon.Communication.RequestHelloSoon() end
        end
    end
    if #waiting > 0 and not isRetry then
        C_Timer.After(ITEM_RETRY_SECONDS, function()
            addon.Log.Protected("discovery.loot", "reading looted recipe items failed", DiscoveryReaders.ReadLoot, waiting, place)
        end)
    end
end

-- A recipe was learned: from the open trainer, from a recipe item that just left the bags, or elsewhere.
---@param recipeID any
function DiscoveryReaders.OnRecipeLearned(recipeID)
    if type(recipeID) ~= "number" then return end
    DiscoveryReaders.ReadBags()
    local now, fact, places, what = clock(), nil, nil, nil
    if openTrainer then
        fact = { recipeID = recipeID, kind = "t", ref = openTrainer.npcID }
        places = { [openTrainer.npcID] = npcPlace(openTrainer.name) }
        what = addon.Locale.Format(addon.Text["trainer {name}"], { name = openTrainer.name or ("#" .. openTrainer.npcID) })
    else
        for position = #DiscoveryReaders.consumed, 1, -1 do
            local consumed = DiscoveryReaders.consumed[position]
            if now - consumed.at <= CONSUMED_SECONDS then
                fact = { recipeID = recipeID, kind = "i", ref = consumed.itemID, l = itemSkill(consumed.itemID) }
                DiscoveryReaders.itemRecipes[consumed.itemID] = recipeID
                what = addon.Text["a recipe item"]
                break
            end
        end
    end
    if not fact then
        local mapID, x, y = addon.Api.PlayerPlace()
        fact, what = { recipeID = recipeID, kind = "g", m = mapID, x = x, y = y }, addon.Text["learned elsewhere"]
    end
    DiscoveryReaders.Record({ fact }, places, what)
end

if CreateFrame then
    local eventFrame = CreateFrame("Frame")
    for _, eventName in ipairs({ "TRAINER_SHOW", "TRAINER_CLOSED", "MERCHANT_SHOW", "BAG_UPDATE_DELAYED", "NEW_RECIPE_LEARNED", "LOOT_OPENED" }) do
        pcall(eventFrame.RegisterEvent, eventFrame, eventName)
    end
    local bagReadPending = false
    eventFrame:SetScript("OnEvent", function(_, eventName, firstArgument)
        if eventName == "TRAINER_CLOSED" then openTrainer = nil return end
        if eventName == "BAG_UPDATE_DELAYED" then
            if bagReadPending then return end
            bagReadPending = true
            C_Timer.After(1, function()
                bagReadPending = false
                addon.Log.Protected("discovery.bags", "reading the bag recipe items failed", DiscoveryReaders.ReadBags)
            end)
            return
        end
        if eventName == "LOOT_OPENED" then
            addon.Log.Protected("discovery.loot", "reading the loot window failed", DiscoveryReaders.ReadLoot)
            return
        end
        if eventName == "NEW_RECIPE_LEARNED" then
            C_Timer.After(1, function()
                addon.Log.Protected("discovery.learned", "recording a learned recipe failed", DiscoveryReaders.OnRecipeLearned, firstArgument)
            end)
            return
        end
        -- trainer and vendor: a short wait, the window fills its list first
        local reader = eventName == "TRAINER_SHOW" and DiscoveryReaders.ReadTrainer or DiscoveryReaders.ReadVendor
        C_Timer.After(0.5, function() addon.Log.Protected("discovery.window", "reading a trainer or vendor failed", reader) end)
    end)
end
