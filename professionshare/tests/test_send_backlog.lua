-- The send queue must not build up outdated record answers (a live session queued 434 chunks, the oldest 12 minutes old).
local function withChat(body)
    local saved = C_ChatInfo
    local calls = {}
    C_ChatInfo = { SendAddonMessage = function(prefix, text, channel, target)
        calls[#calls + 1] = { prefix = prefix, text = text, channel = channel, target = target }
        return 0
    end, RegisterAddonMessagePrefix = function() return true end }
    local ok, errorMessage = pcall(body, calls)
    C_ChatInfo = saved
    if not ok then error(errorMessage, 0) end
end

return {
    ["send queue: record answers are replaceable, orders and requests are not; requests jump the queue"] = function(harness)
        local addon = harness.addon()
        local options = addon.Communication.options
        for _, messageType in ipairs({ "SNAP", "OFFERS", "ACCESS", "FEEDBACK" }) do harness.truthy(options.replaceableTypes[messageType], messageType) end
        for _, messageType in ipairs({ "OPUSH", "ORDER", "HELLO", "WANT", "WANTO", "WANTA", "WANTF" }) do
            harness.equal(options.replaceableTypes[messageType], nil, messageType)
        end
        for _, messageType in ipairs({ "WANT", "WANTO", "WANTA", "WANTF", "HELLO" }) do harness.truthy(options.priorityTypes[messageType], messageType) end
    end,

    ["send queue: recipe drop alerts that waited out a long lockdown are not sent late, records keep the default limit"] = function(harness)
        local options = harness.addon().Communication.options
        harness.equal(options.maximumWaitSeconds.DROP, 900); harness.equal(options.maximumWaitSeconds.DROPA, 900)
        for _, messageType in ipairs({ "HELLO", "OPUSH", "ORDER", "SNAP" }) do harness.equal(options.maximumWaitSeconds[messageType], nil, messageType) end
    end,

    ["send queue: three record changes leave one answer waiting on GUILD"] = function(harness)
        local addon = harness.addon({ now = 1700000000 })
        withChat(function(calls)
            local Communication = addon.Communication
            Communication.active = true
            local function record(rev)
                local recipes = {}
                for recipeID = 1, 200 do recipes[recipeID] = true end
                return harness.character("Me", rev, recipes)
            end
            for rev = 1, 3 do Communication.Send({ t = "SNAP", char = record(rev) }, "GUILD") end
            local waitingMessages = {}
            for _, chunk in ipairs(Communication.queue) do waitingMessages[chunk.traceEntry] = true end
            local count = 0
            for _ in pairs(waitingMessages) do count = count + 1 end
            harness.equal(count, 1, "only the newest SNAP waits")
            LibStub("LibGuildSync-1.0").Channel.shared.tokens = 600
            while #Communication.queue > 0 do Communication._pump(0) end
            for _, call in ipairs(calls) do harness.equal(call.channel, "GUILD") end
            harness.truthy(#calls > 0)
        end)
    end,
}
