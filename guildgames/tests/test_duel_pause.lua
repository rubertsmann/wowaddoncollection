-- Duels that pause while a player is in combat: Core/Minigames/DuelSession.lua (Pause, Resume, the frozen timers, the
-- pause limit) and Core/Minigames/DuelRemote.lua (the invite's rule, the pz/rs messages, their repeat and correction).

---@param stats? table
---@return table fighter
local function fighter(stats)
    local result = { npc = 100, n = "Wolf", cls = "normal", disp = 1, ty = 0, al = 1, ab = "strike",
        atk = 100, def = 100, spd = 100, vit = 100 }
    for key, value in pairs(stats or {}) do result[key] = value end
    return result
end

---@param count integer
---@return table[]
local function team(count)
    local result = {}
    for index = 1, count do result[index] = fighter() end
    return result
end

-- A session of two silent local seats in the fight (side a acts first), with a clock the test moves.
local function fight(addon, options)
    options = options or {}
    local clock = { now = 1000, scheduled = {} }
    local environment = { now = function() return clock.now end,
        schedule = function(_, callback) clock.scheduled[#clock.scheduled + 1] = callback end }
    local seats = { a = options.a or addon.DuelSession.Local(), b = options.b or addon.DuelSession.Local() }
    local session = addon.DuelSession.New({ id = "Ann-R#1000", seats = seats, phase = "picking", environment = environment,
        pause = options.pause ~= false })
    session:Refresh()
    if not options.picking then
        assert(session:Submit("a", { k = "team", f = team(2) }))
        if seats.b.kind ~= "bot" then assert(session:Submit("b", { k = "team", f = team(2) })) end
    end
    return session, clock
end

-- One guild over the loopback: each client holds a session of my local seat against the remote seat.
local function world(addon)
    local guild = { clock = 5000, loop = addon.DuelRemote.Loopback(), clients = {}, dropping = {} }
    function guild.client(name, options)
        options = options or {}
        local client = { holder = {}, sent = {} }
        client.endpoint = addon.DuelRemote.Endpoint({
            me = function() return name end,
            now = function() return guild.clock end,
            version = "1.14.0",
            send = function() end,
            busy = function() return client.holder.session ~= nil and client.holder.session.phase ~= "ended" end,
            current = function() return client.holder.session end,
            start = function(startOptions)
                local session = addon.DuelSession.New({ id = startOptions.id, seats = startOptions.seats,
                    phase = startOptions.phase, environment = { now = function() return guild.clock end }, pause = startOptions.pause })
                client.holder.session = session
                session:Refresh()
                return session
            end,
            localSeat = function() return addon.DuelSession.Local() end,
            pauseOnCombat = function() return options.pause ~= false end,
        })
        local send = guild.loop.Join(name, client.endpoint)
        client.endpoint.environment.send = function(message)
            client.sent[#client.sent + 1] = message
            if guild.dropping[message.k] then return end
            send(message)
        end
        guild.clients[name] = client
        return client
    end
    -- moves the clock one second at a time: deliveries, timers and each endpoint's tick (the state repeat)
    function guild.advance(seconds)
        for _ = 1, seconds do
            guild.clock = guild.clock + 1
            guild.loop.Flush()
            for _, client in pairs(guild.clients) do
                if client.holder.session then client.holder.session:Tick(guild.clock) end
                client.endpoint:Tick()
            end
            guild.loop.Flush()
        end
    end
    return guild
end

local function lastSent(client, kind)
    for index = #client.sent, 1, -1 do if client.sent[index].k == kind then return client.sent[index] end end
end

-- Ann invites Bob, both accept and field two companions: both sessions fight, Ann (side a) acts first.
local function fighting(addon, guild, ann, bob)
    local mine = assert(ann.endpoint:Invite("Bob-R", addon.DuelSession.Local()))
    guild.loop.Flush()
    local theirs = bob.holder.session
    assert(theirs:Submit("b", { k = "accept" }, theirs.seats.b))
    guild.loop.Flush()
    assert(mine:Submit("a", { k = "team", f = team(2) }, mine.seats.a))
    assert(theirs:Submit("b", { k = "team", f = team(2) }, theirs.seats.b))
    guild.loop.Flush()
    assert(mine.phase == "fighting" and theirs.phase == "fighting", "both fight")
    return mine, theirs
end

return {
    ["duel pause: combat with 2 s left freezes the turn; after the pause 2 s remain, not 0 and not a full turn"] = function(harness)
        local addon = harness.addon()
        local session, clock = fight(addon)
        assert(session:Submit("b", { k = "move", id = "attack" }, session.seats.b))
        clock.now = clock.now + 58
        harness.equal(session:SecondsLeft("a", clock.now), 2)
        harness.truthy(session:Pause("a", clock.now))
        harness.truthy(session:IsPaused())
        clock.now = clock.now + 120
        session:Tick(clock.now)
        harness.equal(session.phase, "fighting", "no timeout while paused")
        harness.equal(session:SecondsLeft("a", clock.now), 2, "the timer stands")
        harness.truthy(session:Resume("a", clock.now))
        harness.equal(session:SecondsLeft("a", clock.now), 2, "2 s after the pause")
        session:Tick(clock.now + 1)
        harness.equal(session.phase, "fighting")
        session:Tick(clock.now + 2)
        harness.equal(session.phase, "ended"); harness.equal(session.why, "timeout"); harness.equal(session.winner, "b")
        harness.equal(session.pausedTotal, 120)
    end,

    ["duel pause: both in combat, one leaves -> still paused; my seat's actions wait, an end does not"] = function(harness)
        local addon = harness.addon()
        local session, clock = fight(addon)
        harness.truthy(session:Pause("a", clock.now))
        harness.truthy(session:Pause("b", clock.now + 5))
        harness.equal(select(2, session:Pause("b", clock.now + 6)), "paused", "a repeat changes nothing")
        harness.truthy(session:Resume("a", clock.now + 10))
        harness.truthy(session:IsPaused(), "b is still in combat")
        harness.equal(session:SecondsLeft("a", clock.now + 10), 60, "still frozen")
        local ok, reason = session:Submit("a", { k = "move", id = "attack" }, session.seats.a)
        harness.equal(ok, nil); harness.equal(reason, "paused")
        harness.equal(select(2, session:Resume("a", clock.now + 11)), "running")
        harness.truthy(session:Resume("b", clock.now + 20))
        harness.truthy(not session:IsPaused())
        harness.equal(session:SecondsLeft("a", clock.now + 20), 60, "the full turn: the pause began at its start")
        harness.truthy(session:Submit("a", { k = "move", id = "attack" }, session.seats.a), "acts again after the pause")
        harness.truthy(session:Pause("a", clock.now + 21))
        harness.truthy(session:Submit("a", { k = "end", why = "abort" }), "an end goes through a pause")
        harness.equal(session.why, "abort")
        harness.truthy(not session:IsPaused() and session.pausedAt == nil, "the end clears the pause")
    end,

    ["duel pause: 300 s paused in total ends the duel as combat without a winner"] = function(harness)
        local addon = harness.addon()
        local session, clock = fight(addon)
        harness.equal(addon.DuelSession.PAUSE_LIMIT, 300)
        session:Pause("a", clock.now)
        session:Resume("a", clock.now + 200)
        session:Pause("b", clock.now + 210)
        session:Tick(clock.now + 309)
        harness.equal(session.phase, "fighting", "199 + 99 s")
        harness.equal(session:PausedFor(clock.now + 309), 299)
        local seen
        session.seats.a.Observe = function(_, _, _, action) seen = action end
        session:Tick(clock.now + 310)
        harness.equal(session.phase, "ended"); harness.equal(session.why, "combat"); harness.equal(session.winner, nil)
        harness.equal(seen and seen.why, "combat", "the seats hear of the end")
    end,

    ["duel pause: a duel without the rule, the invite and the end are not paused; the pick pauses too"] = function(harness)
        local addon = harness.addon()
        local session = fight(addon, { pause = false })
        harness.equal(select(2, session:Pause("a", 1000)), "rule")
        local environment = { now = function() return 1 end }
        local invite = addon.DuelSession.New({ id = "Ann-R#1", seats = { a = addon.DuelSession.Local(), b = addon.DuelSession.Local() },
            environment = environment, pause = true })
        invite:Refresh()
        harness.equal(select(2, invite:Pause("a", 1)), "phase", "the invite is not paused")
        local picking, clock = fight(addon, { picking = true })
        harness.equal(picking.phase, "picking")
        clock.now = clock.now + 30
        harness.truthy(picking:Pause("b", clock.now))
        harness.equal(picking:SecondsLeft("a", clock.now + 100), 60, "the pick timer stands")
        harness.equal(select(2, picking:Submit("a", { k = "team", f = team(1) }, picking.seats.a)), "paused")
        picking:Resume("b", clock.now + 100)
        harness.truthy(picking:Submit("a", { k = "team", f = team(1) }, picking.seats.a))
        -- a need that comes up while paused (a remote seat's action is kept) gets its full time, frozen
        local remote = { kind = "remote", remote = true }
        local again, clock2 = fight(addon, { b = remote, picking = true })
        assert(again:Submit("a", { k = "team", f = team(1) }, again.seats.a))
        again:Pause("a", clock2.now)
        harness.truthy(again:Submit("b", { k = "team", f = team(1) }, remote), "the opponent's pick is kept")
        harness.equal(again.phase, "fighting")
        harness.equal(again:SecondsLeft("a", clock2.now + 50), 60, "my turn waits with its full time")
    end,

    ["duel pause: a bot's answer waits for the pause and comes after it"] = function(harness)
        local addon = harness.addon()
        local bot = addon.DuelBot.Controller({ roster = team(2), delay = 1.5 })
        local session, clock = fight(addon, { b = bot })
        harness.equal(#clock.scheduled, 1, "the bot thinks about its pick")
        table.remove(clock.scheduled, 1)()
        harness.equal(session.phase, "fighting")
        assert(session:Submit("a", { k = "move", id = "attack" }, session.seats.a))
        harness.equal(session.phase, "fighting"); harness.equal(session:Needs().b, "choose", "the bot chooses")
        harness.equal(#clock.scheduled, 1, "the bot thinks about its move")
        session:Pause("a", clock.now)
        local turn = session.state.turn
        table.remove(clock.scheduled, 1)()
        harness.equal(session.state.turn, turn, "no answer while paused")
        session:Resume("a", clock.now + 30)
        harness.equal(#clock.scheduled, 1, "asked again after the pause")
        table.remove(clock.scheduled, 1)()
        harness.truthy(session.state.turn > turn or session.phase == "ended", "the bot acted")
    end,

    ["duel pause: the inviter's option rides on the invite and both follow it"] = function(harness)
        local addon = harness.addon()
        local guild = world(addon)
        local ann, bob = guild.client("Ann-R"), guild.client("Bob-R", { pause = false })
        local mine = assert(ann.endpoint:Invite("Bob-R", addon.DuelSession.Local()))
        harness.equal(lastSent(ann, "inv").pz, 1)
        guild.loop.Flush()
        harness.truthy(mine.pause and bob.holder.session.pause, "Bob's own option (end) does not count")
        -- the other way round: Bob invites with "end", Ann's "pause" does not count
        local guild2 = world(addon)
        local ann2, bob2 = guild2.client("Ann-R"), guild2.client("Bob-R", { pause = false })
        assert(bob2.endpoint:Invite("Ann-R", addon.DuelSession.Local()))
        harness.equal(lastSent(bob2, "inv").pz, nil)
        guild2.loop.Flush()
        harness.truthy(not ann2.holder.session.pause and not bob2.holder.session.pause)
    end,

    ["duel pause: pz pauses the opponent's client, rs resumes it; garbage and strangers are dropped"] = function(harness)
        local addon = harness.addon()
        local guild = world(addon)
        local ann, bob = guild.client("Ann-R"), guild.client("Bob-R")
        local mine, theirs = fighting(addon, guild, ann, bob)
        mine:Pause("a", guild.clock); ann.endpoint:SendState(mine)
        harness.equal(lastSent(ann, "pz").o, 0)
        guild.loop.Flush()
        harness.truthy(theirs.paused.a, "Bob holds Ann paused")
        guild.advance(100)
        harness.equal(theirs.phase, "fighting", "no left while Ann fights")
        harness.equal(theirs:SecondsLeft("a", guild.clock), 75, "Ann's turn with the grace, frozen")
        -- a third member's pz for this duel is dropped
        local status, reason = bob.endpoint:OnMessage({ t = "DUEL", to = "Bob-R", id = mine.id, k = "rs", o = 0 }, "Cid-R")
        harness.equal(status, "dropped"); harness.equal(reason, "not my opponent")
        harness.truthy(theirs.paused.a)
        harness.equal(select(2, addon.DuelRemote.Parse({ to = "Bob-R", id = mine.id, k = "pz", o = 2 }, "Bob-R")), "o")
        harness.equal(select(2, addon.DuelRemote.Parse({ to = "Bob-R", id = mine.id, k = "inv", ver = "1", pz = "yes" }, "Bob-R")), "pz")
        mine:Resume("a", guild.clock); ann.endpoint:SendState(mine)
        guild.loop.Flush()
        harness.truthy(not theirs:IsPaused(), "rs resumes")
        harness.equal(mine:PausedFor(guild.clock), 100)
    end,

    ["duel pause: a lost rs is fixed by the 10 s repeat, a lost pz too; never a timeout or left"] = function(harness)
        local addon = harness.addon()
        local guild = world(addon)
        local ann, bob = guild.client("Ann-R"), guild.client("Bob-R")
        local mine, theirs = fighting(addon, guild, ann, bob)
        mine:Pause("a", guild.clock); ann.endpoint:SendState(mine)
        guild.loop.Flush()
        harness.truthy(theirs.paused.a)
        guild.dropping.rs = true
        mine:Resume("a", guild.clock); ann.endpoint:SendState(mine)
        guild.advance(1)
        harness.truthy(theirs.paused.a, "the rs was lost")
        guild.dropping.rs = nil
        guild.advance(10)
        harness.truthy(not theirs:IsPaused(), "Bob's repeat (o = 1) made Ann tell her state again")
        harness.equal(theirs.phase, "fighting"); harness.equal(mine.phase, "fighting")
        -- a lost pz: Ann's own repeat brings it
        guild.dropping.pz = true
        mine:Pause("a", guild.clock); ann.endpoint:SendState(mine)
        guild.advance(1)
        harness.truthy(not theirs:IsPaused(), "the pz was lost")
        guild.dropping.pz = nil
        guild.advance(10)
        harness.truthy(theirs.paused.a, "the repeat paused Bob's client")
        guild.advance(250)
        harness.equal(theirs.phase, "fighting", "no timeout, no left while paused")
        guild.advance(60)
        harness.equal(mine.why, "combat"); harness.equal(theirs.why, "combat", "the limit ends both")
        harness.equal(mine.winner, nil); harness.equal(theirs.winner, nil)
    end,
    ["duel pause: a pz the client holds back (dungeon lockdown) never ends as left: the group shows the fight"] = function(harness)
        local addon = harness.addon()
        local inCombat = {}
        addon.Api = { GroupMemberInCombat = function(name) return inCombat[name] end }
        local savedCreateFrame = CreateFrame
        CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end
        local ok, errorMessage = pcall(function()
            assert(loadfile("Core/Game/Duels.lua"))("GuildGames", addon)
            local Duels = addon.Duels
            local function run(guild, session, seconds, watch)
                for _ = 1, seconds do
                    guild.advance(1)
                    if watch and session.phase ~= "ended" then Duels.WatchOpponent(session, guild.clock) end
                end
            end
            -- without the group read: Ann's silence runs out on Bob's client as "left"
            local guild = world(addon)
            local ann, bob = guild.client("Ann-R"), guild.client("Bob-R")
            local mine, theirs = fighting(addon, guild, ann, bob)
            guild.dropping.pz, guild.dropping.rs = true, true
            mine:Pause("a", guild.clock); ann.endpoint:SendState(mine)
            inCombat["Ann-R"] = true
            assert(theirs:Submit("b", { k = "move", id = "attack" }, theirs.seats.b))
            run(guild, theirs, 100, false)
            harness.equal(theirs.why, "left", "the gap this closes")

            guild = world(addon)
            ann, bob = guild.client("Ann-R"), guild.client("Bob-R")
            mine, theirs = fighting(addon, guild, ann, bob)
            guild.dropping.pz, guild.dropping.rs = true, true
            mine:Pause("a", guild.clock); ann.endpoint:SendState(mine)
            assert(theirs:Submit("b", { k = "move", id = "attack" }, theirs.seats.b))
            run(guild, theirs, 100, true)
            harness.equal(theirs.phase, "fighting", "no left: the group shows Ann in combat")
            harness.truthy(theirs.paused.a, "Bob's client paused Ann's side itself")
            -- the held messages go out after the fight
            guild.dropping.pz, guild.dropping.rs = nil, nil
            mine:Resume("a", guild.clock); ann.endpoint:SendState(mine)
            run(guild, theirs, 3, true)   -- the group unit still shows the fight that just ended
            harness.truthy(not theirs:IsPaused(), "rs resumes; the lagging group read does not pause again")
            inCombat["Ann-R"] = nil
            run(guild, theirs, 30, true)
            harness.equal(theirs.phase, "fighting"); harness.truthy(not theirs:IsPaused())
            inCombat["Ann-R"] = false   -- out of combat (nil: not in my group)
            run(guild, theirs, 3, true)
            harness.truthy(not theirs:IsPaused())

            -- a duel that does not pause: Ann's client ends it on combat; Bob's ends it the same way, not as "left"
            guild = world(addon)
            ann, bob = guild.client("Ann-R", { pause = false }), guild.client("Bob-R")
            mine, theirs = fighting(addon, guild, ann, bob)
            harness.equal(theirs.pause, nil)
            guild.dropping["end"] = true
            local savedSession, savedSides = Duels.session, Duels.mySides
            Duels.session, Duels.mySides = theirs, { b = true }
            inCombat["Ann-R"] = true
            local runOk, runError = pcall(run, guild, theirs, 3, true)
            Duels.session, Duels.mySides = savedSession, savedSides
            if not runOk then error(runError, 0) end
            harness.equal(theirs.why, "combat"); harness.equal(theirs.winner, nil)
        end)
        CreateFrame = savedCreateFrame
        if not ok then error(errorMessage, 0) end
    end,
}
