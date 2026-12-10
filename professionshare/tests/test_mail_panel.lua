-- Mailbox order panel: the queue planned from the orders (my request with a claimer -> mats, my claim -> the item),
-- closed jobs that stay visible, removed jobs that stay away, the crafter's "mats complete" confirmation, the offered
-- orders of others, and the send / empty mail / finish steps against a simulated mailbox.

local function setup(harness)
    local addon = harness.addon()
    local board = addon.Orders.New(function() return harness.clock end, {})
    addon.Store.PutCatalog({
        [100] = { name = "Copper Thing", produces = 5000, reagents = { { itemID = 2840, count = 2 }, { itemID = 2589, count = 1 } } },
        [300] = { name = "Bronze Thing", produces = 7000, reagents = { { itemID = 2841, count = 1 } } },
    })
    local queue = addon.MailQueue.New({}, "Me-R", function() return harness.clock end)
    return addon, board, queue
end

local function ids(jobs)
    local list = {}
    for _, job in ipairs(jobs) do list[#list + 1] = job.id end
    table.sort(list)
    return table.concat(list, " ")
end

return {
    ["mail panel: order mails on and lockboxes off by default, each switched on its own"] = function(harness)
        local addon = harness.addon()
        local Model = addon.Model
        harness.equal(Model.MailViewOn(nil, "orders"), true); harness.equal(Model.MailViewOn(nil, "boxes"), false)
        harness.equal(Model.MailViewOn({}, "orders"), true, "a fresh install shows the order mails")
        harness.equal(Model.MailViewOn({}, "boxes"), false, "a fresh install hides the lockboxes")
        harness.equal(Model.MailViewOn({ mailBoxes = "yes", mailOrders = 0 }, "boxes"), false, "garbage: lockboxes off")
        harness.equal(Model.MailViewOn({ mailBoxes = "yes", mailOrders = 0 }, "orders"), true, "garbage: order mails on")
        local ui = {}
        Model.SetMailViewOn(ui, "boxes", true); harness.equal(Model.MailViewOn(ui, "boxes"), true); harness.equal(ui.mailBoxes, true)
        harness.equal(Model.MailViewOn(ui, "orders"), true, "the lockboxes do not touch the order mails")
        Model.SetMailViewOn(ui, "orders", false); harness.equal(Model.MailViewOn(ui, "orders"), false); harness.equal(ui.mailOrders, false)
        harness.equal(Model.MailViewOn(ui, "boxes"), true, "the order mails do not touch the lockboxes")
        Model.SetMailViewOn(ui, "orders", true); harness.equal(ui.mailOrders, nil)
        Model.SetMailViewOn(ui, "boxes", false); harness.equal(ui.mailBoxes, nil)
        Model.SetMailViewOn(nil, "boxes", true)
        harness.equal(Model.BoxAutoTakeOn({}), false, "a fresh install leaves lockbox mails in the mailbox")
        harness.equal(Model.BoxAutoTakeOn({ boxAutoTake = false }), false)
        Model.SetBoxAutoTake(ui, true); harness.equal(Model.BoxAutoTakeOn(ui), true)
        Model.SetBoxAutoTake(ui, false); harness.equal(ui.boxAutoTake, nil)
    end,

    ["mail panel: my claimed request plans mats, my claim plans the item, nothing else"] = function(harness)
        local addon, board, queue = setup(harness)
        local mine = board:Create("Me-R", 100, 2)
        local unclaimed = board:Create("Me-R", 100, 1)
        harness.clock = harness.clock + 1
        board:Claim(mine.id, "Crafter-R")
        local theirs = board:Create("Req-R", 100, 1)
        board:Claim(theirs.id, "Me-R")
        board:Create("Other-R", 100, 1)
        harness.equal(queue:Sync(addon.Store, board, "Me-R"), true)
        harness.equal(ids(queue:List()), mine.id .. ":mats " .. theirs.id .. ":item")
        harness.equal(queue:Get(mine.id .. ":mats").recipient, "Crafter-R")
        harness.equal(queue:Get(mine.id .. ":mats").items[2840], 4)
        harness.equal(queue:Get(theirs.id .. ":item").recipient, "Req-R")
        harness.equal(queue:Get(unclaimed.id .. ":mats"), nil, "nobody claimed it: no recipient")
        harness.equal(queue:Sync(addon.Store, board, "Me-R"), false, "a second sync changes nothing")
    end,

    ["mail panel: a sent job stays closed until its order closes; a removed job is not planned again"] = function(harness)
        local addon, board, queue = setup(harness)
        local mine = board:Create("Me-R", 100, 1)
        board:Claim(mine.id, "Crafter-R")
        local other = board:Create("Me-R", 300, 1)
        board:Claim(other.id, "Crafter-R")
        queue:Sync(addon.Store, board, "Me-R")
        harness.equal(queue:ApplySent(mine.id .. ":mats", { [2840] = 2, [2589] = 1 }), false)
        queue:Close(other.id .. ":mats", "removed")
        queue:Sync(addon.Store, board, "Me-R")
        harness.equal(queue:Get(mine.id .. ":mats").closed, "sent")
        harness.equal(ids(queue:List()), mine.id .. ":mats", "removed is hidden")
        harness.equal(queue:Get(other.id .. ":mats").closed, "removed", "and not planned again")
        harness.clock = harness.clock + 1
        board:Close(mine.id, "Me-R", "done")
        board:Close(other.id, "Me-R", "cancelled")
        queue:Sync(addon.Store, board, "Me-R")
        harness.equal(#queue.jobs, 0, "closed orders take their jobs along")
    end,

    ["mail panel: a partly sent job keeps the rest; Finished closes it although items remain"] = function(harness)
        local addon, board, queue = setup(harness)
        local mine = board:Create("Me-R", 100, 3)
        board:Claim(mine.id, "Crafter-R")
        queue:Sync(addon.Store, board, "Me-R")
        local jobID = mine.id .. ":mats"
        harness.equal(queue:ApplySent(jobID, { [2840] = 4 }), true)
        harness.equal(queue:Get(jobID).items[2840], 2); harness.equal(queue:Get(jobID).items[2589], 3)
        harness.equal(queue:Close(jobID, "finished"), true)
        harness.equal(queue:Get(jobID).closed, "finished")
        harness.equal(queue:Close(jobID, "sent"), false, "a closed job is not closed again")
        harness.equal(queue:First(), nil)
    end,

    ["mail panel: the crafter's mats complete closes my reagent job and plans nothing more"] = function(harness)
        local addon, board, queue = setup(harness)
        local mine = board:Create("Me-R", 100, 1)
        board:Claim(mine.id, "Crafter-R")
        queue:Sync(addon.Store, board, "Me-R")
        board:RecordPickup(mine.id, { m = "mats", b = "Crafter-R", r = "Me-R" })
        harness.equal(addon.MailQueue.MatsConfirmedBy(board:Get(mine.id)), "Crafter-R")
        queue:Sync(addon.Store, board, "Me-R")
        harness.equal(queue:Get(mine.id .. ":mats").closed, "confirmed")
        local fresh = addon.MailQueue.New({}, "Me-R", function() return harness.clock end)
        fresh:Sync(addon.Store, board, "Me-R")
        harness.equal(#fresh.jobs, 0, "a confirmed order is not planned")
    end,

    ["mail panel: a confirmation by someone without a claim does not count"] = function(harness)
        local addon, board = setup(harness)
        local mine = board:Create("Me-R", 100, 1)
        board:Claim(mine.id, "Crafter-R")
        board:RecordPickup(mine.id, { m = "mats", b = "Stranger-R", r = "Me-R" })
        harness.equal(addon.MailQueue.MatsConfirmedBy(board:Get(mine.id)), nil)
        board:RecordPickup(mine.id, { m = "mats", b = "Crafter-R", r = "Me-R", i = { 2840, 2 } })
        harness.equal(addon.MailQueue.MatsConfirmedBy(board:Get(mine.id)), nil, "a pickup with items is no confirmation")
    end,

    ["mail panel: a planned reagent job follows the claim; a hand-added or partly sent one stays"] = function(harness)
        local addon, board, queue = setup(harness)
        local mine = board:Create("Me-R", 100, 1)
        board:Claim(mine.id, "Crafter-R")
        queue:Sync(addon.Store, board, "Me-R")
        harness.clock = harness.clock + 1
        board:Withdraw(mine.id, "Crafter-R")
        board:Claim(mine.id, "Second-R")
        queue:Sync(addon.Store, board, "Me-R")
        harness.equal(queue:Get(mine.id .. ":mats").recipient, "Second-R", "planned again for the new crafter")
        queue:ApplySent(mine.id .. ":mats", { [2840] = 1 })
        harness.clock = harness.clock + 1
        board:Withdraw(mine.id, "Second-R")
        queue:Sync(addon.Store, board, "Me-R")
        harness.equal(queue:Get(mine.id .. ":mats").recipient, "Second-R", "partly sent: kept")
    end,

    ["mail panel: several crafters -> the first one; SetRecipient switches an untouched job"] = function(harness)
        local addon, board, queue = setup(harness)
        local mine = board:Create("Me-R", 100, 1)
        board:Claim(mine.id, "Zed-R"); board:Claim(mine.id, "Abe-R")
        queue:Sync(addon.Store, board, "Me-R")
        local jobID = mine.id .. ":mats"
        harness.equal(queue:Get(jobID).recipient, "Abe-R")
        harness.equal(table.concat(addon.MailQueue.OtherClaimers(board, board:Get(mine.id), "Me-R"), " "), "Abe-R Zed-R")
        harness.equal(queue:SetRecipient(jobID, "Zed-R"), true)
        harness.equal(queue:Get(jobID).recipient, "Zed-R")
        queue:ApplySent(jobID, { [2840] = 1 })
        harness.equal(queue:SetRecipient(jobID, "Abe-R"), false, "partly sent: the recipient stays")
        harness.equal(queue:SetRecipient(jobID, "bad|name"), false)
    end,

    ["mail panel: offered orders are the ones I can craft, all live ones with show all"] = function(harness)
        local addon, board, queue = setup(harness)
        addon.Store.db.me = "Me-R"
        addon.Store.PutCharacter({ name = "Me-R", rev = 1, professions = { [164] = { name = "Blacksmithing", rank = 100, recipes = { [100] = true } } } })
        local canCraft = board:Create("Req-R", 100, 1)
        local cannot = board:Create("Req-R", 300, 1)
        board:Create("Me-R", 100, 1)
        local claimed = board:Create("Req-R", 100, 2)
        board:Claim(claimed.id, "Me-R")
        queue:Sync(addon.Store, board, "Me-R")
        harness.equal(ids(queue:Candidates(addon.Store, board, "Me-R", false)), canCraft.id .. ":item")
        harness.equal(ids(queue:Candidates(addon.Store, board, "Me-R", true)), ids({ { id = canCraft.id .. ":item" }, { id = cannot.id .. ":item" } }))
        harness.equal(#queue.jobs, 1, "offers are not stored")
    end,

    ["mail panel: a saved closed job with no items loads; a bad close kind is dropped"] = function(harness)
        local addon = setup(harness)
        local saved = { mailQueue = { ["Me-R"] = {
            { id = "Req-R:1:1:mats", orderID = "Req-R:1:1", mode = "mats", recipient = "A-R", recipeID = 100, qty = 1,
                label = "X", items = {}, closed = "sent", partial = true, auto = true },
            { id = "Req-R:1:2:mats", orderID = "Req-R:1:2", mode = "mats", recipient = "A-R", recipeID = 100, qty = 1,
                label = "X", items = {}, closed = "weird" },
        } } }
        harness.equal(addon.MailQueue.SanitizePersisted(saved), 1)
        local job = saved.mailQueue["Me-R"][1]
        harness.equal(job.closed, "sent"); harness.equal(job.partial, true); harness.equal(job.auto, true)
    end,

    ["mail panel: the filter defaults to all on but All orders; each box hides its rows"] = function(harness)
        local addon = setup(harness)
        local Model = addon.Model
        local filter = Model.MailPanelFilter(nil)
        harness.equal(filter.mine, true); harness.equal(filter.claimed, true); harness.equal(filter.can, true)
        harness.equal(filter.sent, true); harness.equal(filter.all, false)
        harness.equal(Model.MailPanelFilter({ mine = false, all = "yes" }).mine, false)
        harness.equal(Model.MailPanelFilter({ all = "yes" }).all, false, "a bad saved value takes the default")
        local jobs = { { id = "a:mats", mode = "mats" }, { id = "b:item", mode = "item" }, { id = "c:mats", mode = "mats", closed = "sent" } }
        local offers = { { id = "d:item", mode = "item" } }
        harness.equal(ids((Model.MailPanelJobs(jobs, offers, filter))), "a:mats b:item c:mats d:item")
        local listed = Model.MailPanelJobs(jobs, offers, filter)
        harness.equal(listed[1].id .. " " .. listed[3].id .. " " .. listed[4].id, "a:mats d:item c:mats", "open, offers, closed")
        harness.equal(ids((Model.MailPanelJobs(jobs, offers, Model.MailPanelFilter({ mine = false })))), "b:item d:item")
        harness.equal(ids((Model.MailPanelJobs(jobs, offers, Model.MailPanelFilter({ claimed = false, sent = false })))), "a:mats d:item")
        harness.equal(ids((Model.MailPanelJobs(jobs, offers, Model.MailPanelFilter({ can = false })))), "a:mats b:item c:mats")
    end,
}
