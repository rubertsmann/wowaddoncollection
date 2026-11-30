-- Mail compose window logic: the order's reagents and crafted item as entries with need / have, the recommended ones
-- preselected, click moves an entry between its section and "Items to send", shift-click on a bag stack adds it.

local function setup(harness)
    local addon = harness.addon()
    local board = addon.Orders.New(function() return harness.clock end, {})
    addon.Store.PutCatalog({
        [100] = { name = "Copper Thing", produces = 5000, reagents = { { itemID = 2840, count = 2 }, { itemID = 2589, count = 1 } } },
    })
    return addon, board
end

local SHIRT, BOLT, CLOTH, THREAD, WOOL = 10034, 4339, 4338, 14341, 4400

-- a shirt (bolt + thread) whose bolt is made from cloth; my reagent mail for 5 shirts to a crafter who knows the bolt
local function treeSetup(harness)
    local addon = harness.addon()
    local board = addon.Orders.New(function() return harness.clock end, {})
    addon.Store.PutCatalog({
        [3873] = { name = "Shirt", produces = SHIRT, reagents = { { itemID = BOLT, count = 1 }, { itemID = THREAD, count = 1 } } },
        [3865] = { name = "Bolt of Mageweave", produces = BOLT, reagents = { { itemID = CLOTH, count = 5 } } },
    })
    addon.Store.PutCharacter(harness.character("Crafter-R", 1, { 3865, 3873 }))
    local job = addon.MailQueue.JobForOrder(addon.Store, board:Create("Me-R", 3873, 5), "mats", "Crafter-R", "Me-R")
    return addon, job
end

local function keys(lines)
    local list = {}
    for _, line in ipairs(lines) do list[#list + 1] = line.key .. "=" .. line.count end
    return table.concat(list, " ")
end

return {
    ["mail compose: a reagent mail recommends its reagents (capped by the bags), the item is offered apart"] = function(harness)
        local addon, board = setup(harness)
        local job = addon.MailQueue.JobForOrder(addon.Store, board:Create("Me-R", 100, 3), "mats", "Crafter-R", "Me-R")
        local entries = addon.Model.ComposeEntries(addon.Store, job, { [2840] = 10, [2589] = 1 })
        local selection = addon.Model.ComposeDefaultSelection(entries)
        local view = addon.Model.ComposeView(entries, selection, function(itemID) return "I" .. itemID end, {})
        harness.equal(keys(view.send), "mats:2589=1 mats:2840=6", "6 bars needed (10 in bags), 1 of 3 cloth there")
        harness.equal(#view.mats, 0)
        harness.equal(keys(view.crafted), "crafted:5000=0", "not in the bags: offered, nothing to send")
        harness.equal(view.items[2840], 6); harness.equal(view.items[2589], 1)
    end,

    ["mail compose: an item mail recommends the crafted item; reagents stay in their section"] = function(harness)
        local addon, board = setup(harness)
        local job = addon.MailQueue.JobForOrder(addon.Store, board:Create("Req-R", 100, 2), "item", "Req-R", "Me-R")
        local entries = addon.Model.ComposeEntries(addon.Store, job, { [5000] = 2, [2840] = 1 })
        local view = addon.Model.ComposeView(entries, addon.Model.ComposeDefaultSelection(entries), nil, {})
        harness.equal(keys(view.send), "crafted:5000=2")
        harness.equal(keys(view.mats), "mats:2840=1 mats:2589=0")
    end,

    ["mail compose: a click moves an entry out of and back into Items to send; nothing in bags cannot go"] = function(harness)
        local addon, board = setup(harness)
        local job = addon.MailQueue.JobForOrder(addon.Store, board:Create("Me-R", 100, 1), "mats", "Crafter-R", "Me-R")
        local entries = addon.Model.ComposeEntries(addon.Store, job, { [2840] = 2 })
        local selection = addon.Model.ComposeDefaultSelection(entries)
        harness.equal(addon.Model.ComposeToggle(entries, selection, "mats:2840"), true)
        harness.equal(next(selection), nil, "Items to send is empty: the button offers an empty mail")
        harness.equal(addon.Model.ComposeToggle(entries, selection, "mats:2840"), true)
        harness.equal(selection["mats:2840"], 2)
        harness.equal(addon.Model.ComposeToggle(entries, selection, "mats:2589"), false, "no cloth in the bags")
    end,

    ["mail compose: shift-click on a bag stack adds it, up to what the bags hold"] = function(harness)
        local addon, board = setup(harness)
        local job = addon.MailQueue.JobForOrder(addon.Store, board:Create("Me-R", 100, 1), "mats", "Crafter-R", "Me-R")
        local counts = { [2840] = 2, [7777] = 30 }
        local entries = addon.Model.ComposeEntries(addon.Store, job, counts)
        local selection = {}
        harness.equal(addon.Model.ComposeAddFromBags(entries, selection, 7777, 20, 30), "other:7777")
        harness.equal(addon.Model.ComposeAddFromBags(entries, selection, 7777, 20, 30), "other:7777")
        harness.equal(selection["other:7777"], 30, "capped by the bags")
        harness.equal(addon.Model.ComposeAddFromBags(entries, selection, 2840, 2, 2), "mats:2840", "an order item counts toward its entry")
        harness.equal(addon.Model.ComposeAddFromBags(entries, selection, 9999, 1, 0), nil, "not in the bags")
        local view = addon.Model.ComposeView(entries, selection, function() return "x|cffff0000y" end, counts)
        harness.equal(keys(view.send), "mats:2840=2 other:7777=30")
        harness.equal(view.send[2].name, "x||cffff0000y", "names are escaped")
        harness.equal(addon.Model.ComposeToggle(entries, selection, "other:7777"), true)
        harness.equal(selection["other:7777"], nil, "a bag item leaves the mail on click")
    end,

    ["mail compose: have/need reads 0/16, green when complete, yellow for a part, grey for none"] = function(harness)
        local addon = harness.addon()
        harness.equal(addon.Model.ComposeCountText(0, 16), "|cff8080800/16|r")
        harness.equal(addon.Model.ComposeCountText(4, 16), "|cffffd1004/16|r")
        harness.equal(addon.Model.ComposeCountText(16, 16), "|cff33ff3316/16|r")
        harness.equal(addon.Model.ComposeCountText(30, 16), "|cff33ff3330/16|r", "more in the bags than needed")
    end,

    ["mail compose: prices value each stack and sum the mail; a line without price is counted apart"] = function(harness)
        local addon, board = setup(harness)
        local job = addon.MailQueue.JobForOrder(addon.Store, board:Create("Me-R", 100, 3), "mats", "Crafter-R", "Me-R")
        local counts = { [2840] = 10, [2589] = 1, [7777] = 4 }
        local entries = addon.Model.ComposeEntries(addon.Store, job, counts)
        local selection = addon.Model.ComposeDefaultSelection(entries)
        addon.Model.ComposeAddFromBags(entries, selection, 7777, 4, 4)
        local prices = { [2840] = 150, [5000] = 25000 }
        local view = addon.Model.ComposeView(entries, selection, nil, counts, function(itemID) return prices[itemID] end)
        local byKey = {}
        for _, section in ipairs({ view.send, view.mats, view.crafted }) do
            for _, line in ipairs(section) do byKey[line.key] = line end
        end
        harness.equal(byKey["mats:2840"].value, 900, "6 bars in the mail x 1s 50c")
        harness.equal(byKey["mats:2589"].value, nil, "no price")
        harness.equal(byKey["crafted:5000"].value, 75000, "not in the mail: the order's 3 x 2g 50s")
        harness.equal(view.mailValue, 900)
        harness.equal(view.unpriced, 2, "the cloth and the bag item have no price")
        harness.equal(view.priced, true)
        local plain = addon.Model.ComposeView(entries, selection, nil, counts)
        harness.equal(plain.priced, false); harness.equal(plain.unpriced, 0); harness.equal(plain.send[1].value, nil, "no price source")
    end,

    ["mail compose: money reads 12g 30s 5c without zero units"] = function(harness)
        local addon = harness.addon()
        local function plain(copper) return (addon.Model.MoneyText(copper):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
        harness.equal(plain(123005), "12g 30s 5c")
        harness.equal(plain(3005), "30s 5c")
        harness.equal(plain(7), "7c")
        harness.equal(plain(0), "0c")
        harness.equal(plain(10000), "1g")
        harness.equal(plain(10005), "1g 5c")
        harness.equal(plain(987654321012), "98765432g 10s 12c", "large values stay exact")
    end,

    ["reagent tree: the crafter's recipe wins, else the lowest id; an item nobody makes has none"] = function(harness)
        local addon = treeSetup(harness)
        addon.Store.PutCatalog({ [3800] = { name = "Other Bolt", produces = BOLT, reagents = { { itemID = CLOTH, count = 6 } } } })
        harness.equal(addon.Model.RecipeForItem(addon.Store, BOLT), 3800, "lowest id without a crafter")
        harness.equal(addon.Model.RecipeForItem(addon.Store, BOLT, "Crafter-R"), 3865, "the crafter knows 3865")
        harness.equal(addon.Model.RecipeForItem(addon.Store, THREAD), nil)
    end,

    ["reagent tree: expand shows the reagents for what is missing, the bags' part goes into the mail"] = function(harness)
        local addon, job = treeSetup(harness)
        local entries = addon.Model.ComposeEntries(addon.Store, job, { [BOLT] = 2, [CLOTH] = 30 })
        local selection = addon.Model.ComposeDefaultSelection(entries)
        harness.equal(entries[1].expandable, true, "a known recipe makes the bolt")
        harness.equal(entries[2].expandable, false, "nobody makes the thread")
        harness.equal(addon.Model.ComposeExpand(addon.Store, job, entries, selection, "mats:" .. BOLT, { [BOLT] = 2, [CLOTH] = 30 }), true)
        local child = entries[2]
        harness.equal(child.key, "mats:" .. BOLT .. ">" .. CLOTH, "the child sits right under its parent")
        harness.equal(child.need, 15, "3 bolts missing x 5 cloth")
        harness.equal(child.depth, 1)
        harness.equal(selection[child.key], 15)
        harness.equal(table.concat(child.path, ","), CLOTH .. "," .. BOLT .. "," .. SHIRT)
        harness.equal(addon.Model.ComposeExpand(addon.Store, job, entries, selection, "mats:" .. BOLT), false, "already open")
        local view = addon.Model.ComposeView(entries, selection, nil, {})
        harness.equal(view.items[BOLT], 2); harness.equal(view.items[CLOTH], 15)
    end,

    ["reagent tree: a parent fully in the bags breaks down into its full need"] = function(harness)
        local addon, job = treeSetup(harness)
        local entries = addon.Model.ComposeEntries(addon.Store, job, { [BOLT] = 5 })
        local selection = addon.Model.ComposeDefaultSelection(entries)
        addon.Model.ComposeExpand(addon.Store, job, entries, selection, "mats:" .. BOLT)
        harness.equal(entries[2].need, 25)
        harness.equal(selection[entries[2].key], nil, "no cloth in the bags")
    end,

    ["reagent tree: collapse drops every level under the line and its selection"] = function(harness)
        local addon, job = treeSetup(harness)
        addon.Store.PutCatalog({ [9100] = { name = "Spin Cloth", produces = CLOTH, reagents = { { itemID = WOOL, count = 2 } } } })
        local entries = addon.Model.ComposeEntries(addon.Store, job, { [CLOTH] = 10, [WOOL] = 4 })
        local selection = addon.Model.ComposeDefaultSelection(entries)
        addon.Model.ComposeExpand(addon.Store, job, entries, selection, "mats:" .. BOLT, { [CLOTH] = 10, [WOOL] = 4 })
        local clothKey = "mats:" .. BOLT .. ">" .. CLOTH
        harness.equal(addon.Model.ComposeExpand(addon.Store, job, entries, selection, clothKey, { [CLOTH] = 10, [WOOL] = 4 }), true, "a second level")
        harness.equal(entries[3].need, 30, "25 cloth needed, 10 in the bags: 15 crafts x 2 wool")
        harness.equal(selection[clothKey .. ">" .. WOOL], 4)
        harness.equal(addon.Model.ComposeCollapse(entries, selection, "mats:" .. BOLT), true)
        harness.equal(#entries, 3, "bolt, thread, shirt")
        harness.equal(selection[clothKey], nil); harness.equal(selection[clothKey .. ">" .. WOOL], nil)
        harness.equal(entries[1].expanded, false)
    end,

    ["reagent tree: a recipe loop stops expanding"] = function(harness)
        local addon, job = treeSetup(harness)
        addon.Store.PutCatalog({ [9200] = { name = "Unweave", produces = CLOTH, reagents = { { itemID = BOLT, count = 1 } } } })
        local entries = addon.Model.ComposeEntries(addon.Store, job, {})
        local selection = {}
        addon.Model.ComposeExpand(addon.Store, job, entries, selection, "mats:" .. BOLT)
        local clothKey = "mats:" .. BOLT .. ">" .. CLOTH
        harness.equal(entries[2].key, clothKey)
        harness.equal(entries[2].expandable, false, "cloth would break down into the bolt again")
        harness.equal(addon.Model.ComposeExpand(addon.Store, job, entries, selection, clothKey), false)
    end,

    ["reagent tree: the same item on two lines never exceeds the bags"] = function(harness)
        local addon = treeSetup(harness)
        addon.Store.PutCatalog({ [600] = { name = "Padded Thing", produces = 6000, reagents = { { itemID = BOLT, count = 1 }, { itemID = CLOTH, count = 10 } } } })
        local board = addon.Orders.New(function() return harness.clock end, {})
        local job = addon.MailQueue.JobForOrder(addon.Store, board:Create("Me-R", 600, 1), "mats", "Crafter-R", "Me-R")
        local entries = addon.Model.ComposeEntries(addon.Store, job, { [CLOTH] = 12 })
        local selection = addon.Model.ComposeDefaultSelection(entries)
        harness.equal(selection["mats:" .. CLOTH], 10)
        addon.Model.ComposeExpand(addon.Store, job, entries, selection, "mats:" .. BOLT, { [CLOTH] = 12 })
        local childKey = "mats:" .. BOLT .. ">" .. CLOTH
        harness.equal(selection[childKey], 2, "only 2 cloth left in the bags")
        addon.Model.ComposeToggle(entries, selection, childKey)
        addon.Model.ComposeToggle(entries, selection, childKey)
        local view = addon.Model.ComposeView(entries, selection, nil, { [CLOTH] = 12 })
        harness.equal(view.items[CLOTH], 12, "capped by the bags over both lines")
    end,
}
