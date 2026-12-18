local addonName, addon = ...

-- What the game showed for the quests of the quest lines, next to the shipped data (QuestLineDataset): who gives and
-- takes a quest and where, the items and money it asks for, its rewards. Recorded on this client only and never sent.
-- Compare lists the fields where the two disagree (conflicts) and the ones the data lacks (gaps). Pure Lua: the quest
-- screens are read in Core/Game/Api.lua (Api.QuestScreen).
--   qseen[questID] = { t = last sighting, giver = SeenPlace, ender = SeenPlace, need = { { itemID, count } },
--                      money = copper, reward = { itemID }, choice = { itemID }, fake = true (dev tools only) }
--   SeenPlace      = { npc|object = id, map = uiMap id, zone = zone name in this client, x, y = map percent, t }
---@class QuestCheckModule
local QuestCheck = {}
addon.QuestCheck = QuestCheck

QuestCheck.MAXIMUM_QUESTS = 400
QuestCheck.MAXIMUM_LIST = 50
QuestCheck.PLACE_TOLERANCE = 3           -- map percent: NPCs walk around, and Wowhead's point is not where the player stands
local MAXIMUM_ID = 2147483647
local MAXIMUM_COUNT = 100000
local MAXIMUM_MONEY = 2147483647
local MAXIMUM_ZONE_BYTES = 64

local Utility = addon.Utility

---@param value any
---@return integer|nil
local function id(value) return Utility.SafeInteger(value, 1, MAXIMUM_ID) end

---@param value any
---@return number|nil
local function percent(value)
    if type(value) ~= "number" or value ~= value or value < 0 or value > 100 then return nil end
    return value
end

-- a clean copy of an item id list, or nil when it is not one (or too long)
---@param list any
---@return integer[]|nil
local function cleanIDs(list)
    if type(list) ~= "table" or #list > QuestCheck.MAXIMUM_LIST then return nil end
    local clean = {}
    for _, itemID in ipairs(list) do
        if not id(itemID) then return nil end
        clean[#clean + 1] = itemID
    end
    return clean
end

-- a clean copy of a { { itemID, count } } list, or nil
---@param list any
---@return table[]|nil
local function cleanNeeds(list)
    if type(list) ~= "table" or #list > QuestCheck.MAXIMUM_LIST then return nil end
    local clean = {}
    for _, need in ipairs(list) do
        if type(need) ~= "table" or not id(need[1]) or not Utility.SafeInteger(need[2], 1, MAXIMUM_COUNT) then return nil end
        clean[#clean + 1] = { need[1], need[2] }
    end
    return clean
end

-- a clean copy of a seen place, or nil when it holds nothing usable
---@param place any
---@param now integer|nil the time to stamp on it (nil: keep the stored one)
---@return table|nil
local function cleanPlace(place, now)
    if type(place) ~= "table" then return nil end
    local clean = { npc = id(place.npc), object = id(place.object), map = id(place.map),
        zone = Utility.CleanString(place.zone, MAXIMUM_ZONE_BYTES), x = percent(place.x), y = percent(place.y) }
    if clean.npc then clean.object = nil end
    if not (clean.x and clean.y) then clean.x, clean.y = nil, nil end
    if clean.zone == "" then clean.zone = nil end
    if not (clean.npc or clean.object or clean.map or clean.zone) then return nil end
    clean.t = now or Utility.SafeInteger(place.t, 0, MAXIMUM_ID) or 0
    return clean
end

---@return table<integer, table>
local function seenTable()
    local database = addon.Store.db
    if type(database.qseen) ~= "table" then database.qseen = {} end
    return database.qseen
end

-- drops the oldest records until at most MAXIMUM_QUESTS are left
---@param seen table<integer, table>
local function prune(seen)
    local questIDs = {}
    for questID in pairs(seen) do questIDs[#questIDs + 1] = questID end
    if #questIDs <= QuestCheck.MAXIMUM_QUESTS then return end
    table.sort(questIDs, function(left, right)
        local leftTime, rightTime = seen[left].t or 0, seen[right].t or 0
        if leftTime ~= rightTime then return leftTime < rightTime end
        return left < right
    end)
    for index = 1, #questIDs - QuestCheck.MAXIMUM_QUESTS do seen[questIDs[index]] = nil end
end

---@class QuestScreen
---@field questID integer
---@field kind "detail"|"progress"|"complete" the quest frame page: offered, asks for its items, gives its rewards
---@field who table|nil { npc = id } or { object = id }; nil for a quest offered by an item
---@field map integer|nil uiMap id where the player stands
---@field zone string|nil that map's name in this client
---@field x number|nil
---@field y number|nil
---@field need table[]|nil { { itemID, count } }; nil when it could not be read whole
---@field money integer|nil copper the quest asks for
---@field reward integer[]|nil
---@field choice integer[]|nil

-- Records what one quest screen showed. Only quests of the quest line data are kept; each screen sets the fields it
-- shows (the offer page the giver and the rewards, the item page the ender, items and money, the reward page the ender
-- and the rewards). A record made by the dev tools is replaced whole. False when nothing was recorded.
---@param screen QuestScreen|nil
---@param now integer
---@return boolean
function QuestCheck.Record(screen, now)
    if type(screen) ~= "table" or not id(screen.questID) or not addon.QuestLines.Quest(screen.questID) then return false end
    local kind = screen.kind
    if kind ~= "detail" and kind ~= "progress" and kind ~= "complete" then return false end
    local seen = seenTable()
    local entry = seen[screen.questID]
    if type(entry) ~= "table" or entry.fake then entry = {} end
    local who = type(screen.who) == "table" and screen.who or {}
    local place = cleanPlace({ npc = who.npc, object = who.object, map = screen.map, zone = screen.zone,
        x = screen.x, y = screen.y }, now)
    if place then entry[kind == "detail" and "giver" or "ender"] = place end
    if kind == "progress" then
        entry.need = cleanNeeds(screen.need) or entry.need
        entry.money = Utility.SafeInteger(screen.money, 0, MAXIMUM_MONEY) or entry.money
    else
        entry.reward = cleanIDs(screen.reward) or entry.reward
        entry.choice = cleanIDs(screen.choice) or entry.choice
    end
    entry.t = now
    seen[screen.questID] = entry
    prune(seen)
    return true
end

-- the stored record of a quest, or nil
---@param questID any
---@return table|nil
function QuestCheck.Seen(questID)
    local entry = seenTable()[questID]
    return type(entry) == "table" and entry or nil
end

-- Repairs a loaded qseen table in place: bad entries and fields are dropped. Returns how many entries were dropped.
---@param savedVariables table
---@return integer
function QuestCheck.SanitizePersisted(savedVariables)
    if type(savedVariables.qseen) ~= "table" then savedVariables.qseen = {} return 0 end
    local clean, dropped = {}, 0
    for questID, entry in pairs(savedVariables.qseen) do
        if id(questID) and type(entry) == "table" then
            clean[questID] = { t = Utility.SafeInteger(entry.t, 0, MAXIMUM_ID) or 0,
                giver = cleanPlace(entry.giver), ender = cleanPlace(entry.ender), need = cleanNeeds(entry.need),
                money = Utility.SafeInteger(entry.money, 0, MAXIMUM_MONEY), reward = cleanIDs(entry.reward),
                choice = cleanIDs(entry.choice), fake = entry.fake == true or nil }
        else
            dropped = dropped + 1
        end
    end
    savedVariables.qseen = clean
    local before = Utility.Count(clean)
    prune(clean)
    return dropped + before - Utility.Count(clean)
end

------------------------------------------------------------------ comparison

---@class QuestCheckDifference
---@field field "giver"|"ender"|"need"|"money"|"reward"|"choice"
---@field data any the data's value: a place, a count, copper or an item id list (nil: the data has none)
---@field seen any what the game showed, same kinds (a SeenPlace for places)
---@field itemID integer|nil the item of a "need" difference
---@field who boolean|nil places: the npc or object differs
---@field where boolean|nil places: the zone or the position differs
---@field t integer when it was seen

---@class QuestCheckResult
---@field conflicts QuestCheckDifference[]
---@field gaps QuestCheckDifference[]

---@param list integer[]|nil
---@return table<integer, boolean>
local function asSet(list)
    local set = {}
    for _, itemID in ipairs(list or {}) do set[itemID] = true end
    return set
end

---@param left integer[]|nil
---@param right integer[]|nil
---@return boolean
local function sameSet(left, right)
    local leftSet, rightSet = asSet(left), asSet(right)
    for itemID in pairs(leftSet) do if not rightSet[itemID] then return false end end
    for itemID in pairs(rightSet) do if not leftSet[itemID] then return false end end
    return true
end

-- compares one place: the npc/object (when both know it), then the zone by name and the distance (when both know them)
---@param role "giver"|"ender"
---@param dataPlace table|nil
---@param seenPlace table|nil
---@param lookups { areaName: fun(areaID: integer): string|nil }
---@param result QuestCheckResult
local function comparePlace(role, dataPlace, seenPlace, lookups, result)
    if not seenPlace then return end
    if not dataPlace then
        result.gaps[#result.gaps + 1] = { field = role, seen = seenPlace, t = seenPlace.t }
        return
    end
    if dataPlace.item then return end   -- starts from an item: the screen has no npc and the player stands anywhere
    local whoDiffers = false
    if (seenPlace.npc or seenPlace.object) and (dataPlace.npc or dataPlace.object) then
        whoDiffers = seenPlace.npc ~= dataPlace.npc or seenPlace.object ~= dataPlace.object
    end
    local whereDiffers, positionGap = false, false
    local dataZone = dataPlace.zone and lookups.areaName and lookups.areaName(dataPlace.zone)
    if dataZone and seenPlace.zone then
        if dataZone ~= seenPlace.zone then
            whereDiffers = true
        elseif seenPlace.x and seenPlace.y then
            if dataPlace.x and dataPlace.y then
                local dx, dy = seenPlace.x - dataPlace.x, seenPlace.y - dataPlace.y
                whereDiffers = math.sqrt(dx * dx + dy * dy) > QuestCheck.PLACE_TOLERANCE
            else
                positionGap = true
            end
        end
    end
    if whoDiffers or whereDiffers then
        result.conflicts[#result.conflicts + 1] = { field = role, data = dataPlace, seen = seenPlace, who = whoDiffers,
            where = whereDiffers, t = seenPlace.t }
    elseif positionGap then
        result.gaps[#result.gaps + 1] = { field = role, data = dataPlace, seen = seenPlace, t = seenPlace.t }
    end
end

-- The differences between the data and what the game showed for a quest. `entry` defaults to the stored record. A
-- field the game has not shown yet is never a difference.
---@param questID any
---@param lookups { areaName: fun(areaID: integer): string|nil }
---@param entry? table
---@return QuestCheckResult
function QuestCheck.Compare(questID, lookups, entry)
    local result = { conflicts = {}, gaps = {} }
    entry = entry or QuestCheck.Seen(questID)
    local record = addon.QuestLines.Quest(questID)
    if type(entry) ~= "table" or type(record) ~= "table" then return result end
    lookups = lookups or {}
    local seenTime = entry.t or 0
    comparePlace("giver", addon.QuestLines.Place(questID, "giver"), entry.giver, lookups, result)
    if record.ender or record.giver then
        comparePlace("ender", addon.QuestLines.Place(questID, "ender"), entry.ender, lookups, result)
    else
        comparePlace("ender", nil, entry.ender, lookups, result)
    end
    if entry.need then
        local dataCounts, order = {}, {}
        for _, need in ipairs(record.need or {}) do
            dataCounts[need[1]] = need[2]
            order[#order + 1] = need[1]
        end
        local seenCounts = {}
        for _, need in ipairs(entry.need) do
            seenCounts[need[1]] = need[2]
            if not dataCounts[need[1]] then order[#order + 1] = need[1] end
        end
        for _, itemID in ipairs(order) do
            if dataCounts[itemID] ~= seenCounts[itemID] then
                result.conflicts[#result.conflicts + 1] = { field = "need", itemID = itemID, data = dataCounts[itemID],
                    seen = seenCounts[itemID], t = seenTime }
            end
        end
    end
    if entry.money then
        if record.money == nil then
            if entry.money > 0 then result.gaps[#result.gaps + 1] = { field = "money", seen = entry.money, t = seenTime } end
        elseif record.money ~= entry.money then
            result.conflicts[#result.conflicts + 1] = { field = "money", data = record.money, seen = entry.money, t = seenTime }
        end
    end
    for _, field in ipairs({ "reward", "choice" }) do
        local seenList, dataList = entry[field], record[field]
        if seenList then
            if (dataList == nil or #dataList == 0) and #seenList > 0 then
                result.gaps[#result.gaps + 1] = { field = field, seen = seenList, t = seenTime }
            elseif not sameSet(dataList, seenList) then
                result.conflicts[#result.conflicts + 1] = { field = field, data = dataList or {}, seen = seenList, t = seenTime }
            end
        end
    end
    return result
end

-- how many fields of a quest disagree with the data (0 when nothing was seen)
---@param questID any
---@param lookups { areaName: fun(areaID: integer): string|nil }
---@return integer
function QuestCheck.ConflictCount(questID, lookups)
    if not QuestCheck.Seen(questID) then return 0 end
    return #QuestCheck.Compare(questID, lookups).conflicts
end
