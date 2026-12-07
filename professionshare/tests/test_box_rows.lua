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
        jobs:RecordLoot(job.id, "Rog-R", 4634, { [858] = 1 }, 12345)
        rows = addon.BoxRows.Build({ job }, "Rog-R", harness.clock, names)
        harness.equal(rows[1].stateText, "Opening 1/2"); harness.equal(rows[1].other, "Sam-R")
        harness.truthy(rows[1].canReturnUnopened); harness.equal(rows[1].canCancel, false)
    end,

    ["box rows: the arrow and slots follow what moves: boxes out to the rogue, then the loot back"] = function(harness)
        local addon = harness.addon()
        local jobs = addon.BoxJobs.New(function() return harness.clock end, {})
        local job = jobs:Create("Sam-R", "Rog-R", { [4634] = 2, [4633] = 1 })
        local sender = addon.BoxRows.Build({ job }, "Sam-R", harness.clock, names)[1]
        local rogue = addon.BoxRows.Build({ job }, "Rog-R", harness.clock, names)[1]
        harness.equal(sender.direction, "out"); harness.equal(rogue.direction, "in")
        harness.equal(#sender.slots, 2); harness.equal(sender.slots[1].itemID, 4633); harness.equal(sender.slots[2].count, 2)
        jobs:AddEvent(job.id, "taken", "Rog-R")
        jobs:RecordLoot(job.id, "Rog-R", 4634, { [858] = 2 }, 300)
        jobs:RecordLoot(job.id, "Rog-R", 4634, { [858] = 1 }, 200)
        jobs:RecordLoot(job.id, "Rog-R", 4633, nil, 100)
        sender = addon.BoxRows.Build({ job }, "Sam-R", harness.clock, names)[1]
        rogue = addon.BoxRows.Build({ job }, "Rog-R", harness.clock, names)[1]
        harness.equal(sender.direction, "in"); harness.equal(rogue.direction, "out")
        harness.equal(#rogue.slots, 1); harness.equal(rogue.slots[1].itemID, 858); harness.equal(rogue.slots[1].count, 3)
        harness.equal(rogue.copper, 600)
    end,

    ["box rows: the history lists events and opened boxes in time order"] = function(harness)
        local addon = harness.addon()
        local jobs = addon.BoxJobs.New(function() return harness.clock end, {})
        local job = jobs:Create("Sam-R", "Rog-R", { [4634] = 2 })
        harness.clock = harness.clock + 5; jobs:AddEvent(job.id, "taken", "Rog-R")
        harness.clock = harness.clock + 5; jobs:RecordLoot(job.id, "Rog-R", 4634, { [858] = 2 }, 12345)
        harness.clock = harness.clock + 5; jobs:RecordLoot(job.id, "Rog-R", 4634, nil, nil)
        local history = addon.BoxRows.History(job, names)
        harness.equal(#history, 4)
        harness.equal(history[1].text, "sent the lockboxes"); harness.equal(history[2].who, "Rog-R")
        harness.equal(history[3].text, "opened Iron Lockbox: 2x Healing Potion, 1g 23s 45c")
        harness.equal(history[4].text, "opened Iron Lockbox: nothing")
    end,

    ["box rows: the rogue's count holds the jobs waiting for them, until the return went out"] = function(harness)
        local addon = harness.addon()
        local jobs = addon.BoxJobs.New(function() return harness.clock end, {})
        local waiting = jobs:Create("Sam-R", "Rog-R", { [4634] = 1 })
        local other = jobs:Create("Sam-R", "Eve-R", { [4634] = 1 })
        local mine = jobs:Create("Rog-R", "Eve-R", { [4634] = 1 })
        local all = { waiting, other, mine }
        harness.equal(addon.BoxRows.RogueTodo(all, "Rog-R"), 1, "only jobs where I am the rogue")
        jobs:AddEvent(waiting.id, "taken", "Rog-R"); jobs:RecordLoot(waiting.id, "Rog-R", 4634, { [858] = 1 })
        harness.equal(addon.BoxRows.RogueTodo(all, "Rog-R"), 1, "opened: the return mail still waits")
        jobs:AddEvent(waiting.id, "returned", "Rog-R")
        harness.equal(addon.BoxRows.RogueTodo(all, "Rog-R"), 0)
        local ui = {}
        harness.truthy(addon.BoxRows.NotifyOn(ui))
        addon.BoxRows.SetNotify(ui, false); harness.equal(addon.BoxRows.NotifyOn(ui), false); harness.equal(ui.boxNotify, false)
        addon.BoxRows.SetNotify(ui, true); harness.truthy(addon.BoxRows.NotifyOn(ui)); harness.equal(ui.boxNotify, nil)
    end,

    ["box rows: money and time texts"] = function(harness)
        local addon = harness.addon()
        harness.equal(addon.BoxRows.MoneyText(0), "0c"); harness.equal(addon.BoxRows.MoneyText(10203), "1g 2s 3c")
        harness.equal(addon.BoxRows.MoneyText(500), "5s")
        harness.equal(addon.BoxRows.AgoText(3 * DAY + 5), "3 days ago"); harness.equal(addon.BoxRows.AgoText(10), "just now")
        harness.equal(addon.BoxRows.AgoText(DAY + 5), "1 day ago")
    end,
}
