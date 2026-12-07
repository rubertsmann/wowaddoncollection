-- BoxJobs: lockbox jobs (create, events, loot, merge, author checks, state, FIFO loot matching, return plan, timeout,
-- digests, prune) and their place in the store (schema 10, the rogue's Lockpicking skill)

local DAY = 86400

local function board(harness)
    local addon = harness.addon()
    return addon, addon.BoxJobs.New(function() return harness.clock end, {})
end

-- a job from Sam to Rog with two Iron Lockboxes and one Heavy Bronze Lockbox, taken by the rogue
local function takenJob(harness, jobs)
    local job = jobs:Create("Sam-R", "Rog-R", { [4634] = 2, [4633] = 1 })
    harness.clock = harness.clock + 10
    jobs:AddEvent(job.id, "taken", "Rog-R")
    return job
end

local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, inner in pairs(value) do result[key] = copy(inner) end
    return result
end

return {
    ["box jobs: create holds the boxes and a sent event; state goes sent -> taken -> opening -> opened"] = function(harness)
        local addon, jobs = board(harness)
        local job = jobs:Create("Sam-R", "Rog-R", { [4634] = 2, [4633] = 1 })
        harness.truthy(job)
        harness.equal(#job.bx, 4); harness.equal(job.ev[1].k, "sent")
        harness.equal((addon.BoxJobs.State(job)), "sent")
        harness.clock = harness.clock + 5
        jobs:AddEvent(job.id, "taken", "Rog-R")
        harness.equal((addon.BoxJobs.State(job)), "taken")
        jobs:RecordLoot(job.id, "Rog-R", 4634, { [858] = 1 }, 250)
        local state, opened, total = addon.BoxJobs.State(job)
        harness.equal(state, "opening"); harness.equal(opened, 1); harness.equal(total, 3)
        jobs:RecordLoot(job.id, "Rog-R", 4634, nil, 100)
        jobs:RecordLoot(job.id, "Rog-R", 4633, { [858] = 2 }, nil)
        harness.equal((addon.BoxJobs.State(job)), "opened")
    end,

    ["box jobs: closing events win: returned, then done; cancel beats everything"] = function(harness)
        local addon, jobs = board(harness)
        local job = takenJob(harness, jobs)
        jobs:AddEvent(job.id, "returned", "Rog-R")
        harness.equal((addon.BoxJobs.State(job)), "returned")
        jobs:AddEvent(job.id, "done", "Sam-R")
        harness.equal((addon.BoxJobs.State(job)), "done")
        harness.truthy(addon.BoxJobs.IsClosed(job))
        local other = jobs:Create("Sam-R", "Rog-R", { [4632] = 1 })
        jobs:AddEvent(other.id, "cancel", "Sam-R")
        harness.equal((addon.BoxJobs.State(other)), "cancelled")
    end,

    ["box jobs: each event kind has one author; the rogue cannot cancel, the sender cannot log loot"] = function(harness)
        local _, jobs = board(harness)
        local job = jobs:Create("Sam-R", "Rog-R", { [4634] = 1 })
        harness.equal(jobs:AddEvent(job.id, "cancel", "Rog-R"), nil)
        harness.equal(jobs:AddEvent(job.id, "taken", "Sam-R"), nil)
        harness.equal(jobs:AddEvent(job.id, "bogus", "Sam-R"), nil)
        harness.equal(jobs:RecordLoot(job.id, "Sam-R", 4634, { [858] = 1 }), nil)
        harness.equal(jobs:RecordLoot(job.id, "Rog-R", 4632, { [858] = 1 }), nil)   -- a box the job does not hold
        harness.truthy(jobs:RecordLoot(job.id, "Rog-R", 4634, { [858] = 1 }))
    end,

    ["box jobs: a forged job keeps only entries by their author (RF3)"] = function(harness)
        local _, jobs = board(harness)
        local forged = { id = "Sam-R:1000:1234", s = "Sam-R", r = "Rog-R", t = 1000, bx = { 4634, 1 },
            ev = { { k = "sent", b = "Sam-R", t = 1000 }, { k = "cancel", b = "Eve-R", t = 1001 }, { k = "done", b = "Rog-R", t = 1002 },
                { k = "taken", b = "Rog-R", t = 1003 } },
            lt = { { b = "Eve-R", t = 1004, x = 4634, i = { 858, 1 } }, { b = "Rog-R", t = 1005, x = 4634, i = { 858, 5 }, c = 10 } } }
        harness.truthy(jobs:Merge(forged))
        local stored = jobs:Get(forged.id)
        harness.equal(#stored.ev, 2); harness.equal(stored.ev[2].k, "taken")
        harness.equal(#stored.lt, 1); harness.equal(stored.lt[1].i[2], 5)
    end,

    ["box jobs: malformed jobs are rejected whole"] = function(harness)
        local addon = harness.addon()
        local Sanitize = addon.BoxJobs.Sanitize
        local good = { id = "Sam-R:1000:1", s = "Sam-R", r = "Rog-R", t = 1000, bx = { 4634, 1 } }
        harness.truthy(Sanitize(good))
        for label, change in pairs({
            sameNames = { r = "Sam-R" }, noBoxes = { bx = {} }, oddList = { bx = { 4634 } },
            tooMany = { bx = { 4634, 13 } }, tooManyTotal = { bx = { 4634, 7, 4633, 6 } }, badName = { s = "Sam|R" },
            noID = { id = "" }, badTime = { t = -1 },
        }) do
            local job = copy(good)
            for key, value in pairs(change) do job[key] = value end
            harness.equal(Sanitize(job), nil, label)
        end
    end,

    ["box jobs: merge is idempotent and converges whatever order the entries arrive in"] = function(harness)
        local _, a = board(harness); local _, b = board(harness)
        local job = takenJob(harness, a)
        harness.truthy(b:Merge(copy(job))); harness.equal(b:Merge(copy(job)), false)
        harness.clock = harness.clock + 1
        a:RecordLoot(job.id, "Rog-R", 4634, { [858] = 1 }, 5)
        b:AddEvent(job.id, "cancel", "Sam-R")
        a:Merge(copy(b:Get(job.id))); b:Merge(copy(a:Get(job.id)))
        harness.equal(a.Version(a:Get(job.id)), b.Version(b:Get(job.id)))
        harness.equal(#a:Get(job.id).lt, 1); harness.equal(#b:Get(job.id).ev, 3)
    end,

    ["box jobs: the fixed part of a held job never changes"] = function(harness)
        local _, jobs = board(harness)
        local job = jobs:Create("Sam-R", "Rog-R", { [4634] = 1 })
        local other = copy(job)
        other.r = "Eve-R"; other.ev = { { k = "taken", b = "Eve-R", t = job.t + 1 } }
        harness.equal(jobs:Merge(other), false)
        harness.equal(jobs:Get(job.id).r, "Rog-R")
    end,

    ["box jobs: two jobs with the same box go FIFO by taken time, opened out of order (RF1)"] = function(harness)
        local _, jobs = board(harness)
        local first = jobs:Create("Sam-R", "Rog-R", { [4634] = 1 })
        local second = jobs:Create("Ann-R", "Rog-R", { [4634] = 2 })
        harness.clock = harness.clock + 5
        jobs:AddEvent(second.id, "taken", "Rog-R")     -- the later job's mail was taken first
        harness.clock = harness.clock + 5
        jobs:AddEvent(first.id, "taken", "Rog-R")
        harness.equal(jobs:MatchLoot("Rog-R", 4634).id, second.id)
        jobs:RecordLoot(second.id, "Rog-R", 4634, { [858] = 1 })
        jobs:RecordLoot(jobs:MatchLoot("Rog-R", 4634).id, "Rog-R", 4634, nil, 3)
        harness.equal(jobs:MatchLoot("Rog-R", 4634).id, first.id)
        jobs:RecordLoot(first.id, "Rog-R", 4634, nil, 3)
        harness.equal(jobs:MatchLoot("Rog-R", 4634), nil)
        harness.equal(jobs:MatchLoot("Rog-R", 4633), nil)   -- no job holds that box
        harness.equal(jobs:MatchLoot("Ann-R", 4634), nil)   -- not the rogue
    end,

    ["box jobs: a job not taken yet, or closed, gets no loot"] = function(harness)
        local _, jobs = board(harness)
        local notTaken = jobs:Create("Sam-R", "Rog-R", { [4634] = 1 })
        harness.equal(jobs:MatchLoot("Rog-R", 4634), nil)
        jobs:AddEvent(notTaken.id, "taken", "Rog-R")
        jobs:AddEvent(notTaken.id, "unopened", "Rog-R")
        harness.equal(jobs:MatchLoot("Rog-R", 4634), nil)
    end,

    ["box jobs: an untagged mail becomes a job of the rogue with only a taken event"] = function(harness)
        local addon, jobs = board(harness)
        local job = jobs:Adopt("Sam-R", "Rog-R", { [4634] = 1 })
        harness.truthy(job)
        harness.equal(job.ev[1].k, "taken"); harness.equal((addon.BoxJobs.State(job)), "taken")
        harness.equal(jobs:MatchLoot("Rog-R", 4634).id, job.id)
    end,

    ["box jobs: the return plan sums the loot; with unopened boxes it adds what is left"] = function(harness)
        local addon, jobs = board(harness)
        local job = takenJob(harness, jobs)
        jobs:RecordLoot(job.id, "Rog-R", 4634, { [858] = 1, [2589] = 3 }, 120)
        jobs:RecordLoot(job.id, "Rog-R", 4634, { [858] = 2 }, 30)
        local items, copper = addon.BoxJobs.ReturnPlan(job, false)
        harness.equal(items[858], 3); harness.equal(items[2589], 3); harness.equal(items[4633], nil); harness.equal(copper, 150)
        items = addon.BoxJobs.ReturnPlan(job, true)
        harness.equal(items[4633], 1); harness.equal(items[4634], nil)
        harness.equal(addon.BoxJobs.Remaining(job)[4633], 1)
    end,

    ["box jobs: timed out after `days` without an entry, only while boxes wait (boundary day)"] = function(harness)
        local addon, jobs = board(harness)
        local job = takenJob(harness, jobs)
        local last = addon.BoxJobs.LastActivity(job)
        harness.equal(addon.BoxJobs.TimedOut(job, last + 7 * DAY - 1, 7), false)
        harness.equal(addon.BoxJobs.TimedOut(job, last + 7 * DAY, 7), true)
        harness.clock = last + 3 * DAY
        jobs:RecordLoot(job.id, "Rog-R", 4634, nil, 1)    -- partly opened: the clock starts again
        harness.equal(addon.BoxJobs.TimedOut(job, last + 7 * DAY, 7), false)
        jobs:AddEvent(job.id, "unopened", "Rog-R")
        harness.equal(addon.BoxJobs.TimedOut(job, last + 100 * DAY, 7), false)
        harness.equal(addon.BoxJobs.TimedOut(job, last + 100 * DAY, 0), false)
    end,

    ["box jobs: history and loot lists stay bounded"] = function(harness)
        local addon, jobs = board(harness)
        local job = jobs:Create("Sam-R", "Rog-R", { [4634] = 12 })
        for _ = 1, 40 do jobs:AddEvent(job.id, "taken", "Rog-R") end
        harness.equal(#job.ev, 30)
        for _ = 1, 30 do jobs:RecordLoot(job.id, "Rog-R", 4634, { [858] = 1 }) end
        harness.equal(#job.lt, addon.BoxJobs.MAXIMUM_LOOT_ENTRIES)
        local _, opened, total = addon.BoxJobs.State(job)
        harness.equal(opened, 12); harness.equal(total, 12)
        local loot = {}
        for index = 1, 17 do loot[#loot + 1] = index; loot[#loot + 1] = 1 end
        harness.equal(jobs:RecordLoot(job.id, "Rog-R", 4634, nil, 1e12), nil)   -- copper over the limit
    end,

    ["box jobs: digest and missing find what a peer lacks; older jobs past its range are not compared"] = function(harness)
        local _, a = board(harness); local _, b = board(harness)
        local old = a:Create("Sam-R", "Rog-R", { [4634] = 1 })
        harness.clock = harness.clock + 100
        local new = a:Create("Sam-R", "Rog-R", { [4633] = 1 })
        b:Merge(copy(new))
        local digest, from = b:Digest(1)
        harness.equal(from, nil)
        harness.equal(#a:Missing(digest, 20, from), 1)
        harness.equal(a:Missing(digest, 20, new.t)[1], nil)   -- the peer's range starts after `old`
        a:AddEvent(new.id, "taken", "Rog-R")
        harness.equal(#a:Missing(digest, 20, new.t), 1)
        harness.truthy(old)
    end,

    ["box jobs: prune drops closed jobs after 30 quiet days and every job after 90"] = function(harness)
        local _, jobs = board(harness)
        local closed = jobs:Create("Sam-R", "Rog-R", { [4634] = 1 })
        jobs:AddEvent(closed.id, "cancel", "Sam-R")
        local open = jobs:Create("Ann-R", "Rog-R", { [4634] = 1 })
        harness.equal(jobs:Prune(harness.clock + 30 * DAY), 0)
        harness.equal(jobs:Prune(harness.clock + 31 * DAY), 1)
        harness.truthy(jobs:Get(open.id))
        harness.equal(jobs:Prune(harness.clock + 91 * DAY), 1)
    end,

    ["box jobs: store schema 10 adds an empty board to schema 9 data and keeps the rest"] = function(harness)
        local addon = harness.addon()
        harness.equal(addon.Store.SCHEMA, 10)
        local saved = { schema = 9, orders = {}, chars = {} }
        local migrated, status = addon.Store.Migrate(saved)
        harness.equal(status, "migrated"); harness.equal(type(migrated.boxJobs), "table")
        addon.Store.Init({ schema = 10, boxJobs = { bad = { id = "x" },
            ["Sam-R:1000:1"] = { id = "Sam-R:1000:1", s = "Sam-R", r = "Rog-R", t = 1000, bx = { 4634, 1 } } } })
        harness.truthy(addon.Store.db.boxJobs["Sam-R:1000:1"]); harness.equal(addon.Store.db.boxJobs.bad, nil)
    end,

    ["box jobs: a rogue's Lockpicking skill is kept on the character record, anyone else's is left out"] = function(harness)
        local addon = harness.addon()
        local rogue = harness.character("Rog-R", 1); rogue.class = "ROGUE"; rogue.lp = 225
        harness.equal(addon.Store.SanitizeCharacter(rogue).lp, 225)
        local mage = harness.character("Mag-R", 1); mage.lp = 225
        harness.equal(addon.Store.SanitizeCharacter(mage).lp, nil)
        rogue.lp = 9000
        local clean = addon.Store.SanitizeCharacter(rogue)
        harness.truthy(clean); harness.equal(clean.lp, nil)
    end,

    ["box jobs: the opening button opens an unlocked box first, else picks the first locked one of a job"] = function(harness)
        local _, jobs = board(harness)
        local job = jobs:Create("Sam-R", "Rog-R", { [4634] = 2 })
        jobs:AddEvent(job.id, "taken", "Rog-R")
        local bag = { { bag = 0, slot = 1, itemID = 4637, locked = false },   -- my own box, no job
            { bag = 0, slot = 2, itemID = 4634, locked = true }, { bag = 1, slot = 3, itemID = 4634, locked = false } }
        local step = jobs:NextStep(bag, "Rog-R")
        harness.equal(step.kind, "open"); harness.equal(step.bag, 1); harness.equal(step.slot, 3)
        bag[3] = nil
        step = jobs:NextStep(bag, "Rog-R")
        harness.equal(step.kind, "pick"); harness.equal(step.slot, 2)
        harness.equal(jobs:NextStep({ bag[1] }, "Rog-R"), nil)
        harness.equal(jobs:NextStep(bag, "Sam-R"), nil)
    end,

    ["box jobs: a loot window counts as a box only right after a box use, not from the world, and when a box is gone (RF2)"] = function(harness)
        local addon = harness.addon()
        local IsBoxLoot = addon.BoxJobs.IsBoxLoot
        local armed = { itemID = 4634, at = 100, count = 2 }
        harness.equal(IsBoxLoot(armed, 101, false, 1), true)
        harness.equal(IsBoxLoot(armed, 104, false, 1), false, "too late: another loot window")
        harness.equal(IsBoxLoot(armed, 99, false, 1), false, "before the use")
        harness.equal(IsBoxLoot(armed, 101, true, 1), false, "a corpse or chest")
        harness.equal(IsBoxLoot(armed, 101, false, 2), false, "the box is still there")
        harness.equal(IsBoxLoot(nil, 101, false, 1), false, "nothing armed")
    end,
}
