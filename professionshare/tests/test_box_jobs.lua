-- BoxJobs: lockbox jobs (create, events, unlocked boxes, merge, author checks, state, FIFO box matching, unlock
-- reconciling with the bags, return plan, timeout, digests, prune) and their place in the store (schema 10, the rogue's Lockpicking skill)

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
    ["box jobs: create holds the boxes and a sent event; state goes sent -> taken -> unlocking -> unlocked"] = function(harness)
        local addon, jobs = board(harness)
        local job = jobs:Create("Sam-R", "Rog-R", { [4634] = 2, [4633] = 1 })
        harness.truthy(job)
        harness.equal(#job.bx, 4); harness.equal(job.ev[1].k, "sent")
        harness.equal((addon.BoxJobs.State(job)), "sent")
        harness.clock = harness.clock + 5
        jobs:AddEvent(job.id, "taken", "Rog-R")
        harness.equal((addon.BoxJobs.State(job)), "taken")
        jobs:RecordUnlock(job.id, "Rog-R", 4634)
        local state, unlocked, total = addon.BoxJobs.State(job)
        harness.equal(state, "unlocking"); harness.equal(unlocked, 1); harness.equal(total, 3)
        jobs:RecordUnlock(job.id, "Rog-R", 4634)
        jobs:RecordUnlock(job.id, "Rog-R", 4633)
        harness.equal((addon.BoxJobs.State(job)), "unlocked")
        harness.equal(job.lt[1].i, nil); harness.equal(job.lt[1].c, nil)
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

    ["box jobs: each event kind has one author; the rogue cannot cancel, the sender cannot log an unlock"] = function(harness)
        local _, jobs = board(harness)
        local job = jobs:Create("Sam-R", "Rog-R", { [4634] = 1 })
        harness.equal(jobs:AddEvent(job.id, "cancel", "Rog-R"), nil)
        harness.equal(jobs:AddEvent(job.id, "taken", "Sam-R"), nil)
        harness.equal(jobs:AddEvent(job.id, "bogus", "Sam-R"), nil)
        harness.equal(jobs:RecordUnlock(job.id, "Sam-R", 4634), nil)
        harness.equal(jobs:RecordUnlock(job.id, "Rog-R", 4632), nil)   -- a box the job does not hold
        harness.truthy(jobs:RecordUnlock(job.id, "Rog-R", 4634))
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
        a:RecordUnlock(job.id, "Rog-R", 4634)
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

    ["box jobs: two jobs with the same box go FIFO by taken time, unlocked out of order"] = function(harness)
        local _, jobs = board(harness)
        local first = jobs:Create("Sam-R", "Rog-R", { [4634] = 1 })
        local second = jobs:Create("Ann-R", "Rog-R", { [4634] = 2 })
        harness.clock = harness.clock + 5
        jobs:AddEvent(second.id, "taken", "Rog-R")     -- the later job's mail was taken first
        harness.clock = harness.clock + 5
        jobs:AddEvent(first.id, "taken", "Rog-R")
        harness.equal(jobs:MatchBox("Rog-R", 4634).id, second.id)
        jobs:RecordUnlock(second.id, "Rog-R", 4634)
        jobs:RecordUnlock(jobs:MatchBox("Rog-R", 4634).id, "Rog-R", 4634)
        harness.equal(jobs:MatchBox("Rog-R", 4634).id, first.id)
        jobs:RecordUnlock(first.id, "Rog-R", 4634)
        harness.equal(jobs:MatchBox("Rog-R", 4634), nil)
        harness.equal(jobs:MatchBox("Rog-R", 4633), nil)   -- no job holds that box
        harness.equal(jobs:MatchBox("Ann-R", 4634), nil)   -- not the rogue
    end,

    ["box jobs: a job not taken yet, or closed, gets no unlocked box"] = function(harness)
        local _, jobs = board(harness)
        local notTaken = jobs:Create("Sam-R", "Rog-R", { [4634] = 1 })
        harness.equal(jobs:MatchBox("Rog-R", 4634), nil)
        jobs:AddEvent(notTaken.id, "taken", "Rog-R")
        jobs:AddEvent(notTaken.id, "unopened", "Rog-R")
        harness.equal(jobs:MatchBox("Rog-R", 4634), nil)
    end,

    ["box jobs: an untagged mail becomes a job of the rogue with only a taken event"] = function(harness)
        local addon, jobs = board(harness)
        local job = jobs:Adopt("Sam-R", "Rog-R", { [4634] = 1 })
        harness.truthy(job)
        harness.equal(job.ev[1].k, "taken"); harness.equal((addon.BoxJobs.State(job)), "taken")
        harness.equal(jobs:MatchBox("Rog-R", 4634).id, job.id)
    end,

    ["box jobs: the return plan is the job's boxes, unlocked or not"] = function(harness)
        local addon, jobs = board(harness)
        local job = takenJob(harness, jobs)
        jobs:RecordUnlock(job.id, "Rog-R", 4634)
        local items = addon.BoxJobs.ReturnPlan(job)
        harness.equal(items[4634], 2); harness.equal(items[4633], 1)
        harness.equal(addon.BoxJobs.Remaining(job)[4634], 1); harness.equal(addon.BoxJobs.Remaining(job)[4633], 1)
    end,

    ["box jobs: a box entry from a client before 2.7.0 (items, copper) still merges and counts as one box done"] = function(harness)
        local addon, jobs = board(harness)
        local job = takenJob(harness, jobs)
        local older = copy(job)
        older.lt = { { b = "Rog-R", t = harness.clock + 1, x = 4634, i = { 858, 2 }, c = 250 } }
        harness.truthy(jobs:Merge(older))
        local _, unlocked = addon.BoxJobs.State(jobs:Get(job.id))
        harness.equal(unlocked, 1); harness.equal(jobs:Get(job.id).lt[1].c, 250)
    end,

    ["box jobs: timed out after `days` without an entry, only while boxes wait (boundary day)"] = function(harness)
        local addon, jobs = board(harness)
        local job = takenJob(harness, jobs)
        local last = addon.BoxJobs.LastActivity(job)
        harness.equal(addon.BoxJobs.TimedOut(job, last + 7 * DAY - 1, 7), false)
        harness.equal(addon.BoxJobs.TimedOut(job, last + 7 * DAY, 7), true)
        harness.clock = last + 3 * DAY
        jobs:RecordUnlock(job.id, "Rog-R", 4634)    -- partly unlocked: the clock starts again
        harness.equal(addon.BoxJobs.TimedOut(job, last + 7 * DAY, 7), false)
        jobs:AddEvent(job.id, "unopened", "Rog-R")
        harness.equal(addon.BoxJobs.TimedOut(job, last + 100 * DAY, 7), false)
        harness.equal(addon.BoxJobs.TimedOut(job, last + 100 * DAY, 0), false)
    end,

    ["box jobs: history and box lists stay bounded"] = function(harness)
        local addon, jobs = board(harness)
        local job = jobs:Create("Sam-R", "Rog-R", { [4634] = 12 })
        for _ = 1, 40 do jobs:AddEvent(job.id, "taken", "Rog-R") end
        harness.equal(#job.ev, 30)
        for _ = 1, 30 do jobs:RecordUnlock(job.id, "Rog-R", 4634) end
        harness.equal(#job.lt, addon.BoxJobs.MAXIMUM_LOOT_ENTRIES)
        local _, unlocked, total = addon.BoxJobs.State(job)
        harness.equal(unlocked, 12); harness.equal(total, 12)
        local forged = copy(job)
        forged.lt = { { b = "Rog-R", t = harness.clock + 1, x = 4634, c = 1e12 } }   -- copper over the limit
        jobs:Merge(forged)
        for _, entry in ipairs(jobs:Get(job.id).lt) do harness.equal(entry.c, nil) end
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
        harness.truthy(addon.Store.SCHEMA >= 10)
        local saved = { schema = 9, orders = {}, chars = {} }
        local migrated, status = addon.Store.Migrate(saved)
        harness.equal(status, "migrated"); harness.equal(type(migrated.boxJobs), "table")
        addon.Store.Init({ schema = 10, boxJobs = { bad = { id = "x" },
            ["Sam-R:1000:1"] = { id = "Sam-R:1000:1", s = "Sam-R", r = "Rog-R", t = 1000, bx = { 4634, 1 } } } })
        harness.truthy(addon.Store.db.boxJobs["Sam-R:1000:1"]); harness.equal(addon.Store.db.boxJobs.bad, nil)
    end,

    ["box jobs: the guild-wide reset drops older jobs on load and refuses them from peers, newer ones stay"] = function(harness)
        local addon = harness.addon()
        addon.BoxJobs.RESET_BEFORE = 5000
        local old = { id = "Sam-R:4999:1", s = "Sam-R", r = "Rog-R", t = 4999, bx = { 4634, 1 } }
        local new = { id = "Sam-R:5000:1", s = "Sam-R", r = "Rog-R", t = 5000, bx = { 4634, 1 } }
        addon.Store.Init({ schema = 10, boxJobs = { [old.id] = old, [new.id] = new } })
        harness.equal(addon.Store.db.boxJobs[old.id], nil, "a stale job is dropped on load")
        harness.truthy(addon.Store.db.boxJobs[new.id], "a job from after the reset stays")
        local jobs = addon.BoxJobs.New(function() return 6000 end, addon.Store.db.boxJobs)
        harness.equal(jobs:Merge(old), false, "an older build pushing the stale job back is refused")
        harness.equal(jobs:Get(old.id), nil)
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

    ["box jobs: a row's unlock button picks the first locked box of its own job, never an unlocked one"] = function(harness)
        local addon, jobs = board(harness)
        local job = jobs:Create("Sam-R", "Rog-R", { [4634] = 2 })
        local other = jobs:Create("Ann-R", "Rog-R", { [4637] = 1 })
        harness.equal(jobs:NextStep({ { bag = 0, slot = 2, itemID = 4634, locked = true } }, "Rog-R", job.id), nil, "not taken yet")
        jobs:AddEvent(job.id, "taken", "Rog-R"); jobs:AddEvent(other.id, "taken", "Rog-R")
        local bag = { { bag = 0, slot = 1, itemID = 4637, locked = true },   -- the other job's box
            { bag = 1, slot = 3, itemID = 4634, locked = false }, { bag = 0, slot = 2, itemID = 4634, locked = true } }
        local step = jobs:NextStep(bag, "Rog-R", job.id)
        harness.equal(step.bag, 0); harness.equal(step.slot, 2); harness.equal(step.itemID, 4634)
        harness.equal(jobs:NextStep(bag, "Rog-R", other.id).itemID, 4637)
        harness.equal(addon.BoxJobs.LockedCount(job), 2)
        harness.equal(jobs:NextStep({ bag[1], bag[2] }, "Rog-R", job.id), nil)
        harness.equal(jobs:NextStep(bag, "Sam-R", job.id), nil, "not the rogue")
        harness.equal(jobs:NextStep(bag, "Rog-R", "unknown"), nil)
    end,

    ["box jobs: a box unlocked from a row goes to that row's job, not to an older one with the same box"] = function(harness)
        local addon, jobs = board(harness)
        local older = jobs:Create("Sam-R", "Rog-R", { [4634] = 1 })
        local newer = jobs:Create("Ann-R", "Rog-R", { [4634] = 1 })
        jobs:AddEvent(older.id, "taken", "Rog-R")
        harness.clock = harness.clock + 5; jobs:AddEvent(newer.id, "taken", "Rog-R")
        jobs:RecordUnlocked("Rog-R", { [4634] = 1 }, newer.id)
        harness.equal((addon.BoxJobs.State(newer)), "unlocked"); harness.equal((addon.BoxJobs.State(older)), "taken")
        jobs:RecordUnlocked("Rog-R", { [4634] = 2 }, newer.id)   -- the row's job is done: the next goes FIFO
        harness.equal((addon.BoxJobs.State(older)), "unlocked")
    end,

    ["box jobs: unlocked boxes in the bags are logged once, oldest taken job first, and only beyond what is logged"] = function(harness)
        local addon, jobs = board(harness)
        local first = jobs:Create("Sam-R", "Rog-R", { [4634] = 1, [4633] = 1 })
        local second = jobs:Create("Ann-R", "Rog-R", { [4634] = 2 })
        harness.clock = harness.clock + 5; jobs:AddEvent(first.id, "taken", "Rog-R")
        harness.clock = harness.clock + 5; jobs:AddEvent(second.id, "taken", "Rog-R")
        local changed = jobs:RecordUnlocked("Rog-R", { [4634] = 2 })
        harness.equal(#changed, 2)
        harness.equal(select(2, addon.BoxJobs.State(first)), 1); harness.equal(select(2, addon.BoxJobs.State(second)), 1)
        harness.equal(#jobs:RecordUnlocked("Rog-R", { [4634] = 2 }), 0, "the same bags again: nothing new")
        jobs:RecordUnlocked("Rog-R", { [4634] = 9, [4633] = 1 })   -- more than the jobs hold: the rest is mine
        harness.equal((addon.BoxJobs.State(first)), "unlocked"); harness.equal((addon.BoxJobs.State(second)), "unlocked")
        harness.equal(#second.lt, 2)
        harness.equal(#jobs:RecordUnlocked("Sam-R", { [4634] = 1 }), 0, "not the rogue")
    end,

    ["box jobs: boxes of a job sent back leave the count, so a new job's unlocked box is logged"] = function(harness)
        local addon, jobs = board(harness)
        local old = takenJob(harness, jobs)
        jobs:RecordUnlocked("Rog-R", { [4634] = 2, [4633] = 1 })
        harness.equal((addon.BoxJobs.State(old)), "unlocked")
        local new = jobs:Create("Ann-R", "Rog-R", { [4634] = 1 })
        jobs:AddEvent(new.id, "taken", "Rog-R")
        harness.equal(#jobs:RecordUnlocked("Rog-R", { [4634] = 2 }), 0, "the old job's boxes are still in the bags")
        jobs:AddEvent(old.id, "returned", "Rog-R")
        jobs:RecordUnlocked("Rog-R", { [4634] = 1 })
        harness.equal((addon.BoxJobs.State(new)), "unlocked")
    end,
}
