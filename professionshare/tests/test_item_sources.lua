-- Observed drops: the loot record of one member (place keys, quality filter, caps and pruning, validation, merge by
-- rev), the privacy switch that is on by default, the stored table of schema 12, the lootp sync kind and the views
-- (Drops table rows, tooltip line).
local BIG = 1700000000
local SWORD, RING, CLOAK = 13361, 13965, 18420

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

local SHARING = { tracking = true, privacy = { share = true } }
local NOT_LOOTP = { tracking = true, privacy = { share = true, lootp = false } }

local function itemName(itemID) return ({ [SWORD] = "Sword", [RING] = "Ring", [CLOAK] = "Cloak" })[itemID] end
local LOOKUPS = {
    instanceName = function(id) return ({ [289] = "Scholomance", [329] = "Stratholme" })[id] end,
    mapName = function(id) return ({ [1448] = "Felwood" })[id] end,
    npcName = function(id) return ({ [10508] = "Ras Frostwhisper" })[id] end,
}

return {
    ["item sources: place keys from instance, map cell, creature, and nothing"] = function(harness)
        local ItemSources = fresh(harness).ItemSources
        harness.equal(ItemSources.PlaceKey({ instanceID = 289, mapID = 1448, x = 40, y = 50 }), "i289", "inside: the instance wins")
        harness.equal(ItemSources.PlaceKey({ instanceID = 289, npcID = 10508 }), "i289:c10508")
        harness.equal(ItemSources.PlaceKey({ mapID = 1448, x = 45.4, y = 61.6 }), "m1448:45:62", "rounded to a whole percent")
        harness.equal(ItemSources.PlaceKey({ mapID = 1448, x = 150, y = -3 }), "m1448:100:0", "clamped")
        harness.equal(ItemSources.PlaceKey({ mapID = 1448 }), "u", "a map without a position is no cell")
        harness.equal(ItemSources.PlaceKey({ mapID = 1448, x = 0 / 0, y = 1 }), "u", "NaN is no position")
        harness.equal(ItemSources.PlaceKey(nil), "u"); harness.equal(ItemSources.PlaceKey({}), "u")
        harness.equal(ItemSources.PlaceKey({ npcID = 5 }), "u", "a creature without a place is not kept")
        local parsed = ItemSources.ParsePlace("m1448:45:62:c10508")
        harness.equal(parsed.kind, "m"); harness.equal(parsed.mapID, 1448); harness.equal(parsed.x, 45); harness.equal(parsed.y, 62)
        harness.equal(parsed.npcID, 10508); harness.equal(parsed.area, "m1448:45:62")
        harness.equal(ItemSources.ParsePlace("i289").instanceID, 289)
        harness.equal(ItemSources.ParsePlace("u").kind, "u")
        for _, bad in ipairs({ "m1448:45:101", "i0", "i289:c0", "x12", "m1:2", "", "i289:c", 12, ("i" .. ("9"):rep(50)) }) do
            harness.equal(ItemSources.ParsePlace(bad), nil, tostring(bad))
        end
    end,

    ["item sources: quality from a link colour"] = function(harness)
        local ItemSources = fresh(harness).ItemSources
        harness.equal(ItemSources.QualityFromLink("|cff0070dd|Hitem:13361::::::::60:::::|h[Sword]|h|r"), 3)
        harness.equal(ItemSources.QualityFromLink("|cffa335ee|Hitem:1|h[x]|h|r"), 4)
        harness.equal(ItemSources.QualityFromLink("|cff1eff00|Hitem:1|h[x]|h|r"), nil, "green is below rare")
        harness.equal(ItemSources.QualityFromLink(nil), nil)
    end,

    ["item sources: my loot is counted per place, below rare is ignored, rev goes up"] = function(harness)
        local addon = fresh(harness)
        local ItemSources = addon.ItemSources
        harness.equal(ItemSources.Record("Me-R", SWORD, 2, { instanceID = 289 }, BIG), nil, "green: ignored")
        harness.equal(ItemSources.Record("Me-R", SWORD, nil, { instanceID = 289 }, BIG), nil, "unknown quality: ignored")
        harness.equal(ItemSources.Get("Me-R"), nil)
        harness.equal(ItemSources.Record("Me-R", SWORD, 3, { instanceID = 289 }, BIG), "i289")
        harness.equal(ItemSources.Record("Me-R", SWORD, 3, { instanceID = 289 }, BIG), "i289")
        harness.equal(ItemSources.Record("Me-R", SWORD, 4, { mapID = 1448, x = 40, y = 50 }, BIG + 5), "m1448:40:50")
        local record = ItemSources.Get("Me-R")
        harness.equal(record.items[SWORD]["i289"].n, 2); harness.equal(record.items[SWORD]["m1448:40:50"].t, BIG + 5)
        harness.equal(record.rev, BIG + 5)
        ItemSources.Record("Me-R", RING, 3, nil, BIG + 5)
        harness.equal(ItemSources.Get("Me-R").rev, BIG + 6, "same second: rev still goes up")
        harness.equal(ItemSources.Get("Me-R").items[RING].u.n, 1, "the place hidden: kept as unknown")
        harness.equal(ItemSources.Record("Me-R", 0, 3, nil, BIG), nil); harness.equal(ItemSources.Record(nil, SWORD, 3, nil, BIG), nil)
    end,

    ["item sources: loot window slots give a loot line its creature once; greens and old slots are dropped"] = function(harness)
        local ItemSources = fresh(harness).ItemSources
        local opened = {}
        local place = { instanceID = 289 }
        ItemSources.NoteSlots(opened, { { itemID = SWORD, quality = 3, npcID = 10508 }, { itemID = SWORD, quality = 3, npcID = 10509 },
            { itemID = 2589, quality = 1 }, { itemID = RING, quality = nil }, { itemID = CLOAK, quality = 4, container = true }, "junk" },
            place, 100)
        harness.equal(#opened, 4, "the green slot and junk are not noted; unknown quality is")
        local first = ItemSources.TakeSlot(opened, SWORD, 101)
        harness.equal(first.npcID, 10508); harness.equal(first.place.instanceID, 289)
        harness.equal(ItemSources.TakeSlot(opened, SWORD, 101).npcID, 10509, "a second loot line takes the second slot")
        harness.equal(ItemSources.TakeSlot(opened, SWORD, 101), nil, "no third slot: one loot line counts once")
        harness.truthy(ItemSources.TakeSlot(opened, CLOAK, 102).container)
        harness.equal(ItemSources.TakeSlot(opened, RING, 100 + ItemSources.SLOT_SECONDS + 1), nil, "too old")
        ItemSources.NoteSlots(opened, {}, nil, 100 + ItemSources.SLOT_SECONDS + 1)
        harness.equal(#opened, 0, "old slots are dropped")
    end,

    ["item sources: caps cut the oldest places and the items looted longest ago"] = function(harness)
        local addon = fresh(harness)
        local ItemSources = addon.ItemSources
        for index = 1, ItemSources.MAXIMUM_PLACES + 3 do
            ItemSources.Record("Me-R", SWORD, 3, { mapID = 1448, x = index, y = 1 }, BIG + index)
        end
        local places = ItemSources.Get("Me-R").items[SWORD]
        harness.equal(addon.Utility.Count(places), ItemSources.MAXIMUM_PLACES)
        harness.equal(places["m1448:1:1"], nil, "the oldest place went"); harness.truthy(places["m1448:11:1"])
        local saved = ItemSources.MAXIMUM_ITEMS
        ItemSources.MAXIMUM_ITEMS = 3
        ItemSources.Record("Me-R", RING, 3, nil, BIG + 100)
        ItemSources.Record("Me-R", CLOAK, 3, nil, BIG + 101)
        ItemSources.Record("Me-R", 1, 3, nil, BIG + 102)
        ItemSources.MAXIMUM_ITEMS = saved
        local items = ItemSources.Get("Me-R").items
        harness.equal(items[SWORD], nil, "the item looted longest ago went"); harness.truthy(items[1] and items[RING] and items[CLOAK])
        for _ = 1, ItemSources.MAXIMUM_COUNT + 5 do ItemSources.Record("Me-R", RING, 3, nil, BIG + 200) end
        harness.equal(ItemSources.Get("Me-R").items[RING].u.n, ItemSources.MAXIMUM_COUNT, "the count is capped")
    end,

    ["item sources: a garbage or huge record is cleaned and capped, nothing raw survives"] = function(harness)
        local addon = fresh(harness)
        local ItemSources = addon.ItemSources
        harness.equal(ItemSources.Sanitize(nil), nil); harness.equal(ItemSources.Sanitize({ name = "A-R", rev = "x", items = {} }), nil)
        harness.equal(ItemSources.Sanitize({ name = "A-R", rev = 1, items = "x" }), nil)
        harness.equal(ItemSources.Sanitize({ name = {}, rev = 1, items = {} }), nil)
        local items = {
            [SWORD] = { i289 = { n = 2, t = BIG }, ["i289:c10508"] = { n = "lots", t = BIG }, ["zz9"] = { n = 1, t = BIG },
                ["<script>"] = { n = 1, t = BIG }, u = { n = 1, t = BIG, name = "Evil" } },
            [RING] = { i289 = { n = 1e9, t = BIG } },
            [-4] = { i289 = { n = 1, t = BIG } },
            hello = { i289 = { n = 1, t = BIG } },
            [CLOAK] = "x",
        }
        for index = 1, 300 do items[100000 + index] = { i1 = { n = 1, t = BIG - index } } end
        local clean, skipped = ItemSources.Sanitize({ name = "A-R", rev = BIG, items = items, extra = "dropped" })
        harness.truthy(clean); harness.equal(clean.extra, nil)
        harness.equal(clean.items[SWORD].i289.n, 2)
        harness.equal(clean.items[SWORD]["i289:c10508"], nil, "a string count is skipped")
        harness.equal(clean.items[SWORD]["<script>"], nil); harness.equal(clean.items[SWORD].zz9, nil)
        harness.equal(clean.items[SWORD].u.name, nil, "unknown fields are dropped")
        harness.equal(clean.items[RING], nil, "a count over the cap is skipped and the item left empty")
        harness.equal(clean.items[-4], nil); harness.equal(clean.items.hello, nil); harness.equal(clean.items[CLOAK], nil)
        harness.equal(addon.Utility.Count(clean.items), ItemSources.MAXIMUM_ITEMS)
        harness.truthy(skipped > 50)
    end,

    ["item sources: privacy switch lootp is on by default, off with the main switch"] = function(harness)
        local Privacy = fresh(harness).Privacy
        local settings = { tracking = true }
        harness.equal(Privacy.Get(settings, "lootp"), true)
        harness.equal(Privacy.Shares(settings, "lootp"), false, "nothing goes out before the sharing question")
        Privacy.Set(settings, "share", true)
        harness.equal(Privacy.Shares(settings, "lootp"), true)
        harness.truthy(Privacy.Set(settings, "lootp", false))
        harness.equal(Privacy.Shares(settings, "lootp"), false)
    end,

    ["item sources: schema 12 adds the tables to schema 11 data; persisted records are re-validated"] = function(harness)
        local addon = fresh(harness)
        harness.truthy(addon.Store.SCHEMA >= 12)
        local out, status = addon.Store.Init({ schema = 11, chars = {}, catalog = {}, orders = {}, me = "Me-R", ui = {},
            qitems = { ["A-R"] = { name = "A-R", rev = BIG - 5, items = { [16006] = { bag = 1 } } } } })
        harness.equal(status, "migrated"); harness.equal(out.schema, addon.Store.SCHEMA)
        harness.equal(type(out.lootp), "table"); harness.equal(type(out.lootNames), "table")
        harness.truthy(out.qitems["A-R"], "schema 11 data is kept")
        local other = fresh(harness)
        local loaded = other.Store.Init({ schema = 12, lootNames = { [289] = "Scholomance", [0] = "x", [5] = 7 }, lootp = {
            ["A-R"] = { name = "A-R", rev = BIG - 5, items = { [SWORD] = { i289 = { n = 2, t = BIG - 9 } } } },
            ["B-R"] = { name = "C-R", rev = BIG - 5, items = {} },
            ["D-R"] = { name = "D-R", rev = BIG - 5, items = "x" },
        } })
        harness.equal(loaded.lootp["A-R"].items[SWORD].i289.n, 2)
        harness.equal(loaded.lootp["B-R"], nil, "key and name differ"); harness.equal(loaded.lootp["D-R"], nil)
        harness.equal(loaded.lootNames[289], "Scholomance"); harness.equal(loaded.lootNames[0], nil); harness.equal(loaded.lootNames[5], nil)
    end,

    ["item sources: roster prune, peer reset and clean include the records"] = function(harness)
        local addon = fresh(harness)
        local ItemSources = addon.ItemSources
        ItemSources.Record("Me-R", SWORD, 3, nil, BIG)
        ItemSources.Put({ name = "Gone-R", rev = 1, items = {} })
        addon.Store.Prune({ ["Me-R"] = true }, "Me-R")
        harness.equal(ItemSources.Get("Gone-R"), nil); harness.truthy(ItemSources.Get("Me-R"))
        ItemSources.Put({ name = "Peer-R", rev = 1, items = {} })
        addon.Store.ResetPeerData("Me-R")
        harness.equal(ItemSources.Get("Peer-R"), nil); harness.truthy(ItemSources.Get("Me-R"))
        addon.Store.Clean()
        harness.equal(ItemSources.Get("Me-R"), nil)
    end,

    ["item sources: Drops rows join the guild's records, top place first, search and empty state"] = function(harness)
        local addon = fresh(harness)
        local ItemSources = addon.ItemSources
        harness.equal(#ItemSources.DropRows({}, itemName, LOOKUPS), 0, "nothing looted: no rows")
        ItemSources.Record("Me-R", SWORD, 3, { instanceID = 289, npcID = 10508 }, BIG)
        ItemSources.Put({ name = "Ann-R", rev = 5, items = {
            [SWORD] = { ["i289:c10508"] = { n = 2, t = BIG + 3 }, ["m1448:40:50"] = { n = 1, t = BIG + 4 }, u = { n = 9, t = BIG } },
            [RING] = { i329 = { n = 1, t = BIG + 1 } } } })
        local rows = ItemSources.DropRows({ me = "Me-R" }, itemName, LOOKUPS)
        harness.equal(#rows, 2); harness.equal(rows[1].name, "Ring"); harness.equal(rows[2].name, "Sword")
        local sword = rows[2]
        harness.equal(sword.seen, 13); harness.equal(sword.looterCount, 2); harness.equal(sword.looters[1], "Ann-R")
        harness.equal(sword.placeCount, 3); harness.truthy(sword.mine); harness.equal(rows[1].mine, false)
        harness.equal(sword.places[1].key, "i289", "the top place by count; the unknown place goes last")
        harness.equal(sword.places[1].count, 3); harness.equal(sword.places[3].key, "u")
        harness.equal(sword.place, "Scholomance (Ras Frostwhisper) +2 more")
        harness.equal(sword.last, BIG + 4)
        harness.equal(#ItemSources.DropRows({ text = "felwood" }, itemName, LOOKUPS), 1, "a place matches")
        harness.equal(#ItemSources.DropRows({ text = "Ann" }, itemName, LOOKUPS), 2, "a looter matches")
        harness.equal(#ItemSources.DropRows({ text = "nothing here" }, itemName, LOOKUPS), 0)
    end,

    ["item sources: names fall back to ids, the local instance name and unknown place"] = function(harness)
        local addon = fresh(harness)
        local ItemSources = addon.ItemSources
        harness.equal(ItemSources.PlaceText(ItemSources.ParsePlace("i999:c42")), "Instance #999 (npc #42)")
        ItemSources.NoteInstanceName(999, "Dire Maul")
        harness.equal(ItemSources.PlaceText(ItemSources.ParsePlace("i999")), "Dire Maul")
        harness.equal(ItemSources.PlaceText(ItemSources.ParsePlace("m7:1:2")), "Map #7 1, 2")
        harness.equal(ItemSources.PlaceText(ItemSources.ParsePlace("u")), "unknown place")
        local rows = ItemSources.DropRows({}, function() return nil end)
        harness.equal(#rows, 0)
        ItemSources.Record("Me-R", 777, 3, nil, BIG)
        harness.equal(ItemSources.DropRows({}, function() return nil end)[1].name, "Item #777")
    end,

    ["item sources: tooltip line only for looted items"] = function(harness)
        local addon = fresh(harness)
        local ItemSources = addon.ItemSources
        harness.equal(ItemSources.TooltipLine(SWORD, LOOKUPS), nil, "no source known: no line")
        harness.equal(ItemSources.TooltipLine("x", LOOKUPS), nil)
        ItemSources.Record("Me-R", SWORD, 3, { instanceID = 289 }, BIG)
        harness.equal(ItemSources.TooltipLine(SWORD, LOOKUPS), "Drops in: Scholomance")
        ItemSources.Record("Me-R", SWORD, 3, { instanceID = 329 }, BIG)
        ItemSources.Record("Me-R", SWORD, 3, { instanceID = 329 }, BIG)
        harness.equal(ItemSources.TooltipLine(SWORD, LOOKUPS), "Drops in: Stratholme +1 more")
    end,

    ["item sources merge: Classic drops matched with guild loot by creature or zone, badges, unmatched places flagged"] = function(harness)
        local addon = fresh(harness)
        local ItemSources = addon.ItemSources
        addon.ItemSourceDataset = { version = 1, recipes = {}, items = {
            [SWORD] = { d = { { 10508, 2057, 12.5 }, { 10499, 2057, 3 }, { 9999, 1583, 0 } } } } }
        local lookups = {
            areaName = function(zoneID) return ({ [2057] = "Scholomance", [1583] = "Blackrock Spire" })[zoneID] end,
            instanceName = LOOKUPS.instanceName, npcName = LOOKUPS.npcName, mapName = LOOKUPS.mapName,
        }
        ItemSources.Record("Me-R", SWORD, 3, { instanceID = 289, npcID = 10508 }, BIG)
        ItemSources.Record("Me-R", SWORD, 3, { instanceID = 289, npcID = 10508 }, BIG)
        ItemSources.Record("Me-R", SWORD, 3, { mapID = 1448, x = 40, y = 50 }, BIG)
        local merged = ItemSources.Merge(SWORD, lookups)
        harness.equal(merged.empty, false); harness.equal(merged.groups[1].key, "drops")
        local lines = merged.groups[1].lines
        harness.equal(lines[1].text, "Ras Frostwhisper (Scholomance)"); harness.equal(lines[1].badge, "D+F")
        harness.equal(lines[1].count, 2); harness.equal(lines[1].chance, 12.5)
        harness.equal(lines[2].badge, "D+F", "same zone name: the guild's place matches too")
        harness.equal(lines[3].text, "npc #9999 (Blackrock Spire)"); harness.equal(lines[3].badge, "D"); harness.equal(lines[3].chance, nil)
        harness.equal(lines[4].text, "Felwood 40, 50"); harness.equal(lines[4].badge, "F"); harness.equal(lines[4].count, 1)
        harness.equal(#merged.mismatches, 1); harness.truthy(merged.mismatches[1]:find("Felwood 40, 50", 1, true))
        harness.equal(ItemSources.TooltipLine(SWORD, lookups), "Drops in: Scholomance (Ras Frostwhisper) +2 more",
            "guild places first; a Classic creature in an already named zone is not counted twice")
    end,

    ["item sources merge: places folded into the shipped data count as seen on Forever, without a count"] = function(harness)
        local addon = fresh(harness)
        local ItemSources = addon.ItemSources
        addon.ItemSourceDataset = { version = 1, recipes = {}, items = { [SWORD] = { f = { "i289:c10508", "u", "bad" } } } }
        local places = ItemSources.Places(SWORD)
        harness.equal(#places, 1, "unknown and malformed keys are not shown"); harness.truthy(places[1].folded)
        harness.equal(places[1].count, 0); harness.equal(ItemSources.TopNpc(places[1]), 10508)
        local line = ItemSources.Merge(SWORD, LOOKUPS).groups[1].lines[1]
        harness.equal(line.badge, "F"); harness.equal(line.count, nil); harness.equal(line.text, "Scholomance (Ras Frostwhisper)")
        ItemSources.Record("Me-R", SWORD, 3, { instanceID = 289 }, BIG)
        places = ItemSources.Places(SWORD)
        harness.equal(#places, 1, "my loot joins the folded place"); harness.equal(places[1].count, 1)
        harness.equal(#ItemSources.DropRows({}, itemName, LOOKUPS), 1)
    end,

    ["item sources merge: no Classic entry means no mismatch; nothing known at all is empty"] = function(harness)
        local addon = fresh(harness)
        local ItemSources = addon.ItemSources
        addon.ItemSourceDataset = { version = 1, items = {}, recipes = {} }
        local merged = ItemSources.Merge(RING, {})
        harness.truthy(merged.empty); harness.equal(#merged.groups, 0); harness.equal(#merged.mismatches, 0)
        harness.equal(ItemSources.TooltipLine(RING, {}), nil)
        ItemSources.Record("Me-R", RING, 3, { instanceID = 329 }, BIG)
        merged = ItemSources.Merge(RING, {})
        harness.equal(merged.groups[1].lines[1].badge, "F"); harness.equal(#merged.mismatches, 0, "nothing to compare with")
        harness.equal(ItemSources.Merge("x"), nil)
        addon.ItemSourceDataset = { version = 1, recipes = {}, items = { [CLOAK] = { w = 1 } } }
        harness.equal(ItemSources.Merge(CLOAK, {}).groups[1].lines[1].kind, "world")
        harness.equal(ItemSources.TooltipLine(CLOAK, {}), "Drops in: World drop")
    end,

    ["item sources merge: vendors, quest rewards and crafters online first"] = function(harness)
        local addon = fresh(harness)
        local ItemSources = addon.ItemSources
        local PATTERN, RECIPE, SHIRT = 4345, 3915, 4344
        addon.ItemSourceDataset = { version = 1, recipes = {}, items = { [PATTERN] = { v = { { 3005, 1519 } }, q = { 77 } } } }
        addon.Store.db.found["Fin-R"] = { name = "Fin-R", rev = 1, d = {},
            f = { [RECIPE .. ":i:" .. PATTERN] = { at = BIG }, [RECIPE .. ":v:3005"] = { at = BIG }, [RECIPE .. ":v:4444"] = { at = BIG } },
            p = { [4444] = { n = "Other Vendor" } } }
        local merged = ItemSources.Merge(PATTERN, { areaName = function() return "Stormwind" end, questName = function() return "Q" end })
        local vendors
        for _, group in ipairs(merged.groups) do if group.key == "vendors" then vendors = group.lines end end
        harness.equal(#vendors, 2); harness.equal(vendors[1].badge, "D+F"); harness.equal(vendors[2].text, "Other Vendor")
        harness.equal(vendors[2].badge, "F")
        harness.equal(#merged.mismatches, 1); harness.truthy(merged.mismatches[1]:find("Other Vendor", 1, true))
        local quests
        for _, group in ipairs(merged.groups) do if group.key == "quests" then quests = group.lines end end
        harness.equal(quests[1].text, "Q")
        harness.equal(ItemSources.TooltipLine(PATTERN, { areaName = function() return "Stormwind" end }),
            "Sold by: npc #3005 (Stormwind) +1 more")
        addon.Store.db.catalog[RECIPE] = { produces = SHIRT, reagents = {} }
        addon.Store.PutCharacter(harness.character("Low-R", 1, { RECIPE }, 50))
        addon.Store.PutCharacter(harness.character("High-R", 1, { RECIPE }, 200))
        addon.Store.PutCharacter(harness.character("On-R", 1, { RECIPE }, 10))
        local crafters = ItemSources.Merge(SHIRT, { isOnline = function(name) return name == "On-R" end })
        local lines
        for _, group in ipairs(crafters.groups) do if group.key == "crafters" then lines = group.lines end end
        harness.equal(lines[1].name, "On-R"); harness.truthy(lines[1].online); harness.equal(lines[2].name, "High-R")
        harness.equal(lines[3].name, "Low-R")
    end,

    ["item sources merge: a recipe's trainers on Forever against the Classic data"] = function(harness)
        local addon = fresh(harness)
        local ItemSources = addon.ItemSources
        local RECIPE, PRODUCT = 3915, 4344
        addon.Store.db.catalog[RECIPE] = { produces = PRODUCT, reagents = {} }
        addon.ItemSourceDataset = { version = 1, items = {}, recipes = { [RECIPE] = { t = { { 1103, 1519 }, { 5566, 1537 } } } } }
        local merged = ItemSources.Merge(PRODUCT, {})
        local recipe
        for _, group in ipairs(merged.groups) do if group.key == "recipe" then recipe = group.lines end end
        harness.equal(#recipe, 2); harness.equal(recipe[1].badge, "D")
        harness.equal(#merged.mismatches, 0, "Forever knows nothing about the recipe yet: no mismatch")
        addon.Store.db.found["Fin-R"] = { name = "Fin-R", rev = 1, d = {}, f = { [RECIPE .. ":t:1103"] = { at = BIG, l = 40 },
            [RECIPE .. ":t:7777"] = { at = BIG } }, p = { [1103] = { n = "Trainer A" }, [7777] = { n = "Trainer B" } } }
        merged = ItemSources.Merge(PRODUCT, {})
        for _, group in ipairs(merged.groups) do if group.key == "recipe" then recipe = group.lines end end
        local byNpc = {}
        for _, line in ipairs(recipe) do byNpc[line.npcID] = line end
        harness.equal(byNpc[1103].badge, "D+F"); harness.equal(byNpc[1103].skill, 40)
        harness.equal(byNpc[7777].badge, "F"); harness.equal(byNpc[5566].badge, "D")
        harness.equal(#merged.mismatches, 2, "one only on Forever, one only in the Classic data")
    end,

    ["item sources sync: protocol 3.5; a changed record reaches a peer once, afterwards only lrev travels"] = function(harness)
        harness.clock = BIG
        local bus = newBus()
        local alice = peer(harness, bus, "Alice-R", 7, SHARING)
        local bob = peer(harness, bus, "Bob-R", 11, SHARING)
        harness.equal(alice.addon.PROTOCOL_MAJOR, 3); harness.truthy(alice.addon.PROTOCOL_MINOR >= 5)
        alice.addon.ItemSources.Record("Alice-R", SWORD, 3, { instanceID = 289 }, harness.clock)
        alice.sync:Hello(false); bob.sync:Hello(false)
        advance(harness, bus, 40)
        local got = bob.addon.ItemSources.Get("Alice-R")
        harness.truthy(got, "bob holds alice's record"); harness.equal(got.items[SWORD].i289.n, 1)
        harness.equal(#sent(bus, "LOOTP"), 1)
        local changed = false
        for _, kind in ipairs(bob.changes) do if kind == "lootp" then changed = true end end
        harness.truthy(changed, "the receiver is told the lootp data changed")
        alice.sync:Hello(false); bob.sync:Hello(false)
        advance(harness, bus, 40)
        harness.equal(#sent(bus, "LOOTP"), 1, "an unchanged revision is not pulled again")
        alice.addon.ItemSources.Record("Alice-R", SWORD, 3, { instanceID = 289 }, harness.clock)
        alice.sync:Hello(false)
        advance(harness, bus, 40)
        harness.equal(bob.addon.ItemSources.Get("Alice-R").items[SWORD].i289.n, 2)
    end,

    ["item sources sync: with the switch off no lrev goes out and WANTL stays unanswered; peers are still read"] = function(harness)
        harness.clock = BIG
        local bus = newBus()
        local alice = peer(harness, bus, "Alice-R", 7, NOT_LOOTP)
        local bob = peer(harness, bus, "Bob-R", 11, SHARING)
        alice.addon.ItemSources.Record("Alice-R", SWORD, 3, { instanceID = 289 }, harness.clock)
        bob.addon.ItemSources.Record("Bob-R", RING, 4, { instanceID = 329 }, harness.clock)
        alice.sync:Hello(false); bob.sync:Hello(false)
        advance(harness, bus, 40)
        for _, hello in ipairs(sent(bus, "HELLO", "Alice-R")) do harness.equal(hello.lrev, nil, "no lrev while held back") end
        harness.truthy(#sent(bus, "HELLO", "Alice-R") > 0)
        harness.equal(bob.addon.ItemSources.Get("Alice-R"), nil, "alice's loot did not go out")
        harness.equal(alice.addon.ItemSources.Get("Bob-R").items[RING].i329.n, 1, "alice still reads bob's loot")
        alice.sync:OnMessage({ v = 3, t = "WANTL", names = { "Alice-R" } }, "Bob-R")
        advance(harness, bus, 10)
        harness.equal(#sent(bus, "LOOTP", "Alice-R"), 0, "a direct ask is not answered either")
    end,

    ["item sources sync: an older HELLO without lrev, a bad lrev and a forged record are tolerated"] = function(harness)
        harness.clock = BIG
        local bus = newBus()
        local bob = peer(harness, bus, "Bob-R", 11, SHARING)
        bob.addon.Store.PutCharacter({ name = "Old-R", rev = 5, level = 60, professions = {} })
        harness.equal(bob.sync:OnMessage({ v = 3, t = "HELLO", rev = 5, odig = "" }, "Old-R"), "ok", "a 3.4 HELLO")
        harness.equal(bob.sync:OnMessage({ v = 3, t = "HELLO", rev = 5, odig = "", lrev = "x" }, "Old-R"), "ok")
        advance(harness, bus, 20)
        harness.equal(#sent(bus, "WANTL"), 0, "nothing to pull from a peer that announces no record")
        bob.sync:OnMessage({ v = 3, t = "LOOTP", lootp = { name = "Victim-R", rev = BIG, items = { [SWORD] = { i1 = { n = 1, t = BIG } } } } },
            "Mallory-R")
        harness.equal(bob.addon.ItemSources.Get("Victim-R"), nil, "a record in another member's name is not stored")
    end,
}
