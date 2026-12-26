-- Companion duels over the guild channel: Core/Minigames/DuelRemote.lua (messages, the remote seat, the endpoint) run
-- over its in-memory loopback with real sessions on both ends.

---@param stats? table
---@return table fighter
local function fighter(stats)
    local result = { npc = 100, n = "Wolf", cls = "normal", disp = 1, ty = 0, al = 1, ab = "strike",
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

-- One guild with a shared clock and a loopback; `world.client(name, options)` joins a client and returns
-- { endpoint, holder (.session), sent (its messages) }.
local function world(addon)
    local guild = { clock = 5000, loop = addon.DuelRemote.Loopback(), clients = {} }
    function guild.client(name, options)
        options = options or {}
        local client = { holder = {}, sent = {}, online = {} }
        local sessionEnvironment = { now = function() return guild.clock end }
        client.endpoint = addon.DuelRemote.Endpoint({
            me = function() return name end,
            now = function() return guild.clock end,
            version = options.version or "1.5.0",
            send = function() end,
            busy = function()
                return options.busy or (client.holder.session ~= nil and client.holder.session.phase ~= "ended")
            end,
            current = function() return client.holder.session end,
            start = function(startOptions)
                local session = addon.DuelSession.New({ id = startOptions.id, seats = startOptions.seats, phase = startOptions.phase,
                    environment = sessionEnvironment })
                client.holder.session = session
                session:Refresh()
                return session
            end,
            localSeat = function(side)
                if options.seat then return options.seat(side) end
                return addon.DuelBot.Controller({ roster = options.roster or team(3), delay = 0 })
            end,
            isOnline = function(other) return client.online[other] end,
        })
        local send = guild.loop.Join(name, client.endpoint)
        client.endpoint.environment.send = function(message)
            client.sent[#client.sent + 1] = message
            send(message)
        end
        guild.clients[name] = client
        return client
    end
    -- moves the clock, delivering messages and running both sessions' timers each second
    function guild.advance(seconds)
        for _ = 1, seconds do
            guild.clock = guild.clock + 1
            guild.loop.Flush()
            for _, client in pairs(guild.clients) do
                if client.holder.session then client.holder.session:Tick(guild.clock) end
            end
            guild.loop.Flush()
        end
    end
    return guild
end

local function lastSent(client, kind)
    for index = #client.sent, 1, -1 do if client.sent[index].k == kind then return client.sent[index] end end
end

return {
    ["duel remote: remote vs remote over the loopback ends with the same state and winner on both"] = function(harness)
        local addon = harness.addon()
        for round = 1, 10 do
            local guild = world(addon)
            local inviter = guild.client("Ann-R", { roster = team(6, { atk = 90 + round }) })
            local invited = guild.client("Bob-R", { roster = team(4, { def = 110 }) })
            local session = inviter.endpoint:Invite("Bob-R", addon.DuelBot.Controller({ roster = team(5), delay = 0 }))
            harness.truthy(session, "invite started")
            harness.equal(lastSent(inviter, "inv").ver, "1.5.0")
            guild.loop.Flush()
            local mine, theirs = inviter.holder.session, invited.holder.session
            harness.equal(mine.phase, "ended", "round " .. round)
            harness.equal(theirs.phase, "ended", "round " .. round)
            harness.equal(mine.winner, theirs.winner)
            harness.equal(mine.why, theirs.why)
            harness.equal(addon.Duel.Checksum(mine.state), addon.Duel.Checksum(theirs.state))
            harness.equal(theirs.id, mine.id)
            harness.truthy(mine.why == "ko" or mine.why == "turns", tostring(mine.why))
        end
    end,

    ["duel remote: garbage messages are dropped with a reason"] = function(harness)
        local addon = harness.addon()
        local Parse = addon.DuelRemote.Parse
        local function message(fields)
            local result = { t = "DUEL", to = "Bob-R", id = "Ann-R#5000", k = "cnt", c = 2 }
            for key, value in pairs(fields) do result[key] = value end
            return result
        end
        harness.truthy(Parse(message({}), "Bob-R"))
        harness.equal(select(2, Parse("text", "Bob-R")), "message")
        harness.equal(select(2, Parse(message({ to = "Cid-R" }), "Bob-R")), "not for me")
        harness.equal(select(2, Parse(message({ to = 5 }), "Bob-R")), "not for me")
        harness.equal(select(2, Parse(message({ id = "no hash" }), "Bob-R")), "id")
        harness.equal(select(2, Parse(message({ id = string.rep("x", 90) .. "#1" }), "Bob-R")), "id")
        harness.equal(select(2, Parse(message({ k = "hack" }), "Bob-R")), "kind")
        harness.equal(select(2, Parse(message({ c = 7 }), "Bob-R")), "c")
        harness.equal(select(2, Parse(message({ c = 1.5 }), "Bob-R")), "c")
        harness.equal(select(2, Parse(message({ k = "inv", ver = string.rep("9", 40) }), "Bob-R")), "ver")
        harness.equal(select(2, Parse(message({ k = "dec", why = "rude" }), "Bob-R")), "why")
        harness.equal(select(2, Parse(message({ k = "end", why = "won" }), "Bob-R")), "why")
        local nonce = "0123456789abcdef"
        local act = { k = "act", n = 3, a = "move", mv = "attack", h = 12345, x = nonce }
        harness.truthy(Parse(message(act), "Bob-R"))
        harness.equal(select(2, Parse(message({ k = "act", n = "3", a = "move", mv = "attack", h = 1 }), "Bob-R")), "round")
        harness.equal(select(2, Parse(message({ k = "act", n = 3, a = "move", mv = "attack", h = -1 }), "Bob-R")), "round")
        harness.equal(select(2, Parse(message({ k = "act", n = 3, a = "dance", h = 1 }), "Bob-R")), "a")
        harness.equal(select(2, Parse(message({ k = "act", n = 3, a = "move", mv = string.rep("a", 30), h = 1, x = nonce }), "Bob-R")), "mv")
        harness.equal(select(2, Parse(message({ k = "act", n = 3, a = "move", mv = "Bad|id", h = 1, x = nonce }), "Bob-R")), "mv")
        harness.equal(select(2, Parse(message({ k = "act", n = 3, a = "switch", h = 1, x = nonce }), "Bob-R")), "sl")
        harness.equal(select(2, Parse(message({ k = "act", n = 3, a = "switch", sl = 9, h = 1, x = nonce }), "Bob-R")), "sl")
        harness.equal(select(2, Parse(message({ k = "act", n = 3, a = "move", mv = "attack", h = 1 }), "Bob-R")), "x")
        harness.equal(select(2, Parse(message({ k = "act", n = 3, a = "move", mv = "attack", h = 1, x = "short" }), "Bob-R")), "x")
        harness.equal(select(2, Parse(message({ k = "act", n = 999, a = "move", mv = "attack", h = 1, x = nonce }), "Bob-R")), "round")
        harness.equal(select(2, Parse(message({ k = "rep", n = 3, h = 1 }), "Bob-R")), "sl")
        harness.truthy(Parse(message({ k = "pick", n = 3, h = 1, c = nonce .. nonce }), "Bob-R"))
        harness.equal(select(2, Parse(message({ k = "pick", n = 3, h = 1, c = nonce }), "Bob-R")), "c")
        harness.equal(select(2, Parse(message({ k = "pick", n = 3, h = 1, c = ("x|"):rep(16) }), "Bob-R")), "c")
        -- teams: seven, a hole, a bad entry, a bad move list -> bad (the duel ends as desync); a good one is clean
        harness.truthy(Parse(message({ k = "team", f = team(7) }), "Bob-R").bad)
        harness.truthy(Parse(message({ k = "team", f = { fighter(), nil, fighter() } }), "Bob-R").bad)
        harness.truthy(Parse(message({ k = "team", f = { fighter(), fighter({ atk = "lots" }) } }), "Bob-R").bad)
        harness.truthy(Parse(message({ k = "team", f = { fighter({ mv = { "attack", "nope", "guard", "focus" } }) } }), "Bob-R").bad)
        harness.truthy(Parse(message({ k = "team", f = { fighter({ mv = { "attack", "block" } }) } }), "Bob-R").bad, "not 4 moves")
        -- a critter (type 8) with Dragonfire: its type can't learn it (RF6)
        harness.truthy(Parse(message({ k = "team", f = { fighter({ ty = 8, mv = { "dragonfire", "block", "guard", "focus" } }) } }), "Bob-R").bad)
        local clean = Parse(message({ k = "team", f = { fighter({ ty = 2, mv = { "dragonfire", "rake", "guard", "focus" } }), fighter() } }), "Bob-R")
        harness.equal(#clean.f, 2); harness.equal(table.concat(clean.f[1].mv, ","), "dragonfire,rake,guard,focus"); harness.equal(clean.f[2].mv, nil)
    end,

    ["duel remote: a third member's message for my duel is dropped"] = function(harness)
        local addon = harness.addon()
        local guild = world(addon)
        local inviter = guild.client("Ann-R")
        guild.client("Bob-R", { seat = function() return addon.DuelSession.Local() end })   -- Bob stays at the prompt
        inviter.endpoint:Invite("Bob-R", addon.DuelSession.Local())
        guild.loop.Flush()
        local session = inviter.holder.session
        local status, reason = inviter.endpoint:OnMessage({ t = "DUEL", to = "Ann-R", id = session.id, k = "acc" }, "Cid-R")
        harness.equal(status, "dropped"); harness.equal(reason, "not my opponent")
        harness.equal(session.phase, "invite")
        status, reason = inviter.endpoint:OnMessage({ t = "DUEL", to = "Ann-R", id = "Bob-R#1", k = "acc" }, "Bob-R")
        harness.equal(reason, "no such duel")
        harness.equal(inviter.endpoint:OnMessage({ t = "DUEL", to = "Ann-R", id = session.id, k = "acc" }, "Bob-R"), "ok")
        harness.equal(session.phase, "picking")
    end,

    ["duel remote: a repeated act is ignored, not applied twice"] = function(harness)
        local addon = harness.addon()
        local guild = world(addon)
        local annSeat, bobSeat = addon.DuelSession.Local(), addon.DuelSession.Local()
        local ann = guild.client("Ann-R")
        local bob = guild.client("Bob-R", { seat = function() return bobSeat end })
        ann.endpoint:Invite("Bob-R", annSeat)
        guild.loop.Flush()
        local mine, theirs = ann.holder.session, bob.holder.session
        theirs:Submit("b", { k = "accept" }, bobSeat)
        mine:Refresh(); guild.loop.Flush()
        mine:Submit("a", { k = "team", f = team(2, { spd = 200 }) }, annSeat)
        theirs:Submit("b", { k = "team", f = team(2) }, bobSeat)
        guild.loop.Flush()
        harness.equal(mine.phase, "fighting"); harness.equal(theirs.phase, "fighting")
        mine:Submit("a", { k = "move", id = "attack" }, annSeat)
        guild.loop.Flush()
        local pick = lastSent(ann, "pick")
        for key, value in pairs(pick) do harness.truthy(value ~= "attack" and value ~= "move", "the pick tells nothing: " .. key) end
        harness.equal(lastSent(ann, "act"), nil, "not shown before Bob has chosen")
        harness.truthy(theirs:HasChosen("a")); harness.equal(theirs:Choice("a"), nil)
        harness.equal(bob.endpoint:OnMessage(pick, "Ann-R"), "ok"); harness.equal(theirs.phase, "fighting", "a repeated pick is ignored")
        theirs:Submit("b", { k = "move", id = "guard" }, bobSeat)
        guild.loop.Flush()
        harness.equal(mine.state.round, 2); harness.equal(theirs.state.round, 2)
        local act = lastSent(ann, "act")
        local health = theirs.state.sides.b.team[1].hp
        harness.equal(health, mine.state.sides.b.team[1].hp)
        bob.endpoint:OnMessage(act, "Ann-R")
        harness.equal(theirs.state.sides.b.team[1].hp, health, "not applied twice")
        harness.equal(theirs.phase, "fighting")
    end,

    ["duel remote: a checksum mismatch ends the duel as desync on both"] = function(harness)
        local addon = harness.addon()
        local guild = world(addon)
        local annSeat, bobSeat = addon.DuelSession.Local(), addon.DuelSession.Local()
        local ann = guild.client("Ann-R")
        local bob = guild.client("Bob-R", { seat = function() return bobSeat end })
        ann.endpoint:Invite("Bob-R", annSeat)
        guild.loop.Flush()
        local mine, theirs = ann.holder.session, bob.holder.session
        theirs:Submit("b", { k = "accept" }, bobSeat); guild.loop.Flush()
        mine:Submit("a", { k = "team", f = team(1, { spd = 200 }) }, annSeat)
        theirs:Submit("b", { k = "team", f = team(1) }, bobSeat)
        guild.loop.Flush()
        mine.state.sides.a.team[1].hp = 300   -- my copy drifted (not enough to end the fight)
        mine:Submit("a", { k = "move", id = "attack" }, annSeat)
        guild.loop.Flush()
        harness.equal(theirs.why, "desync", "seen with the pick already"); harness.equal(theirs.winner, nil)
        harness.equal(mine.why, "desync"); harness.equal(mine.winner, nil)
    end,

    ["duel remote: a bad team ends the duel as desync"] = function(harness)
        local addon = harness.addon()
        local guild = world(addon)
        local annSeat = addon.DuelSession.Local()
        local ann = guild.client("Ann-R")
        guild.client("Bob-R", { seat = function() return addon.DuelSession.Local() end })
        ann.endpoint:Invite("Bob-R", annSeat)
        guild.loop.Flush()
        local session = ann.holder.session
        ann.endpoint:OnMessage({ t = "DUEL", to = "Ann-R", id = session.id, k = "acc" }, "Bob-R")
        ann.endpoint:OnMessage({ t = "DUEL", to = "Ann-R", id = session.id, k = "team", f = team(7) }, "Bob-R")
        harness.equal(session.why, "desync")
        harness.equal(lastSent(ann, "end").why, "desync")
    end,

    ["duel remote: busy and version declines"] = function(harness)
        local addon = harness.addon()
        local guild = world(addon)
        local ann = guild.client("Ann-R")
        guild.client("Bob-R", { busy = true })
        guild.client("Cid-R", { version = "1.4.0" })
        ann.endpoint:Invite("Bob-R", addon.DuelSession.Local())
        guild.loop.Flush()
        harness.equal(ann.holder.session.why, "busy")
        ann.endpoint:Invite("Cid-R", addon.DuelSession.Local())
        guild.loop.Flush()
        harness.equal(ann.holder.session.why, "version")
        harness.equal(ann.endpoint:Invite("Ann-R", addon.DuelSession.Local()), nil, "not myself")
        local dan = guild.client("Dan-R", { seat = function() return nil end })   -- no accept UI: declined
        ann.endpoint:Invite("Dan-R", addon.DuelSession.Local())
        guild.loop.Flush()
        harness.equal(ann.holder.session.why, "declined")
        harness.equal(dan.holder.session, nil)
        -- a client on the release before the rarity change is refused (its fighters have the old stats)
        local later = harness.addon()
        local new = world(later)
        local eve = new.client("Eve-R", { version = "1.6.0" })
        new.client("Fay-R", { version = "1.5.0" })
        eve.endpoint:Invite("Fay-R", later.DuelSession.Local())
        new.loop.Flush()
        harness.equal(eve.holder.session.why, "version", "1.6.0 refuses a duel with 1.5.0")
    end,

    ["duel remote: an invite from someone else's name or an old invite is dropped"] = function(harness)
        local addon = harness.addon()
        local guild = world(addon)
        local bob = guild.client("Bob-R")
        local invite = { t = "DUEL", to = "Bob-R", id = "Ann-R#" .. guild.clock, k = "inv", ver = "1.5.0" }
        harness.equal(select(2, bob.endpoint:OnMessage(invite, "Cid-R")), "inviter")
        invite.id = "Ann-R#" .. (guild.clock - 60)
        harness.equal(select(2, bob.endpoint:OnMessage(invite, "Ann-R")), "stale")
        harness.equal(bob.holder.session, nil)
    end,

    ["duel remote: crossed invites keep the earlier one"] = function(harness)
        local addon = harness.addon()
        local guild = world(addon)
        local annSeat, bobSeat = addon.DuelSession.Local(), addon.DuelSession.Local()
        local ann = guild.client("Ann-R", { seat = function() return annSeat end })
        local bob = guild.client("Bob-R", { seat = function() return bobSeat end })
        ann.endpoint:Invite("Bob-R", annSeat)
        bob.endpoint:Invite("Ann-R", bobSeat)   -- same second: "Ann-R" < "Bob-R" keeps Ann's
        guild.loop.Flush()
        local kept = ann.holder.session
        harness.equal(kept.id, "Ann-R#" .. guild.clock)
        harness.equal(kept.phase, "invite")
        harness.equal(bob.holder.session.id, kept.id, "Bob dropped his own invite and holds Ann's")
        harness.equal(bob.holder.session:Needs().b, "accept")
    end,

    ["duel remote: an invite nobody answers expires on both sides without a message"] = function(harness)
        local addon = harness.addon()
        local guild = world(addon)
        local ann = guild.client("Ann-R")
        local bob = guild.client("Bob-R", { seat = function() return addon.DuelSession.Local() end })
        ann.endpoint:Invite("Bob-R", addon.DuelSession.Local())
        guild.loop.Flush()
        local sentBefore = #ann.sent + #bob.sent
        guild.advance(addon.DuelSession.TIMERS.accept + addon.DuelSession.GRACE)
        harness.equal(bob.holder.session.why, "expired")
        harness.equal(ann.holder.session.why, "expired")
        harness.equal(#ann.sent + #bob.sent, sentBefore, "nothing sent")
    end,

    ["duel remote: a silent opponent voids the duel, an offline one at once"] = function(harness)
        local addon = harness.addon()
        local guild = world(addon)
        local annSeat, bobSeat = addon.DuelSession.Local(), addon.DuelSession.Local()
        local ann = guild.client("Ann-R")
        local bob = guild.client("Bob-R", { seat = function() return bobSeat end })
        ann.endpoint:Invite("Bob-R", annSeat)
        guild.loop.Flush()
        bob.holder.session:Submit("b", { k = "accept" }, bobSeat)
        guild.loop.Flush()
        ann.holder.session:Submit("a", { k = "team", f = team(1) }, annSeat)
        guild.loop.Flush()
        -- Bob reloads: his client forgets the duel and says nothing more
        guild.clients["Bob-R"] = nil
        bob.holder.session = nil
        guild.advance(addon.DuelSession.TIMERS.pick + addon.DuelSession.GRACE)
        harness.equal(ann.holder.session.why, "left"); harness.equal(ann.holder.session.winner, nil)

        guild = world(addon)
        ann = guild.client("Ann-R")
        guild.client("Bob-R", { seat = function() return addon.DuelSession.Local() end })
        ann.endpoint:Invite("Bob-R", addon.DuelSession.Local())
        guild.loop.Flush()
        ann.online["Bob-R"] = false
        ann.endpoint:Tick()
        harness.equal(ann.holder.session.why, "left")
    end,

    ["duel remote: turn timeouts and forfeits reach the other side"] = function(harness)
        local addon = harness.addon()
        local function fight(guild)
            local annSeat, bobSeat = addon.DuelSession.Local(), addon.DuelSession.Local()
            local ann = guild.client("Ann-R")
            local bob = guild.client("Bob-R", { seat = function() return bobSeat end })
            ann.endpoint:Invite("Bob-R", annSeat)
            guild.loop.Flush()
            bob.holder.session:Submit("b", { k = "accept" }, bobSeat); guild.loop.Flush()
            ann.holder.session:Submit("a", { k = "team", f = team(1, { spd = 200 }) }, annSeat)
            bob.holder.session:Submit("b", { k = "team", f = team(1) }, bobSeat)
            guild.loop.Flush()
            return ann, bob, annSeat, bobSeat
        end
        local guild = world(addon)
        local ann, bob = fight(guild)
        guild.advance(addon.DuelSession.TIMERS.choose)   -- both stay silent
        harness.equal(ann.holder.session.why, "idle"); harness.equal(ann.holder.session.winner, nil)
        harness.equal(bob.holder.session.why, "idle"); harness.equal(bob.holder.session.winner, nil)

        guild = world(addon)
        local _, bobSeat
        ann, bob, _, bobSeat = fight(guild)
        bob.holder.session:Submit("b", { k = "move", id = "attack" }, bobSeat)
        guild.advance(addon.DuelSession.TIMERS.choose)   -- Ann never chooses
        harness.equal(ann.holder.session.why, "timeout"); harness.equal(ann.holder.session.winner, "b")
        harness.equal(bob.holder.session.why, "timeout"); harness.equal(bob.holder.session.winner, "b")

        guild = world(addon)
        ann, bob, _, bobSeat = fight(guild)
        bob.holder.session:Submit("b", { k = "forfeit" }, bobSeat)
        guild.loop.Flush()
        harness.equal(ann.holder.session.why, "forfeit"); harness.equal(ann.holder.session.winner, "a")
        harness.equal(bob.holder.session.winner, "a")
    end,

    ["duel remote: a 6-fighter team message stays under 2 KB encoded"] = function(harness)
        local addon = harness.addon()
        local fighters = {}
        for index = 1, 6 do
            fighters[index] = fighter({ npc = 99999 + index, n = string.rep("N", 40), nk = string.rep("K", 24),
                disp = 123456, atk = 999999, def = 999999, spd = 999999, vit = 999999, al = 50, tl = 120, bf = { "a", "b", "c" },
                mv = { "attack", "block", "guard", "focus" } })
        end
        local message = { t = "DUEL", to = "Somebody-Realm", id = "Somebody-Realm#1794873600", k = "team", f = fighters }
        local encoded = addon.Codec.Encode(message)
        harness.truthy(#encoded <= addon.DuelRemote.MAXIMUM_TEAM_BYTES, "team message is " .. #encoded .. " bytes")
    end,

    ["duel remote: the sync engine hands DUEL to onDuel, and drops it as unknown without one"] = function(harness)
        local addon = harness.addon()
        local seen
        local function newSync(onDuel)
            return addon.Sync.New({ send = function() end, now = function() return 1 end, random = function() return 0 end,
                me = "A-R", onChange = function() end, onDuel = onDuel })
        end
        local message = { t = "DUEL", v = addon.PROTOCOL, to = "A-R", id = "B-R#1", k = "acc" }
        harness.equal(newSync(function(received, sender) seen = sender .. ":" .. received.k end):OnMessage(message, "B-R"), "ok")
        harness.equal(seen, "B-R:acc")
        local status, reason = newSync(nil):OnMessage(message, "B-R")
        harness.equal(status, "dropped"); harness.equal(reason, "unknown message type DUEL")
    end,

    ["duel remote: a peer's fourth battle item ends the duel as desync, not applied"] = function(harness)
        local addon = harness.addon()
        local guild = world(addon)
        local annSeat, bobSeat = addon.DuelSession.Local(), addon.DuelSession.Local()
        local ann = guild.client("Ann-R")
        local bob = guild.client("Bob-R", { seat = function() return bobSeat end })
        ann.endpoint:Invite("Bob-R", annSeat)
        guild.loop.Flush()
        local mine, theirs = ann.holder.session, bob.holder.session
        theirs:Submit("b", { k = "accept" }, bobSeat); guild.loop.Flush()
        mine:Submit("a", { k = "team", f = team(1, { spd = 200 }) }, annSeat)
        theirs:Submit("b", { k = "team", f = team(1) }, bobSeat)
        guild.loop.Flush()
        for round = 1, 3 do
            mine.state.sides.a.team[1].hp, theirs.state.sides.a.team[1].hp = 10, 10   -- the same on both copies
            harness.truthy(mine:Submit("a", { k = "item", id = "healingDraught" }, annSeat), "item " .. round)
            guild.loop.Flush()
            harness.truthy(theirs:Submit("b", { k = "move", id = round == 2 and "guard" or "block" }, bobSeat))
            guild.loop.Flush()
        end
        harness.equal(theirs.state.sides.a.items, 3); harness.equal(theirs.phase, "fighting")
        local health = theirs.state.sides.a.team[1].hp
        -- a peer that ignores the limit chooses a fourth item
        local round, checksum = theirs.state.round, addon.Duel.Checksum(theirs.state)
        local act = { t = "DUEL", to = "Bob-R", id = theirs.id, k = "act", n = round, h = checksum, a = "item", mv = "healingDraught", x = ("a1"):rep(8) }
        ann.endpoint.environment.send({ t = "DUEL", to = "Bob-R", id = theirs.id, k = "pick", n = round, h = checksum,
            c = addon.DuelRemote.Commitment(theirs.id, round, "a", act) })
        guild.loop.Flush()
        theirs:Submit("b", { k = "move", id = "attack" }, bobSeat)
        ann.endpoint.environment.send(act)
        guild.loop.Flush()
        harness.equal(theirs.why, "desync")
        harness.equal(theirs.state.sides.a.items, 3, "not applied")
        harness.equal(theirs.state.sides.a.team[1].hp, health)
    end,

    ["duel remote: showing another choice than the hashed one, or showing it before mine is in, ends the duel"] = function(harness)
        local addon = harness.addon()
        local function fight()
            local guild = world(addon)
            local annSeat, bobSeat = addon.DuelSession.Local(), addon.DuelSession.Local()
            local ann = guild.client("Ann-R")
            local bob = guild.client("Bob-R", { seat = function() return bobSeat end })
            ann.endpoint:Invite("Bob-R", annSeat); guild.loop.Flush()
            local theirs = bob.holder.session
            theirs:Submit("b", { k = "accept" }, bobSeat); guild.loop.Flush()
            ann.holder.session:Submit("a", { k = "team", f = team(1) }, annSeat)
            theirs:Submit("b", { k = "team", f = team(1) }, bobSeat); guild.loop.Flush()
            local act = { t = "DUEL", to = "Bob-R", id = theirs.id, k = "act", n = 1, h = addon.Duel.Checksum(theirs.state), a = "move",
                mv = "attack", x = ("a1"):rep(8) }
            local pick = { t = "DUEL", to = "Bob-R", id = theirs.id, k = "pick", n = 1, h = act.h, c = addon.DuelRemote.Commitment(theirs.id, 1, "a", act) }
            return bob, theirs, bobSeat, pick, act
        end
        local bob, theirs, seat, pick, act = fight()
        bob.endpoint:OnMessage(pick, "Ann-R")
        theirs:Submit("b", { k = "move", id = "attack" }, seat)
        act.mv = "block"
        bob.endpoint:OnMessage(act, "Ann-R")
        harness.equal(theirs.why, "desync"); harness.equal(theirs.state.round, 1)

        bob, theirs, seat, pick, act = fight()
        bob.endpoint:OnMessage(pick, "Ann-R"); bob.endpoint:OnMessage(act, "Ann-R")
        harness.equal(theirs.why, "desync", "an honest client shows nothing before my pick")

        -- out of order: the act overtakes its pick
        bob, theirs, seat, pick, act = fight()
        theirs:Submit("b", { k = "move", id = "attack" }, seat)
        bob.endpoint:OnMessage(act, "Ann-R")
        harness.equal(theirs.phase, "fighting"); harness.equal(theirs.state.round, 1)
        bob.endpoint:OnMessage(pick, "Ann-R")
        harness.equal(theirs.state.round, 2)
    end,

    ["duel remote: both replace after the same round, whichever is heard first"] = function(harness)
        local addon = harness.addon()
        addon.DuelMoves.Register({ id = "bothTest", order = 99, name = "b", description = "", icon = "Interface\\Icons\\x", power = 10,
            resolve = function(context) context.target.hp, context.user.hp = 0, 0 end })
        local guild = world(addon)
        local annSeat, bobSeat = addon.DuelSession.Local(), addon.DuelSession.Local()
        local ann = guild.client("Ann-R")
        local bob = guild.client("Bob-R", { seat = function() return bobSeat end })
        ann.endpoint:Invite("Bob-R", annSeat); guild.loop.Flush()
        local mine, theirs = ann.holder.session, bob.holder.session
        theirs:Submit("b", { k = "accept" }, bobSeat); guild.loop.Flush()
        mine:Submit("a", { k = "team", f = team(2) }, annSeat); theirs:Submit("b", { k = "team", f = team(2) }, bobSeat)
        guild.loop.Flush()
        for _, session in ipairs({ mine, theirs }) do
            for _, side in ipairs({ "a", "b" }) do table.insert(session.state.sides[side].team[1].moves, "bothTest") end
        end
        mine:Submit("a", { k = "move", id = "bothTest" }, annSeat); theirs:Submit("b", { k = "move", id = "bothTest" }, bobSeat)
        guild.loop.Flush()
        harness.truthy(mine.state.replace.a and theirs.state.replace.b)
        -- both answer before either message arrives, then choose at once
        mine:Submit("a", { k = "replace", slot = 2 }, annSeat); theirs:Submit("b", { k = "replace", slot = 2 }, bobSeat)
        guild.loop.Flush()
        harness.equal(mine.why, nil); harness.equal(mine.state.round, 2)
        harness.equal(addon.Duel.Checksum(mine.state), addon.Duel.Checksum(theirs.state))
        mine:Submit("a", { k = "move", id = "attack" }, annSeat); theirs:Submit("b", { k = "move", id = "attack" }, bobSeat)
        guild.loop.Flush()
        harness.equal(mine.state.round, 3); harness.equal(theirs.state.round, 3)
    end,
}
