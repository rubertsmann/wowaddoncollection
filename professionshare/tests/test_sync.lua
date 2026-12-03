-- Sync protocol over an in-memory network (RF3, RF5)
local function peer(harness, bus, name, seed)
    local addon = harness.addon()
    addon.Store.db.me = name
    local orders = addon.Orders.New(function() return harness.clock end, addon.db.orders)
    local rngState = seed
    local p = { name = name, addon = addon, orders = orders, changes = 0 }
    p.sync = addon.Sync.New({
        send = function(msg, dist, target) bus.queue[#bus.queue + 1] = { from = name, msg = msg, dist = dist, target = target } end,
        now = function() return harness.clock end,
        random = function() rngState = (rngState * 1103515245 + 12345) % 2147483648; return rngState / 2147483648 end,
        store = addon.Store, orders = orders, me = name,
        onChange = function() p.changes = p.changes + 1 end,
    })
    bus.peers[name] = p
    return p
end

local function newBus() return { peers = {}, queue = {}, delivered = 0 } end

-- deliver everything queued (messages are tables; round-trip through the codec so the wire format is covered)
local function pump(harness, bus, drop)
    local guard = 0
    while #bus.queue > 0 and guard < 5000 do
        guard = guard + 1
        local item = table.remove(bus.queue, 1)
        local sender = bus.peers[item.from]
        local wire = sender.addon.Codec.Encode(item.msg)
        for name, p in pairs(bus.peers) do
            local to = (item.dist == "GUILD" and name ~= item.from) or (item.dist == "WHISPER" and name == item.target)
            if to and not (drop and drop()) then
                local msg = assert(p.addon.Codec.Decode(wire))
                p.sync:OnMessage(msg, item.from)
                bus.delivered = bus.delivered + 1
            end
        end
    end
end

local function advance(harness, bus, seconds)
    for _ = 1, seconds do
        harness.clock = harness.clock + 1
        for _, p in pairs(bus.peers) do p.sync:Tick(harness.clock) end
        pump(harness, bus)
    end
end

return {
    ["sync: a peer with a newer record is pulled via HELLO -> WANT -> SNAP"] = function(harness)
        local bus = newBus()
        local a, b = peer(harness, bus, "A-R", 1), peer(harness, bus, "B-R", 2)
        a.addon.Store.PutCharacter(harness.character("A-R", 50, { 1, 2 }))
        a.addon.Store.PutCatalog({ [1] = { name = "R1", reagents = { { itemID = 9, count = 1 } } } })
        a.sync:Hello(false)
        pump(harness, bus); advance(harness, bus, 3)
        local got = b.addon.Store.GetCharacter("A-R")
        harness.truthy(got); harness.equal(got.rev, 50)
        harness.equal(b.addon.Store.GetRecipe(1), nil, "the catalog entry is asked for separately")
        advance(harness, bus, 12)
        harness.equal(b.addon.Store.GetRecipe(1).name, "R1")
    end,

    ["sync: own echo, garbage and wrong version are dropped without errors (RF5)"] = function(harness)
        local bus = newBus()
        local a = peer(harness, bus, "A-R", 1)
        a.sync:OnMessage({ v = a.addon.PROTOCOL, t = "HELLO", rev = 1 }, "A-R")
        a.sync:OnMessage("junk", "B-R")
        a.sync:OnMessage({ v = 9, t = "HELLO", rev = 1 }, "B-R")
        a.sync:OnMessage({ v = a.addon.PROTOCOL, t = "NOPE" }, "B-R")
        a.sync:OnMessage({ v = a.addon.PROTOCOL, t = "HELLO", rev = "x" }, "B-R")
        a.sync:OnMessage({ v = a.addon.PROTOCOL, t = "SNAP", char = harness.character("C-R", 5, {}) }, "B-R")   -- B claims to author C
        harness.equal(a.sync.statistics.dropped, 6); harness.equal(a.addon.Store.GetCharacter("C-R"), nil)
    end,

    ["sync: a peer cannot overwrite my record with an older revision"] = function(harness)
        local bus = newBus()
        local a = peer(harness, bus, "A-R", 1)
        a.addon.Store.PutCharacter(harness.character("B-R", 100, { 1 }))
        a.sync:OnMessage({ v = a.addon.PROTOCOL, t = "SNAP", char = harness.character("B-R", 10, { 1, 2, 3 }), catalog = {} }, "B-R")
        harness.equal(a.addon.Store.GetCharacter("B-R").rev, 100)
    end,

    ["sync: orders propagate by broadcast and reach a latecomer via HELLO digest"] = function(harness)
        local bus = newBus()
        local a, b, c = peer(harness, bus, "A-R", 1), peer(harness, bus, "B-R", 2), peer(harness, bus, "C-R", 3)
        local ord = a.orders:Create("A-R", 7, 2)
        a.sync:BroadcastOrder(ord)
        pump(harness, bus)
        harness.truthy(b.orders:Get(ord.id)); harness.truthy(c.orders:Get(ord.id))
        local d = peer(harness, bus, "D-R", 4)            -- joins later, has nothing
        d.sync:Hello(true)
        pump(harness, bus); advance(harness, bus, 15)
        harness.truthy(d.orders:Get(ord.id))
    end,

    ["sync: concurrent claims over the wire converge on all peers (RF4)"] = function(harness)
        local bus = newBus()
        local a, b, c = peer(harness, bus, "A-R", 1), peer(harness, bus, "B-R", 2), peer(harness, bus, "C-R", 3)
        local ord = a.orders:Create("C-R", 7, 1)
        a.sync:BroadcastOrder(ord); pump(harness, bus)
        harness.clock = harness.clock + 1
        a.sync:BroadcastOrder(a.orders:Claim(ord.id, "A-R"))
        b.sync:BroadcastOrder(b.orders:Claim(ord.id, "B-R"))
        pump(harness, bus)
        for _, p in pairs({ a, b, c }) do harness.equal(#p.orders:Claimers(p.orders:Get(ord.id)), 2, p.name) end
    end,

    ["sync: 40 peers logging in at once converge and stay within a bounded message count (RF3)"] = function(harness)
        local bus = newBus()
        local peers = {}
        for i = 1, 40 do
            local p = peer(harness, bus, "P" .. i .. "-R", i)
            p.addon.Store.PutCharacter(harness.character(p.name, 100 + i, { i }))
            peers[#peers + 1] = p
        end
        for _, p in ipairs(peers) do p.sync:Hello(true) end
        pump(harness, bus); advance(harness, bus, 40)
        for _, p in ipairs(peers) do
            for _, q in ipairs(peers) do
                harness.truthy(p.addon.Store.GetCharacter(q.name), p.name .. " lacks " .. q.name)
            end
        end
        local maxSent = 0
        for _, p in ipairs(peers) do maxSent = math.max(maxSent, p.sync.statistics.sent) end
        -- 1 hello + <= 20 login replies + one WANT and one SNAP per other peer: linear, no duplicate pulls
        harness.truthy(maxSent <= 3 * #peers, "a peer sent " .. maxSent .. " messages")
    end,

    ["sync: order chat travels live (OMSG) and after login (HELLO xdig -> OPUSH)"] = function(harness)
        local bus = newBus()
        local a, b = peer(harness, bus, "A-R", 1), peer(harness, bus, "B-R", 2)
        local ord = a.orders:Create("A-R", 7, 1, "")
        a.sync:BroadcastOrder(ord); pump(harness, bus)
        harness.clock = harness.clock + 1
        a.sync:BroadcastOrderMessage(ord.id, a.orders:AddMessage(ord.id, "A-R", "need it by friday"))
        pump(harness, bus)
        harness.equal(b.orders:Get(ord.id).msgs[1].x, "need it by friday")
        -- C missed the message: its HELLO carries an extra digest without the chat, so it is pushed
        local c = peer(harness, bus, "C-R", 3)
        c.orders:Merge(a.addon.Orders.WithoutChat(ord))
        c.sync:Hello(false); pump(harness, bus); advance(harness, bus, 8)
        harness.equal(#(c.orders:Get(ord.id).msgs or {}), 1)
    end,

    ["sync: ORDER broadcasts leave the chat out; a forged chat author is dropped (RF2)"] = function(harness)
        local bus = newBus()
        local a, b = peer(harness, bus, "A-R", 1), peer(harness, bus, "B-R", 2)
        local ord = a.orders:Create("A-R", 7, 1, "")
        a.orders:AddMessage(ord.id, "A-R", "first")
        a.sync:BroadcastOrder(ord); pump(harness, bus)
        harness.equal(b.orders:Get(ord.id).msgs, nil)
        harness.truthy(a.orders:Get(ord.id).msgs, "the sender keeps its own chat")
        a.sync:BroadcastOrderMessage(ord.id, { b = "C-R", t = harness.clock, x = "I am C" }); pump(harness, bus)
        harness.equal(b.orders:Get(ord.id).msgs, nil)
    end,

    ["sync: a HELLO without xdig (2.8 peer) gets no OPUSH for chat (RF1)"] = function(harness)
        local bus = newBus()
        local a, b = peer(harness, bus, "A-R", 1), peer(harness, bus, "B-R", 2)
        local ord = a.orders:Create("A-R", 7, 1, "")
        a.sync:BroadcastOrder(ord); pump(harness, bus)
        a.orders:AddMessage(ord.id, "A-R", "hi")
        a.sync:OnMessage({ v = a.addon.PROTOCOL, t = "HELLO", rev = 0, odig = b.orders:Digest(100) }, "B-R")
        advance(harness, bus, 8)
        harness.equal(b.orders:Get(ord.id).msgs, nil)
        b.sync:Hello(false); pump(harness, bus); advance(harness, bus, 8)
        harness.equal(#b.orders:Get(ord.id).msgs, 1, "a 2.9 HELLO does get it")
    end,

    ["sync: order mails travel with ORDER and after login only to peers that send mdig"] = function(harness)
        local bus = newBus()
        local a, b = peer(harness, bus, "A-R", 1), peer(harness, bus, "B-R", 2)
        local ord = a.orders:Create("A-R", 7, 1, "")
        a.sync:BroadcastOrder(ord); pump(harness, bus)
        a.orders:RecordMail(ord.id, { m = "item", b = "C-R", r = "A-R", c = true, i = { 5000, 1 } })
        a.sync:OnMessage({ v = a.addon.PROTOCOL, t = "HELLO", rev = 0, odig = b.orders:Digest(100), xdig = b.orders:ExtraDigest(100) }, "B-R")
        advance(harness, bus, 8)
        harness.equal(b.orders:Get(ord.id).ml, nil, "a 2.9 HELLO (no mdig) gets no OPUSH for mails")
        b.sync:Hello(false); pump(harness, bus); advance(harness, bus, 8)
        harness.equal(#b.orders:Get(ord.id).ml, 1, "a 2.10 HELLO does")
        harness.equal(b.orders:Status(b.orders:Get(ord.id)), "mailed")
        a.orders:RecordMail(ord.id, { m = "mats", b = "A-R", r = "C-R", c = true })
        a.sync:BroadcastOrder(a.orders:Get(ord.id)); pump(harness, bus)
        harness.equal(#b.orders:Get(ord.id).ml, 2, "live with the ORDER broadcast")
    end,

    ["sync: OPUSH batches with full chats stay under the message size limit (RF4)"] = function(harness)
        local addon = harness.addon()
        local orders = addon.Orders.New(function() return harness.clock end, {})
        local list = {}
        for orderIndex = 1, 10 do
            harness.clock = harness.clock + 1
            local ord = orders:Create("Requester" .. orderIndex .. "-R", orderIndex, 1, string.rep("n", 80))
            for messageIndex = 1, 30 do
                harness.clock = harness.clock + 1
                orders:AddMessage(ord.id, "Author" .. messageIndex .. "-SomeRealm", string.rep(string.char(65 + messageIndex % 26), 160))
            end
            list[#list + 1] = ord
        end
        local batches = addon.Sync.PushBatches(list)
        harness.truthy(#batches > 1, "long chats split the push")
        local total = 0
        for _, batch in ipairs(batches) do
            total = total + #batch
            local wire = addon.Codec.Encode({ v = addon.PROTOCOL, t = "OPUSH", orders = batch })
            harness.truthy(#wire < addon.Codec.MAXIMUM_ENCODED_BYTES / 2, "batch of " .. #batch .. " encodes to " .. #wire)
        end
        harness.equal(total, 10)
    end,
}
