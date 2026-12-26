-- Every WoW call of the addon. Each call is protected and its result classified (Tally.Classify), because this client
-- hides values in combat and instances: comparing, indexing or doing arithmetic on such a secret value raises.
local _, addon = ...

local Api = {}
addon.Api = Api

local MAX_AURAS = 40
local TOTEM_SLOTS = 4
local MANA = 0   -- Enum.PowerType.Mana
local ACTION_SLOTS = 180
local MAX_SPELL_SLOTS = 24
local MAX_FIELDS = 24
-- namespaces whose functions the probe lists (whether this client has them decides what 082 can use)
local LISTED_NAMESPACES = { "C_Secrets", "C_CurveUtil", "C_DurationUtil", "C_ActionBar", "C_UnitAuras", "C_Spell",
    "C_AssistedCombat", "C_SpellBook" }
-- global functions whose presence decides how the spellbook and the target's casts can be read
local LISTED_GLOBALS = { "GetNumSpellTabs", "GetSpellTabInfo", "GetSpellBookItemName", "GetSpellBookItemInfo",
    "IsSpellKnown", "UnitGUID", "UnitIsUnit", "UnitCastingInfo", "UnitChannelInfo", "CastingInfo", "UnitInRange", "UnitIsDeadOrGhost", "IsInRaid" }
local MAX_GROUP_UNITS = 4
local MAX_INSTANCES = 12
-- the player's buffs by aura instance id (from the last readable sample), to look them up again while hidden
local playerInstances = {}
local MAX_CAST_FIELDS = 10

---@param value any
---@return boolean
function Api.IsSecret(value)
    local isSecret = rawget(_G, "issecretvalue")
    return isSecret ~= nil and isSecret(value) and true or false
end

local function classify(called, value) return addon.Tally.Classify(called, value, Api.IsSecret) end

-- A global function, or one of a C_ namespace; nil when this client does not have it.
---@param namespace string|nil
---@param name string
---@return function|nil
local function lookup(namespace, name)
    local container = namespace and rawget(_G, namespace) or _G
    if type(container) ~= "table" then return nil end
    local found = rawget(container, name)
    return type(found) == "function" and found or nil
end

local function pack(...) return { n = select("#", ...), ... } end

-- Calls `fn` protected. Returns its status ("missing" without fn) and, packed, everything it returned; after an
-- error `results.message` holds the error text.
---@return string status of the first return value
---@return table results { n = count, message = string|nil, ... }
local function call(fn, ...)
    if not fn then return "missing", { n = 0 } end
    local packed = pack(pcall(fn, ...))
    if not packed[1] then return "error", { n = 0, message = tostring(packed[2]) } end
    local results = { n = packed.n - 1 }
    for index = 2, packed.n do results[index - 1] = packed[index] end
    return classify(true, results[1]), results
end

---@param value any
---@return any value, or nil when it is a secret
local function plain(value)
    if Api.IsSecret(value) then return nil end
    return value
end

-- A plain number, string or boolean as text (for a report detail); nil otherwise.
---@param value any
---@return string|nil
local function scalarText(value)
    if Api.IsSecret(value) then return nil end
    local kind = type(value)
    if kind == "number" or kind == "string" or kind == "boolean" then return tostring(value) end
    return nil
end

-- Records a call's status; an error carries its message, `keepValue` also keeps the plain first value.
---@param record fun(check: string, status: string, detail: string|nil)
local function recordCall(record, check, status, results, keepValue)
    if status == "error" then record(check, status, results.message)
    elseif keepValue and status == "ok" then record(check, status, scalarText(results[1]))
    else record(check, status) end
end

-- Records every string-keyed field of a returned table: which fields stay readable when others are hidden.
---@param record fun(check: string, status: string, detail: string|nil)
---@param prefix string
---@param fields table
local function recordFields(record, prefix, fields)
    if type(fields) ~= "table" or Api.IsSecret(fields) then return end
    local count = 0
    for key, value in pairs(fields) do
        if type(key) == "string" then
            count = count + 1
            if count > MAX_FIELDS then return end
            record(prefix .. "." .. key, classify(true, value))
        end
    end
end

-- A yes/no answer: nil when hidden, missing or raised; a call that returned nothing means no.
---@param status string
---@param value any
---@return boolean|nil
local function asBoolean(status, value)
    if status == "ok" then return value and true or false end
    if status == "none" then return false end
    return nil
end

---@return boolean|nil lockdown InCombatLockdown (nil when the client would not say)
---@return boolean|nil affecting UnitAffectingCombat("player")
function Api.CombatFlags()
    local lockdownStatus, lockdown = call(lookup(nil, "InCombatLockdown"))
    local affectingStatus, affecting = call(lookup(nil, "UnitAffectingCombat"), "player")
    return asBoolean(lockdownStatus, lockdown[1]), asBoolean(affectingStatus, affecting[1])
end

---@return boolean|nil inInstance
function Api.InInstance()
    local status, instance = call(lookup(nil, "IsInInstance"))
    return asBoolean(status, instance[1])
end

---@return table client { build, interface }
function Api.ClientInfo()
    local status, info = call(lookup(nil, "GetBuildInfo"))
    if status ~= "ok" then return {} end
    return { build = plain(info[2]), interface = plain(info[4]) }
end

local spellNames = {}

---@param spellId number
---@return string|nil name
-- One id's spell name without caching it (the catalogue scan asks hundreds of thousands of ids).
---@param spellId integer
---@return string|nil
function Api.LookupSpellName(spellId)
    local getName = lookup("C_Spell", "GetSpellName")
    if not getName then return nil end
    local status, result = call(getName, spellId)
    if status == "ok" and type(plain(result[1])) == "string" then return result[1] end
    return nil
end

-- Shows the client's spell tooltip for an id (catalogue rows).
---@param tooltip table
---@param spellId integer
function Api.SetTooltipSpell(tooltip, spellId)
    if tooltip.SetSpellByID then call(tooltip.SetSpellByID, tooltip, spellId) end
end

function Api.SpellName(spellId)
    if spellNames[spellId] then return spellNames[spellId] end
    local name
    local status, result = call(lookup("C_Spell", "GetSpellName"), spellId)
    if status == "ok" and type(plain(result[1])) == "string" then name = result[1] end
    if not name then
        status, result = call(lookup(nil, "GetSpellInfo"), spellId)
        if status == "ok" and type(plain(result[1])) == "string" then name = result[1] end
    end
    spellNames[spellId] = name
    return name
end

---@param record fun(check: string, status: string, detail: string|nil)
---@param seen fun(kind: string, spellId: number, name: string|nil)
---@param unit string
---@param filter string
---@param prefix string check name prefix, e.g. "player_buff" or "target_debuff"
---@param kind string
---@param withDispel boolean|nil also record dispel type and stealable flag, and name the dispel type in `seen`
local function sampleAuras(record, seen, unit, filter, prefix, kind, withDispel)
    local getAura = lookup("C_UnitAuras", "GetAuraDataByIndex")
    for index = 1, MAX_AURAS do
        local status, result = call(getAura, unit, index, filter)
        if status ~= "ok" then
            if index == 1 or status ~= "none" then recordCall(record, prefix, status, result) end
            return
        end
        local aura = result[1]
        if type(aura) ~= "table" then record(prefix, "error", "not a table"); return end
        record(prefix, "ok")
        local idStatus = classify(true, aura.spellId)
        record(prefix .. "_id", idStatus)
        record(prefix .. "_expiry", classify(true, aura.expirationTime))
        local dispel
        if withDispel then
            record(prefix .. "_dispel", classify(true, aura.dispelName))
            record(prefix .. "_stealable", classify(true, aura.isStealable))
            dispel = plain(aura.dispelName)
        end
        if unit == "player" and filter == "HELPFUL" and type(plain(aura.auraInstanceID)) == "number"
            and type(plain(aura.spellId)) == "number" then
            if index == 1 then playerInstances = {} end
            if #playerInstances < MAX_INSTANCES then
                playerInstances[#playerInstances + 1] = { instance = aura.auraInstanceID, spellId = aura.spellId }
            end
        end
        if idStatus == "ok" and type(aura.spellId) == "number" then
            local name = type(plain(aura.name)) == "string" and aura.name or "?"
            if withDispel then name = name .. " [" .. (type(dispel) == "string" and dispel or "no type") .. "]" end
            seen(kind, aura.spellId, name)
        end
    end
end

local function sampleTotems(record)
    local getTotem = lookup(nil, "GetTotemInfo")
    local getTimeLeft = lookup(nil, "GetTotemTimeLeft")
    for slot = 1, TOTEM_SLOTS do
        local status, totem = call(getTotem, slot)
        recordCall(record, "totem_present", status, totem)
        if status == "ok" and totem[1] then
            record("totem_name", classify(true, totem[2]))
            record("totem_start", classify(true, totem[3]))
            record("totem_duration", classify(true, totem[4]))
        end
        local leftStatus, left = call(getTimeLeft, slot)
        recordCall(record, "totem_time_left", leftStatus, left)
        if status == "missing" and leftStatus == "missing" then return end
    end
end

---@param record fun(check: string, status: string, detail: string|nil)
---@param spellId number
local function sampleSpell(record, spellId)
    local getCooldown = lookup("C_Spell", "GetSpellCooldown")
    if getCooldown then
        local status, result = call(getCooldown, spellId)
        recordCall(record, "cooldown", status, result)
        if status == "ok" and type(result[1]) == "table" then
            record("cooldown_start", classify(true, result[1].startTime))
            record("cooldown_duration", classify(true, result[1].duration))
            recordFields(record, "cooldown", result[1])
        end
    else
        local status, result = call(lookup(nil, "GetSpellCooldown"), spellId)
        recordCall(record, "cooldown", status, result)
        if status == "ok" then
            record("cooldown_start", classify(true, result[1]))
            record("cooldown_duration", classify(true, result[2]))
        end
    end
    local durationStatus, duration = call(lookup("C_Spell", "GetSpellCooldownDuration"), spellId)
    recordCall(record, "cooldown_duration_object", durationStatus, duration)
    -- the number a button shows for the spell (charges of a shield, for example), kept per spell
    local countStatus, count = call(lookup("C_Spell", "GetSpellDisplayCount"), spellId)
    recordCall(record, "spell_display_count:" .. spellId, countStatus, count, true)
    local castCountStatus, castCount = call(lookup("C_Spell", "GetSpellCastCount"), spellId)
    recordCall(record, "spell_cast_count:" .. spellId, castCountStatus, castCount, true)
    local chargesStatus, charges = call(lookup("C_Spell", "GetSpellCharges"), spellId)
    recordCall(record, "charges", chargesStatus, charges)
    if chargesStatus == "ok" then recordFields(record, "charges", charges[1]) end

    local usable = lookup("C_Spell", "IsSpellUsable") or lookup(nil, "IsUsableSpell")
    local usableStatus, usableResult = call(usable, spellId)
    recordCall(record, "spell_usable", usableStatus, usableResult)
    if usableStatus == "ok" then record("spell_usable_no_mana", classify(true, usableResult[2])) end

    local auraStatus, aura = call(lookup("C_UnitAuras", "GetPlayerAuraBySpellID"), spellId)
    recordCall(record, "player_aura_by_id", auraStatus, aura)
    if auraStatus == "ok" then recordFields(record, "aura_by_id", aura[1]) end
    local name = Api.SpellName(spellId)
    if name then
        local byNameStatus, byName = call(lookup("C_UnitAuras", "GetAuraDataBySpellName"), "player", name, "HELPFUL")
        recordCall(record, "aura_by_name", byNameStatus, byName)
        if byNameStatus == "ok" then recordFields(record, "aura_by_name", byName[1]) end
    end

    local secrets = rawget(_G, "C_Secrets")
    if type(secrets) == "table" then
        for functionName, fn in pairs(secrets) do
            if type(fn) == "function" then
                local status, result = call(fn, spellId)
                recordCall(record, "secrets." .. functionName, status, result, true)
            end
        end
    end
end

---@param record fun(check: string, status: string, detail: string|nil)
---@param slot integer
local function sampleActionSlot(record, slot)
    local usableStatus, usable = call(lookup("C_ActionBar", "IsUsableAction") or lookup(nil, "IsUsableAction"), slot)
    recordCall(record, "action_usable", usableStatus, usable)
    local cooldownStatus, cooldown = call(lookup("C_ActionBar", "GetActionCooldown") or lookup(nil, "GetActionCooldown"), slot)
    recordCall(record, "action_cooldown", cooldownStatus, cooldown)
    if cooldownStatus == "ok" and type(cooldown[1]) == "table" then
        recordFields(record, "action_cooldown", cooldown[1])
    elseif cooldownStatus == "ok" then
        record("action_cooldown_start", classify(true, cooldown[1]))
        record("action_cooldown_duration", classify(true, cooldown[2]))
    end
    local displayStatus, display = call(lookup("C_ActionBar", "GetActionDisplayCount") or lookup(nil, "GetActionDisplayCount"), slot)
    recordCall(record, "action_display_count:" .. slot, displayStatus, display, true)
    local useStatus, use = call(lookup("C_ActionBar", "GetActionUseCount") or lookup(nil, "GetActionCount"), slot)
    recordCall(record, "action_count:" .. slot, useStatus, use, true)
    local currentStatus, current = call(lookup("C_ActionBar", "IsCurrentAction") or lookup(nil, "IsCurrentAction"), slot)
    recordCall(record, "action_current", currentStatus, current)
end

local function sampleUnits(record)
    record("player_mana", (call(lookup(nil, "UnitPower"), "player", MANA)))
    record("player_mana_max", (call(lookup(nil, "UnitPowerMax"), "player", MANA)))
    record("player_health", (call(lookup(nil, "UnitHealth"), "player")))
    local existsStatus, exists = call(lookup(nil, "UnitExists"), "target")
    record("target_exists", existsStatus)
    if existsStatus == "ok" and exists[1] then
        record("target_health", (call(lookup(nil, "UnitHealth"), "target")))
        record("target_health_max", (call(lookup(nil, "UnitHealthMax"), "target")))
        record("target_health_percent", (call(lookup(nil, "UnitHealthPercent"), "target")))
        record("target_can_attack", (call(lookup(nil, "UnitCanAttack"), "player", "target")))
    end
    return existsStatus == "ok" and exists[1]
end

-- The group members (party1-4, or the first raid members): what the client tells about their health, range and
-- debuffs. Solo there is nothing to read and only `group_exists` is counted.
---@param record fun(check: string, status: string, detail: string|nil)
---@param seen fun(kind: string, spellId: number, name: string|nil)
local function sampleGroup(record, seen)
    local raidStatus, raid = call(lookup(nil, "IsInRaid"))
    local prefix = asBoolean(raidStatus, raid[1]) and "raid" or "party"
    for index = 1, MAX_GROUP_UNITS do
        local unit = prefix .. index
        local existsStatus, exists = call(lookup(nil, "UnitExists"), unit)
        if existsStatus == "ok" and not exists[1] then existsStatus = "none" end
        if existsStatus ~= "ok" then
            if index == 1 then recordCall(record, "group_exists", existsStatus, exists) end
            return
        end
        record("group_exists", "ok")
        recordCall(record, "group_in_range", call(lookup(nil, "UnitInRange"), unit))
        recordCall(record, "group_dead", call(lookup(nil, "UnitIsDeadOrGhost"), unit))
        recordCall(record, "group_health", call(lookup(nil, "UnitHealth"), unit))
        recordCall(record, "group_health_max", call(lookup(nil, "UnitHealthMax"), unit))
        recordCall(record, "group_health_percent", call(lookup(nil, "UnitHealthPercent"), unit))
        sampleAuras(record, seen, unit, "HARMFUL", "group_debuff", "group_debuff", true)
        sampleAuras(record, seen, unit, "HARMFUL|RAID", "group_dispellable", "group_dispellable", true)
    end
end

-- The target's cast and channel, field by field (positions differ between client versions, so every returned value
-- is counted under its position and its plain value kept). Between casts the client returns nothing: "none".
---@param record fun(check: string, status: string, detail: string|nil)
---@param prefix string|nil check name prefix, default "target_cast" (the probe uses another one at a cast event)
function Api.SampleTargetCast(record, prefix)
    prefix = prefix or "target_cast"
    for _, source in ipairs({ { "casting", "UnitCastingInfo" }, { "channel", "UnitChannelInfo" } }) do
        local check = prefix .. "." .. source[1]
        local status, results = call(lookup(nil, source[2]), "target")
        recordCall(record, check, status, results)
        if status ~= "missing" and status ~= "error" and status ~= "none" then
            for index = 1, math.min(results.n, MAX_CAST_FIELDS) do
                local value = results[index]
                record(check .. "." .. index, classify(true, value), scalarText(value))
            end
        end
    end
end

-- Calls a widget method protected: "ok" when it ran, "error" (with the message) when it raised.
local function attempt(record, check, fn, ...)
    local status, results = call(fn, ...)
    if status == "error" or status == "missing" then recordCall(record, check, status, results)
    else record(check, "ok") end
end

local displayBar, displayText

-- Whether a hidden value can still be shown: the player's health (hidden always) handed to a hidden status bar and
-- a font string. The bar is made once and never shown.
---@param record fun(check: string, status: string, detail: string|nil)
local function sampleDisplay(record)
    local createFrame = lookup(nil, "CreateFrame")
    if not createFrame then record("display_bar", "missing"); return end
    if not displayBar then
        local status, results = call(function()
            local bar = createFrame("StatusBar")
            bar:Hide()
            return bar, bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        end)
        if status ~= "ok" then
            record("display_bar", status == "none" and "missing" or status, results.message)
            return
        end
        displayBar, displayText = results[1], results[2]
    end
    local healthStatus, health = call(lookup(nil, "UnitHealth"), "player")
    local maxStatus, healthMax = call(lookup(nil, "UnitHealthMax"), "player")
    record("display_source_health", healthStatus)
    if (healthStatus ~= "ok" and healthStatus ~= "secret") or (maxStatus ~= "ok" and maxStatus ~= "secret") then return end
    attempt(record, "display_bar_range", displayBar.SetMinMaxValues, displayBar, 0, healthMax[1])
    attempt(record, "display_bar_value", displayBar.SetValue, displayBar, health[1])
    recordCall(record, "display_bar_read", call(displayBar.GetValue, displayBar))
    attempt(record, "display_text", displayText.SetText, displayText, health[1])
end

-- Whether a buff can be followed while auras are hidden: each buff seen in the last readable sample is looked up again
-- by its instance id (per spell id: does "gone" answer differently from "still there"?), and the list of instance ids.
---@param record fun(check: string, status: string, detail: string|nil)
local function sampleInstances(record)
    local byInstance = lookup("C_UnitAuras", "GetAuraDataByAuraInstanceID")
    for _, known in ipairs(playerInstances) do
        local status, result = call(byInstance, "player", known.instance)
        recordCall(record, "aura_instance:" .. known.spellId, status, result)
    end
    local listStatus, list = call(lookup("C_UnitAuras", "GetUnitAuraInstanceIDs"), "player", "HELPFUL")
    recordCall(record, "aura_instance_ids", listStatus, list)
    if listStatus == "ok" and type(list[1]) == "table" then
        record("aura_instance_ids.first", classify(true, list[1][1]))
        record("aura_instance_ids.count", "ok", tostring(#list[1]))
    end
end

-- Who a unit is, as far as the client says: whether the GUID and name of the target, focus, mouseover and first
-- group member are readable (only the status is kept, never a name), and whether two units can be compared.
---@param record fun(check: string, status: string, detail: string|nil)
---@param seen fun(kind: string, spellId: number, name: string|nil)
local function sampleIdentity(record, seen)
    for _, unit in ipairs({ "target", "focus", "mouseover", "party1" }) do
        local existsStatus, exists = call(lookup(nil, "UnitExists"), unit)
        if existsStatus == "ok" and exists[1] then
            recordCall(record, "identity_" .. unit .. "_guid", call(lookup(nil, "UnitGUID"), unit))
            recordCall(record, "identity_" .. unit .. "_name", call(lookup(nil, "UnitName"), unit))
        end
    end
    recordCall(record, "identity_target_is_focus", call(lookup(nil, "UnitIsUnit"), "target", "focus"))
    recordCall(record, "identity_focus_is_party1", call(lookup(nil, "UnitIsUnit"), "focus", "party1"))
    local focusStatus, focus = call(lookup(nil, "UnitExists"), "focus")
    if focusStatus == "ok" and focus[1] then
        sampleAuras(record, seen, "focus", "HELPFUL|PLAYER", "focus_my_buff", "buff")
    end
end

-- The status of one value (ok, secret, none), for values that arrive with an event.
---@param value any
---@return string
function Api.Status(value) return classify(true, value) end

-- One full sample. `spellIds` are the spells cast so far in the run, `actionSlots` the action bar slots that hold a
-- spell (Api.SpellSlots, read outside combat).
---@param record fun(check: string, status: string, detail: string|nil)
---@param seen fun(kind: string, spellId: number, name: string|nil)
---@param spellIds number[]
---@param actionSlots integer[]|nil
function Api.Sample(record, seen, spellIds, actionSlots)
    sampleAuras(record, seen, "player", "HELPFUL", "player_buff", "buff")
    local hasTarget = sampleUnits(record)
    if hasTarget then
        sampleAuras(record, seen, "target", "HARMFUL|PLAYER", "target_debuff", "debuff")
        sampleAuras(record, seen, "target", "HELPFUL", "target_buff", "target_buff", true)
        Api.SampleTargetCast(record)
    end
    sampleInstances(record)
    sampleGroup(record, seen)
    sampleIdentity(record, seen)
    sampleDisplay(record)
    sampleTotems(record)
    for _, spellId in ipairs(spellIds) do sampleSpell(record, spellId) end
    for _, slot in ipairs(actionSlots or {}) do sampleActionSlot(record, slot) end
    if rawget(_G, "C_AssistedCombat") then
        recordCall(record, "assisted_next", call(lookup("C_AssistedCombat", "GetNextCastSpell")))
        recordCall(record, "assisted_action", call(lookup("C_AssistedCombat", "GetActionSpell")))
    end
end

-- The action bar slots that hold a spell (at most `limit`, default MAX_SPELL_SLOTS), with the spell's id.
---@param limit integer|nil
---@return integer[] slots
---@return table<integer, number> spellIdBySlot
function Api.SpellSlots(limit)
    local getAction = lookup(nil, "GetActionInfo")
    local slots, spellIdBySlot = {}, {}
    for slot = 1, ACTION_SLOTS do
        local status, info = call(getAction, slot)
        if status == "missing" then break end
        if status == "ok" and plain(info[1]) == "spell" and type(plain(info[2])) == "number" then
            slots[#slots + 1] = slot
            spellIdBySlot[slot] = info[2]
            if #slots >= (limit or MAX_SPELL_SLOTS) then break end
        end
    end
    return slots, spellIdBySlot
end

-- Which functions each listed namespace has on this client ("absent" when it has none).
---@return table<string, string>
function Api.Namespaces()
    local listed = {}
    for _, namespaceName in ipairs(LISTED_NAMESPACES) do
        local namespace = rawget(_G, namespaceName)
        if type(namespace) == "table" then
            local functions = {}
            for name, value in pairs(namespace) do
                if type(value) == "function" then functions[#functions + 1] = name end
            end
            table.sort(functions)
            listed[namespaceName] = table.concat(functions, ", ")
        else
            listed[namespaceName] = "absent"
        end
    end
    local present, absent = {}, {}
    for _, name in ipairs(LISTED_GLOBALS) do
        local list = lookup(nil, name) and present or absent
        list[#list + 1] = name
    end
    listed.globals = "present: " .. table.concat(present, ", ") .. "; absent: " .. table.concat(absent, ", ")
    return listed
end

---@return table assisted { present, functions = string[], available = string, rotation = string (spell ids or a status) }
function Api.AssistedInfo()
    local namespace = rawget(_G, "C_AssistedCombat")
    if type(namespace) ~= "table" then return { present = false } end
    local functions = {}
    for name, value in pairs(namespace) do
        if type(value) == "function" then functions[#functions + 1] = name end
    end
    table.sort(functions)
    local status, result = call(lookup("C_AssistedCombat", "IsAvailable"))
    local rotationStatus, rotation = call(lookup("C_AssistedCombat", "GetRotationSpells"))
    local rotationIds = {}
    if rotationStatus == "ok" and type(rotation[1]) == "table" then
        for _, spellId in ipairs(rotation[1]) do rotationIds[#rotationIds + 1] = tostring(plain(spellId) or "secret") end
    end
    return { present = true, functions = functions, available = status == "ok" and tostring(result[1]) or status,
        rotation = rotationStatus == "ok" and table.concat(rotationIds, ",") or rotationStatus }
end

-- The spell id an event argument carries (UNIT_SPELLCAST_* or a glow event).
---@param spellId any
---@return string status
---@return number|nil spellId
---@return string|nil name
function Api.Cast(spellId)
    local status = classify(true, spellId)
    if status ~= "ok" or type(spellId) ~= "number" then return status, nil, nil end
    return status, spellId, Api.SpellName(spellId)
end

-- What UNIT_AURA's update info lets the addon see: the table itself, and the fields of its first added aura.
---@param record fun(check: string, status: string, detail: string|nil)
---@param updateInfo any
function Api.RecordAuraUpdate(record, updateInfo)
    local status = classify(true, updateInfo)
    record("unit_aura.info", status)
    if status ~= "ok" or type(updateInfo) ~= "table" then return end
    record("unit_aura.full_update", classify(true, updateInfo.isFullUpdate))
    for _, field in ipairs({ "removedAuraInstanceIDs", "updatedAuraInstanceIDs" }) do
        local list = updateInfo[field]
        if list ~= nil then
            local listStatus = classify(true, list)
            record("unit_aura." .. field, listStatus)
            if listStatus == "ok" and type(list) == "table" then
                record("unit_aura." .. field .. ".first", classify(true, list[1]))
                for _, id in ipairs(list) do
                    for _, known in ipairs(playerInstances) do
                        if not Api.IsSecret(id) and id == known.instance then
                            record("unit_aura." .. field .. ":" .. known.spellId, "ok")
                        end
                    end
                end
            end
        end
    end
    local added = updateInfo.addedAuras
    if added == nil then return end
    local addedStatus = classify(true, added)
    record("unit_aura.added", addedStatus)
    if addedStatus == "ok" and type(added) == "table" then recordFields(record, "unit_aura.added", added[1]) end
end

-- The spell on the cursor (dragged from the spellbook or an action bar). `raw` lists every cursor value, so the
-- report shows the shape this client uses.
---@return number|nil spellId
---@return string|nil name
---@return string raw
function Api.CursorSpell()
    local status, info = call(lookup(nil, "GetCursorInfo"))
    if status ~= "ok" then return nil, nil, status end
    local parts = {}
    for index = 1, 6 do
        local value = info[index]
        parts[index] = Api.IsSecret(value) and "secret" or tostring(value)
    end
    local raw = table.concat(parts, ",")
    if plain(info[1]) ~= "spell" then return nil, nil, raw end
    local spellId = (type(plain(info[4])) == "number" and info[4]) or (type(plain(info[3])) == "number" and info[3]) or nil
    return spellId, spellId and Api.SpellName(spellId) or nil, raw
end

function Api.ClearCursor()
    call(lookup(nil, "ClearCursor"))
end

------------------------------------------------------------------ rotation facts

-- Cooldown and usability of one spell. In combat this client hides the cooldown times but not the flags.
---@param spellId number
---@param now number
---@return table spell { ready: boolean|nil, onGcd: boolean|nil, usable: boolean|nil, noMana: boolean|nil, remaining: number|nil }
function Api.SpellFacts(spellId, now)
    local spell = {}
    local status, result = call(lookup("C_Spell", "GetSpellCooldown"), spellId)
    local cooldown = status == "ok" and type(result[1]) == "table" and result[1] or nil
    if cooldown then
        local active, onGcd = plain(cooldown.isActive), plain(cooldown.isOnGCD)
        if type(active) == "boolean" then
            spell.onGcd = onGcd == true
            spell.ready = (not active) or spell.onGcd
        end
        local start, duration = plain(cooldown.startTime), plain(cooldown.duration)
        if type(start) == "number" and type(duration) == "number" and duration > 0 then
            spell.remaining = math.max(0, start + duration - now)
            if spell.ready == nil then spell.ready = spell.remaining <= 0 end
        elseif spell.ready == nil and type(duration) == "number" and duration == 0 then
            spell.ready = true
        end
    end
    local usableStatus, usable = call(lookup("C_Spell", "IsSpellUsable") or lookup(nil, "IsUsableSpell"), spellId)
    if usableStatus == "ok" or usableStatus == "none" then
        spell.usable = plain(usable[1]) and true or false
        spell.noMana = plain(usable[2]) and true or false
    end
    return spell
end

---@param slot integer
---@return number|nil seconds left (0 = no totem), nil when hidden
function Api.TotemTimeLeft(slot)
    local status, result = call(lookup(nil, "GetTotemTimeLeft"), slot)
    if status == "ok" and type(result[1]) == "number" then return result[1] end
    if status == "none" then return 0 end
    return nil
end

-- Whether auras can be read right now: the client's own answer when it gives one, else "not in combat".
---@param inCombat boolean|nil
---@return boolean
function Api.AurasReadable(inCombat)
    local status, result = call(lookup("C_Secrets", "ShouldAurasBeSecret"))
    if status == "ok" and type(result[1]) == "boolean" then return not result[1] end
    return not inCombat
end

-- One aura of the player (kind "buff") or the player's on the target (kind "debuff"), looked up by spell name.
---@param kind string
---@param name string
---@return string status "ok" (aura), "none" (not there), "secret", "missing" or "error"
---@return table|nil aura { expires: number (0 = no end), duration: number }
function Api.Aura(kind, name)
    local unit, filter = "player", "HELPFUL"
    if kind == "debuff" then unit, filter = "target", "HARMFUL|PLAYER" end
    return Api.AuraOn(unit, name, filter)
end

-- One aura on a unit by spell name, e.g. the player's own heal over time on a group member ("HELPFUL|PLAYER").
---@param unit string
---@param name string
---@param filter string
---@return string status "ok", "none", "secret", "missing" or "error"
---@return table|nil aura { expires: number (0 = no end), duration: number }
function Api.AuraOn(unit, name, filter)
    local status, result = call(lookup("C_UnitAuras", "GetAuraDataBySpellName"), unit, name, filter)
    if status ~= "ok" then return status, nil end
    local aura = result[1]
    if type(aura) ~= "table" then return "error", nil end
    local expires, duration = plain(aura.expirationTime), plain(aura.duration)
    if type(expires) ~= "number" then return "secret", nil end
    return "ok", { expires = expires, duration = type(duration) == "number" and duration or 0 }
end

-- A unit's name: false when the unit does not exist, nil when the client hides it.
---@param unit string
---@return string|false|nil
function Api.UnitName(unit)
    local existsStatus, exists = call(lookup(nil, "UnitExists"), unit)
    local present = asBoolean(existsStatus, exists[1])
    if present == false then return false end
    if present == nil then return nil end
    local status, result = call(lookup(nil, "UnitName"), unit)
    if status == "ok" and type(plain(result[1])) == "string" then return result[1] end
    return nil
end

-- The target name a cast event carries, or nil when hidden or empty.
---@param value any
---@return string|nil
function Api.PlainName(value)
    local name = plain(value)
    if type(name) == "string" and name ~= "" then return name end
    return nil
end

---@return boolean|nil hasTarget
---@return boolean|nil canAttack
function Api.Target()
    local existsStatus, exists = call(lookup(nil, "UnitExists"), "target")
    local hasTarget = asBoolean(existsStatus, exists[1])
    if not hasTarget then return hasTarget, nil end
    local attackStatus, attack = call(lookup(nil, "UnitCanAttack"), "player", "target")
    return hasTarget, asBoolean(attackStatus, attack[1])
end

-- Whether the target casts or channels. The client hides what is cast but answers nothing when nothing is cast, so
-- the answer is "something came back" (tested with issecretvalue, never compared).
---@return boolean|nil casting nil when the client would not say
function Api.TargetCasting()
    local unknown = false
    for _, name in ipairs({ "UnitCastingInfo", "UnitChannelInfo" }) do
        local status = call(lookup(nil, name), "target")
        if status == "ok" or status == "secret" then return true end
        if status ~= "none" then unknown = true end
    end
    if unknown then return nil end
    return false
end

-- The dispel types (Magic, Poison, Disease, Curse) of the auras on some units; nil when any of them cannot be read.
---@param units string[]
---@param filter string "HARMFUL" or "HELPFUL"
---@return table<string, boolean>|nil types
function Api.AuraTypes(units, filter)
    local getAura = lookup("C_UnitAuras", "GetAuraDataByIndex")
    if not getAura then return nil end
    local types = {}
    for _, unit in ipairs(units) do
        local existsStatus, exists = call(lookup(nil, "UnitExists"), unit)
        if existsStatus ~= "ok" and existsStatus ~= "none" then return nil end
        if existsStatus == "ok" and exists[1] then
            for index = 1, MAX_AURAS do
                local status, result = call(getAura, unit, index, filter)
                if status == "none" then break end
                if status ~= "ok" or type(result[1]) ~= "table" then return nil end
                local dispel = plain(result[1].dispelName)
                if type(dispel) == "string" and dispel ~= "" then types[dispel] = true end
            end
        end
    end
    return types
end

---@param spellId number
---@return boolean|nil known
function Api.IsSpellKnown(spellId)
    local status, result = call(lookup("C_SpellBook", "IsSpellKnown") or lookup(nil, "IsSpellKnown"), spellId)
    return asBoolean(status, result[1])
end

-- The spells the character knows (not passive), one entry per name: the highest rank, as the spellbook lists ranks
-- from low to high.
---@return table[] spells { id, name } in spellbook order; empty when the spellbook cannot be read
function Api.SpellbookSpells()
    local book = rawget(_G, "C_SpellBook")
    local spells, indexByName = {}, {}
    if type(book) ~= "table" then return spells end
    local enum = rawget(_G, "Enum")
    -- learned spells only: the book also lists future spells and flyouts
    local spellType = type(enum) == "table" and type(enum.SpellBookItemType) == "table" and enum.SpellBookItemType.Spell or nil
    local linesStatus, lines = call(book.GetNumSpellBookSkillLines)
    if linesStatus ~= "ok" or type(lines[1]) ~= "number" then return spells end
    for line = 1, lines[1] do
        local infoStatus, info = call(book.GetSpellBookSkillLineInfo, line)
        local skillLine = info[1]
        if infoStatus == "ok" and type(skillLine) == "table" and type(plain(skillLine.itemIndexOffset)) == "number"
            and type(plain(skillLine.numSpellBookItems)) == "number" then
            for slot = skillLine.itemIndexOffset + 1, skillLine.itemIndexOffset + skillLine.numSpellBookItems do
                local itemStatus, item = call(book.GetSpellBookItemInfo, slot, 0)
                local entry = item[1]
                if itemStatus == "ok" and type(entry) == "table" and type(plain(entry.spellID)) == "number"
                    and plain(entry.isPassive) ~= true and (not spellType or plain(entry.itemType) == spellType) then
                    local name = Api.SpellName(entry.spellID) or plain(entry.name)
                    if type(name) == "string" then
                        local index = indexByName[name] or (#spells + 1)
                        indexByName[name] = index
                        spells[index] = { id = entry.spellID, name = name }
                    end
                end
            end
        end
    end
    return spells
end

---@param spellId number
---@return number|string texture (question mark when unknown)
function Api.SpellTexture(spellId)
    local status, result = call(lookup("C_Spell", "GetSpellTexture"), spellId)
    if status == "ok" and plain(result[1]) then return result[1] end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- The action slots that hold this spell (any rank: matched by name when the id is not on a bar).
---@param spellId number
---@param name string|nil
---@return integer[] slots
function Api.SlotsForSpell(spellId, name)
    local found = {}
    local status, result = call(lookup("C_ActionBar", "FindSpellActionButtons"), spellId)
    if status == "ok" and type(result[1]) == "table" then
        for _, slot in ipairs(result[1]) do
            if type(plain(slot)) == "number" then found[#found + 1] = slot end
        end
    end
    if #found > 0 or not name then return found end
    local slots, spellIdBySlot = Api.SpellSlots(ACTION_SLOTS)
    for _, slot in ipairs(slots) do
        if Api.SpellName(spellIdBySlot[slot]) == name then found[#found + 1] = slot end
    end
    return found
end

---@param command string
---@return string|nil key
function Api.BindingKey(command)
    local status, result = call(lookup(nil, "GetBindingKey"), command)
    if status == "ok" and type(plain(result[1])) == "string" then return result[1] end
    return nil
end

---@return string key "Name-Realm" of the logged-in character
---@return string|nil classTag e.g. "SHAMAN"
function Api.Character()
    local nameStatus, name = call(lookup(nil, "UnitName"), "player")
    local realmStatus, realm = call(lookup(nil, "GetRealmName"))
    local classStatus, class = call(lookup(nil, "UnitClass"), "player")
    local key = (nameStatus == "ok" and plain(name[1]) or "?") .. "-" .. (realmStatus == "ok" and plain(realm[1]) or "?")
    return key, classStatus == "ok" and plain(class[2]) or nil
end

---@return number seconds
function Api.Now()
    local status, result = call(lookup(nil, "GetTime"))
    return status == "ok" and result[1] or 0
end
