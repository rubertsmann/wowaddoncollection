local addonName, addon = ...

-- Observed drops: where guild members looted items of rare (blue) quality or better, and the items the shipped quest
-- lines ask for whatever their quality. Pure Lua: the loot hook is in
-- Core/Game/Drops.lua, the place and quality reads in Core/Game/Api.lua.
--
-- One record per character, authored ONLY by that character and replaced as a whole by the newer `rev` (like a quest
-- item record). Only its revision rides in HELLO (`lrev`) and the record itself is pulled (WANTL/LOOTP) after a change.
-- Per item and place the record keeps a loot count and the last loot time; the oldest items and places are cut first.
-- A place is a key of ids only, never a name:
--   "i<instanceID>"           inside a dungeon or raid (GetInstanceInfo)
--   "m<uiMap>:<x>:<y>"        outside, the map cell rounded to a whole percent
--   either one + ":c<npcID>"  the creature, when the client tells the loot source
--   "u"                       the client told no place at all
-- Names come from the viewer's client (instance and map names, npc names) or fall back to ids.
-- Sharing my record is a privacy switch that is on by default ("lootp"); records of others are always read and shown.
-- The field names are the wire and saved-data format and stay as they are.

---@class LootPlaceEntry
---@field n integer how often the item was looted there (at least 1)
---@field t integer server time of the last loot there

---@class LootRecord
---@field name string the owner, canonical name
---@field rev integer revision: the newer one wins
---@field items table<integer, table<string, LootPlaceEntry>> itemID -> place key -> entry

---@class LootPlace
---@field instanceID? integer
---@field mapID? integer
---@field x? number percent 0..100
---@field y? number percent 0..100
---@field npcID? integer

---@class ItemSourcesModule
local ItemSources = {}
addon.ItemSources = ItemSources

local MAXIMUM_ID = 2147483647
local MAXIMUM_MAP = 1000000
ItemSources.MINIMUM_QUALITY = 3          -- rare (blue)
ItemSources.MAXIMUM_ITEMS = 250          -- items kept in one record
ItemSources.MAXIMUM_PLACES = 8           -- places kept per item
ItemSources.MAXIMUM_COUNT = 9999         -- a count above this is capped (mine) or skipped (a peer's)
local MAXIMUM_KEY_LENGTH = 40

---@return table
local function database() return addon.Store.db end

---@return ItemSourceDataset
local function classicData()
    return addon.ItemSourceDataset or { version = 0, items = {}, recipes = {} }
end

------------------------------------------------------------------ place keys

-- The key of a place, or "u" when nothing is known.
---@param place LootPlace|nil
---@return string
function ItemSources.PlaceKey(place)
    local Utility = addon.Utility
    if type(place) ~= "table" then return "u" end
    local key
    local instanceID = Utility.SafeInteger(place.instanceID, 1, MAXIMUM_MAP)
    if instanceID then
        key = "i" .. instanceID
    else
        local mapID = Utility.SafeInteger(place.mapID, 1, MAXIMUM_MAP)
        local x, y = tonumber(place.x), tonumber(place.y)
        if mapID and x and y and Utility.IsFinite(x) and Utility.IsFinite(y) then
            key = ("m%d:%d:%d"):format(mapID, math.max(0, math.min(100, math.floor(x + 0.5))),
                math.max(0, math.min(100, math.floor(y + 0.5))))
        end
    end
    if not key then return "u" end
    local npcID = Utility.SafeInteger(place.npcID, 1, MAXIMUM_ID)
    if npcID then key = key .. ":c" .. npcID end
    return key
end

---@class ParsedLootPlace
---@field kind "i"|"m"|"u"
---@field instanceID? integer
---@field mapID? integer
---@field x? integer
---@field y? integer
---@field npcID? integer
---@field area string the key without the creature ("i389", "m1429:45:62", "u")

---@param numberText string|nil
---@param minimum integer
---@param maximum integer
---@return integer|nil
local function bounded(numberText, minimum, maximum)
    local value = tonumber(numberText)
    if not value or value < minimum or value > maximum or value ~= math.floor(value) then return nil end
    return value
end

-- The parts of a place key, or nil for a key this build does not read.
---@param key any
---@return ParsedLootPlace|nil
function ItemSources.ParsePlace(key)
    if type(key) ~= "string" or #key > MAXIMUM_KEY_LENGTH then return nil end
    if key == "u" then return { kind = "u", area = "u" } end
    local area, creature = key:match("^([^c]+):c(%d+)$")
    if not area then area = key end
    local npcID
    if creature then
        npcID = bounded(creature, 1, MAXIMUM_ID)
        if not npcID then return nil end
    end
    local instanceText = area:match("^i(%d+)$")
    if instanceText then
        local instanceID = bounded(instanceText, 1, MAXIMUM_MAP)
        if not instanceID then return nil end
        return { kind = "i", instanceID = instanceID, npcID = npcID, area = area }
    end
    local mapText, xText, yText = area:match("^m(%d+):(%d+):(%d+)$")
    if mapText then
        local mapID, x, y = bounded(mapText, 1, MAXIMUM_MAP), bounded(xText, 0, 100), bounded(yText, 0, 100)
        if not (mapID and x and y) then return nil end
        return { kind = "m", mapID = mapID, x = x, y = y, npcID = npcID, area = area }
    end
    return nil
end

-- A key that ParsePlace refuses but that looks like a place of a newer build: skipped, not a broken record.
---@param key any
---@return boolean
local function isUnknownPlaceKey(key)
    return type(key) == "string" and #key <= MAXIMUM_KEY_LENGTH and key:match("^%a[%w:]*$") ~= nil
end

------------------------------------------------------------------ quality

-- link colours of rare, epic, legendary and artifact items
local QUALITY_OF_COLOR = { ["0070dd"] = 3, ["a335ee"] = 4, ["ff8000"] = 5, ["e6cc80"] = 6 }

-- The quality an item link's colour shows (nil when the colour is not one of rare or better, or not readable).
---@param link any
---@return integer|nil
function ItemSources.QualityFromLink(link)
    if type(link) ~= "string" then return nil end
    local color = link:match("|c%x%x(%x%x%x%x%x%x)")
    return color and QUALITY_OF_COLOR[color:lower()] or nil
end

-- Whether a loot of this item is counted: rare quality or better, or an item the shipped quest lines ask for. A
-- quality of nil (not known yet) counts only for a quest line item.
---@param itemID any
---@param quality any
---@return boolean
function ItemSources.Counted(itemID, quality)
    if type(quality) == "number" and quality >= ItemSources.MINIMUM_QUALITY then return true end
    return addon.QuestLines ~= nil and addon.QuestLines.IsTracked(itemID) == true
end

------------------------------------------------------------------ validation (network and persisted data)

-- newest first, then by key: the same entries survive a cut on every client
---@return boolean
local function newestPlaceFirst(leftKey, left, rightKey, right)
    if left.t ~= right.t then return left.t > right.t end
    return leftKey < rightKey
end

---@param places table<string, LootPlaceEntry>
---@return integer
local function lastLoot(places)
    local newest = 0
    for _, entry in pairs(places) do if entry.t > newest then newest = entry.t end end
    return newest
end

---@return boolean
local function newestItemFirst(leftID, leftPlaces, rightID, rightPlaces)
    local leftTime, rightTime = lastLoot(leftPlaces), lastLoot(rightPlaces)
    if leftTime ~= rightTime then return leftTime > rightTime end
    return leftID < rightID
end

-- Returns a CLEAN COPY of a record or nil, and how many entries were skipped. A record that is not a table, has no
-- valid owner or revision, or whose items are not a map is rejected; bad entries inside are skipped, and entries over a
-- limit are cut (the newest kept).
---@param record any
---@return LootRecord|nil
---@return integer skippedCount
function ItemSources.Sanitize(record)
    local Utility = addon.Utility
    if type(record) ~= "table" or not Utility.IsSafeName(record.name) then return nil, 0 end
    local horizon = addon.Store.Horizon()
    local revision = Utility.SafeInteger(record.rev, 0, horizon)
    if not revision then return nil, 0 end
    local skippedCount = 0
    local items, itemsSkipped = Utility.ReadTolerant(record.items, ItemSources.MAXIMUM_ITEMS, function(itemID, places)
        if not Utility.SafeInteger(itemID, 1, MAXIMUM_ID) or type(places) ~= "table" then return Utility.SKIP end
        local cleanPlaces, placesSkipped = Utility.ReadTolerant(places, ItemSources.MAXIMUM_PLACES, function(key, entry)
            if not ItemSources.ParsePlace(key) or type(entry) ~= "table" then return Utility.SKIP end
            local count = Utility.SafeInteger(entry.n, 1, ItemSources.MAXIMUM_COUNT)
            local lootedAt = Utility.SafeInteger(entry.t, 0, horizon)
            if not count or not lootedAt then return Utility.SKIP end
            return { n = count, t = lootedAt }
        end, newestPlaceFirst)
        if not cleanPlaces or next(cleanPlaces) == nil then return Utility.SKIP end
        skippedCount = skippedCount + placesSkipped
        return cleanPlaces
    end, newestItemFirst)
    if not items then return nil, 0 end
    return { name = record.name, rev = revision, items = items }, skippedCount + itemsSkipped
end
ItemSources.IsUnknownPlaceKey = isUnknownPlaceKey

------------------------------------------------------------------ store access

---@param playerName string
---@return LootRecord|nil
function ItemSources.Get(playerName) return database().lootp[playerName] end

-- Stores the record only if it is newer than what we hold. Returns true when stored.
---@param record LootRecord
---@return boolean
function ItemSources.Put(record)
    if type(record) ~= "table" or type(record.name) ~= "string" then return false end
    local storedRecord = database().lootp[record.name]
    if storedRecord and (storedRecord.rev or 0) >= (record.rev or 0) then return false end
    database().lootp[record.name] = record
    return true
end

-- Re-validates persisted records (SavedVariables are untrusted on load). Returns the number dropped.
---@param savedVariables table
---@return integer droppedCount
function ItemSources.SanitizePersisted(savedVariables)
    local records, droppedCount = addon.Utility.SanitizeMap(savedVariables.lootp, ItemSources.Sanitize,
        function(playerName, clean) return clean.name == playerName end)
    savedVariables.lootp = records
    local names = {}
    if type(savedVariables.lootNames) == "table" then
        for instanceID, instanceName in pairs(savedVariables.lootNames) do
            if addon.Utility.SafeInteger(instanceID, 1, MAXIMUM_MAP) and addon.Utility.CleanString(instanceName, 80) then
                names[instanceID] = instanceName
            end
        end
    end
    savedVariables.lootNames = names
    return droppedCount
end

------------------------------------------------------------------ my record

-- Cuts a record to its limits: the oldest places of an item, then the items looted longest ago.
---@param record LootRecord
local function prune(record)
    for _, places in pairs(record.items) do
        local keys = addon.Utility.SortedKeys(places)
        if #keys > ItemSources.MAXIMUM_PLACES then
            table.sort(keys, function(left, right) return newestPlaceFirst(left, places[left], right, places[right]) end)
            for index = ItemSources.MAXIMUM_PLACES + 1, #keys do places[keys[index]] = nil end
        end
    end
    local itemIDs = addon.Utility.SortedKeys(record.items)
    if #itemIDs > ItemSources.MAXIMUM_ITEMS then
        table.sort(itemIDs, function(left, right) return newestItemFirst(left, record.items[left], right, record.items[right]) end)
        for index = ItemSources.MAXIMUM_ITEMS + 1, #itemIDs do record.items[itemIDs[index]] = nil end
    end
end

-- One item I looted myself: counted at its place, my revision goes up. Only items that ItemSources.Counted takes.
-- Returns the place key when recorded, else nil.
---@param myName string
---@param itemID any
---@param quality any
---@param place LootPlace|nil
---@param now integer
---@return string|nil placeKey
function ItemSources.Record(myName, itemID, quality, place, now)
    local Utility = addon.Utility
    if type(myName) ~= "string" or not Utility.SafeInteger(itemID, 1, MAXIMUM_ID) then return nil end
    if not ItemSources.Counted(itemID, quality) then return nil end
    local record = database().lootp[myName] or { name = myName, rev = 0, items = {} }
    local key = ItemSources.PlaceKey(place)
    record.items[itemID] = record.items[itemID] or {}
    local entry = record.items[itemID][key] or { n = 0, t = 0 }
    entry.n = math.min(entry.n + 1, ItemSources.MAXIMUM_COUNT)
    entry.t = now
    record.items[itemID][key] = entry
    prune(record)
    record.rev = math.max(now, (record.rev or 0) + 1)
    database().lootp[myName] = record
    return key
end

------------------------------------------------------------------ loot window slots

ItemSources.SLOT_SECONDS = 120   -- a loot line this long after the loot window opened still belongs to it

---@class OpenedLootSlot
---@field itemID integer
---@field quality integer|nil
---@field npcID integer|nil
---@field container boolean
---@field at number client clock (GetTime) when the window opened
---@field place LootPlace|nil where the player stood then

-- Adds the slots of a loot window that just opened (rare or better, of unknown quality, or quest line items) to `opened`, and drops the
-- ones older than SLOT_SECONDS. Slots only tell the quality, creature and place of a loot line: counting happens per
-- loot line, so a window opened twice on the same corpse adds slots that simply expire.
---@param opened OpenedLootSlot[]
---@param slots LootSlotReading[]
---@param place LootPlace|nil
---@param clock number
function ItemSources.NoteSlots(opened, slots, place, clock)
    for index = #opened, 1, -1 do
        if clock - opened[index].at > ItemSources.SLOT_SECONDS then table.remove(opened, index) end
    end
    for _, slot in ipairs(slots or {}) do
        if type(slot) == "table" and type(slot.itemID) == "number"
            and (slot.quality == nil or ItemSources.Counted(slot.itemID, slot.quality)) then
            opened[#opened + 1] = { itemID = slot.itemID, quality = slot.quality, npcID = slot.npcID,
                container = slot.container == true, at = clock, place = place }
        end
    end
    while #opened > 50 do table.remove(opened, 1) end
end

-- Takes the oldest noted slot of an item (one loot line uses up one slot), or nil.
---@param opened OpenedLootSlot[]
---@param itemID integer
---@param clock number
---@return OpenedLootSlot|nil
function ItemSources.TakeSlot(opened, itemID, clock)
    for index, slot in ipairs(opened) do
        if slot.itemID == itemID and clock - slot.at <= ItemSources.SLOT_SECONDS then
            table.remove(opened, index)
            return slot
        end
    end
    return nil
end

-- Remembers an instance's name as this client showed it (this client only, never sent).
---@param instanceID any
---@param instanceName any
function ItemSources.NoteInstanceName(instanceID, instanceName)
    if not addon.Utility.SafeInteger(instanceID, 1, MAXIMUM_MAP) or not addon.Utility.CleanString(instanceName, 80) then return end
    database().lootNames = database().lootNames or {}
    database().lootNames[instanceID] = instanceName
end

------------------------------------------------------------------ views

---@class LootPlaceLookups
---@field instanceName? fun(instanceID: integer): string|nil
---@field mapName? fun(mapID: integer): string|nil
---@field npcName? fun(npcID: integer): string|nil

-- The area of a place as text in the viewer's language: "Scholomance", "Felwood 45, 62", "unknown place".
---@param parsed ParsedLootPlace
---@param lookups? LootPlaceLookups
---@return string
function ItemSources.AreaText(parsed, lookups)
    local Text, Format = addon.Text, addon.Locale.Format
    lookups = lookups or {}
    if parsed.kind == "i" then
        local name = (lookups.instanceName and lookups.instanceName(parsed.instanceID))
            or (database().lootNames and database().lootNames[parsed.instanceID])
        return name or Format(Text["Instance #{id}"], { id = parsed.instanceID })
    end
    if parsed.kind == "m" then
        local name = lookups.mapName and lookups.mapName(parsed.mapID) or Format(Text["Map #{id}"], { id = parsed.mapID })
        return ("%s %d, %d"):format(name, parsed.x, parsed.y)
    end
    return Text["unknown place"]
end

-- A place with its creature: "Scholomance (Ras Frostwhisper)"; the creature only when known.
---@param parsed ParsedLootPlace
---@param lookups? LootPlaceLookups
---@return string
function ItemSources.PlaceText(parsed, lookups)
    local areaText = ItemSources.AreaText(parsed, lookups)
    if not parsed.npcID then return areaText end
    local npcName = lookups and lookups.npcName and lookups.npcName(parsed.npcID)
        or addon.Locale.Format(addon.Text["npc #{id}"], { id = parsed.npcID })
    return ("%s (%s)"):format(areaText, npcName)
end

---@class LootPlaceRow
---@field key string the area key (creatures of one area are joined)
---@field parsed ParsedLootPlace
---@field count integer guild loot count there
---@field last integer
---@field npcs table<integer, integer> npc id -> count
---@field folded? boolean only known from the shipped data (places the guild saw before, folded in by the tool)

---@class DropViewRow
---@field key integer the item id (row key)
---@field itemID integer
---@field name string
---@field places LootPlaceRow[] most looted first
---@field place string the top place as text, "" when none
---@field placeCount integer
---@field seen integer guild loot count
---@field looterCount integer
---@field looters string[] canonical names, most loots first
---@field looterNames string short names, joined
---@field last integer
---@field mine boolean I looted it

-- The places of an item over every record held here, most looted first, then the places of earlier guild loot that
-- the shipped data holds (the dataset's `f`, count 0); creatures of one area are joined.
---@param itemID integer
---@return LootPlaceRow[] places
---@return table<string, integer> looters name -> count
function ItemSources.Places(itemID)
    local byArea, looters = {}, {}
    for owner, record in pairs(database().lootp) do
        for key, entry in pairs(record.items[itemID] or {}) do
            local parsed = ItemSources.ParsePlace(key)
            if parsed then
                local placeRow = byArea[parsed.area]
                if not placeRow then
                    placeRow = { key = parsed.area, parsed = ItemSources.ParsePlace(parsed.area), count = 0, last = 0, npcs = {} }
                    byArea[parsed.area] = placeRow
                end
                placeRow.count = placeRow.count + entry.n
                if entry.t > placeRow.last then placeRow.last = entry.t end
                if parsed.npcID then placeRow.npcs[parsed.npcID] = (placeRow.npcs[parsed.npcID] or 0) + entry.n end
                looters[owner] = (looters[owner] or 0) + entry.n
            end
        end
    end
    local shipped = classicData().items[itemID]
    for _, key in ipairs(shipped and shipped.f or {}) do
        local parsed = ItemSources.ParsePlace(key)
        if parsed and parsed.kind ~= "u" then
            local placeRow = byArea[parsed.area]
            if not placeRow then
                placeRow = { key = parsed.area, parsed = ItemSources.ParsePlace(parsed.area), count = 0, last = 0, npcs = {},
                    folded = true }
                byArea[parsed.area] = placeRow
            end
            if parsed.npcID and not placeRow.npcs[parsed.npcID] then placeRow.npcs[parsed.npcID] = 0 end
        end
    end
    local places = {}
    for _, placeRow in pairs(byArea) do places[#places + 1] = placeRow end
    table.sort(places, function(left, right)
        -- an unknown place goes last whatever its count
        if (left.parsed.kind == "u") ~= (right.parsed.kind == "u") then return right.parsed.kind == "u" end
        if left.count ~= right.count then return left.count > right.count end
        return left.key < right.key
    end)
    return places, looters
end

-- The npc of a place row that was seen most, or nil.
---@param placeRow LootPlaceRow
---@return integer|nil
function ItemSources.TopNpc(placeRow)
    local bestID, bestCount
    for npcID, count in pairs(placeRow.npcs) do
        if not bestCount or count > bestCount or (count == bestCount and npcID < bestID) then bestID, bestCount = npcID, count end
    end
    return bestID
end

-- A place row as text: its area, with the creature seen most there.
---@param placeRow LootPlaceRow
---@param lookups? LootPlaceLookups
---@return string
function ItemSources.PlaceRowText(placeRow, lookups)
    local parsed = { kind = placeRow.parsed.kind, instanceID = placeRow.parsed.instanceID, mapID = placeRow.parsed.mapID,
        x = placeRow.parsed.x, y = placeRow.parsed.y, npcID = ItemSources.TopNpc(placeRow), area = placeRow.key }
    return ItemSources.PlaceText(parsed, lookups)
end

---@class LootPin
---@field map integer uiMap id
---@field x number percent 0..100
---@field y number percent 0..100
---@field text string the place as text
---@field last integer server time of the newest loot there (0 for a place only the shipped data knows)

-- The map pin of a place row, or nil when it has no map position (an instance, an unknown place).
---@param placeRow LootPlaceRow
---@param lookups? LootPlaceLookups
---@return LootPin|nil
function ItemSources.PlacePin(placeRow, lookups)
    local parsed = placeRow and placeRow.parsed
    if not parsed or parsed.kind ~= "m" then return nil end
    return { map = parsed.mapID, x = parsed.x, y = parsed.y, text = ItemSources.PlaceRowText(placeRow, lookups),
        last = placeRow.last or 0 }
end

-- The pin of the newest loot of an item that has a map position (mine or the guild's), or nil. Places that only the
-- shipped data knows carry no time and are never picked.
---@param itemID any
---@param lookups? LootPlaceLookups
---@return LootPin|nil
function ItemSources.LatestPin(itemID, lookups)
    if not addon.Utility.SafeInteger(itemID, 1, MAXIMUM_ID) then return nil end
    local best
    for _, placeRow in ipairs(ItemSources.Places(itemID)) do
        if placeRow.parsed.kind == "m" and placeRow.count > 0 and placeRow.last > 0
            and (not best or placeRow.last > best.last or (placeRow.last == best.last and placeRow.key < best.key)) then
            best = placeRow
        end
    end
    return best and ItemSources.PlacePin(best, lookups) or nil
end

---@class DropRowFilter
---@field text? string search: item, place or member
---@field me? string my canonical name

-- One row per item that I or the guild looted (the Misc "Drops" table).
---@param filter DropRowFilter|nil
---@param itemName fun(itemID: integer): string|nil
---@param lookups? LootPlaceLookups
---@return DropViewRow[]
function ItemSources.DropRows(filter, itemName, lookups)
    local Utility, Format, Text = addon.Utility, addon.Locale.Format, addon.Text
    filter = filter or {}
    local itemIDs = {}
    for _, record in pairs(database().lootp) do
        for itemID in pairs(record.items) do itemIDs[itemID] = true end
    end
    local needle = type(filter.text) == "string" and filter.text:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
    local rows = {}
    for itemID in pairs(itemIDs) do
        local places, looterCounts = ItemSources.Places(itemID)
        if #places > 0 then
            local looters, seen, last = {}, 0, 0
            for owner, count in pairs(looterCounts) do looters[#looters + 1] = owner; seen = seen + count end
            table.sort(looters, function(left, right)
                if looterCounts[left] ~= looterCounts[right] then return looterCounts[left] > looterCounts[right] end
                return left < right
            end)
            for _, placeRow in ipairs(places) do if placeRow.last > last then last = placeRow.last end end
            local shortNames = {}
            for index, owner in ipairs(looters) do shortNames[index] = Utility.ShortName(owner) or owner end
            local placeText = ItemSources.PlaceRowText(places[1], lookups)
            if #places > 1 then placeText = placeText .. " " .. Format(Text["+{n} more"], { n = #places - 1 }) end
            local row = { key = itemID, itemID = itemID, name = itemName(itemID) or Format(Text["Item #{id}"], { id = itemID }),
                places = places, place = placeText, placeCount = #places, seen = seen, looterCount = #looters,
                looters = looters, looterNames = table.concat(shortNames, ", "), last = last,
                mine = filter.me ~= nil and looterCounts[filter.me] ~= nil }
            local keep = needle == ""
            if not keep then
                local haystack = (row.name .. " " .. row.looterNames):lower()
                for _, placeRow in ipairs(places) do haystack = haystack .. " " .. ItemSources.PlaceRowText(placeRow, lookups):lower() end
                keep = haystack:find(needle, 1, true) ~= nil
            end
            if keep then rows[#rows + 1] = row end
        end
    end
    table.sort(rows, function(left, right)
        if left.name ~= right.name then return left.name < right.name end
        return left.itemID < right.itemID
    end)
    return rows
end

------------------------------------------------------------------ merge with the Classic data (Core/Data/ItemSourceDataset.lua)

---@class ItemSourceLookups: LootPlaceLookups
---@field areaName? fun(zoneID: integer): string|nil a Wowhead / AreaTable zone id
---@field questName? fun(questID: integer): string|nil
---@field recipeName? fun(recipeID: integer): string|nil
---@field itemName? fun(itemID: integer): string|nil
---@field isOnline? fun(playerName: string): boolean

---@alias ItemSourceBadge "D"|"F"|"D+F"

---@class ItemSourceLine
---@field kind "drop"|"world"|"vendor"|"trainer"|"recipeItem"|"quest"|"crafter"
---@field text string the line in the viewer's language
---@field badge? ItemSourceBadge D: the Classic data, F: seen on Forever, D+F: both
---@field count? integer guild loot count (drops)
---@field chance? number drop chance in percent (Classic data)
---@field skill? integer skill to learn (trainers)
---@field npcID? integer
---@field itemID? integer recipe items
---@field recipeID? integer
---@field online? boolean crafters
---@field name? string crafters: canonical name
---@field pin? LootPin drops seen on Forever: the newest of their places that has a map position

---@class ItemSourceGroup
---@field key "drops"|"vendors"|"recipe"|"quests"|"crafters"
---@field lines ItemSourceLine[]

---@class ItemSourceMerge
---@field itemID integer
---@field groups ItemSourceGroup[] non-empty groups in display order
---@field mismatches string[] where the Classic data and Forever disagree, in the viewer's language
---@field empty boolean no source known at all

ItemSources.MAXIMUM_DATASET_DROPS = 12   -- Classic drop lines shown per item (the most likely first)
ItemSources.GROUP_ORDER = { "drops", "vendors", "recipe", "quests", "crafters" }

---@param text any
---@return string
local function folded(text) return type(text) == "string" and text:lower() or "" end

---@param npcID integer
---@param lookups ItemSourceLookups
---@return string
local function npcText(npcID, lookups)
    return lookups.npcName and lookups.npcName(npcID) or addon.Locale.Format(addon.Text["npc #{id}"], { id = npcID })
end

---@param zoneID integer|nil
---@param lookups ItemSourceLookups
---@return string|nil
local function zoneText(zoneID, lookups)
    if not zoneID or zoneID < 1 then return nil end
    return lookups.areaName and lookups.areaName(zoneID) or addon.Locale.Format(addon.Text["Zone #{id}"], { id = zoneID })
end

---@param npcID integer
---@param zoneID integer|nil
---@param lookups ItemSourceLookups
---@return string
local function npcWithZone(npcID, zoneID, lookups)
    local zone = zoneText(zoneID, lookups)
    if not zone then return npcText(npcID, lookups) end
    return ("%s (%s)"):format(npcText(npcID, lookups), zone)
end

---@param left? ItemSourceBadge
---@param right? ItemSourceBadge
---@return ItemSourceBadge|nil
local function joinBadges(left, right)
    if not left then return right end
    if not right or left == right then return left end
    return "D+F"
end

-- The recipes an item teaches (a recipe item): the shipped recipe dataset, the found facts, the Classic data.
---@param itemID integer
---@return table<integer, true>
local function recipesTaughtBy(itemID)
    local recipes = {}
    local recipeDataset = addon.RecipeDataset
    if recipeDataset and recipeDataset.items and recipeDataset.items[itemID] then recipes[recipeDataset.items[itemID]] = true end
    for _, record in pairs(database().found or {}) do
        for key in pairs(record.f or {}) do
            local recipeID, kind, ref = addon.Discovery.ParseKey(key)
            if recipeID and kind == "i" and ref == itemID then recipes[recipeID] = true end
        end
    end
    for recipeID, entry in pairs(classicData().recipes) do
        for _, teachingItem in ipairs(entry.i or {}) do if teachingItem == itemID then recipes[recipeID] = true end end
    end
    return recipes
end

-- The recipes that make an item: the client's recipe index, the Classic data.
---@param itemID integer
---@return table<integer, true>
function ItemSources.RecipesMaking(itemID)
    local recipes = {}
    if addon.RecipeIndex then
        for _, recipeID in ipairs(addon.RecipeIndex.FindByCraftedItem(itemID)) do recipes[recipeID] = true end
    end
    local entry = classicData().items[itemID]
    for _, spellID in ipairs(entry and entry.c or {}) do recipes[spellID] = true end
    for recipeID, catalogEntry in pairs(database().catalog or {}) do
        if type(catalogEntry) == "table" and catalogEntry.produces == itemID then recipes[recipeID] = true end
    end
    return recipes
end

---@param set table<integer, true>
---@return integer[]
local function sortedSet(set)
    local list = {}
    for key in pairs(set) do list[#list + 1] = key end
    table.sort(list)
    return list
end

-- Drops: the Classic creatures, each matched with the guild's loot places by creature id or by zone name; places the
-- Classic data does not list are flagged when it lists any.
---@param itemID integer
---@param lookups ItemSourceLookups
---@param mismatches string[]
---@return ItemSourceLine[]
local function dropLines(itemID, lookups, mismatches)
    local Format, Text = addon.Locale.Format, addon.Text
    local entry = classicData().items[itemID] or {}
    local places = ItemSources.Places(itemID)
    local matched, lines = {}, {}
    local areaNames = {}
    for index, placeRow in ipairs(places) do
        if placeRow.parsed.kind ~= "u" then areaNames[index] = folded(ItemSources.AreaText(placeRow.parsed, lookups)) end
    end
    local classicDrops = entry.d or {}
    for position, drop in ipairs(classicDrops) do
        if position > ItemSources.MAXIMUM_DATASET_DROPS then
            lines[#lines + 1] = { kind = "drop", text = Format(Text["+{n} more"], { n = #classicDrops - ItemSources.MAXIMUM_DATASET_DROPS }) }
            break
        end
        local npcID, zoneID, chance = drop[1], drop[2], drop[3]
        local line = { kind = "drop", npcID = npcID, text = npcWithZone(npcID, zoneID, lookups), badge = "D",
            chance = (chance and chance > 0) and chance or nil }
        local zone = folded(zoneText(zoneID, lookups))
        for index, placeRow in ipairs(places) do
            if placeRow.npcs[npcID] or (zone ~= "" and areaNames[index] == zone) then
                matched[index] = true
                line.badge = "D+F"
                local seenCount = placeRow.npcs[npcID] or placeRow.count
                if seenCount > 0 then line.count = (line.count or 0) + seenCount end
                local pin = ItemSources.PlacePin(placeRow, lookups)
                if pin and (not line.pin or pin.last > line.pin.last) then line.pin = pin end
            end
        end
        lines[#lines + 1] = line
    end
    if entry.w then lines[#lines + 1] = { kind = "world", text = Text["World drop"], badge = "D" } end
    local classicKnown = #classicDrops > 0 or entry.w ~= nil
    for index, placeRow in ipairs(places) do
        if not matched[index] then
            local text = ItemSources.PlaceRowText(placeRow, lookups)
            lines[#lines + 1] = { kind = "drop", text = text, badge = "F", count = placeRow.count > 0 and placeRow.count or nil,
                npcID = ItemSources.TopNpc(placeRow), pin = ItemSources.PlacePin(placeRow, lookups) }
            if classicKnown and placeRow.parsed.kind ~= "u" and not entry.w then
                mismatches[#mismatches + 1] = Format(Text["Looted on Forever in {place}, not in the Classic data."], { place = text })
            end
        end
    end
    return lines
end

-- Compares one recipe's Forever sources with the Classic ones; only when both sides know something about it.
---@param recipeID integer
---@param foreverKeys table<string, string> "t:<npc>" / "i:<item>" -> text
---@param classicKeys table<string, string>
---@param lookups ItemSourceLookups
---@param mismatches string[]
local function compareRecipe(recipeID, foreverKeys, classicKeys, lookups, mismatches)
    if next(foreverKeys) == nil or next(classicKeys) == nil then return end
    local Format, Text = addon.Locale.Format, addon.Text
    local recipe = lookups.recipeName and lookups.recipeName(recipeID) or Format(Text["Recipe #{id}"], { id = recipeID })
    for _, key in ipairs(addon.Utility.SortedKeys(foreverKeys)) do
        if not classicKeys[key] then
            mismatches[#mismatches + 1] = Format(Text["{recipe}: {source} on Forever, not in the Classic data."],
                { recipe = recipe, source = foreverKeys[key] })
        end
    end
    for _, key in ipairs(addon.Utility.SortedKeys(classicKeys)) do
        if not foreverKeys[key] then
            mismatches[#mismatches + 1] = Format(Text["{recipe}: {source} in the Classic data, not seen on Forever yet."],
                { recipe = recipe, source = classicKeys[key] })
        end
    end
end

-- How to learn the recipes behind an item (the recipe a recipe item teaches, the recipes that make the item):
-- trainers and recipe items, Forever (found facts, recipe dataset) against the Classic data.
---@param itemID integer
---@param lookups ItemSourceLookups
---@param mismatches string[]
---@return ItemSourceLine[]
local function recipeLines(itemID, lookups, mismatches)
    local Format, Text = addon.Locale.Format, addon.Text
    local recipes = recipesTaughtBy(itemID)
    for recipeID in pairs(ItemSources.RecipesMaking(itemID)) do recipes[recipeID] = true end
    local lines = {}
    for _, recipeID in ipairs(sortedSet(recipes)) do
        local byKey, foreverKeys, classicKeys = {}, {}, {}
        local function add(key, line, badge)
            local existing = byKey[key]
            if existing then
                existing.badge = joinBadges(existing.badge, badge)
                existing.skill = existing.skill or line.skill
            else
                line.badge = badge
                byKey[key] = line
                lines[#lines + 1] = line
            end
        end
        for _, source in ipairs(addon.Discovery and addon.Discovery.Sources(addon.Store, recipeID) or {}) do
            if source.kind == "t" and source.ref then
                local place = source.place
                local name = place and place.n or npcText(source.ref, lookups)
                local where = place and place.m and lookups.mapName and lookups.mapName(place.m)
                local text = where and ("%s (%s)"):format(name, where) or name
                foreverKeys["t:" .. source.ref] = text
                add("t:" .. recipeID .. ":" .. source.ref, { kind = "trainer", npcID = source.ref, recipeID = recipeID,
                    text = text, skill = source.l }, "F")
            elseif source.kind == "i" and source.ref and source.ref ~= itemID then
                local text = lookups.itemName and lookups.itemName(source.ref) or Format(Text["Item #{id}"], { id = source.ref })
                foreverKeys["i:" .. source.ref] = text
                add("i:" .. recipeID .. ":" .. source.ref, { kind = "recipeItem", itemID = source.ref, recipeID = recipeID,
                    text = text, skill = source.l }, "F")
            elseif source.kind == "i" and source.ref == itemID then
                foreverKeys["i:" .. itemID] = lookups.itemName and lookups.itemName(itemID) or Format(Text["Item #{id}"], { id = itemID })
            end
        end
        local classic = classicData().recipes[recipeID] or {}
        for _, trainer in ipairs(classic.t or {}) do
            local text = npcWithZone(trainer[1], trainer[2], lookups)
            classicKeys["t:" .. trainer[1]] = text
            add("t:" .. recipeID .. ":" .. trainer[1], { kind = "trainer", npcID = trainer[1], recipeID = recipeID, text = text }, "D")
        end
        for _, teachingItem in ipairs(classic.i or {}) do
            local text = lookups.itemName and lookups.itemName(teachingItem) or Format(Text["Item #{id}"], { id = teachingItem })
            classicKeys["i:" .. teachingItem] = text
            if teachingItem ~= itemID then
                add("i:" .. recipeID .. ":" .. teachingItem, { kind = "recipeItem", itemID = teachingItem, recipeID = recipeID,
                    text = text }, "D")
            end
        end
        compareRecipe(recipeID, foreverKeys, classicKeys, lookups, mismatches)
    end
    return lines
end

-- Vendors: the Classic data's, and the vendors members found selling the recipe item (found facts "v").
---@param itemID integer
---@param lookups ItemSourceLookups
---@param mismatches string[]
---@return ItemSourceLine[]
local function vendorLines(itemID, lookups, mismatches)
    local Format, Text = addon.Locale.Format, addon.Text
    local lines, byNpc, foreverNpcs, classicNpcs = {}, {}, {}, {}
    local entry = classicData().items[itemID] or {}
    for _, vendor in ipairs(entry.v or {}) do
        local line = { kind = "vendor", npcID = vendor[1], text = npcWithZone(vendor[1], vendor[2], lookups), badge = "D" }
        byNpc[vendor[1]] = line
        classicNpcs[vendor[1]] = line.text
        lines[#lines + 1] = line
    end
    for recipeID in pairs(recipesTaughtBy(itemID)) do
        for _, source in ipairs(addon.Discovery and addon.Discovery.Sources(addon.Store, recipeID) or {}) do
            if source.kind == "v" and source.ref then
                local place = source.place
                local name = place and place.n or npcText(source.ref, lookups)
                local where = place and place.m and lookups.mapName and lookups.mapName(place.m)
                local text = where and ("%s (%s)"):format(name, where) or name
                foreverNpcs[source.ref] = text
                if byNpc[source.ref] then
                    byNpc[source.ref].badge = joinBadges(byNpc[source.ref].badge, "F")
                else
                    byNpc[source.ref] = { kind = "vendor", npcID = source.ref, text = text, badge = "F" }
                    lines[#lines + 1] = byNpc[source.ref]
                end
            end
        end
    end
    if next(foreverNpcs) and next(classicNpcs) then
        for _, npcID in ipairs(addon.Utility.SortedKeys(foreverNpcs)) do
            if not classicNpcs[npcID] then
                mismatches[#mismatches + 1] = Format(Text["Sold on Forever by {npc}, not in the Classic data."], { npc = foreverNpcs[npcID] })
            end
        end
    end
    return lines
end

-- Quests: rewards of the shipped quest lines and the Classic data's quest rewards.
---@param itemID integer
---@param lookups ItemSourceLookups
---@return ItemSourceLine[]
local function questLines(itemID, lookups)
    local questIDs = {}
    local questLineDataset = addon.QuestLineDataset
    for questID, record in pairs(questLineDataset and questLineDataset.quests or {}) do
        for _, listName in ipairs({ "reward", "choice" }) do
            for _, rewardID in ipairs(record[listName] or {}) do if rewardID == itemID then questIDs[questID] = true end end
        end
    end
    local entry = classicData().items[itemID] or {}
    for _, questID in ipairs(entry.q or {}) do questIDs[questID] = true end
    local lines = {}
    for _, questID in ipairs(sortedSet(questIDs)) do
        lines[#lines + 1] = { kind = "quest", text = lookups.questName and lookups.questName(questID)
            or addon.Locale.Format(addon.Text["Quest #{id}"], { id = questID }), badge = "D" }
    end
    return lines
end

-- Crafters: guild members who know a recipe that makes the item, online first, then by rank.
---@param itemID integer
---@param lookups ItemSourceLookups
---@return ItemSourceLine[]
local function crafterLines(itemID, lookups)
    local rows, seen = {}, {}
    for recipeID in pairs(ItemSources.RecipesMaking(itemID)) do
        for _, row in ipairs(addon.Store.Crafters(recipeID)) do
            if not seen[row.name] then
                seen[row.name] = true
                rows[#rows + 1] = { name = row.name, rank = row.rank or 0,
                    online = lookups.isOnline ~= nil and lookups.isOnline(row.name) == true }
            end
        end
    end
    table.sort(rows, function(left, right)
        if left.online ~= right.online then return left.online end
        if left.rank ~= right.rank then return left.rank > right.rank end
        return left.name < right.name
    end)
    local lines = {}
    for index, row in ipairs(rows) do
        lines[index] = { kind = "crafter", name = row.name, online = row.online, badge = "F", skill = row.rank,
            text = addon.Utility.ShortName(row.name) or row.name }
    end
    return lines
end

-- Every known source of an item, grouped, with badges and the places where the Classic data and Forever disagree.
---@param itemID any
---@param lookups? ItemSourceLookups
---@return ItemSourceMerge|nil
function ItemSources.Merge(itemID, lookups)
    if not addon.Utility.SafeInteger(itemID, 1, MAXIMUM_ID) then return nil end
    lookups = lookups or {}
    local mismatches = {}
    local byKey = {
        drops = dropLines(itemID, lookups, mismatches),
        vendors = vendorLines(itemID, lookups, mismatches),
        recipe = recipeLines(itemID, lookups, mismatches),
        quests = questLines(itemID, lookups),
        crafters = crafterLines(itemID, lookups),
    }
    local groups = {}
    for _, key in ipairs(ItemSources.GROUP_ORDER) do
        if #byKey[key] > 0 then groups[#groups + 1] = { key = key, lines = byKey[key] } end
    end
    return { itemID = itemID, groups = groups, mismatches = mismatches, empty = #groups == 0 }
end

-- The one tooltip line of an item: "Drops in: <place> +N more" (the guild's loot places by count, then the Classic
-- creatures by chance), or "Sold by: <npc>" when nothing drops it; nil when neither is known.
---@param itemID any
---@param lookups? ItemSourceLookups
---@return string|nil
function ItemSources.TooltipLine(itemID, lookups)
    if not addon.Utility.SafeInteger(itemID, 1, MAXIMUM_ID) then return nil end
    lookups = lookups or {}
    local Format, Text = addon.Locale.Format, addon.Text
    local placeTexts, seenZones, seenNpcs = {}, {}, {}
    for _, placeRow in ipairs(ItemSources.Places(itemID)) do
        placeTexts[#placeTexts + 1] = ItemSources.PlaceRowText(placeRow, lookups)
        if placeRow.parsed.kind ~= "u" then seenZones[folded(ItemSources.AreaText(placeRow.parsed, lookups))] = true end
        for npcID in pairs(placeRow.npcs) do seenNpcs[npcID] = true end
    end
    local entry = classicData().items[itemID]
    for _, drop in ipairs(entry and entry.d or {}) do
        local zone = folded(zoneText(drop[2], lookups))
        if not seenNpcs[drop[1]] and not (zone ~= "" and seenZones[zone]) then
            seenNpcs[drop[1]] = true
            placeTexts[#placeTexts + 1] = npcWithZone(drop[1], drop[2], lookups)
        end
    end
    if #placeTexts == 0 and entry and entry.w then placeTexts[1] = Text["World drop"] end
    if #placeTexts > 0 then
        local placeText = placeTexts[1]
        if #placeTexts > 1 then placeText = placeText .. " " .. Format(Text["+{n} more"], { n = #placeTexts - 1 }) end
        return Format(Text["Drops in: {place}"], { place = placeText })
    end
    local vendors = vendorLines(itemID, lookups, {})
    if #vendors > 0 then
        local vendorText = vendors[1].text
        if #vendors > 1 then vendorText = vendorText .. " " .. Format(Text["+{n} more"], { n = #vendors - 1 }) end
        return Format(Text["Sold by: {npc}"], { npc = vendorText })
    end
    return nil
end

-- counts for the diagnostics: number of records, number of items over all records
---@return integer recordCount
---@return integer itemCount
function ItemSources.Counts()
    local itemCount = 0
    for _, record in pairs(database().lootp) do itemCount = itemCount + addon.Utility.Count(record.items) end
    return addon.Utility.Count(database().lootp), itemCount
end
