local addonName, addon = ...

-- AzeCaught: catch hostile NPCs and raise one as a companion. PURE Lua: no WoW calls. The client side is
-- Core/Game/Catcher.lua (combat log, nameplates, model capture) and UI/AzeCaughtPanel.lua. Clocks and random numbers are
-- PARAMETERS, so any bug report can be replayed offline from `/gg caught export` and the journal.
-- Needs change only during ACTIVE (logged-in) time: the client calls AzeCaught.Tick(elapsedSeconds) once a second; each
-- tick is clamped to MAXIMUM_TICK so a hang or loading screen cannot age the companion.
-- Every step writes one line to the AzeCaught JOURNAL (db.caught.journal, its own ring so combat noise cannot push casino
-- lines out of /gg debug); WARNING and ERROR lines are mirrored to the main log; `verbose` echoes every line to chat.
---@class AzeCaughtModule
local AzeCaught = {}
addon.AzeCaught = AzeCaught

local library = LibStub("LibGuildSync-1.0")

------------------------------------------------------------------ constants (tunable; tests pin the important ones)

AzeCaught.THROW_HEALTH = 0.35            -- the rope icon shows at or below this health fraction (when the client tells it)
AzeCaught.CATCH_WINDOW = 3               -- seconds from the throw in which the death must happen
AzeCaught.THROW_COOLDOWN = 3             -- seconds between throws
-- the catch chance, by the seconds from the throw to the death: CHANCE_AT_BEST up to BEST_TIME, then linear down to
-- CHANCE_AT_WINDOW_END at CATCH_WINDOW; rarer NPCs subtract RARITY_MALUS points; never below MINIMUM_CHANCE. The
-- health does not count (this client hides it), nor the level.
AzeCaught.BEST_TIME = 1.0
AzeCaught.CHANCE_AT_WINDOW_END = 0.20
AzeCaught.CHANCE_AT_BEST = 0.90
AzeCaught.MINIMUM_CHANCE = 0.05
AzeCaught.RARITY_MALUS = { normal = 0, elite = 0.05, rare = 0.10, rareelite = 0.15, worldboss = 0.25 }
AzeCaught.CATCH_REWARD = 2 * 10000       -- paid for a catch at CHANCE_AT_BEST; scaled up by the risk
AzeCaught.MAXIMUM_REWARD = 50 * 10000
AzeCaught.RARITY_BONUS = { normal = 0, elite = 5, rare = 10, rareelite = 15, worldboss = 25 }
AzeCaught.CLASSIFICATIONS = { "normal", "elite", "rare", "rareelite", "worldboss" }

AzeCaught.NEEDS = { "hunger", "thirst", "affection", "energy" }
-- the care schedule: seconds of active time from full to NEEDY (50%); empty after twice that
AzeCaught.FOOD_INTERVAL = 2 * 3600
AzeCaught.WATER_INTERVAL = 1 * 3600
AzeCaught.PET_INTERVAL = 2 * 3600
AzeCaught.AWAKE_INTERVAL = 4 * 3600
AzeCaught.SLEEP_DURATION = 1 * 3600
AzeCaught.ASLEEP_DECAY = 0.5             -- hunger/thirst/affection decay at half speed while asleep
AzeCaught.OK_LEVEL = 50                  -- above: ok
AzeCaught.CRITICAL_LEVEL = 25            -- below: critical; between: needy
AzeCaught.DUE_LEVEL = 60                 -- ok but at or below this: "just in time" care (+2 hearts)
AzeCaught.FULL_LEVEL = 95                -- at or above: feeding/watering is refused ("full")
AzeCaught.CARE_STREAK_GAP = 3600         -- the care streak counts at most one care action per hour of play time
AzeCaught.NEGLECT_STEP = 600             -- -1 heart per 10 min with any need critical
AzeCaught.STARVE_TIME = 2 * 3600         -- hunger or thirst at 0 this long: the companion dies
AzeCaught.SNAPSHOT_EVERY = 300           -- a state line in the journal every 5 min of active time
AzeCaught.MAXIMUM_TICK = 5
AzeCaught.FOOD_PRICE = 10000            -- 1 AzeCoin
AzeCaught.WATER_PRICE = 10000           -- 1 AzeCoin
AzeCaught.MAXIMUM_COLLECTION = 2000     -- bound against corrupt saved data only; caught NPCs have no limit
AzeCaught.MAXIMUM_SEEN = 100            -- seen-only NPCs; the oldest makes room for a new one
AzeCaught.MAXIMUM_NAME_BYTES = 48
AzeCaught.MAXIMUM_NICK_CHARACTERS = 24
AzeCaught.MAXIMUM_NICK_BYTES = 96       -- 24 characters of up to 4 bytes each
AzeCaught.MAXIMUM_LEVEL = 200
AzeCaught.MAXIMUM_HEARTS = 1000000
AzeCaught.MAXIMUM_ID = 2147483647
AzeCaught.MAXIMUM_WEEKS = 4
AzeCaught.JOURNAL_ENTRIES = 400

-- Stats -> needs: each NPC's need intervals and thresholds come from what the client tells about it.
-- Factors multiply the base interval (smaller = needed more often); false = never needed. Unknown stats: base values.
-- creature type ids: CreatureType (1 beast, 2 dragonkin, 3 demon, 4 elemental, 5 giant, 6 undead, 7 humanoid, 8 critter,
-- 9 mechanical, 15 aberration)
AzeCaught.TYPE_TRAITS = {
    [1] = { key = "beast", hunger = 0.75, affection = 0.75 },
    [2] = { key = "dragonkin", hunger = 0.75, energy = 1.25 },
    [3] = { key = "demon", hunger = 0.75, affection = 1.5, energy = 1.5 },
    [4] = { key = "elemental", hunger = 2, thirst = 0.75 },
    [5] = { key = "giant", hunger = 0.6, thirst = 0.8 },
    [6] = { key = "undead", thirst = false, hunger = 1.5, energy = 2 },
    [8] = { key = "critter", affection = 0.6, hunger = 1.25 },
    [9] = { key = "mechanical", thirst = false, hunger = 1.5, energy = 2 },
    [15] = { key = "aberration", affection = 1.25 },
}
-- power types: 0 mana, 1 rage, 2 focus, 3 energy. bump raises both thresholds (needy and critical come sooner)
AzeCaught.POWER_TRAITS = {
    [0] = { key = "mana", affection = 1.2 },
    [1] = { key = "rage", bump = 5 },
    [2] = { key = "focus", energy = 0.9 },
    [3] = { key = "energy", energy = 0.8 },
}
AzeCaught.RARITY_PICKY = { normal = 0, elite = 3, rare = 3, rareelite = 5, worldboss = 8 }
-- localized creature type names (when the client gives no id): enUS and deDE
AzeCaught.TYPE_NAMES = { beast = 1, wildtier = 1, dragonkin = 2, drachkin = 2, demon = 3, ["d\195\164mon"] = 3, elemental = 4,
    elementar = 4, giant = 5, riese = 5, undead = 6, untoter = 6, humanoid = 7, critter = 8, kleintier = 8, mechanical = 9,
    mechanisch = 9, aberration = 15 }
AzeCaught.MAXIMUM_STAT = 2000000000

-- runtime only (never stored): armed throws by GUID, GUIDs already rolled, last throw time, dev "force next catch"
AzeCaught.throws = {}
AzeCaught.rolled = {}
AzeCaught.thrown = {}   -- GUID -> clock of its throw: one throw per enemy
AzeCaught.again = {}    -- GUID -> clock: the Second Chance charm allows one more throw at it (its first rope slipped off)
AzeCaught.lastThrowAt = nil
AzeCaught.forceNextCatch = false
-- runtime only: GUIDs already counted as an encounter / a kill (each enemy counts once; cleared past MAXIMUM_COUNTED)
AzeCaught.MAXIMUM_COUNTED = 500
AzeCaught.counted, AzeCaught.countedCount = {}, 0
AzeCaught.killed, AzeCaught.killedCount = {}, 0

------------------------------------------------------------------ state and journal

---@class CollectionEntry
---@field n string NPC name (client text)
---@field lvl integer highest level seen
---@field cls string classification (AzeCaught.CLASSIFICATIONS)
---@field disp integer CreatureDisplayInfo id, 0 when unknown
---@field seen integer server time first found
---@field caught integer how many are caught (0 = only found)
---@field cnt? integer encounters: different enemies (GUIDs) of this NPC seen (missing = 1)
---@field last? integer server time last seen or killed (missing = seen)
---@field kills? integer how many died after fighting me (missing = 0)
---@field thr? integer ropes thrown at it (missing = 0)
---@field got? integer catches ever, also those that died or ran away later (missing = caught)

---@class CompanionState
---@field npc integer
---@field n string
---@field lvl integer
---@field cls string
---@field disp integer
---@field since number active seconds when selected
---@field hunger number 0..100
---@field thirst number
---@field affection number
---@field energy number
---@field asleep number|nil seconds of sleep left; nil = awake
---@field bedDone true|nil it slept in its current critical-energy stretch (the Sleeping Bed waits for the next one)
---@field locketDay integer|nil the UTC day (Wallet.DayOf) the Heart Locket last kept one of its hearts
---@field hearts integer
---@field fedStreak integer
---@field careStreak integer
---@field streakAt number|nil active seconds of the last care action the care streak counted
---@field starve number seconds with hunger or thirst at 0
---@field neglect number seconds with a critical need, not yet turned into a lost heart
---@field snap number seconds since the last snapshot line
---@field zones table<string, string> last zone of each need
---@field info? CompanionInfo who this one companion is: its nickname and where and when it was caught

---@class CompanionInfo
---@field nick? string the player's nickname for it (display only; the companion is always referred to by its uid)
---@field at? integer server time it was caught (missing on companions from before it was recorded)
---@field map? integer uiMapID where it was caught; the zone name is looked up when shown
---@field dg? string the dungeon key of a dungeon boss it was caught as

-- The bound character's AzeCaught state (Store.Character().caught), every table present.
---@return table
function AzeCaught.State()
    local character = addon.Store.Character()
    if type(character.caught) ~= "table" then character.caught = {} end
    local caught = character.caught
    if type(caught.collection) ~= "table" then caught.collection = {} end
    if type(caught.journal) ~= "table" then caught.journal = {} end
    if type(caught.peaks) ~= "table" then caught.peaks = {} end
    if type(caught.roster) ~= "table" then caught.roster = {} end
    if type(caught.activeSeconds) ~= "number" then caught.activeSeconds = 0 end
    if type(caught.activeIDs) ~= "table" then AzeCaught.CleanActive(caught) end
    return caught
end

-- The AzeCaught settings shared by every character of the account (db.ui.caught): notify, verbose, icon. Before the
-- store is loaded, a table for this session.
---@return { notify: boolean, verbose: boolean|nil, icon: table|nil }
function AzeCaught.Settings()
    local database = addon.Store.db
    if type(database) ~= "table" then
        AzeCaught.earlySettings = AzeCaught.earlySettings or { notify = true }
        return AzeCaught.earlySettings
    end
    if type(database.ui) ~= "table" then database.ui = {} end
    if type(database.ui.caught) ~= "table" then database.ui.caught = {} end
    local settings = database.ui.caught
    if settings.notify == nil then settings.notify = true end
    return settings
end

local journalLog = library.Log.New({
    entries = function() return AzeCaught.State().journal end,
    title = function() return addon.TITLE end,
    isDevelopment = function() return addon.IS_DEVELOPMENT_BUILD end,
})
journalLog.MAXIMUM_ENTRIES = AzeCaught.JOURNAL_ENTRIES
AzeCaught.journalLog = journalLog

local LEVEL_FUNCTION = { ERROR = "Error", WARNING = "Warning", INFORMATION = "Information", DEBUG = "Debug" }

-- One journal line. area is "<part>.<step>" and is shown as "caught.<area>". WARNING/ERROR also go to the main log.
---@param level LogLevel
---@param area string
---@param message string
---@param details? table
---@return string body
function AzeCaught.Journal(level, area, message, details)
    local functionName = LEVEL_FUNCTION[level] or "Debug"
    local fullArea = "caught." .. area
    local body = journalLog[functionName](fullArea, message, details)
    if level == "WARNING" or level == "ERROR" then addon.Log[functionName](fullArea, message, details) end
    if AzeCaught.Settings().verbose then
        addon.Print("|cff88ccff[journal]|r " .. body)
    end
    return body
end

-- A protected call; a failure goes to the main log (with the stack) under "caught.<area>", not to the journal.
---@param area string
---@param message string
---@param func function
---@return boolean ok
---@return any ...
function AzeCaught.Protected(area, message, func, ...)
    return addon.Log.Protected("caught." .. area, message, func, ...)
end

-- The last `count` journal lines that contain `filter` (plain text, case-insensitive), oldest first.
---@param count integer
---@param filter? string
---@return string[]
function AzeCaught.JournalLines(count, filter)
    local lines, matched = AzeCaught.State().journal, {}
    local needle = filter and filter ~= "" and filter:lower() or nil
    for index = #lines, 1, -1 do
        if not needle or lines[index]:lower():find(needle, 1, true) then
            table.insert(matched, 1, lines[index])
            if #matched >= count then break end
        end
    end
    return matched
end

------------------------------------------------------------------ helpers

local clamp = addon.Utility.Clamp

---@param value number
---@return number rounded to one decimal (journal values)
local function round1(value) return math.floor(value * 10 + 0.5) / 10 end

-- A known classification ("trivial"/"minus" and unknown values count as normal).
---@param classification any
---@return string
function AzeCaught.Classification(classification)
    if AzeCaught.RARITY_MALUS[classification] then return classification end
    return "normal"
end

-- The NPC id of a creature/vehicle GUID ("Creature-0-1-2-3-<npcID>-<spawn>"), nil for players, pets and the rest.
---@param guid any
---@return integer|nil
function AzeCaught.NpcIDFromGuid(guid)
    if type(guid) ~= "string" then return nil end
    local unitType, npcID = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if unitType ~= "Creature" and unitType ~= "Vehicle" then return nil end
    return addon.Utility.SafeInteger(tonumber(npcID), 1, AzeCaught.MAXIMUM_ID)
end

------------------------------------------------------------------ catch chance

---@class ChanceBreakdown
---@field chance number
---@field elapsed number seconds from the throw to the death
---@field timeChance number the chance from the time alone
---@field malus number subtracted for the rarity
---@field classification string
---@field best boolean within the best time: the best chance this NPC can have

-- The catch chance for a death `elapsedSeconds` after the throw: CHANCE_AT_BEST up to the best time, then linear down to
-- CHANCE_AT_WINDOW_END at CATCH_WINDOW (and after it), minus the rarity malus, at least MINIMUM_CHANCE. An unknown time
-- counts as CATCH_WINDOW (the worst case), a negative one as 0. An equipped "best" charm makes the best time longer.
---@param elapsedSeconds number|nil
---@param classification string|nil
---@return ChanceBreakdown
function AzeCaught.Chance(elapsedSeconds, classification)
    local elapsed = tonumber(elapsedSeconds)
    if not elapsed or elapsed ~= elapsed then elapsed = AzeCaught.CATCH_WINDOW end
    elapsed = clamp(elapsed, 0, AzeCaught.CATCH_WINDOW)
    local bestTime = AzeCaught.BestTime()
    local progress = clamp((elapsed - bestTime) / (AzeCaught.CATCH_WINDOW - bestTime), 0, 1)
    local timeChance = AzeCaught.CHANCE_AT_BEST - (AzeCaught.CHANCE_AT_BEST - AzeCaught.CHANCE_AT_WINDOW_END) * progress
    local rarity = AzeCaught.Classification(classification)
    local malus = AzeCaught.RARITY_MALUS[rarity]
    return { chance = math.max(AzeCaught.MINIMUM_CHANCE, timeChance - malus), elapsed = elapsed, timeChance = timeChance,
        malus = malus, classification = rarity, best = elapsed <= bestTime }
end

-- Seconds after the throw in which a death is the best moment: BEST_TIME, or the equipped "best" charm's value.
---@return number
function AzeCaught.BestTime()
    return math.min(addon.Items.CharmValue("best") or AzeCaught.BEST_TIME, AzeCaught.CATCH_WINDOW - 0.1)
end

-- The factor the equipped charm puts on the reward of catching an NPC of `classification` (1 without one).
---@param classification string|nil
---@return number
function AzeCaught.CharmRewardFactor(classification)
    local Items = addon.Items
    local factor = Items.CharmValue("reward") or 1
    local rarity = AzeCaught.Classification(classification)
    if rarity == "elite" or rarity == "rare" or rarity == "rareelite" then factor = factor * (Items.CharmValue("lure") or 1) end
    return factor
end

-- How good the chance is `elapsedSeconds` after the throw, for the icon ring: 0 at MINIMUM_CHANCE (red), 1 at
-- CHANCE_AT_BEST (green). Second value: still the best moment. nil when the time is unknown.
---@param elapsedSeconds number|nil
---@param classification string|nil
---@return number|nil quality
---@return boolean best
function AzeCaught.ThrowQuality(elapsedSeconds, classification)
    if type(elapsedSeconds) ~= "number" or elapsedSeconds ~= elapsedSeconds then return nil, false end
    local breakdown = AzeCaught.Chance(elapsedSeconds, classification)
    local quality = (breakdown.chance - AzeCaught.MINIMUM_CHANCE) / (AzeCaught.CHANCE_AT_BEST - AzeCaught.MINIMUM_CHANCE)
    return clamp(quality, 0, 1), breakdown.best
end

-- red (0) -> yellow (0.5) -> green (1); nil (unknown) -> yellow
---@param quality number|nil
---@return number red
---@return number green
---@return number blue
function AzeCaught.QualityColor(quality)
    if not quality then return 1, 0.82, 0.2 end
    if quality < 0.5 then return 1, 0.15 + 0.7 * quality * 2, 0.1 end
    return 1 - 0.8 * (quality - 0.5) * 2, 0.85 + 0.15 * (quality - 0.5) * 2, 0.1 + 0.2 * (quality - 0.5) * 2
end

-- Copper paid for a catch, by the risk: CATCH_REWARD at CHANCE_AT_BEST, more the lower the chance was
-- (CATCH_REWARD x CHANCE_AT_BEST / chance), at most MAXIMUM_REWARD.
---@param chance number
---@return integer
function AzeCaught.Reward(chance)
    local risk = AzeCaught.CHANCE_AT_BEST / math.max(tonumber(chance) or 1, AzeCaught.MINIMUM_CHANCE)
    return math.min(AzeCaught.MAXIMUM_REWARD, addon.Games.WholeCoins(AzeCaught.CATCH_REWARD * risk + addon.Games.COIN / 2))
end

------------------------------------------------------------------ collection

---@class NpcStats what the client told about an NPC (any field may be missing: hidden or never seen)
---@field type? integer creature type id
---@field typeName? string creature type as the client names it (display only)
---@field family? string beast family (display only)
---@field hp? integer highest maximum health seen
---@field power? integer power type (0 mana, 1 rage, 2 focus, 3 energy, ...)
---@field powerMax? integer
---@field sex? integer 1 neutral, 2 male, 3 female
---@field classBase? string the unit's class token (only passed on to the creature library, never kept here)

---@class NpcInformation
---@field npc integer
---@field name? string
---@field level? integer
---@field hidden? true the level showed "??" (`level` is only a lower bound)
---@field classification? string
---@field display? integer
---@field stats? NpcStats
---@field guid? string the enemy (counts the encounter once)

-- The creature type id from the client's id or its localized name (enUS/deDE), nil when unknown.
---@param typeID any
---@param typeName any
---@return integer|nil
function AzeCaught.CreatureTypeID(typeID, typeName)
    local id = addon.Utility.SafeInteger(typeID, 1, 100)
    if id then return id end
    if type(typeName) ~= "string" then return nil end
    return AzeCaught.TYPE_NAMES[typeName:lower()]
end

-- A clean copy of a stats table (bounded; bad fields dropped), or nil when nothing is left.
---@param stats any
---@return NpcStats|nil
function AzeCaught.CleanStats(stats)
    if type(stats) ~= "table" then return nil end
    local Utility = addon.Utility
    local clean = { type = Utility.SafeInteger(stats.type, 1, 100), typeName = Utility.CleanString(stats.typeName, 32),
        family = Utility.CleanString(stats.family, 32), hp = Utility.SafeInteger(stats.hp, 1, AzeCaught.MAXIMUM_STAT),
        power = Utility.SafeInteger(stats.power, 0, 30), powerMax = Utility.SafeInteger(stats.powerMax, 0, AzeCaught.MAXIMUM_STAT),
        sex = Utility.SafeInteger(stats.sex, 1, 3) }
    if next(clean) == nil then return nil end
    return clean
end

-- Fills the stats an entry does not know yet (a known type stays; the highest health counts). Returns true on a change.
---@param entry CollectionEntry
---@param stats NpcStats|nil
---@return boolean changed
local function mergeStats(entry, stats)
    stats = AzeCaught.CleanStats(stats)
    if not stats then return false end
    entry.st = entry.st or {}
    local changed = false
    for _, field in ipairs({ "type", "typeName", "family", "power", "powerMax", "sex" }) do
        if entry.st[field] == nil and stats[field] ~= nil then entry.st[field], changed = stats[field], true end
    end
    if stats.hp and (entry.st.hp == nil or stats.hp > entry.st.hp) then entry.st.hp, changed = stats.hp, true end
    return changed
end

-- Marks `guid` in a runtime set once. Returns true the first time (the set is cleared when it grows too big).
---@param setName "counted"|"killed"
---@param guid any
---@return boolean
local function firstTime(setName, guid)
    if type(guid) ~= "string" or guid == "" or AzeCaught[setName][guid] then return false end
    local countName = setName .. "Count"
    AzeCaught[countName] = AzeCaught[countName] + 1
    if AzeCaught[countName] > AzeCaught.MAXIMUM_COUNTED then AzeCaught[setName], AzeCaught[countName] = {}, 1 end
    AzeCaught[setName][guid] = true
    return true
end

---@param value integer|nil
---@return integer
local function bump(value) return math.min(AzeCaught.MAXIMUM_ID, (value or 0) + 1) end

-- Caught NPCs are never dropped; when MAXIMUM_SEEN seen-only NPCs are kept, the one seen longest ago makes room.
---@param collection table<integer, CollectionEntry>
local function makeRoomInSeenList(collection)
    local seenOnlyCount, oldestID, oldestSeen = 0, nil, math.huge
    for otherID, other in pairs(collection) do
        if (other.caught or 0) < 1 then
            seenOnlyCount = seenOnlyCount + 1
            local lastSeen = other.last or other.seen
            if lastSeen < oldestSeen then oldestID, oldestSeen = otherID, lastSeen end
        end
    end
    if seenOnlyCount < AzeCaught.MAXIMUM_SEEN or not oldestID then return end
    AzeCaught.Journal("DEBUG", "found.evicted", "the oldest seen NPC made room", { npc = oldestID, name = collection[oldestID].n,
        limit = AzeCaught.MAXIMUM_SEEN })
    collection[oldestID] = nil
end

-- An NPC's history for the Seen tab (how often seen, first/last seen, killed, caught x/y). Old entries without the
-- counters read as seen once, never killed.
---@param entry CollectionEntry
---@return { seen: integer, first: integer, last: integer, kills: integer, caught: integer, throws: integer }
function AzeCaught.History(entry)
    local caught = entry.got or entry.caught or 0
    return { seen = entry.cnt or 1, first = entry.seen, last = entry.last or entry.seen, kills = entry.kills or 0,
        caught = caught, throws = math.max(entry.thr or 0, caught) }
end

-- Counts a kill of an enemy that fought me, once per GUID. Returns the entry when it counted.
---@param guid string
---@param npcID integer
---@param now integer server time
---@return CollectionEntry|nil
function AzeCaught.NoteKill(guid, npcID, now)
    local entry = AzeCaught.State().collection[npcID or 0]
    if not entry or addon.Store.db.readonly or not firstTime("killed", guid) then return nil end
    entry.kills = bump(entry.kills)
    if type(now) == "number" and now > (entry.last or 0) then entry.last = now end
    AzeCaught.Journal("DEBUG", "kill", "a fought NPC was killed", { npc = npcID, guid = guid, kills = entry.kills })
    return entry
end

AzeCaught.MAXIMUM_LOOKS = 8   -- genders remembered per NPC (one per look it was seen with)

-- Remembers that NPC `entry`'s look `display` is male (2) or female (3), as UnitSex told for a creature seen with it.
-- Returns true when that was new.
---@param entry CollectionEntry
---@param display any
---@param stats any NpcStats
---@return boolean
local function noteLook(entry, display, stats)
    display = addon.Utility.SafeInteger(display, 1, AzeCaught.MAXIMUM_ID)
    local sex = type(stats) == "table" and (stats.sex == 2 or stats.sex == 3) and stats.sex or nil
    if not display or not sex then return false end
    if type(entry.sx) ~= "table" then entry.sx = {} end
    if entry.sx[display] == sex then return false end
    if entry.sx[display] == nil and addon.Utility.Count(entry.sx) >= AzeCaught.MAXIMUM_LOOKS then return false end
    entry.sx[display] = sex
    return true
end

-- The saved genders per look (untrusted): valid pairs only, at most MAXIMUM_LOOKS, nil when none is left.
---@param raw any
---@return table<integer, integer>|nil
function AzeCaught.CleanLooks(raw)
    if type(raw) ~= "table" then return nil end
    local displays = {}
    for display, sex in pairs(raw) do
        if addon.Utility.SafeInteger(display, 1, AzeCaught.MAXIMUM_ID) and (sex == 2 or sex == 3) then displays[#displays + 1] = display end
    end
    table.sort(displays)
    local clean = {}
    for index = 1, math.min(#displays, AzeCaught.MAXIMUM_LOOKS) do clean[displays[index]] = raw[displays[index]] end
    return #displays > 0 and clean or nil
end

-- The gender of a companion: 2 male, 3 female, or nil when no creature with its look was seen.
---@param companion table|nil
---@return integer|nil
function AzeCaught.CompanionSex(companion)
    if type(companion) ~= "table" then return nil end
    local entry = AzeCaught.State().collection[companion.npc]
    local display = addon.Utility.SafeInteger(companion.disp, 1, AzeCaught.MAXIMUM_ID)
    return display and entry and type(entry.sx) == "table" and entry.sx[display] or nil
end

-- True when one of my companions of NPC `npcID` has a look whose gender is not known yet (a sighting should read it).
---@param npcID integer
---@return boolean
function AzeCaught.WantsLook(npcID)
    for _, companion in pairs(AzeCaught.State().roster) do
        if companion.npc == npcID and (tonumber(companion.disp) or 0) > 0 and not AzeCaught.CompanionSex(companion) then return true end
    end
    return false
end

-- The account's creature library learns the NPC too (the look and stats the seen list holds when this sighting
-- brought none).
---@param npcInformation NpcInformation
---@param entry CollectionEntry
local function noteLearned(npcInformation, entry)
    local stats = type(npcInformation.stats) == "table" and npcInformation.stats or entry.st
    addon.CreatureLibrary.Learn({ npc = npcInformation.npc, name = npcInformation.name, level = npcInformation.level,
        hidden = npcInformation.hidden, classification = npcInformation.classification, display = npcInformation.display or (entry.disp ~= 0 and entry.disp or nil),
        stats = stats }, addon.CreatureLibrary.clientLocale, type(stats) == "table" and stats.classBase or nil)
end

-- Adds or updates a found NPC. Fast and silent when nothing new is learned (the combat log calls it on every hit).
-- With `npcInformation.guid`, each enemy counts once as an encounter and moves "last seen".
---@param npcInformation NpcInformation
---@param now integer server time
---@return CollectionEntry|nil entry
---@return boolean isNew
function AzeCaught.NoteFound(npcInformation, now)
    local Utility = addon.Utility
    local npcID = type(npcInformation) == "table" and Utility.SafeInteger(npcInformation.npc, 1, AzeCaught.MAXIMUM_ID)
    if not npcID then return nil, false end
    local collection = AzeCaught.State().collection
    local entry = collection[npcID]
    local level = Utility.SafeInteger(npcInformation.level, 1, AzeCaught.MAXIMUM_LEVEL)
    local display = Utility.SafeInteger(npcInformation.display, 1, AzeCaught.MAXIMUM_ID)
    if entry then
        if not addon.Store.db.readonly and firstTime("counted", npcInformation.guid) then
            entry.cnt = bump(entry.cnt or 1)
            if type(now) == "number" and now > (entry.last or 0) then entry.last = now end
        end
        local changed = mergeStats(entry, npcInformation.stats)
        if changed then AzeCaught.ForgetProfile(npcID) end
        if level and level > entry.lvl then entry.lvl, changed = level, true end
        if display and entry.disp == 0 then entry.disp, changed = display, true end
        if noteLook(entry, display, npcInformation.stats) then changed = true end
        if npcInformation.classification and AzeCaught.RARITY_MALUS[npcInformation.classification] and entry.cls == "normal"
            and npcInformation.classification ~= "normal" then
            entry.cls, changed = npcInformation.classification, true
        end
        if (entry.n == "?" or entry.n == "") and type(npcInformation.name) == "string" and npcInformation.name ~= "" then
            entry.n = Utility.TruncateUtf8(Utility.StripControlCharacters(npcInformation.name), AzeCaught.MAXIMUM_NAME_BYTES)
            changed = true
        end
        if changed then
            AzeCaught.Journal("DEBUG", "found.update", "a found NPC was updated",
                { npc = npcID, name = entry.n, level = entry.lvl, class = entry.cls, display = entry.disp,
                  stats = AzeCaught.StatsText(entry.st) })
        end
        noteLearned(npcInformation, entry)
        return entry, false
    end
    makeRoomInSeenList(collection)
    local name = type(npcInformation.name) == "string" and npcInformation.name ~= "" and npcInformation.name or "?"
    entry = { n = Utility.TruncateUtf8(Utility.StripControlCharacters(name), AzeCaught.MAXIMUM_NAME_BYTES),
        lvl = level or 1, cls = AzeCaught.Classification(npcInformation.classification), disp = display or 0, seen = now, caught = 0,
        cnt = 1, last = now }
    firstTime("counted", npcInformation.guid)
    mergeStats(entry, npcInformation.stats)
    noteLook(entry, display, npcInformation.stats)
    collection[npcID] = entry
    noteLearned(npcInformation, entry)
    AzeCaught.Journal("INFORMATION", "found.new", "a new NPC was found",
        { npc = npcID, name = entry.n, level = entry.lvl, class = entry.cls, display = entry.disp, stats = AzeCaught.StatsText(entry.st) })
    return entry, true
end

-- How many NPCs are caught (duplicates count).
---@return integer
function AzeCaught.CaughtCount()
    local count = 0
    for _, entry in pairs(AzeCaught.State().collection) do count = count + (entry.caught or 0) end
    return count
end

------------------------------------------------------------------ throwing and rolling

---@class ThrowTarget : NpcInformation
---@field guid string
---@field health number fraction 0..1

-- Arms a throw at a unit. Returns true, or nil and why: "unknown" (no NPC), "rolled" (this GUID already had its roll),
-- "thrown" (one throw per enemy), "tapped", "dead", "health" (above THROW_HEALTH), "nofight" (not fighting me), "cooldown".
---@param target ThrowTarget
---@param playerLevel integer
---@param clockSeconds number GetTime()
---@param now integer server time
---@return boolean|nil
---@return string|nil reason
function AzeCaught.Throw(target, playerLevel, clockSeconds, now)
    local npcID = type(target) == "table" and AzeCaught.NpcIDFromGuid(target.guid)
    local function refuse(reason, extra)
        local details = { reason = reason, guid = type(target) == "table" and tostring(target.guid) or "nil" }
        for key, value in pairs(extra or {}) do details[key] = value end
        AzeCaught.Journal("DEBUG", "throw.refused", "a throw was refused", details)
        return nil, reason
    end
    if not npcID then return refuse("unknown") end
    if addon.Utility.Count(AzeCaught.State().roster) >= AzeCaught.ROSTER_LIMIT then return refuse("rosterfull", { npc = npcID }) end
    if AzeCaught.rolled[target.guid] then return refuse("rolled", { npc = npcID }) end
    if AzeCaught.thrown[target.guid] then return refuse("thrown", { npc = npcID }) end
    -- tapDenied / fighting are nil when the client does not say: then the throw is allowed
    if target.tapDenied == true then return refuse("tapped", { npc = npcID }) end
    -- the client may hide the health (a secret in combat/instances): then the throw is allowed and rolls as if the NPC
    -- were at THROW_HEALTH, the worst case
    local healthKnown = type(target.health) == "number" and target.health == target.health
    local health = healthKnown and target.health or AzeCaught.THROW_HEALTH
    if healthKnown and health <= 0 then return refuse("dead", { npc = npcID }) end
    if healthKnown and health > AzeCaught.THROW_HEALTH then return refuse("health", { npc = npcID, hp = round1(health * 100) }) end
    if target.fighting == false then return refuse("nofight", { npc = npcID }) end
    if AzeCaught.lastThrowAt and clockSeconds - AzeCaught.lastThrowAt < AzeCaught.THROW_COOLDOWN then
        return refuse("cooldown", { npc = npcID, left = round1(AzeCaught.THROW_COOLDOWN - (clockSeconds - AzeCaught.lastThrowAt)) })
    end
    local entry = AzeCaught.NoteFound({ npc = npcID, name = target.name, level = target.level,
        classification = target.classification, display = target.display, guid = target.guid }, now)
    if entry and not addon.Store.db.readonly then entry.thr = bump(entry.thr) end
    -- the name for the chat lines: the unit's, else the one the collection learned (the client may hide it in combat)
    local name = type(target.name) == "string" and target.name ~= "" and target.name
        or (entry and entry.n ~= "?" and entry.n ~= "" and entry.n) or nil
    AzeCaught.lastThrowAt = clockSeconds
    AzeCaught.thrown[target.guid] = clockSeconds
    AzeCaught.throws[target.guid] = { at = clockSeconds, npc = npcID, health = health, playerLevel = playerLevel,
        level = target.level, classification = AzeCaught.Classification(target.classification), name = name,
        boosted = addon.Items.CatchBoosted(now) or nil, second = AzeCaught.again[target.guid] and true or nil,
        map = addon.Utility.SafeInteger(target.map, 1, AzeCaught.MAXIMUM_ID),
        display = addon.Utility.SafeInteger(target.display, 1, AzeCaught.MAXIMUM_ID) }
    AzeCaught.again[target.guid] = nil
    if not addon.Store.db.readonly then AzeCaught.State().throwHintDone = true end
    AzeCaught.Journal("INFORMATION", "throw.armed", "a rope was thrown",
        { npc = npcID, guid = target.guid, hp = healthKnown and round1(health * 100) or "hidden", level = target.level, class = target.classification,
          playerLevel = playerLevel, window = AzeCaught.CATCH_WINDOW })
    return true
end

-- Armed throws whose CATCH_WINDOW has passed without a death (the icon disappears with a burst). Each is disarmed, counts as rolled (no second throw at that NPC) and
-- is journaled. With the Second Chance charm equipped a first throw does not count as rolled: the NPC may be thrown at
-- once more (`again` = true). Returns them oldest first: { guid, npc, name, again }.
---@param clockSeconds number GetTime()
---@return { guid: string, npc: integer, name: string|nil, again: boolean|nil }[]
function AzeCaught.EndLateThrows(clockSeconds)
    local ended = {}
    for guid, throw in pairs(AzeCaught.throws) do
        if clockSeconds - throw.at > AzeCaught.CATCH_WINDOW then
            ended[#ended + 1] = { guid = guid, npc = throw.npc, name = throw.name, at = throw.at,
                again = (not throw.second and addon.Items.CharmValue("second") ~= nil) or nil }
        end
    end
    table.sort(ended, function(left, right) return left.at < right.at end)
    for _, late in ipairs(ended) do
        AzeCaught.throws[late.guid] = nil
        if late.again then
            AzeCaught.thrown[late.guid], AzeCaught.again[late.guid] = nil, clockSeconds
        else
            AzeCaught.rolled[late.guid] = clockSeconds
        end
        AzeCaught.Journal("INFORMATION", "roll.late", "the catch window ended before the NPC died",
            { npc = late.npc, guid = late.guid, elapsed = round1(clockSeconds - late.at), window = AzeCaught.CATCH_WINDOW,
              again = late.again })
    end
    return ended
end

-- The red arrow at the rope icon: shown until the character throws for the first time. A character
-- that already caught something before this hint existed does not need it.
---@return boolean
function AzeCaught.NeedsThrowHint()
    local caught = AzeCaught.State()
    return not caught.throwHintDone and not caught.firstCatchDone
end

-- True when the rope can no longer be thrown at `guid`: it had its roll, or a throw at it ended (escaped, too slow)
-- without a Second Chance. An armed throw is no failed try.
---@param guid string|nil
---@return boolean
function AzeCaught.Tried(guid)
    if not guid then return false end
    if AzeCaught.rolled[guid] then return true end
    return AzeCaught.thrown[guid] ~= nil and AzeCaught.throws[guid] == nil
end

-- Forgets armed throws and rolled GUIDs after a minute, thrown GUIDs after ten minutes (bounded memory).
---@param clockSeconds number
function AzeCaught.ExpireThrows(clockSeconds)
    for guid, throw in pairs(AzeCaught.throws) do
        if clockSeconds - throw.at > 60 then AzeCaught.throws[guid] = nil end
    end
    for guid, at in pairs(AzeCaught.rolled) do
        if clockSeconds - at > 60 then AzeCaught.rolled[guid] = nil end
    end
    for guid, at in pairs(AzeCaught.thrown) do
        if clockSeconds - at > 600 then AzeCaught.thrown[guid] = nil end
    end
    for guid, at in pairs(AzeCaught.again) do
        if clockSeconds - at > 600 then AzeCaught.again[guid] = nil end
    end
end

---@class RollResult
---@field caught boolean
---@field npc integer
---@field chance number
---@field elapsed? number seconds from the throw to the death (rolls only)
---@field roll number
---@field reward integer copper paid (0 when not caught)
---@field forced boolean
---@field first boolean the guaranteed first catch
---@field boosted? boolean a catch boost (Delicious Meat) made it succeed
---@field second? boolean the roll of a second throw (Second Chance charm)
---@field trap? string the item id of the trap that caught it
---@field companion? boolean the catch became the companion
---@field uid? string the roster id of the caught companion
---@field dungeon? string the dungeon key of a caught dungeon boss
---@field book? string a caught dungeon boss: the book item id of its boss move, given with the catch
---@field bookFull? string a caught dungeon boss: its book item id, not given because that stack is full

-- The bookkeeping of a successful catch: counts, the reward for `chance`, and the companion when none is active.
-- `display` is the look of the creature caught (an NPC id can have several, e.g. male and female); without it the
-- companion takes the NPC's look from the collection.
---@param npcID integer
---@param chance number the chance the reward is paid for
---@param myName string|nil
---@param now integer
---@param result RollResult filled in: reward, companion, uid
---@param map? integer uiMapID where it was caught
---@param display? integer CreatureDisplayInfo id of the caught creature
local function recordCatch(npcID, chance, myName, now, result, map, display)
    local caughtState = AzeCaught.State()
    caughtState.firstCatchDone = true
    local entry = caughtState.collection[npcID]
    if not entry then
        AzeCaught.Journal("ERROR", "catch", "a caught NPC is missing from the collection", { npc = npcID })
        return
    end
    entry.got = bump(entry.got or entry.caught)
    entry.caught = math.min(AzeCaught.MAXIMUM_ID, entry.caught + 1)
    local before = {}
    for uid in pairs(caughtState.roster) do before[uid] = true end
    AzeCaught.Reconcile()
    for uid, companion in pairs(caughtState.roster) do
        if not before[uid] and companion.npc == npcID then
            companion.info = AzeCaught.CleanInfo({ at = now, map = map })
            display = addon.Utility.SafeInteger(display, 1, AzeCaught.MAXIMUM_ID)
            if display then companion.disp = display end
            result.uid = uid
        end
    end
    result.reward = math.min(AzeCaught.MAXIMUM_REWARD,
        addon.Games.WholeCoins(AzeCaught.Reward(chance) * AzeCaught.CharmRewardFactor(entry.cls) + addon.Games.COIN / 2))
    AzeCaught.Journal("INFORMATION", "catch", "an NPC was caught",
        { npc = npcID, name = entry.n, timesCaught = entry.caught, reward = result.reward, trap = result.trap,
          uid = result.uid, display = display, npcDisplay = entry.disp })
    if result.reward > 0 then addon.Wallet.Earn(myName, result.reward, "catch", now, entry.n) end
    -- the catch joins the party when it has room, else it waits in the box
    local companion = result.uid and caughtState.roster[result.uid]
    local place = companion and AzeCaught.Welcome(companion, now)
    if place then
        result.companion, result.boxed = place == "party" or nil, place == "box" or nil
        AzeCaught.Journal("INFORMATION", "companion.auto", place == "party" and "the catch joined the party" or "the catch went into the box (party full)",
            { npc = npcID, name = entry.n, uid = result.uid })
    end
end

-- A unit died. Rolls ONCE when it was thrown at within CATCH_WINDOW. Returns the roll, or nil and why:
-- "nothrow", "late", "rolled".
---@param guid string
---@param myName string|nil
---@param clockSeconds number GetTime()
---@param now integer server time
---@param randomFunction fun(): number
---@return RollResult|nil
---@return string|nil reason
function AzeCaught.OnDeath(guid, myName, clockSeconds, now, randomFunction)
    if AzeCaught.rolled[guid] then return nil, "rolled" end
    local throw = AzeCaught.throws[guid]
    if not throw then return nil, "nothrow" end
    AzeCaught.NoteKill(guid, throw.npc, now)   -- a thrown-at NPC that died was killed
    AzeCaught.throws[guid] = nil
    AzeCaught.rolled[guid] = clockSeconds
    local elapsed = clockSeconds - throw.at
    if elapsed > AzeCaught.CATCH_WINDOW then
        AzeCaught.Journal("INFORMATION", "roll.late", "the NPC died after the catch window",
            { npc = throw.npc, guid = guid, elapsed = round1(elapsed), window = AzeCaught.CATCH_WINDOW })
        return nil, "late"
    end
    local breakdown = AzeCaught.Chance(elapsed, throw.classification)
    local roll = randomFunction()
    local forced = AzeCaught.forceNextCatch
    AzeCaught.forceNextCatch = false
    -- the first catch roll a character ever makes succeeds (a player's first companion is never left to luck)
    local caughtState = AzeCaught.State()
    local first = not caughtState.firstCatchDone and not addon.Store.db.readonly
    local boosted = (throw.boosted or addon.Items.CatchBoosted(now)) and roll >= breakdown.chance or nil
    local caught = forced or first or boosted or roll < breakdown.chance
    local result = { caught = caught, npc = throw.npc, chance = breakdown.chance, elapsed = breakdown.elapsed, roll = roll,
        reward = 0, forced = forced, first = first, boosted = boosted, second = throw.second }
    AzeCaught.Journal("INFORMATION", "roll", caught and "the catch roll succeeded" or "the catch roll failed",
        { npc = throw.npc, guid = guid, elapsed = round1(elapsed), chance = ("%.4f"):format(breakdown.chance),
          roll = ("%.4f"):format(roll), hp = throw.health ~= AzeCaught.THROW_HEALTH and round1(throw.health * 100) or "threshold",
          timeChance = ("%.4f"):format(breakdown.timeChance), class = breakdown.classification, malus = breakdown.malus,
          bestTime = AzeCaught.BestTime(),
          forced = forced or nil, first = first or nil, boosted = boosted, second = throw.second })
    if not caught then return result end
    recordCatch(throw.npc, breakdown.chance, myName, now, result, throw.map, throw.display)
    return result
end

-- A Magic Trap on `target`: catches it at once, at any health, without a kill. Same limits as a throw (an NPC, not
-- rolled, not tagged by others, alive, fighting me unless the trap needs no fight) plus Items.TrapRefusal (the tier;
-- the faction for a trap that never takes my own). The NPC counts as
-- rolled afterwards. Pays the reward of a catch at the best moment. Returns the result, or nil and why.
---@param target ThrowTarget
---@param item ItemDefinition
---@param myName string|nil
---@param clockSeconds number GetTime()
---@param now integer server time
---@return RollResult|nil
---@return string|nil reason
function AzeCaught.TrapCatch(target, item, myName, clockSeconds, now)
    local npcID = type(target) == "table" and AzeCaught.NpcIDFromGuid(target.guid)
    local function refuse(reason)
        AzeCaught.Journal("DEBUG", "trap.refused", "a trap was refused",
            { reason = reason, item = item and item.id, guid = type(target) == "table" and tostring(target.guid) or "nil" })
        return nil, reason
    end
    if not npcID then return refuse("unknown") end
    -- an armed rope may be replaced by the trap; an NPC already rolled or thrown at (the rolled mark fades sooner) may not
    if AzeCaught.Tried(target.guid) then return refuse("rolled") end
    if target.tapDenied == true then return refuse("tapped") end
    if type(target.health) == "number" and target.health <= 0 then return refuse("dead") end
    if target.fighting == false and not item.noFight then return refuse("nofight") end
    local refusal = addon.Items.TrapRefusal(item, target)
    if refusal then return refuse(refusal) end
    AzeCaught.NoteFound({ npc = npcID, name = target.name, level = target.level, classification = target.classification,
        display = target.display, guid = target.guid }, now)
    AzeCaught.throws[target.guid] = nil
    AzeCaught.rolled[target.guid] = clockSeconds
    AzeCaught.thrown[target.guid] = clockSeconds
    local classification = AzeCaught.Classification(target.classification)
    local chance = AzeCaught.Chance(0, classification).chance
    local result = { caught = true, npc = npcID, chance = chance, roll = 0, reward = 0, forced = false, first = false,
        trap = item.id }
    recordCatch(npcID, chance, myName, now, result, addon.Utility.SafeInteger(target.map, 1, AzeCaught.MAXIMUM_ID), target.display)
    return result
end

---@alias DungeonCatchRefusal "boss"|"notbeaten"|"caught"|"readonly"|"rosterfull"

-- The catch of a beaten dungeon boss (`key`, its place `index`): the first win against a boss always catches it, so
-- this only plays it out. Refused "boss" (unknown), "notbeaten", "caught" (its catch is done; also after a release),
-- "readonly", "rosterfull". The boss joins the collection as a boss (classification worldboss) with its shipped name,
-- level, look and creature type, becomes a companion like a trap catch (reward, the active companion when none is) and
-- remembers the dungeon as its origin.
---@param key string
---@param index integer
---@param myName string|nil
---@param now integer server time
---@return RollResult|nil
---@return DungeonCatchRefusal|nil reason
function AzeCaught.DungeonCatch(key, index, myName, now)
    local boss = addon.Dungeons.Bosses(key)[index]
    local function refuse(reason)
        AzeCaught.Journal("DEBUG", "dungeon.catch.refused", "a dungeon boss catch was refused", { key = tostring(key), index = tostring(index), reason = reason })
        return nil, reason
    end
    if not boss then return refuse("boss") end
    if addon.Store.db.readonly then return refuse("readonly") end
    if index > addon.DungeonRun.Progress(key).beaten then return refuse("notbeaten") end
    if not addon.DungeonRun.PendingCatch(key, index) then return refuse("caught") end
    if addon.Utility.Count(AzeCaught.State().roster) >= AzeCaught.ROSTER_LIMIT then return refuse("rosterfull") end
    local level = math.floor(tonumber(boss.hi) or tonumber(boss.lo) or 1)
    local entry = AzeCaught.NoteFound({ npc = boss.npc, name = addon.CreatureLibrary.Name(boss, addon.CreatureLibrary.clientLocale),
        level = level, classification = "worldboss", display = boss.disp, stats = { type = boss.ty } }, now)
    if not entry then return refuse("boss") end
    entry.cls = "worldboss"
    AzeCaught.ForgetProfile(boss.npc)
    local chance = AzeCaught.Chance(0, "worldboss").chance
    local result = { caught = true, npc = boss.npc, chance = chance, roll = 0, reward = 0, forced = false, first = false,
        dungeon = key }
    recordCatch(boss.npc, chance, myName, now, result, nil, boss.disp)
    addon.DungeonRun.NoteCaught(key, boss.npc, now)
    -- the boss's book comes with the catch, stored together with it; a full stack keeps the catch
    local move = addon.DuelAbilities.BossSkill(boss.npc)
    if move then
        local bookID = addon.Items.BookID(move.id)
        if addon.Items.Give(bookID, "dungeoncatch") then result.book = bookID else result.bookFull = bookID end
    end
    local companion = result.uid and AzeCaught.State().roster[result.uid]
    if companion then
        local info = companion.info or {}
        info.dg = key
        companion.info = AzeCaught.CleanInfo(info)
    end
    AzeCaught.Journal("INFORMATION", "dungeon.catch", "a dungeon boss was caught",
        { key = key, index = index, npc = boss.npc, uid = result.uid, companion = result.companion, book = result.book or result.bookFull,
          bookFull = result.bookFull and true or nil })
    return result
end

------------------------------------------------------------------ companion

---@param value number
---@return "ok"|"needy"|"critical"|"empty"
---@param okLevel? number default OK_LEVEL
---@param criticalLevel? number default CRITICAL_LEVEL
function AzeCaught.Zone(value, okLevel, criticalLevel)
    -- a tiny tolerance: second-by-second decay lands on 50.0000001 after exactly one interval, which is "due"
    local epsilon = 1e-6
    if value <= epsilon then return "empty" end
    if value < (criticalLevel or AzeCaught.CRITICAL_LEVEL) - epsilon then return "critical" end
    if value <= (okLevel or AzeCaught.OK_LEVEL) + epsilon then return "needy" end
    return "ok"
end

---@class NeedProfile
---@field intervals table<string, number|nil> seconds from full to needy per need; nil = never needed
---@field ok number needy at or below
---@field critical number critical below
---@field traits string[] trait keys (type, power, rarity) that shaped it

local NEED_INTERVAL = { hunger = "FOOD_INTERVAL", thirst = "WATER_INTERVAL", affection = "PET_INTERVAL", energy = "AWAKE_INTERVAL" }

-- The needs of an NPC from its stats. No stats: the base schedule and thresholds.
---@param entry { cls: string, st?: NpcStats }|nil
---@return NeedProfile
function AzeCaught.Profile(entry)
    local stats = type(entry) == "table" and type(entry.st) == "table" and entry.st or {}
    local factors = { hunger = 1, thirst = 1, affection = 1, energy = 1 }
    local bump, traits = 0, {}
    local function apply(trait)
        if not trait then return end
        traits[#traits + 1] = trait.key
        for need in pairs(factors) do
            local factor = trait[need]
            if factor == false then factors[need] = false
            elseif type(factor) == "number" and factors[need] then factors[need] = factors[need] * factor end
        end
        bump = bump + (trait.bump or 0)
    end
    apply(AzeCaught.TYPE_TRAITS[stats.type])
    apply(AzeCaught.POWER_TRAITS[stats.power])
    local classification = AzeCaught.Classification(type(entry) == "table" and entry.cls)
    local picky = AzeCaught.RARITY_PICKY[classification] or 0
    if picky > 0 then traits[#traits + 1] = classification; bump = bump + picky end
    local intervals = {}
    for need, constant in pairs(NEED_INTERVAL) do
        intervals[need] = factors[need] and AzeCaught[constant] * factors[need] or nil
    end
    local critical = clamp(AzeCaught.CRITICAL_LEVEL + bump, 10, 40)
    local ok = clamp(AzeCaught.OK_LEVEL + bump, critical + 10, 80)
    return { intervals = intervals, ok = ok, critical = critical, traits = traits }
end

local profileCache = setmetatable({}, { __mode = "k" })

-- The profile of a companion (from its collection entry; cached until the entry's stats change).
---@param companion CompanionState|nil
---@return NeedProfile
function AzeCaught.ProfileOf(companion)
    if type(companion) ~= "table" then return AzeCaught.Profile(nil) end
    local cached = profileCache[companion]
    if cached then return cached end
    local caught = addon.Store.Character().caught
    local collection = type(caught) == "table" and caught.collection
    local entry = type(collection) == "table" and collection[companion.npc] or { cls = companion.cls }
    local profile = AzeCaught.Profile(entry)
    profileCache[companion] = profile
    return profile
end

-- Forgets cached profiles of `npcID` (its stats changed).
---@param npcID integer
function AzeCaught.ForgetProfile(npcID)
    for companion in pairs(profileCache) do
        if companion.npc == npcID then profileCache[companion] = nil end
    end
end

-- The zone of one need of a companion, with the companion's own thresholds.
---@param companion CompanionState
---@param need string
---@return "ok"|"needy"|"critical"|"empty"
function AzeCaught.ZoneOf(companion, need)
    local profile = AzeCaught.ProfileOf(companion)
    return AzeCaught.Zone(companion[need], profile.ok, profile.critical)
end

------------------------------------------------------------------ combat stats (display only)
-- Attack / Defense / Speed are calculated, never stored or sent: the same NPC shows the same numbers to everyone, and a
-- formula change applies to every NPC at once. value = (10 + 2 x level) x rarity x type weight x NPC spread (+-15%).
-- Rarity is only a slight bonus: duel damage grows with attack squared, so a bigger factor turns into one-shots
-- against a normal creature of the same level.

AzeCaught.COMBAT_BASE, AzeCaught.COMBAT_PER_LEVEL, AzeCaught.COMBAT_SPREAD = 10, 2, 0.15
AzeCaught.COMBAT_RARITY = { normal = 1, elite = 1.05, rare = 1.1, rareelite = 1.2, worldboss = 1.3 }
-- creature type id -> { attack, defense, speed }; types not listed (and unknown ones) are 1/1/1
AzeCaught.COMBAT_TYPES = {
    [1] = { 1.1, 0.9, 1.3 },   -- beast: quick
    [3] = { 1.3, 0.9, 1.0 },   -- demon: hits hard
    [6] = { 1.0, 1.3, 0.7 },   -- undead: tough and slow
    [9] = { 0.9, 1.4, 0.8 },   -- mechanical: armoured
}
AzeCaught.COMBAT_REFERENCE_LEVEL = 60   -- the base of a normal NPC of this level is a full bar
local COMBAT_KEYS = { "attack", "defense", "speed" }

-- The value of a full stat bar: the base of a normal NPC at COMBAT_REFERENCE_LEVEL.
---@return number
function AzeCaught.CombatScale()
    return AzeCaught.COMBAT_BASE + AzeCaught.COMBAT_PER_LEVEL * AzeCaught.COMBAT_REFERENCE_LEVEL
end
local HASH_MODULUS, HASH_MULTIPLIER = 2147483647, 48271   -- Park-Miller: exact in doubles (no bit library needed)

-- Three fixed rolls in [0, 1) for an NPC id. Warm-up steps spread neighbouring ids apart.
---@param npcID integer
---@return number[]
local function npcRolls(npcID)
    local value = (math.floor(math.abs(tonumber(npcID) or 0)) % (HASH_MODULUS - 1)) + 1
    for _ = 1, 4 do value = (value * HASH_MULTIPLIER) % HASH_MODULUS end
    local rolls = {}
    for index = 1, 3 do
        value = (value * HASH_MULTIPLIER) % HASH_MODULUS
        rolls[index] = (value - 1) / (HASH_MODULUS - 1)
    end
    return rolls
end

-- The Attack / Defense / Speed of a collection entry (any field may be missing or bad: neutral values are used).
---@param npcID integer
---@param entry { lvl?: integer, cls?: string, st?: NpcStats }|nil
---@return { attack: integer, defense: integer, speed: integer }
function AzeCaught.CombatStats(npcID, entry)
    entry = type(entry) == "table" and entry or {}
    local level = addon.Utility.SafeInteger(entry.lvl, 1, AzeCaught.MAXIMUM_LEVEL) or 1
    local base = (AzeCaught.COMBAT_BASE + AzeCaught.COMBAT_PER_LEVEL * level)
        * AzeCaught.COMBAT_RARITY[AzeCaught.Classification(entry.cls)]
    local typeID = type(entry.st) == "table" and entry.st.type or nil
    local weights = AzeCaught.COMBAT_TYPES[typeID] or { 1, 1, 1 }
    local rolls, result = npcRolls(npcID), {}
    for index, key in ipairs(COMBAT_KEYS) do
        local spread = 1 - AzeCaught.COMBAT_SPREAD + 2 * AzeCaught.COMBAT_SPREAD * rolls[index]
        result[key] = math.max(1, math.floor(base * weights[index] * spread + 0.5))
    end
    return result
end

-- One line of stats for the journal ("hp:900,power:1,type:1").
---@param stats NpcStats|nil
---@return string
function AzeCaught.StatsText(stats)
    if type(stats) ~= "table" then return "none" end
    local parts = {}
    for _, key in ipairs(addon.Utility.SortedKeys(stats)) do parts[#parts + 1] = key .. ":" .. tostring(stats[key]) end
    return #parts > 0 and table.concat(parts, ",") or "none"
end

-- points per second a need loses while awake: full (100) to needy takes its interval (0 when it is never needed)
---@param need string
---@param companion? CompanionState its profile; nil = the base schedule
---@return number
function AzeCaught.DecayPerSecond(need, companion)
    local profile = AzeCaught.ProfileOf(companion)
    local interval = profile.intervals[need]
    if not interval then return 0 end
    return (100 - profile.ok) / interval
end

-- Seconds of active time until `need` falls to the needy zone (0 when it is already there), for the minimap tooltip.
---@param companion CompanionState
---@param need string
---@return number
function AzeCaught.SecondsUntilNeedy(companion, need)
    local value = companion[need]
    if AzeCaught.ZoneOf(companion, need) ~= "ok" then return 0 end
    local perSecond = AzeCaught.DecayPerSecond(need, companion)
    if perSecond <= 0 then return math.huge end
    local profile = AzeCaught.ProfileOf(companion)
    if companion.asleep then
        if need == "energy" then return math.huge end
        perSecond = perSecond * AzeCaught.ASLEEP_DECAY
    end
    return (value - profile.ok) / perSecond
end

-- The companion's ranking value: NPC level + rarity bonus + hearts.
---@param companion { lvl: integer, cls: string, hearts: integer }|nil
---@return integer|nil
function AzeCaught.CompanionLevel(companion)
    if type(companion) ~= "table" then return nil end
    return (companion.lvl or 0) + (AzeCaught.RARITY_BONUS[AzeCaught.Classification(companion.cls)] or 0) + (companion.hearts or 0)
end

------------------------------------------------------------------ the active companions

AzeCaught.MAXIMUM_ACTIVE = 6   -- companions active at the same time (one duel team)

-- Cleans the active list (`activeIDs`, activation order) and writes the single-companion mirror older versions read
-- (`active`, `activeID`: the shown companion). Unknown, duplicate, non-string and surplus uids go; `shownID` is always
-- one of the list (the first when it is not). Data from before the list starts it from `activeID`.
---@param caught table db.caught
---@return boolean changed
function AzeCaught.CleanActive(caught)
    local roster, changed = type(caught.roster) == "table" and caught.roster or {}, false
    if type(caught.activeIDs) ~= "table" then
        caught.activeIDs = { type(caught.activeID) == "string" and caught.activeID or nil }
        changed = true
    end
    local list, seen, entries = {}, {}, 0
    for _, uid in pairs(caught.activeIDs) do entries = entries + 1 end
    for _, uid in ipairs(caught.activeIDs) do
        if type(uid) == "string" and roster[uid] and not seen[uid] and #list < AzeCaught.MAXIMUM_ACTIVE then
            list[#list + 1], seen[uid] = uid, true
        end
    end
    if #list ~= entries then changed = true end
    if not seen[caught.shownID] then
        if caught.shownID ~= list[1] then changed = true end
        caught.shownID = list[1]
    end
    caught.activeIDs = list
    caught.active = caught.shownID and roster[caught.shownID] or nil
    caught.activeID = caught.shownID
    return changed
end

-- The shown one changed (or the list did): the mirrors follow.
local function shownChanged()
    AzeCaught.CleanActive(AzeCaught.State())
    addon.Arena.MirrorTraining()
end

-- The first place of the party changed hands: the new main companion is shown.
---@param caught table
---@param before string|nil the uid that was first
local function followMain(caught, before)
    if caught.activeIDs[1] ~= before then caught.shownID = caught.activeIDs[1] end
end

-- The main companion: the first one of the party. The games play with it, and it is shown after the login.
-- nil = an empty party.
---@return CompanionState|nil
function AzeCaught.Main()
    local caught = AzeCaught.State()
    return caught.activeIDs[1] and caught.roster[caught.activeIDs[1]] or nil
end

-- The shown companion: the page of the carousels, the one that care and training act on. nil = none active.
---@return CompanionState|nil
function AzeCaught.Shown()
    local caught = AzeCaught.State()
    return caught.shownID and caught.roster[caught.shownID] or nil
end

-- The old name of Shown().
---@return CompanionState|nil
function AzeCaught.Active() return AzeCaught.Shown() end

-- The active companions in activation order.
---@return CompanionState[]
function AzeCaught.ActiveList()
    local caught, list = AzeCaught.State(), {}
    for _, uid in ipairs(caught.activeIDs) do
        if caught.roster[uid] then list[#list + 1] = caught.roster[uid] end
    end
    return list
end

---@param uid any
---@return boolean
function AzeCaught.IsActive(uid)
    if type(uid) ~= "string" then return false end
    for _, activeUid in ipairs(AzeCaught.State().activeIDs) do
        if activeUid == uid then return true end
    end
    return false
end

-- Shows active companion `uid` (both carousels). Returns true when it is active.
---@param uid any
---@return boolean
function AzeCaught.SetShown(uid)
    if not AzeCaught.IsActive(uid) then return false end
    AzeCaught.State().shownID = uid
    shownChanged()
    return true
end

-- Moves the shown companion `step` places along the active list, wrapping around. Returns the shown companion.
---@param step integer
---@return CompanionState|nil
function AzeCaught.CycleShown(step)
    local caught = AzeCaught.State()
    local count = #caught.activeIDs
    if count == 0 then return nil end
    local index = 1
    for position, uid in ipairs(caught.activeIDs) do if uid == caught.shownID then index = position end end
    caught.shownID = caught.activeIDs[(index - 1 + (tonumber(step) or 1)) % count + 1]
    shownChanged()
    return AzeCaught.Shown()
end

-- No companion active (a reset, the tests).
function AzeCaught.ClearActive()
    local caught = AzeCaught.State()
    caught.activeIDs, caught.shownID = {}, nil
    shownChanged()
end

-- Takes `uid` out of the active list; when it was shown, its neighbour in the list is shown. A new first one is shown.
---@param caught table
---@param uid string
local function leaveActive(caught, uid)
    local main = caught.activeIDs[1]
    for index, activeUid in ipairs(caught.activeIDs) do
        if activeUid == uid then
            table.remove(caught.activeIDs, index)
            if caught.shownID == uid then caught.shownID = caught.activeIDs[index] or caught.activeIDs[index - 1] end
            break
        end
    end
    followMain(caught, main)
    shownChanged()
end

-- The active companion with the highest TLevel (a tie: the earlier activated one), or nil.
---@return CompanionState|nil
function AzeCaught.Strongest()
    local best, bestLevel
    for _, companion in ipairs(AzeCaught.ActiveList()) do
        local level = AzeCaught.CompanionLevel(companion)
        if best == nil or level > bestLevel then best, bestLevel = companion, level end
    end
    return best
end

-- Every value of the companion in one table (journal details for select, death, run-away, snapshot).
---@param companion CompanionState
---@return table
function AzeCaught.Describe(companion)
    return { uid = companion.uid, npc = companion.npc, name = companion.n, nick = companion.info and companion.info.nick, level = companion.lvl, class = companion.cls, display = companion.disp,
        hunger = round1(companion.hunger), thirst = round1(companion.thirst), affection = round1(companion.affection),
        energy = round1(companion.energy), asleep = companion.asleep and round1(companion.asleep) or nil,
        hearts = companion.hearts, fedStreak = companion.fedStreak, careStreak = companion.careStreak,
        starve = round1(companion.starve), neglect = round1(companion.neglect),
        age = round1(AzeCaught.State().activeSeconds - companion.since), rank = AzeCaught.CompanionLevel(companion),
        streakIn = companion.streakAt and math.max(0, round1(AzeCaught.CARE_STREAK_GAP
            - (AzeCaught.State().activeSeconds - companion.streakAt))) or 0 }
end

------------------------------------------------------------------ the hearts ledger

AzeCaught.LOCKET_REASON = "heartLocket" -- the ledger row of a heart the Heart Locket kept (delta 0)
AzeCaught.HEART_LEDGER = 50          -- newest heart changes kept per companion (companion.hl)
AzeCaught.HEART_MERGE_GAP = 1800     -- seconds: neglect losses closer than this to the last one share its line
AzeCaught.MAXIMUM_REASON_BYTES = 24

---@class HeartLedgerEntry
---@field t integer server time of the (last) change
---@field d integer hearts gained (+) or lost (-)
---@field r string reason id (a care action, "neglect", an item id)
---@field a integer hearts after it
---@field n? integer neglect losses merged into this line (2 or more)

-- Books one heart change in the companion's own ledger (local only, never sent). Neglect losses in a row share one
-- line, so a long neglect does not push the older changes out.
---@param companion CompanionState
---@param delta integer
---@param reason string
---@param now integer
local function bookHearts(companion, delta, reason, now)
    if type(companion.hl) ~= "table" then companion.hl = {} end
    local ledger = companion.hl
    local last = ledger[#ledger]
    if reason == "neglect" and last and last.r == "neglect" and now - last.t <= AzeCaught.HEART_MERGE_GAP then
        last.d, last.a, last.t, last.n = last.d + delta, companion.hearts, now, (last.n or 1) + 1
        return
    end
    ledger[#ledger + 1] = { t = now, d = delta, r = reason, a = companion.hearts }
    while #ledger > AzeCaught.HEART_LEDGER do table.remove(ledger, 1) end
end

-- A clean copy of a hearts ledger from saved data: bad entries dropped alone, the newest HEART_LEDGER kept.
---@param raw any
---@return HeartLedgerEntry[]|nil
function AzeCaught.CleanHeartLedger(raw)
    if type(raw) ~= "table" then return nil end
    local SafeInteger, limit = addon.Utility.SafeInteger, AzeCaught.MAXIMUM_HEARTS
    local clean = {}
    for _, entry in ipairs(raw) do
        if type(entry) == "table" then
            local t, d, a = SafeInteger(entry.t, 0), SafeInteger(entry.d, -2 * limit, 2 * limit), SafeInteger(entry.a, -limit, limit)
            local r = entry.r
            local n = entry.n == nil or SafeInteger(entry.n, 2, 1000000)
            if t and d and (d ~= 0 or r == AzeCaught.LOCKET_REASON) and a and n and type(r) == "string" and #r <= AzeCaught.MAXIMUM_REASON_BYTES and r:match("^%a[%w]*$") then
                clean[#clean + 1] = { t = t, d = d, r = r, a = a, n = entry.n }
            end
        end
    end
    while #clean > AzeCaught.HEART_LEDGER do table.remove(clean, 1) end
    return clean
end

-- The hearts ledger of companion `uid` (any companion of the roster), oldest first; empty when it has none.
---@param uid any
---@return HeartLedgerEntry[]
function AzeCaught.HeartLedger(uid)
    local companion = type(uid) == "string" and AzeCaught.State().roster[uid]
    return companion and type(companion.hl) == "table" and companion.hl or {}
end

---@param companion CompanionState
---@param delta integer
---@param reason string
local function changeHearts(companion, delta, reason)
    if delta == 0 then return end
    local before = companion.hearts
    companion.hearts = clamp(before + delta, -AzeCaught.MAXIMUM_HEARTS, AzeCaught.MAXIMUM_HEARTS)
    AzeCaught.Journal("INFORMATION", "hearts", "hearts changed",
        { delta = delta, reason = reason, before = before, after = companion.hearts, npc = companion.npc })
    if companion.hearts ~= before then bookHearts(companion, companion.hearts - before, reason, addon.Utility.Now()) end
    AzeCaught.NotePeak(companion)
end

-- Gives `delta` hearts to active companion `uid` (nil: the shown one), outside the care rules (an item). Returns
-- { before, after }, or nil and why: "none" (no such active companion), "readonly", "maximum" (no room left).
---@param delta integer
---@param reason string journal reason
---@param uid? string
---@return { before: integer, after: integer }|nil
---@return string|nil reason
function AzeCaught.GiveHearts(delta, reason, uid)
    local companion = AzeCaught.CareTarget(uid)
    if not companion then return nil, "none" end
    if addon.Store.db.readonly then return nil, "readonly" end
    if companion.hearts + delta > AzeCaught.MAXIMUM_HEARTS then return nil, "maximum" end
    local before = companion.hearts
    changeHearts(companion, delta, reason)
    return { before = before, after = companion.hearts }
end

-- Remembers my best companion level of this week (the weekly ranking): the highest of `companion` and the active ones.
---@param companion CompanionState|nil
---@param now? integer
function AzeCaught.NotePeak(companion, now)
    local caught = AzeCaught.State()
    local periodKey = addon.Games.PeriodKey(now or addon.Utility.Now())
    local level = AzeCaught.CompanionLevel(companion)
    local strongest = AzeCaught.CompanionLevel(AzeCaught.Strongest())
    if strongest and (level == nil or strongest > level) then level = strongest end
    if level and (caught.peaks[periodKey] == nil or level > caught.peaks[periodKey]) then
        caught.peaks[periodKey] = level
        local keys = addon.Utility.SortedKeys(caught.peaks)
        for index = 1, #keys - AzeCaught.MAXIMUM_WEEKS do caught.peaks[keys[index]] = nil end
    end
    if level and level > 0 then
        addon.Boards.Submit(addon.Store.db.me, "tlevel", level, now or addon.Utility.Now())
    end
end

-- Removes one catch of `npcID` (death, running away). The entry stays in the collection as found.
---@param npcID integer
local function releaseOne(npcID)
    local entry = AzeCaught.State().collection[npcID]
    if entry then entry.caught = math.max(0, entry.caught - 1) end
end

------------------------------------------------------------------ the roster (every catch is its own companion)

AzeCaught.ROSTER_LIMIT = 1000   -- a technical bound for the saved data, not a game limit

---@param npcID integer
---@param entry CollectionEntry
---@param uid string
---@return CompanionState
local function freshCompanion(npcID, entry, uid, activeSeconds)
    return { uid = uid, npc = npcID, n = entry.n, lvl = entry.lvl, cls = entry.cls, disp = entry.disp,
        since = activeSeconds or 0, hunger = 100, thirst = 100, affection = 100, energy = 100, asleep = nil,
        hearts = 0, fedStreak = 0, careStreak = 0, starve = 0, neglect = 0, snap = 0,
        zones = { hunger = "ok", thirst = "ok", affection = "ok", energy = "ok" } }
end

---@param caught table
---@return string
local function newUid(caught)
    local next = (tonumber(caught.nextID) or 0) + 1
    while caught.roster["u" .. next] do next = next + 1 end
    caught.nextID = next
    return "u" .. next
end

---@param uid any
---@return number
local function uidNumber(uid) return tonumber(type(uid) == "string" and uid:match("^u(%d+)$")) or math.huge end
AzeCaught.UidNumber = uidNumber

-- Keeps the roster in step with the collection: each NPC's `caught` count is that many companions. Missing ones are
-- added fresh (also when moving from the one-companion data), surplus resting ones go (newest first), and the active
-- companion is always in the roster. Returns true when something changed.
---@param caught? table db.caught (default: the live one)
---@return boolean
function AzeCaught.Reconcile(caught)
    caught = caught or AzeCaught.State()
    local roster, collection, changed = caught.roster, caught.collection, false
    local active = caught.active
    if type(caught.activeIDs) ~= "table" and type(active) == "table" and collection[active.npc] then
        -- data from before the active list: the one companion keeps (or gets) its roster place
        if type(active.uid) ~= "string" or not roster[active.uid] then
            if type(active.uid) ~= "string" then active.uid = newUid(caught) end
            roster[active.uid] = active
            changed = true
        end
        caught.activeID = active.uid
    end
    local byNpc = {}
    for uid, companion in pairs(roster) do
        if not collection[companion.npc] then
            roster[uid], changed = nil, true
        else
            byNpc[companion.npc] = byNpc[companion.npc] or {}
            table.insert(byNpc[companion.npc], uid)
        end
    end
    if AzeCaught.CleanActive(caught) then changed = true end
    local isActive, activeOf = {}, {}
    for _, uid in ipairs(caught.activeIDs) do
        isActive[uid] = true
        activeOf[roster[uid].npc] = (activeOf[roster[uid].npc] or 0) + 1
    end
    local count = addon.Utility.Count(roster)
    for _, npcID in ipairs(addon.Utility.SortedKeys(collection)) do
        local entry = collection[npcID]
        local uids = byNpc[npcID] or {}
        table.sort(uids, function(left, right) return uidNumber(left) < uidNumber(right) end)
        local want = math.max(entry.caught or 0, activeOf[npcID] or 0)
        for index = #uids, 1, -1 do
            if #uids <= want then break end
            if not isActive[uids[index]] then
                roster[uids[index]] = nil
                table.remove(uids, index)
                count, changed = count - 1, true
            end
        end
        while #uids < want and count < AzeCaught.ROSTER_LIMIT do
            local uid = newUid(caught)
            roster[uid] = freshCompanion(npcID, entry, uid, caught.activeSeconds)
            uids[#uids + 1] = uid
            count, changed = count + 1, true
        end
        entry.caught = #uids
    end
    return changed
end

------------------------------------------------------------------ nickname and catch origin

---@param text string
---@return integer
local function characterCount(text) return select(2, text:gsub("[^\128-\191]", "")) end

-- The player's input as a nickname: control characters and "|" (escape codes) removed, runs of spaces made one,
-- trimmed. "" clears the nickname. Nil and why for "invalid" (not UTF-8) and "toolong" (more than
-- MAXIMUM_NICK_CHARACTERS characters).
---@param text any
---@return string|nil
---@return string|nil reason
function AzeCaught.NormalizeNickname(text)
    if type(text) ~= "string" then return nil, "invalid" end
    text = addon.Utility.StripControlCharacters(text):gsub("|", ""):gsub("%s+", " "):match("^ *(.-) *$")
    if not addon.Utility.IsValidUtf8(text) then return nil, "invalid" end
    if characterCount(text) > AzeCaught.MAXIMUM_NICK_CHARACTERS then return nil, "toolong" end
    return text
end

-- `value` when it is a nickname as NormalizeNickname leaves it (saved data, a peer's field); otherwise nil.
---@param value any
---@return string|nil
function AzeCaught.CleanNickname(value)
    local clean = addon.Utility.CleanString(value, AzeCaught.MAXIMUM_NICK_BYTES)
    if not clean or clean == "" or clean:find("|", 1, true) then return nil end
    if AzeCaught.NormalizeNickname(clean) ~= clean then return nil end
    return clean
end

-- A clean copy of a companion's info, or nil when nothing valid is left. A bad value is dropped alone.
---@param raw any
---@return CompanionInfo|nil
function AzeCaught.CleanInfo(raw)
    if type(raw) ~= "table" then return nil end
    local SafeInteger = addon.Utility.SafeInteger
    local dungeon = type(raw.dg) == "string" and #raw.dg <= 32 and raw.dg:match("^%l+%d*$") and raw.dg or nil
    local clean = { nick = AzeCaught.CleanNickname(raw.nick), at = SafeInteger(raw.at, 1, AzeCaught.MAXIMUM_ID),
        map = SafeInteger(raw.map, 1, AzeCaught.MAXIMUM_ID), dg = dungeon }
    if clean.nick == nil and clean.at == nil and clean.map == nil and clean.dg == nil then return nil end
    return clean
end

-- The nickname a companion (`info.nick`) or a peer's companion or fighter (`nk`) carries, or nil. A creature of another
-- player (`isForeign`) has none while the option hides those.
---@param companion table
---@return string|nil
local function nicknameOf(companion)
    if companion.isForeign and not addon.OutsideDuels.ShowsNicknames() then return nil end
    local nick = type(companion.info) == "table" and companion.info.nick or companion.nk
    return type(nick) == "string" and nick ~= "" and nick or nil
end

-- The name a companion is shown with: its nickname, else the species name. Raw text: escape it before display.
---@param companion table|nil a CompanionState, or a peer's companion or fighter (`nk`)
---@return string
function AzeCaught.ShownName(companion)
    if type(companion) ~= "table" then return "?" end
    return nicknameOf(companion) or (type(companion.n) == "string" and companion.n) or "?"
end

-- The species name of a companion or fighter: from its NPC id in my collection first, else the name it carries.
---@param companion table|nil
---@return string
function AzeCaught.SpeciesName(companion)
    if type(companion) ~= "table" then return "?" end
    local entry = AzeCaught.State().collection[companion.npc or 0]
    if entry and type(entry.n) == "string" then return entry.n end
    return type(companion.n) == "string" and companion.n or "?"
end

-- True when the companion or fighter carries a nickname (then the species is worth a hover).
---@param companion table|nil
---@return boolean
function AzeCaught.HasNickname(companion)
    return type(companion) == "table" and nicknameOf(companion) ~= nil
end

---@alias NicknameRefusal "readonly"|"unknown"|"invalid"|"toolong"|"empty"|"named"

-- True when my companion can still get its nickname (a companion is named once).
---@param companion table|nil
---@return boolean
function AzeCaught.CanRename(companion)
    return type(companion) == "table" and companion.uid ~= nil and not AzeCaught.HasNickname(companion)
        and not addon.Store.db.readonly
end

-- Gives my companion `uid` its nickname. A companion is named once: refused with "named" when it has one, "empty"
-- when nothing is left after cleaning. Returns the stored nickname.
---@param uid any
---@param text any
---@return string|nil
---@return NicknameRefusal|nil
function AzeCaught.SetNickname(uid, text)
    if addon.Store.db.readonly then return nil, "readonly" end
    local companion = AzeCaught.Companion(uid)
    if not companion then return nil, "unknown" end
    if AzeCaught.HasNickname(companion) then return nil, "named" end
    local nick, reason = AzeCaught.NormalizeNickname(text)
    if not nick then return nil, reason end
    if nick == "" then return nil, "empty" end
    local info = companion.info or {}
    info.nick = nick
    companion.info = AzeCaught.CleanInfo(info)
    AzeCaught.Journal("INFORMATION", "companion.nick", "a companion got its nickname",
        { uid = companion.uid, npc = companion.npc, nick = nick })
    return nick
end

-- Dev: takes the nickname away again (the catch origin stays), so the naming can be tried once more.
---@param uid any
---@return boolean|nil
function AzeCaught.ClearNickname(uid)
    local companion = AzeCaught.Companion(uid)
    if addon.Store.db.readonly or not companion or not companion.info then return nil end
    local before = companion.info.nick
    companion.info.nick = nil
    companion.info = AzeCaught.CleanInfo(companion.info)
    AzeCaught.Journal("INFORMATION", "companion.nick", "a nickname was cleared (dev)", { uid = companion.uid, before = before })
    return true
end

-- My companion's catch origin: server time, uiMapID and the dungeon key (a dungeon boss), each nil when not recorded.
---@param companion table|nil
---@return integer|nil at
---@return integer|nil map
---@return string|nil dungeon
function AzeCaught.CatchOrigin(companion)
    local info = type(companion) == "table" and companion.info
    if type(info) ~= "table" then return nil, nil, nil end
    return info.at, info.map, info.dg
end

-- My companions, the active ones first (in activation order), then by name and catch order.
---@return CompanionState[]
function AzeCaught.Roster()
    AzeCaught.Reconcile()
    local caught = AzeCaught.State()
    local list, order = {}, {}
    for index, uid in ipairs(caught.activeIDs) do order[uid] = index end
    for _, companion in pairs(caught.roster) do list[#list + 1] = companion end
    table.sort(list, function(left, right)
        local leftOrder, rightOrder = order[left.uid] or math.huge, order[right.uid] or math.huge
        if leftOrder ~= rightOrder then return leftOrder < rightOrder end
        local leftName, rightName = AzeCaught.ShownName(left):lower(), AzeCaught.ShownName(right):lower()
        if leftName ~= rightName then return leftName < rightName end
        return uidNumber(left.uid) < uidNumber(right.uid)
    end)
    return list
end

---@param uid any
---@return CompanionState|nil
function AzeCaught.Companion(uid)
    if type(uid) ~= "string" then return nil end
    return AzeCaught.State().roster[uid]
end

-- Gives companion `uid` the look `display` (a CreatureDisplayInfo id). Returns true when stored.
---@param uid string
---@param display integer
---@return boolean
function AzeCaught.SetDisplay(uid, display)
    local companion = AzeCaught.Companion(uid)
    local valid = addon.Utility.SafeInteger(display, 1, AzeCaught.MAXIMUM_ID)
    if not companion or not valid or addon.Store.db.readonly then return false end
    if companion.disp ~= valid then
        AzeCaught.Journal("INFORMATION", "companion.display", "a companion got its look",
            { uid = uid, npc = companion.npc, before = companion.disp, display = valid })
    end
    companion.disp = valid
    return true
end

-- Picks a look from up to `tries` loads of an NPC (`load` returns the display id and model file the client loaded, or
-- nil): the first whose model file is `wantFile`, else (or without `wantFile`) the first loaded. Returns the display id
-- or nil, whether it matched `wantFile`, and the loads it took.
---@param load fun(): integer|nil, integer|nil
---@param wantFile integer|nil
---@param tries integer
---@return integer|nil display
---@return boolean matched
---@return integer tries
function AzeCaught.PickDisplay(load, wantFile, tries)
    local first
    for try = 1, tries do
        local display, file = load()
        if display then
            first = first or display
            if not wantFile then return display, false, try end
            if file == wantFile then return display, true, try end
        end
    end
    return first, false, tries
end

-- My companions without a stored look: an NPC id can have several (male and female), and without one the client picks
-- one by itself each time the model is loaded.
---@return CompanionState[]
function AzeCaught.WithoutDisplay()
    local list = {}
    for _, companion in pairs(AzeCaught.State().roster) do
        if (tonumber(companion.disp) or 0) <= 0 then list[#list + 1] = companion end
    end
    table.sort(list, function(left, right) return uidNumber(left.uid) < uidNumber(right.uid) end)
    return list
end

---@alias SelectRefusal "unknown"|"notcaught"|"same"|"full"|"resting"|"readonly"

-- Finds the roster companion for `id`: a uid, or an NPC id (the oldest resting companion of that NPC; when all of it
-- are active, the oldest active one). Returns the companion or nil and the refusal.
---@param caught table
---@param id string|integer
---@return CompanionState|nil
---@return SelectRefusal|nil
local function resolve(caught, id)
    if type(id) == "string" then
        local companion = caught.roster[id]
        if not companion then return nil, "unknown" end
        return companion
    end
    local entry = caught.collection[id]
    if not entry then return nil, "unknown" end
    if (entry.caught or 0) < 1 then return nil, "notcaught" end
    local resting, active
    for uid, candidate in pairs(caught.roster) do
        if candidate.npc == id then
            if AzeCaught.IsActive(uid) then
                if not active or uidNumber(uid) < uidNumber(active.uid) then active = candidate end
            elseif not resting or uidNumber(uid) < uidNumber(resting.uid) then
                resting = candidate
            end
        end
    end
    return resting or active, (resting or active) == nil and "unknown" or nil
end

-- A companion goes to rest: its needs freeze and its training stops (not refunded). Returns true when a training stopped.
---@param caught table
---@param companion CompanionState
---@return boolean|nil trainingCancelled
local function goToRest(caught, companion)
    local trainingCancelled = addon.Arena.CancelTraining(companion.uid) and true or nil
    addon.Wounds.Settle(companion, caught.activeSeconds)
    companion.restAt = caught.activeSeconds
    AzeCaught.Journal("INFORMATION", "companion.switch", "a companion rests", AzeCaught.Describe(companion))
    return trainingCancelled
end

-- A resting companion wakes up where it stopped: the time-based fields move on by the resting time.
---@param caught table
---@param companion CompanionState
---@param now integer
local function wakeFromRest(caught, companion, now)
    addon.Wounds.Settle(companion, caught.activeSeconds)   -- recovered while resting, by its frozen needs
    if companion.restAt then
        local rested = math.max(0, caught.activeSeconds - companion.restAt)
        companion.since = (companion.since or 0) + rested
        if companion.streakAt then companion.streakAt = companion.streakAt + rested end
        companion.restAt = nil
    end
    local description = AzeCaught.Describe(companion)
    local profile = AzeCaught.ProfileOf(companion)
    description.profile = ("ok<=%d critical<%d food=%s water=%s pet=%s awake=%s traits=%s"):format(profile.ok, profile.critical,
        tostring(profile.intervals.hunger), tostring(profile.intervals.thirst), tostring(profile.intervals.affection),
        tostring(profile.intervals.energy), table.concat(profile.traits, ","))
    AzeCaught.Journal("INFORMATION", "companion.select", "a companion was selected", description)
end

-- Makes a resting roster companion active as well (`id` a uid, or an NPC id) and shows it. Nothing is reset: it
-- continues where it stopped. The other active companions stay. Refused "full" at MAXIMUM_ACTIVE.
---@param id string|integer
---@param now integer server time
---@return CompanionState|nil
---@return SelectRefusal|nil
function AzeCaught.Activate(id, now)
    local caught = AzeCaught.State()
    if addon.Store.db.readonly then return nil, "readonly" end
    AzeCaught.Reconcile()
    local companion, refusal = resolve(caught, id)
    if not companion then return nil, refusal end
    if AzeCaught.IsActive(companion.uid) then return nil, "same" end
    if #caught.activeIDs >= AzeCaught.MAXIMUM_ACTIVE then return nil, "full" end
    wakeFromRest(caught, companion, now)
    caught.activeIDs[#caught.activeIDs + 1] = companion.uid
    caught.shownID = companion.uid
    shownChanged()
    AzeCaught.NotePeak(companion, now)
    return companion
end

-- Lets active companion `uid` rest; the others stay active. Returns true and whether its training stopped, or nil
-- and the refusal ("unknown", "resting", "readonly").
---@param uid string
---@param now integer
---@return boolean|nil
---@return SelectRefusal|nil
---@return boolean|nil trainingCancelled
function AzeCaught.Rest(uid, now)
    local caught = AzeCaught.State()
    if addon.Store.db.readonly then return nil, "readonly" end
    local companion = AzeCaught.Companion(uid)
    if not companion then return nil, "unknown" end
    if not AzeCaught.IsActive(uid) then return nil, "resting" end
    local trainingCancelled = goToRest(caught, companion)
    leaveActive(caught, uid)
    return true, nil, trainingCancelled
end

-- Makes `id` (a uid, or an NPC id) the only active companion: every other active one rests (its training stops, not
-- refunded). "same" when it already is the only one.
---@param id string|integer
---@param now integer server time
---@return CompanionState|nil
---@return SelectRefusal|nil
---@return boolean|nil trainingCancelled
function AzeCaught.Select(id, now)
    local caught = AzeCaught.State()
    if addon.Store.db.readonly then return nil, "readonly" end
    AzeCaught.Reconcile()
    local companion, refusal = resolve(caught, id)
    if not companion then return nil, refusal end
    local wasActive = AzeCaught.IsActive(companion.uid)
    if wasActive and #caught.activeIDs == 1 then return nil, "same" end
    local trainingCancelled
    for _, other in ipairs(AzeCaught.ActiveList()) do
        if other ~= companion and goToRest(caught, other) then trainingCancelled = true end
    end
    if not wasActive then wakeFromRest(caught, companion, now) end
    caught.activeIDs, caught.shownID = { companion.uid }, companion.uid
    shownChanged()
    AzeCaught.NotePeak(companion, now)
    return companion, nil, trainingCancelled
end

-- Lets one roster companion go for good. Reasons: "readonly", "unknown".
---@param uid string
---@return boolean|nil
---@return string|nil reason
function AzeCaught.Release(uid)
    local caught = AzeCaught.State()
    if addon.Store.db.readonly then return nil, "readonly" end
    local companion = AzeCaught.Companion(uid)
    if not companion then return nil, "unknown" end
    addon.Arena.CancelTraining(uid)
    caught.roster[uid] = nil
    leaveActive(caught, uid)
    releaseOne(companion.npc)
    AzeCaught.Journal("INFORMATION", "companion.release", "a companion was released", AzeCaught.Describe(companion))
    return true
end

------------------------------------------------------------------ the party and the box

-- The party is the active list (at most MAXIMUM_ACTIVE, in party order); every other roster companion is in the box,
-- frozen like a resting one. The box orders: newest first, level, rarity, creature type.
AzeCaught.BOX_SORTS = { "new", "level", "rarity", "type" }

---@alias BoxRefusal "readonly"|"unknown"|"full"|"slot"|"same"|"boxed"

-- The party in party order (the active list).
---@return CompanionState[]
function AzeCaught.Party() return AzeCaught.ActiveList() end

---@param uid any
---@return boolean
function AzeCaught.IsBoxed(uid)
    return AzeCaught.Companion(uid) ~= nil and not AzeCaught.IsActive(uid)
end

-- The next box sort after `sort` (wraps around; an unknown one starts over).
---@param sort any
---@return string
function AzeCaught.NextBoxSort(sort)
    for index, key in ipairs(AzeCaught.BOX_SORTS) do
        if key == sort then return AzeCaught.BOX_SORTS[index % #AzeCaught.BOX_SORTS + 1] end
    end
    return AzeCaught.BOX_SORTS[1]
end

---@param companion CompanionState
---@return integer
local function creatureTypeOf(companion)
    local entry = AzeCaught.State().collection[companion.npc]
    return tonumber(companion.ty) or tonumber(entry and entry.ty) or 99
end

---@param companion CompanionState
---@return integer
local function caughtAt(companion)
    return tonumber(companion.info and companion.info.at) or 0
end

-- The companions in the box, sorted by `sort` (BOX_SORTS; unknown = "new"). Ties go by catch order, newest first,
-- so the order is stable.
---@param sort? string
---@return CompanionState[]
function AzeCaught.Boxed(sort)
    AzeCaught.Reconcile()
    local caught, list = AzeCaught.State(), {}
    for uid, companion in pairs(caught.roster) do
        if not AzeCaught.IsActive(uid) then list[#list + 1] = companion end
    end
    local function newer(left, right)
        local leftAt, rightAt = caughtAt(left), caughtAt(right)
        if leftAt ~= rightAt then return leftAt > rightAt end
        return uidNumber(left.uid) > uidNumber(right.uid)
    end
    local function duelLevel(companion) return addon.Arena.DuelLevel(addon.Arena.Fighter(companion)) end
    local keys = {
        level = function(companion) return -duelLevel(companion) end,
        rarity = function(companion) return -(AzeCaught.RARITY_BONUS[AzeCaught.Classification(companion.cls)] or 0) end,
        type = creatureTypeOf,
    }
    local key = keys[sort]
    table.sort(list, function(left, right)
        if key then
            local leftKey, rightKey = key(left), key(right)
            if leftKey ~= rightKey then return leftKey < rightKey end
            if sort ~= "level" then
                local leftLevel, rightLevel = duelLevel(left), duelLevel(right)
                if leftLevel ~= rightLevel then return leftLevel > rightLevel end
            end
        end
        return newer(left, right)
    end)
    return list
end

-- Puts box companion `uid` into party place `slot` (1..MAXIMUM_ACTIVE). An occupied place swaps: the companion in it
-- goes into the box (its training stops) and the new one takes its place; when it was shown or first, the new one is shown.
-- A free place (any slot past the party's end) adds it at the end. A party companion is moved within the party
-- instead (ReorderParty). Returns the companion, or nil and the refusal; third: a training stopped.
---@param uid string
---@param slot integer
---@param now integer server time
---@return CompanionState|nil
---@return BoxRefusal|nil
---@return boolean|nil trainingCancelled
function AzeCaught.MoveToParty(uid, slot, now)
    local caught = AzeCaught.State()
    if addon.Store.db.readonly then return nil, "readonly" end
    local companion = AzeCaught.Companion(uid)
    if not companion then return nil, "unknown" end
    slot = addon.Utility.SafeInteger(slot, 1, AzeCaught.MAXIMUM_ACTIVE)
    if not slot then return nil, "slot" end
    if AzeCaught.IsActive(uid) then
        local moved, refusal = AzeCaught.ReorderParty(uid, slot)
        return moved and companion or nil, refusal
    end
    local occupant = caught.activeIDs[slot]
    if not occupant then
        if #caught.activeIDs >= AzeCaught.MAXIMUM_ACTIVE then return nil, "full" end
        local shown = caught.shownID
        wakeFromRest(caught, companion, now)
        caught.activeIDs[#caught.activeIDs + 1] = uid
        caught.shownID = shown or uid
        shownChanged()
        AzeCaught.NotePeak(companion, now)
        AzeCaught.Journal("INFORMATION", "box.party", "a companion joined the party from the box",
            { uid = uid, npc = companion.npc, slot = #caught.activeIDs })
        return companion
    end
    local leaving, main = caught.roster[occupant], caught.activeIDs[1]
    local trainingCancelled = goToRest(caught, leaving)
    wakeFromRest(caught, companion, now)
    caught.activeIDs[slot] = uid
    if caught.shownID == occupant then caught.shownID = uid end
    followMain(caught, main)
    shownChanged()
    AzeCaught.NotePeak(companion, now)
    AzeCaught.Journal("INFORMATION", "box.swap", "a box companion swapped with a party companion",
        { uid = uid, npc = companion.npc, out = occupant, outNpc = leaving.npc, slot = slot, trainingCancelled = trainingCancelled })
    return companion, nil, trainingCancelled
end

-- Puts party companion `uid` into the box (its training stops). Returns true, or nil and the refusal; third: a
-- training stopped.
---@param uid string
---@param now integer
---@return boolean|nil
---@return BoxRefusal|nil
---@return boolean|nil trainingCancelled
function AzeCaught.MoveToBox(uid, now)
    if addon.Store.db.readonly then return nil, "readonly" end
    if not AzeCaught.Companion(uid) then return nil, "unknown" end
    if not AzeCaught.IsActive(uid) then return nil, "boxed" end
    local ok, _, trainingCancelled = AzeCaught.Rest(uid, now)
    if ok then AzeCaught.Journal("INFORMATION", "box.store", "a party companion went into the box", { uid = uid }) end
    return ok, nil, trainingCancelled
end

-- Moves party companion `uid` to party place `slot`: it swaps places with the companion there; on a free place it
-- becomes the last one and the others close up.
-- The party order is the carousel order and the duel order; a new first one is the main companion and shown. Returns true, or nil and the refusal.
---@param uid string
---@param slot integer
---@return boolean|nil
---@return BoxRefusal|nil
function AzeCaught.ReorderParty(uid, slot)
    local caught = AzeCaught.State()
    if addon.Store.db.readonly then return nil, "readonly" end
    if not AzeCaught.IsActive(uid) then return nil, AzeCaught.Companion(uid) and "boxed" or "unknown" end
    slot = addon.Utility.SafeInteger(slot, 1, AzeCaught.MAXIMUM_ACTIVE)
    if not slot then return nil, "slot" end
    local occupant = caught.activeIDs[slot]
    slot = math.min(slot, #caught.activeIDs)
    local from
    for index, activeUid in ipairs(caught.activeIDs) do if activeUid == uid then from = index end end
    if from == slot then return nil, "same" end
    local main = caught.activeIDs[1]
    if occupant then
        caught.activeIDs[from], caught.activeIDs[slot] = occupant, uid
    else
        table.remove(caught.activeIDs, from)
        table.insert(caught.activeIDs, uid)
    end
    followMain(caught, main)
    shownChanged()
    AzeCaught.Journal("INFORMATION", "box.order", "the party order changed", { uid = uid, from = from, to = slot, swappedWith = occupant })
    return true
end

-- A new companion (a catch, a restore code): it joins the party when there is room (the shown one stays shown, or it
-- becomes shown when none is), else it stays in the box. Returns "party" or "box" (nil: read-only saved data).
---@param companion CompanionState
---@param now integer
---@return "party"|"box"|nil
function AzeCaught.Welcome(companion, now)
    local caught = AzeCaught.State()
    if addon.Store.db.readonly then return nil end
    if AzeCaught.IsActive(companion.uid) then return "party" end
    if #caught.activeIDs >= AzeCaught.MAXIMUM_ACTIVE then
        if not companion.restAt then companion.restAt = caught.activeSeconds end
        return "box"
    end
    AzeCaught.MoveToParty(companion.uid, #caught.activeIDs + 1, now)
    return AzeCaught.IsActive(companion.uid) and "party" or "box"
end

-- Fills every need of party companion `companion` to 100 and wakes it (the innkeeper's rest). Free, no hearts or
-- streaks; starving stops. Returns true when something changed.
---@param companion CompanionState
---@return boolean
function AzeCaught.FillNeeds(companion)
    if type(companion) ~= "table" or addon.Store.db.readonly then return false end
    local changed = companion.asleep ~= nil or (companion.starve or 0) > 0
    for _, need in ipairs(AzeCaught.NEEDS) do
        if (companion[need] or 0) < 100 then changed = true end
        companion[need] = 100
        companion.zones = type(companion.zones) == "table" and companion.zones or {}
        companion.zones[need] = AzeCaught.ZoneOf(companion, need)
    end
    companion.asleep, companion.starve = nil, 0
    return changed
end

-- The first load with the box: once per character, a journal line with the party and box counts. Returns the counts
-- the first time (for the one-time chat hint), nil after.
---@return { party: integer, box: integer }|nil
function AzeCaught.BoxIntroduction()
    local caught = AzeCaught.State()
    if caught.boxHintShown or addon.Store.db.readonly then return nil end
    caught.boxHintShown = true
    local counts = { party = #AzeCaught.Party(), box = #AzeCaught.Boxed() }
    AzeCaught.Journal("INFORMATION", "box.intro", "the companion box was introduced: resting companions are in the box", counts)
    return counts
end

-- The companion dies: it leaves the roster and the active list; the other active companions stay.
---@param companion CompanionState
---@param cause string
local function die(companion, cause)
    local description = AzeCaught.Describe(companion)
    description.cause = cause
    AzeCaught.Journal("WARNING", "companion.death", "the companion died", description)
    local caught = AzeCaught.State()
    addon.Arena.CancelTraining(companion.uid)
    if companion.uid then
        caught.roster[companion.uid] = nil
        leaveActive(caught, companion.uid)
    end
    releaseOne(companion.npc)
    AzeCaught.lastDeath = description
end

---@param zone string
---@return boolean
local function isCriticalOrEmpty(zone) return zone == "critical" or zone == "empty" end

---@param companion CompanionState
---@param elapsedSeconds number
---@return boolean wokeUp
local function decayNeedsAndSleep(companion, elapsedSeconds, now)
    local asleepFactor = companion.asleep and AzeCaught.ASLEEP_DECAY or 1
    -- a running care boost (Care Elixir) keeps hunger, thirst and affection where they are
    local cared = now ~= nil and addon.Items.ActiveBoost("care", now) ~= nil
    for _, need in ipairs({ "hunger", "thirst", "affection" }) do
        if not cared then
            companion[need] = clamp(companion[need] - elapsedSeconds * AzeCaught.DecayPerSecond(need, companion) * asleepFactor, 0, 100)
        end
    end
    if not companion.asleep then
        companion.energy = clamp(companion.energy - elapsedSeconds * AzeCaught.DecayPerSecond("energy", companion), 0, 100)
        return false
    end
    companion.energy = clamp(companion.energy + elapsedSeconds * 100 / AzeCaught.SLEEP_DURATION, 0, 100)
    companion.asleep = companion.asleep - elapsedSeconds
    if companion.asleep > 0 then return false end
    companion.asleep = nil
    AzeCaught.Journal("INFORMATION", "companion.wake", "the companion woke up after its sleep",
        { npc = companion.npc, energy = round1(companion.energy) })
    return true
end

-- Both streaks break when a need turns critical.
---@param companion CompanionState
---@param need string
local function breakStreaks(companion, need)
    if need == "hunger" and companion.fedStreak > 0 then
        AzeCaught.Journal("INFORMATION", "streak.broken", "the fed streak was broken", { streak = companion.fedStreak })
        companion.fedStreak = 0
    end
    if companion.careStreak > 0 then
        AzeCaught.Journal("INFORMATION", "streak.broken", "the care streak was broken", { streak = companion.careStreak, need = need })
        companion.careStreak = 0
    end
end

---@param companion CompanionState
---@return boolean anyCritical
---@return boolean anyZoneChanged
local function updateZones(companion)
    local anyCritical, anyZoneChanged = false, false
    for _, need in ipairs(AzeCaught.NEEDS) do
        local zone, previousZone = AzeCaught.ZoneOf(companion, need), companion.zones[need]
        if isCriticalOrEmpty(zone) then anyCritical = true end
        if zone ~= previousZone then
            AzeCaught.Journal("INFORMATION", "need.zone", "a need changed zone",
                { need = need, from = previousZone, to = zone, value = round1(companion[need]), npc = companion.npc })
            if isCriticalOrEmpty(zone) and not isCriticalOrEmpty(previousZone) then breakStreaks(companion, need) end
            companion.zones[need] = zone
            anyZoneChanged = true
        end
    end
    return anyCritical, anyZoneChanged
end

-- Whether a worn Heart Locket keeps the heart `companion` would lose to neglect now: the first such loss of each UTC
-- day (companion.locketDay); the kept heart is booked as a ledger row with delta 0.
---@param companion CompanionState
---@param now integer|nil server time
---@return boolean
function AzeCaught.LocketKeeps(companion, now)
    if not addon.Items.TrinketActive("heartGuard") then return false end
    now = now or addon.Utility.Now()
    local day = addon.Wallet.DayOf(now)
    if companion.locketDay == day then return false end
    companion.locketDay = day
    bookHearts(companion, 0, AzeCaught.LOCKET_REASON, now)
    AzeCaught.Journal("INFORMATION", "hearts.locket", "the heart locket kept a heart", { npc = companion.npc, day = day })
    return true
end

---@param companion CompanionState
---@param elapsedSeconds number
---@param now integer|nil
local function loseHeartsToNeglect(companion, elapsedSeconds, now)
    companion.neglect = companion.neglect + elapsedSeconds
    while companion.neglect >= AzeCaught.NEGLECT_STEP do
        companion.neglect = companion.neglect - AzeCaught.NEGLECT_STEP
        if not AzeCaught.LocketKeeps(companion, now) then changeHearts(companion, -1, "neglect") end
    end
end

-- Hunger or thirst at 0 for STARVE_TIME kills the companion.
---@param companion CompanionState
---@param elapsedSeconds number
---@return boolean died
local function starveOrRecover(companion, elapsedSeconds)
    if companion.hunger > 0 and companion.thirst > 0 then
        if companion.starve > 0 then
            AzeCaught.Journal("INFORMATION", "companion.starving", "the companion stopped starving", { after = round1(companion.starve) })
            companion.starve = 0
        end
        return false
    end
    if companion.starve == 0 then
        AzeCaught.Journal("WARNING", "companion.starving", "the companion started starving",
            { hunger = round1(companion.hunger), thirst = round1(companion.thirst), dieIn = AzeCaught.STARVE_TIME })
    end
    companion.starve = companion.starve + elapsedSeconds
    if companion.starve < AzeCaught.STARVE_TIME then return false end
    die(companion, companion.hunger <= 0 and "hunger" or "thirst")
    return true
end

-- A state line every SNAPSHOT_EVERY seconds: the decay can be reconstructed from these lines.
---@param companion CompanionState
---@param elapsedSeconds number
local function writeSnapshotWhenDue(companion, elapsedSeconds)
    companion.snap = companion.snap + elapsedSeconds
    if companion.snap < AzeCaught.SNAPSHOT_EVERY then return end
    companion.snap = 0
    AzeCaught.Journal("DEBUG", "snapshot", "companion state", AzeCaught.Describe(companion))
end

---@class TickResult
---@field died boolean
---@field dead CompanionState[] the companions that died in this tick
---@field autoSlept CompanionState[] the companions the Sleeping Bed put to sleep in this tick
---@field autoCared { companion: CompanionState, item: ItemDefinition }[] care items that used themselves in this tick
---@field changed boolean a zone or the hearts changed (the UI and the published record should refresh)

-- A companion lies down: it sleeps SLEEP_DURATION. A sleeping companion cannot train: a running training stops (no
-- refund); one whose time is up is left for the tick to finish. Returns true when a training was cancelled.
---@param companion CompanionState
---@return true|nil trainingCancelled
local function startSleep(companion)
    companion.asleep = AzeCaught.SLEEP_DURATION
    if (addon.Arena.TrainingLeft(companion.uid) or 0) > 0 then
        return addon.Arena.CancelTraining(companion.uid) and true or nil
    end
    return nil
end

-- The Sleeping Bed (worn trinket "autoSleep"): an active companion whose energy is critical or empty goes to sleep,
-- free and without hearts or streaks. Once per critical stretch: a companion that slept in it (or was woken) is left
-- awake until its energy rose out of critical. Never while it trains, a duel runs (`busy`) or the data is read-only
-- (tried again next tick). Returns true when it put the companion to sleep.
---@param companion CompanionState
---@param busy? boolean a companion duel runs
---@return boolean
function AzeCaught.AutoSleep(companion, busy)
    if not isCriticalOrEmpty(companion.zones.energy) then
        companion.bedDone = nil
        return false
    end
    if companion.bedDone then return false end
    if companion.asleep then
        companion.bedDone = true
        return false
    end
    if not addon.Items.TrinketActive("autoSleep") or addon.Store.db.readonly then return false end
    if (addon.Arena.TrainingLeft(companion.uid) or 0) > 0 then return false end
    if busy then return false end
    startSleep(companion)
    companion.bedDone = true
    AzeCaught.Journal("INFORMATION", "care.autosleep", "the Sleeping Bed put a companion to sleep",
        { npc = companion.npc, uid = tostring(companion.uid), energy = round1(companion.energy) })
    return true
end

-- One active companion lives `elapsedSeconds`: needs, owned care items used on their own, sleep, hearts, starving.
-- Returns changed, died, autoSlept, the care items used.
---@param companion CompanionState
---@param elapsedSeconds number
---@param now integer|nil
---@param busy? boolean a companion duel runs
---@return boolean changed
---@return boolean died
---@return boolean autoSlept
---@return ItemDefinition[] autoCared
local function live(companion, elapsedSeconds, now, busy)
    local changed = false
    addon.Wounds.Settle(companion, AzeCaught.State().activeSeconds)   -- the recovery of this tick, by the needs before it
    local heartsBefore = companion.hearts
    if decayNeedsAndSleep(companion, elapsedSeconds, now) then changed = true end
    local autoCared = addon.Items.AutoCare(companion, now)
    if #autoCared > 0 then changed = true end
    local anyCritical, anyZoneChanged = updateZones(companion)
    if anyZoneChanged then changed = true end
    if anyCritical then loseHeartsToNeglect(companion, elapsedSeconds, now) end
    if starveOrRecover(companion, elapsedSeconds) then return true, true, false, autoCared end
    local autoSlept = AzeCaught.AutoSleep(companion, busy)
    if autoSlept then changed = true end
    writeSnapshotWhenDue(companion, elapsedSeconds)
    if companion.hearts ~= heartsBefore then changed = true end
    return changed, false, autoSlept, autoCared
end

-- Advances active time by `elapsedSeconds`, clamped to MAXIMUM_TICK. Every active companion lives the same time.
---@param elapsedSeconds number
---@param now? integer server time (for the weekly peak)
---@param busy? boolean a companion duel runs (the Sleeping Bed waits)
---@return TickResult
function AzeCaught.Tick(elapsedSeconds, now, busy)
    local caught = AzeCaught.State()
    local result = { died = false, dead = {}, changed = false, autoSlept = {}, autoCared = {} }
    elapsedSeconds = tonumber(elapsedSeconds) or 0
    if elapsedSeconds ~= elapsedSeconds or elapsedSeconds <= 0 then return result end
    if elapsedSeconds > AzeCaught.MAXIMUM_TICK then
        AzeCaught.Journal("DEBUG", "tick.clamped", "a long tick was clamped", { dt = round1(elapsedSeconds), used = AzeCaught.MAXIMUM_TICK })
        elapsedSeconds = AzeCaught.MAXIMUM_TICK
    end
    caught.activeSeconds = caught.activeSeconds + elapsedSeconds
    local living = AzeCaught.ActiveList()
    if #living == 0 then return result end
    for _, companion in ipairs(living) do
        local changed, died, autoSlept, autoCared = live(companion, elapsedSeconds, now, busy)
        for _, item in ipairs(autoCared) do result.autoCared[#result.autoCared + 1] = { companion = companion, item = item } end
        if changed then result.changed = true end
        if autoSlept then result.autoSlept[#result.autoSlept + 1] = companion end
        if died then result.died, result.dead[#result.dead + 1] = true, companion end
    end
    if now and AzeCaught.Strongest() then AzeCaught.NotePeak(nil, now) end
    return result
end

---@alias CareAction "feed"|"water"|"pet"|"sleep"|"wake"
---@alias CareRefusal "none"|"asleep"|"awake"|"full"|"funds"|"readonly"|"action"

AzeCaught.CARE = {
    feed = { need = "hunger", price = "FOOD_PRICE", ledger = "food" },
    water = { need = "thirst", price = "WATER_PRICE", ledger = "water" },
    pet = { need = "affection" },
    sleep = { need = "energy" },
    wake = {},
}

---@class CareResult
---@field action CareAction
---@field hearts integer change
---@field cost integer copper spent
---@field balance? integer after a paid action
---@field trainingCancelled? true sleeping stopped a running training

-- The companion a care action or care item is for: active companion `uid`, or the shown one when `uid` is nil.
---@param uid string|nil
---@return CompanionState|nil
function AzeCaught.CareTarget(uid)
    if uid == nil then return AzeCaught.Shown() end
    return AzeCaught.IsActive(uid) and AzeCaught.Companion(uid) or nil
end

-- Whether a care action can be done now, without doing it (the panel greys out the buttons with it).
-- Returns true, or false and the refusal Care would give.
---@param action any
---@param myName string|nil
---@param uid? string the active companion it is for (default: the shown one)
---@return boolean usable
---@return CareRefusal|nil
function AzeCaught.CareAvailability(action, myName, uid)
    local companion = AzeCaught.CareTarget(uid)
    local care = AzeCaught.CARE[action]
    if not care then return false, "action" end
    if not companion then return false, "none" end
    if addon.Store.db.readonly then return false, "readonly" end
    if action == "wake" then return companion.asleep ~= nil, not companion.asleep and "awake" or nil end
    if companion.asleep then return false, "asleep" end
    local need = care.need
    if not AzeCaught.ProfileOf(companion).intervals[need] then return false, "full" end   -- never needed (e.g. undead and water)
    if companion[need] >= AzeCaught.FULL_LEVEL then return false, "full" end
    if care.price and AzeCaught[care.price] > addon.Wallet.Balance(myName) then return false, "funds" end
    return true, nil
end

-- One care action. Returns the result, or nil and the refusal.
---@param action any
---@param myName string|nil
---@param now integer server time
---@param uid? string the active companion it is for (default: the shown one)
---@return CareResult|nil
---@return CareRefusal|nil
function AzeCaught.Care(action, myName, now, uid)
    local companion = AzeCaught.CareTarget(uid)
    local function refuse(reason)
        AzeCaught.Journal("DEBUG", "care.refused", "a care action was refused",
            { action = tostring(action), reason = reason, npc = companion and companion.npc or nil })
        return nil, reason
    end
    local usable, unusable = AzeCaught.CareAvailability(action, myName, uid)
    if not usable then return refuse(unusable) end
    local care = AzeCaught.CARE[action]
    if action == "wake" then
        AzeCaught.Journal("INFORMATION", "care.wake", "the companion was woken up",
            { npc = companion.npc, sleptLeft = round1(companion.asleep), energy = round1(companion.energy) })
        companion.asleep = nil
        return { action = action, hearts = 0, cost = 0 }
    end
    local need = care.need
    local before = companion[need]
    local profile = AzeCaught.ProfileOf(companion)
    local cost, balance = 0, nil
    if care.price then
        cost = AzeCaught[care.price]
        local refusal
        balance, refusal = addon.Wallet.Spend(myName, cost, care.ledger, now, companion.n)
        if not balance then return refuse(refusal) end
    end
    -- hearts: needy +1, ok but due soon +2, critical/empty or well fed 0
    local zone = AzeCaught.Zone(before, profile.ok, profile.critical)
    local hearts = 0
    if zone == "needy" then hearts = 1
    elseif zone == "ok" and before <= profile.ok + (AzeCaught.DUE_LEVEL - AzeCaught.OK_LEVEL) then hearts = 2 end
    local trainingCancelled
    if action == "sleep" then
        trainingCancelled = startSleep(companion)
    else
        companion[need] = 100
    end
    local streakCounted = false
    if zone ~= "critical" and zone ~= "empty" then
        -- the care streak: at most one action per CARE_STREAK_GAP of play time
        local activeSeconds = AzeCaught.State().activeSeconds
        if companion.streakAt == nil or activeSeconds - companion.streakAt >= AzeCaught.CARE_STREAK_GAP then
            companion.careStreak = companion.careStreak + 1
            companion.streakAt = activeSeconds
            streakCounted = true
        end
        if action == "feed" then companion.fedStreak = companion.fedStreak + 1 end
    end
    AzeCaught.Journal("INFORMATION", "care." .. action, "a care action was done",
        { npc = companion.npc, need = need, before = round1(before), after = round1(companion[need]), zone = zone,
          hearts = hearts, cost = cost, balance = balance, fedStreak = companion.fedStreak, careStreak = companion.careStreak,
          streakCounted = streakCounted,
          streakIn = not streakCounted and companion.streakAt
              and round1(AzeCaught.CARE_STREAK_GAP - (AzeCaught.State().activeSeconds - companion.streakAt)) or nil })
    changeHearts(companion, hearts, action)
    companion.zones[need] = AzeCaught.ZoneOf(companion, need)
    return { action = action, hearts = hearts, cost = cost, balance = balance, trainingCancelled = trainingCancelled }
end

-- A care item: fills `needs` of the companion to full, free and without hearts or streaks. Returns the needs it
-- filled, or nil and why: "none" (no companion), "asleep", "full" (nothing to fill), "readonly".
---@param needs string[]
---@param now integer
---@param uid? string the active companion it is for (default: the shown one)
---@return { filled: string[] }|nil
---@return string|nil reason
function AzeCaught.CareItem(needs, now, uid)
    local companion = AzeCaught.CareTarget(uid)
    if not companion then return nil, "none" end
    if addon.Store.db.readonly then return nil, "readonly" end
    if companion.asleep then return nil, "asleep" end
    local intervals = AzeCaught.ProfileOf(companion).intervals
    local filled = {}
    for _, need in ipairs(needs or {}) do
        if intervals[need] and companion[need] < AzeCaught.FULL_LEVEL then filled[#filled + 1] = need end
    end
    if #filled == 0 then return nil, "full" end
    for _, need in ipairs(filled) do
        companion[need] = 100
        companion.zones[need] = AzeCaught.ZoneOf(companion, need)
    end
    AzeCaught.Journal("INFORMATION", "care.item", "a care item was used", { npc = companion.npc, needs = table.concat(filled, ","), at = now })
    return { filled = filled }
end

------------------------------------------------------------------ guild record section and sanitizing

-- The `caught` section of my game record: my strongest active companion (or none) and my weekly peaks.
---@return table section
function AzeCaught.BuildSection()
    local caught = AzeCaught.State()
    -- rc: how many companions I have (others see whether I can field an arena team)
    local section = { weeks = {}, rc = addon.Utility.Count(caught.roster or {}) }
    for periodKey, peak in pairs(caught.peaks) do section.weeks[periodKey] = math.floor(peak) end
    local companion = AzeCaught.Strongest()
    if companion then
        section.c = { npc = companion.npc, n = companion.n, lvl = companion.lvl, cls = companion.cls, disp = companion.disp,
            h = companion.hearts, hu = math.floor(companion.hunger + 0.5), th = math.floor(companion.thirst + 0.5),
            af = math.floor(companion.affection + 0.5), en = math.floor(companion.energy + 0.5), sl = companion.asleep and true or nil,
            fs = companion.fedStreak, nk = companion.info and companion.info.nick or nil }
    end
    return section
end

-- A clean copy of a peer's (or my stored) `caught` section, or nil (the record keeps everything else).
---@param section any
---@param horizon number
---@return table|nil
function AzeCaught.SanitizeSection(section, horizon)
    local Utility = addon.Utility
    local SafeInteger = Utility.SafeInteger
    if type(section) ~= "table" or type(section.weeks) ~= "table" then return nil end
    local clean = { weeks = {} }
    local latestKey = horizon ~= math.huge and addon.Games.PeriodKey(horizon) or nil
    local weekCount = 0
    for periodKey, peak in pairs(section.weeks) do
        weekCount = weekCount + 1
        if weekCount > AzeCaught.MAXIMUM_WEEKS or not addon.Games.IsPeriodKey(periodKey) then return nil end
        if latestKey and periodKey > latestKey then return nil end
        if not SafeInteger(peak, -AzeCaught.MAXIMUM_HEARTS, AzeCaught.MAXIMUM_HEARTS + AzeCaught.MAXIMUM_LEVEL + 25) then return nil end
        clean.weeks[periodKey] = peak
    end
    local companion = section.c
    if companion ~= nil then
        if type(companion) ~= "table" then return nil end
        local name = Utility.CleanString(companion.n, AzeCaught.MAXIMUM_NAME_BYTES)
        local values = { npc = SafeInteger(companion.npc, 1, AzeCaught.MAXIMUM_ID), lvl = SafeInteger(companion.lvl, 1, AzeCaught.MAXIMUM_LEVEL),
            disp = SafeInteger(companion.disp, 0, AzeCaught.MAXIMUM_ID), h = SafeInteger(companion.h, -AzeCaught.MAXIMUM_HEARTS, AzeCaught.MAXIMUM_HEARTS),
            hu = SafeInteger(companion.hu, 0, 100), th = SafeInteger(companion.th, 0, 100), af = SafeInteger(companion.af, 0, 100),
            en = SafeInteger(companion.en, 0, 100), fs = SafeInteger(companion.fs or 0, 0, AzeCaught.MAXIMUM_HEARTS) }
        for _, field in ipairs({ "npc", "lvl", "disp", "h", "hu", "th", "af", "en", "fs" }) do
            if values[field] == nil then return nil end   -- (pairs would skip the nil a failed check leaves)
        end
        if not name or not AzeCaught.RARITY_MALUS[companion.cls] then return nil end
        if companion.sl ~= nil and companion.sl ~= true then return nil end
        values.n, values.cls, values.sl = name, companion.cls, companion.sl
        values.nk = AzeCaught.CleanNickname(companion.nk)   -- optional: a bad one is dropped alone
        clean.c = values
    end
    if section.rc ~= nil then
        clean.rc = SafeInteger(section.rc, 0, AzeCaught.ROSTER_LIMIT)
        if not clean.rc then return nil end
    end
    return clean
end

-- Writes my current companion into my game record (a new rev) so the guild sees it. Returns true when stored.
---@param myName string|nil
---@param now integer
---@return boolean
function AzeCaught.Publish(myName, now)
    if not addon.Utility.IsSafeName(myName) or addon.Store.db.readonly then return false end
    local stored = addon.Games.SetSection(myName, "caught", AzeCaught.BuildSection(), now)
    AzeCaught.Journal("DEBUG", "publish", "the companion was written into my game record", { stored = stored })
    return stored
end

------------------------------------------------------------------ weekly ranking

-- The ranking of `periodKey`: { name, peak } sorted by peak (desc), then name. My own entry comes from db.caught.peaks.
---@param records table<string, GameRecord>
---@param periodKey string
---@param myName string|nil
---@return { name: string, peak: integer }[]
function AzeCaught.WeekRanking(records, periodKey, myName)
    local ranking = {}
    for playerName, gameRecord in pairs(records or {}) do
        if playerName ~= myName then
            local section = type(gameRecord) == "table" and gameRecord.caught
            local peak = type(section) == "table" and type(section.weeks) == "table" and section.weeks[periodKey]
            if type(peak) == "number" then ranking[#ranking + 1] = { name = playerName, peak = peak } end
        end
    end
    local myPeak = myName and AzeCaught.State().peaks[periodKey]
    if type(myPeak) == "number" then ranking[#ranking + 1] = { name = myName, peak = myPeak } end
    table.sort(ranking, function(left, right)
        if left.peak ~= right.peak then return left.peak > right.peak end
        return left.name < right.name
    end)
    return ranking
end

------------------------------------------------------------------ persisted state (untrusted on load)

---@param companion any
---@param collection table
---@return CompanionState|nil
local function sanitizeCompanion(companion, collection)
    local SafeInteger = addon.Utility.SafeInteger
    if type(companion) ~= "table" then return nil end
    local npcID = SafeInteger(companion.npc, 1, AzeCaught.MAXIMUM_ID)
    local entry = npcID and collection[npcID]
    if not entry then return nil end
    -- its own look (the creature caught), else the NPC's
    local clean = { npc = npcID, n = entry.n, lvl = entry.lvl, cls = entry.cls,
        disp = SafeInteger(companion.disp, 1, AzeCaught.MAXIMUM_ID) or entry.disp,
        hearts = SafeInteger(companion.hearts, -AzeCaught.MAXIMUM_HEARTS, AzeCaught.MAXIMUM_HEARTS),
        fedStreak = SafeInteger(companion.fedStreak, 0, AzeCaught.MAXIMUM_HEARTS),
        careStreak = SafeInteger(companion.careStreak, 0, AzeCaught.MAXIMUM_HEARTS), zones = {} }
    if not (clean.hearts and clean.fedStreak and clean.careStreak) then return nil end
    for _, need in ipairs(AzeCaught.NEEDS) do
        local value = companion[need]
        if not addon.Utility.IsFinite(value) then return nil end
        clean[need] = clamp(value, 0, 100)
        clean.zones[need] = AzeCaught.ZoneOf(clean, need)
    end
    for _, field in ipairs({ "since", "starve", "neglect", "snap" }) do
        local value = companion[field]
        clean[field] = addon.Utility.IsFinite(value) and value >= 0 and value or 0
    end
    if addon.Utility.IsFinite(companion.streakAt) and companion.streakAt >= 0 then clean.streakAt = companion.streakAt end
    if addon.Utility.IsFinite(companion.restAt) and companion.restAt >= 0 then clean.restAt = companion.restAt end
    addon.Wounds.CleanInto(companion, clean)
    if companion.ar ~= nil then clean.ar = addon.Arena.CleanProgress(companion.ar) end
    -- its 4 duel moves (absent: the base moves); a move its type may not know or a repeat becomes a base move
    if companion.mv ~= nil then
        clean.mv = addon.DuelAbilities.CleanMoves(companion.mv, type(entry.st) == "table" and entry.st.type or 0)
    end
    clean.info = AzeCaught.CleanInfo(companion.info)
    if companion.asleep ~= nil then
        clean.asleep = addon.Utility.IsFinite(companion.asleep) and clamp(companion.asleep, 0, AzeCaught.SLEEP_DURATION) or nil
    end
    if companion.bedDone == true then clean.bedDone = true end
    clean.locketDay = SafeInteger(companion.locketDay, 0, 1000000) or nil
    clean.hl = AzeCaught.CleanHeartLedger(companion.hl)
    return clean
end

-- Re-validates a character's AzeCaught state when it is bound (also the wallet and the arena in it). Returns the number
-- of dropped items; the caller logs them.
---@param holder table the character's state (holder.caught)
---@param me string the character (owner of its arena entries)
---@return integer dropped
function AzeCaught.SanitizePersisted(holder, me)
    local caught = holder.caught
    if type(caught) ~= "table" then holder.caught = {} return 0 end
    local Utility = addon.Utility
    local SafeInteger = Utility.SafeInteger
    local dropped = 0
    local collection = {}
    for npcID, entry in pairs(type(caught.collection) == "table" and caught.collection or {}) do
        local id = SafeInteger(npcID, 1, AzeCaught.MAXIMUM_ID)
        if id and type(entry) == "table" and Utility.CleanString(entry.n, AzeCaught.MAXIMUM_NAME_BYTES)
            and SafeInteger(entry.lvl, 1, AzeCaught.MAXIMUM_LEVEL) and AzeCaught.RARITY_MALUS[entry.cls]
            and SafeInteger(entry.disp, 0, AzeCaught.MAXIMUM_ID) and SafeInteger(entry.seen, 0)
            and SafeInteger(entry.caught, 0, AzeCaught.MAXIMUM_ID) and Utility.Count(collection) < AzeCaught.MAXIMUM_COLLECTION then
            collection[id] = { n = entry.n, lvl = entry.lvl, cls = entry.cls, disp = entry.disp, seen = entry.seen, caught = entry.caught,
                st = AzeCaught.CleanStats(entry.st),
                -- the history, optional: a bad value is dropped alone, the entry stays
                cnt = SafeInteger(entry.cnt, 1, AzeCaught.MAXIMUM_ID), last = SafeInteger(entry.last, 0),
                kills = SafeInteger(entry.kills, 0, AzeCaught.MAXIMUM_ID), thr = SafeInteger(entry.thr, 0, AzeCaught.MAXIMUM_ID),
                got = SafeInteger(entry.got, 0, AzeCaught.MAXIMUM_ID), sx = AzeCaught.CleanLooks(entry.sx) }
        else
            dropped = dropped + 1
        end
    end
    caught.collection = collection
    if not (Utility.IsFinite(caught.activeSeconds) and caught.activeSeconds >= 0) then caught.activeSeconds = 0 end
    -- the roster; saved data from before it (no roster) is moved: the active companion keeps its state, every other
    -- catch becomes a fresh companion, and the arena progress per NPC goes to one companion of that NPC
    local moving = caught.moveRoster == true or caught.roster == nil
    caught.moveRoster = nil
    local roster = {}
    for uid, raw in pairs(type(caught.roster) == "table" and caught.roster or {}) do
        local companion = uidNumber(uid) ~= math.huge and sanitizeCompanion(raw, collection)
        if companion and Utility.Count(roster) < AzeCaught.ROSTER_LIMIT then
            companion.uid = uid
            roster[uid] = companion
        else
            dropped = dropped + 1
        end
    end
    caught.roster = roster
    caught.nextID = SafeInteger(caught.nextID, 0) or 0
    if moving then
        local companion = caught.active ~= nil and sanitizeCompanion(caught.active, collection) or nil
        if caught.active ~= nil and (not companion or (collection[companion.npc].caught or 0) < 1) then
            dropped = dropped + 1
            companion = nil
        end
        caught.active, caught.activeIDs, caught.shownID = companion, nil, nil
    else
        caught.active = type(caught.activeID) == "string" and roster[caught.activeID] or nil
        -- an older version changed the one active companion: it leads the list
        if caught.active and type(caught.activeIDs) == "table" then
            local listed = false
            for _, uid in pairs(caught.activeIDs) do if uid == caught.activeID then listed = true end end
            if not listed then table.insert(caught.activeIDs, 1, caught.activeID); caught.shownID = caught.activeID end
        end
        caught.shownID = nil   -- every login starts with the main companion
        for _, entry in pairs(collection) do entry.caught = 0 end
        for _, companion in pairs(roster) do
            local entry = collection[companion.npc]
            entry.caught = entry.caught + 1
        end
    end
    AzeCaught.Reconcile(caught)
    local arena = caught.arena
    if moving and type(arena) == "table" and type(arena.npcs) == "table" then
        for key, raw in pairs(arena.npcs) do
            local npcID = tonumber(key)
            local target = caught.active and caught.active.npc == npcID and caught.active or nil
            if not target then
                for uid, companion in pairs(roster) do
                    if companion.npc == npcID and (not target or uidNumber(uid) < uidNumber(target.uid)) then target = companion end
                end
            end
            if target then target.ar = addon.Arena.CleanProgress(raw) end
        end
        local training = arena.training
        if type(training) == "table" and caught.active and training.npc == caught.active.npc then training.uid = caught.active.uid end
    end
    local peaks = {}
    for periodKey, peak in pairs(type(caught.peaks) == "table" and caught.peaks or {}) do
        if addon.Games.IsPeriodKey(periodKey) and SafeInteger(peak, -AzeCaught.MAXIMUM_HEARTS, AzeCaught.MAXIMUM_HEARTS * 2) then
            peaks[periodKey] = peak
        else
            dropped = dropped + 1
        end
    end
    caught.peaks = peaks
    if not (Utility.IsFinite(caught.activeSeconds) and caught.activeSeconds >= 0) then caught.activeSeconds = 0 end
    if caught.paidWeek ~= nil and not addon.Games.IsPeriodKey(caught.paidWeek) then caught.paidWeek = nil end
    if caught.restoredAt ~= nil then caught.restoredAt = SafeInteger(caught.restoredAt, 1) or 1 end
    if type(caught.journal) ~= "table" then caught.journal = {} end
    for index = #caught.journal, 1, -1 do
        if type(caught.journal[index]) ~= "string" then table.remove(caught.journal, index) end
    end
    while #caught.journal > AzeCaught.JOURNAL_ENTRIES do table.remove(caught.journal, 1) end
    caught.notify, caught.verbose, caught.icon = nil, nil, nil   -- account settings: AzeCaught.Settings
    caught.firstCatchDone = caught.firstCatchDone == true or nil
    caught.throwHintDone = caught.throwHintDone == true or nil
    if addon.Wallet.SanitizePersisted(caught) then dropped = dropped + 1 end
    if addon.Boards.SanitizePersisted(caught) then dropped = dropped + 1 end
    if addon.Challenges.SanitizePersisted(caught) then dropped = dropped + 1 end
    if addon.Arena.SanitizePersisted(caught, me) then dropped = dropped + 1 end
    if addon.Items.SanitizePersisted(caught) then dropped = dropped + 1 end
    if addon.BookShop.SanitizePersisted(caught) then dropped = dropped + 1 end
    addon.NpcDuels.SanitizePersisted(caught)
    addon.OutsideDuels.SanitizePersisted(caught)
    if addon.DungeonRun.SanitizePersisted(caught) then dropped = dropped + 1 end
    return dropped
end

------------------------------------------------------------------ restore (support)

-- A companion lost to a bug comes back from a restore code (`/gg caught restore <code>`) that support builds from a
-- saved-data backup with AzeCaught.RestoreCode. Fields, ";"-separated, the name last:
-- GGR1;npc;lvl;cls;hearts;fedStreak;careStreak;hunger;thirst;affection;energy;xp;w;l;atk;def;spd;vit;name
AzeCaught.RESTORE_PREFIX = "GGR1"
local RESTORE_NUMBERS = { "npc", "lvl", "cls", "hearts", "fedStreak", "careStreak", "hunger", "thirst", "affection", "energy",
    "xp", "w", "l", "atk", "def", "spd", "vit" }

---@param companion table a companion (needs, hearts, streaks, `npc`) with its arena progress in `ar`
---@param entry table its collection entry (n, lvl, cls)
---@return string
function AzeCaught.RestoreCode(companion, entry)
    local progress = addon.Arena.CleanProgress(companion.ar)
    local values = { npc = companion.npc, lvl = entry.lvl, cls = entry.cls, xp = progress.xp, w = progress.w, l = progress.l }
    for _, field in ipairs({ "hearts", "fedStreak", "careStreak", "hunger", "thirst", "affection", "energy" }) do
        values[field] = math.floor((tonumber(companion[field]) or 0) + 0.5)
    end
    for _, stat in ipairs(addon.Arena.STATS) do values[stat] = progress.tr[stat] end
    local parts = { AzeCaught.RESTORE_PREFIX }
    for _, field in ipairs(RESTORE_NUMBERS) do parts[#parts + 1] = tostring(values[field]) end
    parts[#parts + 1] = entry.n
    return table.concat(parts, ";")
end

---@alias RestoreRefusal "readonly"|"used"|"code"|"rosterfull"

-- Adds the companion of a restore code to the roster (also its collection entry when that is gone); it joins the party
-- when there is room, else the box.
-- Works once per character (`caught.restoredAt`).
---@param code string
---@param now integer server time
---@return CompanionState|nil
---@return RestoreRefusal|nil
function AzeCaught.Restore(code, now)
    local caught = AzeCaught.State()
    if addon.Store.db.readonly then return nil, "readonly" end
    if caught.restoredAt then return nil, "used" end
    local Utility = addon.Utility
    local parts = {}
    for part in ((code or "") .. ";"):gmatch("([^;]*);") do parts[#parts + 1] = part end
    if parts[1] ~= AzeCaught.RESTORE_PREFIX or #parts < #RESTORE_NUMBERS + 2 then return nil, "code" end
    local values = {}
    for index, field in ipairs(RESTORE_NUMBERS) do
        values[field] = field == "cls" and parts[index + 1] or tonumber(parts[index + 1])
    end
    local name = Utility.CleanString(table.concat(parts, ";", #RESTORE_NUMBERS + 2), AzeCaught.MAXIMUM_NAME_BYTES)
    local npcID = Utility.SafeInteger(values.npc, 1, AzeCaught.MAXIMUM_ID)
    if not (npcID and name and AzeCaught.RARITY_MALUS[values.cls] and Utility.SafeInteger(values.lvl, 1, AzeCaught.MAXIMUM_LEVEL)) then
        return nil, "code"
    end
    if Utility.Count(caught.roster) >= AzeCaught.ROSTER_LIMIT then return nil, "rosterfull" end
    AzeCaught.Reconcile()
    local entry = caught.collection[npcID]
    if not entry then
        entry = { n = name, lvl = values.lvl, cls = values.cls, disp = 0, seen = now, caught = 0, cnt = 1, last = now }
        caught.collection[npcID] = entry
    end
    local raw = { npc = npcID, hearts = values.hearts, fedStreak = values.fedStreak, careStreak = values.careStreak,
        hunger = values.hunger, thirst = values.thirst, affection = values.affection, energy = values.energy,
        since = caught.activeSeconds, starve = 0, neglect = 0, snap = 0,
        ar = { xp = values.xp, w = values.w, l = values.l, tr = { atk = values.atk, def = values.def, spd = values.spd, vit = values.vit } } }
    local companion = sanitizeCompanion(raw, caught.collection)
    if not companion then return nil, "code" end
    companion.uid = newUid(caught)
    companion.restAt = caught.activeSeconds
    caught.roster[companion.uid] = companion
    entry.caught = (entry.caught or 0) + 1
    entry.got = math.max(entry.got or 0, entry.caught)
    caught.restoredAt = now
    AzeCaught.Reconcile()
    local description = AzeCaught.Describe(companion)
    description.place = AzeCaught.Welcome(companion, now)
    description.code = code
    AzeCaught.Journal("INFORMATION", "companion.restore", "a companion was restored from a restore code", description)
    return companion
end

------------------------------------------------------------------ rope icon settings

-- atTarget: the icons sit at the target frame (current target only) instead of on the nameplates
AzeCaught.ICON_DEFAULTS = { shown = true, atTarget = false, x = 0, y = 2, size = 26 }
-- lowest, highest per numeric setting (pixels: offset from the top centre of the nameplate, icon size)
AzeCaught.ICON_LIMITS = { x = { -80, 80 }, y = { -40, 80 }, size = { 16, 48 } }

---@param raw any
---@return { shown: boolean, atTarget: boolean, x: number, y: number, size: number }
local function cleanIconSettings(raw)
    raw = type(raw) == "table" and raw or {}
    local clean = { shown = raw.shown ~= false, atTarget = raw.atTarget == true }
    if raw.shown ~= nil and type(raw.shown) ~= "boolean" then clean.shown = true end
    for key, limits in pairs(AzeCaught.ICON_LIMITS) do
        local value = raw[key]
        clean[key] = addon.Utility.IsFinite(value) and clamp(math.floor(value + 0.5), limits[1], limits[2]) or AzeCaught.ICON_DEFAULTS[key]
    end
    return clean
end
AzeCaught.CleanIconSettings = cleanIconSettings

-- The rope icon settings (account-wide, AzeCaught.Settings().icon), complete and in range.
---@return { shown: boolean, atTarget: boolean, x: number, y: number, size: number }
function AzeCaught.IconSettings()
    local settings = AzeCaught.Settings()
    settings.icon = cleanIconSettings(settings.icon)
    return settings.icon
end

-- Changes one icon setting ("shown", "atTarget", "x", "y", "size"); numbers are clamped. Returns false for an unknown key.
---@param key string
---@param value any
---@return boolean
function AzeCaught.SetIconSetting(key, value)
    if key ~= "shown" and key ~= "atTarget" and not AzeCaught.ICON_LIMITS[key] then return false end
    local settings = AzeCaught.IconSettings()
    local before = settings[key]
    if key == "shown" or key == "atTarget" then settings[key] = value and true or false
    else
        local limits = AzeCaught.ICON_LIMITS[key]
        settings[key] = clamp(math.floor((tonumber(value) or AzeCaught.ICON_DEFAULTS[key]) + 0.5), limits[1], limits[2])
    end
    AzeCaught.Journal("INFORMATION", "icon.setting", "an icon setting changed", { key = key, before = tostring(before), after = tostring(settings[key]) })
    return true
end

function AzeCaught.ResetIconSettings()
    AzeCaught.Settings().icon = cleanIconSettings(nil)
    AzeCaught.Journal("INFORMATION", "icon.setting", "the icon settings were reset")
end

------------------------------------------------------------------ reset (dev build)

-- Starts AzeCaught over: collection, companion, active time, weekly peaks/payout, the arena and the guaranteed first
-- catch are cleared, and so are the runtime throw tables. Kept: settings (icon, notify, verbose) and the journal (the reset line
-- marks the cut). `withWallet` also clears the ledger; casino results live in the guild's game records and stay.
---@param withWallet boolean|nil
---@return { found: integer, caught: integer, companion: boolean, wallet: boolean }
function AzeCaught.Reset(withWallet)
    local caught = AzeCaught.State()
    local summary = { found = addon.Utility.Count(caught.collection), caught = AzeCaught.CaughtCount(),
        companion = caught.active ~= nil, wallet = withWallet == true }
    caught.collection, caught.active, caught.activeSeconds, caught.peaks = {}, nil, 0, {}
    caught.roster, caught.activeID, caught.nextID = {}, nil, nil
    caught.activeIDs, caught.shownID = {}, nil
    caught.arena = nil   -- the arena progress, fights and bets
    caught.paidWeek, caught.firstCatchDone, caught.throwHintDone = nil, nil, nil
    if withWallet then
        caught.ledger, caught.items, caught.boosts, caught.equipped, caught.trinket, caught.arenaBuffs = nil, nil, nil, nil, nil, nil
        caught.bookShop = nil
        caught.npcDuels, caught.trophies = nil, nil
        caught.outsideDuels, caught.outsidePaid = nil, nil
    end
    AzeCaught.throws, AzeCaught.rolled, AzeCaught.thrown, AzeCaught.again = {}, {}, {}, {}
    AzeCaught.counted, AzeCaught.countedCount, AzeCaught.killed, AzeCaught.killedCount = {}, 0, {}, 0
    AzeCaught.lastThrowAt, AzeCaught.forceNextCatch = nil, false
    AzeCaught.Journal("INFORMATION", "dev.reset", "AzeCaught was reset", summary)
    return summary
end

------------------------------------------------------------------ export (manual debugging)

-- The whole local state as one line: "AZE1 key=value ..." (pasted into a bug report).
---@param myName string|nil
---@return string
function AzeCaught.Export(myName)
    local caught = AzeCaught.State()
    local breakdown = addon.Wallet.Breakdown(myName)
    local parts = { "AZE1", "v=" .. tostring(addon.VERSION), "active=" .. round1(caught.activeSeconds),
        "found=" .. addon.Utility.Count(caught.collection), "balance=" .. breakdown.balance, "casino=" .. breakdown.casino,
        "earned=" .. breakdown.earned, "spent=" .. breakdown.spent, "pending=" .. breakdown.pending,
        "paidWeek=" .. tostring(caught.paidWeek) }
    local caughtCount = 0
    for _, entry in pairs(caught.collection) do if entry.caught > 0 then caughtCount = caughtCount + 1 end end
    parts[#parts + 1] = "caught=" .. caughtCount
    for _, periodKey in ipairs(addon.Utility.SortedKeys(caught.peaks)) do parts[#parts + 1] = "peak" .. periodKey .. "=" .. caught.peaks[periodKey] end
    parts[#parts + 1] = "actives=" .. #caught.activeIDs
    local companion = AzeCaught.Shown()
    if companion then
        local description = AzeCaught.Describe(companion)
        for _, key in ipairs(addon.Utility.SortedKeys(description)) do
            parts[#parts + 1] = "c." .. key .. "=" .. tostring(description[key])
        end
    else
        parts[#parts + 1] = "c=none"
    end
    return table.concat(parts, " ")
end
