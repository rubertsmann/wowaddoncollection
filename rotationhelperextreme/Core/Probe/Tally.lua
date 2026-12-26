-- Counts what the client let the probe read, per context. PURE Lua: no WoW calls; clock and secret test are parameters.
local _, addon = ...

local Tally = {}
addon.Tally = Tally

Tally.MAX_RUNS = 3
Tally.MAX_CASTS = 200
Tally.MAX_SEEN = 60
Tally.MAX_ERRORS = 20
Tally.MAX_DETAIL_LENGTH = 120
-- ok: readable; secret: hidden by the client; none: the call worked but there was nothing (no buff, no target);
-- missing: the API does not exist on this client; error: the call raised
Tally.STATUSES = { "ok", "secret", "none", "missing", "error" }

-- In combat when any source says so; unknown only when none would say.
---@param flags (boolean|nil)[] combat flags from several sources (nil: that source would not say)
---@param count integer how many sources were asked
---@return boolean|nil
function Tally.AnyTrue(flags, count)
    local known = false
    for index = 1, count do
        if flags[index] then return true end
        if flags[index] == false then known = true end
    end
    if known then return false end
    return nil
end

-- A short label of the combat flags, e.g. "L1 A0 R1": 1 yes, 0 no, ? not said.
---@param names string[] one letter per source
---@param flags (boolean|nil)[]
---@return string
function Tally.FlagsLabel(names, flags)
    local parts = {}
    for index, name in ipairs(names) do
        local flag = flags[index]
        parts[index] = name .. ((flag == true and "1") or (flag == false and "0") or "?")
    end
    return table.concat(parts, " ")
end

---@param inCombat boolean|nil nil when the client would not say
---@param inInstance boolean|nil
---@return string context
function Tally.Context(inCombat, inInstance)
    local combat = (inCombat == nil and "unknown") or (inCombat and "combat") or "idle"
    local place = (inInstance == nil and "unknown") or (inInstance and "instance") or "world"
    return combat .. ":" .. place
end

-- The status of a value one API call returned. A secret is tested before nil: a secret must never be compared.
---@param called boolean false when the call raised
---@param value any
---@param isSecret fun(value: any): boolean|nil
---@return string status
function Tally.Classify(called, value, isSecret)
    if not called then return "error" end
    if isSecret and isSecret(value) then return "secret" end
    if value == nil then return "none" end
    return "ok"
end

---@param now number
---@param seconds number
---@param client table|nil { build, interface }
---@return table run
function Tally.NewRun(now, seconds, client)
    return { started = now, seconds = seconds, client = client or {}, contexts = {}, casts = {}, castsDropped = 0,
        seenBuffs = {}, seenDebuffs = {}, seenGroupDebuffs = {}, seenTargetBuffs = {}, seenTargetCasts = {}, glows = {},
        assisted = {}, namespaces = {}, details = {}, errors = {} }
end

---@param run table
---@param context string
---@param check string
---@param status string one of Tally.STATUSES
function Tally.Count(run, context, check, status)
    local checks = run.contexts[context]
    if not checks then checks = {}; run.contexts[context] = checks end
    local counts = checks[check]
    if not counts then counts = {}; checks[check] = counts end
    counts[status] = (counts[status] or 0) + 1
end

-- Notes an error message once per check (the newest MAX_ERRORS distinct ones are not kept: the first ones are).
---@param run table
---@param check string
---@param message string|nil
function Tally.Error(run, check, message)
    local text = (check .. ": " .. tostring(message)):sub(1, Tally.MAX_DETAIL_LENGTH)
    for _, known in ipairs(run.errors) do if known == text then return end end
    if #run.errors < Tally.MAX_ERRORS then run.errors[#run.errors + 1] = text end
end

-- The last plain value a check returned in a context (for checks whose value matters, not only its status).
---@param run table
---@param context string
---@param check string
---@param detail string
function Tally.Detail(run, context, check, detail)
    local details = run.details[context]
    if not details then details = {}; run.details[context] = details end
    details[check] = tostring(detail):sub(1, Tally.MAX_DETAIL_LENGTH)
end

---@param run table
---@param cast table { id: number|nil, name: string|nil, status: string, context: string, t: number }
---@return boolean added false once the run holds MAX_CASTS
function Tally.AddCast(run, cast)
    if #run.casts >= Tally.MAX_CASTS then run.castsDropped = run.castsDropped + 1; return false end
    run.casts[#run.casts + 1] = cast
    return true
end

-- Notes a readable aura id once (with its name), so the report lists the spell ids of the player's buffs.
---@param seen table run.seenBuffs or run.seenDebuffs
---@param spellId number
---@param name string|nil
function Tally.Seen(seen, spellId, name)
    if seen[spellId] then return end
    local count = 0
    for _ in pairs(seen) do count = count + 1 end
    if count >= Tally.MAX_SEEN then return end
    seen[spellId] = name or "?"
end

---@param runs table[] oldest first
---@param run table
function Tally.Keep(runs, run)
    runs[#runs + 1] = run
    while #runs > Tally.MAX_RUNS do table.remove(runs, 1) end
end

local function sortedKeys(map)
    local keys = {}
    for key in pairs(map) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    return keys
end

local function countsText(counts)
    local parts = {}
    local known = {}
    for _, status in ipairs(Tally.STATUSES) do
        known[status] = true
        if counts[status] then parts[#parts + 1] = status .. " " .. counts[status] end
    end
    for _, status in ipairs(sortedKeys(counts)) do
        if not known[status] then parts[#parts + 1] = status .. " x" .. counts[status] end
    end
    return table.concat(parts, ", ")
end

local function seenText(seen)
    local parts = {}
    for _, spellId in ipairs(sortedKeys(seen)) do parts[#parts + 1] = spellId .. " " .. seen[spellId] end
    return #parts > 0 and table.concat(parts, "; ") or "-"
end

local function castSummary(casts)
    local byKey, order = {}, {}
    for _, cast in ipairs(casts) do
        local key = cast.id and (cast.id .. " " .. (cast.name or "?")) or ("(" .. cast.status .. ")")
        if not byKey[key] then byKey[key] = {}; order[#order + 1] = key end
        byKey[key][cast.context] = (byKey[key][cast.context] or 0) + 1
    end
    local lines = {}
    for _, key in ipairs(order) do
        local parts = {}
        for _, context in ipairs(sortedKeys(byKey[key])) do parts[#parts + 1] = context .. " x" .. byKey[key][context] end
        lines[#lines + 1] = "  cast " .. key .. ": " .. table.concat(parts, ", ")
    end
    return lines
end

Tally.MAX_DROPS = 30

-- Keeps the newest MAX_DROPS spells dropped on the probe's box.
---@param drops table[] oldest first
---@param drop table { id: number|nil, name: string|nil, raw: string }
function Tally.AddDrop(drops, drop)
    drops[#drops + 1] = drop
    while #drops > Tally.MAX_DROPS do table.remove(drops, 1) end
end

---@param run table|nil
---@param drops table[]|nil
---@return string[] lines
function Tally.ReportLines(run, drops)
    local lines = {}
    for _, drop in ipairs(drops or {}) do
        lines[#lines + 1] = ("drop: %s %s (%s)"):format(tostring(drop.id), tostring(drop.name), tostring(drop.raw))
    end
    if not run then lines[#lines + 1] = "no probe run yet"; return lines end
    lines[#lines + 1] = ("run: %d of %d s, client %s / %s"):format(math.floor(run.ran or 0), run.seconds or 0, tostring(run.client.build), tostring(run.client.interface))
    for _, context in ipairs(sortedKeys(run.contexts)) do
        lines[#lines + 1] = "[" .. context .. "]"
        local checks = run.contexts[context]
        for _, check in ipairs(sortedKeys(checks)) do lines[#lines + 1] = "  " .. check .. ": " .. countsText(checks[check]) end
    end
    lines[#lines + 1] = ("casts: %d logged%s"):format(#run.casts, run.castsDropped > 0 and (", " .. run.castsDropped .. " over the limit") or "")
    for _, line in ipairs(castSummary(run.casts)) do lines[#lines + 1] = line end
    lines[#lines + 1] = "buffs seen: " .. seenText(run.seenBuffs)
    lines[#lines + 1] = "target debuffs seen: " .. seenText(run.seenDebuffs)
    lines[#lines + 1] = "glowing spells seen: " .. seenText(run.glows or {})
    lines[#lines + 1] = "group debuffs seen: " .. seenText(run.seenGroupDebuffs or {})
    lines[#lines + 1] = "target buffs seen: " .. seenText(run.seenTargetBuffs or {})
    lines[#lines + 1] = "target casts seen: " .. seenText(run.seenTargetCasts or {})
    for _, name in ipairs(sortedKeys(run.namespaces or {})) do
        lines[#lines + 1] = "api " .. name .. ": " .. run.namespaces[name]
    end
    for _, context in ipairs(sortedKeys(run.details or {})) do
        for _, check in ipairs(sortedKeys(run.details[context])) do
            lines[#lines + 1] = "value [" .. context .. "] " .. check .. " = " .. run.details[context][check]
        end
    end
    for _, text in ipairs(run.errors or {}) do lines[#lines + 1] = "error " .. text end
    local assisted = run.assisted
    lines[#lines + 1] = "single-button assistant: " .. (assisted.present and ("present (" .. table.concat(assisted.functions or {}, ", ") .. "), available "
        .. tostring(assisted.available) .. ", rotation " .. tostring(assisted.rotation)) or "absent")
    return lines
end
