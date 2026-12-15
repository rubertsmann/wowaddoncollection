-- ChallengeTracker: the client side of Challenges, driven by stubbed client reads (Api) and events.
local W50 = 1796601600   -- 2026-12-07 00:00 UTC, Monday of 2026-W50
local ME = "Me-R"

local function frameStub()
    local frame = { events = {} }
    function frame:RegisterEvent(name) self.events[name] = true end
    function frame:SetScript(_, handler) self.handler = handler end
    return frame
end

-- an addon with the pure modules, Api, Catcher and the tracker loaded; `world` holds what the stubbed client reports
local function setup(harness, before)
    local addon = harness.addon({ now = W50 + 3600 })
    addon.Store.db.me = ME
    local world = { grouped = false, combat = false, clock = 100, x = 0, y = 0, map = 1, onFoot = true, npc = nil,
        sent = {}, fired = {}, frames = {} }
    local handlers = {}
    addon.Events = {
        On = function(name, handler) handlers[name] = handlers[name] or {}; table.insert(handlers[name], handler) end,
        Fire = function(name, ...)
            world.fired[#world.fired + 1] = { name = name, ... }
            for _, handler in ipairs(handlers[name] or {}) do handler(...) end
        end,
    }
    local saved = {}
    local globals = { CreateFrame = function() local frame = frameStub(); world.frames[#world.frames + 1] = frame; return frame end,
        C_Timer = { After = function() end, NewTicker = function() return { Cancel = function() end } end },
        DoEmote = function() end,
        C_ChatInfo = { PerformEmote = function() end },
        hooksecurefunc = function(first, second, third)
            if first == "DoEmote" then world.emote = second end
            if type(first) == "table" and second == "PerformEmote" then world.performEmote = third end
        end }
    for key, value in pairs(globals) do saved[key] = rawget(_G, key); rawset(_G, key, value) end
    local ok, errorMessage = pcall(function()
        for _, path in ipairs({ "Core/Game/Api.lua", "Core/Game/Catcher.lua", "Core/Game/ChallengeTracker.lua" }) do
            assert(loadfile(path))("GuildGames", addon)
        end
    end)
    if not ok then for key in pairs(globals) do rawset(_G, key, saved[key]) end end
    assert(ok, errorMessage)
    local Api = addon.Api
    Api.IsGrouped = function() return world.grouped end
    Api.InCombat = function() return world.combat end
    Api.Clock = function() return world.clock end
    Api.PlayerPosition = function() return world.x, world.y, world.map end
    Api.MovementState = function() return { onFoot = world.onFoot } end
    Api.NpcID = function() return world.npc end
    Api.SendGuildChat = function(text) if world.combat then return false end world.sent[#world.sent + 1] = text return true end
    Api.PlaySound, Api.PlaySoundNamed = function() end, function() end
    if before then before(addon, world) end
    ok, errorMessage = pcall(addon.ChallengeTracker.Start)
    for key in pairs(globals) do rawset(_G, key, saved[key]) end
    assert(ok, errorMessage)
    -- moves both clocks forward by `seconds` in 0.5 s ticks
    function world.advance(seconds)
        for _ = 1, math.floor(seconds / 0.5 + 0.5) do
            world.clock = world.clock + 0.5
            harness.clock = harness.clock + 0.5
            addon.ChallengeTracker.OnTick()
        end
    end
    function world.fire(eventName, ...)
        for _, frame in ipairs(world.frames) do
            if frame.events[eventName] and frame.handler then frame.handler(frame, eventName, ...) end
        end
    end
    function world.firedNames(name)
        local found = {}
        for _, event in ipairs(world.fired) do if event.name == name then found[#found + 1] = event end end
        return found
    end
    return addon, world
end

-- an NPC in the AZEcaught collection that fought me, killed through Catcher.CheckKill
local function killThroughCatcher(addon, npcID, details)
    addon.AzeCaught.State().collection[npcID] = { n = "Beast", lvl = 10, cls = details.cls or "normal", disp = 0, seen = 1, caught = 0,
        st = { type = details.type, family = details.family } }
    local guid = "Creature-0-1-1-1-" .. npcID .. "-" .. math.random(100000)
    addon.Catcher.fought[guid] = npcID
    local Api = addon.Api
    local savedGuid, savedDead = Api.UnitGuid, Api.IsDead
    Api.UnitGuid, Api.IsDead = function() return guid end, function() return true end
    local counted = addon.Catcher.CheckKill("nameplate1")
    Api.UnitGuid, Api.IsDead = savedGuid, savedDead
    return counted
end

local W53 = W50 + 3 * 7 * 86400 + 3600   -- 2026-W53 holds the circle task

-- runs a circle attempt in 0.1 s ticks: `steps` is a list of { x, y } positions (or a function changing `world`)
local function circleTicks(harness, addon, world, steps)
    for _, step in ipairs(steps) do
        world.clock = world.clock + 0.1
        if type(step) == "function" then step(world) else world.x, world.y = step[1], step[2] end
        addon.ChallengeTracker.CircleTick()
    end
end

-- 3 s of countdown standing at (0, 0)
local function countdown(harness, addon, world)
    local wait = {}
    for index = 1, 31 do wait[index] = { 0, 0 } end
    circleTicks(harness, addon, world, wait)
end

-- walk out to 30 yd, then `turns` loops of radius 30 around (0, 0)
local function circlePath(turns)
    local points = {}
    for index = 1, 10 do points[#points + 1] = { index * 3, 0 } end
    for index = 1, math.floor(turns * 50) do
        local angle = 2 * math.pi * index / 50
        points[#points + 1] = { 30 * math.cos(angle), 30 * math.sin(angle) }
    end
    return points
end

return {
    ["tracker: a kill counted by AZEcaught reaches the challenges with its creature details"] = function(harness)
        local addon, world = setup(harness)
        harness.equal(killThroughCatcher(addon, 4711, { type = 1 }), true)
        harness.equal(#world.firedNames("ENEMY_KILLED"), 1)
        harness.equal(addon.Challenges.Week("2026-W50").progress.beasts50, 1)
        killThroughCatcher(addon, 4712, { family = "Spinne", type = 1 })
        harness.equal(addon.Challenges.Week("2026-W50").progress.bugs20, 1)
        world.grouped = true
        killThroughCatcher(addon, 4713, { type = 1 })
        harness.equal(addon.Challenges.Week("2026-W50").progress.beasts50, 2, "a grouped kill does not count")
    end,

    ["tracker: a dialog with an NPC counts once per NPC; players do not count"] = function(harness)
        local addon, world = setup(harness)
        world.npc = 7737
        world.fire("GOSSIP_SHOW"); world.fire("MERCHANT_SHOW")
        world.npc = 8115
        world.fire("QUEST_DETAIL")
        world.npc = nil
        world.fire("GOSSIP_SHOW")
        harness.equal(addon.Challenges.Week("2026-W50").progress.talk15, 2)
    end,

    ["tracker: position samples 0.5 s apart add up on foot; a loading screen drops the next sample"] = function(harness)
        local addon, world = setup(harness)
        harness.clock = W50 + 7 * 86400 + 3600   -- W51: walk2000
        world.advance(0.5)
        for _ = 1, 4 do world.x = world.x + 3; world.advance(0.5) end
        world.onFoot = false
        world.x = world.x + 6; world.advance(0.5)
        world.onFoot = true
        world.fire("PLAYER_ENTERING_WORLD")
        world.x = world.x + 3; world.advance(0.5)
        world.x = world.x + 3; world.advance(0.5)
        harness.equal(addon.Challenges.Week("2026-W51").progress.walk2000, 15)
    end,

    ["tracker: a group join mid-run ends it once and publishes it"] = function(harness)
        local addon, world = setup(harness)
        harness.equal(addon.ChallengeTracker.BeginCountdown(), true)
        world.advance(3.5)
        harness.truthy(addon.Challenges.Running(), "the run started after the countdown")
        killThroughCatcher(addon, 4711, { type = 1 })
        world.grouped = true
        world.fire("GROUP_JOINED")
        world.fire("GROUP_ROSTER_UPDATE")
        world.advance(1)
        local ended = {}
        for _, event in ipairs(world.firedNames("CHALLENGE_COMPLETED")) do if event[1].kind == "runEnded" then ended[#ended + 1] = event end end
        harness.equal(#ended, 1); harness.equal(ended[1][1].value, 1)
        harness.equal(addon.Games.Get(ME).challenges["2026-W50"].run.f, 1)
    end,

    ["tracker: a group join during the countdown cancels it and keeps the week's run"] = function(harness)
        local addon, world = setup(harness)
        addon.ChallengeTracker.BeginCountdown()
        world.advance(1)
        world.grouped = true
        world.fire("GROUP_JOINED")
        world.advance(3)
        harness.equal(addon.Challenges.Running(), nil)
        world.grouped = false
        harness.equal((addon.Challenges.CanStart(addon.Utility.Now(), false)), true)
        harness.equal(addon.ChallengeTracker.countdown, nil)
        local last = world.firedNames("CHALLENGE_COUNTDOWN")
        harness.equal(last[#last][1], nil, "the countdown display is cleared")
    end,

    ["tracker: a grouped start is refused"] = function(harness)
        local addon, world = setup(harness)
        world.grouped = true
        local ok, reason = addon.ChallengeTracker.BeginCountdown()
        harness.equal(ok, false); harness.equal(reason, "grouped")
    end,

    ["tracker: my completions go to guild chat only when turned on, out of combat, at most one line per 10 s"] = function(harness)
        local addon, world = setup(harness)
        for npc = 101, 115 do world.npc = npc; world.fire("GOSSIP_SHOW") end   -- talk15 done, chat still off (default)
        world.advance(12)
        harness.equal(#world.sent, 0, "the guild chat line is off by default")
        addon.Challenges.ResetWeek("2026-W50")
        addon.Challenges.Settings().chat = true
        world.combat = true
        for npc = 1, 15 do world.npc = npc; world.fire("GOSSIP_SHOW") end   -- talk15 done in combat
        world.advance(2)
        harness.equal(#world.sent, 0, "held in combat")
        world.combat = false
        world.fire("PLAYER_REGEN_ENABLED")
        harness.equal(#world.sent, 1)
        harness.truthy(world.sent[1]:find("Talk to 15 NPCs", 1, true), world.sent[1])
        for index = 1, 20 do killThroughCatcher(addon, 5000 + index, { family = "Spider" }) end   -- bugs20 done
        world.advance(5)
        harness.equal(#world.sent, 1, "the next line waits 10 s")
        world.advance(6)
        harness.equal(#world.sent, 2)
        addon.Challenges.Settings().chat = false
        for index = 1, 50 do killThroughCatcher(addon, 6000 + index, { type = 1 }) end   -- beasts50 done
        world.advance(20)
        harness.equal(#world.sent, 2, "the chat toggle is off")
    end,

    ["tracker: a login with a run still on tells the HUD (CHALLENGES_CHANGED)"] = function(harness)
        local _, world = setup(harness, function(addon) addon.Challenges.Start(ME, addon.Utility.Now(), false) end)
        harness.truthy(#world.firedNames("CHALLENGES_CHANGED") >= 1)
    end,

    ["tracker: a login republishes progress my record does not hold yet"] = function(harness)
        local addon = setup(harness, function(addon)
            local Challenges, now = addon.Challenges, addon.Utility.Now()
            Challenges.Week("2026-W50").progress.multikill = 5
            Challenges.Publish(ME, now, true)
            Challenges.Week("2026-W50").progress.multikill = 7   -- the last seconds before the logout
        end)
        harness.equal(addon.Games.Get(ME).challenges["2026-W50"].multikill, 7)
    end,

    ["tracker: completions that arrive in the first 2 minutes after login are old news; later ones of this week are announced"] = function(harness)
        local addon, world = setup(harness)
        local records = { ["Peer-R"] = { name = "Peer-R", challenges = { ["2026-W50"] = { talk15 = 3 } } } }
        addon.Games.StoredRecords = function() return records end
        world.advance(5); addon.Events.Fire("DATA_CHANGED")                               -- the stored copy
        records["Peer-R"] = { name = "Peer-R", challenges = { ["2026-W50"] = { talk15 = 15 } } }
        world.advance(25); addon.Events.Fire("DATA_CHANGED")                              -- the fresh record: done offline
        harness.equal(#world.firedNames("CHALLENGE_PEER"), 0, "old news is silent")
        world.advance(100)
        records["Peer-R"] = { name = "Peer-R", challenges = { ["2026-W50"] = { talk15 = 15, bugs20 = 20 }, ["2026-W49"] = { undead30 = 30 } } }
        addon.Events.Fire("DATA_CHANGED")
        local fired = world.firedNames("CHALLENGE_PEER")
        harness.equal(#fired, 1)
        harness.equal(#fired[1][1], 1, "only this week's new completion"); harness.equal(fired[1][1][1].id, "bugs20")
    end,

    ["tracker: a counted kill tells the screen about the multikill in progress"] = function(harness)
        local addon, world = setup(harness)
        killThroughCatcher(addon, 4711, { type = 1 })
        world.clock = world.clock + 0.4
        killThroughCatcher(addon, 4712, { type = 1 })
        local fired = world.firedNames("CHALLENGE_MULTIKILL")
        harness.equal(#fired, 2); harness.equal(fired[2][1].count, 2)
        world.grouped = true
        killThroughCatcher(addon, 4713, { type = 1 })
        harness.equal(#world.firedNames("CHALLENGE_MULTIKILL"), 2, "a grouped kill shows nothing")
    end,
    ["tracker: a circle attempt after its countdown scores, is stored and published; the ticker stops"] = function(harness)
        local addon, world = setup(harness)
        harness.clock = W53
        local tickers = {}
        local saved = rawget(_G, "C_Timer")
        rawset(_G, "C_Timer", { NewTicker = function(seconds)
            local ticker = { seconds = seconds, cancelled = false }
            function ticker:Cancel() self.cancelled = true end
            tickers[#tickers + 1] = ticker
            return ticker
        end })
        local ok, errorMessage = pcall(function()
            local Tracker = addon.ChallengeTracker
            harness.equal(Tracker.BeginCircle(), true)
            harness.equal(#tickers, 1); harness.equal(tickers[1].seconds, 0.1)
            harness.equal((Tracker.BeginCircle()), false, "one attempt at a time")
            harness.equal((Tracker.BeginCountdown()), false, "no run during an attempt")
            countdown(harness, addon, world)
            harness.truthy(Tracker.circle.attempt, "the attempt began at Go")
            circleTicks(harness, addon, world, circlePath(1.1))
            harness.truthy(Tracker.CircleLive().degrees >= 360)
            Tracker.StopCircle()
            harness.equal(Tracker.circle, nil)
            harness.equal(tickers[1].cancelled, true)
            local value = addon.Challenges.Week("2026-W53").progress.circle
            local roundness, radius = addon.Circle.Decode(value)
            harness.truthy(roundness > 0.99, "roundness " .. tostring(roundness))
            harness.truthy(math.abs(radius - 30) < 0.5, "radius " .. tostring(radius))
            harness.equal(Tracker.circleResult.best, true)
            harness.equal(addon.Games.Get(ME).challenges["2026-W53"].circle, value)
        end)
        rawset(_G, "C_Timer", saved)
        assert(ok, errorMessage)
    end,

    ["tracker: a circle ends by itself after its time"] = function(harness)
        local addon, world = setup(harness)
        harness.clock = W53
        local Tracker = addon.ChallengeTracker
        Tracker.BeginCircle()
        countdown(harness, addon, world)
        circleTicks(harness, addon, world, circlePath(1.1))
        local wait = {}
        for index = 1, 10 * addon.Circle.TIME do wait[index] = function() end end
        circleTicks(harness, addon, world, wait)
        harness.equal(Tracker.circle, nil)
        harness.truthy(addon.Challenges.Week("2026-W53").progress.circle, "scored at the time limit")
    end,

    ["tracker: a circle is refused outside its week, grouped, mounted, indoors and during the run"] = function(harness)
        local addon, world = setup(harness)
        local Tracker = addon.ChallengeTracker
        harness.equal(select(2, Tracker.BeginCircle()), "absent")
        harness.clock = W53
        world.grouped = true
        harness.equal(select(2, Tracker.BeginCircle()), "grouped")
        world.grouped = false
        world.onFoot = false
        harness.equal(select(2, Tracker.BeginCircle()), "foot")
        world.onFoot = true
        local position = addon.Api.PlayerPosition
        addon.Api.PlayerPosition = function() return nil end
        harness.equal(select(2, Tracker.BeginCircle()), "position")
        addon.Api.PlayerPosition = position
        addon.Challenges.Start(ME, addon.Utility.Now(), false)
        harness.equal(select(2, Tracker.BeginCircle()), "run")
        harness.equal(Tracker.circle, nil)
    end,

    ["tracker: a group, a loading screen, a mount or a teleport aborts a circle and stores nothing"] = function(harness)
        local cases = {
            group = function(world) world.grouped = true; world.fire("GROUP_JOINED") end,
            loading = function(world) world.fire("PLAYER_ENTERING_WORLD") end,
            foot = function(world) world.onFoot = false end,
            jump = function(world) world.x = 400 end,
            map = function(world) world.map = 2 end,
        }
        for reason, cause in pairs(cases) do
            local addon, world = setup(harness)
            harness.clock = W53
            local Tracker = addon.ChallengeTracker
            Tracker.BeginCircle()
            countdown(harness, addon, world)
            circleTicks(harness, addon, world, circlePath(0.8))
            cause(world)
            if Tracker.circle then circleTicks(harness, addon, world, { function() end }) end
            harness.equal(Tracker.circle, nil, reason .. " ends the attempt")
            harness.equal(Tracker.circleResult.reason, reason)
            harness.equal(addon.Challenges.Week("2026-W53").progress.circle, nil, reason .. " stores nothing")
        end
    end,

    ["tracker: Stop during the countdown cancels; a half circle is no circle"] = function(harness)
        local addon, world = setup(harness)
        harness.clock = W53
        local Tracker = addon.ChallengeTracker
        Tracker.BeginCircle()
        circleTicks(harness, addon, world, { { 0, 0 } })
        Tracker.StopCircle()
        harness.equal(Tracker.circleResult.reason, "stopped")
        local shown = world.firedNames("CHALLENGE_COUNTDOWN")
        harness.equal(shown[#shown][1], nil, "the countdown display is cleared")
        Tracker.BeginCircle()
        countdown(harness, addon, world)
        circleTicks(harness, addon, world, circlePath(0.5))
        Tracker.StopCircle()
        harness.equal(Tracker.circleResult.reason, "loop")
        harness.equal(addon.Challenges.Week("2026-W53").progress.circle, nil)
    end,

    ["tracker: a plain /kiss on a targeted NPC counts once per NPC; no target, a name, other emotes do not"] = function(harness)
        local addon, world = setup(harness)
        harness.clock = 1797379200 + 3600   -- 2026-W51, after the kiss task started
        harness.truthy(world.emote, "DoEmote is hooked")
        world.npc = 7737
        world.emote("KISS", ""); world.emote("kiss", nil)
        world.npc = 8115
        world.emote("KISS", "Somebody")
        world.emote("WAVE", "")
        world.npc = nil
        world.emote("KISS", "")
        harness.equal(addon.Challenges.Week("2026-W51").progress.kiss15, 1)
        world.npc, world.grouped = 8115, true
        world.emote("KISS", "")
        harness.equal(addon.Challenges.Week("2026-W51").progress.kiss15, 1, "grouped")
        world.grouped = false
        world.emote("KISS", "")
        harness.equal(addon.Challenges.Week("2026-W51").progress.kiss15, 2)
    end,

    ["tracker: the reward line names the medallions"] = function(harness)
        local addon, world = setup(harness)
        harness.clock = 1797379200 + 3600
        local printed = {}
        addon.Print = function(text) printed[#printed + 1] = text end
        for npc = 1, 15 do world.npc = npc; world.emote("KISS", "") end
        local found = false
        for _, line in ipairs(printed) do if line:find("25 Heart Medallion", 1, true) then found = true end end
        harness.truthy(found, "chat: " .. table.concat(printed, " | "))
        harness.equal(addon.Items.Count("heartMedallion"), 25)
    end,

    ["tracker: no emote hook on a client without DoEmote or hooksecurefunc"] = function(harness)
        local addon = setup(harness)
        local savedDo, savedHook = rawget(_G, "DoEmote"), rawget(_G, "hooksecurefunc")
        rawset(_G, "DoEmote", nil); rawset(_G, "hooksecurefunc", function() error("must not be called") end)
        local savedChat = rawget(_G, "C_ChatInfo")
        rawset(_G, "C_ChatInfo", {})
        local ok, result = pcall(addon.Api.HookEmote, function() end)
        rawset(_G, "DoEmote", function() end); rawset(_G, "hooksecurefunc", nil)
        local ok2, result2 = pcall(addon.Api.HookEmote, function() end)
        rawset(_G, "DoEmote", savedDo); rawset(_G, "hooksecurefunc", savedHook); rawset(_G, "C_ChatInfo", savedChat)
        harness.truthy(ok and #result == 0, "no DoEmote, no PerformEmote")
        harness.truthy(ok2 and #result2 == 0, "no hooksecurefunc")
    end,

    ["tracker: a /kiss through C_ChatInfo.PerformEmote counts too; the hooks are journaled"] = function(harness)
        local addon, world = setup(harness)
        harness.clock = 1797379200 + 3600
        harness.truthy(world.performEmote, "C_ChatInfo.PerformEmote is hooked")
        harness.equal(table.concat(addon.ChallengeTracker.emoteHooks, ","), "DoEmote,C_ChatInfo.PerformEmote")
        world.npc = 7737
        world.performEmote("KISS", "")
        world.emote("KISS", "")   -- a client whose PerformEmote also calls DoEmote: the same NPC still counts once
        harness.equal(addon.Challenges.Week("2026-W51").progress.kiss15, 1)
        local lines = addon.AzeCaught.JournalLines(20, "emote hooks")
        harness.truthy(lines[1] and lines[1]:find("DoEmote,C_ChatInfo.PerformEmote", 1, true), tostring(lines[1]))
    end,
}
