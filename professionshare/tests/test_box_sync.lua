-- Lockbox jobs over the in-memory network: BOX live, HELLO bdig -> BPUSH after login, a peer before 3.3, forged entries,
-- privacy (RF3, RF5)

-- `withBoxes` false: a peer before protocol 3.3 (no lockbox board: it sends no bdig and drops BOX/BPUSH)
local function peer(harness, bus, name, seed, withBoxes, shares)
    local addon = harness.addon()
    addon.Store.db.me = name
    local orders = addon.Orders.New(function() return harness.clock end, addon.Store.db.orders)
    local boxJobs = withBoxes ~= false and addon.BoxJobs.New(function() return harness.clock end, addon.Store.db.boxJobs) or nil
    local rngState = seed
    local p = { name = name, addon = addon, orders = orders, boxJobs = boxJobs, changes = {} }
    p.sync = addon.Sync.New({
        send = function(msg, dist) bus.queue[#bus.queue + 1] = { from = name, msg = msg, dist = dist } end,
        now = function() return harness.clock end,
        random = function() rngState = (rngState * 1103515245 + 12345) % 2147483648; return rngState / 2147483648 end,
        store = addon.Store, orders = orders, boxJobs = boxJobs, me = name, shares = shares,
        onChange = function(kind) p.changes[kind] = (p.changes[kind] or 0) + 1 end,
    })
    bus.peers[name] = p
    return p
end

local function pump(bus)
    local guard = 0
    while #bus.queue > 0 and guard < 5000 do
        guard = guard + 1
        local item = table.remove(bus.queue, 1)
        bus.sent[#bus.sent + 1] = item
        local wire = bus.peers[item.from].addon.Codec.Encode(item.msg)
        for name, p in pairs(bus.peers) do
            if name ~= item.from then p.sync:OnMessage(assert(p.addon.Codec.Decode(wire)), item.from) end
        end
    end
end

local function advance(harness, bus, seconds)
    for _ = 1, seconds do
        harness.clock = harness.clock + 1
        for _, p in pairs(bus.peers) do p.sync:Tick(harness.clock) end
        pump(bus)
    end
end

local function sentTypes(bus, messageType)
    local count = 0
    for _, item in ipairs(bus.sent) do if item.msg.t == messageType then count = count + 1 end end
    return count
end

return {
    ["box sync: a job change travels live as BOX"] = function(harness)
        local bus = { peers = {}, queue = {}, sent = {} }
        local sam, rog = peer(harness, bus, "Sam-R", 1), peer(harness, bus, "Rog-R", 2)
        local job = sam.boxJobs:Create("Sam-R", "Rog-R", { [4634] = 2 })
        sam.sync:BroadcastBoxJob(job)
        pump(bus)
        harness.truthy(rog.boxJobs:Get(job.id)); harness.equal(rog.changes.boxes, 1)
        rog.boxJobs:AddEvent(job.id, "taken", "Rog-R")
        rog.boxJobs:RecordLoot(job.id, "Rog-R", 4634, { [858] = 1 }, 40)
        rog.sync:BroadcastBoxJob(rog.boxJobs:Get(job.id))
        pump(bus)
        local state, opened = sam.addon.BoxJobs.State(sam.boxJobs:Get(job.id))
        harness.equal(state, "opening"); harness.equal(opened, 1)
    end,

    ["box sync: a member who missed changes gets them after its HELLO (bdig -> BPUSH)"] = function(harness)
        local bus = { peers = {}, queue = {}, sent = {} }
        local sam, rog = peer(harness, bus, "Sam-R", 1), peer(harness, bus, "Rog-R", 2)
        local job = sam.boxJobs:Create("Sam-R", "Rog-R", { [4634] = 1 })
        rog.sync:Hello(false)
        pump(bus); advance(harness, bus, 8)
        harness.truthy(rog.boxJobs:Get(job.id))
        harness.truthy(sentTypes(bus, "BPUSH") >= 1)
        bus.sent = {}
        rog.sync:Hello(false)
        pump(bus); advance(harness, bus, 8)
        harness.equal(sentTypes(bus, "BPUSH"), 0, "nothing is pushed once both hold the same version")
    end,

    ["box sync: a peer before 3.3 is never pushed jobs and keeps syncing orders (RF5)"] = function(harness)
        local bus = { peers = {}, queue = {}, sent = {} }
        local sam, old = peer(harness, bus, "Sam-R", 1), peer(harness, bus, "Old-R", 2, false)
        sam.boxJobs:Create("Sam-R", "Old-R", { [4634] = 1 })
        local order = sam.orders:Create("Sam-R", 5, 1)
        old.sync:Hello(false)
        pump(bus); advance(harness, bus, 8)
        harness.equal(sentTypes(bus, "BPUSH"), 0)
        harness.truthy(old.orders:Get(order.id))
        local status = old.sync:OnMessage({ v = old.addon.PROTOCOL, t = "BOX", job = { id = "x" } }, "Sam-R")
        harness.equal(status, "ignored")
    end,

    ["box sync: a forged BOX keeps only entries by their author (RF3)"] = function(harness)
        local bus = { peers = {}, queue = {}, sent = {} }
        local sam = peer(harness, bus, "Sam-R", 1)
        local job = sam.boxJobs:Create("Sam-R", "Rog-R", { [4634] = 1 })
        local forged = { id = job.id, s = "Sam-R", r = "Rog-R", t = job.t, bx = { 4634, 1 },
            ev = { { k = "cancel", b = "Eve-R", t = job.t + 1 }, { k = "done", b = "Rog-R", t = job.t + 2 } },
            lt = { { b = "Eve-R", t = job.t + 3, x = 4634, i = { 858, 9 } } } }
        sam.sync:OnMessage({ v = sam.addon.PROTOCOL, t = "BOX", job = forged }, "Eve-R")
        local stored = sam.boxJobs:Get(job.id)
        harness.equal(#stored.ev, 1); harness.equal(stored.lt, nil)
        harness.equal((sam.addon.BoxJobs.State(stored)), "sent")
    end,

    ["box sync: while my orders are not shared, BOX of mine stays home and BPUSH keeps only others' jobs"] = function(harness)
        local bus = { peers = {}, queue = {}, sent = {} }
        local shares = function(kind) return kind ~= "orders" end
        local sam = peer(harness, bus, "Sam-R", 1, true, shares)
        local mine = sam.boxJobs:Create("Sam-R", "Rog-R", { [4634] = 1 })
        sam.sync:BroadcastBoxJob(mine)
        harness.equal(#bus.queue, 0)
        local others = { id = "Ann-R:1000:1", s = "Ann-R", r = "Rog-R", t = harness.clock, bx = { 4633, 1 } }
        local filtered = sam.addon.Sync.PrivacyFilter(sam.sync.environment, { t = "BPUSH", jobs = { mine, others } })
        harness.equal(#filtered.jobs, 1); harness.equal(filtered.jobs[1].id, others.id)
        harness.equal(sam.addon.Sync.PrivacyFilter(sam.sync.environment, { t = "BPUSH", jobs = { mine } }), nil)
    end,

    ["box sync: a BPUSH someone else sent leaves my own scheduled push of the same job"] = function(harness)
        local addon = harness.addon()
        local jobs = addon.BoxJobs.New(function() return harness.clock end, {})
        local job = jobs:Create("Sam-R", "Rog-R", { [4634] = 1 })
        local pending = { { message = { t = "BPUSH", jobs = { job } } } }
        harness.equal(addon.Sync.SuppressPushedBoxJobs(pending, job), 1)
        harness.truthy(pending[1].cancelled)
    end,
}
