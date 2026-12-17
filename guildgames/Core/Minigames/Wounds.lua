local addonName, addon = ...

-- Companion wounds between NPC duels. Pure: a companion keeps the health it ends an NPC duel with, as a share of its
-- maximum (`hpPct`, 0..100; nil = full), and starts its next NPC duel with it. It recovers RegenPerHour() percent per
-- hour of active time (AzeCaught's clock, caught.activeSeconds) while all four needs are in their ok zone; at 0 it is
-- fainted and only healing brings it back. `hpAt` is the clock when the share was last settled: the recovery since
-- then is counted on reading, judged by the needs as they are now (a resting companion's needs are frozen, so it
-- recovers by the needs it went to rest with). Guild duels and the arena never read or write any of this.
---@class WoundsModule
local Wounds = {}
addon.Wounds = Wounds

Wounds.REGEN_PER_HOUR = 25
Wounds.FULL = 100
Wounds.HEALTHY = 60     -- the bars mark this share
Wounds.LOW = 25         -- and this one
local SECONDS_PER_HOUR = 3600

---@return number
local function clock() return tonumber(addon.AzeCaught.State().activeSeconds) or 0 end

-- The recovery rate now, percent per hour: REGEN_PER_HOUR, twice that while a Field Surgeon's Satchel is worn.
---@return number
function Wounds.RegenPerHour()
    local rate = Wounds.REGEN_PER_HOUR
    if addon.Items.TrinketActive("fastMend") then rate = rate * 2 end
    return rate
end

-- True when all four needs of `companion` are in their ok zone (its own thresholds).
---@param companion CompanionState
---@return boolean
function Wounds.NeedsOk(companion)
    for _, need in ipairs(addon.AzeCaught.NEEDS) do
        if addon.AzeCaught.ZoneOf(companion, need) ~= "ok" then return false end
    end
    return true
end

-- The health share of `companion` now (0..100), with the recovery since it was last settled.
---@param companion table|nil
---@param now? number the active clock (default caught.activeSeconds)
---@return number
function Wounds.Pct(companion, now)
    if type(companion) ~= "table" or type(companion.hpPct) ~= "number" then return Wounds.FULL end
    local pct = companion.hpPct
    if pct <= 0 then return 0 end
    local elapsed = math.max(0, (now or clock()) - (tonumber(companion.hpAt) or 0))
    if elapsed > 0 and Wounds.NeedsOk(companion) then pct = pct + Wounds.RegenPerHour() * elapsed / SECONDS_PER_HOUR end
    return math.min(Wounds.FULL, pct)
end

-- Stores `pct` as the companion's share from now on (100 or more: full, the fields go away).
---@param companion table
---@param pct number
---@param now? number
function Wounds.Set(companion, pct, now)
    pct = tonumber(pct) or Wounds.FULL
    if pct ~= pct then pct = Wounds.FULL end
    if pct >= Wounds.FULL then companion.hpPct, companion.hpAt = nil, nil return end
    companion.hpPct, companion.hpAt = math.max(0, pct), now or clock()
end

-- Folds the recovery so far into the stored share (before the needs change: a tick, going to rest, waking up).
---@param companion table
---@param now? number
function Wounds.Settle(companion, now)
    if type(companion) ~= "table" or companion.hpPct == nil then return end
    Wounds.Set(companion, Wounds.Pct(companion, now), now)
end

---@param companion table|nil
---@param now? number
---@return boolean
function Wounds.IsFainted(companion, now) return Wounds.Pct(companion, now) <= 0 end

---@alias WoundState "full"|"recovering"|"paused"|"fainted"

---@param companion table|nil
---@param now? number
---@return WoundState
function Wounds.State(companion, now)
    local pct = Wounds.Pct(companion, now)
    if pct >= Wounds.FULL then return "full" end
    if pct <= 0 then return "fainted" end
    return Wounds.NeedsOk(companion) and "recovering" or "paused"
end

-- The duel health of a fighter with maximum `maximum` at share `pct`: rounded, at least 1 above 0.
---@param pct number|nil nil: full
---@param maximum number
---@return integer
function Wounds.StartHealth(pct, maximum)
    if pct == nil or pct >= Wounds.FULL then return maximum end
    if pct <= 0 then return 0 end
    return math.min(maximum, math.max(1, math.floor(maximum * pct / 100 + 0.5)))
end

-- The start shares of my team (`uids` in fighting order) for Duel.New: { [index] = pct } for the wounded only.
---@param uids string[]
---@param now? number
---@return table<integer, number>
function Wounds.StartShares(uids, now)
    local shares = {}
    for index, uid in ipairs(uids or {}) do
        local pct = Wounds.Pct(addon.AzeCaught.Companion(uid), now)
        if pct < Wounds.FULL then shares[index] = pct end
    end
    return shares
end

-- After an NPC duel with a winner: every companion of mine that fought (`uids`, the same order as `duelists`) keeps
-- its remaining share. A uid no longer on the roster is skipped. Returns how many were stored.
---@param uids string[]
---@param duelists Duelist[]
---@param now? number
---@return integer
function Wounds.AfterDuel(uids, duelists, now)
    local stored = 0
    if type(uids) ~= "table" or type(duelists) ~= "table" then return 0 end
    for index, uid in ipairs(uids) do
        local companion, duelist = addon.AzeCaught.Companion(uid), duelists[index]
        if companion and type(duelist) == "table" and tonumber(duelist.mhp) and duelist.mhp > 0 then
            local pct = 100 * math.max(0, tonumber(duelist.hp) or 0) / duelist.mhp
            -- a fighter left with any health keeps at least the smallest share that still rounds to 1 hp
            if pct > 0 then pct = math.max(pct, 0.01) end
            Wounds.Set(companion, pct, now)
            stored = stored + 1
        end
    end
    return stored
end

-- Heals `amount` percent (not a fainted companion: that needs Revive). Returns the share gained (0: nothing to do).
---@param companion table
---@param amount number
---@param now? number
---@return number gained
function Wounds.Heal(companion, amount, now)
    local before = Wounds.Pct(companion, now)
    if before <= 0 or before >= Wounds.FULL then return 0 end
    Wounds.Set(companion, before + amount, now)
    return Wounds.Pct(companion, now) - before
end

-- Brings a fainted companion back to `pct`. Returns true when it was fainted.
---@param companion table
---@param pct number
---@param now? number
---@return boolean
function Wounds.Revive(companion, pct, now)
    if not Wounds.IsFainted(companion, now) then return false end
    Wounds.Set(companion, pct, now)
    return true
end

-- Heals every companion of `roster` to full. Returns the healed ones (most wounded first, fainted first of all).
---@param roster table[]
---@param now? number
---@return table[] healed { companion, pct } with the share it had
function Wounds.HealAll(roster, now)
    local healed = {}
    for _, companion in ipairs(roster or {}) do
        local pct = Wounds.Pct(companion, now)
        if pct < Wounds.FULL then
            healed[#healed + 1] = { companion = companion, pct = pct }
            Wounds.Set(companion, Wounds.FULL, now)
        end
    end
    table.sort(healed, function(left, right) return left.pct < right.pct end)
    return healed
end

-- Counts for the roster: how many can fight NPCs, how many are wounded, how many fainted.
---@param roster table[]
---@param now? number
---@return { ready: integer, wounded: integer, fainted: integer }
function Wounds.Summary(roster, now)
    local summary = { ready = 0, wounded = 0, fainted = 0 }
    for _, companion in ipairs(roster or {}) do
        local pct = Wounds.Pct(companion, now)
        if pct <= 0 then summary.fainted = summary.fainted + 1 else summary.ready = summary.ready + 1 end
        if pct < Wounds.FULL then summary.wounded = summary.wounded + 1 end
    end
    return summary
end

-- Cleans the stored fields of a loaded companion into `clean` (dropped when broken).
---@param companion table the loaded data
---@param clean table the sanitized companion
function Wounds.CleanInto(companion, clean)
    local pct, at = companion.hpPct, companion.hpAt
    if not (addon.Utility.IsFinite(pct) and pct >= 0 and pct < Wounds.FULL) then return end
    clean.hpPct = pct
    clean.hpAt = addon.Utility.IsFinite(at) and at >= 0 and at or 0
end
