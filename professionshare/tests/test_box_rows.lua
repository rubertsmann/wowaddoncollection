-- BoxRows: what the lockbox list and job window show

local DAY = 86400
local function names(itemID) return ({ [4634] = "Iron Lockbox", [858] = "Healing Potion" })[itemID] end

return {
    ["box rows: a row per job with the other party, state, boxes and the buttons it offers"] = function(harness)
        local addon = harness.addon()
        local jobs = addon.BoxJobs.New(function() return harness.clock end, {})
        local job = jobs:Create("Sam-R", "Rog-R", { [4634] = 2 })
        local rows = addon.BoxRows.Build({ job }, "Sam-R", harness.clock, names)
        harness.equal(rows[1].other, "Rog-R"); harness.equal(rows[1].stateText, "Sent")
        harness.equal(rows[1].boxesText, "2x Iron Lockbox"); harness.equal(rows[1].canCancel, false)
        rows = addon.BoxRows.Build({ job }, "Sam-R", harness.clock + 7 * DAY, names)
        harness.truthy(rows[1].noProgress); harness.truthy(rows[1].canCancel)
        jobs:AddEvent(job.id, "taken", "Rog-R")
        jobs:RecordUnlock(job.id, "Rog-R", 4634)
        rows = addon.BoxRows.Build({ job }, "Rog-R", harness.clock, names)
        harness.equal(rows[1].stateText, "Unlocking 1/2"); harness.equal(rows[1].other, "Sam-R")
        harness.truthy(rows[1].canReturnUnopened); harness.equal(rows[1].canCancel, false)
    end,

    ["box rows: the arrow follows the boxes, out to the rogue and back; slots split unlocked from locked"] = function(harness)
        local addon = harness.addon()
        local jobs = addon.BoxJobs.New(function() return harness.clock end, {})
        local job = jobs:Create("Sam-R", "Rog-R", { [4634] = 2, [4633] = 1 })
        local sender = addon.BoxRows.Build({ job }, "Sam-R", harness.clock, names)[1]
        local rogue = addon.BoxRows.Build({ job }, "Rog-R", harness.clock, names)[1]
        harness.equal(sender.direction, "out"); harness.equal(rogue.direction, "in")
        harness.equal(#sender.slots, 2); harness.equal(sender.slots[1].itemID, 4633); harness.equal(sender.slots[2].count, 2)
        harness.equal(sender.slots[1].locked, true)
        jobs:AddEvent(job.id, "taken", "Rog-R")
        jobs:RecordUnlock(job.id, "Rog-R", 4634)
        rogue = addon.BoxRows.Build({ job }, "Rog-R", harness.clock, names)[1]
        harness.equal(#rogue.slots, 3)
        harness.equal(rogue.slots[2].itemID, 4634); harness.equal(rogue.slots[2].count, 1); harness.equal(rogue.slots[2].locked, false)
        harness.equal(rogue.slots[3].itemID, 4634); harness.equal(rogue.slots[3].locked, true)
        jobs:RecordUnlock(job.id, "Rog-R", 4634)
        jobs:RecordUnlock(job.id, "Rog-R", 4633)
        sender = addon.BoxRows.Build({ job }, "Sam-R", harness.clock, names)[1]
        rogue = addon.BoxRows.Build({ job }, "Rog-R", harness.clock, names)[1]
        harness.equal(sender.direction, "in"); harness.equal(rogue.direction, "out")
        harness.equal(#rogue.slots, 2); harness.equal(rogue.slots[2].count, 2); harness.equal(rogue.slots[2].locked, false)
    end,

    ["box rows: the history lists events and unlocked boxes in time order; an older client's opened box with its loot"] = function(harness)
        local addon = harness.addon()
        local jobs = addon.BoxJobs.New(function() return harness.clock end, {})
        local job = jobs:Create("Sam-R", "Rog-R", { [4634] = 2 })
        harness.clock = harness.clock + 5; jobs:AddEvent(job.id, "taken", "Rog-R")
        harness.clock = harness.clock + 5; jobs:RecordUnlock(job.id, "Rog-R", 4634)
        harness.clock = harness.clock + 5; jobs:RecordUnlock(job.id, "Rog-R", 4634)
        local history = addon.BoxRows.History(job, names)
        harness.equal(#history, 4)
        harness.equal(history[1].text, "sent the lockboxes"); harness.equal(history[2].who, "Rog-R")
        harness.equal(history[3].text, "unlocked Iron Lockbox"); harness.equal(history[4].text, "unlocked Iron Lockbox")
        job.lt[2].i, job.lt[2].c = { 858, 2 }, 12345
        harness.equal(addon.BoxRows.History(job, names)[4].text, "opened Iron Lockbox: 2x Healing Potion, 1g 23s 45c")
    end,

    ["box rows: the rogue's count holds the jobs waiting for them, until the return went out"] = function(harness)
        local addon = harness.addon()
        local jobs = addon.BoxJobs.New(function() return harness.clock end, {})
        local waiting = jobs:Create("Sam-R", "Rog-R", { [4634] = 1 })
        local other = jobs:Create("Sam-R", "Eve-R", { [4634] = 1 })
        local mine = jobs:Create("Rog-R", "Eve-R", { [4634] = 1 })
        local all = { waiting, other, mine }
        harness.equal(addon.BoxRows.RogueTodo(all, "Rog-R"), 1, "only jobs where I am the rogue")
        jobs:AddEvent(waiting.id, "taken", "Rog-R"); jobs:RecordUnlock(waiting.id, "Rog-R", 4634)
        harness.equal(addon.BoxRows.RogueTodo(all, "Rog-R"), 1, "unlocked: the return mail still waits")
        jobs:AddEvent(waiting.id, "returned", "Rog-R")
        harness.equal(addon.BoxRows.RogueTodo(all, "Rog-R"), 0)
        local ui = {}
        harness.equal(addon.BoxRows.NotifyOn(ui), false, "the counts are off by default")
        harness.equal(addon.BoxRows.NotifyOn({ boxNotify = false }), false)
        addon.BoxRows.SetNotify(ui, true); harness.truthy(addon.BoxRows.NotifyOn(ui)); harness.equal(ui.boxNotify, true)
        addon.BoxRows.SetNotify(ui, false); harness.equal(addon.BoxRows.NotifyOn(ui), false); harness.equal(ui.boxNotify, nil)
    end,

    ["box rows: money and time texts"] = function(harness)
        local addon = harness.addon()
        harness.equal(addon.BoxRows.MoneyText(0), "0c"); harness.equal(addon.BoxRows.MoneyText(10203), "1g 2s 3c")
        harness.equal(addon.BoxRows.MoneyText(500), "5s")
        harness.equal(addon.BoxRows.AgoText(3 * DAY + 5), "3 days ago"); harness.equal(addon.BoxRows.AgoText(10), "just now")
        harness.equal(addon.BoxRows.AgoText(DAY + 5), "1 day ago")
    end,

    ["box rows: the rogue's row button goes Unlock (n), then Create mail, then Send, then nothing"] = function(harness)
        local addon = harness.addon()
        local jobs = addon.BoxJobs.New(function() return harness.clock end, {})
        local job = jobs:Create("Sam-R", "Rog-R", { [4634] = 2 })
        local Action = addon.BoxRows.RogueAction
        harness.equal(Action(job, nil, nil), nil, "boxes still in the mailbox")
        jobs:AddEvent(job.id, "taken", "Rog-R")
        local action = Action(job, nil, nil)
        harness.equal(action.kind, "unlock"); harness.equal(action.left, 2)
        jobs:RecordUnlock(job.id, "Rog-R", 4634)
        harness.equal(Action(job, nil, nil).left, 1)
        jobs:RecordUnlock(job.id, "Rog-R", 4634)
        harness.equal(Action(job, nil, nil), nil, "return mail not planned yet")
        local returnMail = { id = job.id .. ":boxret" }
        harness.equal(Action(job, returnMail, nil).kind, "fill")
        harness.equal(Action(job, returnMail, "filling").kind, "filling")
        harness.equal(Action(job, returnMail, "ready").kind, "send")
        returnMail.closed = true
        harness.equal(Action(job, returnMail, nil), nil, "sent")
        jobs:AddEvent(job.id, "returned", "Rog-R")
        harness.equal(Action(job, { id = "x" }, nil), nil)
    end,
}
