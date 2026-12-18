-- What the item info panel shows besides the sources (Core/Data/ItemFacts.lua and the rows of Core/View/ItemInfoView.lua):
-- who holds the item and where, who looted it and when, the orders for it, the item's level and price, the newest change.
local BIG = 1700000000
local RECIPE, PRODUCT, OTHER = 3915, 4344, 777

local function fresh(harness)
    local addon = harness.addon({ now = BIG })
    addon.Store.db.me = "Me-R"
    return addon
end

local function texts(rows)
    local list = {}
    for index, row in ipairs(rows) do list[index] = row.kind .. "=" .. row.text end
    return list
end

local function find(rows, text)
    for _, row in ipairs(rows) do if row.text == text then return row end end
    return nil
end

return {
    ["item facts: holders join recipe item and quest item records, most held first, locations in order"] = function(harness)
        local addon = fresh(harness)
        local db = addon.Store.db
        db.offers["Anna-R"] = { name = "Anna-R", rev = BIG - 100, items = { [PRODUCT] = { bank = 2, bag = 1 }, [OTHER] = { bag = 5 } }, dibs = {} }
        db.qitems["Anna-R"] = { name = "Anna-R", rev = BIG - 50, items = { [PRODUCT] = { bag = 1 } } }
        db.qitems["Bert-R"] = { name = "Bert-R", rev = BIG - 10, items = { [PRODUCT] = { bag = 4 } } }
        db.offers["Cleo-R"] = { name = "Cleo-R", rev = BIG, items = { [OTHER] = { bag = 1 } }, dibs = {} }
        local facts = addon.ItemFacts.Collect(PRODUCT, { me = "Bert-R", isOnline = function(name) return name == "Anna-R" end })
        harness.equal(#facts.holders, 2, "Cleo holds another item only")
        harness.equal(facts.holders[1].name, "Bert-R"); harness.equal(facts.holders[1].total, 4)
        harness.equal(facts.holders[1].mine, true); harness.equal(facts.holders[1].online, false)
        local anna = facts.holders[2]
        harness.equal(anna.total, 3, "the same location in both records counts once")
        harness.equal(anna.locs[1].loc, "bag"); harness.equal(anna.locs[2].loc, "bank")
        harness.equal(anna.updated, BIG - 50, "the newer of the two records")
        harness.equal(anna.online, true)
        harness.equal(facts.updated, BIG - 10)
    end,

    ["item facts: looters over all places, last loot first; garbage entries ignored"] = function(harness)
        local addon = fresh(harness)
        local db = addon.Store.db
        db.lootp["Anna-R"] = { name = "Anna-R", rev = 1, items = { [PRODUCT] = { i389 = { n = 2, t = BIG - 500 }, u = { n = 1, t = BIG - 900 } } } }
        db.lootp["Bert-R"] = { name = "Bert-R", rev = 1, items = { [PRODUCT] = { i389 = { n = 1, t = BIG - 20 }, bad = "x", zero = { n = 0, t = BIG } } } }
        local facts = addon.ItemFacts.Collect(PRODUCT)
        harness.equal(#facts.looters, 2)
        harness.equal(facts.looters[1].name, "Bert-R"); harness.equal(facts.looters[1].count, 1); harness.equal(facts.looters[1].places, 1)
        harness.equal(facts.looters[2].count, 3); harness.equal(facts.looters[2].places, 2); harness.equal(facts.looters[2].last, BIG - 500)
        harness.equal(facts.updated, BIG - 20)
        harness.equal(addon.ItemFacts.Collect("x"), nil); harness.equal(addon.ItemFacts.Collect(0), nil)
        local nothing = addon.ItemFacts.Collect(OTHER)
        harness.equal(#nothing.holders + #nothing.looters + #nothing.orders, 0); harness.equal(nothing.updated, nil)
    end,

    ["item facts: orders of the recipes that make the item, newest first, crafters, done count, cap"] = function(harness)
        local addon = fresh(harness)
        addon.Store.db.catalog[RECIPE] = { produces = PRODUCT, reagents = {} }
        local board = addon.Orders.New(function() return harness.clock end, addon.db.orders)
        local first = board:Create("Anna-R", RECIPE, 2, "")
        harness.clock = BIG + 10
        board:Claim(first.id, "Bert-R")
        harness.clock = BIG + 20
        board:Close(first.id, "Bert-R", "done")
        harness.clock = BIG + 30
        board:Create("Cleo-R", RECIPE, 1, "")
        board:Create("Dora-R", 1234, 1, "")
        local facts = addon.ItemFacts.Collect(PRODUCT, { orders = board })
        harness.equal(#facts.orders, 2, "the order of another recipe is left out")
        harness.equal(facts.orders[1].requester, "Cleo-R"); harness.equal(facts.orders[1].status, "open")
        harness.equal(facts.orders[2].status, "done"); harness.equal(facts.orders[2].crafters[1], "Bert-R")
        harness.equal(facts.orders[2].at, BIG + 20, "a closed order counts from its close")
        harness.equal(facts.crafted, 1)
        harness.equal(facts.updated, BIG + 30)
        for index = 1, addon.ItemFacts.MAXIMUM_ORDERS + 3 do
            harness.clock = BIG + 100 + index
            board:Create("Erik-R", RECIPE, 1, "")
        end
        facts = addon.ItemFacts.Collect(PRODUCT, { orders = board })
        harness.equal(#facts.orders, addon.ItemFacts.MAXIMUM_ORDERS)
        harness.equal(facts.moreOrders, 5)
    end,

    ["item info: details first, then sources, holders, looters, orders, disagreements and the last change"] = function(harness)
        local addon = fresh(harness)
        local View = addon.ItemInfoView
        local facts = {
            details = { itemLevel = 58, requiredLevel = 52, sellPrice = 10203 },
            holders = { { name = "Anna-R", locs = { { loc = "bag", count = 1 }, { loc = "gbank2", count = 2 } }, total = 3, updated = 5, online = true } },
            looters = { { name = "Bert-R", count = 3, places = 2, last = 7, online = false } },
            orders = { { requester = "Cleo-R", crafters = { "Bert-R" }, qty = 2, status = "done", at = 9 },
                { requester = "Dora-R", crafters = {}, qty = 1, status = "open", at = 8 } },
            moreOrders = 4, crafted = 1, updated = 9,
        }
        local merged = { empty = false, mismatches = { "odd" }, groups = { { key = "drops", lines = { { kind = "drop", text = "A", badge = "F" } } } } }
        local short = addon.Utility.ShortName
        local rows = View.Rows(merged, facts, function(timestamp) return "t" .. timestamp end)
        local list = texts(rows)
        harness.equal(list[1]:match("^detail="), "detail=", "the item line comes first")
        harness.truthy(rows[1].text:find("Item level 58", 1, true)); harness.truthy(rows[1].text:find("Requires level 52", 1, true))
        harness.truthy(rows[1].text:find("Sells for", 1, true))
        harness.equal(list[2], "header=Drops")
        harness.equal(list[4], "header=Who has it")
        local holder = find(rows, short("Anna-R") .. ": Bags x1, Guild bank tab 2 x2")
        harness.truthy(holder, "holder line with locations"); harness.equal(holder.extra, "t5")
        harness.equal(holder.line.kind, "holder"); harness.equal(holder.line.name, "Anna-R"); harness.equal(holder.line.online, true)
        harness.equal(list[6], "header=Looted by")
        local looter = find(rows, short("Bert-R") .. " (2 places)")
        harness.truthy(looter); harness.equal(looter.extra, "x3  t7")
        harness.equal(list[8], "header=Orders (1 crafted)")
        harness.equal(list[9], "fact=" .. short("Cleo-R") .. " ordered 2x, crafted by " .. short("Bert-R") .. ": Done"); harness.equal(rows[9].extra, "t9")
        harness.equal(list[10], "fact=" .. short("Dora-R") .. " ordered 1x: Open")
        harness.equal(list[11], "fact=+4 more")
        harness.equal(list[12], "mismatchHeader=Classic data and Forever disagree")
        harness.equal(list[#list], "updated=Last updated: t9")
    end,

    ["item info: no sources but guild facts still list the facts; no facts at all stays the empty text"] = function(harness)
        local addon = fresh(harness)
        local View = addon.ItemInfoView
        local facts = { details = {}, holders = {}, looters = { { name = "Bert-R", count = 1, places = 1, last = 0, online = false } },
            orders = {}, moreOrders = 0, crafted = 0, updated = nil }
        local list = texts(View.Rows(nil, facts))
        harness.equal(table.concat(list, "|"), "empty=No source known yet|header=Looted by|fact=" .. addon.Utility.ShortName("Bert-R"))
        harness.equal(View.Rows(nil, nil)[1].kind, "empty")
        harness.equal(View.DetailText({}), nil); harness.equal(View.DetailText(nil), nil)
    end,
}
