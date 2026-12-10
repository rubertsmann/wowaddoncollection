-- Lockbox mails in the mail queue: the boxes to the rogue, pickups (taken, done), untagged mails adopted, return
-- mails planned (all opened, given up, timed out), the timeout setting

local DAY = 86400

local function setup(harness)
    local addon = harness.addon()
    local boxes = addon.BoxJobs.New(function() return harness.clock end, {})
    local queue = addon.MailQueue.New({}, "Rog-R", function() return harness.clock end)
    return addon, boxes, queue
end

return {
    ["box mail: the queue job carries the boxes, its tag finds the job once it was created with the same id"] = function(harness)
        local addon, boxes = setup(harness)
        local jobID = addon.MailQueue.NewBoxJobID("Sam-R", harness.clock)
        local mailJob = addon.MailQueue.BoxMailJob(jobID, "Rog-R", { [4634] = 2, [4633] = 1 }, "Lockboxes", harness.clock)
        harness.equal(mailJob.mode, "box"); harness.equal(mailJob.qty, 3); harness.equal(mailJob.recipeID, 4633)
        harness.equal(addon.MailQueue.BoxMailJob(jobID, "Rog-R", { [4634] = 13 }, "x", 1), nil)
        harness.equal(boxes:FindByTag(addon.MailQueue.Tag(jobID, "box")), nil, "no job before the mail went out")
        local job = boxes:Create("Sam-R", "Rog-R", mailJob.items, jobID)
        harness.equal(job.id, jobID)
        local found, mode = boxes:FindByTag(addon.MailQueue.Tag(jobID, "box"))
        harness.equal(found.id, jobID); harness.equal(mode, "box")
        harness.equal(boxes:Create("Sam-R", "Rog-R", mailJob.items, jobID), nil, "an id is used once")
    end,

    ["box mail: a box or return job survives the saved-data check"] = function(harness)
        local addon = harness.addon()
        local mailJob = addon.MailQueue.BoxMailJob("Sam-R:1:1", "Rog-R", { [4634] = 1 }, "Lockboxes", 1)
        local saved = { mailQueue = { ["Sam-R"] = { mailJob } } }
        harness.equal(addon.MailQueue.SanitizePersisted(saved), 0)
        harness.equal(saved.mailQueue["Sam-R"][1].mode, "box")
    end,

    ["box mail: the rogue taking the boxes writes taken once; the sender taking the return mail writes done"] = function(harness)
        local addon, boxes = setup(harness)
        local job = boxes:Create("Sam-R", "Rog-R", { [4634] = 1 })
        local pickup = { tag = addon.MailQueue.Tag(job.id, "box"), sender = "Sam-R", items = { [4634] = 1 } }
        harness.equal(addon.MailQueue.ApplyBoxPickup(boxes, pickup, "Eve-R"), nil, "not my job")
        local found, changed = addon.MailQueue.ApplyBoxPickup(boxes, pickup, "Rog-R")
        harness.equal(found.id, job.id); harness.truthy(changed)
        harness.equal(select(2, addon.MailQueue.ApplyBoxPickup(boxes, pickup, "Rog-R")), false)
        harness.equal((addon.BoxJobs.State(job)), "taken")
        local back = { tag = addon.MailQueue.Tag(job.id, "boxret"), sender = "Rog-R", items = { [858] = 1 } }
        harness.equal(addon.MailQueue.ApplyBoxPickup(boxes, back, "Rog-R"), nil, "the rogue does not take the return mail")
        harness.truthy(select(2, addon.MailQueue.ApplyBoxPickup(boxes, back, "Sam-R")))
        harness.equal((addon.BoxJobs.State(job)), "done")
    end,

    ["box mail: untagged mails with lockboxes are summed by sender and adopted when taken"] = function(harness)
        local addon, boxes = setup(harness)
        local mails = {
            { subject = "boxes", sender = "Sam-R", items = { [4634] = 1, [2589] = 5 } },
            { subject = "more", sender = "Sam-R", items = { [4633] = 1 } },
            { subject = "tagged [#abc123]", sender = "Sam-R", items = { [4634] = 1 } },
            { subject = "back", sender = "Ann-R", returned = true, items = { [4634] = 1 } },
            { subject = "cloth", sender = "Ann-R", items = { [2589] = 1 } },
        }
        local totals = addon.MailQueue.UntaggedBoxTotals(mails)
        local only = totals["~Sam-R\0Sam-R"]
        harness.truthy(only); harness.equal(only.items[4634], 1); harness.equal(only.items[4633], 1); harness.equal(only.items[2589], nil)
        harness.equal(addon.Utility.Count(totals), 1)
        harness.equal(addon.MailQueue.TakeKey(mails[1]), "~Sam-R")
        harness.equal(addon.MailQueue.TakeKey(mails[3]), "abc123")
        harness.equal(addon.MailQueue.TakeKey(mails[5]), nil)
        local adopted = addon.MailQueue.AdoptBoxPickup(boxes, { tag = "~Sam-R", sender = "Sam-R", items = { [4634] = 1, [2589] = 5 } }, "Rog-R")
        harness.truthy(adopted); harness.equal(adopted.s, "Sam-R"); harness.equal(#adopted.bx, 2)
        harness.equal(addon.MailQueue.AdoptBoxPickup(boxes, { tag = "~Rog-R", sender = "Rog-R", items = { [4634] = 1 } }, "Rog-R"), nil)
        harness.equal(addon.MailQueue.AdoptBoxPickup(boxes, { tag = "~Sam-R", sender = "Sam-R", items = { [2589] = 1 } }, "Rog-R"), nil)
    end,

    ["box mail: a job with every box unlocked gets its return mail with the boxes"] = function(harness)
        local addon, boxes, queue = setup(harness)
        local job = boxes:Create("Sam-R", "Rog-R", { [4634] = 2 })
        boxes:AddEvent(job.id, "taken", "Rog-R")
        boxes:RecordUnlock(job.id, "Rog-R", 4634)
        harness.equal((queue:SyncBoxes(boxes, "Rog-R", "recommend", 7, harness.clock, "Lockboxes")), false, "one box still locked")
        boxes:RecordUnlock(job.id, "Rog-R", 4634)
        local changed, gaveUp = queue:SyncBoxes(boxes, "Rog-R", "recommend", 7, harness.clock, "Lockboxes")
        harness.truthy(changed); harness.equal(#gaveUp, 0)
        local returnJob = queue:Get(job.id .. ":boxret")
        harness.equal(returnJob.recipient, "Sam-R"); harness.equal(returnJob.items[4634], 2); harness.equal(returnJob.qty, 2)
        harness.equal((queue:SyncBoxes(boxes, "Rog-R", "recommend", 7, harness.clock, "Lockboxes")), false, "planned once")
    end,

    ["box mail: giving up plans every box of the job, the unlocked and the locked ones"] = function(harness)
        local addon, boxes, queue = setup(harness)
        local job = boxes:Create("Sam-R", "Rog-R", { [4634] = 1, [4638] = 1 })
        boxes:AddEvent(job.id, "taken", "Rog-R")
        boxes:RecordUnlock(job.id, "Rog-R", 4634)
        boxes:AddEvent(job.id, "unopened", "Rog-R")
        queue:SyncBoxes(boxes, "Rog-R", "off", 7, harness.clock, "Lockboxes")
        local returnJob = queue:Get(job.id .. ":boxret")
        harness.equal(returnJob.items[4638], 1); harness.equal(returnJob.items[4634], 1)
    end,

    ["box mail: timeout: auto plans the return and reports it given up, off does neither"] = function(harness)
        local addon, boxes, queue = setup(harness)
        local job = boxes:Create("Sam-R", "Rog-R", { [4634] = 1 })
        boxes:AddEvent(job.id, "taken", "Rog-R")
        local later = harness.clock + 7 * DAY
        harness.equal(addon.BoxJobs.TimedOut(job, later - 1, 7), false)
        harness.equal(addon.BoxJobs.TimedOut(job, later, 7), true)
        harness.equal((queue:SyncBoxes(boxes, "Rog-R", "recommend", 7, later, "Lockboxes")), false)
        harness.equal((queue:SyncBoxes(boxes, "Rog-R", "off", 7, later, "Lockboxes")), false)
        local changed, gaveUp = queue:SyncBoxes(boxes, "Rog-R", "auto", 7, later, "Lockboxes")
        harness.truthy(changed); harness.equal(gaveUp[1], job.id)
        harness.equal(queue:Get(job.id .. ":boxret").items[4634], 1)
        harness.equal((queue:SyncBoxes(boxes, "Rog-R", "auto", 7, later, "Lockboxes")), false, "planned once")
    end,

    ["box mail: a sent return mail leaves the queue once its job is done"] = function(harness)
        local addon, boxes, queue = setup(harness)
        local job = boxes:Create("Sam-R", "Rog-R", { [4634] = 1 })
        boxes:AddEvent(job.id, "taken", "Rog-R")
        boxes:RecordUnlock(job.id, "Rog-R", 4634)
        queue:SyncBoxes(boxes, "Rog-R", "recommend", 7, harness.clock, "Lockboxes")
        queue:Close(job.id .. ":boxret", "sent")
        boxes:AddEvent(job.id, "returned", "Rog-R")
        queue:SyncBoxes(boxes, "Rog-R", "recommend", 7, harness.clock, "Lockboxes")
        harness.truthy(queue:Get(job.id .. ":boxret"), "kept (greyed) until the sender took it")
        boxes:AddEvent(job.id, "done", "Sam-R")
        queue:SyncBoxes(boxes, "Rog-R", "recommend", 7, harness.clock, "Lockboxes")
        harness.equal(queue:Get(job.id .. ":boxret"), nil)
    end,

    ["box mail: the timeout setting defaults to off after 7 days and keeps only valid values"] = function(harness)
        local addon = harness.addon()
        local ui = {}
        local mode, days = addon.BoxJobs.TimeoutSetting(ui)
        harness.equal(mode, "off"); harness.equal(days, 7)
        addon.BoxJobs.SetTimeout(ui, "auto", 3)
        mode, days = addon.BoxJobs.TimeoutSetting(ui)
        harness.equal(mode, "auto"); harness.equal(days, 3)
        addon.BoxJobs.SetTimeout(ui, "bogus", 99)
        mode, days = addon.BoxJobs.TimeoutSetting(ui)
        harness.equal(mode, "auto"); harness.equal(days, 3)
        harness.equal((addon.BoxJobs.TimeoutSetting({ boxTimeoutMode = "x", boxTimeoutDays = 0 })), "off")
        addon.BoxJobs.SetTimeout(ui, "off", nil); harness.equal(ui.boxTimeoutMode, nil, "the default is not stored")
        addon.BoxJobs.SetTimeout(ui, "recommend", nil); harness.equal(ui.boxTimeoutMode, "recommend")
    end,

    ["box mail: a return mail attaches unlocked boxes before locked ones of the same kind"] = function(harness)
        local addon = harness.addon()
        local job = { items = { [4634] = 1 } }
        local stacks = { { bag = 0, slot = 1, itemID = 4634, count = 1, sealed = true },
            { bag = 2, slot = 5, itemID = 4634, count = 1 } }
        local plan = addon.MailQueue.Plan(job, stacks, 4, 12)
        harness.equal(#plan.actions, 1); harness.equal(plan.actions[1].bag, 2); harness.equal(plan.actions[1].slot, 5)
        plan = addon.MailQueue.Plan({ items = { [4634] = 2 } }, stacks, 4, 12)
        harness.equal(#plan.actions, 2); harness.equal(plan.actions[2].bag, 0)
    end,
}
