local addonName, addon = ...

-- SavedVariables schema and queries. Pure Lua (no WoW calls) so it runs in the offline tests.
--   games[playerName] = GameRecord: that character's game results (Core/Data/Games.lua; the field names are the wire format)
--   ui                = window settings (stakes, scope, selected game, UI language override)
--   me                = my canonical "Name-Realm"
--   characters[name]  = one character's local state (never sent): caught (AzeCaught: collection, companions, journal,
--                       ledger, items, arena), runner, lanes, survivorPending, dashPending. Store.Character() is the
--                       bound character's; GuildGamesDB is account-wide, so every character keeps its own.
--   legacy            = the account-wide state of schema 3, until the first character bound after the update claims it
--   ui.caught         = AzeCaught settings shared by the account: icon, notify, verbose
--   debug, trace      = the log and the network trace rings
---@class StoreModule
---@field db table the SavedVariables table this session uses
local Store = {}
addon.Store = Store

-- Schema history:
--   1  0.1.0   games (moved from TalentShare 0.6.0; nothing imported)
--   2  0.2.0   db.caught (AzeCaught)
--   3  0.11.0  db.caught.roster: every catch its own companion (moved by AzeCaught.SanitizePersisted)
Store.SCHEMA = 4   -- 4  0.19.0  db.characters: the local state per character (db.legacy until claimed)

-- the parts of the local state that belong to one character
Store.CHARACTER_KEYS = { "caught", "runner", "lanes" }
Store.PENDING_KEYS = { "survivorPending", "dashPending" }

local SECONDS_PER_DAY = 86400
Store.TIME_SLACK = SECONDS_PER_DAY        -- timestamps further than this into the future are rejected (clock skew is seconds)

-- Upper bound for timestamps (rev, play times). If the clock is not usable yet (server time still 0, or a unit test),
-- "the future" cannot be judged: no upper bound, so a slow clock never wipes saved data.
---@return number
function Store.Horizon()
    local now = addon.Utility.Now()
    if now < 1000000000 then return math.huge end
    return now + Store.TIME_SLACK
end

-- every top-level table present (missing or wrong-typed ones become empty)
---@param savedVariables table|nil
---@return table
local function withAllTables(savedVariables)
    savedVariables = savedVariables or {}
    savedVariables.schema = Store.SCHEMA
    for _, key in ipairs({ "games", "ui", "debug", "trace", "characters" }) do
        if type(savedVariables[key]) ~= "table" then savedVariables[key] = {} end
    end
    return savedVariables
end

---@alias MigrationStatus "ok"|"migrated"|"reset"|"newer"

-- schema n -> n+1
---@type table<integer, fun(savedVariables: table)>
local MIGRATIONS = {
    -- 1 -> 2: AzeCaught's local state starts empty; game records are unchanged
    [1] = function(savedVariables) savedVariables.caught = {} end,
    -- 2 -> 3: only a marker; AzeCaught.SanitizePersisted builds the roster from the collection. The marker and not a
    -- missing db.caught.roster decides: a journal line written earlier in the load (AzeCaught.State) creates an empty one.
    [2] = function(savedVariables)
        if type(savedVariables.caught) == "table" then savedVariables.caught.moveRoster = true end
    end,
    -- 3 -> 4: the account-wide state waits in db.legacy for the first character bound; the settings shared by the
    -- account move to ui.caught
    [3] = function(savedVariables)
        local legacy, ui = {}, type(savedVariables.ui) == "table" and savedVariables.ui or {}
        savedVariables.ui = ui
        for _, key in ipairs(Store.CHARACTER_KEYS) do
            if type(savedVariables[key]) == "table" then legacy[key] = savedVariables[key] end
            savedVariables[key] = nil
        end
        for _, key in ipairs(Store.PENDING_KEYS) do
            if type(ui[key]) == "table" then legacy[key] = ui[key] end
            ui[key] = nil
        end
        local caught = legacy.caught
        if caught then
            ui.caught = { icon = caught.icon, notify = caught.notify, verbose = caught.verbose }
            caught.icon, caught.notify, caught.verbose = nil, nil, nil
        end
        if next(legacy) ~= nil then
            legacy.me = type(savedVariables.me) == "string" and savedVariables.me or nil
            savedVariables.legacy = legacy
        end
    end,
}
-- migrations whose failure must not drop the game records (they hold every character's casino results)
local KEEPS_GAMES = { [3] = true }

---@param savedVariables any
---@return table|nil
---@return MigrationStatus
function Store.Migrate(savedVariables)
    if type(savedVariables) ~= "table" then return nil, "reset" end
    local schemaVersion = savedVariables.schema
    if schemaVersion == nil then schemaVersion = Store.SCHEMA end
    if not addon.Utility.SafeInteger(schemaVersion, 1, 1000000) then return nil, "reset" end
    if schemaVersion > Store.SCHEMA then return nil, "newer" end
    local migrated = schemaVersion < Store.SCHEMA
    while schemaVersion < Store.SCHEMA do
        local migration = MIGRATIONS[schemaVersion]
        if migration then
            local ok, errorMessage = pcall(migration, savedVariables)
            if not ok and KEEPS_GAMES[schemaVersion] then
                addon.Log.Exception("store.migrate", "a saved-data migration failed; the data was left as it was",
                    errorMessage, { fromSchema = schemaVersion, toSchema = schemaVersion + 1 })
            elseif not ok then
                savedVariables.games = {}
                addon.Log.Exception("store.migrate", "a saved-data migration failed; game records were dropped",
                    errorMessage, { fromSchema = schemaVersion, toSchema = schemaVersion + 1 })
            end
        end
        schemaVersion = schemaVersion + 1
        savedVariables.schema = schemaVersion
    end
    return savedVariables, migrated and "migrated" or "ok"
end

-- Re-validates the account-wide records on load (SavedVariables are untrusted). A character's own state is checked
-- when it is bound (Store.SanitizeCharacter). Returns the number dropped.
---@param savedVariables table
---@return integer droppedCount
function Store.SanitizePersisted(savedVariables)
    local droppedCount = addon.Games.SanitizePersisted(savedVariables)
    addon.Trace.SanitizePersisted(savedVariables)
    droppedCount = droppedCount + addon.CreatureLibrary.SanitizePersisted(savedVariables)
    addon.OutsideDuels.SanitizeBlocks(savedVariables)
    local characters = {}
    for name, entry in pairs(savedVariables.characters) do
        if addon.Utility.IsSafeName(name) and type(entry) == "table" then characters[name] = entry else droppedCount = droppedCount + 1 end
    end
    savedVariables.characters = characters
    if savedVariables.legacy ~= nil and type(savedVariables.legacy) ~= "table" then savedVariables.legacy = nil end
    local ui = savedVariables.ui
    if ui.caught ~= nil then
        local settings = type(ui.caught) == "table" and ui.caught or {}
        ui.caught = { notify = settings.notify ~= false, verbose = settings.verbose == true or nil,
            icon = settings.icon ~= nil and addon.AzeCaught.CleanIconSettings(settings.icon) or nil }
    end
    return droppedCount
end

-- Re-validates one character's state (when it is bound): `name` owns the arena entries and the pending stakes.
---@param entry table db.characters[name]
---@param name string
function Store.SanitizeCharacter(entry, name)
    local droppedCaught = addon.AzeCaught.SanitizePersisted(entry, name)
    if addon.Runner.SanitizePersisted(entry) then
        addon.AzeCaught.Journal("WARNING", "load", "invalid saved runner data was repaired", {})
    end
    if addon.LaneRunner.SanitizePersisted(entry) then
        addon.AzeCaught.Journal("WARNING", "load", "invalid saved Companion Surfer data was repaired", {})
    end
    for _, key in ipairs(Store.PENDING_KEYS) do
        local pending = entry[key]
        if pending ~= nil and not (type(pending) == "table" and pending.name == name) then
            entry[key] = nil
            addon.AzeCaught.Journal("WARNING", "load", "an invalid pending stake mark was dropped", { key = key })
        end
    end
    if droppedCaught > 0 then
        addon.AzeCaught.Journal("WARNING", "load", "invalid saved AzeCaught data was dropped", { count = droppedCaught })
    end
end

------------------------------------------------------------------ the character

-- Lines and state written before a character is bound (file load, ADDON_LOADED): handed to it by BindCharacter.
Store.scratch = nil

-- The state of the bound character (db.me): db.characters[db.me], created when missing. Before a character is bound
-- (no db.me), a scratch table for this session.
---@return table
function Store.Character()
    local database = Store.db
    if type(database) ~= "table" or type(database.me) ~= "string" then
        Store.scratch = Store.scratch or {}
        return Store.scratch
    end
    if type(database.characters) ~= "table" then database.characters = {} end
    local entry = database.characters[database.me]
    if type(entry) ~= "table" then
        entry = {}
        database.characters[database.me] = entry
    end
    return entry
end

-- missing, or an empty table (State() creates those)
local function isEmpty(value) return value == nil or (type(value) == "table" and next(value) == nil) end

-- Gives `target` every part of `source` it lacks (empty counts as lacking), inside `caught` too; what `target` has stays.
local function fillFrom(target, source)
    for key, value in pairs(source) do
        if key == "caught" and type(value) == "table" and type(target.caught) == "table" then
            for part, partValue in pairs(value) do
                if part ~= "journal" and isEmpty(target.caught[part]) then target.caught[part] = partValue end
            end
        elseif isEmpty(target[key]) then
            target[key] = value
        end
    end
end

-- Appends the journal lines of `from` to `into` (oldest first, bounded).
local function mergeJournal(into, from)
    local lines = type(from) == "table" and type(from.caught) == "table" and from.caught.journal
    if type(lines) ~= "table" or #lines == 0 then return end
    into.caught = type(into.caught) == "table" and into.caught or {}
    into.caught.journal = type(into.caught.journal) == "table" and into.caught.journal or {}
    local journal = into.caught.journal
    if journal == lines then return end   -- the whole state moved over: the lines are there already
    for _, line in ipairs(lines) do journal[#journal + 1] = line end
    while #journal > addon.AzeCaught.JOURNAL_ENTRIES do table.remove(journal, 1) end
end

-- The legacy state goes to `entry` (character `name`). What is keyed by another character's name stays with it: its
-- open arena fights and bets (the guild sees them in its record) and its pending stakes.
local function claimLegacy(database, entry, name, legacy)
    for _, key in ipairs(Store.CHARACTER_KEYS) do entry[key] = legacy[key] end
    local function other(otherName)
        local otherEntry = database.characters[otherName]
        if type(otherEntry) ~= "table" then otherEntry = {}; database.characters[otherName] = otherEntry end
        return otherEntry
    end
    for _, key in ipairs(Store.PENDING_KEYS) do
        local pending = legacy[key]
        if type(pending) == "table" and pending.name == name then entry[key] = pending
        elseif type(pending) == "table" and addon.Utility.IsSafeName(pending.name) then other(pending.name)[key] = pending end
    end
    local caught, owner = entry.caught, legacy.me
    if type(caught) == "table" and caught.arena ~= nil and addon.Utility.IsSafeName(owner) and owner ~= name then
        local otherEntry = other(owner)
        otherEntry.caught = type(otherEntry.caught) == "table" and otherEntry.caught or {}
        otherEntry.caught.arena = caught.arena
        caught.arena = nil
    end
end

-- Binds the logged-in character: db.me = name; its state is created (claiming db.legacy when it has none yet),
-- re-validated with `name` as the owner, and given the lines written before the bind. Nothing is written read-only.
---@param name string|nil canonical "Name-Realm"
---@return boolean bound
function Store.BindCharacter(name)
    local database = Store.db
    if type(database) ~= "table" or not addon.Utility.IsSafeName(name) then return false end
    database.me = name
    local scratch = Store.scratch
    Store.scratch = nil
    if database.readonly then return true end
    local entry = database.characters[name]
    local claimed = false
    if type(entry) ~= "table" then
        entry = {}
        database.characters[name] = entry
        if type(database.legacy) == "table" then
            claimLegacy(database, entry, name, database.legacy)
            database.legacy, claimed = nil, true
        end
    end
    Store.SanitizeCharacter(entry, name)
    mergeJournal(entry, scratch)
    addon.AzeCaught.Journal("INFORMATION", "load", "the character's state was bound",
        { claimedLegacy = claimed or nil, characters = addon.Utility.Count(database.characters) })
    return true
end

-- Moves character `oldName`'s state to `newName` (its name was completed after login). When both have state, what
-- `newName` has stays, it gets every part only `oldName` has (e.g. the old account state claimed under the early name,
-- next to the arena fights kept for the full name) and its journal lines; db.me follows when it was `oldName`.
---@param oldName string
---@param newName string
---@return boolean moved
function Store.RenameCharacter(oldName, newName)
    local database = Store.db
    if type(database) ~= "table" or oldName == newName or not addon.Utility.IsSafeName(newName) then return false end
    if database.me == oldName then database.me = newName end
    if database.readonly then return false end
    local characters = database.characters
    local source, target = characters[oldName], characters[newName]
    if type(source) ~= "table" then return false end
    characters[oldName] = nil
    if type(target) ~= "table" then
        characters[newName] = source
    else
        fillFrom(target, source)
        mergeJournal(target, source)
    end
    addon.AzeCaught.Journal("INFORMATION", "load", "the character's state moved to its full name", {})
    return true
end

-- Whether `name` is one of this account's characters (it has local state here).
---@param name string|nil
---@return boolean
function Store.IsOwnCharacter(name)
    local database = Store.db
    return type(name) == "string" and type(database) == "table" and type(database.characters) == "table"
        and type(database.characters[name]) == "table"
end

-- Returns savedVariables, status. The caller assigns `savedVariables` back to the SavedVariables global:
--   "newer": returns the ORIGINAL untouched table (the file keeps the newer data); this session runs on a throwaway
--            database that is never saved (db.readonly: plays are refused).
---@param savedVariables table|nil
---@return table
---@return MigrationStatus
function Store.Init(savedVariables)
    Store.scratch = nil
    if savedVariables == nil then
        savedVariables = withAllTables({})
        Store.db, addon.db = savedVariables, savedVariables
        return savedVariables, "ok"
    end
    local migratedVariables, status = Store.Migrate(savedVariables)
    if status == "newer" then
        local throwawayDatabase = withAllTables({})
        throwawayDatabase.readonly = true
        Store.db, addon.db = throwawayDatabase, throwawayDatabase
        addon.Log.Error("store.load", "saved data was written by a newer build; this session runs without saving",
            { savedSchema = savedVariables.schema, supportedSchema = Store.SCHEMA })
        return savedVariables, status
    end
    local loadedVariables = withAllTables(migratedVariables)
    -- the saved name is the last session's character, not necessarily this one: nothing is bound until BindCharacter
    loadedVariables.me = nil
    Store.db, addon.db = loadedVariables, loadedVariables
    local droppedCount = Store.SanitizePersisted(loadedVariables)
    if status == "reset" then
        addon.Log.Warning("store.load", "saved data was not usable and started empty", { savedType = type(savedVariables) })
    elseif status == "migrated" then
        addon.Log.Information("store.load", "saved data was migrated", { schema = Store.SCHEMA })
    end
    if droppedCount > 0 then
        addon.Log.Warning("store.load", "dropped invalid saved records", { count = droppedCount })
    end
    return loadedVariables, status
end

-- Every stored record under its canonical name (after a new spelling of my realm was learned). Two records that meet on
-- one key: the newer revision stays. Returns how many keys changed.
---@return integer changedCount
function Store.CanonicalizeStoredNames()
    local database = Store.db
    if not database then return 0 end
    local Utility = addon.Utility
    local gameRecords, changedCount = {}, 0
    for playerName, gameRecord in pairs(database.games) do
        local canonicalName = Utility.CanonicalName(playerName) or playerName
        if canonicalName ~= playerName then changedCount = changedCount + 1 end
        gameRecord.name = canonicalName
        local keptRecord = gameRecords[canonicalName]
        if not keptRecord or (keptRecord.rev or 0) < (gameRecord.rev or 0) then gameRecords[canonicalName] = gameRecord end
    end
    Utility.Refill(database.games, gameRecords)
    local characterNames = {}
    for playerName in pairs(database.characters) do characterNames[#characterNames + 1] = playerName end
    table.sort(characterNames)
    for _, playerName in ipairs(characterNames) do
        local canonicalName = Utility.CanonicalName(playerName)
        if canonicalName and canonicalName ~= playerName then Store.RenameCharacter(playerName, canonicalName) end
    end
    if database.me then database.me = Utility.CanonicalName(database.me) or database.me end
    return changedCount
end

-- The roster the last prune saw (nil before one): own characters outside it are not shown (Games.StoredRecords).
Store.rosterNames = nil

-- Drops the game records of players no longer in the guild roster; never drops `keptName` nor any character of this
-- account (its casino results are part of its balance; it may play in another guild).
---@param rosterNames table<string, boolean>
---@param keptName string|nil
---@return integer removedCount
function Store.Prune(rosterNames, keptName)
    Store.rosterNames = rosterNames
    local removedNames = {}
    for playerName in pairs(Store.db.games) do
        if not rosterNames[playerName] and playerName ~= keptName and not Store.IsOwnCharacter(playerName) then
            Store.db.games[playerName] = nil
            removedNames[#removedNames + 1] = playerName
        end
    end
    if #removedNames > 0 then
        table.sort(removedNames)
        -- a prune right after records arrived means the sender's name and the roster's form of it differ
        addon.Trace.System("warn", "prune: not in guild roster", table.concat(removedNames, ", "))
        addon.Log.Information("store.prune", "removed records of players not in the guild roster",
            { count = #removedNames, names = table.concat(removedNames, ", ") })
    end
    return #removedNames
end

-- /gg clean: every game record but those of this account's characters (their casino results are their balance), the
-- log and the trace. UI settings, schema, me and the characters' states stay.
---@return integer removedRecords
function Store.Clean()
    local removedRecords = 0
    for playerName in pairs(Store.db.games) do
        if not Store.IsOwnCharacter(playerName) and playerName ~= Store.db.me then
            Store.db.games[playerName] = nil
            removedRecords = removedRecords + 1
        end
    end
    for _, key in ipairs({ "debug", "trace" }) do addon.Utility.Wipe(Store.db[key]) end
    addon.Log.Reset()
    return removedRecords
end
