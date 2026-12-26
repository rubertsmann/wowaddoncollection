-- Companion duels: the session around the engine (Core/Minigames/DuelSession.lua), its seats and the bot
-- (Core/Minigames/DuelBot.lua).

---@param stats? table
---@return table fighter
local function fighter(stats)
    local result = { npc = 100, n = "Wolf", cls = "normal", disp = 1, ty = 0, al = 1,
        atk = 100, def = 100, spd = 100, vit = 100 }
    for key, value in pairs(stats or {}) do result[key] = value end
    return result
end

---@param count integer
---@param stats? table
---@return table[]
local function team(count, stats)
    local result = {}
    for index = 1, count do result[index] = fighter(stats) end
    return result
end

-- A clock the test moves, a schedule queue it runs, and the changes seen.
local function environment()
    local env = { clock = 1000, queue = {}, changes = 0 }
    env.now = function() return env.clock end
    env.schedule = function(delay, callback) env.queue[#env.queue + 1] = { at = env.clock + delay, run = callback } end
    env.onChange = function() env.changes = env.changes + 1 end
    -- moves the clock by `seconds`, running what falls due and the session's timers
    function env.advance(session, seconds)
        for _ = 1, seconds do
            env.clock = env.clock + 1
            local due = {}
            for index = #env.queue, 1, -1 do
                if env.queue[index].at <= env.clock then table.insert(due, 1, table.remove(env.queue, index)) end
            end
            for _, entry in ipairs(due) do entry.run() end
            session:Tick(env.clock)
        end
    end
    return env
end

local ATTACK = { k = "move", id = "attack" }

---@param count integer
---@return table[]
local function attacks(count)
    local result = {}
    for index = 1, count do result[index] = ATTACK end
    return result
end

local function pickThenAttack(size)
    local actions = { { k = "count", c = size }, { k = "team", f = team(size) } }
    for _ = 1, 200 do actions[#actions + 1] = ATTACK end
    return actions
end

return {
    ["duel session: scripted vs scripted plays to the end"] = function(harness)
        local DuelSession = harness.addon().DuelSession
        -- a replacement is the first action after a faint; the scripted seats replace with slot 2 when asked
        local function seat(size)
            local controller = DuelSession.Scripted(pickThenAttack(size))
            local prompt = controller.Prompt
            function controller:Prompt(session, side, need)
                if need == "replace" then
                    local team = session.state.sides[side]
                    for slot, duelist in ipairs(team.team) do
                        if duelist.hp > 0 then return session:Submit(side, { k = "replace", slot = slot }, self) end
                    end
                end
                return prompt(self, session, side, need)
            end
            return controller
        end
        local env = environment()
        local session = DuelSession.New({ id = "A-R#1000", seats = { a = seat(2), b = seat(2) }, environment = env,
            phase = "picking" })
        session:Refresh()
        harness.equal(session.phase, "ended")
        harness.equal(session.why, "ko")
        harness.truthy(session.winner == "a" or session.winner == "b")
        harness.truthy(env.changes > 10)
    end,

    ["duel session: an invite must be accepted by side b, then both pick"] = function(harness)
        local DuelSession = harness.addon().DuelSession
        local a, b = DuelSession.Local(), DuelSession.Local()
        local session = DuelSession.New({ id = "A-R#1000", seats = { a = a, b = b }, environment = environment() })
        session:Refresh()
        harness.equal(session:Needs().b, "accept")
        harness.equal(select(2, session:Submit("a", { k = "accept" }, a)), "turn", "the inviter cannot accept")
        harness.truthy(session:Submit("b", { k = "accept" }, b))
        harness.equal(session.phase, "picking")
        harness.equal(session:Needs().a, "pick"); harness.equal(session:Needs().b, "pick")
        harness.truthy(session:Submit("a", { k = "count", c = 3 }, a))
        harness.equal(session.counts.a, 3)
        harness.equal(select(2, session:Submit("a", { k = "count", c = 7 }, a)), "count")
        harness.truthy(session:Submit("a", { k = "team", f = team(3) }, a))
        harness.equal(select(2, session:Submit("a", { k = "team", f = team(3) }, a)), "team", "a team is sent once")
        harness.equal(select(2, session:Submit("b", { k = "team", f = team(7) }, b)), "team", "seven is too many")
        harness.truthy(session:Submit("b", { k = "team", f = team(1) }, b))
        harness.equal(session.phase, "fighting")
        harness.equal(#session.state.sides.a.team, 3)
    end,

    ["duel session: a decline ends the invite with its reason"] = function(harness)
        local DuelSession = harness.addon().DuelSession
        local b = DuelSession.Local()
        local session = DuelSession.New({ id = "A-R#1000", seats = { a = DuelSession.Local(), b = b }, environment = environment() })
        harness.equal(select(2, session:Submit("b", { k = "decline", why = "rude" }, b)), "phase")
        harness.truthy(session:Submit("b", { k = "decline", why = "busy" }, b))
        harness.equal(session.phase, "ended"); harness.equal(session.why, "busy"); harness.equal(session.winner, nil)
    end,

    ["duel session: a submit for the other seat or out of turn is refused"] = function(harness)
        local DuelSession = harness.addon().DuelSession
        local a, b = DuelSession.Local(), DuelSession.Local()
        local session = DuelSession.New({ id = "A-R#1000", seats = { a = a, b = b }, environment = environment(),
            phase = "picking" })
        harness.equal(select(2, session:Submit("b", { k = "team", f = team(1) }, a)), "seat")
        session:Submit("a", { k = "team", f = team(1) }, a)
        session:Submit("b", { k = "team", f = team(1) }, b)
        local before = session.state
        harness.equal(select(2, session:Submit("a", ATTACK, b)), "seat")
        harness.equal(select(2, session:Submit("a", { k = "move", id = "nope" }, a)), "move")
        harness.equal(select(2, session:Submit("a", { k = "commit" }, a)), "seat", "only a remote seat commits")
        harness.truthy(session:Submit("a", ATTACK, a))
        harness.equal(select(2, session:Submit("a", { k = "move", id = "block" }, a)), "chosen", "a choice stands")
        harness.truthy(session.state == before, "nothing happens until both have chosen")
        harness.truthy(session:HasChosen("a") and not session:HasChosen("b"))
        harness.equal(session:Needs().a, nil); harness.equal(session:Needs().b, "choose")
        harness.truthy(session:Submit("b", ATTACK, b))
        harness.equal(session.state.round, 2); harness.equal(session:HasChosen("a"), false)
        harness.equal(select(2, session:Submit("a", { k = "end", why = "bored" })), "why")
    end,

    ["duel session: a faint prompts its owner for a free replacement"] = function(harness)
        local DuelSession = harness.addon().DuelSession
        local prompts = {}
        local function seat()
            return DuelSession.Local({ onPrompt = function(_, side, need) prompts[#prompts + 1] = side .. ":" .. need end })
        end
        local a, b = seat(), seat()
        local session = DuelSession.New({ id = "A-R#1000", seats = { a = a, b = b }, environment = environment(),
            phase = "picking" })
        session:Refresh()
        session:Submit("a", { k = "team", f = team(1, { atk = 1000, spd = 200 }) }, a)
        session:Submit("b", { k = "team", f = team(2, { def = 1, vit = 1 }) }, b)
        prompts = {}
        session:Submit("b", ATTACK, b)
        session:Submit("a", ATTACK, a)
        harness.equal(session.state.phase, "replace")
        harness.equal(table.concat(prompts, ","), "b:replace")
        harness.equal(select(2, session:Submit("b", { k = "replace", slot = 1 }, b)), "slot", "the fainted one cannot come back")
        harness.truthy(session:Submit("b", { k = "replace", slot = 2 }, b))
        harness.equal(session:Needs().a, "choose"); harness.equal(session:Needs().b, "choose")
    end,

    ["duel session: every seat observes every action"] = function(harness)
        local DuelSession = harness.addon().DuelSession
        local seen = {}
        local function seat(name)
            return DuelSession.Local({ onObserve = function(_, side, action) seen[#seen + 1] = name .. "<" .. side .. ":" .. action.k end })
        end
        local a, b = seat("a"), seat("b")
        local session = DuelSession.New({ id = "A-R#1000", seats = { a = a, b = b }, environment = environment() })
        session:Submit("b", { k = "accept" }, b)
        harness.equal(table.concat(seen, ","), "a<b:accept,b<b:accept")
    end,

    ["duel session: forfeit and combat ends"] = function(harness)
        local DuelSession = harness.addon().DuelSession
        local function fight()
            local a, b = DuelSession.Local(), DuelSession.Local()
            local session = DuelSession.New({ id = "A-R#1000", seats = { a = a, b = b }, environment = environment(),
                phase = "picking" })
            session:Submit("a", { k = "team", f = team(1) }, a)
            session:Submit("b", { k = "team", f = team(1) }, b)
            return session, a, b
        end
        local session, a = fight()
        harness.truthy(session:Submit("a", { k = "forfeit" }, a))
        harness.equal(session.winner, "b"); harness.equal(session.why, "forfeit")
        harness.equal(select(2, session:Submit("a", ATTACK, a)), "ended")
        session, a = fight()
        session:Submit("a", { k = "end", why = "combat" }, a)
        harness.equal(session.winner, nil); harness.equal(session.why, "combat")
    end,

    ["duel session: bot vs bot ends within the round limit (100 seeds)"] = function(harness)
        local addon = harness.addon()
        local DuelSession, DuelBot = addon.DuelSession, addon.DuelBot
        local roster = {}
        for index = 1, 8 do roster[index] = fighter({ atk = 60 + index * 10, def = 120 - index * 5, spd = 50 + index, vit = 90 + index * 3 }) end
        local endings = {}
        for seed = 1, 100 do
            local session = DuelSession.New({ id = "Bot-R#" .. seed, environment = environment(), seats = {
                a = DuelBot.Controller({ roster = roster, delay = 0 }), b = DuelBot.Controller({ roster = roster, delay = 0 }) } })
            session:Refresh()
            harness.equal(session.phase, "ended", "seed " .. seed .. " did not end")
            harness.truthy(session.state and session.state.round <= addon.Duel.ROUND_LIMIT + 1, "seed " .. seed)
            endings[session.why] = (endings[session.why] or 0) + 1
        end
        harness.truthy((endings.ko or 0) >= 90, "most bot fights end by knock-out, got " .. tostring(endings.ko))
    end,

    ["duel session: the bot never submits a refused action"] = function(harness)
        local addon = harness.addon()
        local DuelSession, DuelBot = addon.DuelSession, addon.DuelBot
        local refused = 0
        for seed = 1, 30 do
            local a = DuelBot.Controller({ roster = team(6), delay = 0 })
            local b = DuelBot.Controller({ roster = team(6, { atk = 140, def = 70 }), delay = 0 })
            local session = DuelSession.New({ id = "Bot-R#" .. seed, environment = environment(), seats = { a = a, b = b } })
            local submit = session.Submit
            function session:Submit(side, action, controller)
                local ok, reason = submit(self, side, action, controller)
                if not ok then refused = refused + 1 end
                return ok, reason
            end
            session:Refresh()
            harness.equal(session.phase, "ended")
        end
        harness.equal(refused, 0)
    end,

    ["duel session: a bot with a delay answers when the schedule runs"] = function(harness)
        local addon = harness.addon()
        local env = environment()
        local a = addon.DuelSession.Local()
        local session = addon.DuelSession.New({ id = "A-R#1000", environment = env, seats = {
            a = a, b = addon.DuelBot.Controller({ roster = team(3), delay = 2 }) } })
        session:Refresh()
        harness.equal(session.phase, "invite")
        env.advance(session, 2)
        harness.equal(session.phase, "picking")
        env.advance(session, 2)
        harness.equal(session.teams.b and #session.teams.b, 3)
    end,

    ["duel session: a choice timeout loses, both silent or a pick timeout has no winner"] = function(harness)
        local addon = harness.addon()
        local DuelSession = addon.DuelSession
        local env = environment()
        local a, b = DuelSession.Local(), DuelSession.Scripted({})   -- b stays silent
        local session = DuelSession.New({ id = "A-R#1000", seats = { a = a, b = b }, environment = env, phase = "picking" })
        session:Refresh()
        session:Submit("a", { k = "team", f = team(1) }, a)
        env.advance(session, DuelSession.TIMERS.pick - 1)
        harness.equal(session.phase, "picking")
        env.advance(session, 1)
        harness.equal(session.phase, "ended"); harness.equal(session.why, "timeout"); harness.equal(session.winner, nil)

        env = environment()
        b = DuelSession.Scripted({ { k = "team", f = team(1, { spd = 1 }) } })   -- b picks, then never moves
        session = DuelSession.New({ id = "A-R#1000", seats = { a = a, b = b }, environment = env, phase = "picking" })
        session:Refresh()
        session:Submit("a", { k = "team", f = team(1, { spd = 200 }) }, a)
        session:Submit("a", ATTACK, a)
        harness.equal(session:Needs().b, "choose")
        harness.equal(session:SecondsLeft("b", env.clock), DuelSession.TIMERS.choose)
        env.advance(session, DuelSession.TIMERS.choose)
        harness.equal(session.why, "timeout"); harness.equal(session.winner, "a")

        env = environment()
        b = DuelSession.Scripted({ { k = "team", f = team(1) } })
        session = DuelSession.New({ id = "A-R#1000", seats = { a = a, b = b }, environment = env, phase = "picking" })
        session:Refresh()
        session:Submit("a", { k = "team", f = team(1) }, a)
        env.advance(session, DuelSession.TIMERS.choose)
        harness.equal(session.why, "idle"); harness.equal(session.winner, nil)
    end,

    ["duel session: a choice is private; both choices come with the round's events"] = function(harness)
        local DuelSession = harness.addon().DuelSession
        local seen = {}
        local a = DuelSession.Local({ onObserve = function(_, side, action, events) seen[#seen + 1] = { side = side, action = action, events = events } end })
        local b = DuelSession.Local()
        local session = DuelSession.New({ id = "A-R#1000", seats = { a = a, b = b }, environment = environment(), phase = "picking" })
        session:Submit("a", { k = "team", f = team(1) }, a); session:Submit("b", { k = "team", f = team(1) }, b)
        seen = {}
        session:Submit("b", { k = "move", id = "focus" }, b)
        harness.equal(#seen, 1); harness.equal(seen[1].action.k, "chosen"); harness.equal(seen[1].events, nil)
        for key in pairs(seen[1].action) do harness.equal(key, "k", "nothing of the choice") end
        session:Submit("a", ATTACK, a)
        harness.equal(#seen, 3); harness.equal(seen[3].action.k, "round")
        harness.equal(seen[3].action.a.id, "attack"); harness.equal(seen[3].action.b.id, "focus")
        harness.truthy(#seen[3].events > 3)
    end,

    ["duel session: a committed remote seat must show its choice soon after mine"] = function(harness)
        local DuelSession = harness.addon().DuelSession
        local env, a, remote = environment(), DuelSession.Local(), { kind = "remote", remote = true }
        local session = DuelSession.New({ id = "A-R#1000", seats = { a = a, b = remote }, environment = env, phase = "picking" })
        session:Submit("a", { k = "team", f = team(1) }, a); session:Submit("b", { k = "team", f = team(1) }, remote)
        harness.truthy(session:Submit("b", { k = "commit" }, remote))
        harness.equal(session:Needs().b, nil, "its answer is in; it waits for mine"); harness.truthy(session:HasChosen("b"))
        harness.equal(session:Choice("b"), nil)
        env.advance(session, 40)
        session:Submit("a", ATTACK, a)
        harness.equal(session:Needs().b, "open")
        env.advance(session, DuelSession.TIMERS.open + DuelSession.GRACE)
        harness.equal(session.why, "left"); harness.equal(session.winner, nil)
    end,

    ["duel session: a local seat times out too, a silent remote seat voids after the grace"] = function(harness)
        local addon = harness.addon()
        local DuelSession = addon.DuelSession
        local env = environment()
        local a = DuelSession.Local()
        local session = DuelSession.New({ id = "A-R#1000", seats = { a = a, b = DuelSession.Scripted(attacks(0)) },
            environment = env, phase = "picking" })
        session:Refresh()
        session:Submit("b", { k = "team", f = team(1) }, session.seats.b)
        env.advance(session, DuelSession.TIMERS.pick)
        harness.equal(session.why, "timeout", "my own seat runs out like any other")

        env = environment()
        local remote = { kind = "remote", remote = true }
        session = DuelSession.New({ id = "A-R#1000", seats = { a = a, b = remote }, environment = env, phase = "picking" })
        session:Refresh()
        session:Submit("a", { k = "team", f = team(1) }, a)
        env.advance(session, DuelSession.TIMERS.pick + DuelSession.GRACE - 1)
        harness.equal(session.phase, "picking", "the remote seat gets the grace")
        env.advance(session, 1)
        harness.equal(session.why, "left"); harness.equal(session.winner, nil)
    end,

    ["duel session: an invite nobody answers expires"] = function(harness)
        local DuelSession = harness.addon().DuelSession
        local env = environment()
        local seen
        local a = DuelSession.Local({ onObserve = function(_, side, action) seen = side .. ":" .. action.why end })
        local session = DuelSession.New({ id = "A-R#1000", seats = { a = a, b = DuelSession.Local() }, environment = env })
        session:Refresh()
        env.advance(session, DuelSession.TIMERS.accept)
        harness.equal(session.why, "expired"); harness.equal(seen, "b:expired")
    end,

    ["duel session: a failing controller is logged, the session goes on"] = function(harness)
        local addon = harness.addon()
        local DuelSession = addon.DuelSession
        local warned
        local env = environment()
        env.log = { Warning = function(scope) warned = scope end }
        local broken = { kind = "local", Prompt = function() error("boom") end }
        local session = DuelSession.New({ id = "A-R#1000", seats = { a = broken, b = DuelSession.Local() }, environment = env,
            phase = "picking" })
        session:Refresh()
        harness.equal(warned, "duel.controller")
        harness.truthy(session:Submit("a", { k = "team", f = team(1) }))
    end,

    ["duel session: can invite: each fact off once hides or greys the button"] = function(harness)
        local DuelSession = harness.addon().DuelSession
        local function facts(change)
            local result = { isPlayer = true, isMe = false, isGuildMember = true, friendly = true, instance = "none",
                duelOpen = false, online = true, meInCombat = false, targetInCombat = false, inRange = true,
                sameVersion = true, theirCompanions = 2, myCompanions = 1 }
            for key, value in pairs(change or {}) do result[key] = value end
            return result
        end
        harness.equal(DuelSession.CanInvite(facts()), "ready")
        local cases = {
            { { isPlayer = false }, "hidden", "player" }, { { isMe = true }, "hidden", "me" },
            { { isGuildMember = false }, "hidden", "guild" }, { { friendly = false }, "hidden", "enemy" },
            { { instance = "raid" }, "hidden", "instance" }, { { duelOpen = true }, "hidden", "open" },
            { { instance = "pvp" }, "hidden", "instance" }, { { instance = "arena" }, "hidden", "instance" },
            { { instance = "scenario" }, "hidden", "instance" },
            { { online = false }, "grey", "offline" }, { { meInCombat = true }, "grey", "combat" },
            { { targetInCombat = true }, "grey", "combat" }, { { inRange = false }, "grey", "range" },
            { { sameVersion = false }, "grey", "version" },
            { { myCompanions = 0 }, "grey", "companions" }, { { theirCompanions = 0 }, "grey", "companions" },
            { { online = false, meInCombat = true }, "grey", "offline" }, { { instance = "raid", inRange = false }, "hidden", "instance" },
            { { instance = "party", inRange = false }, "ready" }, { { instance = "party", meInCombat = true }, "grey", "combat" },
            { { instance = "party", online = false }, "grey", "offline" }, { { instance = "party", sameVersion = false }, "grey", "version" },
            { { instance = "party", duelOpen = true }, "hidden", "open" }, { { instance = "party", isGuildMember = false }, "hidden", "guild" },
            { { instance = "party", theirCompanions = 0 }, "grey", "companions" },
        }
        local unchecked = facts(); unchecked.inRange = nil   -- in combat the range is not read
        harness.equal(select(2, DuelSession.CanInvite(unchecked)), "range")
        local loading = facts(); loading.instance = nil; loading.inRange = false   -- a loading screen: the open world rules
        harness.equal(select(2, DuelSession.CanInvite(loading)), "range")
        local dungeonUnchecked = facts({ instance = "party" }); dungeonUnchecked.inRange = nil   -- another instance of the same dungeon
        harness.equal(DuelSession.CanInvite(dungeonUnchecked), "ready")
        local noRecord = facts(); noRecord.theirCompanions = nil   -- no synced record of the member yet
        harness.equal(select(2, DuelSession.CanInvite(noRecord)), "companions")
        for index, case in ipairs(cases) do
            local state, reason = DuelSession.CanInvite(facts(case[1]))
            harness.equal(state, case[2], "case " .. index)
            harness.equal(reason, case[3], "case " .. index)
        end
    end,
}
