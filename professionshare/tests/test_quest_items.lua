-- Quest line items: the counts record of one member (built from scans, validated, merged by rev), the privacy switch
-- that is off by default, and the stored table of schema 11.
local BIG = 1700000000
local CONVERTER, OIL, LINEN = 16006, 13423, 2589   -- two items of the shipped lines, one that is in none

local function fresh(harness, me)
    local addon = harness.addon({ now = BIG })
    addon.Store.db.me = me or "Me-R"
    return addon
end

local function peer(harness, bus, name, seed, settings)
    local addon = fresh(harness, name)
    local orders = addon.Orders.New(function() return harness.clock end, addon.db.orders)
    local rngState = seed
    local p = { name = name, addon = addon, changes = {} }
    p.sync = addon.Sync.New({
        send = function(msg, dist, target) bus.queue[#bus.queue + 1] = { from = name, msg = msg, dist = dist, target = target } end,
        now = function() return harness.clock end,
        random = function() rngState = (rngState * 1103515245 + 12345) % 2147483648; return rngState / 2147483648 end,
        store = addon.Store, orders = orders, me = name,
        onChange = function(kind) p.changes[#p.changes + 1] = kind end,
        shares = function(kindName) return addon.Privacy.Shares(settings, kindName) end,
    })
    bus.peers[name] = p
    return p
end

local function pump(bus)
    local guard = 0
    while #bus.queue > 0 and guard < 2000 do
        guard = guard + 1
        local item = table.remove(bus.queue, 1)
        bus.sent[#bus.sent + 1] = item
        local wire = bus.peers[item.from].addon.Codec.Encode(item.msg)
        for name, p in pairs(bus.peers) do
            if item.dist == "GUILD" and name ~= item.from then p.sync:OnMessage(assert(p.addon.Codec.Decode(wire)), item.from) end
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

local function sent(bus, messageType, from)
    local found = {}
    for _, item in ipairs(bus.sent) do
        if item.msg.t == messageType and (from == nil or item.from == from) then found[#found + 1] = item.msg end
    end
    return found
end

local SHARING = { tracking = true, privacy = { share = true, qitems = true } }
local NOT_QITEMS = { tracking = true, privacy = { share = true } }

return {
    ["quest items: the shipped lines track the sample items and not linen"] = function(harness)
        local addon = fresh(harness)
        harness.truthy(addon.QuestLines.IsTracked(CONVERTER)); harness.truthy(addon.QuestLines.IsTracked(OIL))
        harness.equal(addon.QuestLines.IsTracked(LINEN), false)
    end,

    ["quest items: a scan builds my record, counts only tracked items, and bumps rev only on a change"] = function(harness)
        local addon = fresh(harness)
        local QuestItems = addon.QuestItems
        harness.equal(QuestItems.Update("Me-R", { bag = { [LINEN] = 20 } }, BIG), false, "nothing tracked: no record")
        harness.equal(QuestItems.Get("Me-R"), nil)
        harness.truthy(QuestItems.Update("Me-R", { bag = { [OIL] = 4, [LINEN] = 20 } }, BIG))
        local record = QuestItems.Get("Me-R")
        harness.equal(record.rev, BIG); harness.equal(record.items[OIL].bag, 4); harness.equal(record.items[LINEN], nil)
        harness.equal(QuestItems.Update("Me-R", { bag = { [OIL] = 4 } }, BIG + 10), false, "same counts: no new rev")
        harness.equal(QuestItems.Get("Me-R").rev, BIG)
        harness.truthy(QuestItems.Update("Me-R", { bank = { [CONVERTER] = 1, [OIL] = 6 } }, BIG + 20))
        record = QuestItems.Get("Me-R")
        harness.equal(record.items[OIL].bag, 4, "bags were not scanned: their counts stay")
        harness.equal(record.items[OIL].bank, 6); harness.equal(record.items[CONVERTER].bank, 1)
        harness.truthy(QuestItems.Update("Me-R", { bag = {} }, BIG + 20), "same second: rev still goes up")
        record = QuestItems.Get("Me-R")
        harness.equal(record.rev, BIG + 21); harness.equal(record.items[OIL].bag, nil); harness.equal(record.items[OIL].bank, 6)
        harness.truthy(QuestItems.Update("Me-R", { bank = {} }, BIG + 30))
        harness.equal(next(QuestItems.Get("Me-R").items), nil, "an emptied record is kept, so peers learn it is empty")
    end,

    ["quest items: a huge count from my own scan is capped, never sent as something peers reject"] = function(harness)
        local addon = fresh(harness)
        addon.QuestItems.Update("Me-R", { bag = { [OIL] = 10 ^ 9 } }, BIG)
        harness.equal(addon.QuestItems.Get("Me-R").items[OIL].bag, addon.QuestItems.MAXIMUM_COUNT)
        harness.truthy(addon.QuestItems.Sanitize(addon.QuestItems.Get("Me-R")))
    end,

    ["quest items: bad entries of a peer record are skipped and the rest is kept"] = function(harness)
        local addon = fresh(harness)
        local clean, skipped = addon.QuestItems.Sanitize({ name = "Peer-R", rev = BIG - 5, items = {
            [OIL] = { bag = 3, bank = 2, guildbank = 7 },          -- an unknown place
            [CONVERTER] = { bag = -1, bank = 1 },                  -- a negative count
            [LINEN] = { bag = 5 },                                 -- not in the shipped lines
            [99999999] = { bag = 1 },                              -- an item of a newer peer's lines
            [12810] = { bag = 10 ^ 12 },                           -- a count no bag holds
            [14344] = "x",                                         -- not a table of places
            [20520] = { bag = 2.5 },                               -- not an integer
            [-4] = { bag = 1 },                                    -- not an item id
        } })
        harness.truthy(clean, "the record is kept")
        harness.equal(clean.items[OIL].bag, 3); harness.equal(clean.items[OIL].bank, 2); harness.equal(clean.items[OIL].guildbank, nil)
        harness.equal(clean.items[CONVERTER].bag, nil); harness.equal(clean.items[CONVERTER].bank, 1)
        for _, itemID in ipairs({ LINEN, 99999999, 12810, 14344, 20520, -4 }) do
            harness.equal(clean.items[itemID], nil, tostring(itemID))
        end
        harness.equal(skipped, 8)
    end,

    ["quest items: a record without owner, revision or item map is rejected whole"] = function(harness)
        local QuestItems = fresh(harness).QuestItems
        local long = string.rep("x", 200) .. "-R"
        for _, junk in ipairs({
            "text", 5,
            { rev = 1, items = {} },
            { name = long, rev = 1, items = {} },
            { name = "Peer-R", rev = -1, items = {} },
            { name = "Peer-R", rev = BIG * 2, items = {} },   -- far in the future
            { name = "Peer-R", rev = 1, items = "x" },
            { name = "Peer-R", rev = 1 },
        }) do
            harness.equal(QuestItems.Sanitize(junk), nil, type(junk) == "table" and tostring(junk.name) or tostring(junk))
        end
    end,

    ["quest items: a flood of entries is read only up to the ceiling and never keeps more than the limit"] = function(harness)
        local QuestItems = fresh(harness).QuestItems
        local items = {}
        for itemID = 1, 5000 do items[itemID] = { bag = 1 } end
        items[OIL] = { bag = 2 }
        local clean = QuestItems.Sanitize({ name = "Peer-R", rev = 1, items = items })
        harness.truthy(clean)
        local kept = 0
        for _ in pairs(clean.items) do kept = kept + 1 end
        harness.truthy(kept <= QuestItems.MAXIMUM_ITEMS)
    end,

    ["quest items: the newer rev wins and holders are listed most first"] = function(harness)
        local addon = fresh(harness)
        local QuestItems = addon.QuestItems
        harness.truthy(QuestItems.Put({ name = "A-R", rev = 5, items = { [OIL] = { bag = 2 } } }))
        harness.equal(QuestItems.Put({ name = "A-R", rev = 5, items = { [OIL] = { bag = 9 } } }), false, "same rev")
        harness.equal(QuestItems.Put({ name = "A-R", rev = 4, items = {} }), false, "older rev")
        harness.truthy(QuestItems.Put({ name = "B-R", rev = 1, items = { [OIL] = { bag = 1, bank = 10 } } }))
        harness.truthy(QuestItems.Put({ name = "C-R", rev = 1, items = { [OIL] = { bank = 2 }, [CONVERTER] = { bag = 1 } } }))
        local holders = QuestItems.Holders(OIL)
        harness.equal(#holders, 3)
        harness.equal(holders[1].who, "B-R"); harness.equal(holders[1].total, 11); harness.equal(holders[1].bank, 10)
        harness.equal(holders[2].who, "A-R", "a tie goes by name"); harness.equal(holders[3].who, "C-R")
        harness.equal(#QuestItems.Holders(LINEN), 0)
        local records, items = QuestItems.Counts()
        harness.equal(records, 3); harness.equal(items, 4)
    end,

    ["quest items: privacy switch qitems is off by default, also while sharing"] = function(harness)
        local Privacy = fresh(harness).Privacy
        local settings = { tracking = true }
        harness.equal(Privacy.Get(settings, "qitems"), false)
        harness.equal(Privacy.Shares(settings, "qitems"), false)
        Privacy.Set(settings, "share", true)
        harness.equal(Privacy.Shares(settings, "qitems"), false, "sharing alone does not send my item counts")
        harness.equal(Privacy.Shares(settings, "access"), true, "the other switches stay on by default")
        harness.truthy(Privacy.Set(settings, "qitems", true))
        harness.equal(Privacy.Shares(settings, "qitems"), true)
        Privacy.Set(settings, "share", false)
        harness.equal(Privacy.Shares(settings, "qitems"), false, "the main switch still decides first")
    end,

    ["quest items: schema 11 adds the table to schema 10 data; persisted records are re-validated"] = function(harness)
        local addon = fresh(harness)
        harness.truthy(addon.Store.SCHEMA >= 11)
        local out, status = addon.Store.Init({ schema = 10, chars = {}, catalog = {}, orders = {}, me = "Me-R", ui = {},
            access = { ["A-R"] = { name = "A-R", rev = BIG - 5, keys = { [7146] = { bag = true } } } } })
        harness.equal(status, "migrated"); harness.equal(out.schema, addon.Store.SCHEMA)
        harness.equal(type(out.qitems), "table"); harness.truthy(out.access["A-R"], "schema 10 data is kept")
        local other = fresh(harness)
        local loaded = other.Store.Init({ schema = 11, qitems = {
            ["A-R"] = { name = "A-R", rev = BIG - 5, items = { [OIL] = { bag = 3 }, [LINEN] = { bag = 1 } } },
            ["B-R"] = { name = "C-R", rev = BIG - 5, items = {} },
            ["D-R"] = { name = "D-R", rev = BIG - 5, items = "x" },
        } })
        harness.equal(loaded.qitems["A-R"].items[OIL].bag, 3); harness.equal(loaded.qitems["A-R"].items[LINEN], nil)
        harness.equal(loaded.qitems["B-R"], nil, "key and name differ"); harness.equal(loaded.qitems["D-R"], nil)
    end,

    ["quest items: roster prune, peer reset and clean include the records"] = function(harness)
        local addon = fresh(harness)
        local QuestItems = addon.QuestItems
        QuestItems.Put({ name = "Me-R", rev = 1, items = { [OIL] = { bag = 1 } } })
        QuestItems.Put({ name = "Gone-R", rev = 1, items = {} })
        addon.Store.Prune({ ["Me-R"] = true }, "Me-R")
        harness.equal(QuestItems.Get("Gone-R"), nil); harness.truthy(QuestItems.Get("Me-R"))
        QuestItems.Put({ name = "Peer-R", rev = 1, items = {} })
        addon.Store.ResetPeerData("Me-R")
        harness.equal(QuestItems.Get("Peer-R"), nil); harness.truthy(QuestItems.Get("Me-R"))
        addon.Store.Clean()
        harness.equal(QuestItems.Get("Me-R"), nil)
    end,

    ["quest items sync: protocol 3.4; a changed record reaches a peer once, afterwards only qrev travels"] = function(harness)
        harness.clock = BIG
        local bus = newBus()
        local alice = peer(harness, bus, "Alice-R", 7, SHARING)
        local bob = peer(harness, bus, "Bob-R", 11, SHARING)
        harness.equal(alice.addon.PROTOCOL_MAJOR, 3); harness.truthy(alice.addon.PROTOCOL_MINOR >= 4)
        alice.addon.QuestItems.Update("Alice-R", { bag = { [OIL] = 7 } }, harness.clock)
        alice.sync:Hello(false); bob.sync:Hello(false)
        advance(harness, bus, 40)
        local got = bob.addon.QuestItems.Get("Alice-R")
        harness.truthy(got, "bob holds alice's record"); harness.equal(got.items[OIL].bag, 7)
        harness.equal(#sent(bus, "QITEMS"), 1)
        local changed = false
        for _, kind in ipairs(bob.changes) do if kind == "qitems" then changed = true end end
        harness.truthy(changed, "the receiver is told the qitems data changed")
        alice.sync:Hello(false); bob.sync:Hello(false)
        advance(harness, bus, 40)
        harness.equal(#sent(bus, "QITEMS"), 1, "an unchanged revision is not pulled again")
        alice.addon.QuestItems.Update("Alice-R", { bag = { [OIL] = 9 } }, harness.clock)
        alice.sync:Hello(false)
        advance(harness, bus, 40)
        harness.equal(bob.addon.QuestItems.Get("Alice-R").items[OIL].bag, 9)
    end,

    ["quest items sync: with the switch off no qrev goes out and WANTQ stays unanswered; peers are still read"] = function(harness)
        harness.clock = BIG
        local bus = newBus()
        local alice = peer(harness, bus, "Alice-R", 7, NOT_QITEMS)
        local bob = peer(harness, bus, "Bob-R", 11, SHARING)
        alice.addon.QuestItems.Update("Alice-R", { bag = { [OIL] = 7 } }, harness.clock)
        bob.addon.QuestItems.Update("Bob-R", { bank = { [CONVERTER] = 1 } }, harness.clock)
        alice.sync:Hello(false); bob.sync:Hello(false)
        advance(harness, bus, 40)
        for _, hello in ipairs(sent(bus, "HELLO", "Alice-R")) do harness.equal(hello.qrev, nil, "no qrev while held back") end
        harness.truthy(#sent(bus, "HELLO", "Alice-R") > 0)
        harness.equal(bob.addon.QuestItems.Get("Alice-R"), nil, "alice's counts did not go out")
        harness.equal(#sent(bus, "QITEMS", "Alice-R"), 0)
        harness.equal(alice.addon.QuestItems.Get("Bob-R").items[CONVERTER].bank, 1, "alice still reads bob's counts")
        alice.sync:OnMessage({ v = 3, t = "WANTQ", names = { "Alice-R" } }, "Bob-R")
        advance(harness, bus, 10)
        harness.equal(#sent(bus, "QITEMS", "Alice-R"), 0, "a direct ask is not answered either")
    end,

    ["quest items sync: an older peer's HELLO without qrev and a bad qrev are tolerated"] = function(harness)
        harness.clock = BIG
        local bus = newBus()
        local bob = peer(harness, bus, "Bob-R", 11, SHARING)
        bob.addon.Store.PutCharacter({ name = "Old-R", rev = 5, level = 60, professions = {} })
        harness.equal(bob.sync:OnMessage({ v = 3, t = "HELLO", rev = 5, odig = "" }, "Old-R"), "ok", "a 3.3 HELLO")
        harness.equal(bob.sync:OnMessage({ v = 3, t = "HELLO", rev = 5, odig = "", qrev = "x" }, "Old-R"), "ok",
            "a bad qrev is ignored, the rest of the HELLO is read")
        advance(harness, bus, 20)
        harness.equal(#sent(bus, "WANTQ"), 0, "nothing to pull from a peer that announces no record")
    end,

    ["quest items sync: a QITEMS record in another member's name is not stored"] = function(harness)
        harness.clock = BIG
        local bus = newBus()
        local bob = peer(harness, bus, "Bob-R", 11, SHARING)
        bob.sync:OnMessage({ v = 3, t = "QITEMS", qitems = { name = "Victim-R", rev = BIG, items = { [OIL] = { bag = 99 } } } }, "Mallory-R")
        harness.equal(bob.addon.QuestItems.Get("Victim-R"), nil)
        harness.equal(bob.addon.QuestItems.Get("Mallory-R"), nil)
    end,
}
