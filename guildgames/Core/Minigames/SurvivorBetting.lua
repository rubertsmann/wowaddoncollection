local addonName, addon = ...

-- Survivor betting and storage (hand-written; the rules in Survivor.lua are generated from guildgames/survivor).
--
-- Every run is endless. The payout rises with the time survived (Survivor.PercentAt): nothing before 1:00, then 105% of
-- the stake (stake included, at least 1 AzeCoin more), rising linearly by PAYOUT_STEP percent per minute in whole
-- percent steps up to MAXIMUM_PERCENT at MAXIMUM_SECONDS. The run goes on after that (the guild board counts the
-- seconds) until the tower falls or the player cashes out (the Give up button); either way the percent reached is paid.
-- A run is a game of skill (the item picks), so it cannot be decided before it is played like the coin flip: instead
-- the stake is marked PENDING in the saved data when the run starts, and the reached percent is kept in that mark (pct).
-- A /reload or logout mid-run then books what was reached, no more (Survivor.ResolvePending, at login).
--
-- Stake 0 is free play: the run is played, nothing is marked pending, stored or paid. Every win goes through the daily
-- win limit of the money pool (Wallet.BookCasino, via Games.RecordPlay).

local Survivor = addon.Survivor

-- The net of a won run: what `pct` percent pays above the stake, in whole AzeCoin, at least 1 AzeCoin (a win must net
-- something, or peers would reject the record entry).
---@param stake integer
---@param pct integer > 100
---@return integer
function Survivor.WinNet(stake, pct)
    return math.max(addon.Games.COIN, addon.Games.WholeCoins(stake * (pct - 100) / 100))
end

-- A pending mark written before the percent payouts carries `factor` (2, 4, ... 64 = the endless minute reached as a
-- power of two): the percent of the same minute today (the curve is unchanged up to 6:00).
---@param factor integer
---@return integer pct
local function percentOfOldFactor(factor)
    local minutes = 0
    while 2 ^ (minutes + 1) <= factor do minutes = minutes + 1 end
    return Survivor.PercentAt(minutes * 60)
end

-- the bound character's state: the pending stake mark lives there
local function settings() return addon.Store.Character() end

-- A new whole percent reached by a run raises its pending mark (a reload pays what was reached). The rules call it.
---@param run SurvivorRun
---@param pct integer
function Survivor.OnPercent(run, pct)
    local pending = settings().survivorPending
    if run.stake > 0 and type(pending) == "table" and pending.name == run.name then pending.pct = pct end
end

-- The payout in percent if the run ended now (Survivor.PercentAt of the time survived).
---@param run SurvivorRun
---@return integer
function Survivor.Percent(run)
    return Survivor.PercentAt(run.time)
end

-- The net of a run if it ended now: a payout above 100% nets Survivor.WinNet, anything else loses the stake. 0 in free
-- play.
---@param run SurvivorRun
---@return integer
function Survivor.Net(run)
    if run.stake == 0 then return 0 end
    local pct = Survivor.Percent(run)
    return pct > 100 and Survivor.WinNet(run.stake, pct) or -run.stake
end

-- Starts a run: checks the stake like every play, then books it as PENDING (so leaving mid-run still loses it). Stake 0
-- starts a free run: no checks, nothing pending. Returns the run, or nil and the refusal.
---@param myName string|nil
---@param stake any copper, 0 (free play) or 1..Games.MAXIMUM_STAKE
---@param now integer
---@param randomFunction fun(): number
---@return SurvivorRun|nil
---@return FlipRefusal|nil
function Survivor.Begin(myName, stake, now, randomFunction)
    Survivor.ResolvePending(now)   -- a run left open by a crash is booked before the next one starts (and before the funds check)
    if stake == 0 then return Survivor.NewRun(myName, 0, randomFunction) end
    local refused = addon.Games.Refusal(myName, stake, true)
    if refused then return nil, refused end
    settings().survivorPending = { name = myName, c = stake, t = now }
    return Survivor.NewRun(myName, stake, randomFunction)
end

-- Books the end of a run (Survivor.Net: the percent reached, or the stake lost before 1:00) and clears the pending mark. Returns the signed net
-- in copper (the record's value) and what the money pool got (a win cut to the daily limit left); 0, 0 in free play.
---@param run SurvivorRun
---@param now integer
---@return integer net
---@return integer paid
function Survivor.Settle(run, now)
    run.finished = run.finished or "lost"
    local net = Survivor.Net(run)
    run.net, run.paid = net, 0
    if run.practice then return 0, 0 end   -- a run a developer command prepared: no board value, nothing paid
    addon.Boards.Submit(run.name, "survivor", math.floor(run.time or 0), now)
    if run.stake == 0 then return 0, 0 end
    settings().survivorPending = nil
    local stored, _, paid = addon.Games.RecordPlay(run.name, "survivor", run.stake, net, now, run.bombed)
    run.paid = stored and paid or 0
    return net, run.paid
end

-- A run that was still pending (the game was closed or reloaded mid-run) is booked at the percent it had reached, or as
-- lost before 1:00 (a mark written before the percent payouts carries `factor` and is converted). Returns
-- true when one was booked.
---@param now integer
---@return boolean
function Survivor.ResolvePending(now)
    local character = addon.Store.Character()
    local pending = character.survivorPending
    if pending == nil then return false end
    character.survivorPending = nil
    if type(pending) ~= "table" or addon.Store.db.readonly then return false end
    local stake = addon.Utility.SafeInteger(pending.c, 1, addon.Games.MAXIMUM_STAKE)
    if not stake or not addon.Utility.IsSafeName(pending.name) then return false end
    local pct = addon.Utility.SafeInteger(pending.pct, 101, Survivor.MAXIMUM_PERCENT)
    if not pct then
        local factor = addon.Utility.SafeInteger(pending.factor, 2, addon.Games.SURVIVOR_MAXIMUM_FACTOR)
        pct = factor and percentOfOldFactor(factor) or nil
    end
    local stored = addon.Games.RecordPlay(pending.name, "survivor", stake, pct and Survivor.WinNet(stake, pct) or -stake, now)
    return stored and true or false
end
