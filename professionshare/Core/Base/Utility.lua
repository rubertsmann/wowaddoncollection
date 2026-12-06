local addonName, addon = ...

-- Shared helpers (player names and realms, tables, untrusted input, UTF-8 text) live in LibGuildSync-1.0 (Utility.lua),
-- shared with every addon that embeds it: the realm spellings and surnames it learns belong to the player. This table
-- reads everything from there and adds what is ProfessionShare's own: who "me" is in ProfessionShare's saved data.
---@class UtilityModule
local Utility = setmetatable({}, { __index = LibStub("LibGuildSync-1.0").Utility })
addon.Utility = Utility

-- My "Name-Realm": the stored identity, else the client's (before Store.Init or PLAYER_LOGIN). nil when neither is known.
---@return string|nil
function Utility.Me()
    local database = addon.Store and addon.Store.db   -- nil before Store.Init
    if database and database.me then return database.me end
    -- Api is client-only: the offline tests run this without it
    local playerInformation = addon.Api and addon.Api.GetPlayerInformation()
    return playerInformation and playerInformation.name
end

------------------------------------------------------------------ tolerant reading of peer data

-- A tolerant read looks at no more than this many times its entry limit: a hostile map costs bounded time.
Utility.READ_CEILING_FACTOR = 10

-- A short well-formed value name (a location, kind, state): 1..16 letters, digits or "_". A newer build may send one
-- this build does not know; such an entry is skipped. Any other value is malformed.
---@param value any
---@return boolean
function Utility.IsToken(value)
    return type(value) == "string" and #value >= 1 and #value <= 16 and value:match("^[%w_]+$") ~= nil
end

-- What a readEntry of ReadTolerant returns for a well-formed entry this build does not read.
Utility.SKIP = setmetatable({}, { __tostring = function() return "SKIP" end })

-- Reads an untrusted map entry by entry. readEntry(key, value) returns the clean value, Utility.SKIP for a well-formed
-- entry this build does not read (skipped), or nil for a malformed one (then the whole read fails). At most `limit` entries
-- are kept: the first in `comesFirst` order (default: SortedKeys order), so every client keeps the same ones. Reading
-- stops after limit * READ_CEILING_FACTOR entries; the rest is not looked at.
---@param map any
---@param limit integer
---@param readEntry fun(key: any, value: any): any
---@param comesFirst? fun(leftKey: any, leftValue: any, rightKey: any, rightValue: any): boolean a strict order
---@return table|nil cleanMap nil when `map` is not a table or holds a malformed entry
---@return integer skippedCount entries skipped as unknown or cut over the limit
function Utility.ReadTolerant(map, limit, readEntry, comesFirst)
    if type(map) ~= "table" then return nil, 0 end
    local cleanMap, keptKeys, skippedCount, readCount = {}, {}, 0, 0
    local ceiling = limit * Utility.READ_CEILING_FACTOR
    for key, value in pairs(map) do
        readCount = readCount + 1
        if readCount > ceiling then skippedCount = skippedCount + 1 break end
        local entry = readEntry(key, value)
        if entry == nil then return nil, 0 end
        if entry == Utility.SKIP then skippedCount = skippedCount + 1
        else cleanMap[key] = entry; keptKeys[#keptKeys + 1] = key end
    end
    if #keptKeys > limit then
        if comesFirst then
            table.sort(keptKeys, function(left, right) return comesFirst(left, cleanMap[left], right, cleanMap[right]) end)
        else
            keptKeys = Utility.SortedKeys(cleanMap)
        end
        for index = limit + 1, #keptKeys do cleanMap[keptKeys[index]] = nil end
        skippedCount = skippedCount + #keptKeys - limit
    end
    return cleanMap, skippedCount
end
