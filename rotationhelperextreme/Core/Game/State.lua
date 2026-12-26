-- Gathers the facts of one moment for the rule engine (Rules), feeding live aura reads into the Tracker.
local _, addon = ...

local State = {}
addon.State = State

local COMBAT_SOURCES = 3   -- InCombatLockdown, UnitAffectingCombat, PLAYER_REGEN_* events

local GROUP_UNITS = { "player", "party1", "party2", "party3", "party4" }
-- condition kinds about the player's buff on another unit, and that unit
local ON_UNIT = { targetmybuff = "target", focusmybuff = "focus" }

local keyCache = {}

---@param profile table
---@return table<string, boolean> kinds the rules' conditions use
local function kindsUsed(profile)
    local kinds = {}
    for _, rule in ipairs(profile.rules or {}) do
        for _, condition in ipairs(rule.conditions or {}) do kinds[condition.kind] = true end
    end
    return kinds
end

-- Every spell a profile refers to (rule spells and condition spells), and the auras its conditions ask about.
---@param profile table
---@return number[] spellIds
---@return table[] auras { kind, spellId }
local function referenced(profile)
    local spellIds, seen, auras = {}, {}, {}
    local function add(spellId)
        if spellId and not seen[spellId] then seen[spellId] = true; spellIds[#spellIds + 1] = spellId end
    end
    for _, rule in ipairs(profile.rules or {}) do
        add(rule.spell)
        for _, condition in ipairs(rule.conditions or {}) do
            local spellId = condition.spell or rule.spell
            add(spellId)
            local kind = condition.kind
            if kind == "buff" or kind == "debuff" or ON_UNIT[kind] then auras[#auras + 1] = { kind, spellId } end
        end
    end
    return spellIds, auras
end

---@param profile table
---@param tracker table
---@param now number
---@param regenCombat boolean|nil combat as the PLAYER_REGEN_* events last said
---@param hideAuras boolean|nil test mode: treat auras as hidden, as in combat
---@return table facts
function State.Facts(profile, tracker, now, regenCombat, hideAuras)
    local Api, Tracker = addon.Api, addon.Tracker
    local lockdown, affecting = Api.CombatFlags()
    local inCombat = addon.Tally.AnyTrue({ lockdown, affecting, regenCombat }, COMBAT_SOURCES)
    local readable = Api.AurasReadable(inCombat) and not hideAuras
    local hasTarget, canAttack = Api.Target()
    local facts = { now = now, inCombat = inCombat, aurasReadable = readable, hasTarget = hasTarget,
        canAttack = canAttack, hideAuras = hideAuras, spells = {}, totems = {}, names = {}, durations = addon.Store.Durations() }
    for slot = 1, #addon.Store.TOTEM_SLOTS do facts.totems[slot] = Api.TotemTimeLeft(slot) end
    if hasTarget then facts.targetCasting = Api.TargetCasting() end
    local wantedKinds = kindsUsed(profile)
    facts.unitNames = {}
    for kind, unit in pairs(ON_UNIT) do
        if wantedKinds[kind] then facts.unitNames[unit] = Api.UnitName(unit) end
    end
    if readable then
        local wanted = wantedKinds
        if wanted.groupdebuff then facts.groupDebuffTypes = Api.AuraTypes(GROUP_UNITS, "HARMFUL") end
        if wanted.targetbuff and hasTarget then facts.targetBuffTypes = Api.AuraTypes({ "target" }, "HELPFUL") end
    end

    local spellIds, auras = referenced(profile)
    for _, spellId in ipairs(spellIds) do
        facts.spells[spellId] = Api.SpellFacts(spellId, now)
        facts.names[spellId] = Api.SpellName(spellId)
    end
    if readable then
        for _, aura in ipairs(auras) do
            local kind, name = aura[1], facts.names[aura[2]]
            local unit = ON_UNIT[kind]
            if unit then
                local unitName = facts.unitNames[unit]
                if name and unitName then
                    local key = Tracker.Key(Tracker.OnKind(unitName), name)
                    local status, read = Api.AuraOn(unit, name, "HELPFUL|PLAYER")
                    if status == "ok" then
                        Tracker.Live(tracker, key, read, now)
                        addon.Store.LearnDuration("hot:" .. name, read.duration)
                    elseif status == "none" then
                        Tracker.Live(tracker, key, nil, now)
                    end
                end
            elseif name and (kind == "buff" or hasTarget) then
                local key = Tracker.Key(kind, name)
                local status, read = Api.Aura(kind, name)
                if status == "ok" then
                    Tracker.Live(tracker, key, read, now)
                    addon.Store.LearnDuration(key, read.duration)
                elseif status == "none" then
                    Tracker.Live(tracker, key, nil, now)
                end
            end
        end
    end
    facts.aura = function(kind, name, duration) return Tracker.State(tracker, kind, name, now, readable, duration) end
    return facts
end

-- The short key text of the first bound action button that holds the spell ("" when none).
---@param spellId number
---@return string
function State.KeyText(spellId)
    if keyCache[spellId] then return keyCache[spellId] end
    local text = ""
    for _, slot in ipairs(addon.Api.SlotsForSpell(spellId, addon.Api.SpellName(spellId))) do
        local command = addon.Keys.CommandForSlot(slot)
        local key = command and addon.Api.BindingKey(command)
        if key then text = addon.Keys.Short(key); break end
    end
    keyCache[spellId] = text
    return text
end

function State.ForgetKeys() keyCache = {} end
