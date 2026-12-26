-- Tally: classification of probe values, counting per context, limits, report.
local SECRET = {}
local function isSecretRaw(value) return rawequal(value, SECRET) end

local function tally()
    local addon = {}
    assert(loadfile("Core/Probe/Tally.lua"))("RotationHelperExtreme", addon)
    return addon.Tally
end

return {
    ["tally: context names, unknown when the client would not say"] = function(h)
        local Tally = tally()
        h.equal(Tally.Context(true, false), "combat:world")
        h.equal(Tally.Context(false, true), "idle:instance")
        h.equal(Tally.Context(nil, true), "unknown:instance")
        h.equal(Tally.Context(true, nil), "combat:unknown")
    end,

    ["tally: classify error, secret before nil, none, ok"] = function(h)
        local Tally = tally()
        h.equal(Tally.Classify(false, nil, isSecretRaw), "error")
        h.equal(Tally.Classify(true, SECRET, isSecretRaw), "secret")
        h.equal(Tally.Classify(true, nil, isSecretRaw), "none")
        h.equal(Tally.Classify(true, 0, isSecretRaw), "ok")
        h.equal(Tally.Classify(true, false, nil), "ok")
    end,

    ["tally: counts per context and check, contexts switch mid-run"] = function(h)
        local Tally = tally()
        local run = Tally.NewRun(100, 60, { build = "1", interface = 16001 })
        Tally.Count(run, "idle:world", "player_buff_id", "ok")
        Tally.Count(run, "idle:world", "player_buff_id", "ok")
        Tally.Count(run, "combat:world", "player_buff_id", "secret")
        h.equal(run.contexts["idle:world"].player_buff_id.ok, 2)
        h.equal(run.contexts["combat:world"].player_buff_id.secret, 1)
        h.equal(run.contexts["combat:world"].player_buff_id.ok, nil)
    end,

    ["tally: at most MAX_CASTS casts, the rest counted"] = function(h)
        local Tally = tally()
        local run = Tally.NewRun(0, 10)
        for i = 1, Tally.MAX_CASTS + 5 do Tally.AddCast(run, { id = i, status = "ok", context = "idle:world", t = i }) end
        h.equal(#run.casts, Tally.MAX_CASTS)
        h.equal(run.castsDropped, 5)
    end,

    ["tally: keeps the newest MAX_RUNS runs and MAX_DROPS drops"] = function(h)
        local Tally = tally()
        local runs, drops = {}, {}
        for i = 1, Tally.MAX_RUNS + 2 do Tally.Keep(runs, Tally.NewRun(i, 10)) end
        h.equal(#runs, Tally.MAX_RUNS)
        h.equal(runs[1].started, 3)
        for i = 1, Tally.MAX_DROPS + 1 do Tally.AddDrop(drops, { id = i, raw = "" }) end
        h.equal(#drops, Tally.MAX_DROPS)
        h.equal(drops[1].id, 2)
    end,

    ["tally: seen auras are kept once and limited"] = function(h)
        local Tally = tally()
        local seen = {}
        Tally.Seen(seen, 10, "Buff")
        Tally.Seen(seen, 10, "Other")
        h.equal(seen[10], "Buff")
        for i = 1, Tally.MAX_SEEN + 10 do Tally.Seen(seen, 100 + i, nil) end
        local count = 0
        for _ in pairs(seen) do count = count + 1 end
        h.equal(count, Tally.MAX_SEEN)
    end,

    ["tally: report lists contexts, casts, secret casts, assistant and drops"] = function(h)
        local Tally = tally()
        local run = Tally.NewRun(0, 60, { build = "70959", interface = 16001 })
        Tally.Count(run, "combat:world", "totem_start", "secret")
        Tally.AddCast(run, { id = 8512, name = "Windfury Totem", status = "ok", context = "idle:world", t = 1 })
        Tally.AddCast(run, { status = "secret", context = "combat:world", t = 2 })
        run.assisted = { present = true, functions = { "GetNextCastSpell" } }
        local text = table.concat(Tally.ReportLines(run, { { id = 8042, name = "Earth Shock", raw = "spell,1,spell,8042" } }), "\n")
        h.truthy(text:find("[combat:world]", 1, true), text)
        h.truthy(text:find("totem_start: secret 1", 1, true), text)
        h.truthy(text:find("cast 8512 Windfury Totem: idle:world x1", 1, true), text)
        h.truthy(text:find("cast (secret): combat:world x1", 1, true), text)
        h.truthy(text:find("present (GetNextCastSpell)", 1, true), text)
        h.truthy(text:find("drop: 8042 Earth Shock", 1, true), text)
    end,

    ["tally: report without a run still lists drops"] = function(h)
        local Tally = tally()
        local text = table.concat(Tally.ReportLines(nil, { { id = 1, name = "X", raw = "" } }), "\n")
        h.truthy(text:find("drop: 1 X", 1, true) and text:find("no probe run yet", 1, true), text)
    end,

    ["tally: combat is any source saying yes; unknown only when none says"] = function(h)
        local Tally = tally()
        h.equal(Tally.AnyTrue({ false, nil, true }, 3), true)
        h.equal(Tally.AnyTrue({ nil, false, nil }, 3), false)
        h.equal(Tally.AnyTrue({ nil, nil, nil }, 3), nil)
        h.equal(Tally.FlagsLabel({ "L", "A", "R" }, { true, false, nil }), "L1 A0 R?")
    end,

    ["tally: errors kept once and limited, details per context, extra statuses reported"] = function(h)
        local Tally = tally()
        local run = Tally.NewRun(0, 10)
        Tally.Error(run, "player_buff", "blocked")
        Tally.Error(run, "player_buff", "blocked")
        h.equal(#run.errors, 1)
        for i = 1, Tally.MAX_ERRORS + 5 do Tally.Error(run, "check" .. i, "x") end
        h.equal(#run.errors, Tally.MAX_ERRORS)
        Tally.Detail(run, "combat:world", "secrets.X", string.rep("a", 500))
        h.equal(#run.details["combat:world"]["secrets.X"], Tally.MAX_DETAIL_LENGTH)
        Tally.Count(run, "combat:world", "combat_flags", "L1 A1 R1")
        local text = table.concat(Tally.ReportLines(run), "\n")
        h.truthy(text:find("combat_flags: L1 A1 R1 x1", 1, true), text)
        h.truthy(text:find("error player_buff: blocked", 1, true), text)
        h.truthy(text:find("value [combat:world] secrets.X = aaa", 1, true), text)
    end,

    ["tally: report lists group debuffs, target buffs and casts, and reads runs made before them"] = function(h)
        local Tally = tally()
        local run = Tally.NewRun(0, 60, {})
        Tally.Seen(run.seenGroupDebuffs, 3600, "Venom [Poison]")
        Tally.Seen(run.seenTargetCasts, 133, "Fireball")
        local text = table.concat(Tally.ReportLines(run, {}), "\n")
        h.truthy(text:find("group debuffs seen: 3600 Venom [Poison]", 1, true))
        h.truthy(text:find("target casts seen: 133 Fireball", 1, true))
        h.truthy(text:find("target buffs seen: -", 1, true))
        run.seenGroupDebuffs, run.seenTargetBuffs, run.seenTargetCasts = nil, nil, nil
        h.truthy(table.concat(Tally.ReportLines(run, {}), "\n"):find("target casts seen: -", 1, true))
    end,
}
