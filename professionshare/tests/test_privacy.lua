-- Opt-in sharing and the privacy switches: nothing of mine goes out before the player chose to share
local THORIUM = 59

local function peer(harness, bus, name, seed, settings)
    local addon = harness.addon()
    addon.Store.db.me = name
    local orders = addon.Orders.New(function() return harness.clock end, addon.db.orders)
    local rngState = seed
    local p = { name = name, addon = addon, orders = orders, settings = settings }
    p.sync = addon.Sync.New({
        send = function(msg, dist, target) bus.queue[#bus.queue + 1] = { from = name, msg = msg, dist = dist, target = target } end,
        now = function() return harness.clock end,
        random = function() rngState = (rngState * 1103515245 + 12345) % 2147483648; return rngState / 2147483648 end,
        store = addon.Store, orders = orders, me = name,
        onChange = function() end,
        shares = settings and function(kindName) return addon.Privacy.Shares(settings, kindName) end or nil,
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

local function newBus() return { peers = {}, queue = {}, sent = {} } end

local function sentBy(bus, name, messageType)
    local found = {}
    for _, item in ipairs(bus.sent) do
        if item.from == name and item.msg.t == messageType then found[#found + 1] = item.msg end
    end
    return found
end

return {
    ["privacy: nothing is shared before the choice; the switches only count while sharing"] = function(harness)
        local Privacy = harness.addon().Privacy
        local settings = {}
        harness.equal(Privacy.Asked(settings), false)
        harness.equal(Privacy.Sharing(settings), false, "opt-in: no choice = not sharing")
        for _, kindName in ipairs({ "char", "offers", "rep", "access", "cds", "found", "diagnostics" }) do
            harness.equal(Privacy.Shares(settings, kindName), false, kindName .. " held back before the choice")
        end
        harness.equal(Privacy.Shares(settings, "feedback"), true, "messages to the developer go out on request")
        Privacy.Set(settings, "share", false)
        harness.equal(Privacy.Asked(settings), true, "only read is an answer too")
        harness.equal(Privacy.Shares(settings, "char"), false)
        Privacy.Set(settings, "share", true)
        for _, kindName in ipairs({ "char", "offers", "rep", "access", "cds", "found", "diagnostics" }) do
            harness.equal(Privacy.Shares(settings, kindName), true, kindName .. " shared by default once sharing")
        end
        Privacy.Set(settings, "rep", false)
        harness.equal(Privacy.Shares(settings, "rep"), false)
        harness.equal(Privacy.Shares(settings, "char"), true, "the other kinds stay shared")
        Privacy.Set(settings, "share", false)
        Privacy.Set(settings, "share", true)
        harness.equal(Privacy.Get(settings, "rep"), false, "a switch survives turning sharing off and on")
        harness.equal(Privacy.Set(settings, "unknown", true), false, "unknown switches are refused")
        harness.equal(Privacy.Set(settings, "rep", "yes"), false, "only booleans")
        settings.privacy.cds = "garbage"
        harness.equal(Privacy.Get(settings, "cds"), true, "a broken stored value falls back to the default")
        harness.equal(Privacy.Sharing(nil), false)
    end,

    ["privacy: a member who only reads announces nothing and answers no pull, but still reads"] = function(harness)
        local bus = newBus()
        local a = peer(harness, bus, "A-R", 1, { privacy = { share = false } })
        local b = peer(harness, bus, "B-R", 2, { privacy = { share = true } })
        a.addon.Store.PutCharacter(harness.character("A-R", 50, { 1 }))
        a.addon.Store.PutCatalog({ [1] = { name = "R1", reagents = { { itemID = 9, count = 1 } } } })
        a.addon.Reputation.Update("A-R", { [THORIUM] = { s = 5, v = 1, m = 6000 } }, harness.clock)
        b.addon.Store.PutCharacter(harness.character("B-R", 60, { 2 }))
        a.sync:Hello(false); b.sync:Hello(false)
        pump(bus); advance(harness, bus, 20)
        local hello = sentBy(bus, "A-R", "HELLO")[1]
        harness.equal(hello.rev, 0, "my record is not announced")
        harness.equal(hello.rrev, nil, "nor my reputation")
        harness.equal(b.addon.Store.GetCharacter("A-R"), nil, "the guild never gets my record")
        harness.equal(b.addon.Reputation.Get("A-R"), nil)
        harness.equal(a.addon.Store.GetCharacter("B-R").rev, 60, "but I read what the guild shares")
        -- a direct pull of my record stays unanswered
        a.sync:OnMessage({ v = a.addon.PROTOCOL, t = "WANT", names = { "A-R" } }, "B-R")
        advance(harness, bus, 10)
        harness.equal(#sentBy(bus, "A-R", "SNAP"), 0, "no SNAP from a member who only reads")
        -- a catalog request is not answered either: it would tell which recipes I know
        a.sync:OnMessage({ v = a.addon.PROTOCOL, t = "WANTCAT", ids = { 1 } }, "B-R")
        advance(harness, bus, 10)
        harness.equal(#sentBy(bus, "A-R", "CATALOG"), 0, "no CATALOG answer")
    end,

    ["privacy: sharing turned on later is pulled; turned off again, the guild keeps what it has"] = function(harness)
        local bus = newBus()
        local settings = { privacy = { share = false } }
        local a = peer(harness, bus, "A-R", 3, settings)
        local b = peer(harness, bus, "B-R", 4, { privacy = { share = true } })
        a.addon.Store.PutCharacter(harness.character("A-R", 50, { 1 }))
        a.sync:Hello(false); pump(bus); advance(harness, bus, 15)
        harness.equal(b.addon.Store.GetCharacter("A-R"), nil)
        a.addon.Privacy.Set(settings, "share", true)
        a.sync:Hello(false); pump(bus); advance(harness, bus, 15)
        harness.equal(b.addon.Store.GetCharacter("A-R").rev, 50, "pulled once I share")
        a.addon.Privacy.Set(settings, "share", false)
        a.sync:Hello(false); pump(bus); advance(harness, bus, 15)
        harness.equal(b.addon.Store.GetCharacter("A-R").rev, 50, "shared data cannot be taken back")
    end,

    ["privacy: one kind held back while the rest is shared"] = function(harness)
        local bus = newBus()
        local a = peer(harness, bus, "A-R", 5, { privacy = { share = true, rep = false } })
        local b = peer(harness, bus, "B-R", 6, { privacy = { share = true } })
        a.addon.Store.PutCharacter(harness.character("A-R", 50, { 1 }))
        a.addon.Reputation.Update("A-R", { [THORIUM] = { s = 5, v = 1, m = 6000 } }, harness.clock)
        a.sync:Hello(false); pump(bus); advance(harness, bus, 15)
        harness.equal(b.addon.Store.GetCharacter("A-R").rev, 50, "the record is shared")
        harness.equal(sentBy(bus, "A-R", "HELLO")[1].rrev, nil, "the reputation is not announced")
        harness.equal(b.addon.Reputation.Get("A-R"), nil, "nor sent")
    end,

    ["privacy: no shares function (older callers, tests) shares everything"] = function(harness)
        local bus = newBus()
        local a = peer(harness, bus, "A-R", 7, nil)
        a.addon.Store.PutCharacter(harness.character("A-R", 50, { 1 }))
        a.sync:Hello(false); pump(bus)
        harness.equal(sentBy(bus, "A-R", "HELLO")[1].rev, 50)
    end,
    ["privacy: Orders.Involves finds every part a member takes in an order"] = function(harness)
        local Orders = harness.addon().Orders
        harness.equal(Orders.Involves({ requester = "A-R" }, "A-R"), true, "requester")
        harness.equal(Orders.Involves({ requester = "B-R", claims = { ["A-R"] = { state = "withdrawn" } } }, "A-R"), true, "a claim, even withdrawn")
        harness.equal(Orders.Involves({ requester = "B-R", closedBy = "A-R" }, "A-R"), true, "closer")
        harness.equal(Orders.Involves({ requester = "B-R", msgs = { { b = "A-R", t = 1, x = "hi" } } }, "A-R"), true, "chat author")
        harness.equal(Orders.Involves({ requester = "B-R", ml = { { b = "A-R", r = "B-R" } } }, "A-R"), true, "mail sender")
        harness.equal(Orders.Involves({ requester = "B-R", rcv = { { b = "C-R", r = "A-R" } } }, "A-R"), false, "only the receiver of a pickup")
        harness.equal(Orders.Involves({ requester = "B-R", claims = { ["C-R"] = {} } }, "A-R"), false)
        harness.equal(Orders.Involves(nil, "A-R"), false)
        harness.equal(Orders.Involves({ requester = "A-R" }, nil), false)
    end,

    ["privacy: the last check holds back every message of mine, scheduled ones included"] = function(harness)
        local addon = harness.addon()
        local settings = { privacy = { share = false } }
        local environment = { me = "A-R", shares = function(kindName) return addon.Privacy.Shares(settings, kindName) end }
        local filter = addon.Sync.PrivacyFilter
        for _, messageType in ipairs({ "SNAP", "CATALOG", "OFFERS", "ACCESS", "REP", "CDS", "FOUND", "ORDER", "OMSG", "DROP", "DROPA" }) do
            harness.equal(filter(environment, { t = messageType }), nil, messageType .. " held back while only reading")
        end
        for _, messageType in ipairs({ "HELLO", "WANT", "WANTO", "WANTCAT", "FEEDBACK" }) do
            harness.truthy(filter(environment, { t = messageType }), messageType .. " still goes out")
        end
        local mine, theirs = { id = "1", requester = "A-R" }, { id = "2", requester = "B-R" }
        local push = { t = "OPUSH", orders = { mine, theirs } }
        local filtered = filter(environment, push)
        harness.equal(#filtered.orders, 1, "only the others' order is relayed"); harness.equal(filtered.orders[1].id, "2")
        harness.equal(#push.orders, 2, "the scheduled message itself is not changed")
        harness.equal(filter(environment, { t = "OPUSH", orders = { mine } }), nil, "nothing left -> not sent")
        settings.privacy.share = true; settings.privacy.rep = false
        harness.equal(filter(environment, { t = "REP" }), nil, "a kind switched off")
        harness.truthy(filter(environment, { t = "SNAP" }))
        harness.equal(#filter(environment, push).orders, 2, "sharing: my orders go out")
        harness.equal(filter({ me = "A-R" }, { t = "SNAP" }).t, "SNAP", "no shares function: unchanged")
    end,

    ["privacy: a member who only reads relays the others' orders but not their own"] = function(harness)
        local bus = newBus()
        local a = peer(harness, bus, "A-R", 8, { privacy = { share = false } })
        local mine = a.orders:Create("A-R", 7, 1, "")
        local theirs = a.orders:Create("B-R", 8, 1, "")
        local c = peer(harness, bus, "C-R", 9, { privacy = { share = true } })
        c.sync:Hello(false); pump(bus); advance(harness, bus, 15)
        harness.truthy(c.orders:Get(theirs.id), "the other member's order reaches the newcomer")
        harness.equal(c.orders:Get(mine.id), nil, "my own order is not pushed")
    end,

    ["privacy: answers scheduled while sharing are held back when sharing stops before they go out"] = function(harness)
        local bus = newBus()
        local settings = { privacy = { share = true } }
        local a = peer(harness, bus, "A-R", 10, settings)
        peer(harness, bus, "B-R", 11, { privacy = { share = true } })
        a.addon.Store.PutCharacter(harness.character("A-R", 50, { 1 }))
        a.sync:OnMessage({ v = a.addon.PROTOCOL, t = "WANT", names = { "A-R" } }, "B-R")
        a.addon.Privacy.Set(settings, "share", false)
        advance(harness, bus, 10)
        harness.equal(#sentBy(bus, "A-R", "SNAP"), 0, "the waiting SNAP did not leave")
    end,
}
