local addonName, addon = ...

-- Quest lines (pure): lookups over the generated QuestLineDataset for the "Quests" tab.
--   - the steps one character does (its class and faction pick the quest of a step),
--   - the set of item ids the lines need (the only items whose counts members share),
--   - where an item comes from: crafted by a known recipe (RecipeIndex, with the guild members who know it) before the
--     scraped Wowhead kind (vendor, drop, object, quest),
--   - where a quest starts and ends, with the quest's zone for a giver or ender that has no map spot.
-- Nothing here calls the client; the class token and faction come from the caller.

---@class QuestLinePlace
---@field npc? integer
---@field object? integer
---@field item? integer
---@field zone? integer area id
---@field x? number map percent
---@field y? number map percent

---@class QuestLineQuest
---@field side? "A"|"H"
---@field zone? integer
---@field giver? QuestLinePlace
---@field ender? QuestLinePlace
---@field need? integer[][] { itemID, count } pairs
---@field money? integer copper
---@field reward? integer[]
---@field choice? integer[]

---@class QuestLineStep
---@field part integer
---@field n integer step number inside the part
---@field quests integer[] all of them are needed, in any order

---@class QuestLineSource
---@field kind "c"|"v"|"d"|"o"|"q"|nil c crafted / created, v vendor, d drop, o object or container, q quest reward
---@field recipes integer[] known recipes that create the item (RecipeIndex), empty when none is known
---@field crafters CrafterRow[] members who know one of those recipes, highest rank first, each name once

---@class QuestLinesModule
local QuestLines = {}
addon.QuestLines = QuestLines

QuestLines.SIDE_OF_FACTION = { Alliance = "A", Horde = "H" }

---@return table
local function dataset()
    return addon.QuestLineDataset or { lines = {}, quests = {}, sources = {} }
end

-- every line, in the dataset's order (do not change the entries)
---@return table[]
function QuestLines.Lines()
    return dataset().lines
end

---@param key any
---@return table|nil
function QuestLines.Get(key)
    for _, line in ipairs(dataset().lines) do
        if line.key == key then return line end
    end
    return nil
end

---@param questID any
---@return QuestLineQuest|nil
function QuestLines.Quest(questID)
    return dataset().quests[questID]
end

-- "Alliance" / "Horde" (UnitFactionGroup) -> "A" / "H"; nil for anything else
---@param factionGroup any
---@return "A"|"H"|nil
function QuestLines.SideOf(factionGroup)
    return QuestLines.SIDE_OF_FACTION[factionGroup]
end

-- The steps a character of classToken and side does, in line order. A step's quests that fit (side nil or the
-- character's, class nil or the character's) are all needed; a quest limited to the character's class replaces the
-- open ones of that step. A step where nothing fits is left out.
---@param key any
---@param classToken any e.g. "SHAMAN"
---@param side any "A" or "H"
---@return QuestLineStep[]
function QuestLines.Steps(key, classToken, side)
    local line = QuestLines.Get(key)
    local steps = {}
    if not line then return steps end
    for partNumber, part in ipairs(line.parts) do
        for stepNumber, step in ipairs(part.steps) do
            local open, classed = {}, {}
            for _, entry in ipairs(step.quests) do
                if (entry.side == nil or entry.side == side) and (entry.class == nil or entry.class == classToken) then
                    local list = entry.class and classed or open
                    list[#list + 1] = entry.id
                end
            end
            local quests = #classed > 0 and classed or open
            if #quests > 0 then
                steps[#steps + 1] = { part = partNumber, n = stepNumber, quests = quests }
            end
        end
    end
    return steps
end

-- the reward set of classToken in a line (item ids, the guide's order), empty when the line has none
---@param key any
---@param classToken any
---@return integer[]
function QuestLines.Set(key, classToken)
    local line = QuestLines.Get(key)
    return line and line.sets and line.sets[classToken] or {}
end

local trackedFor, trackedItems = nil, nil
-- Every item id a quest of any line needs: the only items whose counts members share. Rebuilt when the dataset
-- table changes (tests swap it).
---@return table<integer, boolean>
function QuestLines.TrackedItems()
    local current = dataset()
    if trackedFor ~= current then
        trackedItems = {}
        for _, record in pairs(current.quests) do
            for _, need in ipairs(record.need or {}) do trackedItems[need[1]] = true end
        end
        trackedFor = current
    end
    return trackedItems
end

---@param itemID any
---@return boolean
function QuestLines.IsTracked(itemID)
    return QuestLines.TrackedItems()[itemID] == true
end

-- Where an item comes from. A recipe the client's recipe index knows wins (with every member who knows one of those
-- recipes); otherwise the scraped kind. kind is "c" also when the index has the recipe but nobody knows it.
---@param itemID any
---@return QuestLineSource
function QuestLines.Source(itemID)
    local recipes = addon.RecipeIndex.FindByCraftedItem(itemID)
    local crafters, seen = {}, {}
    for _, recipeID in ipairs(recipes) do
        for _, row in ipairs(addon.Store.Crafters(recipeID)) do
            if not seen[row.name] then
                seen[row.name] = true
                crafters[#crafters + 1] = row
            end
        end
    end
    table.sort(crafters, function(left, right)
        if (left.rank or 0) ~= (right.rank or 0) then return (left.rank or 0) > (right.rank or 0) end
        return left.name < right.name
    end)
    local kind = #recipes > 0 and "c" or dataset().sources[itemID]
    return { kind = kind, recipes = recipes, crafters = crafters }
end

-- Where the player turns to for a quest: which = "giver" or "ender". The ender is the giver when the record has none.
-- A place without a zone gets the quest's zone (no coords). nil when the quest starts by itself (no giver) and
-- which = "giver".
---@param questID any
---@param which "giver"|"ender"
---@return QuestLinePlace|nil
function QuestLines.Place(questID, which)
    local record = QuestLines.Quest(questID)
    if not record then return nil end
    local place = record[which]
    if which == "ender" and not place then place = record.giver end
    if not place then return nil end
    if place.zone or not record.zone or place.item then return place end
    local filled = {}
    for key, value in pairs(place) do filled[key] = value end
    filled.zone = record.zone
    return filled
end
