-- Guild-only sync (protocol 3): pushes, catalog requests and answers that several members could send go out once, the
-- order digest range, and clients that announce wrong revisions still converge.
local function nextRandom(state)
    state.seed = (state.seed * 1103515245 + 12345) % 2147483648
    return state.seed / 2147483648
end

local function newBus() return { peers = {}, order = {}, queue = {}, log = {} } end

local function peer(harness, bus, name, seed, tamper)
    local addon = harness.addon({ now = harness.clock })
    addon.Store.db.me = name
    local orders = addon.Orders.New(function() return harness.clock end, addon.db.orders)
    local randomState = { seed = seed }
    local p = { name = name, addon = addon, orders = orders }
    p.sync = addon.Sync.New({
        send = function(message, channel, target)
            if tamper then tamper(message) end
            bus.queue[#bus.queue + 1] = { from = name, msg = message, dist = channel, target = target }
        end,
        now = function() return harness.clock end,
        random = function() return nextRandom(randomState) end,
        store = addon.Store, orders = orders, me = name, onChange = function() end,
    })
    bus.peers[name] = p
    bus.order[#bus.order + 1] = p
    return p
end

local function pump(bus)
    local guard = 0
    while #bus.queue > 0 and guard < 20000 do
        guard = guard + 1
        local item = table.remove(bus.queue, 1)
        local wire = bus.peers[item.from].addon.Codec.Encode(item.msg)
        item.chunks = math.ceil(#wire / bus.peers[item.from].addon.Codec.CHUNK_BYTES)
        bus.log[#bus.log + 1] = item
        for _, p in ipairs(bus.order) do
            if item.dist == "GUILD" and p.name ~= item.from then p.sync:OnMessage(assert(p.addon.Codec.Decode(wire)), item.from) end
        end
    end
end

local function advance(harness, bus, seconds)
    for _ = 1, seconds do
        harness.clock = harness.clock + 1
        for _, p in ipairs(bus.order) do p.sync:Tick(harness.clock) end
        pump(bus)
    end
end

local function count(bus, messageType)
    local found = 0
    for _, item in ipairs(bus.log) do if item.msg.t == messageType then found = found + 1 end end
    return found
end

local function copyOrders(from, to)
    for _, order in pairs(from.orders.db) do to.orders:Merge(order) end
end

local ENTRY = { name = "Roast Boar", reagents = { { itemID = 10, count = 2 } } }

return {
    ["opush: three holders of the same orders send one push to a member who lacks them (RF2)"] = function(harness)
        harness.clock = 1700000000
        local bus = newBus()
        local a, b, c = peer(harness, bus, "A-R", 1), peer(harness, bus, "B-R", 2), peer(harness, bus, "C-R", 3)
        for index = 1, 3 do a.orders:Create("A-R", index, 1) end
        copyOrders(a, b); copyOrders(a, c)
        local d = peer(harness, bus, "D-R", 4)
        d.sync:Hello(true); pump(bus)
        advance(harness, bus, 10)
        harness.equal(count(bus, "OPUSH"), 1, "one push serves the newcomer")
        harness.equal(#d.orders:List({ showClosed = true }), 3)
    end,

    ["opush: an order changed in between is still pushed by the holder of the newer state (RF2)"] = function(harness)
        harness.clock = 1700000000
        local bus = newBus()
        local a, b = peer(harness, bus, "A-R", 1), peer(harness, bus, "B-R", 2)
        local order = a.orders:Create("A-R", 7, 1)
        copyOrders(a, b)
        harness.clock = harness.clock + 5
        b.orders:Claim(order.id, "B-R")   -- B's copy is newer; nobody was told yet
        local pending = { { message = { t = "OPUSH", orders = { b.orders:Get(order.id) } }, dueAt = 0 } }
        harness.equal(b.addon.Sync.SuppressPushed(pending, a.orders:Get(order.id)), 0, "an older copy does not cancel the newer push")
        harness.truthy(not pending[1].cancelled)
        harness.equal(b.addon.Sync.SuppressPushed(pending, b.orders:Get(order.id)), 1)
        harness.truthy(pending[1].cancelled)
        harness.equal(b.addon.Sync.SuppressPushed(pending, { id = "junk" }), 0, "an invalid order changes nothing")
        local d = peer(harness, bus, "D-R", 4)
        d.sync:Hello(true); pump(bus)
        advance(harness, bus, 10)
        harness.equal(#d.orders:Claimers(d.orders:Get(order.id)), 1, "the newcomer got the claimed state")
    end,

    ["catalog: the newcomer asks once, one of several knowers answers once, the entry is stored (R20, R21)"] = function(harness)
        harness.clock = 1700000000
        local bus = newBus()
        local holders = {}
        for index = 1, 3 do
            local p = peer(harness, bus, "H" .. index .. "-R", index)
            p.addon.Store.PutCatalog({ [1] = ENTRY })
            holders[#holders + 1] = p
        end
        local d, e = peer(harness, bus, "D-R", 4), peer(harness, bus, "E-R", 5)
        for _, h in ipairs(holders) do
            for _, other in ipairs(bus.order) do other.addon.Store.PutCharacter(harness.character(h.name, 50, { 1 })) end
        end
        -- two members lack the entry and both ask: the later request leaves the id out
        d.addon.Sync.RequestMissingCatalog(d.sync, d.addon.Store.GetCharacter("H1-R"))
        e.addon.Sync.RequestMissingCatalog(e.sync, e.addon.Store.GetCharacter("H1-R"))
        advance(harness, bus, 15)
        harness.equal(count(bus, "WANTCAT"), 1, "one request")
        harness.equal(count(bus, "CATALOG"), 1, "one answer")
        harness.equal(d.addon.Store.GetRecipe(1).name, "Roast Boar"); harness.equal(e.addon.Store.GetRecipe(1).name, "Roast Boar")
    end,

    ["catalog: an entry nobody answers is asked again with a later record, at most once per 10 minutes (R22)"] = function(harness)
        harness.clock = 1700000000
        local bus = newBus()
        local d = peer(harness, bus, "D-R", 4)
        local record = harness.character("H-R", 50, { 9 })
        harness.equal(d.addon.Sync.RequestMissingCatalog(d.sync, record), 1)
        advance(harness, bus, 10)
        harness.equal(d.addon.Sync.RequestMissingCatalog(d.sync, record), 0, "not again within 10 minutes")
        harness.clock = harness.clock + d.addon.Sync.CATALOG_ASK_SECONDS
        harness.equal(d.addon.Sync.RequestMissingCatalog(d.sync, record), 1)
        harness.equal(d.addon.Store.GetRecipe(9), nil, "the recipe id stays shown until an entry arrives")
    end,

    ["catalog: an entry that arrives before the sender's record is stored when the record arrives"] = function(harness)
        harness.clock = 1700000000
        local bus = newBus()
        local d = peer(harness, bus, "D-R", 4)
        local status = d.sync:OnMessage({ v = d.addon.PROTOCOL, t = "CATALOG", catalog = { [1] = ENTRY } }, "H-R")
        harness.equal(status, "ignored"); harness.equal(d.addon.Store.GetRecipe(1), nil)
        d.sync:OnMessage({ v = d.addon.PROTOCOL, t = "SNAP", char = harness.character("H-R", 50, { 2 }) }, "H-R")
        harness.equal(d.addon.Store.GetRecipe(1), nil, "a record that does not know the recipe does not vouch for it")
        d.sync:OnMessage({ v = d.addon.PROTOCOL, t = "CATALOG", catalog = { [1] = ENTRY } }, "H-R")
        d.sync:OnMessage({ v = d.addon.PROTOCOL, t = "SNAP", char = harness.character("H-R", 60, { 1, 2 }) }, "H-R")
        harness.equal(d.addon.Store.GetRecipe(1).name, "Roast Boar")
    end,

    ["digest range: two members holding the same 150 orders exchange no OPUSH (R23, RF7)"] = function(harness)
        harness.clock = 1700000000
        local bus = newBus()
        local a, b = peer(harness, bus, "A-R", 1), peer(harness, bus, "B-R", 2)
        for index = 1, 150 do
            harness.clock = harness.clock + 1
            a.orders:Create("A-R", index, 1)
        end
        copyOrders(a, b)
        local digest, coveredFrom = a.orders:Digest(100)
        harness.equal(a.addon.Utility.Count(digest), 100); harness.truthy(coveredFrom)
        for _ = 1, 3 do
            a.sync:Hello(false); b.sync:Hello(false); pump(bus)
            advance(harness, bus, 10)
        end
        harness.equal(count(bus, "OPUSH"), 0)
        -- a member with fewer orders than fit sends no range: an older order it lacks is still pushed
        local c = peer(harness, bus, "C-R", 3)
        local _, none = c.orders:Digest(100)
        harness.equal(none, nil)
        c.sync:Hello(false); pump(bus); advance(harness, bus, 10)
        harness.truthy(count(bus, "OPUSH") >= 1)
    end,

    ["status: a member whose digest names an order I lack differs from me until it arrives (R24)"] = function(harness)
        harness.clock = 1700000000
        local bus = newBus()
        local a, b = peer(harness, bus, "A-R", 1), peer(harness, bus, "B-R", 2)
        a.orders:Create("A-R", 7, 1)
        a.sync:Hello(false)
        local item = table.remove(bus.queue, 1)
        b.sync:OnMessage(assert(b.addon.Codec.Decode(a.addon.Codec.Encode(item.msg))), "A-R")
        harness.equal(b.sync:Status(harness.clock).peersDiffering, 1)
        copyOrders(a, b)
        harness.equal(b.sync:Status(harness.clock).peersDiffering, 0)
    end,

    ["stale reports: members announcing wrong revisions and cut digests still converge cheaply (R25)"] = function(harness)
        harness.clock = 1700000000
        local bus = newBus()
        local tampering = {
            ["Old-R"] = function(message) if message.t == "HELLO" and message.rev and message.rev > 0 then message.rev = message.rev - 100 end end,
            ["New-R"] = function(message) if message.t == "HELLO" and message.rev and message.rev > 0 then message.rev = message.rev + 3600 end end,
            ["Cut-R"] = function(message)
                if message.t == "HELLO" and type(message.odig) == "table" then
                    local kept, index = {}, 0
                    for orderID, version in pairs(message.odig) do
                        index = index + 1
                        if index % 2 == 0 then kept[orderID] = version end
                    end
                    message.odig = kept
                end
            end,
        }
        local names = { "Old-R", "New-R", "Cut-R", "A-R", "B-R", "C-R" }
        for index, name in ipairs(names) do
            local p = peer(harness, bus, name, index * 31, tampering[name])
            p.addon.Store.PutCatalog({ [index] = { name = "Recipe " .. index, reagents = {} } })
            p.addon.Store.PutCharacter(harness.character(name, 1699990000 + index, { index }))
            for orderIndex = 1, 4 do
                harness.clock = harness.clock + 1
                p.orders:Create(name, index * 10 + orderIndex, 1)
            end
        end
        for round = 1, 4 do
            for _, p in ipairs(bus.order) do p.sync:Hello(round == 1) end
            pump(bus)
            advance(harness, bus, 300)
        end
        local reference = bus.order[1]
        for _, p in ipairs(bus.order) do
            for _, q in ipairs(bus.order) do
                local held = p.addon.Store.GetCharacter(q.name)
                harness.truthy(held, p.name .. " lacks " .. q.name)
                harness.equal(held.rev, q.addon.Store.GetCharacter(q.name).rev)
            end
            for orderID in pairs(reference.orders.db) do harness.truthy(p.orders:Get(orderID), p.name .. " lacks order " .. orderID) end
            for index = 1, #names do harness.truthy(p.addon.Store.GetRecipe(index), p.name .. " lacks catalog " .. index) end
        end
        local chunks = 0
        for _, item in ipairs(bus.log) do chunks = chunks + item.chunks end
        harness.truthy(chunks <= 601, "sent " .. chunks .. " chunks, more than the whisper baseline")
    end,
}
