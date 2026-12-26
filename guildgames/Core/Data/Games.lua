local addonName, addon = ...

-- Game records shared with the guild: coin flip, slots and survivor results plus the AzeCaught and arena sections. Pure
-- Lua: the UI is UI/GamesTab.lua with Core/View/Model.lua.
--
-- One record per character (GameRecord), authored ONLY by that character and replaced as a whole by the newer `rev`.
-- Results are self-reported: peers check shape, bounds and internal consistency, not truth.
-- AzeCoin is bookkeeping only: nothing here (or anywhere in the addon) reads or moves real gold.
-- The players see one flat currency, AzeCoin. Every amount is still stored and sent in the base unit the records have
-- always used (Games.COIN = 10000 base units = 1 AzeCoin, the old copper), so 1.0 records stay valid; new stakes, prices
-- and rewards are whole AzeCoin. The field names are the wire and saved-data format and stay as they are.

---@class GameTotals
---@field won integer copper won in the scope (sum of winning stakes)
---@field lost integer copper lost in the scope
---@field wins integer number of won plays
---@field losses integer number of lost plays

---@class GameFlip
---@field c integer stake in copper, 1..MAXIMUM_STAKE
---@field r? "W"|"L" coin flip entries
---@field n? integer signed net copper (entries of the other games: -c, or c..factor*c)
---@field t integer server time of the play
---@field it? integer 1: an item was used in the play (not the coin flip)

---@class GameSection one game's results (the coin flip's section is the record itself)
---@field total GameTotals
---@field weeks table<string, GameTotals>
---@field recent GameFlip[]

---@class GameRecord
---@field name string owner, canonical "Name-Realm"
---@field rev integer newer wins (commit rule: max(now, previous + 1))
---@field total GameTotals all time
---@field weeks table<string, GameTotals> "YYYY-Www" -> totals; at most MAXIMUM_WEEKS newest keys
---@field recent GameFlip[] newest first, at most MAXIMUM_RECENT
---@field slots? GameSection slot machine results
---@field tower? GameSection survivor results (protocol 1.9, percent payouts)
---@field survivor? GameSection survivor results from before protocol 1.9 (2x..64x payouts), read-only history
---@field caught? table AzeCaught: { c = current companion | nil, weeks = { [periodKey] = peak level } } (protocol 1.1;
---  1.0 peers drop it). Not a GameSection: not in Games.ORDER, sanitized by AzeCaught.SanitizeSection.
---@field arena? table companion arena (protocol 1.2), sanitized by Arena.SanitizeSection.
---@field runner? table runner game { b, n, weeks, recent } (protocol 1.4), sanitized by Runner.SanitizeSection.
---@field lanes? table Companion Surfer distances { b, n, weeks, recent } (protocol 1.10), sanitized by
---  LaneRunner.SanitizeSection.
---@field dash? GameSection Companion Surfer staked runs (protocol 1.10, percent payouts like `tower`)
---@field boards? table guild boards { [boardId] = { [periodKey] = best } } (protocol 2.1), sanitized by
---  Boards.SanitizeSection.
---@field challenges? table challenges { [weekKey] = { [taskId] = value, run = { id, s, f } } } (protocol 2.2), sanitized by
---  Challenges.SanitizeSection; 2.1 peers drop it

---@class FlipResult
---@field outcome "H"|"T"
---@field won boolean
---@field stake integer copper
---@field net integer +stake or -stake (copper), 0 in free play
---@field paid integer what the money pool got: net, a win cut to the daily limit left (Wallet.BookCasino), 0 in free play
---@field free? boolean free play: no stake, nothing stored

---@alias FlipRefusal "stake"|"pick"|"readonly"|"name"|"funds"|"run"

---@class GamesModule
---@field simulated table<string, GameRecord> fake records (dev command), never stored, never sent
local Games = {}
addon.Games = Games

Games.COIN = 10000                                       -- base units per AzeCoin
Games.MAXIMUM_STAKE = 100000 * Games.COIN                -- 100 000 AzeCoin
Games.MAXIMUM_TOTAL = 2000000000 * Games.COIN            -- 2e13 base units: exact in a double (< 2^53) and on the wire
Games.MAXIMUM_COUNT = 1000000
Games.MAXIMUM_WEEKS = 4
Games.MAXIMUM_RECENT = 20
Games.simulated = {}

local SECONDS_PER_DAY = 86400

---@return table
local function database() return addon.Store.db end

------------------------------------------------------------------ ISO week (UTC, integer arithmetic)

-- days since 1970-01-01 -> civil year (Howard Hinnant's civil_from_days; only the year is needed)
---@param days integer
---@return integer year
local function yearOfDays(days)
    local shifted = days + 719468
    local era = math.floor(shifted / 146097)
    local dayOfEra = shifted - era * 146097
    local yearOfEra = math.floor((dayOfEra - math.floor(dayOfEra / 1460) + math.floor(dayOfEra / 36524)
        - math.floor(dayOfEra / 146096)) / 365)
    local dayOfYear = dayOfEra - (365 * yearOfEra + math.floor(yearOfEra / 4) - math.floor(yearOfEra / 100))
    local monthIndex = math.floor((5 * dayOfYear + 2) / 153)   -- 0 = March
    local year = yearOfEra + era * 400
    if monthIndex >= 10 then year = year + 1 end              -- January, February belong to the next civil year
    return year
end

-- 1 January of `year` as days since 1970-01-01 (Hinnant's days_from_civil for month 1, day 1)
---@param year integer
---@return integer days
local function januaryFirst(year)
    local shiftedYear = year - 1                               -- January counts to the previous March-based year
    local era = math.floor(shiftedYear / 400)
    local yearOfEra = shiftedYear - era * 400
    local dayOfYear = math.floor((153 * 10 + 2) / 5)          -- month 1 -> index 10 (March-based), day 1
    local dayOfEra = yearOfEra * 365 + math.floor(yearOfEra / 4) - math.floor(yearOfEra / 100) + dayOfYear
    return era * 146097 + dayOfEra - 719468
end

-- ISO 8601 week of a server time, in UTC: "YYYY-Www". No os.date (local time in tests, limited in the client).
---@param serverTime number
---@return string
function Games.PeriodKey(serverTime)
    local days = math.floor((tonumber(serverTime) or 0) / SECONDS_PER_DAY)
    local weekday = (days + 3) % 7          -- 0 = Monday (1970-01-01 was a Thursday)
    local thursday = days - weekday + 3      -- the ISO year is the year of this week's Thursday
    local isoYear = yearOfDays(thursday)
    local week = math.floor((thursday - januaryFirst(isoYear)) / 7) + 1
    return ("%04d-W%02d"):format(isoYear, week)
end

-- The ISO week before the week of `serverTime`.
---@param serverTime number
---@return string
function Games.PreviousPeriodKey(serverTime)
    return Games.PeriodKey((tonumber(serverTime) or 0) - 7 * SECONDS_PER_DAY)
end

------------------------------------------------------------------ games and their sections of the record
-- One record holds every game: the coin flip's section is the record itself (total, weeks, recent), every later game has its own optional sub-table with the same shape (record.slots). Each section feeds its own
-- leaderboard. A play is binary for the leaderboard: a loss costs exactly the stake, a win nets
-- minimumWinNet..maximumWinFactor x stake (minimumWinNet defaults to the stake).
--
-- Survivor plays are stored in the record field "tower" since protocol 1.9 (small percent payouts: a win may net less
-- than the stake). The field "survivor" holds the runs from before, which paid 2x..64x; it is kept and validated as the
-- game "legacySurvivor" (it still counts in the money pool) but gets no new plays and no leaderboard. Peers before 1.9
-- drop the unknown "tower" field instead of rejecting the record.

---@alias GameKey "coin"|"slots"|"survivor"|"legacySurvivor"|"dash"

---@class GameKind
---@field field? string the record field of the section (nil: the coin flip, whose section is the record itself)
---@field maximumWinFactor integer the most a win can net, in stakes
---@field minimumWinNet? integer the least a win can net in copper (nil: the stake)

-- Highest total multiplier of one slot spin (every payline paying the top symbol): Slots.MAXIMUM_MULTIPLIER must equal it
-- (tests/test_slots.lua pins both).
Games.SLOTS_MAXIMUM_MULTIPLIER = 375
-- Highest payout factor of the survivor runs stored before the "tower" field (validation of that history only).
Games.SURVIVOR_MAXIMUM_FACTOR = 64

---@type table<GameKey, GameKind>
Games.KINDS = {
    coin = { maximumWinFactor = 1 },
    slots = { field = "slots", maximumWinFactor = Games.SLOTS_MAXIMUM_MULTIPLIER - 1 },
    survivor = { field = "tower", maximumWinFactor = 1, minimumWinNet = 1 },
    legacySurvivor = { field = "survivor", maximumWinFactor = Games.SURVIVOR_MAXIMUM_FACTOR - 1 },
    dash = { field = "dash", maximumWinFactor = 1, minimumWinNet = 1 },
}
---@type GameKey[] display order of the casino games (each with its leaderboard; Companion Surfer has a distance board)
Games.ORDER = { "coin", "slots", "survivor" }
---@type GameKey[] every game stored in its own record field
Games.STORED = { "slots", "survivor", "legacySurvivor", "dash" }

-- The section of `gameRecord` that holds `gameKey`'s results (nil when that game was never played).
---@param gameRecord GameRecord|nil
---@param gameKey GameKey|nil default "coin"
---@return GameSection|nil
function Games.Section(gameRecord, gameKey)
    if type(gameRecord) ~= "table" then return nil end
    if gameKey == nil or gameKey == "coin" then return gameRecord end
    local kind = Games.KINDS[gameKey]
    return kind and kind.field and gameRecord[kind.field] or nil
end

-- net copper of one recent entry: coin entries carry r = "W"|"L", other games the signed net n
---@param entry GameFlip
---@return integer
function Games.EntryNet(entry)
    if entry.n ~= nil then return entry.n end
    return entry.r == "W" and entry.c or -entry.c
end

------------------------------------------------------------------ validation (network and persisted data)

---@param totals any
---@param maximumWinFactor integer
---@return GameTotals|nil
local function sanitizeTotals(totals, maximumWinFactor)
    local SafeInteger = addon.Utility.SafeInteger
    if type(totals) ~= "table" then return nil end
    local won, lost = SafeInteger(totals.won, 0, Games.MAXIMUM_TOTAL), SafeInteger(totals.lost, 0, Games.MAXIMUM_TOTAL)
    local wins, losses = SafeInteger(totals.wins, 0, Games.MAXIMUM_COUNT), SafeInteger(totals.losses, 0, Games.MAXIMUM_COUNT)
    if not (won and lost and wins and losses) then return nil end
    -- every win nets 1..factor x MAXIMUM_STAKE, every loss 1..MAXIMUM_STAKE (clamping at the maxima keeps this true)
    if won < wins or won > wins * Games.MAXIMUM_STAKE * maximumWinFactor then return nil end
    if lost < losses or lost > losses * Games.MAXIMUM_STAKE then return nil end
    return { won = won, lost = lost, wins = wins, losses = losses }
end

---@param periodKey any
---@return boolean
function Games.IsPeriodKey(periodKey)
    if type(periodKey) ~= "string" then return false end
    local year, week = periodKey:match("^(%d%d%d%d)%-W(%d%d)$")
    year, week = tonumber(year), tonumber(week)
    return year ~= nil and year >= 2020 and year <= 2100 and week >= 1 and week <= 53
end

-- A clean copy of one recent entry, or nil. Coin: { c, r, t }; other games: { c, n, t, it? } with n = -c or c..factor*c
-- (`it` = 1: an item was used in the play, protocol 1.5).
---@param entry any
---@param gameKey GameKey
---@param horizon number
---@return GameFlip|nil
local function sanitizeEntry(entry, gameKey, horizon)
    local SafeInteger = addon.Utility.SafeInteger
    if type(entry) ~= "table" or not SafeInteger(entry.c, 1, Games.MAXIMUM_STAKE) or not SafeInteger(entry.t, 0, horizon) then
        return nil
    end
    if gameKey == "coin" then
        if entry.r ~= "W" and entry.r ~= "L" then return nil end
        return { c = entry.c, r = entry.r, t = entry.t }
    end
    local kind = Games.KINDS[gameKey]
    local net = SafeInteger(entry.n, -entry.c, entry.c * kind.maximumWinFactor)
    if not net or (net < 0 and net ~= -entry.c) or (net >= 0 and net < (kind.minimumWinNet or entry.c)) then return nil end
    return { c = entry.c, n = net, t = entry.t, it = entry.it == 1 and 1 or nil }
end

-- A clean copy of one game section { total, weeks, recent }, or nil when any part is bad.
---@param section any
---@param gameKey GameKey
---@param horizon number
---@return GameSection|nil
local function sanitizeSection(section, gameKey, horizon)
    local Utility = addon.Utility
    if type(section) ~= "table" then return nil end
    local factor = Games.KINDS[gameKey].maximumWinFactor
    local total = sanitizeTotals(section.total, factor)
    if not total or type(section.weeks) ~= "table" or type(section.recent) ~= "table" then return nil end
    local latestKey = horizon ~= math.huge and Games.PeriodKey(horizon) or nil
    local weeks, weekCount = {}, 0
    for periodKey, totals in pairs(section.weeks) do
        weekCount = weekCount + 1
        if weekCount > Games.MAXIMUM_WEEKS or not Games.IsPeriodKey(periodKey) then return nil end
        if latestKey and periodKey > latestKey then return nil end   -- "YYYY-Www" compares correctly as text
        local cleanTotals = sanitizeTotals(totals, factor)
        if not cleanTotals then return nil end
        weeks[periodKey] = cleanTotals
    end
    local recentCount = Utility.Count(section.recent)
    if recentCount > Games.MAXIMUM_RECENT then return nil end
    local recent = {}
    for index = 1, recentCount do
        local clean = sanitizeEntry(section.recent[index], gameKey, horizon)   -- a sparse array leaves a hole: nil
        if not clean then return nil end
        recent[index] = clean
    end
    return { total = total, weeks = weeks, recent = recent }
end

-- Returns a CLEAN COPY of a game record or nil. A single bad entry rejects the whole record. Unknown fields (a game a
-- newer protocol minor added) are dropped, not fatal.
---@param gameRecord any
---@return GameRecord|nil
function Games.Sanitize(gameRecord)
    local Utility = addon.Utility
    if type(gameRecord) ~= "table" or not Utility.IsSafeName(gameRecord.name) then return nil end
    local horizon = addon.Store.Horizon()
    local revision = Utility.SafeInteger(gameRecord.rev, 0, horizon)
    if not revision then return nil end
    local coin = sanitizeSection(gameRecord, "coin", horizon)
    if not coin then return nil end
    local clean = { name = gameRecord.name, rev = revision, total = coin.total, weeks = coin.weeks, recent = coin.recent }
    for _, gameKey in ipairs(Games.STORED) do
        local field = Games.KINDS[gameKey].field
        if gameRecord[field] ~= nil then
            local section = sanitizeSection(gameRecord[field], gameKey, horizon)
            if not section then return nil end
            clean[field] = section
        end
    end
    -- AzeCaught: a bad companion section is dropped alone; the casino results stay
    if gameRecord.caught ~= nil and addon.AzeCaught then
        local section = addon.AzeCaught.SanitizeSection(gameRecord.caught, horizon)
        if section then
            clean.caught = section
        else
            addon.AzeCaught.Journal("WARNING", "sanitize", "a companion section was invalid and dropped", { owner = gameRecord.name })
        end
    end
    -- companion arena: a bad arena section is dropped alone too
    if gameRecord.arena ~= nil and addon.Arena then
        local section = addon.Arena.SanitizeSection(gameRecord.arena, gameRecord.name, horizon)
        if section then
            clean.arena = section
        else
            addon.AzeCaught.Journal("WARNING", "sanitize", "an arena section was invalid and dropped", { owner = gameRecord.name })
        end
    end
    -- runner: a bad runner section is dropped alone too
    if gameRecord.runner ~= nil then
        local section = addon.Runner.SanitizeSection(gameRecord.runner, horizon)
        if section then
            clean.runner = section
        else
            addon.AzeCaught.Journal("WARNING", "sanitize", "a runner section was invalid and dropped", { owner = gameRecord.name })
        end
    end
    -- guild boards: dropped alone too
    if gameRecord.boards ~= nil then
        local section = addon.Boards.SanitizeSection(gameRecord.boards, horizon)
        if section then
            clean.boards = section
        else
            addon.AzeCaught.Journal("WARNING", "sanitize", "a boards section was invalid and dropped", { owner = gameRecord.name })
        end
    end
    -- challenges (protocol 2.2): dropped alone too
    if gameRecord.challenges ~= nil then
        local section = addon.Challenges.SanitizeSection(gameRecord.challenges, horizon)
        if section then
            clean.challenges = section
        else
            addon.AzeCaught.Journal("WARNING", "sanitize", "a challenges section was invalid and dropped", { owner = gameRecord.name })
        end
    end
    -- Companion Surfer distances: dropped alone too
    if gameRecord.lanes ~= nil then
        local section = addon.LaneRunner.SanitizeSection(gameRecord.lanes, horizon)
        if section then
            clean.lanes = section
        else
            addon.AzeCaught.Journal("WARNING", "sanitize", "a Companion Surfer section was invalid and dropped", { owner = gameRecord.name })
        end
    end
    return clean
end

------------------------------------------------------------------ AzeCoin

-- Base units from a stake box (whole AzeCoin, empty counts as 0). nil when it is not a whole number in range.
---@param coins any
---@return integer|nil amount base units
function Games.Money(coins)
    coins = coins or 0
    if not addon.Utility.SafeInteger(coins, 0, Games.MAXIMUM_STAKE / Games.COIN) then return nil end
    return coins * Games.COIN
end

-- Whole AzeCoin of a base-unit amount (rounded towards 0).
---@param amount integer
---@return integer coins
function Games.Coins(amount)
    amount = tonumber(amount) or 0
    if amount < 0 then return -math.floor(-amount / Games.COIN) end
    return math.floor(amount / Games.COIN)
end

-- A base-unit amount cut down to whole AzeCoin.
---@param amount integer
---@return integer
function Games.WholeCoins(amount) return Games.Coins(amount) * Games.COIN end

-- true for a valid stake: whole AzeCoin, 1..MAXIMUM_STAKE.
---@param stake any
---@return boolean
function Games.IsStake(stake)
    return addon.Utility.SafeInteger(stake, Games.COIN, Games.MAXIMUM_STAKE) ~= nil and stake % Games.COIN == 0
end

------------------------------------------------------------------ store access

---@param playerName string
---@return GameRecord|nil
function Games.Get(playerName) return database().games[playerName] end

-- My record (nil when I never played).
---@param myName string|nil
---@return GameRecord|nil
function Games.Mine(myName) return myName and database().games[myName] or nil end

-- Stores the record only if it is newer than what we hold. Returns true when stored.
---@param gameRecord GameRecord
---@return boolean
function Games.Put(gameRecord)
    if type(gameRecord) ~= "table" or type(gameRecord.name) ~= "string" then return false end
    local storedRecord = database().games[gameRecord.name]
    if storedRecord and (storedRecord.rev or 0) >= (gameRecord.rev or 0) then return false end
    database().games[gameRecord.name] = gameRecord
    return true
end

-- Re-validates persisted records (SavedVariables are untrusted on load). Returns the number dropped.
---@param savedVariables table
---@return integer droppedCount
function Games.SanitizePersisted(savedVariables)
    local gameRecords, droppedCount = addon.Utility.SanitizeMap(savedVariables.games, Games.Sanitize,
        function(playerName, clean) return clean.name == playerName end)
    savedVariables.games = gameRecords
    return droppedCount
end

------------------------------------------------------------------ playing

---@return GameSection
local function emptySection() return { total = { won = 0, lost = 0, wins = 0, losses = 0 }, weeks = {}, recent = {} } end

---@param myName string
---@return GameRecord
local function emptyRecord(myName)
    local record = emptySection()
    record.name, record.rev = myName, 0
    return record
end

---@param totals GameTotals
---@param net integer signed copper
local function addToTotals(totals, net)
    if net > 0 then
        totals.won = math.min(Games.MAXIMUM_TOTAL, totals.won + net)
        totals.wins = math.min(Games.MAXIMUM_COUNT, totals.wins + 1)
    else
        totals.lost = math.min(Games.MAXIMUM_TOTAL, totals.lost - net)
        totals.losses = math.min(Games.MAXIMUM_COUNT, totals.losses + 1)
    end
end

-- Adds one play to `section` (in place): totals, this week's totals, recent list; prunes old weeks and entries.
---@param section GameSection
---@param entry GameFlip the recent entry ({c, r, t} or {c, n, t})
local function applyPlay(section, entry)
    local net = Games.EntryNet(entry)
    addToTotals(section.total, net)
    local periodKey = Games.PeriodKey(entry.t)
    section.weeks[periodKey] = section.weeks[periodKey] or { won = 0, lost = 0, wins = 0, losses = 0 }
    addToTotals(section.weeks[periodKey], net)
    local periodKeys = addon.Utility.SortedKeys(section.weeks)
    for index = 1, #periodKeys - Games.MAXIMUM_WEEKS do section.weeks[periodKeys[index]] = nil end
    table.insert(section.recent, 1, entry)
    for index = #section.recent, Games.MAXIMUM_RECENT + 1, -1 do section.recent[index] = nil end
end

-- Checks the common preconditions of a play. Returns nil when it may go ahead, else the refusal. `checkFunds`: the
-- stake must not be more than the money pool holds. Only where a play STARTS; a settle never checks.
---@param myName any
---@param stake any
---@param checkFunds? boolean
---@return FlipRefusal|nil
local function refusal(myName, stake, checkFunds)
    if not Games.IsStake(stake) then return "stake" end
    if database().readonly then return "readonly" end
    if not addon.Utility.IsSafeName(myName) then return "name" end
    if checkFunds and addon.Wallet then return addon.Wallet.FundsRefusal(myName, stake) end
    return nil
end
Games.Refusal = refusal

-- Stores one play of `gameKey` in my record (a copy, committed with a new rev). The caller has checked `refusal`.
---@param myName string
---@param gameKey GameKey
---@param entry GameFlip
---@param now integer
local function record(myName, gameKey, entry, now)
    local previousRecord = database().games[myName]
    local gameRecord = previousRecord and addon.Utility.DeepCopy(previousRecord) or emptyRecord(myName)
    local field = Games.KINDS[gameKey].field
    if field then gameRecord[field] = gameRecord[field] or emptySection() end
    applyPlay(Games.Section(gameRecord, gameKey), entry)
    gameRecord.rev = math.max(now, (previousRecord and previousRecord.rev or 0) + 1)
    database().games[myName] = gameRecord
end

-- "run" while a survivor stake of mine is pending (a run in progress, or one a /reload left open): the coin flip and
-- the slots wait, so the daily win limit left at the start of a run cannot shrink during it. Free play never waits.
---@param myName string|nil
---@return "run"|nil
function Games.RunRefusal(myName)
    if addon.Wallet.PendingStake(myName) > 0 then return "run" end
    return nil
end

-- One coin flip against the house. The outcome is decided AND stored here, before any animation (a /reload cannot lose
-- or re-roll it). The record keeps the real result; the money pool gets it cut to the daily win limit left
-- (result.paid). Stake 0 is free play: the outcome is drawn and nothing is stored. Returns the result, or nil and the
-- refusal reason.
---@param myName string|nil
---@param stake any copper, 0 (free play) or 1..MAXIMUM_STAKE
---@param pick any "H" or "T"
---@param now integer server time
---@param randomFunction fun(): number in [0, 1)
---@return FlipResult|nil
---@return FlipRefusal|nil
function Games.Flip(myName, stake, pick, now, randomFunction)
    if stake ~= 0 and not Games.IsStake(stake) then return nil, "stake" end
    if pick ~= "H" and pick ~= "T" then return nil, "pick" end
    local free = stake == 0
    if not free then
        local refused = refusal(myName, stake, true) or Games.RunRefusal(myName)
        if refused then return nil, refused end
    end
    local outcome = randomFunction() < 0.5 and "H" or "T"
    local won = outcome == pick
    if free then
        addon.Boards.NoteFlip(myName, won, now)
        return { outcome = outcome, won = won, stake = 0, net = 0, paid = 0, free = true }
    end
    record(myName, "coin", { c = stake, r = won and "W" or "L", t = now }, now)
    addon.Boards.NoteFlip(myName, won, now)
    local net = won and stake or -stake
    local paid = addon.Wallet.BookCasino(myName, net, now, "coin")
    return { outcome = outcome, won = won, stake = stake, net = net, paid = paid }
end

-- Stores a play of another game whose outcome the caller decided (Slots.Spin, Survivor) and books it against the daily
-- win limit. net: -stake, or minimumWinNet..factor*stake. Returns true and what the money pool got (the net, a win cut
-- to the daily limit left), or false and the refusal.
---@param myName string|nil
---@param gameKey GameKey
---@param stake any copper
---@param net integer
---@param now integer
---@param usedItem? boolean
---@return boolean stored
---@return FlipRefusal|nil
---@return integer|nil paid
function Games.RecordPlay(myName, gameKey, stake, net, now, usedItem)
    local refused = refusal(myName, stake)
    if refused then return false, refused end
    local entry = sanitizeEntry({ c = stake, n = net, t = now, it = usedItem and 1 or nil }, gameKey, math.huge)
    if gameKey == "coin" or gameKey == "legacySurvivor" or not entry then
        error("invalid play for " .. tostring(gameKey) .. ": net " .. tostring(net))
    end
    record(myName, gameKey, entry, now)
    return true, nil, addon.Wallet.BookCasino(myName, net, now, gameKey)
end

local NON_PLAY_SECTIONS = { caught = true, arena = true, runner = true, lanes = true, boards = true, challenges = true }

-- Replaces one non-play section of my record ("caught", "arena", "runner", "lanes", "boards" or "challenges") and
-- commits a new rev.
-- Returns true when stored.
---@param myName string
---@param key "caught"|"arena"|"runner"|"lanes"|"boards"|"challenges"
---@param section table
---@param now integer
---@return boolean
function Games.SetSection(myName, key, section, now)
    if database().readonly or not addon.Utility.IsSafeName(myName) or not NON_PLAY_SECTIONS[key] then return false end
    local previousRecord = database().games[myName]
    local gameRecord = previousRecord and addon.Utility.DeepCopy(previousRecord) or emptyRecord(myName)
    gameRecord[key] = section
    gameRecord.rev = math.max(now, (previousRecord and previousRecord.rev or 0) + 1)
    database().games[myName] = gameRecord
    return true
end

------------------------------------------------------------------ simulated players (dev only)

-- Fills Games.simulated with `count` fake records "Sim<i>-Test" (0 clears). Never stored in the db, never sent:
-- Get/Mine/Put only see the db, so Sync can never answer with a simulated record.
---@param count integer
---@param now integer
---@param randomFunction fun(): number
---@return integer count of simulated records
function Games.Simulate(count, now, randomFunction)
    Games.simulated = {}
    count = addon.Utility.Clamp(math.floor(tonumber(count) or 0), 0, 50)
    for index = 1, count do
        local playerName = "Sim" .. index .. "-Test"
        local gameRecord = emptyRecord(playerName)
        for _, gameKey in ipairs(Games.ORDER) do
            local field = Games.KINDS[gameKey].field
            if field then gameRecord[field] = emptySection() end
        end
        for _, gameKey in ipairs(Games.ORDER) do
            local section = Games.Section(gameRecord, gameKey)
            local playCount = 1 + math.floor(randomFunction() * 25)
            for playIndex = playCount, 1, -1 do
                local stake = (1 + math.floor(randomFunction() ^ 3 * 5000)) * Games.COIN
                -- spread the plays over the last three weeks
                local playTime = now - math.floor(playIndex * 21 * SECONDS_PER_DAY / playCount * randomFunction())
                local entry
                if gameKey == "coin" then
                    entry = { c = stake, r = randomFunction() < 0.5 and "W" or "L", t = playTime }
                else
                    local roll = randomFunction()
                    local factor = math.min(Games.KINDS[gameKey].maximumWinFactor, 1 + math.floor(roll * 40))
                    entry = { c = stake, n = roll < 0.25 and stake * factor or -stake, t = playTime }
                end
                applyPlay(section, entry)
            end
            table.sort(section.recent, function(left, right) return left.t > right.t end)
        end
        gameRecord.rev = now
        Games.simulated[playerName] = gameRecord
    end
    return count
end

-- The stored records to show and rank: all but those of this account's other characters that are not in the current
-- guild roster (kept for their own balance while they play in another guild; unknown roster: not shown).
---@return table<string, GameRecord>
function Games.StoredRecords()
    local Store = addon.Store
    local rosterNames, myName = Store.rosterNames, Store.db.me
    local records = {}
    for playerName, gameRecord in pairs(database().games) do
        if playerName == myName or not Store.IsOwnCharacter(playerName) or (rosterNames and rosterNames[playerName]) then
            records[playerName] = gameRecord
        end
    end
    return records
end

-- Every record to show: the stored ones (Games.StoredRecords) plus the simulated ones (simulated never shadow a real
-- player).
---@return table<string, GameRecord>
function Games.AllRecords()
    local records = {}
    for playerName, gameRecord in pairs(Games.simulated) do records[playerName] = gameRecord end
    for playerName, gameRecord in pairs(Games.StoredRecords()) do records[playerName] = gameRecord end
    return records
end
