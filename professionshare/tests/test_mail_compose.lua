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
}
