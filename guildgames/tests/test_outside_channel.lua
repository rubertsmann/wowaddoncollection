-- Duels with players outside the guild over the real second channel (Core/Net/OutsideChannel.lua) and the real session
-- owner (Core/Game/Duels.lua): several clients, each with its own addon table, on one simulated chat server.

local network = dofile("tests/outside_network.lua")
local withServer, pair, invite = network.withServer, network.pair, network.invite

return {
    ["outside channel: nothing is joined or sent until the player says yes; no is remembered"] = function(harness)
        withServer(harness, function(server, useClock)
            local ann = server.client("Ann-R")
            useClock()
            server.on(ann, ann.addon.OutsideChannel.Start, server.clock)
            server.advance(60)
            harness.truthy(not ann.joined); harness.equal(ann.count, nil)
            server.on(ann, ann.addon.OutsideChannel.SetOn, false)
            server.advance(60)
            harness.truthy(not ann.joined); harness.equal(ann.count, nil); harness.truthy(not ann.addon.OutsideDuels.IsUnasked())
        end)
    end,

    ["outside channel: two guilds hear each other, a whole duel by whisper ends the same on both, noted and paid once"] = function(harness)
        withServer(harness, function(server, useClock)
            local ann, bob = pair(server, useClock)
            harness.truthy(ann.addon.OutsideDuels.Seen("Bob-R", server.clock), "Ann knows Bob takes duels")
            harness.truthy(bob.addon.OutsideDuels.Seen("Ann-R", server.clock))
            local session, reason = invite(server, ann, "Bob-R", "Blues")
            harness.truthy(session, tostring(reason))
            server.advance(900)
            local theirs = bob.addon.Duels.session
            harness.equal(session.phase, "ended"); harness.equal(theirs.phase, "ended")
            harness.truthy(session.why == "ko" or session.why == "turns", tostring(session.why))
            harness.equal(theirs.why, session.why); harness.equal(theirs.winner, session.winner)
            harness.equal(ann.addon.Duel.Checksum(session.state), bob.addon.Duel.Checksum(theirs.state))
            harness.equal(session.teams.b[1].n == "any text", false, "Bob's creature carries Ann's own name for it")
            local winner, loser = session.winner == "a" and ann or bob, session.winner == "a" and bob or ann
            local won, lost = winner.addon.OutsideDuels.Opponents()[1], loser.addon.OutsideDuels.Opponents()[1]
            harness.equal(won.won, 1); harness.equal(lost.lost, 1)
            harness.equal(bob.addon.OutsideDuels.Opponents()[1].guild, "Reds", "the inviter's guild came with the invite")
            harness.equal(winner.addon.Duels.session.paid, winner.addon.OutsideDuels.REWARD)
            harness.equal(#winner.lines, 1); harness.equal(#loser.lines, 0)
        end)
    end,

    ["outside channel: without the hidden channel the question and the answer go by whisper"] = function(harness)
        for _, options in ipairs({ { noChannel = true }, { deaf = true } }) do
            withServer(harness, function(server, useClock)
                local ann, bob = pair(server, useClock, options, options)
                server.advance(120)
                harness.equal(ann.addon.OutsideDuels.Seen("Bob-R", server.clock), nil)
                harness.truthy(server.on(ann, ann.addon.OutsideChannel.Ask, "Bob-R"))
                server.advance(5)
                harness.truthy(ann.addon.OutsideDuels.Seen("Bob-R", server.clock), "the answer came directly")
                harness.equal(server.forge(ann, "Cid-R", { t = "HI", ver = "1", c = 1 }), "dropped", "nobody asked Cid")
                harness.truthy(bob.joined == nil or options.deaf)
            end)
        end
    end,

    ["outside channel: guild members, blocked, ignored and muted players are not heard; a duel message on the public channel is dropped"] = function(harness)
        withServer(harness, function(server, useClock)
            local ann = server.client("Ann-R", { guild = "Reds", roster = { ["Gil-R"] = true }, ignored = "Ig-R" })
            useClock(); server.switchOn(ann); server.advance(10)
            local id = "Cid-R#" .. server.clock
            local function inviteFrom(name, guild) return { t = "INVITE", k = "inv", to = "Ann-R", id = name .. "#" .. server.clock, ver = ann.addon.VERSION, g = guild } end
            harness.equal(server.forge(ann, "Gil-R", inviteFrom("Gil-R")), "refused")
            harness.equal(server.forge(ann, "Ig-R", inviteFrom("Ig-R")), "refused")
            ann.addon.OutsideDuels.Block("Bad-R", server.clock)
            harness.equal(server.forge(ann, "Bad-R", inviteFrom("Bad-R")), "refused")
            harness.equal(server.forge(ann, "Cid-R", inviteFrom("Cid-R", "Reds")), "dropped", "my own guild's name")
            harness.equal(server.forge(ann, "Cid-R", inviteFrom("Cid-R"), "CHANNEL"), "dropped")
            harness.equal(server.forge(ann, "Cid-R", { t = "DUEL", k = "inv", to = "Ann-R", id = id }), "dropped", "an invite in a duel message")
            harness.equal(ann.addon.Duels.session, nil)
            local refused = 0
            for _ = 1, 100 do if server.forge(ann, "Sam-R", { t = "DUEL", k = "acc", to = "Ann-R", id = id }) == "refused" then refused = refused + 1 end end
            harness.equal(refused, 60, "muted after the limit")
        end)
    end,

    ["outside channel: a declined player waits, others get no window at once, block ends the invite and stays"] = function(harness)
        withServer(harness, function(server, useClock)
            local silent = function(addon) return addon.DuelSession.Local({ onPrompt = function() end }) end
            local ann, bob = pair(server, useClock, { guild = "Reds" }, { guild = "Blues", seat = silent })
            local session = invite(server, ann, "Bob-R", "Blues")
            server.advance(5)
            local asked = bob.addon.Duels.session
            harness.equal(asked.phase, "invite"); harness.equal(asked.outside.name, "Ann-R"); harness.equal(asked.outside.guild, "Reds")
            server.on(bob, function() asked:Submit("b", { k = "decline", why = "declined" }, asked.seats.b) end)
            server.advance(5)
            harness.equal(session.why, "declined")
            local again = invite(server, ann, "Bob-R", "Blues")
            server.advance(5)
            harness.equal(bob.addon.Duels.session, asked, "no second window for Ann")
            server.advance(60)
            harness.equal(again.why, "expired", "Ann hears nothing")
            server.advance(400)
            session = invite(server, ann, "Bob-R", "Blues")
            server.advance(5)
            harness.truthy(bob.addon.Duels.session ~= asked, "after the waiting time")
            server.on(bob, bob.addon.Duels.Block, "Ann-R")
            server.advance(5)
            harness.equal(session.why, "declined", "a blocked player only sees a refusal")
            server.advance(400)
            session = invite(server, ann, "Bob-R", "Blues")
            server.advance(70)
            harness.equal(session.why, "expired")
        end)
    end,

    ["outside channel: a guild invite replaces a stranger's waiting invite"] = function(harness)
        withServer(harness, function(server, useClock)
            local silent = function(addon) return addon.DuelSession.Local({ onPrompt = function() end }) end
            local ann, bob = pair(server, useClock, { guild = "Reds" }, { guild = "Blues", seat = silent })
            local session = invite(server, ann, "Bob-R", "Blues")
            server.advance(5)
            local Duels = bob.addon.Duels
            Duels.endpoint.environment.send = function() end
            server.on(bob, Duels.endpoint.OnMessage, Duels.endpoint, { t = "DUEL", k = "inv", to = "Bob-R", id = "Gil-R#" .. server.clock, ver = bob.addon.VERSION }, "Gil-R")
            harness.equal(Duels.session.id:match("^Gil"), "Gil"); harness.equal(Duels.session.outside, nil)
            server.advance(5)
            harness.equal(session.why, "busy")
        end)
    end,

    ["outside channel: an offline opponent ends the duel and the client's error line is hidden"] = function(harness)
        withServer(harness, function(server, useClock)
            local silent = function(addon) return addon.DuelSession.Local({ onPrompt = function() end }) end
            local ann = pair(server, useClock, { guild = "Reds" }, { guild = "Blues", seat = silent })
            local session = invite(server, ann, "Bob-R", "Blues")
            server.advance(2)
            harness.truthy(not server.on(ann, ann.filter, "no player Cid-R"), "a line about somebody else stays")
            harness.truthy(server.on(ann, ann.filter, "no player Bob-R"))
            server.advance(2)
            harness.equal(session.why, "left")
        end)
    end,

    ["outside channel: switching off ends the duel, says goodbye, leaves the channel and stays off"] = function(harness)
        withServer(harness, function(server, useClock)
            local silent = function(addon) return addon.DuelSession.Local({ onPrompt = function() end }) end
            local ann, bob = pair(server, useClock, { guild = "Reds" }, { guild = "Blues", seat = silent })
            local session = invite(server, ann, "Bob-R", "Blues")
            server.advance(3)
            server.on(ann, ann.addon.OutsideChannel.SetOn, false)
            harness.equal(session.phase, "ended")
            server.advance(10)
            harness.equal(bob.addon.Duels.session.phase, "ended", "Bob was told")
            harness.equal(bob.addon.OutsideDuels.Seen("Ann-R", server.clock), nil, "no duel button for Ann any more")
            harness.truthy(not ann.joined); harness.equal(ann.filter, nil); harness.truthy(not ann.channel.active)
            local count = ann.count
            server.advance(1500)
            harness.equal(ann.count, count, "nothing more is sent"); harness.truthy(not ann.joined)
            server.switchOn(ann); server.advance(30)
            harness.truthy(ann.joined)
            harness.truthy(bob.addon.OutsideDuels.Seen("Ann-R", server.clock))
        end)
    end,

    ["outside channel: with duel invites off nobody is told, a question stays unanswered"] = function(harness)
        withServer(harness, function(server, useClock)
            local ann, bob = pair(server, useClock)
            bob.addon.Duels.Settings().allow = false
            server.on(bob, bob.addon.OutsideChannel.OnInvitesAllowed, false)
            server.advance(5)
            harness.equal(ann.addon.OutsideDuels.Seen("Bob-R", server.clock), nil)
            server.on(ann, ann.addon.OutsideChannel.Ask, "Bob-R")
            server.advance(1000)
            harness.equal(ann.addon.OutsideDuels.Seen("Bob-R", server.clock), nil)
        end)
    end,
}
