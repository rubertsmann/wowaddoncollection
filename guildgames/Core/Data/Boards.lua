local addonName, addon = ...

-- Guild boards: every game keeps one best value per member per day and per week, and the top 3 of the guild get
-- AzeCoin when a period ends. Pure Lua.
--
--   board     what counts                                  fed by
--   dash      longest Companion Dash run (m)                Runner.Finish
--   survivor  longest Survivor run (seconds survived)       Survivor.Settle
--   subway    longest Companion Surfer run (m)                 LaneRunner.Finish
--   coin      longest coin flip win streak                  Games.Flip (Boards.NoteFlip)
--   lever     highest multiplier on one slot spin           Slots.Spin
--   tlevel    highest companion TLevel                      AzeCaught.NotePeak
--
-- A free play counts like a staked one. My bests live in my game record's `boards` section (protocol 2.1, one table
-- per board: period key -> best), so every member ranks the same values; 2.0 peers drop the unknown section. Period
-- keys: "D<days since 1970>" for a UTC day, "YYYY-Www" (Games.PeriodKey) for an ISO week.
--
-- Payout: each client pays itself (like the weekly TLevel payout before): for every ended period I hold a best in, my
-- rank among the records I hold is looked up once, PAY_DELAY after the period ended (late syncs of the last minutes
-- arrive first), and ranks 1-3 earn REWARDS. Paid periods are remembered in db.caught.boards.paid (local only), so a
-- /reload or a second login never pays twice. Two members holding different records may rank differently: each pays
-- itself by its own view.
---@class BoardsModule
local Boards = {}
addon.Boards = Boards

local SECONDS_PER_DAY = 86400
local COIN = 10000   -- Games.COIN

Boards.MAXIMUM_DAYS = 8          -- newest day keys kept per board (a member offline a week is still paid)
Boards.MAXIMUM_WEEKS = 3         -- newest week keys kept per board
Boards.PAY_DELAY = 600           -- seconds after a period ends before it is paid
Boards.PAID_DAYS = 30            -- paid marks older than this are dropped
Boards.REWARDS = { day = { 60 * COIN, 40 * COIN, 25 * COIN }, week = { 300 * COIN, 200 * COIN, 120 * COIN } }

---@class BoardKind
---@field id string
---@field name string display name (a Text key)
---@field maximum integer highest valid value
---@field unit "meters"|"seconds"|"streak"|"multiplier"|"level"

---@type BoardKind[] display order
Boards.LIST = {
    { id = "dash", name = "Companion Dash", maximum = 1000000, unit = "meters" },
    { id = "survivor", name = "Companion Survivor", maximum = SECONDS_PER_DAY, unit = "seconds" },
    { id = "subway", name = "Companion Surfer", maximum = 1000000, unit = "meters" },
    { id = "coin", name = "Coin flip", maximum = 1000000, unit = "streak" },
    { id = "lever", name = "Slots", maximum = 375, unit = "multiplier" },
    { id = "tlevel", name = "TLevel", maximum = 2000000, unit = "level" },
}
---@type table<string, BoardKind>
Boards.BY_ID = {}
for _, kind in ipairs(Boards.LIST) do Boards.BY_ID[kind.id] = kind end

------------------------------------------------------------------ periods

---@param now integer
---@return string
function Boards.DayKey(now) return "D" .. math.floor((tonumber(now) or 0) / SECONDS_PER_DAY) end

---@param now integer
---@return string
function Boards.WeekKey(now) return addon.Games.PeriodKey(now) end

---@param periodKey any
---@return "day"|"week"|nil
function Boards.PeriodKind(periodKey)
    if type(periodKey) ~= "string" then return nil end
    local day = periodKey:match("^D(%d+)$")
    if day and #day <= 7 then return "day" end
    if addon.Games.IsPeriodKey(periodKey) then return "week" end
    return nil
end

-- The current key of the period kind.
---@param kind "day"|"week"
---@param now integer
---@return string
function Boards.CurrentKey(kind, now) return kind == "day" and Boards.DayKey(now) or Boards.WeekKey(now) end

-- true when `periodKey` ended at least PAY_DELAY before `now`.
---@param periodKey string
---@param now integer
---@return boolean
function Boards.Ended(periodKey, now)
    local kind = Boards.PeriodKind(periodKey)
    if kind == "day" then
        local day = tonumber(periodKey:sub(2))
        return (day + 1) * SECONDS_PER_DAY + Boards.PAY_DELAY <= now
    elseif kind == "week" then
        return periodKey < Boards.WeekKey(now - Boards.PAY_DELAY)
    end
    return false
end

------------------------------------------------------------------ validation (network and persisted data)

-- keeps the newest MAXIMUM_DAYS day keys and MAXIMUM_WEEKS week keys (in place)
---@param periods table<string, integer>
local function prune(periods)
    local days, weeks = {}, {}
    for periodKey in pairs(periods) do
        if Boards.PeriodKind(periodKey) == "day" then days[#days + 1] = tonumber(periodKey:sub(2))
        else weeks[#weeks + 1] = periodKey end
    end
    table.sort(days, function(left, right) return left > right end)
    table.sort(weeks, function(left, right) return left > right end)
    for index = Boards.MAXIMUM_DAYS + 1, #days do periods["D" .. days[index]] = nil end
    for index = Boards.MAXIMUM_WEEKS + 1, #weeks do periods[weeks[index]] = nil end
end

-- A clean copy of a boards section (mine or a peer's), or nil when it is not a table. Unknown boards (a newer minor)
-- are skipped; a board with any bad entry is dropped alone. `horizon` bounds the period keys (no future periods).
---@param section any
---@param horizon number
---@return table|nil
function Boards.SanitizeSection(section, horizon)
    if type(section) ~= "table" then return nil end
    local SafeInteger = addon.Utility.SafeInteger
    local latestDay = horizon ~= math.huge and math.floor(horizon / SECONDS_PER_DAY) or math.huge
    local latestWeek = horizon ~= math.huge and addon.Games.PeriodKey(horizon) or nil
    local clean = {}
    for boardID, periods in pairs(section) do
        local kind = Boards.BY_ID[boardID]
        if kind then
            local board, count, valid = {}, 0, type(periods) == "table"
            for periodKey, value in pairs(valid and periods or {}) do
                count = count + 1
                local periodKind = Boards.PeriodKind(periodKey)
                local best = SafeInteger(value, 1, kind.maximum)
                if not periodKind or not best or count > Boards.MAXIMUM_DAYS + Boards.MAXIMUM_WEEKS
                    or (periodKind == "day" and tonumber(periodKey:sub(2)) > latestDay)
                    or (periodKind == "week" and latestWeek and periodKey > latestWeek) then
                    valid = false
                    break
                end
                board[periodKey] = best
            end
            if valid and count > 0 then clean[boardID] = board end
        end
    end
    return clean
end

------------------------------------------------------------------ local state

---@class BoardsState
---@field streak integer current coin flip win streak
---@field paid table<string, integer> "board:periodKey" -> server day it was settled

---@return BoardsState
function Boards.State()
    local caught = addon.AzeCaught.State()
    if type(caught.boards) ~= "table" then caught.boards = {} end
    local state = caught.boards
    if type(state.streak) ~= "number" then state.streak = 0 end
    if type(state.paid) ~= "table" then state.paid = {} end
    return state
end

-- Re-validates the persisted state (SavedVariables are untrusted on load). Returns true when it had to be repaired.
---@param caught table
---@return boolean
function Boards.SanitizePersisted(caught)
    local saved = caught.boards
    if saved == nil then return false end
    local SafeInteger = addon.Utility.SafeInteger
    local clean = { streak = type(saved) == "table" and SafeInteger(saved.streak, 0, 1000000) or 0, paid = {} }
    local repaired = type(saved) ~= "table" or clean.streak ~= saved.streak
    for key, day in pairs(type(saved) == "table" and type(saved.paid) == "table" and saved.paid or {}) do
        local boardID, periodKey
        if type(key) == "string" then boardID, periodKey = key:match("^(%a+):(.+)$") end
        if boardID and Boards.BY_ID[boardID] and Boards.PeriodKind(periodKey) and SafeInteger(day, 0, 10000000) then
            clean.paid[key] = day
        else
            repaired = true
        end
    end
    caught.boards = clean
    return repaired
end

------------------------------------------------------------------ submitting my results

-- My bests per board from my record (an empty table when none).
---@param myName string|nil
---@return table<string, table<string, integer>>
function Boards.Mine(myName)
    local gameRecord = myName and addon.Games.Get(myName)
    return type(gameRecord) == "table" and type(gameRecord.boards) == "table" and gameRecord.boards or {}
end

-- Notes `value` on `boardID` for today and this week; stores a new record revision only when it beats a best. Returns
-- true when a best was raised.
---@param myName string|nil
---@param boardID string
---@param value any
---@param now integer
---@return boolean
function Boards.Submit(myName, boardID, value, now)
    local kind = Boards.BY_ID[boardID]
    if not kind or not addon.Utility.IsSafeName(myName) or addon.Store.db.readonly then return false end
    value = math.floor(tonumber(value) or 0)
    if value < 1 then return false end
    value = math.min(value, kind.maximum)
    local section = addon.Utility.DeepCopy(Boards.Mine(myName))
    local board = section[boardID] or {}
    section[boardID] = board
    local raised = false
    for _, periodKey in ipairs({ Boards.DayKey(now), Boards.WeekKey(now) }) do
        if value > (board[periodKey] or 0) then board[periodKey], raised = value, true end
    end
    if not raised then return false end
    prune(board)
    return addon.Games.SetSection(myName, "boards", section, now)
end

-- A coin flip was played (free or staked): the streak grows on a win and starts over on a loss.
---@param myName string|nil
---@param won boolean
---@param now integer
function Boards.NoteFlip(myName, won, now)
    if addon.Store.db.readonly then return end
    local state = Boards.State()
    state.streak = won and math.min(1000000, state.streak + 1) or 0
    if won then Boards.Submit(myName, "coin", state.streak, now) end
end

------------------------------------------------------------------ ranking

---@class BoardRow
---@field rank integer
---@field name string escaped
---@field nameRaw string
---@field value integer
---@field mine boolean

-- Every member with a positive value (`valueOf(gameRecord)`), highest first (ties: name).
---@param records table<string, GameRecord>
---@param valueOf fun(gameRecord: table): number|nil
---@param myName string|nil
---@return BoardRow[]
function Boards.RankRows(records, valueOf, myName)
    local rows = {}
    for playerName, gameRecord in pairs(records or {}) do
        local value = type(gameRecord) == "table" and valueOf(gameRecord) or nil
        if type(value) == "number" and value > 0 then
            rows[#rows + 1] = { name = addon.Utility.Escape(playerName), nameRaw = playerName, value = value, mine = playerName == myName }
        end
    end
    table.sort(rows, function(left, right)
        if left.value ~= right.value then return left.value > right.value end
        return left.nameRaw < right.nameRaw
    end)
    for index, row in ipairs(rows) do row.rank = index end
    return rows
end

-- Every member's best on `boardID` in `periodKey`, highest first (ties: name).
---@param records table<string, GameRecord>
---@param boardID string
---@param periodKey string
---@param myName string|nil
---@return BoardRow[]
function Boards.Ranking(records, boardID, periodKey, myName)
    return Boards.RankRows(records, function(gameRecord)
        local board = type(gameRecord.boards) == "table" and gameRecord.boards[boardID]
        return type(board) == "table" and board[periodKey] or nil
    end, myName)
end

-- The reward of `rank` in a period of `kind` (0 below the podium).
---@param kind "day"|"week"
---@param rank integer|nil
---@return integer base units
function Boards.Reward(kind, rank) return rank and Boards.REWARDS[kind][rank] or 0 end

------------------------------------------------------------------ payout

---@class BoardPayment
---@field board string
---@field period string
---@field kind "day"|"week"
---@field rank integer|nil
---@field amount integer base units (0: not on the podium)

-- Settles every ended period of every board I hold a best in, once: ranks 1-3 earn REWARDS (ledger kind "board").
-- Returns the settled periods (amount 0 below the podium).
---@param myName string|nil
---@param records table<string, GameRecord>
---@param now integer
---@return BoardPayment[]
function Boards.Payout(myName, records, now)
    local payments = {}
    if addon.Store.db.readonly or not addon.Utility.IsSafeName(myName) then return payments end
    local state = Boards.State()
    local today = math.floor(now / SECONDS_PER_DAY)
    for _, boardKind in ipairs(Boards.LIST) do
        local mine = Boards.Mine(myName)[boardKind.id]
        local periodKeys = addon.Utility.SortedKeys(type(mine) == "table" and mine or {})
        for _, periodKey in ipairs(periodKeys) do
            local paidKey = boardKind.id .. ":" .. periodKey
            if state.paid[paidKey] == nil and Boards.Ended(periodKey, now) then
                state.paid[paidKey] = today
                local kind = Boards.PeriodKind(periodKey)
                local rank
                for _, row in ipairs(Boards.Ranking(records, boardKind.id, periodKey, myName)) do
                    if row.mine then rank = row.rank break end
                end
                local amount = Boards.Reward(kind, rank)
                if amount > 0 then
                    addon.Wallet.Earn(myName, amount, "board", now, boardKind.id .. " " .. periodKey .. " #" .. rank)
                end
                addon.AzeCaught.Journal("INFORMATION", "board.payout", "a board period was settled",
                    { board = boardKind.id, period = periodKey, rank = rank, amount = amount })
                payments[#payments + 1] = { board = boardKind.id, period = periodKey, kind = kind, rank = rank, amount = amount }
            end
        end
    end
    for key, day in pairs(state.paid) do
        if today - day > Boards.PAID_DAYS then state.paid[key] = nil end
    end
    return payments
end
