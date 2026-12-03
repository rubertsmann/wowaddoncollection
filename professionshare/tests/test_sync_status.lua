-- The sync status button's view (Core/View/SyncStatus.lua): state rules, tooltip lines only when not zero, and no error
-- for missing or partial status tables.
local NOW = 1700000000

local function active(fields)
    local status = { active = true }
    for key, value in pairs(fields or {}) do status[key] = value end
    return status
end

local function keys(view)
    local found = {}
    for _, line in ipairs(view.lines) do found[line.key] = line.text end
    return found
end

return {
    ["sync status: grey when not started, outside a guild or with nothing known (RF5)"] = function(harness)
        local SyncStatus = harness.addon().SyncStatus
        harness.equal(SyncStatus.Build(nil, nil, NOW).state, "off")
        harness.equal(SyncStatus.Build({}, {}, NOW).state, "off")
        harness.equal(SyncStatus.Build({ active = false, queuedMessages = 5 }, nil, NOW).state, "off")
        harness.equal(#SyncStatus.Build(nil, nil, NOW).lines, 0)
        harness.equal(SyncStatus.Current(NOW).state, "off", "the harness channel is not active")
    end,

    ["sync status: green with nothing left; HELLO and last message shown, zero lines left out"] = function(harness)
        local SyncStatus = harness.addon().SyncStatus
        local view = SyncStatus.Build(active({ lastHelloAt = NOW - 12, lastHeardAt = NOW - 3, peersSeen = 4 }),
            { kinds = { char = { pending = 0, gaveUp = 0, oldestSeconds = 0 } }, scheduled = {}, peersDiffering = 0 }, NOW)
        harness.equal(view.state, "in sync"); harness.equal(view.left, 0); harness.equal(view.summary, "Sync: in sync")
        local lines = keys(view)
        harness.equal(lines.hello, "Last HELLO sent 12 s ago"); harness.equal(lines.heard, "Last message received 3 s ago")
        harness.equal(lines.members, "Members seen with the addon this session: 4")
        harness.equal(lines.sending, nil); harness.equal(lines.waiting, nil); harness.equal(lines.failures, nil)
    end,

    ["sync status: yellow while sending, receiving, pulling or scheduling; counts in the summary"] = function(harness)
        local SyncStatus = harness.addon().SyncStatus
        local view = SyncStatus.Build(active({ queuedMessages = 3, queuedAnswers = 2, estimatedSeconds = 11, oldestQueuedSeconds = 20,
            inFlight = 1, partsReceived = 2, partsTotal = 5 }),
            { kinds = { char = { pending = 2, gaveUp = 0, oldestSeconds = 30 }, offers = { pending = 1, gaveUp = 0, oldestSeconds = 5 } },
              scheduled = { OPUSH = 2, CATALOG = 1 } }, NOW)
        harness.equal(view.state, "syncing"); harness.equal(view.left, 3 + 1 + 3 + 2 + 1)
        harness.equal(view.summary, "Sync: 10 left")
        local lines = keys(view)
        harness.equal(lines.sending, "Sending: 3 messages waiting (about 11 s), 2 of them answers")
        harness.equal(lines.receiving, "Receiving: 1 transfers in progress (2 of 5 parts)")
        harness.equal(lines.waiting, "Waiting for records: 3 (2 characters, 1 offers), the oldest for 30 s")
        harness.equal(lines.orders, "Orders: 2 pushes scheduled"); harness.equal(lines.scheduled, "1 more messages scheduled")
        local differing = SyncStatus.Build(active(), { peersDiffering = 2 }, NOW)
        harness.equal(differing.state, "syncing", "a member with data I lack is not in sync (R24)")
        harness.equal(keys(differing).differ, "2 members differ from me")
    end,

    ["sync status: red for a given-up pull, a recent send failure or a message waiting over 120 s (R15)"] = function(harness)
        local SyncStatus = harness.addon().SyncStatus
        harness.equal(SyncStatus.Build(active(), { kinds = { rep = { pending = 0, gaveUp = 1, oldestSeconds = 0 } } }, NOW).state, "stuck")
        harness.equal(SyncStatus.Build(active({ sendFailures = 1, lastSendFailureAt = NOW - 60 }), nil, NOW).state, "stuck")
        harness.equal(SyncStatus.Build(active({ sendFailures = 1, lastSendFailureAt = NOW - 301 }), nil, NOW).state, "in sync")
        harness.equal(SyncStatus.Build(active({ queuedMessages = 1, oldestQueuedSeconds = 121 }), nil, NOW).state, "stuck")
        harness.equal(SyncStatus.Build(active({ queuedMessages = 1, oldestQueuedSeconds = 120 }), nil, NOW).state, "syncing")
        local view = SyncStatus.Build(active({ sendFailures = 2, rejected = 5, peersOlder = 1, peersNewer = 1 }),
            { kinds = { cds = { gaveUp = 2 } } }, NOW)
        local lines = keys(view)
        harness.equal(lines.gaveUp, "2 records given up (their next HELLO retries)")
        harness.equal(lines.failures, "Send failures this session: 2"); harness.equal(lines.rejected, "Rejected messages this session: 5")
        harness.equal(lines.older, "On an older version (cannot sync): 1")
        harness.equal(view.summary, "Sync: stuck")
    end,

    ["sync status: junk in the status tables gives zeros, never an error (RF5)"] = function(harness)
        local SyncStatus = harness.addon().SyncStatus
        local view = SyncStatus.Build(active({ queuedMessages = "x", inFlight = {} }), { kinds = "x", scheduled = 5 }, NOW)
        harness.equal(view.state, "in sync")
        harness.equal(SyncStatus.Duration(-5), "0 s"); harness.equal(SyncStatus.Duration(300), "5 min"); harness.equal(SyncStatus.Duration(7300), "2 h")
    end,

    ["sync status: the live channel and engine feed the view"] = function(harness)
        local addon = harness.addon({ now = NOW })
        local Communication = addon.Communication
        Communication.active = true
        Communication.sync = addon.Sync.New({ send = function() end, now = function() return NOW end, random = function() return 0 end,
            store = addon.Store, orders = addon.Orders.New(function() return NOW end, {}), me = "Me-R", onChange = function() end })
        Communication.sync:OnMessage({ v = addon.PROTOCOL, t = "HELLO", rev = NOW - 10 }, "Peer-R")
        local view = addon.SyncStatus.Current(NOW + 5)
        harness.equal(view.state, "syncing")
        harness.truthy(keys(view).waiting, "the pending WANT is shown")
        Communication.active = false
    end,
}
