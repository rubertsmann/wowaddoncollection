local addonName, addon = ...

-- Quest line items: how many of each item the shipped quest lines ask for a guild member holds, in bags and bank. Pure
-- Lua: the WoW side is Api.ScanQuestItems, the lines and the item allow-list are QuestLines.
--
-- One record per character, authored ONLY by that character and replaced as a whole by the newer `rev` (like an access
-- record). Only its revision rides in HELLO (`qrev`) and the record itself is pulled (WANTQ/QITEMS) after a change.
-- Only items of the shipped quest lines are counted and read (QuestLines.IsTracked); an item of a newer peer's lines,
-- an unknown place or a count out of range is skipped, the rest of the record is kept.
-- Sharing my record is a privacy switch that is off by default ("qitems"); records of others are always read and shown.
-- The field names are the wire and saved-data format and stay as they are.

---@class QuestItemRecord
---@field name string the owner, canonical name
---@field rev integer revision: the newer one wins
---@field items table<integer, table<string, integer>> itemID -> location -> count (at least 1)

---@class QuestItemsModule
local QuestItems = {}
addon.QuestItems = QuestItems

local MAXIMUM_ID = 2147483647
-- items kept from one record: more than the shipped lines track, so a newer dataset's extra items only cost a skip
QuestItems.MAXIMUM_ITEMS = 400
-- a count above this is not a real stack in bags or bank; the entry is skipped
QuestItems.MAXIMUM_COUNT = 100000
local MAXIMUM_LOCATIONS = 8

-- display order of item places
---@type string[]
QuestItems.LOCATION_ORDER = { "bag", "bank" }
---@type table<string, integer>
local LOCATION_POSITION = {}
for position, location in ipairs(QuestItems.LOCATION_ORDER) do LOCATION_POSITION[location] = position end

---@param location any
---@return boolean
function QuestItems.IsLocation(location) return type(location) == "string" and LOCATION_POSITION[location] ~= nil end

---@return table
local function database() return addon.Store.db end

---@param itemID any
---@return boolean
local function tracked(itemID) return addon.QuestLines ~= nil and addon.QuestLines.IsTracked(itemID) end

------------------------------------------------------------------ validation (network and persisted data)

-- Returns a CLEAN COPY of a record or nil, and how many entries were skipped. Only a record that is not a table, has no
-- valid owner or revision, or whose items are not a map is rejected; every bad entry inside is skipped.
---@param questItemRecord any
---@return QuestItemRecord|nil
---@return integer skippedCount
function QuestItems.Sanitize(questItemRecord)
    local Utility = addon.Utility
    if type(questItemRecord) ~= "table" or not Utility.IsSafeName(questItemRecord.name) then return nil, 0 end
    local revision = Utility.SafeInteger(questItemRecord.rev, 0, addon.Store.Horizon())
    if not revision then return nil, 0 end
    local skippedCount = 0
    local items, itemsSkipped = Utility.ReadTolerant(questItemRecord.items, QuestItems.MAXIMUM_ITEMS, function(itemID, locations)
        if not Utility.SafeInteger(itemID, 1, MAXIMUM_ID) or not tracked(itemID) or type(locations) ~= "table" then
            return Utility.SKIP
        end
        local cleanLocations, locationsSkipped = Utility.ReadTolerant(locations, MAXIMUM_LOCATIONS, function(location, count)
            if not QuestItems.IsLocation(location) then return Utility.SKIP end
            return Utility.SafeInteger(count, 1, QuestItems.MAXIMUM_COUNT) or Utility.SKIP
        end)
        if not cleanLocations or next(cleanLocations) == nil then return Utility.SKIP end
        skippedCount = skippedCount + locationsSkipped
        return cleanLocations
    end)
    if not items then return nil, 0 end
    return { name = questItemRecord.name, rev = revision, items = items }, skippedCount + itemsSkipped
end

------------------------------------------------------------------ store access

---@param playerName string
---@return QuestItemRecord|nil
function QuestItems.Get(playerName) return database().qitems[playerName] end

-- Stores the record only if it is newer than what we hold. Returns true when stored.
---@param questItemRecord QuestItemRecord
---@return boolean
function QuestItems.Put(questItemRecord)
    if type(questItemRecord) ~= "table" or type(questItemRecord.name) ~= "string" then return false end
    local storedRecord = database().qitems[questItemRecord.name]
    if storedRecord and (storedRecord.rev or 0) >= (questItemRecord.rev or 0) then return false end
    database().qitems[questItemRecord.name] = questItemRecord
    return true
end

-- Re-validates persisted records (SavedVariables are untrusted on load). Returns the number dropped.
---@param savedVariables table
---@return integer droppedCount
function QuestItems.SanitizePersisted(savedVariables)
    local records, droppedCount = addon.Utility.SanitizeMap(savedVariables.qitems, QuestItems.Sanitize,
        function(playerName, clean) return clean.name == playerName end)
    savedVariables.qitems = records
    return droppedCount
end

------------------------------------------------------------------ my record

-- content signature (ignores rev), to tell whether a scan changed anything
---@param questItemRecord QuestItemRecord|nil
---@return string
local function signature(questItemRecord)
    if not questItemRecord then return "" end
    local parts = {}
    for _, itemID in ipairs(addon.Utility.SortedKeys(questItemRecord.items)) do
        local locationParts = {}
        for _, location in ipairs(QuestItems.LOCATION_ORDER) do
            local count = questItemRecord.items[itemID][location]
            if count then locationParts[#locationParts + 1] = location .. "=" .. count end
        end
        parts[#parts + 1] = itemID .. "{" .. table.concat(locationParts, ",") .. "}"
    end
    return table.concat(parts, ";")
end

-- scan: location -> itemID -> count, only the locations that could be read (the bank only while it is open). A location
-- missing from the scan keeps its old counts; an item missing from a scanned location is no longer held there.
-- Untracked items are ignored. Returns true when my record changed (rev bumped).
---@param myName string
---@param scan table<string, table<integer, integer>>
---@param now integer
---@return boolean
function QuestItems.Update(myName, scan, now)
    if type(myName) ~= "string" or type(scan) ~= "table" then return false end
    local Utility = addon.Utility
    local previousRecord = database().qitems[myName]
    local questItemRecord = previousRecord and Utility.DeepCopy(previousRecord) or { name = myName, rev = 0, items = {} }
    for itemID, locations in pairs(questItemRecord.items) do
        for location in pairs(locations) do
            if scan[location] ~= nil then locations[location] = nil end
        end
        if next(locations) == nil then questItemRecord.items[itemID] = nil end
    end
    for location, counts in pairs(scan) do
        if QuestItems.IsLocation(location) and type(counts) == "table" then
            for itemID, count in pairs(counts) do
                local cleanCount = Utility.SafeInteger(count, 1, math.huge)
                if cleanCount and tracked(itemID) then
                    questItemRecord.items[itemID] = questItemRecord.items[itemID] or {}
                    questItemRecord.items[itemID][location] = math.min(cleanCount, QuestItems.MAXIMUM_COUNT)
                end
            end
        end
    end
    if not previousRecord and next(questItemRecord.items) == nil then return false end
    if signature(questItemRecord) == signature(previousRecord) then return false end
    questItemRecord.rev = math.max(now, (previousRecord and previousRecord.rev or 0) + 1)
    database().qitems[myName] = questItemRecord
    return true
end

------------------------------------------------------------------ listing

---@class QuestItemHolderRow
---@field who string
---@field bag integer
---@field bank integer
---@field total integer

-- Who holds an item, most first, then by name.
---@param itemID integer
---@return QuestItemHolderRow[]
function QuestItems.Holders(itemID)
    local rows = {}
    for owner, questItemRecord in pairs(database().qitems) do
        local locations = questItemRecord.items[itemID]
        if locations then
            local bag, bank = locations.bag or 0, locations.bank or 0
            if bag + bank > 0 then rows[#rows + 1] = { who = owner, bag = bag, bank = bank, total = bag + bank } end
        end
    end
    table.sort(rows, function(left, right)
        if left.total ~= right.total then return left.total > right.total end
        return left.who < right.who
    end)
    return rows
end

-- counts for the diagnostics: number of records, number of held items
---@return integer recordCount
---@return integer itemCount
function QuestItems.Counts()
    local itemCount = 0
    for _, questItemRecord in pairs(database().qitems) do itemCount = itemCount + addon.Utility.Count(questItemRecord.items) end
    return addon.Utility.Count(database().qitems), itemCount
end
