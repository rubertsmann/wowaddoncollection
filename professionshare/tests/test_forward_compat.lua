-- Tolerant record checks: a well-formed value this build does not know is skipped, an entry over a count limit is cut
-- (the same entries on every client), malformed data is still rejected, and a hostile map costs bounded time.
local BIG = 1700000000   -- a realistic server time, so "timestamp from the future" is decidable

local function fresh(harness, me)
    local addon = harness.addon({ now = BIG })
    addon.Store.db.me = me or "Me-R"
    return addon
end

-- the same map built in two insertion orders (so `pairs` walks it differently)
local function bothOrders(count, valueOf, keyOf)
    local forward, backward = {}, {}
    for index = 1, count do forward[keyOf(index)] = valueOf(index) end
    for index = count, 1, -1 do backward[keyOf(index)] = valueOf(index) end
    return forward, backward
end

local function sortedKeyList(map)
    local keys = {}
    for key in pairs(map) do keys[#keys + 1] = tostring(key) end
    table.sort(keys)
    return table.concat(keys, ",")
end

local function count(map)
    local total = 0
    for _ in pairs(map) do total = total + 1 end
    return total
end

local function order(fields)
    local base = { id = "Req-R:1:1", requester = "Req-R", recipeID = 100, qty = 1, createdAt = BIG - 100, claims = {} }
    for key, value in pairs(fields or {}) do base[key] = value end
    return base
end

return {
    ------------------------------------------------------------------ the shared reader

    ["forward compat: IsToken accepts short word values only"] = function(harness)
        local Utility = fresh(harness).Utility
        harness.truthy(Utility.IsToken("vault")); harness.truthy(Utility.IsToken("gbank9")); harness.truthy(Utility.IsToken("a_b"))
        harness.equal(Utility.IsToken("bag|x"), false); harness.equal(Utility.IsToken(""), false)
        harness.equal(Utility.IsToken(("x"):rep(17)), false); harness.equal(Utility.IsToken(5), false)
        harness.equal(Utility.IsToken("a b"), false)
    end,

    ["forward compat (RF1): 100 000 unknown entries -> reading stops at the ceiling, record kept"] = function(harness)
        local addon = fresh(harness)
        local keys = { [7146] = { bag = true } }
        local hostile = {}
        for index = 1, 100000 do hostile["loc" .. index] = true end
        keys[6893] = hostile
        local reads = 0
        local clean, skipped = addon.Utility.ReadTolerant(hostile, 10, function() reads = reads + 1; return addon.Utility.SKIP end)
        harness.truthy(clean ~= nil); harness.truthy(reads <= 100, "read at most 10x the limit, read " .. reads)
        harness.truthy(skipped > 0)
        local record, recordSkipped = addon.Access.Sanitize({ name = "Peer-R", rev = BIG, keys = keys })
        harness.truthy(record, "record kept")
        harness.truthy(record.keys[7146] and record.keys[7146].bag)
        harness.equal(record.keys[6893], nil, "a key held only in unknown places is skipped")
        harness.truthy(recordSkipped > 0)
    end,

    ------------------------------------------------------------------ Access

    ["forward compat: access skips an unknown location and an unknown attunement"] = function(harness)
        local addon = fresh(harness)
        local record, skipped = addon.Access.Sanitize({ name = "Peer-R", rev = BIG,
            keys = { [7146] = { bag = true, vault = true }, [6893] = { vault = true } }, att = { mc = true, kara = true } })
        harness.truthy(record, "record kept")
        harness.truthy(record.keys[7146].bag); harness.equal(record.keys[7146].vault, nil)
        harness.equal(record.keys[6893], nil, "a key held only in an unknown place is skipped")
        harness.equal(record.att.mc, true); harness.equal(record.att.kara, nil)
        harness.equal(skipped, 3)
    end,

    ["forward compat (RF2): access over 60 keys keeps the same 60 on every client"] = function(harness)
        local addon = fresh(harness)
        local forward, backward = bothOrders(70, function() return { bag = true } end, function(index) return 1000 + index end)
        local left, leftSkipped = addon.Access.Sanitize({ name = "Peer-R", rev = BIG, keys = forward })
        local right = addon.Access.Sanitize({ name = "Peer-R", rev = BIG, keys = backward })
        harness.truthy(left and right)
        harness.equal(count(left.keys), 60); harness.equal(leftSkipped, 10)
        harness.equal(sortedKeyList(left.keys), sortedKeyList(right.keys))
        harness.truthy(left.keys[1001] and left.keys[1060] and not left.keys[1061], "lowest item ids kept")
    end,

    ["forward compat (RF4): access still rejects malformed data"] = function(harness)
        local addon = fresh(harness)
        local function rejects(keys, att, why)
            harness.equal(addon.Access.Sanitize({ name = "Peer-R", rev = BIG, keys = keys, att = att }), nil, why)
        end
        rejects({ [7146] = { ["bag|x"] = true } }, nil, "unsafe location")
        rejects({ [7146] = { bag = 2 } }, nil, "held not true")
        rejects({ [7146] = { vault = 2 } }, nil, "unknown location with a bad value")
        rejects({ [7146] = {} }, nil, "no location at all")
        rejects({ [0] = { bag = true } }, nil, "bad item id")
        rejects({ [7146] = "bag" }, nil, "locations not a table")
        rejects({}, { mc = 1 }, "attunement not boolean")
        rejects({}, { kara = "yes" }, "unknown attunement not boolean")
        rejects({}, { ["a|b"] = true }, "unsafe attunement key")
        harness.equal(addon.Access.Sanitize({ name = "Pe|er", rev = BIG, keys = {} }), nil, "unsafe name")
        harness.equal(addon.Access.Sanitize({ name = "Peer-R", rev = BIG + 10 ^ 9, keys = {} }), nil, "future rev")
    end,

    ------------------------------------------------------------------ Offers

    ["forward compat: offers skip an unknown location, cut items and dibs the same way everywhere"] = function(harness)
        local addon = fresh(harness)
        local record, skipped = addon.Offers.Sanitize({ name = "Peer-R", rev = BIG,
            items = { [6661] = { bag = 2, vault = 5 }, [6662] = { vault = 1 } } })
        harness.truthy(record); harness.equal(record.items[6661].bag, 2); harness.equal(record.items[6661].vault, nil)
        harness.equal(record.items[6662], nil); harness.equal(skipped, 2)

        local forward, backward = bothOrders(310, function() return { bag = 1 } end, function(index) return 2000 + index end)
        local left = addon.Offers.Sanitize({ name = "Peer-R", rev = BIG, items = forward })
        local right = addon.Offers.Sanitize({ name = "Peer-R", rev = BIG, items = backward })
        harness.equal(count(left.items), 300); harness.equal(sortedKeyList(left.items), sortedKeyList(right.items))

        local dibsForward, dibsBackward = bothOrders(210, function() return { on = true, t = BIG } end,
            function(index) return "Other-R:" .. (3000 + index) end)
        local leftDibs = addon.Offers.Sanitize({ name = "Peer-R", rev = BIG, items = {}, dibs = dibsForward })
        local rightDibs = addon.Offers.Sanitize({ name = "Peer-R", rev = BIG, items = {}, dibs = dibsBackward })
        harness.equal(count(leftDibs.dibs), 200); harness.equal(sortedKeyList(leftDibs.dibs), sortedKeyList(rightDibs.dibs))

        harness.equal(addon.Offers.Sanitize({ name = "Peer-R", rev = BIG, items = { [6661] = { ["b|g"] = 1 } } }), nil)
        harness.equal(addon.Offers.Sanitize({ name = "Peer-R", rev = BIG, items = { [6661] = { vault = 0 } } }), nil)
        harness.equal(addon.Offers.Sanitize({ name = "Peer-R", rev = BIG, items = {}, dibs = { ["Peer-R:5"] = { on = true, t = BIG } } }), nil,
            "a dib on my own offer is still malformed")
    end,

    ------------------------------------------------------------------ Discovery

    ["forward compat: discovery skips an unknown fact kind and drop source, still rejects bad keys"] = function(harness)
        local addon = fresh(harness)
        local record, skipped = addon.Discovery.Sanitize({ name = "Peer-R", rev = BIG,
            f = { ["100:t:5"] = { at = BIG }, ["100:q:5"] = { at = BIG }, ["101:z"] = { at = BIG } },
            d = { ["100:200:c:7"] = { at = BIG }, ["100:200:w:7"] = { at = BIG } } })
        harness.truthy(record)
        harness.truthy(record.f["100:t:5"]); harness.equal(record.f["100:q:5"], nil); harness.equal(record.f["101:z"], nil)
        harness.truthy(record.d["100:200:c:7"]); harness.equal(record.d["100:200:w:7"], nil)
        harness.equal(skipped, 3)
        local function rejects(f, d, why)
            harness.equal(addon.Discovery.Sanitize({ name = "Peer-R", rev = BIG, f = f, d = d }), nil, why)
        end
        rejects({ ["100:t"] = { at = BIG } }, nil, "known npc kind without a ref")
        rejects({ ["100:g:5"] = { at = BIG } }, nil, "known none kind with a ref")
        rejects({ ["x:t:5"] = { at = BIG } }, nil, "not a fact key")
        rejects({ ["100:t:5"] = { at = "now" } }, nil, "bad fact")
        rejects({ ["100:q:5"] = "fact" }, nil, "unknown kind with a non-table value")
        rejects({}, { ["100:200:f:7"] = { at = BIG } }, "fishing drop with an id")
        rejects({}, { ["100:200:c"] = { at = BIG } }, "not a drop key")
    end,

    ["forward compat (RF2): discovery keeps the newest facts and drops, the same on every client"] = function(harness)
        local addon = fresh(harness)
        local forward, backward = bothOrders(520, function(index) return { at = BIG - 1000 + index } end,
            function(index) return (1000 + index) .. ":g" end)
        local left, skipped = addon.Discovery.Sanitize({ name = "Peer-R", rev = BIG, f = forward })
        local right = addon.Discovery.Sanitize({ name = "Peer-R", rev = BIG, f = backward })
        harness.equal(count(left.f), 500); harness.equal(skipped, 20)
        harness.equal(sortedKeyList(left.f), sortedKeyList(right.f))
        harness.truthy(left.f["1520:g"] and left.f["1021:g"] and not left.f["1020:g"], "newest facts kept")
        local placesForward, placesBackward = bothOrders(110, function() return {} end, function(index) return 500 + index end)
        local leftPlaces = addon.Discovery.Sanitize({ name = "Peer-R", rev = BIG, f = {}, p = placesForward })
        local rightPlaces = addon.Discovery.Sanitize({ name = "Peer-R", rev = BIG, f = {}, p = placesBackward })
        harness.equal(count(leftPlaces.p), 100); harness.equal(sortedKeyList(leftPlaces.p), sortedKeyList(rightPlaces.p))
        local dropsForward, dropsBackward = bothOrders(205, function(index) return { at = BIG - 1000 + index } end,
            function(index) return "100:" .. (200 + index) .. ":c:7" end)
        local leftDrops = addon.Discovery.Sanitize({ name = "Peer-R", rev = BIG, f = {}, d = dropsForward })
        local rightDrops = addon.Discovery.Sanitize({ name = "Peer-R", rev = BIG, f = {}, d = dropsBackward })
        harness.equal(count(leftDrops.d), 200); harness.equal(sortedKeyList(leftDrops.d), sortedKeyList(rightDrops.d))
        harness.equal(leftDrops.d["100:201:c:7"], nil, "oldest drop cut")
    end,

    ------------------------------------------------------------------ Feedback

    ["forward compat: feedback skips an unknown kind, keeps the newest items and logs"] = function(harness)
        local addon = fresh(harness)
        local record, skipped = addon.Feedback.Sanitize({ name = "Peer-R", rev = BIG, items = {
            { t = BIG - 3, k = "bug", text = "one" }, { t = BIG - 2, k = "praise", text = "two" }, { t = BIG - 1, k = "feature", text = "three" } } })
        harness.truthy(record); harness.equal(#record.items, 2); harness.equal(skipped, 1)
        harness.equal(record.items[1].text, "one"); harness.equal(record.items[2].text, "three")

        local items = {}
        for index = 1, 14 do items[index] = { t = BIG - 100 + index, k = "bug", text = "item " .. index, log = "log " .. index } end
        local cut, cutSkipped = addon.Feedback.Sanitize({ name = "Peer-R", rev = BIG, items = items })
        harness.truthy(cut); harness.equal(#cut.items, 10)
        harness.equal(cut.items[1].text, "item 5"); harness.equal(cut.items[10].text, "item 14")
        local logs = 0
        for _, item in ipairs(cut.items) do if item.log then logs = logs + 1 end end
        harness.equal(logs, 3); harness.truthy(cut.items[10].log and cut.items[8].log and not cut.items[7].log, "newest logs kept")
        harness.truthy(cutSkipped >= 4)

        harness.equal(addon.Feedback.Sanitize({ name = "Peer-R", rev = BIG, items = { { t = BIG, k = "b|g", text = "x" } } }), nil)
        harness.equal(addon.Feedback.Sanitize({ name = "Peer-R", rev = BIG, items = { { t = BIG, k = "praise", text = 5 } } }), nil,
            "unknown kind with a malformed text is still malformed")
        harness.equal(addon.Feedback.Sanitize({ name = "Peer-R", rev = BIG, items = { { t = BIG, k = "bug", text = "a" },
            { t = BIG, k = "bug", text = "b" } } }), nil, "two items at the same time")
    end,

    ------------------------------------------------------------------ Orders

    ["forward compat: an unknown closed value counts as done and keeps closedAt and closedBy"] = function(harness)
        local addon = fresh(harness)
        local clean = addon.Orders.Sanitize(order({ closed = "expired", closedAt = BIG - 10, closedBy = "Req-R" }))
        harness.truthy(clean); harness.equal(clean.closed, "done"); harness.equal(clean.closedAt, BIG - 10)
        harness.equal(clean.closedBy, "Req-R")
        harness.equal(addon.Orders.Sanitize(order({ closed = "exp|red", closedAt = BIG - 10 })), nil, "unsafe closed value")
        harness.equal(addon.Orders.Sanitize(order({ closed = "expired" })), nil, "closed without closedAt")
        harness.equal(addon.Orders.Sanitize(order({ closed = 5, closedAt = BIG - 10 })), nil)
    end,

    ["forward compat (RF3): unknown closed merges to the same order in both arrival orders"] = function(harness)
        local addon = fresh(harness)
        local newer = order({ closed = "expired", closedAt = BIG - 10, closedBy = "Req-R" })
        local cancelled = order({ closed = "cancelled", closedAt = BIG - 10, closedBy = "Req-R" })
        local doneEarlier = order({ closed = "done", closedAt = BIG - 20, closedBy = "Crafter-R" })
        local function run(first, second)
            local board = addon.Orders.New(function() return BIG end, {})
            board:Merge(first); board:Merge(second)
            local stored = board:Get("Req-R:1:1")
            return stored.closed .. "@" .. stored.closedAt .. "/" .. tostring(stored.closedBy), addon.Orders.Version(stored)
        end
        local a, aVersion = run(newer, cancelled)
        local b, bVersion = run(cancelled, newer)
        harness.equal(a, b); harness.equal(a, "cancelled@" .. (BIG - 10) .. "/Req-R"); harness.equal(aVersion, bVersion)
        local c = run(newer, doneEarlier)
        local d = run(doneEarlier, newer)
        harness.equal(c, d); harness.equal(c, "done@" .. (BIG - 20) .. "/Crafter-R")
        -- a relayed copy of my fallback never overwrites what the newer build holds (same closedAt, not cancelled)
        local board = addon.Orders.New(function() return BIG end, {})
        board:Merge(order({ closed = "done", closedAt = BIG - 10, closedBy = "Req-R" }))
        harness.equal(board:Merge(order({ closed = "done", closedAt = BIG - 10, closedBy = "Req-R" })), false)
        harness.equal(addon.Orders.Version(board:Get("Req-R:1:1")),
            addon.Orders.Version(assert(addon.Orders.Sanitize(newer))), "same version as the newer build computes")
    end,

    ["forward compat (RF6): an unknown claim state is kept inert, so the order version does not change"] = function(harness)
        local addon = fresh(harness)
        local incoming = order({ claims = { ["Crafter-R"] = { state = "queued", t = BIG - 50 }, ["Other-R"] = { state = "claimed", t = BIG - 40 } } })
        local clean = addon.Orders.Sanitize(incoming)
        harness.truthy(clean)
        local raw = (BIG - 100) + (BIG - 50) + (BIG - 40)
        harness.equal(addon.Orders.Version(clean), raw, "the inert claim still counts in the version")
        local board = addon.Orders.New(function() return BIG end, {})
        board:Merge(incoming)
        local stored = board:Get("Req-R:1:1")
        harness.equal(board:Status(stored), "claimed")
        local claimers = board:Claimers(stored)
        harness.equal(#claimers, 1); harness.equal(claimers[1], "Other-R")
        harness.equal(board:Merge(incoming), false, "the same order again changes nothing (no push loop)")
        local history = addon.Model.OrderHistory and addon.Model.OrderHistory(stored) or nil
        if history then
            for _, entry in ipairs(history) do harness.truthy(entry.who ~= "Crafter-R", "the inert claim is not shown") end
        end
        harness.equal(addon.Orders.Sanitize(order({ claims = { ["Crafter-R"] = { state = "qu|ed", t = BIG } } })), nil)
        harness.equal(addon.Orders.Sanitize(order({ claims = { ["Crafter-R"] = { state = 1, t = BIG } } })), nil)
    end,

    ["forward compat: orders keep more than 50 claims (they count in the version) up to the ceiling"] = function(harness)
        local addon = fresh(harness)
        local claims = {}
        for index = 1, 60 do claims["Crafter" .. index .. "-R"] = { state = "withdrawn", t = BIG - index } end
        local clean = addon.Orders.Sanitize(order({ claims = claims }))
        harness.truthy(clean); harness.equal(count(clean.claims), 60)
        local hostile = {}
        for index = 1, 100000 do hostile["C" .. index .. "-R"] = { state = "withdrawn", t = BIG } end
        local started = os.clock()
        local cut = addon.Orders.Sanitize(order({ claims = hostile }))
        harness.truthy(cut and count(cut.claims) <= 500, "kept at most the ceiling")
        harness.truthy(os.clock() - started < 1, "bounded time")
    end,

    ["forward compat: a chat list longer than 120 is read (its newest part), not dropped"] = function(harness)
        local addon = fresh(harness)
        local messages = {}
        for index = 1, 150 do messages[index] = { b = "Req-R", t = BIG - 1000 + index, x = "m" .. index } end
        local clean = addon.Orders.Sanitize(order({ msgs = messages }))
        harness.truthy(clean and clean.msgs, "list read")
        harness.equal(#clean.msgs, addon.Orders.MAXIMUM_ENTRIES)
        harness.equal(clean.msgs[#clean.msgs].x, "m150", "newest kept")
    end,

    ------------------------------------------------------------------ Store, Reputation, CraftCooldowns

    ["forward compat (RF2): a character over 16 professions or 2000 recipes is cut, the same on every client"] = function(harness)
        local addon = fresh(harness)
        local function professions(reverse)
            local map = {}
            local first, last, step = 1, 18, 1
            if reverse then first, last, step = 18, 1, -1 end
            for index = first, last, step do
                local recipes = {}
                for recipe = 1, 150 do recipes[index * 1000 + recipe] = true end
                map[("P%02d"):format(index)] = { rank = 1, max = 300, recipes = recipes }
            end
            return map
        end
        local left, skipped = addon.Store.SanitizeCharacter({ name = "Peer-R", level = 60, rev = BIG, professions = professions(false) })
        local right = addon.Store.SanitizeCharacter({ name = "Peer-R", level = 60, rev = BIG, professions = professions(true) })
        harness.truthy(left and right)
        harness.equal(count(left.professions), 16); harness.equal(sortedKeyList(left.professions), sortedKeyList(right.professions))
        harness.truthy(left.professions.P01 and not left.professions.P17, "lowest keys kept")
        local total = 0
        for key, profession in pairs(left.professions) do
            total = total + count(profession.recipes)
            harness.equal(sortedKeyList(profession.recipes), sortedKeyList(right.professions[key].recipes))
        end
        harness.equal(total, 2000); harness.truthy(skipped > 0)
        harness.equal(addon.Store.SanitizeCharacter({ name = "Peer-R", level = 60, rev = BIG,
            professions = { Cooking = { rank = 1, max = 300, recipes = { [5] = "yes" } } } }), nil, "malformed recipe still rejected")
    end,

    ["forward compat: reputation and cooldowns cut at their limits instead of rejecting"] = function(harness)
        local addon = fresh(harness)
        local factions = { [749] = { s = 4, v = 0, m = 3000 } }
        for index = 1, 80 do factions[5000 + index] = { s = 4, v = 0, m = 3000 } end
        local record, skipped = addon.Reputation.Sanitize({ name = "Peer-R", rev = BIG, f = factions })
        harness.truthy(record and record.f[749]); harness.equal(skipped, 80)
        local groups = { transmute = BIG }
        for index = 1, 20 do groups["newgroup" .. index] = BIG end
        local cooldowns, cooldownSkipped = addon.CraftCooldowns.Sanitize({ name = "Peer-R", rev = BIG, c = groups, e = { transmute = true, newgroup1 = true } })
        harness.truthy(cooldowns and cooldowns.c.transmute); harness.equal(cooldownSkipped, 20)
        harness.equal(cooldowns.e.transmute, true); harness.equal(cooldowns.e.newgroup1, nil)
        harness.equal(addon.Reputation.Sanitize({ name = "Peer-R", rev = BIG, f = { [5001] = { s = 99 } } }), nil, "malformed standing")
        harness.equal(addon.CraftCooldowns.Sanitize({ name = "Peer-R", rev = BIG, c = { newgroup = "soon" } }), nil)
    end,

    ------------------------------------------------------------------ persisted data and the trace

    ["forward compat (R5): persisted records keep their known part"] = function(harness)
        local addon = fresh(harness)
        local saved = { access = { ["Peer-R"] = { name = "Peer-R", rev = BIG, keys = { [7146] = { bag = true, vault = true } }, att = { kara = true } } },
            offers = { ["Peer-R"] = { name = "Peer-R", rev = BIG, items = { [6661] = { bag = 1, vault = 1 } } } },
            found = { ["Peer-R"] = { name = "Peer-R", rev = BIG, f = { ["100:q:1"] = { at = BIG }, ["100:g"] = { at = BIG } } } },
            orders = { ["Req-R:1:1"] = order({ closed = "expired", closedAt = BIG - 10 }) } }
        harness.equal(addon.Access.SanitizePersisted(saved), 0); harness.truthy(saved.access["Peer-R"].keys[7146].bag)
        harness.equal(addon.Offers.SanitizePersisted(saved), 0); harness.equal(saved.offers["Peer-R"].items[6661].bag, 1)
        harness.equal(addon.Discovery.SanitizePersisted(saved), 0); harness.truthy(saved.found["Peer-R"].f["100:g"])
        local orders = addon.Utility.SanitizeMap(saved.orders, addon.Orders.Sanitize, function() return true end)
        harness.equal(orders["Req-R:1:1"].closed, "done")
    end,

    ["forward compat (R7): a record with skipped entries leaves one trace note with the count"] = function(harness)
        local addon = fresh(harness, "Bob-R")
        local orders = addon.Orders.New(function() return harness.clock end, addon.db.orders)
        local sync = addon.Sync.New({ send = function() end, now = function() return harness.clock end,
            random = function() return 0.5 end, store = addon.Store, orders = orders, me = "Bob-R" })
        sync:OnMessage({ v = 3, t = "ACCESS", access = { name = "Peer-R", rev = BIG,
            keys = { [7146] = { bag = true, vault = true } }, att = { mc = true, kara = true } } }, "Peer-R")
        harness.truthy(addon.Access.Get("Peer-R"), "stored")
        local notes = {}
        for _, entry in ipairs(addon.Trace.List("sys")) do
            if tostring(entry.why):find("skipped", 1, true) then notes[#notes + 1] = entry end
        end
        harness.equal(#notes, 1)
        harness.truthy(tostring(notes[1].info):find("2", 1, true), "count in the note")
        sync:OnMessage({ v = 3, t = "ACCESS", access = { name = "Peer-R", rev = BIG + 0, keys = {} } }, "Peer-R")
        local after = 0
        for _, entry in ipairs(addon.Trace.List("sys")) do if tostring(entry.why):find("skipped", 1, true) then after = after + 1 end end
        harness.equal(after, 1, "no note when nothing was skipped")
    end,
}
