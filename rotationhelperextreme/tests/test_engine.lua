-- Store, Keys, Tracker and Rules: the pure modules behind the window, the editor and the validation panel.
local function load(...)
    local addon = {}
    for _, path in ipairs({ ... }) do assert(loadfile(path))("RotationHelperExtreme", addon) end
    return addon
end

local function engine()
    return load("Core/Data/Store.lua", "Core/Data/Keys.lua", "Core/Engine/Tracker.lua", "Core/Engine/Rules.lua", "Core/Engine/Journal.lua", "Core/Data/Catalog.lua")
end

-- Facts of one moment; `auras` maps "buff:<name>" to a state, everything else defaults to ready and usable.
local function facts(fields)
    local result = { now = 100, inCombat = false, hasTarget = true, canAttack = true, spells = {}, totems = {},
        names = { [1] = "Alpha", [2] = "Beta", [3] = "Gamma" }, durations = {}, auras = {} }
    for key, value in pairs(fields or {}) do result[key] = value end
    for id in pairs(result.names) do
        result.spells[id] = result.spells[id] or { ready = true, usable = true }
    end
    result.aura = function(kind, name) return result.auras[kind .. ":" .. name] or { up = nil, source = "hidden" } end
    return result
end

return {
    ["store: new database, shaman preset, active profile per character"] = function(h)
        local addon = engine()
        local Store = addon.Store
        local saved = Store.Init(nil, "Me-Realm", "SHAMAN")
        h.equal(saved.schema, Store.SCHEMA)
        h.truthy(saved.profiles[Store.DEFAULT_PROFILE] and saved.profiles[Store.SHAMAN_PROFILE])
        local name, profile = Store.Active()
        h.equal(name, Store.SHAMAN_PROFILE)
        h.equal(#profile.rules, 5)
        Store.Init(saved, "Alt-Realm", "WARRIOR")
        h.equal((Store.Active()), Store.DEFAULT_PROFILE)
    end,

    ["store: migration from schema 1 keeps the probe; the preset comes back only once"] = function(h)
        local Store = engine().Store
        local saved = Store.Init({ schema = 1, probe = { runs = { {} }, drops = {} } }, "Me-Realm", "SHAMAN")
        h.equal(#saved.probe.runs, 1)
        h.equal(saved.schema, 2)
        Store.DeleteProfile(Store.SHAMAN_PROFILE)
        Store.Init(saved, "Me-Realm", "SHAMAN")
        h.equal(saved.profiles[Store.SHAMAN_PROFILE], nil, "a deleted preset stays deleted")
    end,

    ["store: profile create, copy, rename, delete; never without a profile"] = function(h)
        local Store = engine().Store
        local saved = Store.Init({}, "Me-Realm", "SHAMAN")
        h.equal(Store.CreateProfile("  ", nil), false)
        h.truthy(Store.CreateProfile("Dungeon", Store.SHAMAN_PROFILE))
        h.equal(#saved.profiles.Dungeon.rules, 5)
        h.truthy(saved.profiles.Dungeon.rules[1] ~= saved.profiles[Store.SHAMAN_PROFILE].rules[1], "a copy, not shared")
        h.equal(Store.CreateProfile("Dungeon"), false)
        h.truthy(Store.SetActive("Dungeon"))
        h.truthy(Store.RenameProfile("Dungeon", "Raid"))
        h.equal((Store.Active()), "Raid")
        for _, name in ipairs(Store.ProfileNames()) do Store.DeleteProfile(name) end
        local name, profile = Store.Active()
        h.equal(name, Store.DEFAULT_PROFILE)
        h.equal(#profile.rules, 0)
        h.equal(#Store.CleanName(string.rep("x", 80)), Store.MAX_NAME_LENGTH)
    end,

    ["store: rules add, move, remove"] = function(h)
        local Store = engine().Store
        Store.Init({}, "Me-Realm", "WARRIOR")
        local _, profile = Store.Active()
        Store.AddRule(profile, 1); Store.AddRule(profile, 2); Store.AddRule(profile, 3)
        h.equal(Store.MoveRule(profile, 3, -1), 2)
        h.equal(profile.rules[2].spell, 3)
        h.equal(Store.MoveRule(profile, 1, -1), 1, "the first rule cannot move up")
        Store.RemoveRule(profile, 1)
        h.equal(#profile.rules, 2)
        h.equal(profile.rules[1].spell, 3)
    end,

    ["rules: conditions read as plain sentences, negated ones too"] = function(h)
        local addon = engine()
        local Rules, Store = addon.Rules, addon.Store
        local names = { [1] = "Stormstrike", [2] = "Lightning Shield", [3] = "Flame Shock" }
        local function nameOf(id) return names[id] end
        local function say(kind, fields) return Rules.Describe(Store.NewCondition(kind, fields), 1, nameOf) end
        h.equal(say("ready"), "Stormstrike is ready")
        h.equal(say("ready", { negate = true }), "Stormstrike is on cooldown")
        h.equal(say("buff", { spell = 2, negate = true }), "my buff Lightning Shield is missing")
        h.equal(say("buff", { spell = 2, seconds = 5 }), "my buff Lightning Shield has at least 5 s left")
        h.equal(say("debuff", { spell = 3, seconds = 2, negate = true }), "Flame Shock on the target has less than 2 s left or is missing")
        h.equal(say("totem", { slot = 4, seconds = 3, negate = true }), "Air totem has 3 s or less left, or none is down")
        h.equal(say("totem", { slot = 1 }), "Fire totem is down")
        h.equal(say("target", { negate = true }), "I have no attackable target")
        h.equal(say("combat"), "I am in combat")
    end,

    ["journal: casts scored against the recommendation, with a short grace after it moves on"] = function(h)
        local Journal = engine().Journal
        local fights = {}
        local fight = Journal.Start(fights, 100, "P")
        Journal.Recommend(fight, 100, "Stormstrike")
        Journal.Recommend(fight, 100.1, "Stormstrike")
        h.equal(#fight.entries, 1, "an unchanged recommendation is not logged again")
        h.equal(Journal.Cast(fight, 100.5, "Stormstrike", true), true)
        Journal.Recommend(fight, 101, "Earth Shock")
        h.equal(Journal.Cast(fight, 101.3, "Stormstrike", true), true, "within the grace after the change")
        h.equal(Journal.Cast(fight, 103, "Stormstrike", true), false)
        h.equal(Journal.Cast(fight, 103.5, "Hearthstone", false), nil)
        Journal.Stop(fight, 110)
        h.equal(fight.casts, 3)
        h.equal(fight.matched, 2)
        h.equal(fight.other, 1)
        h.equal(Journal.Summary(fight), "P, 10 s: 2 of 3 rotation casts as recommended (67%), 1 other casts")
        local lines = Journal.Lines(fight)
        h.equal(lines[#lines - 1], "   3.0 s  cast:  Stormstrike  but Earth Shock was shown")
        for index = 1, Journal.MAX_FIGHTS + 2 do Journal.Start(fights, 200 + index, "P") end
        h.equal(#fights, Journal.MAX_FIGHTS)
    end,

    ["catalog: scan an id range in slices, search by name or id"] = function(h)
        local Catalog = engine().Catalog
        local known = { [5] = "Flame Shock", [8] = "Flame Shock", [9] = "Shock and Awe", [12] = "Earth Shock", [14] = "" }
        local scan = Catalog.NewScan(1, 14)
        h.equal(Catalog.Step(scan, 10, function(id) return known[id] end), false)
        h.equal(Catalog.Progress(scan), 10 / 14)
        h.equal(Catalog.Step(scan, 10, function(id) return known[id] end), true)
        h.equal(scan.found, 4, "an empty name is skipped")
        local results, total = Catalog.Search(scan.names, "  SHOCK ")
        h.equal(total, 4)
        h.equal(results[1].name, "Shock and Awe", "a name starting with the query comes first")
        h.equal(results[2].id, 5)
        results = Catalog.Search(scan.names, "flame shock")
        h.equal(#results, 2)
        h.equal(Catalog.Search(scan.names, "12")[1].name, "Earth Shock")
        h.equal(#Catalog.Search(scan.names, "shock", 1), 1)
        h.equal(#Catalog.Search(scan.names, ""), 0)
        h.equal(Catalog.NewScan(-5, "x").from, 1)
    end,

    ["store: conditions add, remove, kind change keeps fields sane"] = function(h)
        local Store = engine().Store
        local rule = Store.NewRule(1)
        h.equal(Store.AddCondition(rule, "buff"), 1)
        h.equal(Store.AddCondition(rule, "nonsense"), 2)
        h.equal(rule.conditions[2].kind, "ready", "an unknown kind falls back to ready")
        Store.SetConditionKind(rule.conditions[1], "totem")
        h.equal(rule.conditions[1].slot, 4, "a totem condition gets a slot")
        Store.SetConditionKind(rule.conditions[1], "nonsense")
        h.equal(rule.conditions[1].kind, "totem", "an unknown kind is ignored")
        Store.RemoveCondition(rule, 1)
        h.equal(#rule.conditions, 1)
        Store.RemoveCondition(rule, 9)
        h.equal(#rule.conditions, 1)
    end,

    ["keys: slot to binding command, short key text"] = function(h)
        local Keys = engine().Keys
        h.equal(Keys.CommandForSlot(3), "ACTIONBUTTON3")
        h.equal(Keys.CommandForSlot(61), "MULTIACTIONBAR1BUTTON1")
        h.equal(Keys.CommandForSlot(36), "MULTIACTIONBAR3BUTTON12")
        h.equal(Keys.CommandForSlot(170), "MULTIACTIONBAR7BUTTON2")
        h.equal(Keys.CommandForSlot(13), nil)
        h.equal(Keys.Short("SHIFT-3"), "S3")
        h.equal(Keys.Short("CTRL-ALT-NUMPAD5"), "CAN5")
        h.equal(Keys.Short(nil), "")
    end,

    ["tracker: live read, pre-combat carry-over, cast timer, learned duration"] = function(h)
        local Tracker = engine().Tracker
        local tracker = Tracker.New()
        Tracker.Live(tracker, "buff:Shield", { expires = 700, duration = 600 }, 100)
        local state = Tracker.State(tracker, "buff", "Shield", 100, true)
        h.equal(state.source, "live"); h.equal(state.up, true); h.equal(state.remaining, 600)
        state = Tracker.State(tracker, "buff", "Shield", 200, false)
        h.equal(state.source, "pre-combat"); h.equal(state.remaining, 500)
        Tracker.Cast(tracker, "Shield", 250)
        state = Tracker.State(tracker, "buff", "Shield", 260, false, 600)
        h.equal(state.source, "timer"); h.equal(state.remaining, 590)
        state = Tracker.State(tracker, "buff", "Shield", 900, false, 600)
        h.equal(state.up, false, "the timer ran out")
    end,

    ["tracker: hidden from the start is unknown, not missing"] = function(h)
        local Tracker = engine().Tracker
        local state = Tracker.State(Tracker.New(), "buff", "Shield", 5, false)
        h.equal(state.up, nil); h.equal(state.source, "hidden")
    end,

    ["tracker: cast without any duration is up with an unknown end"] = function(h)
        local Tracker = engine().Tracker
        local tracker = Tracker.New()
        Tracker.Cast(tracker, "Shield", 10)
        local state = Tracker.State(tracker, "buff", "Shield", 20, false, nil)
        h.equal(state.up, true); h.equal(state.remaining, nil)
    end,

    ["tracker: missing before combat stays missing; a live read newer than the cast wins"] = function(h)
        local Tracker = engine().Tracker
        local tracker = Tracker.New()
        Tracker.Live(tracker, "buff:Shield", nil, 10)
        h.equal(Tracker.State(tracker, "buff", "Shield", 20, false).up, false)
        Tracker.Cast(tracker, "Shield", 30)
        Tracker.Live(tracker, "buff:Shield", nil, 40)
        local state = Tracker.State(tracker, "buff", "Shield", 41, false, 600)
        h.equal(state.up, false); h.equal(state.source, "pre-combat")
    end,

    ["tracker: a target change resets debuffs; a cast on the new target counts"] = function(h)
        local Tracker = engine().Tracker
        local tracker = Tracker.New()
        Tracker.Cast(tracker, "Flame", 10)
        h.equal(Tracker.State(tracker, "debuff", "Flame", 12, false, 12).up, true)
        Tracker.TargetChanged(tracker, 15)
        h.equal(Tracker.State(tracker, "debuff", "Flame", 16, false, 12).up, false)
        Tracker.Cast(tracker, "Flame", 17)
        h.equal(Tracker.State(tracker, "debuff", "Flame", 18, false, 12).up, true)
    end,

    ["rules: first passing rule wins, queue holds each spell once"] = function(h)
        local Rules, Store = engine().Rules, engine().Store
        local profile = { rules = { Store.NewRule(1), Store.NewRule(2), Store.NewRule(1), Store.NewRule(3) } }
        local evaluation = Rules.Evaluate(profile, facts())
        h.equal(evaluation.queue[1].spell, 1)
        h.equal(#evaluation.queue, 3)
        h.equal(evaluation.queue[3].spell, 3)
    end,

    ["rules: on cooldown, out of mana, hidden cooldown"] = function(h)
        local addon = engine()
        local Rules, Store = addon.Rules, addon.Store
        local profile = { rules = { Store.NewRule(1), Store.NewRule(2), Store.NewRule(3) } }
        local evaluation = Rules.Evaluate(profile, facts({ spells = {
            [1] = { ready = false, usable = true, remaining = 4 },
            [2] = { ready = true, usable = false, noMana = true },
            [3] = { ready = nil, usable = true } } }))
        h.equal(evaluation.results[1].state, "fail")
        h.truthy(evaluation.results[1].checks[1].detail:find("4.0 s left", 1, true), evaluation.results[1].checks[1].detail)
        h.equal(evaluation.results[2].checks[2].detail, "not enough mana")
        h.equal(evaluation.results[3].state, "unknown", "a hidden cooldown never passes")
        h.equal(#evaluation.queue, 0)
    end,

    ["rules: buff missing, threshold, negate, unknown end, disabled checks and rules"] = function(h)
        local addon = engine()
        local Rules, Store = addon.Rules, addon.Store
        local missing = Store.NewRule(1, { Store.NewCondition("buff", { negate = true }) })
        local refresh = Store.NewRule(2, { Store.NewCondition("buff", { spell = 1, seconds = 30, negate = true }) })
        local endUnknown = Store.NewRule(3, { Store.NewCondition("buff", { spell = 3, seconds = 5 }) })
        local f = facts({ auras = { ["buff:Alpha"] = { up = true, remaining = 20, source = "timer" },
            ["buff:Gamma"] = { up = true, remaining = nil, source = "timer" } } })
        local evaluation = Rules.Evaluate({ rules = { missing, refresh, endUnknown } }, f)
        h.equal(evaluation.results[1].state, "fail", "Alpha is up")
        h.equal(evaluation.results[2].state, "pass", "Alpha has less than 30 s")
        h.equal(evaluation.results[2].checks[3].source, "timer")
        h.equal(evaluation.results[3].state, "unknown", "a threshold on an unknown end is unknown")
        endUnknown.conditions[1].enabled = false
        h.equal(Rules.Evaluate({ rules = { endUnknown } }, f).results[1].state, "pass")
        endUnknown.enabled = false
        h.equal(Rules.Evaluate({ rules = { endUnknown } }, f).results[1].state, "off")
    end,

    ["rules: any-of conditions (this or that), the own spell stays required"] = function(h)
        local addon = engine()
        local Rules, Store = addon.Rules, addon.Store
        local rule = Store.NewRule(1, { Store.NewCondition("debuff", { spell = 2 }), Store.NewCondition("combat") })
        rule.match = "any"
        local f = facts({ inCombat = false, auras = { ["debuff:Beta"] = { up = true, remaining = 5, source = "timer" } } })
        h.equal(Rules.EvaluateRule(rule, f).state, "pass", "the debuff alone is enough")
        f.auras["debuff:Beta"] = { up = false, source = "timer" }
        h.equal(Rules.EvaluateRule(rule, f).state, "fail", "neither holds")
        f.inCombat = nil
        h.equal(Rules.EvaluateRule(rule, f).state, "unknown", "one false, one hidden")
        f.inCombat = true
        f.spells[1] = { ready = false, usable = true }
        h.equal(Rules.EvaluateRule(rule, f).state, "fail", "any-of does not cover the own spell's cooldown")
        f.spells[1] = { ready = true, usable = true }
        rule.conditions[1].enabled, rule.conditions[2].enabled = false, false
        h.equal(Rules.EvaluateRule(rule, f).state, "pass", "no enabled condition: only the spell itself counts")
    end,

    ["rules: totem, combat, target and another spell's cooldown"] = function(h)
        local addon = engine()
        local Rules, Store = addon.Rules, addon.Store
        local totem = Store.NewRule(1, { Store.NewCondition("totem", { slot = 4, seconds = 3, negate = true }) })
        local filler = Store.NewRule(2, { Store.NewCondition("target"), Store.NewCondition("combat"),
            Store.NewCondition("ready", { spell = 1, negate = true }) })
        local f = facts({ totems = { [4] = 10 }, inCombat = true, spells = { [1] = { ready = false, usable = true } } })
        local evaluation = Rules.Evaluate({ rules = { totem, filler } }, f)
        h.equal(evaluation.results[1].state, "fail", "air totem has 10 s")
        h.equal(evaluation.results[2].state, "pass")
        h.equal(evaluation.queue[1].spell, 2)
        h.truthy(Rules.Reason(evaluation):find("rule 2", 1, true))
        f.totems[4] = 0
        f.spells[1].ready = true
        evaluation = Rules.Evaluate({ rules = { totem, filler } }, f)
        h.equal(evaluation.queue[1].spell, 1, "no air totem: the totem rule wins")
        f.totems[4] = nil
        h.equal(Rules.Evaluate({ rules = { totem } }, f).results[1].state, "unknown")
        f.hasTarget = false
        h.equal(Rules.Evaluate({ rules = { filler } }, f).results[1].state, "fail")
    end,

    ["rules: the shaman preset with a fresh character in combat"] = function(h)
        local addon = engine()
        local Rules, Store = addon.Rules, addon.Store
        local profile = Store.ShamanPreset()
        local names = { [10613] = "Windfury", [10431] = "Shield", [425336] = "Farseer", [17364] = "Strike", [10412] = "Shock" }
        local f = facts({ names = names, inCombat = true, totems = { [4] = 50 },
            auras = { ["buff:Shield"] = { up = true, remaining = 300, source = "pre-combat" },
                ["buff:Farseer"] = { up = true, remaining = 100, source = "pre-combat" } } })
        h.equal(Rules.Evaluate(profile, f).queue[1].spell, 17364, "everything up: Stormstrike")
        f.spells[17364] = { ready = false, usable = true }
        h.equal(Rules.Evaluate(profile, f).queue[1].spell, 10412, "Stormstrike on cooldown: Earth Shock")
        f.auras["buff:Shield"] = { up = false, remaining = 0, source = "timer" }
        h.equal(Rules.Evaluate(profile, f).queue[1].spell, 10431, "Shield gone: Shield first")
    end,

    ["rules: target casting, group effect and target buff types (hidden in combat: the rule waits)"] = function(h)
        local addon = engine()
        local Store, Rules = addon.Store, addon.Rules
        local function value(condition, fields)
            return Rules.EvaluateCondition(condition, { spell = 1 }, facts(fields)).value
        end
        local casting = Store.NewCondition("casting")
        h.equal(value(casting, { targetCasting = true }), true)
        h.equal(value(casting, { targetCasting = false }), false)
        h.equal(value(casting, { targetCasting = nil }), nil)
        h.equal(value(casting, { hasTarget = false }), false)
        local poison = Store.NewCondition("groupdebuff")
        h.equal(poison.dispel, "Poison", "a new group condition starts with Poison")
        h.equal(value(poison, { groupDebuffTypes = { Poison = true } }), true)
        h.equal(value(poison, { groupDebuffTypes = { Magic = true } }), false)
        h.equal(value(poison, {}), nil, "in combat the types are hidden")
        local magic = Store.NewCondition("targetbuff")
        h.equal(magic.dispel, "Magic")
        h.equal(value(magic, { targetBuffTypes = { Magic = true } }), true)
        h.equal(value(magic, { hasTarget = false }), false)
        local rule = Store.NewRule(1, { magic })
        rule.checkReady = false
        h.equal(Rules.EvaluateRule(rule, facts({})).state, "unknown")
        local names = function() return "Purge" end
        h.truthy(Rules.Describe(magic, 1, names):find("Magic buff", 1, true))
        h.truthy(Rules.Describe(poison, 1, names):find("out of combat only", 1, true))
        h.equal(Rules.Describe(casting, 1, names), "the target is casting")
        local changed = Store.NewCondition("ready")
        Store.SetConditionKind(changed, "targetbuff")
        h.equal(changed.dispel, "Magic")
    end,

    ["templates: shaman healing from the spellbook, highest rank by name, unknown roles left out"] = function(h)
        local addon = load("Core/Data/Store.lua", "Core/Data/Templates.lua", "Core/Engine/Rules.lua")
        local Templates, S = addon.Templates, addon.Templates.SHAMAN
        local names = { [S.EARTH_SHOCK] = "Earth Shock", [S.WATER_SHIELD] = "Water Shield", [S.CHAIN_HEAL] = "Chain Heal",
            [8227] = "Flametongue Totem", [8071] = "Stoneskin Totem", [5675] = "Mana Spring Totem", [S.PURGE] = "Purge",
            [S.CURE_POISON] = "Cure Poison", [S.RIPTIDE] = "Riptide" }
        local book = { { id = 10412, name = "Earth Shock" }, { id = 8249, name = "Flametongue Totem" },
            { id = 10407, name = "Stoneskin Totem" }, { id = 10622, name = "Chain Heal" }, { id = 8012, name = "Purge" },
            { id = 526, name = "Cure Poison" } }
        local known = Templates.Resolver(book, function(id) return names[id] end,
            function(id) return id == S.WATER_SHIELD or id == S.RIPTIDE end)
        local profile, missing = Templates.ShamanHealing(known)
        local spells = {}
        for index, rule in ipairs(profile.rules) do spells[index] = rule.spell end
        h.equal(table.concat(spells, ","), "10412,408510,8249,10407,526,8012,408521,10622")
        h.equal(profile.rules[1].conditions[2].kind, "casting", "Earth Shock interrupts first")
        h.equal(profile.rules[3].conditions[1].slot, 1)
        h.equal(profile.rules[4].conditions[1].slot, 2)
        h.equal(#missing, 3, "no water totem, no air totem, no Cure Disease")
        h.equal(missing[1], 5675)
        local Store = addon.Store
        local saved = Store.Init({}, "Me-Realm", "SHAMAN")
        h.truthy(Store.CreateProfileFrom("Heal", profile))
        h.equal(#saved.profiles.Heal.rules, 8)
        h.truthy(saved.profiles.Heal.rules[1] ~= profile.rules[1], "the profile holds a copy")
        h.equal(Store.CreateProfileFrom("Heal", profile), false)
        for _, entry in ipairs(Templates.LIST) do
            h.truthy(type(entry.name) == "string" and entry.name ~= "" and type(entry.build) == "function", "a listed template")
            local built, gaps = entry.build(function() return nil end)
            h.equal(#built.rules, 0, entry.name .. ": nothing known, no rule")
            h.truthy(#gaps > 0, entry.name .. ": every role reported missing")
        end
    end,

    ["rules: priority levels, same-level runs in the queue; up-next count kept within 0..8"] = function(h)
        local addon = engine()
        local Store, Rules = addon.Store, addon.Rules
        local rules = { Store.NewRule(1), Store.NewRule(2), Store.NewRule(3), Store.NewRule(4) }
        rules[2].samePriority = true
        rules[1].samePriority = true
        h.equal(table.concat(Rules.Levels(rules), ","), "1,1,2,3", "the first rule has no rule above to share with")
        rules[4].samePriority = true
        local names = { [1] = "Alpha", [2] = "Beta", [3] = "Gamma", [4] = "Delta" }
        local evaluation = Rules.Evaluate({ rules = rules }, facts({ names = names }))
        h.equal(#evaluation.queue, 4)
        h.equal(evaluation.queue[4].level, 2)
        local runs = Rules.SameLevelRuns(evaluation.queue, 4)
        h.equal(#runs, 2)
        h.equal(runs[1].first, 1); h.equal(runs[1].last, 2)
        h.equal(runs[2].first, 3); h.equal(runs[2].last, 4)
        h.equal(#Rules.SameLevelRuns(evaluation.queue, 3), 1, "a run cut by the icon count is not drawn")
        h.equal(#Rules.SameLevelRuns({}, 4), 0)
        Store.Init({}, "Me-Realm", "SHAMAN")
        h.equal(Store.NextCount(), Store.DEFAULT_NEXT_COUNT)
        h.equal(Store.SetNextCount(12), 8)
        h.equal(Store.SetNextCount(-1), 0)
        h.equal(Store.SetNextCount("x"), Store.DEFAULT_NEXT_COUNT)
        Store.Saved().display.nextCount = "junk"
        h.equal(Store.NextCount(), Store.DEFAULT_NEXT_COUNT)
    end,

    ["tracker and rules: my heal over time on my target, followed by the target's name"] = function(h)
        local addon = engine()
        local Tracker, Store, Rules = addon.Tracker, addon.Store, addon.Rules
        local tracker = Tracker.New()
        local function state(unitName, now, readable, duration)
            return Tracker.State(tracker, Tracker.OnKind(unitName), "Riptide", now, readable, duration)
        end
        h.equal(state("Bob", 10, false, 15).up, false, "never cast on Bob: not there")
        Tracker.CastOn(tracker, "Riptide", "Bob", 10)
        local onBob = state("Bob", 20, false, 15)
        h.equal(onBob.up, true); h.equal(onBob.remaining, 5); h.equal(onBob.source, "timer")
        h.equal(state("Bob", 26, false, 15).up, false, "ran out")
        h.equal(state("Ann", 20, false, 15).up, false, "cast on Bob, not on Ann")
        Tracker.Live(tracker, Tracker.Key(Tracker.OnKind("Ann"), "Riptide"), { expires = 40, duration = 15 }, 30)
        h.equal(state("Ann", 35, false, 15).source, "pre-combat")
        local condition = Store.NewCondition("targetmybuff", { negate = true })
        local rule = { spell = 1 }
        local function value(unitName, now)
            local f = facts({ unitNames = { target = unitName }, durations = { ["hot:Alpha"] = 15 } })
            f.aura = function(kind, name, duration) return Tracker.State(tracker, kind, name, now, false, duration) end
            return Rules.EvaluateCondition(condition, rule, f).value
        end
        h.equal(value("Cid", 50), true, "Riptide missing on Cid: cast it")
        Tracker.CastOn(tracker, "Alpha", "Cid", 50)
        h.equal(value("Cid", 55), false, "just cast on Cid")
        h.equal(value(nil, 55), nil, "the target's name hidden: unknown")
        h.equal(value(false, 55), true, "no target: nothing of mine on it")
        h.equal(Rules.Describe(condition, 1, function() return "Riptide" end), "my Riptide on my target is missing")
    end,

    ["rules: a hidden buff believed at most combatTrust seconds (a used-up shield comes back)"] = function(h)
        local addon = engine()
        local Tracker, Store, Rules = addon.Tracker, addon.Store, addon.Rules
        local tracker = Tracker.New()
        Tracker.Cast(tracker, "Alpha", 100)
        local condition = Store.NewCondition("buff", { negate = true, combatTrust = 30 })
        local function check(now)
            local f = facts({ now = now, durations = { ["buff:Alpha"] = 600 } })
            f.aura = function(kind, name, duration) return Tracker.State(tracker, kind, name, now, false, duration) end
            return Rules.EvaluateCondition(condition, { spell = 1 }, f)
        end
        local early = check(110)
        h.equal(early.value, false, "cast 10 s ago: still believed up")
        h.equal(early.source, "guess")
        h.truthy(early.detail:find("20.0 s left", 1, true), early.detail)
        local late = check(131)
        h.equal(late.value, true, "after 30 s it counts as gone: recommended again")
        h.equal(late.source, "guess")
        Tracker.Live(tracker, "buff:Alpha", { expires = 1000, duration = 600 }, 200)
        Tracker.CombatStarted(tracker, 205)
        h.equal(check(220).value, false, "read before the fight: believed from the pull")
        h.equal(check(236).value, true)
        condition.combatTrust = nil
        h.equal(check(236).value, false, "no limit: the full duration")
        condition.combatTrust = 30
        h.truthy(Rules.Describe(condition, 1, function() return "Water Shield" end):find("gone after 30 s", 1, true))
    end,
}
