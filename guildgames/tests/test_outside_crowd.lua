-- Many players on the hidden channel for duels at once. Two clients run the real code (tests/outside_network.lua); the
-- crowd around them is simulated by its messages: everybody says HI every 10 to 12 minutes, asks about strangers they
-- target and answers when asked, within the limits of Core/Minigames/OutsideDuels.lua. It holds that the crowd costs me
-- nothing: my sends, my guild's messages, the invites I get and what is kept in memory.
local network = dofile("tests/outside_network.lua")

local GUILD_MESSAGE_EVERY = 10   -- seconds between two messages of another addon on the shared send budget

-- Simulates `minutes` of a channel with `players` others, each asking `asksPerMinute` times a minute (`askMe`: all of
-- them ask about Ann). Bob invites Ann after the third minute. Returns what was measured on Ann's client.
local function simulate(harness, players, asksPerMinute, minutes, askMe)
    local result = { heard = 0, sent = 0, slowest = 0, guildSent = 0 }
    network.withServer(harness, function(server, useClock)
        local ann, bob = server.client("Ann-R", { guild = "Reds" }), server.client("Bob-R", { guild = "Blues" })
        useClock()
        local addon, library = ann.addon, ann.library
        local codec, prefix = ann.channel.options.codec, addon.OutsideChannel.PREFIX
        local function wire(message) return codec.Header("0001a", 1, 1) .. codec.Encode(message) end
        local hi, asks = wire({ t = "HI", ver = addon.VERSION, c = 1 }), {}
        for index = 1, 50 do asks[index] = wire({ t = "ASK", to = askMe and "Ann-R" or "Passer" .. index .. "-R" }) end

        -- the same pseudo-random crowd in every run
        local seed = 1
        local function random() seed = (seed * 16807) % 2147483647 return seed / 2147483647 end
        local nextHi = {}
        for index = 1, players do nextHi[index] = server.clock + math.floor(random() * 660) end
        local askDebt = 0
        local function say(index, text)
            server.sent[#server.sent + 1] = { from = "Crowd" .. index .. "-R", prefix = prefix, text = text, channel = "CHANNEL" }
        end
        server.onSecond = function(now)
            for _ = 1, 2 do server.sent[#server.sent + 1] = { from = "Flooder-R", prefix = prefix, text = hi, channel = "CHANNEL" } end
            for index = 1, players do
                if now >= nextHi[index] then say(index, hi); nextHi[index] = now + 600 + math.floor(random() * 120) end
            end
            askDebt = askDebt + players * asksPerMinute / 60
            while askDebt >= 1 do
                askDebt = askDebt - 1
                say(1 + math.floor(random() * players), asks[1 + math.floor(random() * #asks)])
            end
            result.heard = result.heard + #server.sent
        end

        -- another addon of mine on the same send budget, talking to the guild
        local guildChannel = library.Channel.New({ prefix = "Other", codec = codec, log = addon.Log, trace = addon.Trace,
            me = function() return "Ann-R" end, version = "1", guild = function() return addon.Api end,
            newSync = function() return { statistics = { dropped = 0 }, Tick = function() end, OnMessage = function() return "ok" end } end })
        library.Channel.shared.channels[#library.Channel.shared.channels + 1] = guildChannel
        guildChannel.active = true

        addon.Trace.Clear()
        server.switchOn(ann); server.switchOn(bob)
        local session, reason, inviteAt
        local started = os.clock()
        for second = 1, minutes * 60 do
            if second % GUILD_MESSAGE_EVERY == 0 then
                server.on(ann, guildChannel.Send, { t = "NEWS", at = second }, "GUILD")
                result.guildSent = result.guildSent + 1
            end
            if second % 5 == 0 then server.on(ann, addon.OutsideChannel.Ask, "Stranger" .. second .. "-R") end   -- a busy town
            if second == 185 then session, reason = network.invite(server, bob, "Ann-R", "Reds") end
            server.advance(1)
            result.slowest = math.max(result.slowest, #guildChannel.queue)
            if second == 60 then result.isMuted = addon.OutsideDuels.IsMuted("Flooder-R", server.clock) end
            if session and not inviteAt and addon.Duels.session then inviteAt = second - 185 end
        end
        harness.truthy(session, tostring(reason))
        result.milliseconds = (os.clock() - started) * 1000 / (minutes * 60)
        result.sent = ann.count - result.guildSent
        result.inviteAfter, result.duel = inviteAt, session.why
        result.inTrace = 0
        for _, entry in ipairs(addon.Trace.List("in")) do if entry.ch == "CHANNEL" then result.inTrace = result.inTrace + 1 end end
        result.waiting = #ann.channel.queue
        result.mostKept = 0
        for _, list in pairs(addon.OutsideDuels.memory) do
            if type(list) == "table" then result.mostKept = math.max(result.mostKept, addon.Utility.Count(list)) end
        end
        result.knowsBob = addon.OutsideDuels.Seen("Bob-R", server.clock) ~= nil
    end)
    print(("    crowd of %d (%s asks/min each): heard %.0f/min, sent %.1f/min, guild queue at most %d, invite after %s s, duel %s, %.1f ms per second"):format(
        players, asksPerMinute, result.heard / minutes, result.sent / minutes, result.slowest, tostring(result.inviteAfter), tostring(result.duel), result.milliseconds))
    return result
end

-- `isOverLimit`: more is said than I listen to (PUBLIC_PER_COUNT), so I may not know that somebody takes duels.
local function holds(harness, result, minutes, isOverLimit)
    harness.truthy(result.sent / minutes <= 12, "I send " .. result.sent / minutes .. " messages a minute")
    harness.truthy(result.slowest <= 1, "my guild's messages wait: " .. result.slowest)
    harness.truthy(result.inviteAfter and result.inviteAfter <= 5, "the invite came after " .. tostring(result.inviteAfter))
    harness.truthy(result.duel == "ko" or result.duel == "turns", "the duel ended by " .. tostring(result.duel))
    harness.truthy(result.waiting <= 2, "still queued: " .. result.waiting)
    harness.truthy(result.mostKept <= 3000, "kept " .. result.mostKept)
    harness.truthy(result.isMuted, "a flooder hides in the crowd")
    harness.truthy(result.knowsBob or isOverLimit, "Bob takes duels, but the crowd pushed him out")
    harness.truthy(result.inTrace <= 2 * minutes + 2, "the crowd fills the trace, where my guild's messages belong: " .. result.inTrace)
end

local suite = {}
for _, case in ipairs({ { 50, 0.5 }, { 300, 1 }, { 2000, 1 }, { 5000, 1 } }) do
    local players, asks = case[1], case[2]
    suite[("outside crowd: %d players on the hidden channel cost me nothing"):format(players)] = function(harness)
        holds(harness, simulate(harness, players, asks, 20), 20, players > 3000)
    end
end

suite["outside crowd: 300 players all ask about me, I answer once a minute"] = function(harness)
    holds(harness, simulate(harness, 300, 1, 20, true), 20)
end

return suite
