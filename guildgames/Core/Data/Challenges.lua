local addonName, addon = ...

-- Challenges: every ISO week the guild gets WEEKLY_COUNT weekly tasks and one timed active challenge, picked in series
-- from two pools. Goal tasks pay when they reach their target and keep counting; best-of tasks, the active run and the
-- goal tasks past their target are ranked when the week ended.
-- Only solo play counts (no party, raid, instance or follower group). Pure Lua: clock, positions and the group state
-- come in as parameters; Core/Game/ChallengeTracker.lua reads the client and forwards.
--
-- Pools are append-only: a new entry goes at the end, an old one is retired with `retired = true` (skipped by the
-- rotation), never reordered or deleted, so every client on any version picks the same set for a week. A client freezes
-- the week's set the first time it sees the week (State().weeks), so an update mid-week does not change its tasks.
-- A WEEKLY or ACTIVE entry may carry a start time `from` (a Monday 00:00 UTC): it is in the rotation only for weeks that
-- start at or after it, so the weeks before keep their sets. An entry merged before its release Monday carries
-- UNSCHEDULED and changes no week until it gets a real date.
-- Special tasks (SPECIAL) are outside the rotation: each joins the current week's tasks from its start time on.
---@class ChallengesModule
local Challenges = {}
addon.Challenges = Challenges

local Text = addon.Text
local SECONDS_PER_DAY = 86400
local COIN = 10000   -- Games.COIN

Challenges.WEEKLY_COUNT = 4          -- weekly tasks per week
Challenges.START_WEEK = "2026-W50"   -- the rotation's first week (position 0)
Challenges.START_DAYS = 20794        -- its Monday, days since 1970-01-01
Challenges.MAXIMUM_WEEKS = 3         -- weeks kept (current and two before, like Boards.MAXIMUM_WEEKS)
Challenges.MAXIMUM_TASKS = 16        -- task ids per week in a record section
Challenges.MAXIMUM_TALKED = 500      -- distinct NPCs remembered per week (talked to, and each emote set)
Challenges.MAXIMUM_ZONES = 200       -- maps with yards on foot remembered per week
Challenges.ZONE_YARDS = 100          -- yards on foot in one map for it to count as a zone walked in
Challenges.MAXIMUM_MAP_ID = 100000   -- highest valid uiMapID in the saved zone yards
Challenges.CHAIN_WINDOW = 1.0        -- seconds between two kills of one chain (multikill)
Challenges.FOOT_SAMPLE = 0.5         -- seconds between two position samples
Challenges.FOOT_JUMP_CAP = 15        -- yards per sample; more is a teleport, portal or knockback and is dropped
Challenges.FOOT_STILL = 0.1          -- yards per sample below which the player stands still
Challenges.STRETCH_IDLE = 3          -- seconds standing still that end a stretch on foot
Challenges.COUNTDOWN = 3             -- seconds of "3, 2, 1" before an active run starts
Challenges.PUBLISH_GAP = 30          -- seconds between two record writes while progress changes
Challenges.HOP_YARDS = 3             -- yards on foot after the last counted jump before the next jump counts
Challenges.FISH_GAP = 3             -- seconds after a counted fishing catch in which another loot window does not count
Challenges.UNSCHEDULED = 4102704000  -- 2100-01-04 00:00 UTC, a Monday: the start of a pool entry with no release date yet
Challenges.SECOND_START = Challenges.UNSCHEDULED   -- the one start of the second set of entries: a release puts a Monday 00:00 UTC here

---@type table<string, true> metrics a pool entry may use
Challenges.METRICS = { kills = true, multikill = true, npcTalk = true, footDistance = true, circle = true, kiss = true,
    dance = true, zones = true, swimDistance = true, duelWins = true, fish = true, streak = true, jumps = true }

-- NPC-set metrics (emotes, duel wins): each counts every NPC once a week and keeps its NPC ids in this week field (and
-- `<field>Count`).
Challenges.NPC_SETS = { kiss = "kissed", dance = "danced", duelWins = "duelled" }

-- Creature family names (lower case) per filter. UnitCreatureFamily returns the client's localized name, so each list
-- holds enUS and deDE. This client knows families only for tameable beasts: wasps, silithids and ravagers have none.
Challenges.FAMILIES = {
    bugs = { spider = true, scorpid = true, spinne = true, skorpid = true },
}

---@class ChallengeEntry
---@field id string
---@field metric "kills"|"multikill"|"npcTalk"|"footDistance"|"circle"|"kiss"|"dance"|"zones"|"swimDistance"|"duelWins"|"fish"|"streak"|"jumps"
---@field kind "goal"|"best"|"run"
---@field target? integer goal tasks: the count that pays `reward` and the threshold to be ranked
---@field maximum integer highest valid value
---@field reward? integer base units, goal tasks, paid when the target is reached
---@field book? "common"|"rare"|"epic" goal tasks: a spellbook of this rarity is paid with `reward` (Challenges.BookFor)
---@field items? { id: string, count: integer } goal tasks: items paid with `reward` (Items.Give; `reward` may then be 0)
---@field from? integer special tasks: server time from which the task joins the current week; weekly and active
--- entries: the first week (its Monday 00:00 UTC) the entry is in the rotation
---@field rewards integer[] base units for places 1-3 after the week (goal tasks: among those at the target)
---@field duration? integer seconds, runs
---@field filter? { family?: string, types?: integer[], classes?: table<string, true>, levelAbove?: integer, level?: integer, lowHealth?: number }
---@field stretch? true footDistance: the longest stretch instead of the total
---@field name string display text
---@field description string display text
---@field retired? true skipped by the rotation

local BEST_REWARDS = { 90 * COIN, 60 * COIN, 40 * COIN }
local RUN_REWARDS = { 225 * COIN, 150 * COIN, 90 * COIN }
local KILLS_MAXIMUM, TALK_MAXIMUM, FOOT_MAXIMUM, FISH_MAXIMUM = 10000, 500, 1000000, 2000
local ELITES = { elite = true, rareelite = true, rare = true }
local RARES = { rare = true, rareelite = true }

---@type ChallengeEntry[] weekly pool, in rotation order (append only)
Challenges.WEEKLY = {
    { id = "bugs20", metric = "kills", kind = "goal", target = 20, maximum = KILLS_MAXIMUM, reward = 40 * COIN, book = "common",
        rewards = BEST_REWARDS, filter = { family = "bugs" },
        name = Text["Kill 20 spiders or scorpids"], description = Text["Spiders and scorpids that fought you."] },
    { id = "beasts50", metric = "kills", kind = "goal", target = 50, maximum = KILLS_MAXIMUM, reward = 50 * COIN,
        rewards = BEST_REWARDS, filter = { types = { 1 } },
        name = Text["Kill 50 beasts"], description = Text["Beasts that fought you."] },
    { id = "multikill", metric = "multikill", kind = "best", maximum = 1000, rewards = BEST_REWARDS,
        name = Text["Highest multikill"], description = Text["Kills less than a second apart in a row."] },
    { id = "talk15", metric = "npcTalk", kind = "goal", target = 15, maximum = TALK_MAXIMUM, reward = 30 * COIN,
        rewards = BEST_REWARDS,
        name = Text["Talk to 15 NPCs"], description = Text["Different NPCs you opened a dialog with."] },
    { id = "elites10", metric = "kills", kind = "goal", target = 10, maximum = KILLS_MAXIMUM, reward = 60 * COIN, book = "rare",
        rewards = BEST_REWARDS, filter = { classes = ELITES },
        name = Text["Kill 10 elites or rares"], description = Text["Elite and rare enemies that fought you."] },
    { id = "walk2000", metric = "footDistance", kind = "goal", target = 2000, maximum = FOOT_MAXIMUM, reward = 30 * COIN, book = "common",
        rewards = BEST_REWARDS,
        name = Text["Walk 2000 yards on foot"], description = Text["On foot outdoors: not mounted, flying, swimming or on a taxi."] },
    { id = "longwalk", metric = "footDistance", kind = "best", stretch = true, maximum = 1000000, rewards = BEST_REWARDS,
        name = Text["Longest walk on foot"], description = Text["Yards on foot without stopping for 3 seconds."] },
    { id = "kills100", metric = "kills", kind = "goal", target = 100, maximum = KILLS_MAXIMUM, reward = 60 * COIN, book = "rare",
        rewards = BEST_REWARDS,
        name = Text["Kill 100 enemies"], description = Text["Enemies that fought you."] },
    { id = "undead30", metric = "kills", kind = "goal", target = 30, maximum = KILLS_MAXIMUM, reward = 40 * COIN,
        rewards = BEST_REWARDS, filter = { types = { 6 } },
        name = Text["Kill 30 undead"], description = Text["Undead that fought you."] },
    { id = "humans40", metric = "kills", kind = "goal", target = 40, maximum = KILLS_MAXIMUM, reward = 40 * COIN, book = "common",
        rewards = BEST_REWARDS, filter = { types = { 7 } },
        name = Text["Kill 40 humanoids"], description = Text["Humanoids that fought you."] },
    { id = "rares3", metric = "kills", kind = "goal", target = 3, maximum = KILLS_MAXIMUM, reward = 60 * COIN, book = "epic",
        rewards = BEST_REWARDS, filter = { classes = RARES },
        name = Text["Kill 3 rares"], description = Text["Rare enemies that fought you."] },
    { id = "walk5000", metric = "footDistance", kind = "goal", target = 5000, maximum = FOOT_MAXIMUM, reward = 50 * COIN,
        rewards = BEST_REWARDS,
        name = Text["Walk 5000 yards on foot"], description = Text["On foot outdoors: not mounted, flying, swimming or on a taxi."] },
    { id = "circle", metric = "circle", kind = "best", maximum = addon.Circle.MAXIMUM, rewards = BEST_REWARDS,
        name = Text["Perfect circle"], description = Text["Mark a spot, walk out and walk a circle around it on foot: the roundest wins."] },
    { id = "dance10", metric = "dance", kind = "goal", target = 10, maximum = TALK_MAXIMUM, reward = 30 * COIN, book = "common",
        rewards = BEST_REWARDS, from = Challenges.SECOND_START,
        name = Text["Dance with 10 NPCs"], description = Text["Target a different NPC and type /dance."] },
    { id = "biggame15", metric = "kills", kind = "goal", target = 15, maximum = KILLS_MAXIMUM, reward = 50 * COIN,
        rewards = BEST_REWARDS, filter = { types = { 2, 4, 5 } }, from = Challenges.SECOND_START,
        name = Text["Big game: kill 15"], description = Text["Dragonkin, giants and elementals that fought you."] },
    { id = "upkill5", metric = "kills", kind = "goal", target = 5, maximum = KILLS_MAXIMUM, reward = 60 * COIN, book = "epic",
        rewards = BEST_REWARDS, filter = { levelAbove = 3 }, from = Challenges.SECOND_START,
        name = Text["Giant slayer: 5 kills"], description = Text["Enemies at least 3 levels above you that fought you. A skull (??) counts."] },
    { id = "zones6", metric = "zones", kind = "goal", target = 6, maximum = Challenges.MAXIMUM_ZONES, reward = 40 * COIN, book = "rare",
        rewards = BEST_REWARDS, from = Challenges.SECOND_START,
        name = Text["Tourist: walk in 6 zones"], description = Text["Walk 100 yards on foot in each zone. Flying and taxis do not count."] },
    { id = "swim500", metric = "swimDistance", kind = "goal", target = 500, maximum = FOOT_MAXIMUM, reward = 30 * COIN,
        rewards = BEST_REWARDS, from = Challenges.SECOND_START,
        name = Text["Swim 500 yards"], description = Text["Yards swimming: not mounted, not dead."] },
    { id = "duels10", metric = "duelWins", kind = "goal", target = 10, maximum = TALK_MAXIMUM, reward = 40 * COIN, book = "common",
        rewards = BEST_REWARDS, from = Challenges.SECOND_START,
        name = Text["Beat 10 NPCs in duels"], description = Text["Win a companion duel against a different NPC."] },
    { id = "lvl1kill20", metric = "kills", kind = "goal", target = 20, maximum = KILLS_MAXIMUM, reward = 30 * COIN,
        rewards = BEST_REWARDS, filter = { level = 1 }, from = Challenges.SECOND_START,
        name = Text["Kill 20 level 1 enemies"], description = Text["Back to the cradle: level 1 enemies that fought you."] },
    { id = "fish20", metric = "fish", kind = "goal", target = 20, maximum = FISH_MAXIMUM, reward = 40 * COIN,
        rewards = BEST_REWARDS, from = Challenges.SECOND_START,
        name = Text["Catch 20 fish"], description = Text["Each fishing catch you loot."] },
    { id = "closecall5", metric = "kills", kind = "goal", target = 5, maximum = KILLS_MAXIMUM, reward = 50 * COIN, book = "rare",
        rewards = BEST_REWARDS, filter = { lowHealth = 25 }, from = Challenges.SECOND_START,
        name = Text["Close call: 5 kills"], description = Text["Kill an enemy that fought you while your health is below 25%."] },
    { id = "untouch", metric = "streak", kind = "best", maximum = KILLS_MAXIMUM, rewards = BEST_REWARDS, from = Challenges.SECOND_START,
        name = Text["Longest kill streak"], description = Text["Kills in a row without dying. Joining a group ends the streak."] },
}

---@type ChallengeEntry[] active pool, in rotation order (append only)
Challenges.ACTIVE = {
    { id = "rush_kills", metric = "kills", kind = "run", duration = 300, maximum = 10000, rewards = RUN_REWARDS,
        name = Text["Kill rush"], description = Text["Kill as many enemies as you can in 5 minutes."] },
    { id = "rush_talk", metric = "npcTalk", kind = "run", duration = 300, maximum = 500, rewards = RUN_REWARDS,
        name = Text["Chatterbox"], description = Text["Talk to as many different NPCs as you can in 5 minutes."] },
    { id = "rush_walk", metric = "footDistance", kind = "run", duration = 300, maximum = 100000, rewards = RUN_REWARDS,
        name = Text["Footrace"], description = Text["Walk as far as you can on foot in 5 minutes."] },
    { id = "rush_multi", metric = "multikill", kind = "run", duration = 300, maximum = 1000, rewards = RUN_REWARDS,
        name = Text["Multikill rush"], description = Text["Your highest multikill in 5 minutes: kills less than a second apart in a row."] },
    { id = "rush_hop", metric = "jumps", kind = "run", duration = 300, maximum = 1000, rewards = RUN_REWARDS, from = Challenges.SECOND_START,
        name = Text["Bunny hop"], description = Text["Jump as often as you can in 5 minutes, moving at least 3 yards between jumps."] },
}

-- 2026-12-16 00:00 UTC
local KISS_FROM = 1797379200

---@type ChallengeEntry[] special weekly tasks, outside the rotation: from `from` on, each joins every week it is not in
-- yet (also a week already frozen), until it is retired (append only)
Challenges.SPECIAL = {
    { id = "kiss15", metric = "kiss", kind = "goal", target = 15, maximum = TALK_MAXIMUM, reward = 0, from = KISS_FROM,
        items = { id = "heartMedallion", count = 25 }, rewards = BEST_REWARDS,
        name = Text["Kiss 15 NPCs"], description = Text["Target a different NPC and type /kiss. Pays 25 Heart Medallions."] },
}

---@type table<string, ChallengeEntry>
Challenges.BY_ID = {}
for _, pool in ipairs({ Challenges.WEEKLY, Challenges.ACTIVE, Challenges.SPECIAL }) do
    for _, entry in ipairs(pool) do Challenges.BY_ID[entry.id] = entry end
end

------------------------------------------------------------------ rotation

-- Days since 1970-01-01 of a calendar date (proleptic Gregorian).
---@param year integer
---@param month integer
---@param day integer
---@return integer
local function daysFromCivil(year, month, day)
    if month <= 2 then year = year - 1 end
    local era = math.floor(year / 400)
    local yearOfEra = year - era * 400
    local dayOfYear = math.floor((153 * ((month + 9) % 12) + 2) / 5) + day - 1
    local dayOfEra = yearOfEra * 365 + math.floor(yearOfEra / 4) - math.floor(yearOfEra / 100) + dayOfYear
    return era * 146097 + dayOfEra - 719468
end

-- Weeks from START_WEEK to `weekKey` (negative before it), or nil for a key that is no ISO week.
---@param weekKey any
---@return integer|nil
function Challenges.WeekIndex(weekKey)
    if not addon.Games.IsPeriodKey(weekKey) then return nil end
    local year, week = weekKey:match("^(%d+)%-W(%d+)$")
    local januaryFourth = daysFromCivil(tonumber(year), 1, 4)
    local monday = januaryFourth - (januaryFourth + 3) % 7 + 7 * (tonumber(week) - 1)
    if addon.Games.PeriodKey(monday * SECONDS_PER_DAY) ~= weekKey then return nil end
    return (monday - Challenges.START_DAYS) / 7
end

-- The entries of `pool` in the rotation of the week that starts at `weekStart` (server time).
---@param pool ChallengeEntry[]
---@param weekStart integer
---@return ChallengeEntry[]
local function live(pool, weekStart)
    local entries = {}
    for _, entry in ipairs(pool) do
        if not entry.retired and (entry.from == nil or entry.from <= weekStart) then entries[#entries + 1] = entry end
    end
    return entries
end

-- The week's set from the pools (pure: the same for every client on the same pools), or nil for a bad key.
---@param weekKey string
---@return { tasks: string[], active: string }|nil
function Challenges.WeekSet(weekKey)
    local index = Challenges.WeekIndex(weekKey)
    if not index then return nil end
    local weekStart = (Challenges.START_DAYS + 7 * index) * SECONDS_PER_DAY
    local weekly, active = live(Challenges.WEEKLY, weekStart), live(Challenges.ACTIVE, weekStart)
    if #weekly == 0 or #active == 0 then return nil end
    local tasks = {}
    local start = (index * Challenges.WEEKLY_COUNT) % #weekly
    for offset = 0, math.min(Challenges.WEEKLY_COUNT, #weekly) - 1 do
        tasks[#tasks + 1] = weekly[(start + offset) % #weekly + 1].id
    end
    return { tasks = tasks, active = active[index % #active + 1].id }
end

------------------------------------------------------------------ local state

---@class ChallengeWeek
---@field tasks string[] the frozen weekly task ids
---@field active string the frozen active challenge id
---@field progress table<string, integer> goal count or best-of value per task id
---@field done table<string, true> completed goal tasks
---@field talked table<integer, true> NPC ids talked to this week
---@field talkedCount integer
---@field kissed table<integer, true> NPC ids kissed this week
---@field kissedCount integer
---@field danced table<integer, true> NPC ids danced with this week
---@field dancedCount integer
---@field duelled table<integer, true> NPC ids beaten in a companion duel this week
---@field duelledCount integer
---@field zoneYards table<integer, number> yards on foot per uiMapID this week (capped at ZONE_YARDS)
---@field run? ChallengeRun my active run of this week (one per week)

---@class ChallengeRun
---@field id string active challenge id
---@field week string the week the run started in (it is ranked there)
---@field startedAt integer server time
---@field endsAt integer server time
---@field score integer
---@field state "running"|"done"
---@field talked table<integer, true>
---@field talkedCount integer

---@class ChallengesState
---@field weeks table<string, ChallengeWeek>
---@field paid table<string, integer> "<id>:<weekKey>" (a goal's podium "<id>+:<weekKey>") -> server day it was paid

---@return ChallengesState
function Challenges.State()
    local caught = addon.AzeCaught.State()
    if type(caught.challenges) ~= "table" then caught.challenges = {} end
    local state = caught.challenges
    if type(state.weeks) ~= "table" then state.weeks = {} end
    if type(state.paid) ~= "table" then state.paid = {} end
    return state
end

-- Keeps the weeks from two before `currentKey` on, at most MAXIMUM_WEEKS of them, newest first (in place). By age, not
-- only by count: an older week is gone from the members' records too, and its paid marks expire after PAID_DAYS, so a
-- kept old week could be ranked alone and paid again.
---@param weeks table<string, any>
---@param currentKey string
local function pruneWeeks(weeks, currentKey)
    local oldest = (Challenges.WeekIndex(currentKey) or 0) - (Challenges.MAXIMUM_WEEKS - 1)
    for weekKey in pairs(weeks) do
        local index = Challenges.WeekIndex(weekKey)
        if not index or index < oldest then weeks[weekKey] = nil end
    end
    local keys = addon.Utility.SortedKeys(weeks)
    for index = 1, #keys - Challenges.MAXIMUM_WEEKS do weeks[keys[index]] = nil end
end

---@return string the current week key
local function currentWeekKey() return addon.Games.PeriodKey(addon.Utility.Now()) end

-- Adds the special tasks that have started to `week` when it is the week of `now` (an ended week stays as it was).
---@param week ChallengeWeek
---@param weekKey string
---@param now integer
local function joinSpecials(week, weekKey, now)
    if weekKey ~= addon.Games.PeriodKey(now) then return end
    for _, entry in ipairs(Challenges.SPECIAL) do
        if not entry.retired and now >= entry.from and #week.tasks < Challenges.MAXIMUM_TASKS then
            local present = false
            for _, id in ipairs(week.tasks) do if id == entry.id then present = true end end
            if not present then week.tasks[#week.tasks + 1] = entry.id end
        end
    end
end

-- The week's local state, frozen from WeekSet the first time it is asked for; the special tasks that have started by
-- `now` (default: now) join it. Nil for a bad key.
---@param weekKey string
---@param now? integer server time
---@return ChallengeWeek|nil
function Challenges.Week(weekKey, now)
    local state = Challenges.State()
    now = now or addon.Utility.Now()
    local week = state.weeks[weekKey]
    if not week then
        local set = Challenges.WeekSet(weekKey)
        if not set then return nil end
        week = { tasks = set.tasks, active = set.active, progress = {}, done = {}, talked = {}, talkedCount = 0 }
        state.weeks[weekKey] = week
        pruneWeeks(state.weeks, currentWeekKey())
        week = state.weeks[weekKey]
        if not week then return nil end
    end
    for _, field in pairs(Challenges.NPC_SETS) do
        if type(week[field]) ~= "table" then week[field], week[field .. "Count"] = {}, 0 end
    end
    if type(week.zoneYards) ~= "table" then week.zoneYards = {} end
    joinSpecials(week, weekKey, now)
    return week
end

------------------------------------------------------------------ validation of the saved state

-- A clean copy of a set of NPC ids (at most MAXIMUM_TALKED) and its size.
---@param raw any
---@return table<integer, true>, integer
local function cleanTalked(raw)
    local clean, count = {}, 0
    for npcID, flag in pairs(type(raw) == "table" and raw or {}) do
        if flag == true and addon.Utility.SafeInteger(npcID, 1, addon.AzeCaught.MAXIMUM_ID) and count < Challenges.MAXIMUM_TALKED then
            clean[npcID], count = true, count + 1
        end
    end
    return clean, count
end

-- A clean copy of the yards on foot per map: integer map ids, 0 to ZONE_YARDS yards, at most MAXIMUM_ZONES maps.
---@param raw any
---@return table<integer, number>
local function cleanZoneYards(raw)
    local clean, count = {}, 0
    for mapID, yards in pairs(type(raw) == "table" and raw or {}) do
        if addon.Utility.SafeInteger(mapID, 1, Challenges.MAXIMUM_MAP_ID) and type(yards) == "number" and yards >= 0
            and yards <= Challenges.ZONE_YARDS and count < Challenges.MAXIMUM_ZONES then
            clean[mapID], count = yards, count + 1
        end
    end
    return clean
end

---@param raw any
---@param weekKey string the week holding it
---@return ChallengeRun|nil
local function cleanRun(raw, weekKey)
    if type(raw) ~= "table" then return nil end
    local SafeInteger = addon.Utility.SafeInteger
    local entry = Challenges.BY_ID[raw.id]
    if not entry or entry.kind ~= "run" or raw.week ~= weekKey then return nil end
    local startedAt, endsAt = SafeInteger(raw.startedAt, 0), SafeInteger(raw.endsAt, 0)
    if not startedAt or not endsAt or endsAt < startedAt or not SafeInteger(raw.score, 0, entry.maximum) then return nil end
    if raw.state ~= "running" and raw.state ~= "done" then return nil end
    local talked, talkedCount = cleanTalked(raw.talked)
    return { id = raw.id, week = raw.week, startedAt = startedAt, endsAt = endsAt, score = raw.score, state = raw.state,
        talked = talked, talkedCount = talkedCount }
end

---@param raw any
---@param weekKey string
---@return ChallengeWeek|nil
local function cleanWeek(raw, weekKey)
    if type(raw) ~= "table" or type(raw.tasks) ~= "table" then return nil end
    local tasks = {}
    for _, id in ipairs(raw.tasks) do
        local entry = Challenges.BY_ID[id]
        if not entry or entry.kind == "run" then return nil end
        tasks[#tasks + 1] = id
    end
    local active = Challenges.BY_ID[raw.active]
    if #tasks == 0 or #tasks > Challenges.MAXIMUM_TASKS or not active or active.kind ~= "run" then return nil end
    local week = { tasks = tasks, active = raw.active, progress = {}, done = {} }
    for id, value in pairs(type(raw.progress) == "table" and raw.progress or {}) do
        local entry = Challenges.BY_ID[id]
        if entry and entry.kind ~= "run" and addon.Utility.SafeInteger(value, 0, entry.maximum) then week.progress[id] = value end
    end
    for id, flag in pairs(type(raw.done) == "table" and raw.done or {}) do
        local entry = Challenges.BY_ID[id]
        if flag == true and entry and entry.kind == "goal" then week.done[id] = true end
    end
    week.talked, week.talkedCount = cleanTalked(raw.talked)
    for _, field in pairs(Challenges.NPC_SETS) do week[field], week[field .. "Count"] = cleanTalked(raw[field]) end
    week.zoneYards = cleanZoneYards(raw.zoneYards)
    week.streakNow = addon.Utility.SafeInteger(raw.streakNow, 0, KILLS_MAXIMUM)
    week.run = cleanRun(raw.run, weekKey)
    return week
end

-- true when two plain tables hold the same values (deep)
---@param left any
---@param right any
---@return boolean
local function same(left, right)
    if type(left) ~= "table" or type(right) ~= "table" then return left == right end
    for key, value in pairs(left) do if not same(value, right[key]) then return false end end
    for key in pairs(right) do if left[key] == nil then return false end end
    return true
end

-- Re-validates the saved state (SavedVariables are untrusted on load): a bad week, run or paid mark is dropped alone.
-- Returns true when it had to be repaired. Absent state is left absent.
---@param caught table
---@return boolean
function Challenges.SanitizePersisted(caught)
    local saved = caught.challenges
    if saved == nil then return false end
    local clean = { weeks = {}, paid = {} }
    local raw = type(saved) == "table" and saved or {}
    for weekKey, week in pairs(type(raw.weeks) == "table" and raw.weeks or {}) do
        if addon.Games.IsPeriodKey(weekKey) then clean.weeks[weekKey] = cleanWeek(week, weekKey) end
    end
    pruneWeeks(clean.weeks, currentWeekKey())
    for key, day in pairs(type(raw.paid) == "table" and raw.paid or {}) do
        local id, weekKey
        if type(key) == "string" then id, weekKey = key:match("^(%a[%w_]*)%+?:(.+)$") end
        if id and Challenges.BY_ID[id] and addon.Games.IsPeriodKey(weekKey) and addon.Utility.SafeInteger(day, 0, 10000000) then
            clean.paid[key] = day
        end
    end
    caught.challenges = clean
    return not same(saved, clean)
end

------------------------------------------------------------------ counting

-- Transient counting state per scope (a week key, or "run"): kill chain, stretch on foot, the fraction of a yard not
-- counted yet (on foot and swimming apart), the clock of the last counted fishing catch, the yards on foot since the
-- last counted jump. GetTime-based or sample-based, so it is not saved: a chain or stretch restarts after a /reload.
Challenges.session = { chains = {}, stretches = {}, carry = {}, lastFish = {}, sinceJump = {} }

-- true when a kill with `details` ({ type, family, cls, level, hidden, myLevel, healthPct }: the NPC's details, its
-- level and whether it showed "??" when it fought me, my level and my health percent at the kill) counts for `entry`.
-- An unknown detail never matches a filter that needs it; `levelAbove` counts an enemy that many levels above me or
-- more, and any "??" enemy; `level` counts an enemy of exactly that level, never a "??" one; `lowHealth` counts a kill
-- while my health is below that percent and I am alive.
---@param entry ChallengeEntry
---@param details table
---@return boolean
function Challenges.Matches(entry, details)
    local filter = entry.filter
    if not filter then return true end
    details = type(details) == "table" and details or {}
    if filter.family then
        local names = Challenges.FAMILIES[filter.family]
        if type(details.family) ~= "string" or not names or not names[details.family:lower()] then return false end
    end
    if filter.types then
        local found = false
        for _, typeID in ipairs(filter.types) do if details.type == typeID then found = true end end
        if not found then return false end
    end
    if filter.classes and not filter.classes[details.cls] then return false end
    if filter.levelAbove and details.hidden ~= true then
        local level, myLevel = details.level, details.myLevel
        if type(level) ~= "number" or type(myLevel) ~= "number" or level - myLevel < filter.levelAbove then return false end
    end
    if filter.level and (details.hidden == true or details.level ~= filter.level) then return false end
    if filter.lowHealth then
        local health = details.healthPct
        if type(health) ~= "number" or health <= 0 or health >= filter.lowHealth then return false end
    end
    return true
end

-- One position sample on the way to a distance on foot. `foot` keeps the last sample between calls. Returns the
-- yards that count (0 for a dropped sample) and whether the stretch on foot is broken by this sample: no position,
-- not on foot, another map, the first sample after a loading screen, a jump over FOOT_JUMP_CAP, or STRETCH_IDLE
-- seconds standing still.
---@param foot table
---@param sample { x: number|nil, y: number|nil, map: integer|nil, clock: number, onFoot: boolean, afterLoading: boolean }
---@return number yards
---@return boolean broken
function Challenges.FootStep(foot, sample)
    local x, y, previousClock = sample.x, sample.y, foot.clock
    local continuous = foot.x ~= nil and x ~= nil and y ~= nil and sample.onFoot and not sample.afterLoading
        and sample.map == foot.map
    foot.clock = sample.clock
    if not continuous then
        foot.x, foot.y, foot.map, foot.still = x, y, sample.map, 0
        return 0, true
    end
    local yards = math.sqrt((x - foot.x) ^ 2 + (y - foot.y) ^ 2)
    foot.x, foot.y = x, y
    if yards > Challenges.FOOT_JUMP_CAP then
        foot.still = 0
        return 0, true
    end
    if yards < Challenges.FOOT_STILL then
        foot.still = (foot.still or 0) + math.max(0, sample.clock - (previousClock or sample.clock))
        return 0, foot.still >= Challenges.STRETCH_IDLE
    end
    foot.still = 0
    return yards, false
end

-- What one event changes in one scope: the kill chain length, the kill streak (weeks only, saved as `streakNow`), whether
-- the NPC is new, the whole yards and the stretch, a circle attempt's value, whether a map just reached ZONE_YARDS on
-- foot (weeks only: a run holds no zone yards).
---@param scopeKey string
---@param holder { talked: table<integer, true>, talkedCount: integer }
---@param metric string
---@param amount number
---@param details table
---@param clock number
---@return table step
local function scopeStep(scopeKey, holder, metric, amount, details, clock)
    local session = Challenges.session
    local step = {}
    if metric == "kills" then
        local chain = session.chains[scopeKey]
        if chain and clock - chain.last <= Challenges.CHAIN_WINDOW then chain.count = chain.count + 1
        else chain = { count = 1 }; session.chains[scopeKey] = chain end
        chain.last = clock
        step.chain = chain.count
        if scopeKey ~= "run" then
            holder.streakNow = math.min(KILLS_MAXIMUM, (holder.streakNow or 0) + 1)
            step.streak = holder.streakNow
        end
    elseif metric == "npcTalk" then
        local npcID = addon.Utility.SafeInteger(details.npc, 1, addon.AzeCaught.MAXIMUM_ID)
        if npcID and not holder.talked[npcID] and holder.talkedCount < Challenges.MAXIMUM_TALKED then
            holder.talked[npcID], holder.talkedCount, step.newNpc = true, holder.talkedCount + 1, true
        end
    elseif Challenges.NPC_SETS[metric] then
        local field = Challenges.NPC_SETS[metric]
        local set, count = holder[field], holder[field .. "Count"]
        local npcID = addon.Utility.SafeInteger(details.npc, 1, addon.AzeCaught.MAXIMUM_ID)
        if npcID and type(set) == "table" and not set[npcID] and count < Challenges.MAXIMUM_TALKED then
            set[npcID], holder[field .. "Count"], step.newInSet = true, count + 1, metric
        end
    elseif metric == "footDistance" then
        local stretch = details.broken and 0 or (session.stretches[scopeKey] or 0) + amount
        session.stretches[scopeKey] = stretch
        local carry = (session.carry[scopeKey] or 0) + amount
        step.yards = math.floor(carry)
        session.carry[scopeKey] = carry - step.yards
        step.stretch = math.floor(stretch)
        session.sinceJump[scopeKey] = (session.sinceJump[scopeKey] or 0) + amount
    elseif metric == "jumps" then
        if details.onFoot == true and (session.sinceJump[scopeKey] or 0) >= Challenges.HOP_YARDS then
            session.sinceJump[scopeKey], step.hop = 0, true
        end
    elseif metric == "swimDistance" then
        local carryKey = scopeKey .. ":swim"
        local carry = (session.carry[carryKey] or 0) + amount
        step.swimYards = math.floor(carry)
        session.carry[carryKey] = carry - step.swimYards
    elseif metric == "fish" then
        local last = session.lastFish[scopeKey]
        if not last or clock - last >= Challenges.FISH_GAP then
            session.lastFish[scopeKey], step.fish = clock, true
        end
    elseif metric == "circle" then
        step.circle = math.floor(amount)
    elseif metric == "zones" then
        local yardsByMap = holder.zoneYards
        local mapID = addon.Utility.SafeInteger(details.zone, 1, Challenges.MAXIMUM_MAP_ID)
        if mapID and type(yardsByMap) == "table" and amount > 0 then
            local old = yardsByMap[mapID]
            if not old then
                local count = 0
                for _ in pairs(yardsByMap) do count = count + 1 end
                if count >= Challenges.MAXIMUM_ZONES then return step end
                old = 0
            end
            local yards = math.min(Challenges.ZONE_YARDS, old + amount)
            yardsByMap[mapID] = yards
            step.newZone = old < Challenges.ZONE_YARDS and yards >= Challenges.ZONE_YARDS
        end
    end
    return step
end

-- The new value of `entry` after one event (`step` from scopeStep), or nil when the event does not touch it.
---@param entry ChallengeEntry
---@param old integer
---@param metric string
---@param details table
---@param step table
---@return integer|nil
local function nextValue(entry, old, metric, details, step)
    local value
    if entry.metric == "kills" and metric == "kills" and Challenges.Matches(entry, details) then value = old + 1
    elseif entry.metric == "multikill" and step.chain and step.chain > old then value = step.chain
    elseif entry.metric == "streak" and step.streak and step.streak > old then value = step.streak
    elseif entry.metric == "npcTalk" and step.newNpc then value = old + 1
    elseif step.newInSet and entry.metric == step.newInSet then value = old + 1
    elseif entry.metric == "footDistance" and metric == "footDistance" then
        if entry.stretch then value = step.stretch > old and step.stretch or nil
        elseif step.yards > 0 then value = old + step.yards end
    elseif entry.metric == "circle" and metric == "circle" then
        value = step.circle > old and step.circle or nil
    elseif entry.metric == "zones" and step.newZone then value = old + 1
    elseif entry.metric == "swimDistance" and metric == "swimDistance" and step.swimYards > 0 then
        value = old + step.swimYards
    elseif entry.metric == "fish" and step.fish then value = old + 1
    elseif entry.metric == "jumps" and step.hop then value = old + 1
    end
    if not value then return nil end
    return math.min(value, entry.maximum)
end

-- The spellbook ability a book task pays in a week: the abilities of its rarity in catalog order, picked by the seed of
-- week and task, so every member gets the same book. Nil for a task without a book.
---@param weekKey string
---@param taskID string
---@return DuelAbility|nil
function Challenges.BookFor(weekKey, taskID)
    local entry = Challenges.BY_ID[taskID]
    if not (entry and entry.book) then return nil end
    local pool = addon.DuelAbilities.OfRarity(entry.book)
    if #pool == 0 then return nil end
    return pool[addon.Duel.Seed(weekKey .. ":" .. taskID) % #pool + 1]
end

-- Pays a completed goal task once (paid mark "<id>:<weekKey>"): its AzeCoin, for a book task its spellbook, for an
-- item task its items. Returns how many items were given (nil: none were due).
---@param myName string|nil
---@param entry ChallengeEntry
---@param weekKey string
---@param now integer
local function payGoal(myName, entry, weekKey, now)
    local paid = Challenges.State().paid
    local key = entry.id .. ":" .. weekKey
    if paid[key] ~= nil then return nil end
    paid[key] = math.floor(now / SECONDS_PER_DAY)
    if entry.reward > 0 then addon.Wallet.Earn(myName, entry.reward, "challenge", now, entry.id .. " " .. weekKey) end
    local book = Challenges.BookFor(weekKey, entry.id)
    if book then addon.Items.Give(addon.Items.BookID(book.id), "challenge " .. entry.id .. " " .. weekKey) end
    if entry.items then
        return addon.Items.Give(entry.items.id, "challenge " .. entry.id .. " " .. weekKey, entry.items.count) or 0
    end
    return nil
end

---@class ChallengeEvent
---@field kind "completed"|"runEnded"
---@field id string
---@field week string
---@field value integer
---@field items? integer completed item task: how many of its items were given

-- One tracked event: `metric` "kills" (details { type, family, cls, level, hidden, myLevel }), "npcTalk", "kiss",
-- "dance" or "duelWins" (details { npc }), "footDistance" (amount = yards, details { broken }), "swimDistance" (amount =
-- yards swimming), "fish" (a fishing loot window, one per FISH_GAP), "jumps" (a jump, details { onFoot }: counts after
-- HOP_YARDS on foot since the last counted one), "zones" (amount = yards on foot, details { zone = uiMapID }) or "circle" (amount = a finished attempt's value, kept when it beats the best). Counts for the current week's tasks and, while a run is on, for the run.
-- Nothing counts while grouped (and a grouped event breaks every chain and stretch). Returns the completions and
-- whether any value changed.
---@param myName string|nil
---@param metric "kills"|"npcTalk"|"kiss"|"dance"|"duelWins"|"footDistance"|"swimDistance"|"fish"|"jumps"|"zones"|"circle"
---@param amount number
---@param details table|nil
---@param now integer server time
---@param clock number GetTime
---@param grouped boolean
---@return ChallengeEvent[]
---@return boolean changed
function Challenges.Note(myName, metric, amount, details, now, clock, grouped)
    local events, changed = {}, false
    if grouped then
        Challenges.session.chains, Challenges.session.stretches = {}, {}
        return events, false
    end
    if addon.Store.db.readonly then return events, false end
    details = type(details) == "table" and details or {}
    amount = math.max(0, tonumber(amount) or 0)
    local weekKey = addon.Games.PeriodKey(now)
    local week = Challenges.Week(weekKey, now)
    if week then
        local step = scopeStep(weekKey, week, metric, amount, details, clock)
        for _, id in ipairs(week.tasks) do
            local entry = Challenges.BY_ID[id]
            local old = week.progress[id] or 0
            local value = entry and nextValue(entry, old, metric, details, step)
            if value and value ~= old then
                week.progress[id], changed = value, true
                if entry.kind == "goal" and value >= entry.target and not week.done[id] then
                    week.done[id] = true
                    local items = payGoal(myName, entry, weekKey, now)
                    events[#events + 1] = { kind = "completed", id = id, week = weekKey, value = value, items = items }
                end
            end
        end
    end
    local run = Challenges.Running()
    local entry = run and Challenges.BY_ID[run.id]
    if entry and now < run.endsAt then
        local step = scopeStep("run", run, metric, amount, details, clock)
        local value = nextValue(entry, run.score, metric, details, step)
        if value and value ~= run.score then run.score, changed = value, true end
    end
    return events, changed
end

-- I died or joined a group: the kill streak of the current week starts again at 0 (its best stays).
---@param now integer server time
function Challenges.EndStreak(now)
    if addon.Store.db.readonly then return end
    local week = Challenges.State().weeks[addon.Games.PeriodKey(now)]
    if week then week.streakNow = 0 end
end

-- The multikill in progress, for the screen: its kill count, the seconds left to extend it with the next kill, the
-- window and the best to beat (this week's best, or the run's score during a multikill run). Nil when no kill is
-- inside the window or no multikill challenge is on this week.
---@param clock number
---@return { count: integer, left: number, window: number, best: integer }|nil
function Challenges.MultikillState(clock)
    local weekKey = addon.Games.PeriodKey(addon.Utility.Now())
    local scopeKey, best
    local run = Challenges.Running()
    local runEntry = run and Challenges.BY_ID[run.id]
    if runEntry and runEntry.metric == "multikill" then
        scopeKey, best = "run", run.score
    else
        local week = Challenges.State().weeks[weekKey]
        for _, id in ipairs(week and week.tasks or {}) do
            local entry = Challenges.BY_ID[id]
            if entry and entry.metric == "multikill" then scopeKey, best = weekKey, week.progress[id] or 0 end
        end
    end
    local chain = scopeKey and Challenges.session.chains[scopeKey]
    if not chain or clock - chain.last > Challenges.CHAIN_WINDOW then return nil end
    return { count = chain.count, left = Challenges.CHAIN_WINDOW - (clock - chain.last), window = Challenges.CHAIN_WINDOW, best = best }
end

-- true when this week's tasks hold `id`.
---@param now integer
---@param id string
---@return boolean
function Challenges.InWeek(now, id)
    local week = Challenges.Week(addon.Games.PeriodKey(now), now)
    for _, taskID in ipairs(week and week.tasks or {}) do if taskID == id then return true end end
    return false
end

-- A task's value as text: a circle's roundness and radius ("99.37% (6.1 yd)"), any other value as its number.
---@param id string
---@param value integer
---@return string
function Challenges.ValueText(id, value)
    local entry = Challenges.BY_ID[id]
    if entry and entry.metric == "circle" then
        local roundness, radius = addon.Circle.Decode(value)
        if roundness then
            return addon.Locale.Format(Text["{percent}% ({radius} yd)"],
                { percent = ("%.2f"):format(roundness * 100), radius = ("%.1f"):format(radius) })
        end
    end
    return tostring(value)
end

------------------------------------------------------------------ the active run

-- My running run (of any kept week), or nil.
---@return ChallengeRun|nil
function Challenges.Running()
    for _, week in pairs(Challenges.State().weeks) do
        if week.run and week.run.state == "running" then return week.run end
    end
    return nil
end

-- My run of `weekKey`, or nil.
---@param weekKey string
---@return ChallengeRun|nil
function Challenges.RunOf(weekKey)
    local week = Challenges.State().weeks[weekKey]
    return week and week.run or nil
end

-- Whether I may start this week's run now: refused while grouped, while a run is on, or when this week's run is used.
---@param now integer
---@param grouped boolean
---@return boolean ok
---@return "grouped"|"running"|"done"|nil reason
function Challenges.CanStart(now, grouped)
    if grouped then return false, "grouped" end
    if Challenges.Running() then return false, "running" end
    if Challenges.RunOf(addon.Games.PeriodKey(now)) then return false, "done" end
    return true, nil
end

-- Starts this week's run (the countdown before it is the tracker's). Returns true when it started.
---@param myName string|nil
---@param now integer
---@param grouped boolean
---@return boolean
function Challenges.Start(myName, now, grouped)
    if addon.Store.db.readonly or not Challenges.CanStart(now, grouped) then return false end
    local weekKey = addon.Games.PeriodKey(now)
    local week = Challenges.Week(weekKey)
    local entry = week and Challenges.BY_ID[week.active]
    if not entry then return false end
    week.run = { id = entry.id, week = weekKey, startedAt = now, endsAt = now + (Challenges.devRunSeconds or entry.duration), score = 0, state = "running",
        talked = {}, talkedCount = 0 }
    local session = Challenges.session
    session.chains.run, session.stretches.run, session.carry.run, session.lastFish.run = nil, nil, nil, nil
    session.sinceJump.run = nil
    return true
end

-- Ends the running run when its time is up or I am grouped (the score so far is final). Returns the end, once.
---@param now integer
---@param grouped boolean
---@return ChallengeEvent|nil
function Challenges.Tick(now, grouped)
    local run = Challenges.Running()
    if not run or (not grouped and now < run.endsAt) then return nil end
    run.state = "done"
    return { kind = "runEnded", id = run.id, week = run.week, value = run.score }
end

------------------------------------------------------------------ my record section (protocol 2.2)

-- My progress for the guild: { [weekKey] = { [taskID] = value, run = { id, s, f } } } (values > 0 only).
---@param now integer
---@return table
function Challenges.BuildSection(now)
    local section = {}
    local latestWeek = addon.Games.PeriodKey(now)
    for weekKey, week in pairs(Challenges.State().weeks) do
        if weekKey <= latestWeek then
            local entries, any = {}, false
            for id, value in pairs(week.progress) do
                if value > 0 then entries[id], any = value, true end
            end
            if week.run then
                entries.run = { id = week.run.id, s = week.run.score, f = week.run.state == "done" and 1 or 0 }
                any = true
            end
            if any then section[weekKey] = entries end
        end
    end
    return section
end

-- A clean copy of a challenges section (mine or a peer's), or nil when it is not a table. An unknown week key,
-- unknown task id, bad value or bad run is skipped alone; a week with more than MAXIMUM_TASKS ids is dropped; no week
-- after `horizon`'s week; the newest MAXIMUM_WEEKS weeks are kept.
---@param section any
---@param horizon number
---@return table|nil
function Challenges.SanitizeSection(section, horizon)
    if type(section) ~= "table" then return nil end
    local SafeInteger = addon.Utility.SafeInteger
    local latestWeek = horizon ~= math.huge and addon.Games.PeriodKey(horizon) or nil
    local clean = {}
    for weekKey, entries in pairs(section) do
        if addon.Games.IsPeriodKey(weekKey) and type(entries) == "table" and not (latestWeek and weekKey > latestWeek) then
            local week, count = {}, 0
            for id, value in pairs(entries) do
                if id == "run" then
                    local entry = type(value) == "table" and Challenges.BY_ID[value.id]
                    if entry and entry.kind == "run" and SafeInteger(value.s, 0, entry.maximum) and (value.f == 0 or value.f == 1) then
                        week.run = { id = value.id, s = value.s, f = value.f }
                    end
                else
                    count = count + 1
                    local entry = Challenges.BY_ID[id]
                    if entry and entry.kind ~= "run" and SafeInteger(value, 1, entry.maximum) then week[id] = value end
                end
            end
            if count <= Challenges.MAXIMUM_TASKS and next(week) then clean[weekKey] = week end
        end
    end
    pruneWeeks(clean)
    return clean
end

Challenges.lastPublish = -math.huge

-- Writes my section into my game record: at most every PUBLISH_GAP seconds, at once with `force` (a completion, a
-- run start or end). Returns true when a new revision was stored (the caller fires GAMES_CHANGED).
---@param myName string|nil
---@param now integer
---@param force boolean
---@return boolean
function Challenges.Publish(myName, now, force)
    if not force and now - Challenges.lastPublish < Challenges.PUBLISH_GAP then return false end
    if not addon.Games.SetSection(myName, "challenges", Challenges.BuildSection(now), now) then return false end
    Challenges.lastPublish = now
    return true
end

-- true when my local state holds something my record's section (`published`) does not.
---@param published any
---@param now integer
---@return boolean
function Challenges.Behind(published, now)
    return not same(Challenges.BuildSection(now), type(published) == "table" and published or {})
end

------------------------------------------------------------------ ranking and payout

---@class ChallengeRow: BoardRow
---@field running boolean the member's run is still on (runs only)

-- The section week of a record, or nil.
---@param gameRecord table
---@param weekKey string
---@return table|nil
local function sectionWeek(gameRecord, weekKey)
    local section = type(gameRecord.challenges) == "table" and gameRecord.challenges[weekKey]
    return type(section) == "table" and section or nil
end

-- Every member's value on challenge `id` in `weekKey`, highest first (ties: name).
---@param records table<string, GameRecord>
---@param id string
---@param weekKey string
---@param myName string|nil
---@return ChallengeRow[]
function Challenges.Ranking(records, id, weekKey, myName)
    local entry = Challenges.BY_ID[id]
    if not entry then return {} end
    local rows = addon.Boards.RankRows(records, function(gameRecord)
        local week = sectionWeek(gameRecord, weekKey)
        if not week then return nil end
        if entry.kind == "run" then
            local run = week.run
            return type(run) == "table" and run.id == id and run.s or nil
        end
        return week[id]
    end, myName)
    for _, row in ipairs(rows) do
        local week = entry.kind == "run" and sectionWeek(records[row.nameRaw], weekKey)
        row.running = week and week.run.f == 0 or false
    end
    return rows
end

---@class ChallengePayment
---@field id string
---@field week string
---@field kind "goal"|"best"|"run"
---@field rank integer|nil
---@field amount integer base units (0: not on the podium)

-- Settles every ended week once: my best-of tasks, my run and my goal tasks past their target, ranked among `records`
-- (ledger kind "challenge"). A goal task's target reward was paid when it was reached; here the top 3 of the members
-- at the target get its podium on top (paid mark "<id>+:<weekKey>"). Returns the settled challenges (amount 0 below
-- the podium).
---@param myName string|nil
---@param records table<string, GameRecord>
---@param now integer
---@return ChallengePayment[]
function Challenges.Payout(myName, records, now)
    local payments = {}
    if addon.Store.db.readonly or not addon.Utility.IsSafeName(myName) then return payments end
    local state = Challenges.State()
    local today = math.floor(now / SECONDS_PER_DAY)
    pruneWeeks(state.weeks, addon.Games.PeriodKey(now))
    for _, weekKey in ipairs(addon.Utility.SortedKeys(state.weeks)) do
        local week = state.weeks[weekKey]
        if addon.Boards.Ended(weekKey, now) then
            local ids = {}
            for _, id in ipairs(week.tasks) do
                local entry, value = Challenges.BY_ID[id], week.progress[id] or 0
                if entry and entry.kind == "best" and value > 0 then ids[#ids + 1] = id end
                if entry and entry.kind == "goal" and value >= entry.target then ids[#ids + 1] = id end
            end
            if week.run and week.run.score > 0 then ids[#ids + 1] = week.run.id end
            for _, id in ipairs(ids) do
                local paidKey = id .. (Challenges.BY_ID[id].kind == "goal" and "+:" or ":") .. weekKey
                if state.paid[paidKey] == nil then
                    state.paid[paidKey] = today
                    local entry = Challenges.BY_ID[id]
                    local rank
                    for _, row in ipairs(Challenges.Ranking(records, id, weekKey, myName)) do
                        if row.mine then rank = row.rank break end
                    end
                    local amount = rank and entry.rewards[rank] or 0
                    if amount > 0 then addon.Wallet.Earn(myName, amount, "challenge", now, id .. " " .. weekKey .. " #" .. rank) end
                    addon.AzeCaught.Journal("INFORMATION", "challenge.payout", "a challenge week was settled",
                        { id = id, week = weekKey, rank = rank, amount = amount })
                    payments[#payments + 1] = { id = id, week = weekKey, kind = entry.kind, rank = rank, amount = amount }
                end
            end
        end
    end
    for key, day in pairs(state.paid) do
        local weekKey = key:match(":([^:]+)$")
        if today - day > addon.Boards.PAID_DAYS and not state.weeks[weekKey] then state.paid[key] = nil end
    end
    return payments
end

------------------------------------------------------------------ other members' completions

-- Completions in other members' records that `seen` did not know yet: a goal task at its target or a finished run.
-- The first time a member is seen, its completions only fill `seen` (no announcement for old news).
---@param records table<string, GameRecord>
---@param myName string|nil
---@param seen table<string, table<string, true>> kept by the caller between calls
---@param onlyWeek? string announce only completions of this week (the others are only remembered)
---@return { name: string, id: string, week: string, kind: "goal"|"run" }[]
function Challenges.PeerCompletions(records, myName, seen, onlyWeek)
    local found = {}
    for _, playerName in ipairs(addon.Utility.SortedKeys(records or {})) do
        local gameRecord = records[playerName]
        if playerName ~= myName and type(gameRecord) == "table" and type(gameRecord.challenges) == "table" then
            local firstSight = seen[playerName] == nil
            local known = seen[playerName] or {}
            seen[playerName] = known
            for weekKey, week in pairs(gameRecord.challenges) do
                if type(week) == "table" then
                    for id, value in pairs(week) do
                        local entry, key, kind
                        if id == "run" then
                            entry = type(value) == "table" and Challenges.BY_ID[value.id]
                            if entry and value.f == 1 then key, kind = weekKey .. ":" .. value.id, "run" end
                        else
                            entry = Challenges.BY_ID[id]
                            if entry and entry.kind == "goal" and type(value) == "number" and value >= entry.target then
                                key, kind = weekKey .. ":" .. id, "goal"
                            end
                        end
                        if key and not known[key] then
                            known[key] = true
                            if not firstSight and (onlyWeek == nil or weekKey == onlyWeek) then
                                found[#found + 1] = { name = playerName, id = entry.id, week = weekKey, kind = kind }
                            end
                        end
                    end
                end
            end
        end
    end
    return found
end

------------------------------------------------------------------ settings

-- The announcement toggles (account-wide db.ui.challenges): chat = my guild chat line (opt-in, default off),
-- banner = the banner for completions, sound = their sound (both default on).
---@return { chat: boolean, banner: boolean, sound: boolean }
function Challenges.Settings()
    local ui = addon.Store.db.ui
    local settings = type(ui.challenges) == "table" and ui.challenges or {}
    ui.challenges = { chat = settings.chat == true, banner = settings.banner ~= false, sound = settings.sound ~= false }
    return ui.challenges
end

------------------------------------------------------------------ dev helpers (the dev build's /ggd ch commands)

-- Seconds of a run started this session instead of the entry's duration (dev command, memory only: nil after /reload).
---@type integer|nil
Challenges.devRunSeconds = nil

-- Clears the week's progress, done marks, talked, kissed, danced and duelled NPCs, zone yards, kill streak and its paid
-- marks, so its tasks can complete again.
---@param weekKey string
function Challenges.ResetWeek(weekKey)
    local state = Challenges.State()
    local week = state.weeks[weekKey]
    if week then
        week.progress, week.done, week.talked, week.talkedCount = {}, {}, {}, 0
        for _, field in pairs(Challenges.NPC_SETS) do week[field], week[field .. "Count"] = {}, 0 end
        week.zoneYards, week.streakNow = {}, 0
    end
    for key in pairs(state.paid) do
        if key:match(":(.+)$") == weekKey then state.paid[key] = nil end
    end
    local session = Challenges.session
    session.chains[weekKey], session.stretches[weekKey], session.carry[weekKey] = nil, nil, nil
    session.carry[weekKey .. ":swim"], session.lastFish[weekKey], session.sinceJump[weekKey] = nil, nil, nil
end

-- Deletes the week's run, so it can be started again.
---@param weekKey string
function Challenges.ResetRun(weekKey)
    local week = Challenges.State().weeks[weekKey]
    if week then week.run = nil end
    Challenges.State().paid[(week and week.active or "") .. ":" .. weekKey] = nil
end

-- Plain text lines (dev, not localized) of this week's challenge state: tasks, run, paid marks, record in sync.
---@param now integer
---@param records table<string, GameRecord>
---@param myName string|nil
---@return string[]
function Challenges.StateLines(now, records, myName)
    local weekKey = addon.Games.PeriodKey(now)
    local week = Challenges.Week(weekKey)
    local lines = {}
    local WEEK = 7 * SECONDS_PER_DAY
    local left = WEEK - (now - 4 * SECONDS_PER_DAY) % WEEK
    lines[#lines + 1] = ("week %s, %dd %dh left"):format(weekKey, math.floor(left / SECONDS_PER_DAY), math.floor(left % SECONDS_PER_DAY / 3600))
    for _, id in ipairs(week.tasks) do
        local entry, value = Challenges.BY_ID[id], week.progress[id] or 0
        if entry and entry.kind == "goal" then
            lines[#lines + 1] = ("%s %d/%d%s"):format(id, value, entry.target, week.done[id] and " done" or "")
        elseif entry then
            local rank
            for _, row in ipairs(Challenges.Ranking(records or {}, id, weekKey, myName)) do if row.mine then rank = row.rank end end
            lines[#lines + 1] = ("%s best %d%s"):format(id, value, rank and (" (#" .. rank .. ")") or "")
        end
    end
    local run = week.run
    if not run then
        lines[#lines + 1] = ("run %s: none"):format(week.active)
    elseif run.state == "running" then
        local runLeft = math.max(0, run.endsAt - now)
        lines[#lines + 1] = ("run %s: running %d:%02d left, score %d"):format(run.id, math.floor(runLeft / 60), runLeft % 60, run.score)
    else
        lines[#lines + 1] = ("run %s: done, score %d"):format(run.id, run.score)
    end
    local paid = {}
    for _, key in ipairs(addon.Utility.SortedKeys(Challenges.State().paid)) do paid[#paid + 1] = key end
    lines[#lines + 1] = "paid: " .. (#paid > 0 and table.concat(paid, " ") or "none")
    local mine = addon.Games.Mine(myName)
    lines[#lines + 1] = "record behind: " .. (Challenges.Behind(mine and mine.challenges, now) and "yes" or "no")
    return lines
end
