-- The challenge dev helpers: pure parts (state lines, resets, short runs) and the dev-only /ggd ch commands.
local W50 = 1796601600   -- 2026-12-07 00:00 UTC, Monday of 2026-W50
local ME = "Me-R"

local function fresh(harness, now)
    local addon = harness.addon({ now = now or W50 + 3600 })
    addon.Store.db.me = ME
    return addon
end

local function kill(addon, details, clock)
    return addon.Challenges.Note(ME, "kills", 1, details or {}, addon.Utility.Now(), clock or 0, false)
end

local function contains(lines, text)
    for _, line in ipairs(lines) do if line:find(text, 1, true) then return true end end
    return false
end

-- the dev build with the client glue and the /ggd ch commands loaded on stubbed client reads
local function devSetup(harness)
    local addon = fresh(harness)
    addon.IS_DEVELOPMENT_BUILD = true
    local world = { printed = {}, fired = {}, clock = 1000, grouped = false }
    addon.Print = function(text) world.printed[#world.printed + 1] = text end
    local handlers = {}
    addon.Events = {
        On = function(name, handler) handlers[name] = handlers[name] or {}; table.insert(handlers[name], handler) end,
        Fire = function(name, ...)
            world.fired[#world.fired + 1] = { name = name, ... }
            for _, handler in ipairs(handlers[name] or {}) do handler(...) end
        end,
    }
    local saved = { CreateFrame = rawget(_G, "CreateFrame"), C_Timer = rawget(_G, "C_Timer") }
    rawset(_G, "CreateFrame", function()
        return { RegisterEvent = function() end, SetScript = function() end }
    end)
    rawset(_G, "C_Timer", { After = function() end, NewTicker = function() return {} end })
    local ok, errorMessage = pcall(function()
        for _, path in ipairs({ "Core/Game/Api.lua", "Core/Game/Catcher.lua", "Core/Game/ChallengeTracker.lua", "UI/ChallengeDev.lua" }) do
            assert(loadfile(path))("GuildGames-Dev", addon)
        end
        local Api = addon.Api
        Api.IsGrouped = function() return world.grouped end
        Api.InCombat = function() return false end
        Api.Clock = function() return world.clock end
        Api.PlayerPosition = function() return 1, 2, 3 end
        Api.MovementState = function() return { onFoot = true } end
        Api.SendGuildChat = function() return true end
        addon.ChallengeTracker.Start()
    end)
    for key, value in pairs(saved) do rawset(_G, key, value) end
    assert(ok, errorMessage)
    function world.run(arguments)
        world.printed = {}
        addon.SlashCommands.ch(arguments)
        return table.concat(world.printed, "\n")
    end
    function world.firedNames(name)
        local found = {}
        for _, event in ipairs(world.fired) do if event.name == name then found[#found + 1] = event end end
        return found
    end
    return addon, world
end

return {
    ["challenge dev: /ggd ch circle makes the circle a task of this week; the tracker then starts it"] = function(harness)
        local addon, world = devSetup(harness)
        harness.equal((addon.ChallengeTracker.BeginCircle()), false, "not a task of 2026-W50 yet")
        harness.truthy(world.run("circle"):find("circle replaces talk15 in 2026-W50", 1, true))
        harness.equal(table.concat(addon.Challenges.Week("2026-W50").tasks, " "), "bugs20 beasts50 multikill circle")
        harness.truthy(world.run("circle"):find("already", 1, true))
        harness.equal((addon.ChallengeTracker.BeginCircle()), true)
        addon.ChallengeTracker.StopCircle()
        harness.equal(addon.ChallengeTracker.circleResult.reason, "stopped")
    end,

    ["challenge dev: /ggd ch state prints the week, the run and what the client reads now"] = function(harness)
        local _, world = devSetup(harness)
        local text = world.run("state")
        harness.truthy(text:find("2026-W50", 1, true) and text:find("run rush_kills: none", 1, true), text)
        harness.truthy(text:find("client: grouped no, combat no, on foot yes, position yes", 1, true), text)
        harness.truthy(world.run("nonsense"):find("usage", 1, true), "unknown words print the usage")
    end,

    ["challenge dev: /ggd ch week shows next week or a given week without touching the state"] = function(harness)
        local addon, world = devSetup(harness)
        harness.truthy(world.run("week"):find("2026-W51: elites10 walk2000 longwalk kills100, run rush_talk", 1, true), world.run("week"))
        harness.truthy(world.run("week 2026-W53"):find("bugs20", 1, true))
        harness.equal(addon.Challenges.State().weeks["2026-W51"], nil, "W51 was only shown")
        harness.truthy(world.run("week x"):find("usage", 1, true))
    end,

    ["challenge dev: reset week and reset run republish my record; run short sets the run length"] = function(harness)
        local addon, world = devSetup(harness)
        for index = 1, 20 do kill(addon, { family = "Spider" }, index * 5) end
        world.run("reset week")
        harness.equal(addon.Challenges.Week("2026-W50").progress.bugs20, nil)
        harness.equal(addon.Games.Get(ME).challenges["2026-W50"], nil, "the record no longer holds the reset progress")
        world.run("run short 60")
        harness.equal(addon.Challenges.devRunSeconds, 60)
        world.run("run short 5")
        harness.equal(addon.Challenges.devRunSeconds, 10, "clamped to 10..300")
        world.run("run short")
        harness.equal(addon.Challenges.devRunSeconds, nil)
        addon.Challenges.Start(ME, addon.Utility.Now(), false)
        world.run("reset run")
        harness.equal(addon.Challenges.RunOf("2026-W50"), nil)
    end,

    ["challenge dev: /ggd ch peer makes a simulated member complete; the banner event comes through the tracker"] = function(harness)
        local addon, world = devSetup(harness)
        local quiet = world.run("peer bugs20")
        harness.truthy(quiet:find("quiet", 1, true), quiet)
        harness.equal(#world.firedNames("CHALLENGE_PEER"), 0, "the first 2 minutes after login stay quiet")
        world.clock = world.clock + 200
        world.run("peer bugs20")
        world.run("peer run")
        local fired = world.firedNames("CHALLENGE_PEER")
        harness.equal(#fired, 2)
        harness.equal(fired[1][1][1].id, "bugs20"); harness.equal(fired[2][1][1].kind, "run")
        harness.truthy(world.run("peer multikill"):find("goal task", 1, true), "best-of tasks have no completion")
        harness.equal(addon.Games.StoredRecords()["SimCh1-Test"], nil, "simulated members are never stored")
    end,

    ["challenge dev: /ggd ch pay settles ended weeks or says there is nothing"] = function(harness)
        local _, world = devSetup(harness)
        harness.truthy(world.run("pay"):find("nothing to settle", 1, true))
    end,

    ["challenge dev: /ggd ch v records a verdict with a state snapshot; notes are cut and printed safely"] = function(harness)
        local addon, world = devSetup(harness)
        local list = world.run("v")
        harness.truthy(list:find("V1", 1, true) and list:find("V15", 1, true) and list:find("open", 1, true), list)
        world.run("v V2 ok counted 3 kills")
        local step = addon.Store.db.challengeValidation.steps.V2
        harness.equal(step.result, "ok"); harness.equal(step.note, "counted 3 kills")
        harness.truthy(type(step.at) == "number" and #step.state >= 5, "time and snapshot stored")
        world.run("v v3 fail |cffff0000red" .. ("x"):rep(400))
        local failed = addon.Store.db.challengeValidation.steps.V3
        harness.equal(failed.result, "fail"); harness.truthy(#failed.note <= 200, "note cut at 200 bytes")
        list = world.run("v")
        harness.truthy(list:find("V3 fail", 1, true) and list:find("||cffff0000", 1, true), list)
        harness.truthy(world.run("v V99 ok"):find("usage", 1, true), "unknown step")
        harness.truthy(world.run("v V2 maybe"):find("usage", 1, true), "unknown verdict")
    end,

    ["challenge dev: the state lines show the week, each task, the run and whether my record is behind"] = function(harness)
        local addon = fresh(harness)
        local Challenges = addon.Challenges
        for index = 1, 3 do kill(addon, { family = "Spider" }, index * 5) end
        local lines = Challenges.StateLines(addon.Utility.Now(), {}, ME)
        harness.truthy(contains(lines, "2026-W50"), table.concat(lines, "\n"))
        harness.truthy(contains(lines, "bugs20 3/20"), table.concat(lines, "\n"))
        harness.truthy(contains(lines, "run rush_kills: none"), table.concat(lines, "\n"))
        harness.truthy(contains(lines, "record behind: yes"), table.concat(lines, "\n"))
        Challenges.Publish(ME, addon.Utility.Now(), true)
        Challenges.Start(ME, addon.Utility.Now(), false)
        kill(addon, {}, 100)
        lines = Challenges.StateLines(addon.Utility.Now() + 60, {}, ME)
        harness.truthy(contains(lines, "run rush_kills: running 4:00 left, score 1"), table.concat(lines, "\n"))
    end,

    ["challenge dev: reset week clears progress and this week's paid marks; reset run frees the week's run"] = function(harness)
        local addon = fresh(harness)
        local Challenges, now = addon.Challenges, addon.Utility.Now()
        for index = 1, 20 do kill(addon, { family = "Spider" }, index * 5) end
        local state = Challenges.State()
        harness.truthy(state.paid["bugs20:2026-W50"], "paid once")
        state.paid["multikill:2026-W49"] = 1
        Challenges.ResetWeek("2026-W50")
        local week = Challenges.Week("2026-W50")
        harness.equal(week.progress.bugs20, nil); harness.equal(week.done.bugs20, nil); harness.equal(week.talkedCount, 0)
        harness.equal(state.paid["bugs20:2026-W50"], nil)
        harness.equal(state.paid["multikill:2026-W49"], 1, "other weeks keep their marks")
        for index = 1, 20 do kill(addon, { family = "Spider" }, 200 + index * 5) end
        harness.equal(Challenges.Week("2026-W50").done.bugs20, true, "the task completes again")
        Challenges.Start(ME, now, false)
        harness.equal((Challenges.CanStart(now, false)), false)
        Challenges.ResetRun("2026-W50")
        harness.equal((Challenges.CanStart(now, false)), true)
    end,

    ["challenge dev: a short run lasts the set seconds and is not saved"] = function(harness)
        local addon = fresh(harness)
        local Challenges, now = addon.Challenges, addon.Utility.Now()
        Challenges.devRunSeconds = 60
        Challenges.Start(ME, now, false)
        harness.equal(Challenges.Running().endsAt, now + 60)
        harness.truthy(Challenges.Tick(now + 60, false), "it ends after 60 s")
        local reloaded = fresh(harness)
        harness.equal(reloaded.Challenges.devRunSeconds, nil, "a /reload forgets it")
    end,

    ["challenge dev: /ggd ch special now starts the kiss task in this week at once; a kiss then counts"] = function(harness)
        local addon, world = devSetup(harness)
        local Challenges = addon.Challenges
        local before = world.run("special")
        harness.truthy(before:find("kiss15: starts 2026-12-16 00:00 UTC, not started, not in this week", 1, true), before)
        harness.equal(Challenges.InWeek(addon.Utility.Now(), "kiss15"), false)
        local text = world.run("special now")
        harness.truthy(text:find("kiss15: starts", 1, true) and text:find("started, in this week", 1, true), text)
        harness.equal(Challenges.Week("2026-W50").tasks[5], "kiss15")
        harness.truthy(#world.firedNames("CHALLENGES_CHANGED") > 0, "the panel is told")
        addon.Api.NpcID = function() return 7737 end
        addon.ChallengeTracker.OnEmote("KISS", "")
        harness.equal(Challenges.Week("2026-W50").progress.kiss15, 1)
        harness.truthy(world.run("special later"):find("usage", 1, true))
    end,

    ["challenge dev: /ggd ch add puts a weekly task into this week, once, or makes a run this week's run; unknown ids are refused"] = function(harness)
        local addon, world = devSetup(harness)
        local text = world.run("add walk2000")
        harness.truthy(text:find("walk2000 added to 2026-W50", 1, true), text)
        harness.equal(addon.Challenges.Week("2026-W50").tasks[5], "walk2000")
        harness.truthy(world.run("add walk2000"):find("already", 1, true))
        local Challenges = addon.Challenges
        harness.truthy(Challenges.Start(ME, addon.Utility.Now(), false))
        harness.truthy(world.run("add rush_hop"):find("not while a run is on", 1, true))
        Challenges.Tick(addon.Utility.Now() + 1000, false)
        harness.truthy(world.run("add rush_hop"):find("rush_hop is the active run of 2026-W50", 1, true))
        harness.equal(Challenges.Week("2026-W50").active, "rush_hop")
        harness.equal(Challenges.RunOf("2026-W50"), nil, "the used run is cleared, so it can start")
        harness.equal(Challenges.Week("2026-W50").tasks[5], "walk2000", "the tasks stay")
        local text = world.run("add nope")
        harness.truthy(text:find("kiss15", 1, true) and text:find("rush_hop", 1, true), "the list names task and run ids")
    end,

    ["challenge dev: /ggd ch emote on prints every emote the tracker sees, also those that do not count"] = function(harness)
        local addon, world = devSetup(harness)
        addon.Api.NpcID = function() return nil end
        world.run("emote on")
        world.printed = {}
        addon.ChallengeTracker.OnEmote("WAVE", "Bob")
        local text = table.concat(world.printed, "\n")
        harness.truthy(text:find('token WAVE, target text "Bob", target npc nil', 1, true), text)
        world.run("emote off")
        world.printed = {}
        addon.ChallengeTracker.OnEmote("KISS", "")
        harness.equal(#world.printed, 0, "off: silent")
    end,
}
