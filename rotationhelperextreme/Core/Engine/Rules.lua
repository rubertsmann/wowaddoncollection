-- Evaluates a profile's rules against the facts of one moment. PURE Lua: no WoW calls.
-- Every check is true, false or nil (unknown: the client hid the value); a rule passes only when all its checks are true.
local _, addon = ...

local Rules = {}
addon.Rules = Rules

Rules.QUEUE_LENGTH = 9   -- the big icon and at most eight small ones (the window shows as many as configured)

---@param seconds number|nil
---@return string
local function secondsText(seconds)
    if seconds == nil then return "?" end
    if seconds == math.huge then return "no end" end
    if seconds >= 60 then return ("%dm %02ds"):format(math.floor(seconds / 60), math.floor(seconds % 60)) end
    return ("%.1f s"):format(seconds)
end
Rules.SecondsText = secondsText

---@param facts table
---@param spellId number|nil
---@return string
local function nameOf(facts, spellId)
    return (spellId and facts.names and facts.names[spellId]) or (spellId and ("spell " .. spellId)) or "?"
end

local function threshold(condition) return tonumber(condition.seconds) or 0 end

local CHECKS = {}

function CHECKS.ready(condition, facts, spellId)
    local spell = facts.spells[spellId] or {}
    local label = nameOf(facts, spellId) .. " ready"
    if spell.ready == nil then return label, nil, "hidden", "live" end
    local detail = spell.ready and (spell.onGcd and "global cooldown only" or "ready")
        or ("on cooldown" .. (spell.remaining and (", " .. secondsText(spell.remaining) .. " left") or ""))
    return label, spell.ready, detail, "live"
end

function CHECKS.usable(condition, facts, spellId)
    local spell = facts.spells[spellId] or {}
    local label = nameOf(facts, spellId) .. " usable"
    if spell.usable == nil then return label, nil, "hidden", "live" end
    if spell.noMana then return label, false, "not enough mana", "live" end
    return label, spell.usable and true or false, spell.usable and "usable" or "not usable", "live"
end

-- The check of one aura state against the condition's seconds. While the aura is hidden, `combatTrust` (seconds,
-- set by the player) caps how long a cast or a read before the fight is believed: a shield whose charges get used up
-- cannot be seen going, so after that time it counts as gone.
local function judge(label, state, seconds, condition, now)
    local trust = tonumber(condition and condition.combatTrust) or 0
    if trust > 0 and state.up and state.since and (state.source == "timer" or state.source == "pre-combat") then
        local left = state.since + trust - now
        if left <= 0 then return label, false, ("assumed used up after %g s"):format(trust), "guess" end
        if state.remaining == nil or left < state.remaining then
            state = { up = true, remaining = left, source = "guess" }
        end
    end
    if state.up == nil then return label, nil, state.source == "hidden" and "hidden" or "not read yet", state.source end
    if not state.up then return label, false, "missing", state.source end
    if seconds <= 0 then return label, true, secondsText(state.remaining) .. " left", state.source end
    if state.remaining == nil then return label, nil, "up, end unknown", state.source end
    return label, state.remaining >= seconds, secondsText(state.remaining) .. " left", state.source
end

local function auraCheck(kind, where)
    return function(condition, facts, spellId)
        local name = nameOf(facts, spellId)
        local seconds = threshold(condition)
        local label = name .. where .. (seconds > 0 and (" >= " .. secondsText(seconds)) or " up")
        local duration = facts.durations and facts.durations[kind .. ":" .. name] or tonumber(condition.duration)
        return judge(label, facts.aura(kind, name, duration), seconds, condition, facts.now)
    end
end

-- My buff (a heal over time, a shield) on another unit: `facts.unitNames[unit]` is the unit's name, false when there
-- is no such unit, nil when the client hides it.
local function onUnitCheck(unit, where)
    return function(condition, facts, spellId)
        local name = nameOf(facts, spellId)
        local seconds = threshold(condition)
        local label = name .. where .. (seconds > 0 and (" >= " .. secondsText(seconds)) or " up")
        local unitName = facts.unitNames and facts.unitNames[unit]
        if unitName == false then return label, false, "no " .. unit, "live" end
        if unitName == nil then return label, nil, "hidden", "live" end
        local duration = facts.durations and facts.durations["hot:" .. name] or tonumber(condition.duration)
        return judge(label, facts.aura("on:" .. unitName, name, duration), seconds, condition, facts.now)
    end
end
CHECKS.targetmybuff = onUnitCheck("target", " on my target")
CHECKS.focusmybuff = onUnitCheck("focus", " on my focus")
CHECKS.buff = auraCheck("buff", " buff on me")
CHECKS.debuff = auraCheck("debuff", " on target")

function CHECKS.totem(condition, facts)
    local slot = tonumber(condition.slot) or 1
    local seconds = threshold(condition)
    local slotName = addon.Store and addon.Store.TOTEM_SLOTS[slot] or tostring(slot)
    local label = slotName .. " totem" .. (seconds > 0 and (" >= " .. secondsText(seconds)) or " up")
    local left = facts.totems[slot]
    if left == nil then return label, nil, "hidden", "live" end
    if left <= 0 then return label, false, "none", "live" end
    return label, left > seconds, secondsText(left) .. " left", "live"
end

function CHECKS.combat(_, facts)
    if facts.inCombat == nil then return "in combat", nil, "hidden", "live" end
    return "in combat", facts.inCombat, facts.inCombat and "yes" or "no", "live"
end

function CHECKS.target(_, facts)
    local label = "attackable target"
    if facts.hasTarget == false then return label, false, "no target", "live" end
    if facts.hasTarget == nil or facts.canAttack == nil then return label, nil, "hidden", "live" end
    return label, facts.canAttack and true or false, facts.canAttack and "attackable" or "friendly", "live"
end

function CHECKS.casting(_, facts)
    local label = "target casting"
    if facts.hasTarget == false then return label, false, "no target", "live" end
    if facts.targetCasting == nil then return label, nil, "hidden", "live" end
    return label, facts.targetCasting, facts.targetCasting and "casting" or "not casting", "live"
end

-- Auras of a dispel type: readable out of combat only; in combat the check is unknown, so its rule does not pass.
local function dispelCheck(field, what)
    return function(condition, facts)
        local dispel = condition.dispel or "Magic"
        local label = dispel .. " " .. what
        if field == "targetBuffTypes" and facts.hasTarget == false then return label, false, "no target", "live" end
        local types = facts[field]
        if types == nil then return label, nil, "hidden in combat", "live" end
        return label, types[dispel] == true, types[dispel] and "found" or "none", "live"
    end
end
CHECKS.groupdebuff = dispelCheck("groupDebuffTypes", "on me or my group")
CHECKS.targetbuff = dispelCheck("targetBuffTypes", "buff on target")

-- One condition of a rule.
---@param condition table
---@param rule table
---@param facts table
---@return table check { label, value: boolean|nil, detail, source, enabled }
function Rules.EvaluateCondition(condition, rule, facts)
    local check = CHECKS[condition.kind] or CHECKS.ready
    local label, value, detail, source = check(condition, facts, condition.spell or rule.spell)
    if condition.negate then
        label = "NOT " .. label
        if value ~= nil then value = not value end
    end
    return { label = label, value = value, detail = detail, source = source, enabled = condition.enabled ~= false }
end

---@param rule table
---@param facts table
---@return table result { state: "pass"|"fail"|"unknown"|"off", passed: boolean, checks: table[] }
function Rules.EvaluateRule(rule, facts)
    local checks = {}
    local anyFalse, anyUnknown = false, false
    local function need(value)
        if value == false then anyFalse = true elseif value == nil then anyUnknown = true end
    end
    if rule.checkReady ~= false then
        checks[#checks + 1] = Rules.EvaluateCondition({ kind = "ready" }, rule, facts)
        checks[#checks + 1] = Rules.EvaluateCondition({ kind = "usable" }, rule, facts)
        need(checks[1].value)
        need(checks[2].value)
    end
    -- "all": every enabled condition must hold; "any": at least one (true wins over hidden, hidden over false).
    local anyMode = rule.match == "any"
    local anyTrue, anyHidden, enabledCount = false, false, 0
    for _, condition in ipairs(rule.conditions or {}) do
        local check = Rules.EvaluateCondition(condition, rule, facts)
        checks[#checks + 1] = check
        if check.enabled then
            enabledCount = enabledCount + 1
            if not anyMode then need(check.value)
            elseif check.value == true then anyTrue = true
            elseif check.value == nil then anyHidden = true end
        end
    end
    if anyMode and enabledCount > 0 and not anyTrue then
        if anyHidden then anyUnknown = true else anyFalse = true end
    end
    local state = (rule.enabled == false and "off") or (anyFalse and "fail") or (anyUnknown and "unknown") or "pass"
    return { state = state, passed = state == "pass", checks = checks }
end

-- The priority level of every rule: rule 1 is level 1; a rule marked samePriority shares the level of the rule
-- above, any other rule starts the next level. Within a level the list order still decides.
---@param rules table[]
---@return integer[] levels
function Rules.Levels(rules)
    local levels = {}
    for index, rule in ipairs(rules or {}) do
        if index == 1 then levels[index] = 1
        elseif rule.samePriority then levels[index] = levels[index - 1]
        else levels[index] = levels[index - 1] + 1 end
    end
    return levels
end

-- Every rule's result and the queue: the passing rules' spells in priority order, each spell once.
---@param profile table
---@param facts table
---@return table evaluation { results: table[], queue: { spell: number, index: integer, level: integer }[] }
function Rules.Evaluate(profile, facts)
    local results, queue, queued = {}, {}, {}
    local levels = Rules.Levels(profile.rules)
    for index, rule in ipairs(profile.rules or {}) do
        local result = Rules.EvaluateRule(rule, facts)
        results[index] = result
        if result.passed and not queued[rule.spell] and #queue < Rules.QUEUE_LENGTH then
            queued[rule.spell] = true
            queue[#queue + 1] = { spell = rule.spell, index = index, level = levels[index] }
        end
    end
    return { results = results, queue = queue }
end

-- The runs of neighbouring queue entries on the same priority level, among the first `count` entries; a run of one
-- is left out (nothing to group).
---@param queue table[] Rules.Evaluate's queue
---@param count integer
---@return table[] runs { first: integer, last: integer }
function Rules.SameLevelRuns(queue, count)
    local runs = {}
    local first = 1
    local limit = math.min(count, #queue)
    for index = 2, limit + 1 do
        if index > limit or queue[index].level ~= queue[first].level then
            if index - 1 > first then runs[#runs + 1] = { first = first, last = index - 1 } end
            first = index
        end
    end
    return runs
end

local function plainSeconds(seconds) return ("%g s"):format(seconds) end

local describe

-- A condition as a plain sentence, without live values, e.g. "my buff Lightning Shield is missing".
---@param condition table
---@param ruleSpell number
---@param nameOf fun(spellId: number): string
---@return string
function Rules.Describe(condition, ruleSpell, nameOf)
    local sentence = describe(condition, ruleSpell, nameOf)
    local trust = tonumber(condition.combatTrust) or 0
    if trust > 0 then sentence = sentence .. (" (hidden: gone after %g s)"):format(trust) end
    return sentence
end

describe = function(condition, ruleSpell, nameOf)
    local name = nameOf(condition.spell or ruleSpell)
    local seconds = tonumber(condition.seconds) or 0
    local negate = condition.negate == true
    local kind = condition.kind
    if kind == "ready" then return name .. (negate and " is on cooldown" or " is ready") end
    if kind == "usable" then return name .. (negate and " is not usable" or " is usable") end
    if kind == "buff" or kind == "debuff" then
        local subject = kind == "buff" and ("my buff " .. name) or (name .. " on the target")
        if seconds <= 0 then return subject .. (negate and " is missing" or " is up") end
        return subject .. (negate and (" has less than " .. plainSeconds(seconds) .. " left or is missing")
            or (" has at least " .. plainSeconds(seconds) .. " left"))
    end
    if kind == "totem" then
        local slot = addon.Store and addon.Store.TOTEM_SLOTS[tonumber(condition.slot) or 4] or "?"
        local subject = slot:sub(1, 1):upper() .. slot:sub(2) .. " totem"
        if seconds <= 0 then return negate and ("no " .. subject .. " is down") or (subject .. " is down") end
        return subject .. (negate and (" has " .. plainSeconds(seconds) .. " or less left, or none is down")
            or (" has more than " .. plainSeconds(seconds) .. " left"))
    end
    if kind == "combat" then return negate and "I am out of combat" or "I am in combat" end
    if kind == "target" then return negate and "I have no attackable target" or "I have an attackable target" end
    if kind == "targetmybuff" or kind == "focusmybuff" then
        local subject = "my " .. name .. " on my " .. (kind == "targetmybuff" and "target" or "focus")
        if seconds <= 0 then return subject .. (negate and " is missing" or " is up") end
        return subject .. (negate and (" has less than " .. plainSeconds(seconds) .. " left or is missing")
            or (" has at least " .. plainSeconds(seconds) .. " left"))
    end
    if kind == "casting" then return negate and "the target is not casting" or "the target is casting" end
    local dispel = condition.dispel or "Magic"
    if kind == "groupdebuff" then
        return negate and ("nobody in my group has a " .. dispel .. " effect")
            or ("someone in my group has a " .. dispel .. " effect (out of combat only)")
    end
    if kind == "targetbuff" then
        return negate and ("the target has no " .. dispel .. " buff")
            or ("the target has a " .. dispel .. " buff (out of combat only)")
    end
    return kind or "?"
end

-- Why the top rule won: its passing checks, short.
---@param evaluation table
---@return string
function Rules.Reason(evaluation)
    local top = evaluation.queue[1]
    if not top then return "no rule passes" end
    local parts = {}
    for _, check in ipairs(evaluation.results[top.index].checks) do
        if check.enabled then parts[#parts + 1] = check.label .. " (" .. check.detail .. ", " .. check.source .. ")" end
    end
    return "rule " .. top.index .. ": " .. table.concat(parts, "; ")
end
