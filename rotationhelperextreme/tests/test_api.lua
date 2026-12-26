-- Api: a probe sample never raises, whether the client hides every value, lacks the APIs or raises from them.
local SECRET = setmetatable({}, {
    __index = function() error("indexed a secret") end,
    __eq = function() error("compared a secret") end,
    __lt = function() error("compared a secret") end,
    __add = function() error("did arithmetic on a secret") end,
    __concat = function() error("concatenated a secret") end,
})

local NAMES = { "issecretvalue", "InCombatLockdown", "IsInInstance", "GetBuildInfo", "GetSpellInfo", "GetTotemInfo",
    "GetSpellCooldown", "IsUsableSpell", "UnitPower", "UnitPowerMax", "UnitHealth", "UnitHealthMax", "UnitHealthPercent",
    "UnitExists", "UnitCanAttack", "GetCursorInfo", "ClearCursor", "GetTime", "C_UnitAuras", "C_Spell", "C_AssistedCombat",
    "UnitAffectingCombat", "GetTotemTimeLeft", "GetActionInfo", "IsUsableAction", "GetActionCooldown", "IsCurrentAction",
    "C_Secrets", "C_ActionBar", "C_CurveUtil", "C_DurationUtil", "IsInRaid", "UnitInRange", "UnitIsDeadOrGhost",
    "UnitCastingInfo", "UnitChannelInfo", "CreateFrame", "C_SpellBook", "Enum", "UnitGUID", "UnitIsUnit", "UnitName" }

-- Runs `test` with the given client globals, then removes them again.
local function withClient(globals, test)
    for _, name in ipairs(NAMES) do _G[name] = globals[name] end
    local addon = {}
    assert(loadfile("Core/Probe/Tally.lua"))("RotationHelperExtreme", addon)
    assert(loadfile("Core/Game/Api.lua"))("RotationHelperExtreme", addon)
    local ok, problem = pcall(test, addon.Api)
    for _, name in ipairs(NAMES) do _G[name] = nil end
    if not ok then error(problem, 0) end
end

local function sample(Api, spellIds, actionSlots)
    local records, seen = {}, {}
    local details = {}
    Api.Sample(function(check, status, detail)
        records[check] = records[check] or {}
        records[check][status] = (records[check][status] or 0) + 1
        if detail then details[check] = detail end
    end, function(kind, spellId, name) seen[kind .. spellId] = name or true end, spellIds or {}, actionSlots or {})
    return records, seen, details
end

local function returning(...)
    local values = { n = select("#", ...), ... }
    return function() return unpack(values, 1, values.n) end
end

local function raising() error("blocked") end

local function client(value, extra)
    local globals = {
        issecretvalue = function(candidate) return rawequal(candidate, SECRET) end,
        InCombatLockdown = returning(value), IsInInstance = returning(value), UnitAffectingCombat = returning(value),
        GetTotemTimeLeft = returning(value), GetActionInfo = returning(value), IsUsableAction = returning(value),
        GetActionCooldown = returning(value), IsCurrentAction = returning(value),
        C_Secrets = { ShouldSpellCooldownBeSecret = returning(value) },
        GetTotemInfo = returning(value, value, value, value),
        UnitPower = returning(value), UnitPowerMax = returning(value), UnitHealth = returning(value),
        UnitHealthMax = returning(value), UnitHealthPercent = returning(value), UnitCanAttack = returning(value),
        UnitExists = returning(value), GetCursorInfo = returning(value), GetTime = returning(value),
        IsInRaid = returning(value), UnitInRange = returning(value), UnitIsDeadOrGhost = returning(value),
        UnitCastingInfo = returning(value), UnitChannelInfo = returning(value), CreateFrame = returning(value),
        UnitGUID = returning(value), UnitIsUnit = returning(value), UnitName = returning(value),
        C_UnitAuras = { GetAuraDataByIndex = returning(value), GetPlayerAuraBySpellID = returning(value) },
        C_Spell = { GetSpellCooldown = returning(value), IsSpellUsable = returning(value), GetSpellName = returning(value) },
        C_AssistedCombat = { GetNextCastSpell = returning(value), IsAvailable = returning(value) },
    }
    for name, replacement in pairs(extra or {}) do globals[name] = replacement end
    return globals
end

return {
    ["api: every value secret -> counted as secret, nothing raises"] = function(h)
        withClient(client(SECRET), function(Api)
            local records = sample(Api, { 8512 })
            h.equal(records.player_buff.secret, 1)
            h.equal(records.totem_present.secret, 4)
            h.equal(records.cooldown.secret, 1)
            h.equal(records.target_exists.secret, 1)
            h.equal(records.assisted_next.secret, 1)
            h.equal(records.target_health, nil, "no target reads without a known target")
            h.equal(records.group_exists.secret, 1, "a hidden group member is counted, not compared")
            h.equal(records.identity_target_is_focus.secret, 1)
            h.equal(Api.Status(SECRET), "secret")
            h.equal(Api.UnitName("target"), nil, "a hidden unit has no name, and is not reported absent")
            h.equal(Api.PlainName(SECRET), nil); h.equal(Api.PlainName(""), nil); h.equal(Api.PlainName("Bob"), "Bob")
            h.equal(records.display_bar.error, 1, "a frame that cannot be used is an error, not a crash")
            local lockdown, affecting = Api.CombatFlags()
            h.equal(lockdown, nil); h.equal(affecting, nil); h.equal(Api.InInstance(), nil)
            local records2 = sample(Api, {}, { 1 })
            h.equal(records2.action_usable.secret, 1)
            h.equal(records2.action_cooldown.secret, 1)
            local slots = Api.SpellSlots()
            h.equal(#slots, 0)
            local spellId, name, raw = Api.CursorSpell()
            h.equal(spellId, nil); h.equal(name, nil); h.equal(raw, "secret")
            local status, castId = Api.Cast(SECRET)
            h.equal(status, "secret"); h.equal(castId, nil)
        end)
    end,

    ["api: no client APIs at all -> counted as missing, nothing raises"] = function(h)
        withClient({}, function(Api)
            local records = sample(Api, { 8512 })
            h.equal(records.player_buff.missing, 1)
            h.equal(records.totem_present.missing, 1)
            h.equal(records.cooldown.missing, 1)
            h.equal(records.assisted_next, nil, "no assistant namespace, no check")
            h.equal(records.group_exists.missing, 1)
            h.equal(records.display_bar.missing, 1)
            h.truthy(Api.Namespaces().globals:find("absent: GetNumSpellTabs", 1, true))
            h.equal(Api.AssistedInfo().present, false)
            h.equal(Api.Now(), 0)
            local _, _, raw = Api.CursorSpell()
            h.equal(raw, "missing")
        end)
    end,

    ["api: every API raises -> counted as error, nothing raises"] = function(h)
        local globals = client(nil)
        for name, value in pairs(globals) do
            if type(value) == "function" and name ~= "issecretvalue" then globals[name] = raising end
            if type(value) == "table" then for key in pairs(value) do value[key] = raising end end
        end
        withClient(globals, function(Api)
            local records, _, details = sample(Api, { 8512 })
            h.truthy(tostring(details.player_buff):find("blocked", 1, true), "the error message reaches the record")
            h.equal(records.player_buff.error, 1)
            h.equal(records.cooldown.error, 1)
            h.equal(records.target_exists.error, 1)
            h.equal(records.group_exists.error, 1)
        end)
    end,

    ["api: readable values -> ok, buff ids seen, cursor spell read"] = function(h)
        local aurasGiven = 0
        withClient(client(nil, {
            InCombatLockdown = returning(true), IsInInstance = returning(false, "none"),
            UnitExists = returning(true), UnitHealth = returning(50), UnitHealthMax = returning(100),
            GetTotemInfo = function(slot) if slot == 1 then return true, "Windfury Totem", 10, 120 end return false, "", 0, 0 end,
            C_UnitAuras = {
                GetAuraDataByIndex = function(unit, index)
                    if unit == "player" and index <= 2 then aurasGiven = aurasGiven + 1; return { spellId = 100 + index, name = "Buff" .. index, expirationTime = 5 } end
                end,
            },
            C_Spell = { GetSpellCooldown = returning({ startTime = 1, duration = 6 }), GetSpellName = returning("Earth Shock") },
            GetCursorInfo = returning("spell", 12, "spell", 8042, 8042),
        }), function(Api)
            local records, seen = sample(Api, { 8042 })
            h.equal(records.player_buff.ok, 2)
            h.equal(records.player_buff_id.ok, 2)
            h.equal(aurasGiven, 2)
            h.equal(seen.buff101, "Buff1")
            h.equal(records.totem_present.ok, 4)
            h.equal(records.totem_start.ok, 1)
            h.equal(records.cooldown_duration.ok, 1)
            h.equal(records.target_health.ok, 1)
            h.equal(records.target_debuff.none, 1)
            local lockdown, affecting = Api.CombatFlags()
            h.equal(lockdown, true); h.equal(affecting, false, "UnitAffectingCombat returned nothing")
            h.equal(Api.InInstance(), false)
            local spellId, name = Api.CursorSpell()
            h.equal(spellId, 8042); h.equal(name, "Earth Shock")
        end)
    end,

    ["api: field scans, secrets values, action slots and aura updates"] = function(h)
        withClient(client(nil, {
            C_Spell = { GetSpellCooldown = returning({ startTime = SECRET, duration = SECRET, isEnabled = true }),
                GetSpellDisplayCount = returning("3") },
            C_Secrets = { ShouldSpellCooldownBeSecret = returning(true), NeedsTwoArguments = raising },
            GetActionInfo = function(slot) if slot == 3 then return "spell", 8042 end if slot == 4 then return "macro", 1 end end,
            GetActionCooldown = returning(0, 0, 1),
        }), function(Api)
            local records, _, details = sample(Api, { 8042 }, { 3 })
            h.equal(records["cooldown.isEnabled"].ok, 1)
            h.equal(records["cooldown.startTime"].secret, 1)
            h.equal(records.cooldown_start.secret, 1)
            h.equal(details["secrets.ShouldSpellCooldownBeSecret"], "true")
            h.equal(details["spell_display_count:8042"], "3", "the shown count is kept as a value")
            h.equal(records["secrets.NeedsTwoArguments"].error, 1)
            h.equal(records.action_cooldown_start.ok, 1)
            h.equal(records["action_display_count:3"].missing, 1, "no such API in this fake client")
            local slots, spellIdBySlot = Api.SpellSlots()
            h.equal(#slots, 1); h.equal(slots[1], 3); h.equal(spellIdBySlot[3], 8042)
            local auraRecords = {}
            local function record(check, status) auraRecords[check] = status end
            Api.RecordAuraUpdate(record, { isFullUpdate = false, addedAuras = { { spellId = SECRET, auraInstanceID = 7 } } })
            h.equal(auraRecords["unit_aura.info"], "ok")
            h.equal(auraRecords["unit_aura.added.spellId"], "secret")
            h.equal(auraRecords["unit_aura.added.auraInstanceID"], "ok")
            Api.RecordAuraUpdate(record, SECRET)
            h.equal(auraRecords["unit_aura.info"], "secret")
        end)
    end,

    ["api: group members, target buffs, target cast and a hidden value on a status bar"] = function(h)
        local shown = {}
        local bar = {
            Hide = function() end,
            SetMinMaxValues = function(_, _, top) if rawequal(top, SECRET) then error("secret range") end end,
            SetValue = function(_, value) shown.bar = value end,
            GetValue = function() return SECRET end,
            CreateFontString = function() return { SetText = function(_, text) shown.text = text end } end,
        }
        local present = { target = true, party1 = true, party2 = true }
        withClient(client(nil, {
            IsInRaid = returning(false),
            UnitExists = function(unit) return present[unit] or false end,
            UnitHealth = function(unit) if unit == "player" then return SECRET end return 50 end,
            UnitHealthMax = function(unit) if unit == "player" then return SECRET end return 100 end,
            UnitInRange = returning(true, true),
            CreateFrame = function() return bar end,
            C_UnitAuras = {
                GetAuraDataByIndex = function(unit, index, filter)
                    if unit == "party1" and index == 1 and (filter == "HARMFUL" or filter == "HARMFUL|RAID") then
                        return { spellId = 3600, name = "Venom", dispelName = "Poison", isStealable = false, expirationTime = 9 }
                    end
                    if unit == "target" and index == 1 and filter == "HELPFUL" then
                        return { spellId = 500, name = "Shield", dispelName = SECRET, isStealable = SECRET, expirationTime = 9 }
                    end
                end,
            },
            UnitCastingInfo = returning("Fireball", "", 1, 1000, 2500, false, 7, SECRET, 133),
            UnitChannelInfo = returning(),
        }), function(Api)
            local records, seen, details = sample(Api)
            h.equal(records.group_exists.ok, 2, "party1 and party2, then party3 is missing and the scan stops")
            h.equal(records.group_debuff.ok, 1)
            h.equal(records.identity_target_guid.none, 1, "the target exists: its GUID is asked (none here)")
            h.equal(records.identity_focus_guid, nil, "no focus, nothing asked")
            h.equal(Api.UnitName("focus"), false, "no focus")
            h.equal(records.group_debuff.none, 1, "party2 has no debuff")
            h.equal(records.group_debuff_dispel.ok, 1)
            h.equal(records.group_dispellable.ok, 1)
            h.equal(records.group_health_percent.none, 2)
            h.equal(seen.group_debuff3600, "Venom [Poison]")
            h.equal(seen.target_buff500, "Shield [no type]")
            h.equal(records.target_buff_dispel.secret, 1)
            h.equal(records.target_buff_stealable.secret, 1)
            h.equal(records["target_cast.casting"].ok, 1)
            h.equal(details["target_cast.casting.1"], "Fireball")
            h.equal(details["target_cast.casting.9"], "133")
            h.equal(records["target_cast.casting.8"].secret, 1)
            h.equal(records["target_cast.channel"].none, 1, "no channel: none, not missing")
            h.equal(records.display_source_health.secret, 1)
            h.equal(records.display_bar_range.error, 1)
            h.equal(records.display_bar_value.ok, 1)
            h.equal(records.display_bar_read.secret, 1)
            h.equal(records.display_text.ok, 1)
            h.truthy(rawequal(shown.bar, SECRET) and rawequal(shown.text, SECRET), "the hidden value reached the widgets")
            local castRecords = {}
            Api.SampleTargetCast(function(check, status) castRecords[check] = status end, "at_event")
            h.equal(castRecords["at_event.casting"], "ok")
        end)
    end,

    ["api: target casting from presence, dispel types, spellbook highest ranks"] = function(h)
        local casting, channel = SECRET, nil
        local inCombat = false
        withClient(client(nil, {
            UnitCastingInfo = function() return casting end,
            UnitChannelInfo = function() return channel end,
            UnitExists = function(unit) return unit == "player" or unit == "party1" or unit == "target" end,
            C_UnitAuras = {
                GetAuraDataByIndex = function(unit, index)
                    if inCombat then error("Auras cannot be accessed when secret") end
                    if unit == "party1" and index == 1 then return { dispelName = "Poison" } end
                    if unit == "party1" and index == 2 then return { dispelName = SECRET } end
                end,
            },
            Enum = { SpellBookItemType = { Spell = 1 } },
            C_SpellBook = {
                GetNumSpellBookSkillLines = returning(1),
                GetSpellBookSkillLineInfo = returning({ itemIndexOffset = 0, numSpellBookItems = 5 }),
                GetSpellBookItemInfo = function(slot)
                    return ({ { spellID = 8042, itemType = 1 }, { spellID = 10412, itemType = 1 },
                        { spellID = 20, itemType = 1, isPassive = true }, { spellID = 30, itemType = 2 },
                        { spellID = SECRET, itemType = 1 } })[slot]
                end,
                IsSpellKnown = function(id) return id == 408510 end,
            },
            C_Spell = { GetSpellName = function(id) return ({ [8042] = "Earth Shock", [10412] = "Earth Shock",
                [20] = "Passive", [30] = "Future" })[id] end },
        }), function(Api)
            h.equal(Api.TargetCasting(), true, "a hidden cast is still a cast")
            casting = nil
            h.equal(Api.TargetCasting(), false)
            channel = "Drain"
            h.equal(Api.TargetCasting(), true)
            local types = Api.AuraTypes({ "player", "party1", "party2" }, "HARMFUL")
            h.equal(types.Poison, true)
            inCombat = true
            h.equal(Api.AuraTypes({ "party1" }, "HARMFUL"), nil, "raising in combat: unknown, not none")
            local spells = Api.SpellbookSpells()
            h.equal(#spells, 1, "one entry per name, no passive, no future spell, no hidden id")
            h.equal(spells[1].id, 10412)
            h.equal(Api.IsSpellKnown(408510), true)
        end)
        withClient({}, function(Api)
            h.equal(Api.TargetCasting(), nil)
            h.equal(Api.AuraTypes({ "player" }, "HARMFUL"), nil)
            h.equal(#Api.SpellbookSpells(), 0)
        end)
    end,

    ["api: a buff followed by its instance id while auras are hidden"] = function(h)
        local hidden = false
        local present = { [71] = true, [72] = true }
        withClient(client(nil, {
            C_UnitAuras = {
                GetAuraDataByIndex = function(unit, index, filter)
                    if hidden then error("Auras cannot be accessed when secret") end
                    if unit == "player" and filter == "HELPFUL" and index <= 2 then
                        return { spellId = 408509 + index, auraInstanceID = 70 + index, name = "B" .. index, expirationTime = 0 }
                    end
                end,
                GetAuraDataByAuraInstanceID = function(_, instance) if present[instance] then return SECRET end end,
                GetUnitAuraInstanceIDs = returning(SECRET),
            },
        }), function(Api)
            sample(Api)
            hidden = true
            present[71] = nil
            local records = sample(Api)
            h.equal(records["aura_instance:408510"].none, 1, "the used-up shield answers nothing")
            h.equal(records["aura_instance:408511"].secret, 1, "a buff still there answers hidden")
            h.equal(records.aura_instance_ids.secret, 1)
            local updates = {}
            Api.RecordAuraUpdate(function(check, status) updates[check] = status end,
                { isFullUpdate = SECRET, removedAuraInstanceIDs = { 71 } })
            h.equal(updates["unit_aura.removedAuraInstanceIDs"], "ok")
            h.equal(updates["unit_aura.removedAuraInstanceIDs:408510"], "ok", "the removal names the known buff")
            Api.RecordAuraUpdate(function(check, status) updates[check] = status end, { removedAuraInstanceIDs = SECRET })
            h.equal(updates["unit_aura.removedAuraInstanceIDs"], "secret")
        end)
    end,
}
