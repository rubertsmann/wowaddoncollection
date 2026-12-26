-- Challenges: weekly tasks and the active run, rotated per ISO week; solo only; ranked and paid in AzeCoin.
local W50 = 1796601600   -- 2026-12-07 00:00 UTC, Monday of 2026-W50 (the rotation's first week)
local WEEK = 7 * 86400
local C = 10000          -- base units per AzeCoin
local ME = "Me-R"

local function fresh(harness, now)
    local addon = harness.addon({ now = now or W50 + 3600 })
    addon.Store.db.me = ME
    return addon
end

local function joined(list) return table.concat(list, " ") end

local W51 = W50 + WEEK
local KISS_FROM = 1797379200   -- 2026-12-16 00:00 UTC, Wednesday of 2026-W51

local function addon_safe_time(value) return type(value) == "number" and value >= W50 and value % 1 == 0 end

-- one kiss on NPC `npc`
local function kiss(addon, npc, now, grouped)
    return addon.Challenges.Note(ME, "kiss", 1, { npc = npc }, now, 0, grouped or false)
end

-- one kill seen at `clock` (details: type, family, cls)
local function kill(addon, details, clock, grouped, now)
    return addon.Challenges.Note(ME, "kills", 1, details or {}, now or addon.Utility.Now(), clock or 0, grouped or false)
end

-- feeds position samples through FootStep and Note: { x, y, [map], [onFoot], [afterLoading] } 0.5 s apart
local function walk(addon, foot, samples, startClock)
    local Challenges, clock = addon.Challenges, startClock or 0
    local results = {}
    for _, sample in ipairs(samples) do
        clock = clock + 0.5
        local yards, broken = Challenges.FootStep(foot, { x = sample[1], y = sample[2], map = sample.map or 1, clock = clock,
            onFoot = sample.onFoot ~= false, afterLoading = sample.afterLoading == true })
        results[#results + 1] = { yards = yards, broken = broken }
        Challenges.Note(ME, "footDistance", yards, { broken = broken }, addon.Utility.Now(), clock, false)
    end
    return results, clock
end

local function challengeEntries(addon)
    local found = {}
    for _, entry in ipairs(addon.Wallet.Ledger().entries) do if entry.k == "challenge" then found[#found + 1] = entry end end
    return found
end

return {
    ["challenges: week index counts from 2026-W50 across the year end"] = function(harness)
        local Challenges = fresh(harness).Challenges
        harness.equal(Challenges.WeekIndex("2026-W50"), 0)
        harness.equal(Challenges.WeekIndex("2026-W53"), 3)
        harness.equal(Challenges.WeekIndex("2027-W01"), 4)
        harness.equal(Challenges.WeekIndex("2026-W49"), -1)
        harness.equal(Challenges.WeekIndex("x"), nil)
        harness.equal(Challenges.WeekIndex("2027-W53"), nil, "2027 has 52 ISO weeks")
    end,

    ["challenges: rotation takes 4 weekly in series and wraps; active wraps every 4"] = function(harness)
        local Challenges = fresh(harness).Challenges
        harness.equal(joined(Challenges.WeekSet("2026-W50").tasks), "bugs20 beasts50 multikill talk15")
        harness.equal(joined(Challenges.WeekSet("2026-W51").tasks), "elites10 walk2000 longwalk kills100")
        harness.equal(joined(Challenges.WeekSet("2026-W52").tasks), "undead30 humans40 rares3 walk5000")
        harness.equal(joined(Challenges.WeekSet("2026-W53").tasks), "circle bugs20 beasts50 multikill")
        harness.equal(joined(Challenges.WeekSet("2027-W01").tasks), "talk15 elites10 walk2000 longwalk")
        harness.equal(joined(Challenges.WeekSet("2026-W49").tasks), "humans40 rares3 walk5000 circle")
        harness.equal(Challenges.WeekSet("2026-W50").active, "rush_kills")
        harness.equal(Challenges.WeekSet("2026-W51").active, "rush_talk")
        harness.equal(Challenges.WeekSet("2026-W52").active, "rush_walk")
        harness.equal(Challenges.WeekSet("2026-W53").active, "rush_multi")
        harness.equal(Challenges.WeekSet("2027-W01").active, "rush_kills")
        harness.equal(Challenges.WeekSet("nope"), nil)
    end,

    ["challenges: an entry with a later start leaves earlier weeks untouched"] = function(harness)
        local Challenges = fresh(harness).Challenges
        local before = {}
        for index = -2, 60 do
            local key = fresh(harness).Games.PeriodKey(W50 + index * WEEK + 3600)
            local set = Challenges.WeekSet(key)
            before[key] = joined(set.tasks) .. " | " .. set.active
        end
        table.insert(Challenges.WEEKLY, { id = "later", metric = "kills", kind = "best", maximum = 10, rewards = {},
            name = "x", description = "x", from = Challenges.UNSCHEDULED })
        table.insert(Challenges.ACTIVE, { id = "rush_later", metric = "kills", kind = "run", duration = 300, maximum = 10,
            rewards = {}, name = "x", description = "x", from = Challenges.UNSCHEDULED })
        for key, set in pairs(before) do
            local now = Challenges.WeekSet(key)
            harness.equal(joined(now.tasks) .. " | " .. now.active, set, key .. ": unscheduled changes no week")
        end
        local from = W50 + 4 * WEEK                                 -- 2027-W01
        Challenges.WEEKLY[#Challenges.WEEKLY].from, Challenges.ACTIVE[#Challenges.ACTIVE].from = from, from
        harness.equal(joined(Challenges.WeekSet("2026-W53").tasks), "circle bugs20 beasts50 multikill", "the week before keeps its set")
        harness.equal(Challenges.WeekSet("2026-W53").active, "rush_multi")
        harness.equal(joined(Challenges.WeekSet("2027-W01").tasks), "multikill talk15 elites10 walk2000", "14 entries from its week on")
        harness.equal(Challenges.WeekSet("2027-W01").active, "rush_later", "5 runs from its week on")
        local seen = false
        for index = 4, 20 do
            local set = Challenges.WeekSet(fresh(harness).Games.PeriodKey(W50 + index * WEEK + 3600))
            seen = seen or joined(set.tasks):find("later", 1, true) ~= nil
        end
        harness.truthy(seen, "the new entry comes up in the rotation")
        harness.equal(Challenges.UNSCHEDULED % WEEK, W50 % WEEK, "UNSCHEDULED is a Monday 00:00 UTC")
    end,

    ["challenges: the second set starts together on one Monday, and every entry gets its week"] = function(harness)
        local Challenges = fresh(harness).Challenges
        local start = Challenges.SECOND_START
        harness.equal(start % WEEK, W50 % WEEK, "a Monday 00:00 UTC")
        local trial = W50 + 8 * WEEK
        local function weekSet(index) return Challenges.WeekSet(fresh(harness).Games.PeriodKey(W50 + index * WEEK + 3600)) end
        local before = weekSet(7)
        local waiting, count = {}, 0
        for _, pool in ipairs({ Challenges.WEEKLY, Challenges.ACTIVE }) do
            for _, entry in ipairs(pool) do
                if entry.from ~= nil then
                    harness.equal(entry.from, start, entry.id .. ": starts with the others")
                    entry.from, waiting[entry.id], count = trial, true, count + 1
                end
            end
        end
        harness.equal(count, 11, "ten weekly tasks and one run")
        local after = weekSet(7)
        harness.equal(joined(after.tasks) .. after.active, joined(before.tasks) .. before.active, "the week before keeps its set")
        for index = 8, 8 + math.ceil(#Challenges.WEEKLY / Challenges.WEEKLY_COUNT) do
            local set = weekSet(index)
            harness.equal(#set.tasks, Challenges.WEEKLY_COUNT)
            local own = {}
            for _, id in ipairs(set.tasks) do
                harness.truthy(not own[id], id .. " twice in one week")
                own[id], waiting[id] = true, nil
            end
            waiting[set.active] = nil
        end
        harness.equal(next(waiting), nil, "one round of the rotation brings every new entry")
    end,

    ["challenges: a retired entry is skipped and the pool still fills a week"] = function(harness)
        local Challenges = fresh(harness).Challenges
        Challenges.BY_ID.talk15.retired = true
        harness.equal(joined(Challenges.WeekSet("2026-W50").tasks), "bugs20 beasts50 multikill elites10")
    end,

    ["challenges: a circle attempt keeps the best value only; grouped and readonly store nothing"] = function(harness)
        local addon = fresh(harness, W50 + 3 * WEEK + 3600)   -- 2026-W53 holds circle
        local Challenges, Circle, now = addon.Challenges, addon.Circle, addon.Utility.Now()
        harness.equal(Challenges.InWeek(now, "circle"), true)
        harness.equal(Challenges.InWeek(W50 + 3600, "circle"), false)
        local good, better = Circle.Encode(0.91, 6), Circle.Encode(0.97, 3)
        local _, changed = Challenges.Note(ME, "circle", good, nil, now, 0, false)
        harness.equal(changed, true)
        Challenges.Note(ME, "circle", Circle.Encode(0.5, 20), nil, now, 1, false)
        harness.equal(Challenges.Week("2026-W53").progress.circle, good, "a worse attempt keeps the best")
        Challenges.Note(ME, "circle", better, nil, now, 2, true)
        harness.equal(Challenges.Week("2026-W53").progress.circle, good, "grouped stores nothing")
        addon.Store.db.readonly = true
        Challenges.Note(ME, "circle", better, nil, now, 3, false)
        harness.equal(Challenges.Week("2026-W53").progress.circle, good, "readonly stores nothing")
        addon.Store.db.readonly = false
        Challenges.Note(ME, "circle", better, nil, now, 4, false)
        harness.equal(Challenges.Week("2026-W53").progress.circle, better)
        harness.equal(Challenges.Week("2026-W53").progress.multikill, nil, "a circle is no kill")
        Challenges.Note(ME, "footDistance", 30, {}, now, 5, false)
        harness.equal(Challenges.Week("2026-W53").progress.circle, better, "walking is no circle")
        harness.equal(Challenges.ValueText("circle", better), "97.00% (3.0 yd)")
        harness.equal(Challenges.ValueText("multikill", 7), "7")
        local clean = Challenges.SanitizeSection({ ["2026-W53"] = { circle = Circle.MAXIMUM + 1, multikill = 3 } }, now)
        harness.equal(clean["2026-W53"].circle, nil, "a value above the maximum is dropped")
        clean = Challenges.SanitizeSection({ ["2026-W53"] = { circle = better } }, now)
        harness.equal(clean["2026-W53"].circle, better)
        Challenges.Publish(ME, now, true)
        harness.equal(addon.Games.Get(ME).challenges["2026-W53"].circle, better)
    end,

    ["challenges: pools are valid"] = function(harness)
        local Challenges = fresh(harness).Challenges
        local seen = {}
        for poolName, pool in pairs({ weekly = Challenges.WEEKLY, active = Challenges.ACTIVE, special = Challenges.SPECIAL }) do
            local live = 0
            for _, entry in ipairs(pool) do
                local id = entry.id
                harness.truthy(type(id) == "string" and id:match("^%a[%w_]*$") and #id <= 16 and id ~= "run", "bad id " .. tostring(id))
                harness.truthy(not seen[id], "duplicate id " .. id); seen[id] = true
                harness.truthy(Challenges.METRICS[entry.metric], id .. ": unknown metric")
                harness.truthy(type(entry.name) == "string" and entry.name ~= "" and type(entry.description) == "string", id .. ": text")
                harness.truthy(type(entry.maximum) == "number" and entry.maximum >= 1, id .. ": maximum")
                if poolName == "special" then
                    harness.truthy(entry.kind == "goal" or entry.kind == "best", id .. ": a special task is a weekly task")
                    harness.truthy(addon_safe_time(entry.from), id .. ": start time")
                elseif entry.from ~= nil then
                    harness.truthy(addon_safe_time(entry.from) and entry.from % WEEK == W50 % WEEK, id .. ": starts on a Monday 00:00 UTC")
                end
                if entry.kind == "goal" then
                    harness.truthy(poolName ~= "active", id .. ": goal in a weekly pool")
                    harness.truthy(entry.target >= 1 and entry.target <= entry.maximum, id .. ": target")
                    harness.truthy(entry.reward >= 0 and entry.reward <= 60 * C, id .. ": goal reward at most 60")
                    harness.truthy(entry.reward >= 1 or entry.items ~= nil, id .. ": a goal pays AzeCoin or items")
                    if entry.items then
                        local item = fresh(harness).Items.Get(entry.items.id)
                        harness.truthy(item and not item.unlisted or item ~= nil, id .. ": reward item exists")
                        harness.truthy(entry.items.count >= 1 and entry.items.count <= (item and (item.stack or 99) or 0), id .. ": item count")
                    end
                else
                    harness.truthy(entry.kind == (poolName == "active" and "run" or "best"), id .. ": kind")
                    harness.equal(#entry.rewards, 3, id .. ": three podium rewards")
                end
                if entry.kind == "run" then harness.truthy(entry.duration >= 60, id .. ": duration") end
                if not entry.retired then live = live + 1 end
            end
            harness.truthy(live >= (poolName == "weekly" and Challenges.WEEKLY_COUNT or 1), poolName .. " pool too small")
        end
        harness.equal(Challenges.BY_ID.multikill.rewards[1], 90 * C)
        harness.equal(Challenges.BY_ID.rush_kills.rewards[1], 225 * C)
        harness.equal(Challenges.BY_ID.rush_kills.rewards[3], 90 * C)
    end,

    ["challenges: the week set is frozen once seen"] = function(harness)
        local Challenges = fresh(harness).Challenges
        harness.equal(Challenges.Week("2026-W50").tasks[1], "bugs20")
        Challenges.BY_ID.bugs20.retired = true
        harness.equal(Challenges.Week("2026-W50").tasks[1], "bugs20")
        harness.equal(Challenges.Week("2026-W50").active, "rush_kills")
    end,

    ["challenges: only the 3 newest weeks are kept"] = function(harness)
        local Challenges = fresh(harness).Challenges
        for _, weekKey in ipairs({ "2026-W50", "2026-W51", "2026-W52", "2026-W53" }) do Challenges.Week(weekKey) end
        local weeks = Challenges.State().weeks
        harness.equal(weeks["2026-W50"], nil)
        harness.truthy(weeks["2026-W51"] and weeks["2026-W52"] and weeks["2026-W53"])
    end,

    ["challenges: garbage in the saved state is dropped alone"] = function(harness)
        local addon = fresh(harness)
        local Challenges = addon.Challenges
        local caught = { challenges = {
            weeks = {
                ["2026-W50"] = { tasks = { "bugs20", "beasts50", "multikill", "talk15" }, active = "rush_kills",
                    progress = { bugs20 = 7, nope = 3, beasts50 = "x", multikill = 1.5 }, done = { talk15 = true, nope = true },
                    talked = { [7737] = true, x = true }, run = 5 },
                ["bogus"] = { tasks = {} },
                ["2026-W51"] = { tasks = { "nope" }, active = "rush_talk" },
            },
            paid = { ["nope:2026-W50"] = 1, ["bugs20:2026-W50"] = 20000, ["bugs20:x"] = 1 },
        } }
        harness.equal(Challenges.SanitizePersisted(caught), true)
        local state = caught.challenges
        local week = state.weeks["2026-W50"]
        harness.truthy(week, "the valid week stays")
        harness.equal(week.progress.bugs20, 7); harness.equal(week.progress.nope, nil)
        harness.equal(week.progress.beasts50, nil); harness.equal(week.progress.multikill, nil)
        harness.equal(week.done.talk15, true); harness.equal(week.done.nope, nil)
        harness.equal(week.talked[7737], true); harness.equal(week.talked.x, nil); harness.equal(week.talkedCount, 1)
        harness.equal(state.weeks.bogus, nil); harness.equal(state.weeks["2026-W51"], nil)
        harness.equal(state.paid["bugs20:2026-W50"], 20000); harness.equal(state.paid["nope:2026-W50"], nil)
        harness.equal(state.paid["bugs20:x"], nil)
        harness.equal(week.run, nil, "a bad run is dropped, its week stays")
        harness.equal(Challenges.SanitizePersisted({}), false)
        harness.equal(Challenges.SanitizePersisted(caught), false, "clean state needs no repair")
    end,

    ["challenges: nothing counts while grouped and nothing catches up"] = function(harness)
        local addon = fresh(harness)
        for index = 1, 5 do kill(addon, { type = 1 }, index * 10, true) end
        harness.equal(addon.Challenges.Week("2026-W50").progress.beasts50, nil)
        local events, changed = kill(addon, { type = 1 }, 100, false)
        harness.equal(#events, 0); harness.equal(changed, true)
        harness.equal(addon.Challenges.Week("2026-W50").progress.beasts50, 1)
    end,

    ["challenges: bug family filter in enUS and deDE, type and class filters"] = function(harness)
        local Challenges = fresh(harness).Challenges
        local BY_ID = Challenges.BY_ID
        harness.equal(Challenges.Matches(BY_ID.bugs20, { family = "Spider" }), true)
        harness.equal(Challenges.Matches(BY_ID.bugs20, { family = "Spinne" }), true)
        harness.equal(Challenges.Matches(BY_ID.bugs20, { family = "Skorpid" }), true)
        harness.equal(Challenges.Matches(BY_ID.bugs20, { family = "Wolf" }), false)
        harness.equal(Challenges.Matches(BY_ID.bugs20, {}), false)
        harness.equal(Challenges.Matches(BY_ID.elites10, { cls = "rareelite" }), true)
        harness.equal(Challenges.Matches(BY_ID.elites10, { cls = "normal" }), false)
        harness.equal(Challenges.Matches(BY_ID.beasts50, { type = 1 }), true)
        harness.equal(Challenges.Matches(BY_ID.beasts50, { type = 7 }), false)
        harness.equal(Challenges.Matches(BY_ID.kills100, {}), true)
    end,

    ["challenges: a goal completes once, keeps counting past its target and pays once"] = function(harness)
        local addon = fresh(harness)
        local completed = {}
        for index = 1, 25 do
            for _, event in ipairs((kill(addon, { family = "Spinne" }, index * 10))) do completed[#completed + 1] = event end
        end
        harness.equal(#completed, 1); harness.equal(completed[1].kind, "completed")
        harness.equal(completed[1].id, "bugs20"); harness.equal(completed[1].week, "2026-W50")
        harness.equal(addon.Challenges.Week("2026-W50").progress.bugs20, 25, "counts on past the target")
        harness.equal(addon.Challenges.Week("2026-W50").done.bugs20, true)
        local entries = challengeEntries(addon)
        harness.equal(#entries, 1); harness.equal(entries[1].a, 40 * C); harness.equal(entries[1].note, "bugs20 2026-W50")
        addon.Challenges.SanitizePersisted(addon.AzeCaught.State())
        harness.equal(addon.Challenges.Week("2026-W50").progress.bugs20, 25, "a value past the target survives the load")
        harness.equal(#(kill(addon, { family = "Spinne" }, 999)), 0, "no second completion")
        harness.equal(addon.Challenges.Week("2026-W50").progress.bugs20, 26)
        harness.equal(#challengeEntries(addon), 1, "paid once across a reload")
        local maximum = addon.Challenges.BY_ID.bugs20.maximum
        addon.Challenges.Week("2026-W50").progress.bugs20 = maximum
        kill(addon, { family = "Spinne" }, 2000)
        harness.equal(addon.Challenges.Week("2026-W50").progress.bugs20, maximum, "capped at its maximum")
    end,

    ["challenges: goal podium: after the week the top 3 who reached the target are paid by their amount"] = function(harness)
        local addon = fresh(harness)
        local Challenges, now = addon.Challenges, W50 + 3600
        for index = 1, 25 do kill(addon, { family = "Spider" }, index * 10, false, now) end
        Challenges.Publish(ME, now, true)
        local function records(others)
            local all = { [ME] = addon.Games.Get(ME) }
            for name, value in pairs(others) do all[name] = { name = name, challenges = { ["2026-W50"] = { bugs20 = value } } } end
            return all
        end
        local payments = Challenges.Payout(ME, records({ ["A-R"] = 30, ["B-R"] = 22, ["C-R"] = 19 }), W51 + addon.Boards.PAY_DELAY)
        local goal
        for _, payment in ipairs(payments) do if payment.id == "bugs20" then goal = payment end end
        harness.truthy(goal, "the goal task is settled")
        harness.equal(goal.kind, "goal"); harness.equal(goal.rank, 2); harness.equal(goal.amount, 60 * C)
        local function bugNotes()
            local notes = {}
            for _, entry in ipairs(challengeEntries(addon)) do
                if entry.note:find("bugs20", 1, true) then notes[#notes + 1] = entry.note end
            end
            return notes
        end
        harness.equal(table.concat(bugNotes(), ", "), "bugs20 2026-W50, bugs20 2026-W50 #2", "the target reward and the podium")
        Challenges.SanitizePersisted(addon.AzeCaught.State())
        harness.equal(#Challenges.Payout(ME, records({ ["A-R"] = 30 }), W51 + 7200), 0, "paid once across a reload")
        harness.equal(#bugNotes(), 2)
    end,

    ["challenges: goal podium: below the target or off the podium pays nothing extra"] = function(harness)
        local addon = fresh(harness)
        local Challenges, now = addon.Challenges, W50 + 3600
        for index = 1, 12 do kill(addon, { family = "Spider" }, index * 10, false, now) end
        Challenges.Publish(ME, now, true)
        local payments = Challenges.Payout(ME, { [ME] = addon.Games.Get(ME) }, W51 + addon.Boards.PAY_DELAY)
        for _, payment in ipairs(payments) do harness.truthy(payment.id ~= "bugs20", "12 of 20 is not ranked") end
        for _, entry in ipairs(challengeEntries(addon)) do harness.truthy(not entry.note:find("bugs20", 1, true), entry.note) end

        local other = fresh(harness)
        for index = 1, 21 do other.Challenges.Note(ME, "kills", 1, { family = "Spider" }, now, index * 10, false) end
        other.Challenges.Publish(ME, now, true)
        local all = { [ME] = other.Games.Get(ME) }
        for index = 1, 3 do all["T" .. index .. "-R"] = { name = "T" .. index .. "-R", challenges = { ["2026-W50"] = { bugs20 = 30 + index } } } end
        local found
        for _, payment in ipairs(other.Challenges.Payout(ME, all, W51 + other.Boards.PAY_DELAY)) do
            if payment.id == "bugs20" then found = payment end
        end
        harness.equal(found.rank, 4); harness.equal(found.amount, 0)
    end,

    ["challenges: multikill chains kills seen within 1.0 s"] = function(harness)
        local addon = fresh(harness)
        for _, clock in ipairs({ 10.0, 10.9, 11.8, 13.0, 13.5 }) do kill(addon, {}, clock) end
        harness.equal(addon.Challenges.Week("2026-W50").progress.multikill, 3)
        kill(addon, {}, 13.9, true)
        kill(addon, {}, 14.3)
        harness.equal(addon.Challenges.Week("2026-W50").progress.multikill, 3, "a grouped kill breaks the chain")
    end,

    ["challenges: talking to the same NPC twice counts once; at most 500 a week"] = function(harness)
        local addon = fresh(harness)
        local Challenges = addon.Challenges
        Challenges.Note(ME, "npcTalk", 1, { npc = 7737 }, addon.Utility.Now(), 1, false)
        Challenges.Note(ME, "npcTalk", 1, { npc = 7737 }, addon.Utility.Now(), 2, false)
        harness.equal(Challenges.Week("2026-W50").progress.talk15, 1)
        for npc = 1, 600 do Challenges.Note(ME, "npcTalk", 1, { npc = npc }, addon.Utility.Now(), 3, false) end
        harness.equal(Challenges.Week("2026-W50").talkedCount, 500)
        harness.equal(Challenges.Week("2026-W50").progress.talk15, 500, "counts on past the target up to the NPC limit")
        harness.equal(Challenges.Week("2026-W50").done.talk15, true)
    end,

    ["challenges: foot distance drops jumps, mounts, map changes and the first sample after loading"] = function(harness)
        local addon = fresh(harness, W51 + 3600)
        local results = walk(addon, {}, { { 0, 0 }, { 10, 0 }, { 20, 0 }, { 60, 0 }, { 70, 0, onFoot = false },
            { 80, 0, map = 2 }, { 90, 0, map = 2, afterLoading = true } })
        harness.equal(addon.Challenges.Week("2026-W51").progress.walk2000, 20)
        harness.equal(results[1].broken, true, "no previous position")
        harness.equal(results[2].broken, false); harness.equal(results[2].yards, 10)
        for index = 4, 7 do
            harness.equal(results[index].yards, 0, "sample " .. index); harness.equal(results[index].broken, true, "sample " .. index)
        end
    end,

    ["challenges: a stretch ends after 3 s still; best keeps the longest"] = function(harness)
        local addon = fresh(harness, W51 + 3600)
        local foot = {}
        local _, clock = walk(addon, foot, { { 0, 0 }, { 10, 0 }, { 20, 0 }, { 30, 0 } })
        _, clock = walk(addon, foot, { { 30, 0 }, { 30, 0 }, { 30, 0 }, { 30, 0 }, { 30, 0 }, { 30, 0 } }, clock)
        walk(addon, foot, { { 40, 0 }, { 50, 0 } }, clock)
        local week = addon.Challenges.Week("2026-W51")
        harness.equal(week.progress.longwalk, 30)
        harness.equal(week.progress.walk2000, 50)
    end,

    ["challenges: one run a week; grouped start refused"] = function(harness)
        local addon = fresh(harness)
        local Challenges, now = addon.Challenges, W50 + 3600
        local ok, reason = Challenges.CanStart(now, true)
        harness.equal(ok, false); harness.equal(reason, "grouped")
        harness.equal(Challenges.Start(ME, now, true), false)
        harness.equal(Challenges.Start(ME, now, false), true)
        ok, reason = Challenges.CanStart(now + 10, false)
        harness.equal(ok, false); harness.equal(reason, "running")
        Challenges.Tick(now + 300, false)
        ok, reason = Challenges.CanStart(now + 400, false)
        harness.equal(ok, false); harness.equal(reason, "done")
        harness.equal((Challenges.CanStart(W51 + 10, false)), true, "a new week, a new run")
        harness.equal(Challenges.RunOf("2026-W50").id, "rush_kills")
    end,

    ["challenges: a run counts only inside its timer and ends once"] = function(harness)
        local addon = fresh(harness)
        local Challenges, now = addon.Challenges, W50 + 3600
        Challenges.Start(ME, now, false)
        kill(addon, {}, 10, false, now + 10)
        kill(addon, {}, 20, false, now + 299)
        kill(addon, {}, 30, false, now + 301)
        harness.equal(Challenges.Tick(now + 299, false), nil)
        local ended = Challenges.Tick(now + 300, false)
        harness.equal(ended.kind, "runEnded"); harness.equal(ended.id, "rush_kills")
        harness.equal(ended.week, "2026-W50"); harness.equal(ended.value, 2)
        harness.equal(Challenges.Tick(now + 301, false), nil, "ends once")
        harness.equal(Challenges.RunOf("2026-W50").state, "done")
    end,

    ["challenges: joining a group ends the run with the score so far"] = function(harness)
        local addon = fresh(harness)
        local Challenges, now = addon.Challenges, W50 + 3600
        Challenges.Start(ME, now, false)
        kill(addon, {}, 10, false, now + 5); kill(addon, {}, 20, false, now + 6)
        local ended = Challenges.Tick(now + 50, true)
        harness.equal(ended.value, 2); harness.equal(Challenges.RunOf("2026-W50").state, "done")
        kill(addon, {}, 30, false, now + 60)
        harness.equal(Challenges.RunOf("2026-W50").score, 2)
    end,

    ["challenges: a /reload mid-run resumes; a login past the end time ends it"] = function(harness)
        local addon = fresh(harness)
        local Challenges, now = addon.Challenges, W50 + 3600
        Challenges.Start(ME, now, false)
        kill(addon, {}, 10, false, now + 5)
        harness.equal(Challenges.SanitizePersisted(addon.AzeCaught.State()), false)
        harness.equal(Challenges.Tick(now + 100, false), nil)
        harness.equal(Challenges.RunOf("2026-W50").state, "running")
        kill(addon, {}, 20, false, now + 110)
        local ended = Challenges.Tick(now + 900, false)
        harness.equal(ended.value, 2)
    end,

    ["challenges: a run across the Monday reset belongs to its start week; its kills count for the new week's tasks"] = function(harness)
        local addon = fresh(harness, W51 - 120)
        local Challenges = addon.Challenges
        Challenges.Start(ME, W51 - 120, false)
        kill(addon, {}, 10, false, W51 + 60)
        local run = Challenges.RunOf("2026-W50")
        harness.equal(run.week, "2026-W50"); harness.equal(run.score, 1)
        harness.equal(Challenges.Week("2026-W51").progress.kills100, 1)
        harness.equal(Challenges.RunOf("2026-W51"), nil)
    end,

    ["challenges: section round trip and garbage dropped alone"] = function(harness)
        local addon = fresh(harness)
        local Challenges, now = addon.Challenges, W50 + 3600
        for index = 1, 3 do kill(addon, { type = 1 }, index * 10, false, now) end
        Challenges.Start(ME, now, false)
        kill(addon, {}, 100, false, now + 5)
        local section = Challenges.BuildSection(now + 6)
        harness.equal(section["2026-W50"].beasts50, 3)
        harness.equal(section["2026-W50"].run.id, "rush_kills"); harness.equal(section["2026-W50"].run.s, 1)
        harness.equal(section["2026-W50"].run.f, 0)
        local clean = Challenges.SanitizeSection(section, now + 6)
        harness.equal(clean["2026-W50"].beasts50, 3); harness.equal(clean["2026-W50"].run.s, 1)

        local many = {}
        for _, entry in ipairs(Challenges.WEEKLY) do many[entry.id] = 1 end
        for index = 1, 5 do many["x" .. index] = 1 end
        local forged = Challenges.SanitizeSection({
            ["2026-W50"] = { beasts50 = 3, nope = 4, bugs20 = 1.5, talk15 = 501, multikill = -1, run = "x" },
            ["2026-W49"] = { beasts50 = 2, run = { id = "rush_talk", s = 4, f = 2 } },
            ["2026-W48"] = many,
            ["2026-W52"] = { beasts50 = 1 },
            ["bogus"] = { beasts50 = 1 },
        }, now + 6)
        harness.equal(forged["2026-W50"].beasts50, 3)
        harness.equal(forged["2026-W50"].nope, nil); harness.equal(forged["2026-W50"].bugs20, nil)
        harness.equal(forged["2026-W50"].talk15, nil, "over its maximum"); harness.equal(forged["2026-W50"].multikill, nil)
        harness.equal(forged["2026-W50"].run, nil)
        harness.equal(forged["2026-W49"].beasts50, 2); harness.equal(forged["2026-W49"].run, nil, "bad finished flag")
        harness.equal(forged["2026-W48"], nil, "more than 16 ids"); harness.equal(forged["2026-W52"], nil, "a future week")
        harness.equal(forged.bogus, nil)
        harness.equal(Challenges.SanitizeSection("x", now), nil)
    end,

    ["challenges: publish waits 30 s unless forced"] = function(harness)
        local addon = fresh(harness)
        local Challenges, now = addon.Challenges, W50 + 3600
        kill(addon, { type = 1 }, 10, false, now)
        harness.equal(Challenges.Publish(ME, now, false), true)
        kill(addon, { type = 1 }, 20, false, now + 10)
        harness.equal(Challenges.Publish(ME, now + 10, false), false)
        harness.equal(addon.Games.Get(ME).challenges["2026-W50"].beasts50, 1)
        harness.equal(Challenges.Publish(ME, now + 11, true), true)
        harness.equal(addon.Games.Get(ME).challenges["2026-W50"].beasts50, 2)
        harness.equal(Challenges.Publish(ME, now + 41, false), true)
    end,

    ["challenges: best-of and run podiums paid once after the week ended"] = function(harness)
        local addon = fresh(harness)
        local Challenges, now = addon.Challenges, W50 + 3600
        for _, clock in ipairs({ 10, 10.5, 11, 11.5 }) do kill(addon, {}, clock, false, now) end   -- multikill 4
        Challenges.Start(ME, now, false)
        for index = 1, 9 do kill(addon, {}, 100 + index * 5, false, now + index) end
        Challenges.Tick(now + 400, false)
        Challenges.Publish(ME, now + 400, true)
        local records = { [ME] = addon.Games.Get(ME), ["Top-R"] = { name = "Top-R", challenges = { ["2026-W50"] = { multikill = 9 } } } }
        for index = 1, 30 do
            records["P" .. index .. "-R"] = { name = "P" .. index .. "-R", challenges = { ["2026-W50"] = { multikill = 2, run = { id = "rush_kills", s = 3, f = 1 } } } }
        end
        harness.equal(#Challenges.Payout(ME, records, W51 + addon.Boards.PAY_DELAY - 1), 0, "not before the pay delay")
        local payments = Challenges.Payout(ME, records, W51 + addon.Boards.PAY_DELAY)
        local byID = {}
        for _, payment in ipairs(payments) do byID[payment.id] = payment end
        harness.equal(byID.multikill.rank, 2); harness.equal(byID.multikill.amount, 60 * C)
        harness.equal(byID.rush_kills.rank, 1); harness.equal(byID.rush_kills.amount, 225 * C)
        harness.equal(#challengeEntries(addon), 2)
        Challenges.SanitizePersisted(addon.AzeCaught.State())
        harness.equal(#Challenges.Payout(ME, records, W51 + 7200), 0, "paid once")
        harness.equal(#challengeEntries(addon), 2)
    end,

    ["challenges: a running run is ranked and marked running"] = function(harness)
        local Challenges = fresh(harness).Challenges
        local records = {
            ["A-R"] = { name = "A-R", challenges = { ["2026-W50"] = { run = { id = "rush_kills", s = 5, f = 0 } } } },
            ["B-R"] = { name = "B-R", challenges = { ["2026-W50"] = { run = { id = "rush_kills", s = 7, f = 1 } } } },
            ["C-R"] = { name = "C-R", challenges = { ["2026-W50"] = { run = { id = "rush_talk", s = 9, f = 1 } }, ["2026-W49"] = {} } },
        }
        local rows = Challenges.Ranking(records, "rush_kills", "2026-W50", "A-R")
        harness.equal(#rows, 2)
        harness.equal(rows[1].nameRaw, "B-R"); harness.equal(rows[1].running, false)
        harness.equal(rows[2].nameRaw, "A-R"); harness.equal(rows[2].running, true); harness.equal(rows[2].mine, true)
    end,

    ["challenges: peer completions are announced once, first sight is silent"] = function(harness)
        local Challenges = fresh(harness).Challenges
        local seen = {}
        local records = { ["A-R"] = { name = "A-R", challenges = { ["2026-W50"] = { bugs20 = 20 } } },
            [ME] = { name = ME, challenges = { ["2026-W50"] = { talk15 = 15 } } } }
        harness.equal(#Challenges.PeerCompletions(records, ME, seen), 0, "first sight is a baseline")
        records["A-R"].challenges["2026-W50"].talk15 = 15
        records["A-R"].challenges["2026-W50"].run = { id = "rush_kills", s = 4, f = 1 }
        records["A-R"].challenges["2026-W50"].beasts50 = 10
        for index = 1, 30 do
            records["P" .. index .. "-R"] = { name = "P" .. index .. "-R", challenges = {} }
        end
        local found = Challenges.PeerCompletions(records, ME, seen)
        harness.equal(#found, 2)
        local kinds = {}
        for _, completion in ipairs(found) do harness.equal(completion.name, "A-R"); kinds[completion.id] = completion.kind end
        harness.equal(kinds.talk15, "goal"); harness.equal(kinds.rush_kills, "run")
        harness.equal(#Challenges.PeerCompletions(records, ME, seen), 0, "announced once")
        for index = 1, 30 do records["P" .. index .. "-R"].challenges["2026-W50"] = { kills100 = 100 + index } end
        harness.equal(#Challenges.PeerCompletions(records, ME, seen), 30)
    end,

    ["challenges: ledger lines name the task and the place"] = function(harness)
        local addon = fresh(harness)
        local now = W50 + 3600
        addon.Wallet.Earn(ME, 40 * C, "challenge", now, "bugs20 2026-W50")
        addon.Wallet.Earn(ME, 40 * C, "challenge", now, "multikill 2026-W50 #2")
        addon.Wallet.Earn(ME, 40 * C, "challenge", now, "gone 2026-W50 #2")
        local texts = {}
        for _, row in ipairs(addon.Model.WalletHistory(ME, 10)) do texts[#texts + 1] = row.text end
        local all = table.concat(texts, " | ")
        harness.truthy(all:find("Challenge Kill 20 spiders or scorpids done", 1, true), all)
        harness.truthy(all:find("Challenge Highest multikill: place 2", 1, true), all)
        local plain = 0
        for _, text in ipairs(texts) do if text == "Challenge" then plain = plain + 1 end end
        harness.equal(plain, 1, "an unknown id reads as plain Challenge: " .. all)
    end,

    ["challenges: a week older than the current and the two before is dropped, never paid twice when its mark expires"] = function(harness)
        local addon = fresh(harness)
        local Challenges, now = addon.Challenges, W50 + 3600
        for _, clock in ipairs({ 10, 10.5, 11 }) do kill(addon, {}, clock, false, now) end   -- multikill 3 in W50
        Challenges.Publish(ME, now, true)
        local records = { [ME] = addon.Games.Get(ME) }
        local later = W50 + 2 * WEEK + 3600   -- 2026-W52: W50 is paid
        harness.clock = later
        Challenges.Week("2026-W52")
        harness.equal(#Challenges.Payout(ME, records, later), 1)
        harness.equal(#challengeEntries(addon), 1)
        local back = W50 + 8 * WEEK + 3600     -- 2027-W05, more than PAID_DAYS later
        harness.clock = back
        Challenges.Week("2027-W05")
        Challenges.Payout(ME, records, back)
        Challenges.Payout(ME, records, back + 60)
        harness.equal(#challengeEntries(addon), 1, "W50 is not paid again")
        harness.equal(Challenges.State().weeks["2026-W50"], nil, "W50 is no longer kept")
        Challenges.State().weeks["2026-W50"] = Challenges.State().weeks["2027-W05"]
        Challenges.SanitizePersisted(addon.AzeCaught.State())
        harness.equal(Challenges.State().weeks["2026-W50"], nil, "the load drops it too")
    end,

    ["challenges: a multikill in progress shows its count, the time left to extend it and the best to beat"] = function(harness)
        local addon = fresh(harness)
        local Challenges = addon.Challenges
        harness.equal(Challenges.MultikillState(5), nil, "no kill yet")
        kill(addon, {}, 10); kill(addon, {}, 10.5)
        local state = Challenges.MultikillState(10.7)
        harness.equal(state.count, 2); harness.equal(state.best, 2)
        harness.truthy(math.abs(state.left - 0.8) < 1e-9, tostring(state.left))
        harness.equal(state.window, Challenges.CHAIN_WINDOW)
        harness.equal(Challenges.MultikillState(11.6), nil, "the window ran out")
        kill(addon, {}, 20, true)
        harness.equal(Challenges.MultikillState(20.1), nil, "a grouped kill shows nothing")
        local other = fresh(harness, W51 + 3600)   -- W51 has no multikill task and no multikill run
        other.Challenges.Note(ME, "kills", 1, {}, W51 + 3600, 10, false)
        harness.equal(other.Challenges.MultikillState(10.2), nil, "nothing to show without a multikill challenge")
    end,

    ["challenges: during a multikill run the run's multikill is shown, its best is the run score"] = function(harness)
        local W53 = W50 + 3 * WEEK                  -- 2026-W53: active rush_multi
        local addon = fresh(harness, W53 + 3600)
        local Challenges, now = addon.Challenges, W53 + 3600
        for _, clock in ipairs({ 1, 1.5, 2 }) do kill(addon, {}, clock, false, now) end   -- week multikill 3, before the run
        Challenges.Start(ME, now, false)
        kill(addon, {}, 50, false, now + 10)
        local state = Challenges.MultikillState(50.2)
        harness.equal(state.count, 1); harness.equal(state.best, 1, "the run's score so far, not the week's best 3")
    end,

    ["challenges: a book task pays its spellbook once with the AzeCoin; ranks pay 50% more"] = function(harness)
        local addon = fresh(harness)
        local Challenges, Items = addon.Challenges, addon.Items
        local book = Challenges.BookFor("2026-W50", "bugs20")
        harness.truthy(book and book.rarity == "common", "bugs20 pays a common book")
        local bookID = Items.BookID(book.id)
        for index = 1, 25 do kill(addon, { family = "Spinne" }, index * 10) end
        harness.equal(Items.Count(bookID), 1, "the book with the coins")
        harness.equal(#challengeEntries(addon), 1)
        Challenges.SanitizePersisted(addon.AzeCaught.State())
        addon.Items.SanitizePersisted(addon.AzeCaught.State())
        kill(addon, { family = "Spinne" }, 999)
        harness.equal(Items.Count(bookID), 1, "once across a reload")
        Challenges.ResetWeek("2026-W50")
        for index = 1, 20 do kill(addon, { family = "Spinne" }, 2000 + index * 10) end
        harness.equal(Items.Count(bookID), 2, "a reset week pays again (dev reset)")
        harness.equal(Challenges.BY_ID.multikill.rewards[2], 60 * C)
        harness.equal(Challenges.BY_ID.rush_kills.rewards[2], 150 * C)
    end,

    ["challenges: the same book for everyone in a week, by rarity, only on the book tasks"] = function(harness)
        local first, second = fresh(harness), fresh(harness)
        local expected = { bugs20 = "common", walk2000 = "common", humans40 = "common", elites10 = "rare", kills100 = "rare",
            rares3 = "epic", dance10 = "common", upkill5 = "epic", zones6 = "rare", duels10 = "common",
            closecall5 = "rare" }
        for _, entry in ipairs(first.Challenges.WEEKLY) do
            harness.equal(entry.book, expected[entry.id], entry.id .. " book rarity")
            local book = first.Challenges.BookFor("2026-W51", entry.id)
            harness.equal(book and book.rarity, expected[entry.id], entry.id .. " pick")
            harness.equal(book and book.id, (second.Challenges.BookFor("2026-W51", entry.id) or {}).id, "same pick on another client")
            if book then harness.truthy(first.Items.Get(first.Items.BookID(book.id)), "the book item exists") end
        end
        harness.equal(first.Challenges.BookFor("2026-W51", "rush_kills"), nil, "runs pay no book")
        local picks = {}
        for week = 1, 40 do
            local key = ("2027-W%02d"):format(week)
            picks[first.Challenges.BookFor(key, "bugs20").id] = true
        end
        harness.truthy(first.Utility.Count(picks) > 10, "the pick changes with the week")
        for _, entry in ipairs(first.DuelAbilities.LIST) do if entry.rarity == "common" then entry.retired = true end end
        harness.equal(first.Challenges.BookFor("2026-W51", "bugs20"), nil, "no live ability of the rarity: no book")
    end,

    ["challenges: the kiss task joins the running week from its start time, also a week frozen before"] = function(harness)
        local addon = fresh(harness, KISS_FROM - 60)
        local Challenges = addon.Challenges
        local before = Challenges.Week("2026-W51", KISS_FROM - 60)
        local rotation = joined(Challenges.WeekSet("2026-W51").tasks)
        harness.equal(joined(before.tasks), rotation, "frozen W51 without it")
        harness.equal(joined(Challenges.Week("2026-W51", KISS_FROM).tasks), rotation .. " kiss15", "joins at its start")
        harness.equal(#Challenges.Week("2026-W51", KISS_FROM + 60).tasks, 5, "only once")
        harness.equal(joined(Challenges.Week("2026-W50", KISS_FROM).tasks), joined(Challenges.WeekSet("2026-W50").tasks),
            "an ended week stays as it was")
        local nextWeek = Challenges.Week("2026-W52", W51 + WEEK + 60)
        harness.equal(nextWeek.tasks[#nextWeek.tasks], "kiss15", "and every later week")
        harness.equal(#nextWeek.tasks, 5)
        Challenges.BY_ID.kiss15.retired = true
        harness.equal(#Challenges.Week("2026-W53", W51 + 2 * WEEK + 60).tasks, 4, "a retired special joins no new week")
    end,

    ["challenges: each kissed NPC counts once a week, not grouped; 15 pay 25 Heart Medallions once, no AzeCoin"] = function(harness)
        local now = KISS_FROM + 3600
        local addon = fresh(harness, now)
        local Challenges, Items = addon.Challenges, addon.Items
        local balance = addon.Wallet.Balance(ME)
        kiss(addon, 100, now); kiss(addon, 100, now)
        kiss(addon, 101, now, true)
        local week = Challenges.Week("2026-W51", now)
        harness.equal(week.progress.kiss15, 1, "the same NPC once, a grouped kiss not at all")
        harness.equal(week.progress.talk15, nil, "a kiss is no talk")
        local events
        for npc = 101, 114 do events = kiss(addon, npc, now) end
        harness.equal(week.progress.kiss15, 15)
        harness.equal(#events, 1); harness.equal(events[1].kind, "completed"); harness.equal(events[1].items, 25)
        harness.equal(Items.Count("heartMedallion"), 25)
        harness.equal(addon.Wallet.Balance(ME), balance, "no AzeCoin")
        harness.equal(Items.BoughtToday("heartMedallion", now), 0, "a reward is no purchase")
        events = kiss(addon, 115, now)
        harness.equal(week.progress.kiss15, 16, "counts on for the podium")
        harness.equal(#events, 0); harness.equal(Items.Count("heartMedallion"), 25, "paid once")
        -- the next week starts over
        local later = W51 + WEEK + 60
        kiss(addon, 100, later)
        harness.equal(Challenges.Week("2026-W52", later).progress.kiss15, 1)
    end,

    ["challenges: the kiss reward fills the bags up and says how many were given"] = function(harness)
        local now = KISS_FROM + 3600
        local addon = fresh(harness, now)
        addon.Items.Inventory().heartMedallion = addon.Items.MAXIMUM_STACK - 9
        local events
        for npc = 1, 15 do events = kiss(addon, npc, now) end
        harness.equal(events[1].items, 9)
        harness.equal(addon.Items.Count("heartMedallion"), addon.Items.MAXIMUM_STACK)
    end,

    ["challenges: kissed NPCs survive a reload, garbage is dropped; a peer's kiss15 value is kept"] = function(harness)
        local now = KISS_FROM + 3600
        local addon = fresh(harness, now)
        local Challenges = addon.Challenges
        kiss(addon, 100, now); kiss(addon, 101, now)
        local caught = { challenges = Challenges.State() }
        caught.challenges.weeks["2026-W51"].kissed[0] = true
        caught.challenges.weeks["2026-W51"].kissed.x = true
        Challenges.SanitizePersisted(caught)
        local week = caught.challenges.weeks["2026-W51"]
        harness.equal(week.kissedCount, 2); harness.truthy(week.kissed[100] and week.kissed[101])
        harness.equal(week.progress.kiss15, 2)
        local clean = Challenges.SanitizeSection({ ["2026-W51"] = { kiss15 = 7, nope = 3 } }, now)
        harness.equal(clean["2026-W51"].kiss15, 7); harness.equal(clean["2026-W51"].nope, nil)
    end,

    ["challenges: dance counts each NPC once a week, apart from kisses; 10 pay 30 AzeCoin and a common book once"] = function(harness)
        local now = W51 + 3600
        local addon = fresh(harness, now)
        local Challenges, Items = addon.Challenges, addon.Items
        local week = Challenges.Week("2026-W51", now)
        week.tasks[#week.tasks + 1] = "dance10"
        local function dance(npc, grouped) return Challenges.Note(ME, "dance", 1, { npc = npc }, now, 0, grouped or false) end
        local balance = addon.Wallet.Balance(ME)
        dance(100); dance(100); dance(101, true)
        harness.equal(week.progress.dance10, 1, "the same NPC once, a grouped dance not at all")
        Challenges.Note(ME, "kiss", 1, { npc = 101 }, now, 0, false)
        harness.equal(week.progress.dance10, 1, "a kiss is no dance")
        harness.equal(week.dancedCount, 1); harness.equal(week.kissedCount, 1)
        local events
        for npc = 101, 109 do events = dance(npc) end
        harness.equal(week.progress.dance10, 10)
        harness.equal(events[1] and events[1].id, "dance10")
        harness.equal(addon.Wallet.Balance(ME), balance + 30 * C)
        local book = Challenges.BookFor("2026-W51", "dance10")
        harness.truthy(book and book.rarity == "common", "dance10 pays a common book")
        harness.equal(Items.Count(Items.BookID(book.id)), 1)
        events = dance(110)
        harness.equal(#events, 0, "paid once")
        harness.equal(week.progress.dance10, 11, "counts on for the podium")
        harness.equal(addon.Wallet.Balance(ME), balance + 30 * C)
    end,

    ["challenges: danced NPCs survive a reload; an old week without them is repaired, kisses untouched"] = function(harness)
        local now = KISS_FROM + 3600
        local addon = fresh(harness, now)
        local Challenges = addon.Challenges
        local week = Challenges.Week("2026-W51", now)
        week.tasks[#week.tasks + 1] = "dance10"
        Challenges.Note(ME, "dance", 1, { npc = 100 }, now, 0, false)
        Challenges.Note(ME, "kiss", 1, { npc = 100 }, now, 0, false)
        local caught = addon.AzeCaught.State()
        caught.challenges.weeks["2026-W51"].danced[0] = true
        caught.challenges.weeks["2026-W51"].danced.x = true
        Challenges.SanitizePersisted(caught)   -- a /reload: the saved state is replaced by its clean copy
        week = Challenges.Week("2026-W51", now)
        harness.equal(week.dancedCount, 1); harness.truthy(week.danced[100] and not week.danced[0])
        Challenges.Note(ME, "dance", 1, { npc = 100 }, now, 0, false)
        harness.equal(week.progress.dance10, 1, "the same NPC after a reload")
        week.danced, week.dancedCount = nil, nil   -- a save from before dances
        Challenges.SanitizePersisted(caught)
        week = Challenges.Week("2026-W51", now)
        harness.equal(week.dancedCount, 0); harness.equal(next(week.danced), nil)
        harness.equal(week.kissedCount, 1); harness.truthy(week.kissed[100], "kisses untouched")
        week.danced, week.dancedCount = "garbage", nil   -- repaired in memory too
        week = Challenges.Week("2026-W51", now)
        harness.equal(week.dancedCount, 0); harness.equal(type(week.danced), "table")
    end,

    ["challenges: big game counts dragonkin, elementals and giants only; 15 pay 50 AzeCoin and no book"] = function(harness)
        local addon = fresh(harness)
        local Challenges = addon.Challenges
        local entry = Challenges.BY_ID.biggame15
        harness.equal(Challenges.Matches(entry, { type = 2 }), true, "dragonkin")
        harness.equal(Challenges.Matches(entry, { type = 4 }), true, "elemental")
        harness.equal(Challenges.Matches(entry, { type = 5 }), true, "giant")
        harness.equal(Challenges.Matches(entry, { type = 1 }), false, "a beast")
        harness.equal(Challenges.Matches(entry, {}), false, "a kill whose type was never read")
        harness.equal(Challenges.Matches(entry, nil), false)
        local week = Challenges.Week("2026-W50")
        week.tasks[#week.tasks + 1] = "biggame15"
        local balance = addon.Wallet.Balance(ME)
        kill(addon, { type = 1 }, 1); kill(addon, {}, 3)
        harness.equal(week.progress.biggame15, nil, "a beast and a type-less kill count nothing")
        local events
        for index = 1, 15 do events = kill(addon, { type = ({ 2, 4, 5 })[index % 3 + 1] }, index * 10) end
        harness.equal(week.progress.biggame15, 15)
        local paid
        for _, event in ipairs(events) do if event.id == "biggame15" then paid = true end end
        harness.truthy(paid, "completed on the 15th")
        harness.equal(addon.Wallet.Balance(ME), balance + 50 * C)
        harness.equal(Challenges.BookFor("2026-W50", "biggame15"), nil, "no book")
    end,

    ["challenges: level above: +3 and ?? count, +2 and an unknown level do not; 5 pay 60 AzeCoin and an epic book"] = function(harness)
        local addon = fresh(harness)
        local Challenges, Items = addon.Challenges, addon.Items
        local entry = Challenges.BY_ID.upkill5
        harness.equal(Challenges.Matches(entry, { level = 23, myLevel = 20 }), true, "+3")
        harness.equal(Challenges.Matches(entry, { level = 30, myLevel = 20 }), true, "+10")
        harness.equal(Challenges.Matches(entry, { level = 22, myLevel = 20 }), false, "+2")
        harness.equal(Challenges.Matches(entry, { hidden = true, myLevel = 20 }), true, "a skull (??), its real level unknown")
        harness.equal(Challenges.Matches(entry, { hidden = true, level = 22, myLevel = 20 }), true, "a skull counts even at +2")
        harness.equal(Challenges.Matches(entry, { myLevel = 20 }), false, "a level never read")
        harness.equal(Challenges.Matches(entry, { level = 23 }), false, "my level unknown")
        harness.equal(Challenges.Matches(entry, { level = "23", myLevel = 20 }), false, "garbage")
        harness.equal(Challenges.Matches(entry, nil), false)
        harness.equal(Challenges.Matches(Challenges.BY_ID.kills100, { level = 1, myLevel = 60 }), true, "other kill tasks ignore levels")
        local week = Challenges.Week("2026-W50")
        week.tasks[#week.tasks + 1] = "upkill5"
        local balance = addon.Wallet.Balance(ME)
        kill(addon, { level = 22, myLevel = 20 }, 1); kill(addon, { myLevel = 20 }, 3)
        harness.equal(week.progress.upkill5, nil, "+2 and an unknown level count nothing")
        local events
        for index = 1, 5 do events = kill(addon, { level = 25, myLevel = 20, hidden = index == 5 or nil }, index * 10) end
        harness.equal(week.progress.upkill5, 5)
        local paid
        for _, event in ipairs(events) do if event.id == "upkill5" then paid = true end end
        harness.truthy(paid, "completed on the 5th")
        harness.equal(addon.Wallet.Balance(ME), balance + 60 * C)
        local book = Challenges.BookFor("2026-W50", "upkill5")
        harness.truthy(book and book.rarity == "epic", "an epic book")
        harness.equal(Items.Count(Items.BookID(book.id)), 1)
    end,

    ["challenges: a zone counts once at 100 yards on foot; 6 zones pay 40 AzeCoin and a rare book once"] = function(harness)
        local addon = fresh(harness)
        local Challenges, Items = addon.Challenges, addon.Items
        local week = Challenges.Week("2026-W50")
        week.tasks[#week.tasks + 1] = "zones6"
        local now = addon.Utility.Now()
        local function walkIn(zone, yards, grouped) return Challenges.Note(ME, "zones", yards, { zone = zone }, now, 0, grouped or false) end
        local balance = addon.Wallet.Balance(ME)
        walkIn(1, 60); walkIn(2, 60)
        harness.equal(week.progress.zones6, nil, "60 + 60 along a border: neither zone counts yet")
        walkIn(1, 39.5)
        harness.equal(week.progress.zones6, nil, "99.5 yards are not 100")
        walkIn(1, 0.5)
        harness.equal(week.progress.zones6, 1, "100 yards")
        harness.equal(week.zoneYards[1], 100)
        walkIn(1, 500)
        harness.equal(week.progress.zones6, 1, "a zone counts once"); harness.equal(week.zoneYards[1], 100, "capped")
        Challenges.Note(ME, "footDistance", 500, {}, now, 0, false)
        harness.equal(week.progress.zones6, 1, "yards without a zone do not count")
        walkIn(3, 100, true)
        harness.equal(week.progress.zones6, 1, "grouped yards do not count"); harness.equal(week.zoneYards[3], nil)
        walkIn(nil, 100); walkIn("x", 100); walkIn(0, 100); walkIn(4, -5); walkIn(1.5, 100)
        harness.equal(week.progress.zones6, 1, "garbage zones and yards count nothing")
        local events
        for zone = 2, 6 do events = walkIn(zone, 100) end
        harness.equal(week.progress.zones6, 6)
        harness.equal(events[1] and events[1].id, "zones6")
        harness.equal(addon.Wallet.Balance(ME), balance + 40 * C)
        local book = Challenges.BookFor("2026-W50", "zones6")
        harness.truthy(book and book.rarity == "rare", "a rare book")
        harness.equal(Items.Count(Items.BookID(book.id)), 1)
        events = walkIn(7, 100)
        harness.equal(#events, 0, "paid once"); harness.equal(week.progress.zones6, 7, "counts on for the podium")
    end,

    ["challenges: zone yards survive a reload, are sanitized and capped at 200 maps"] = function(harness)
        local addon = fresh(harness)
        local Challenges = addon.Challenges
        local now = addon.Utility.Now()
        local week = Challenges.Week("2026-W50")
        week.tasks[#week.tasks + 1] = "zones6"
        Challenges.Note(ME, "zones", 60, { zone = 1415 }, now, 0, false)
        local caught = addon.AzeCaught.State()
        local raw = caught.challenges.weeks["2026-W50"].zoneYards
        raw[0], raw.x, raw[2.5], raw[7], raw[8], raw[9] = 50, 50, 50, 101, -1, "50"
        Challenges.SanitizePersisted(caught)   -- a /reload
        week = Challenges.Week("2026-W50")
        harness.equal(week.zoneYards[1415], 60, "kept")
        local count = 0
        for _ in pairs(week.zoneYards) do count = count + 1 end
        harness.equal(count, 1, "garbage dropped")
        Challenges.Note(ME, "zones", 40, { zone = 1415 }, now, 0, false)
        harness.equal(week.progress.zones6, 1, "the yards before the reload count")
        week.zoneYards = nil   -- a save from before zones
        Challenges.SanitizePersisted(caught)
        week = Challenges.Week("2026-W50")
        harness.equal(type(week.zoneYards), "table"); harness.equal(next(week.zoneYards), nil)
        week.zoneYards = "garbage"
        week = Challenges.Week("2026-W50")
        harness.equal(type(week.zoneYards), "table", "repaired in memory too")
        for zone = 1, Challenges.MAXIMUM_ZONES + 5 do Challenges.Note(ME, "zones", 1, { zone = zone }, now, 0, false) end
        count = 0
        for _ in pairs(week.zoneYards) do count = count + 1 end
        harness.equal(count, Challenges.MAXIMUM_ZONES, "at most 200 maps")
        Challenges.Note(ME, "zones", 99, { zone = 1 }, now, 0, false)
        harness.equal(week.zoneYards[1], 100, "a known map still adds up when the cap is reached")
        Challenges.ResetWeek("2026-W50")
        harness.equal(next(Challenges.Week("2026-W50").zoneYards), nil, "the dev reset clears them")
    end,

    ["challenges: swimming counts its own yards apart from walking; 500 pay 30 AzeCoin and no book"] = function(harness)
        local addon = fresh(harness, W51 + 3600)   -- W51: walk2000
        local Challenges = addon.Challenges
        local now = addon.Utility.Now()
        local week = Challenges.Week("2026-W51", now)
        week.tasks[#week.tasks + 1] = "swim500"
        local function swim(yards, grouped) return Challenges.Note(ME, "swimDistance", yards, nil, now, 0, grouped or false) end
        local balance = addon.Wallet.Balance(ME)
        swim(0.6)
        harness.equal(week.progress.swim500, nil, "less than a yard waits in its carry")
        swim(0.6)
        harness.equal(week.progress.swim500, 1, "the carry adds up")
        Challenges.Note(ME, "footDistance", 10.6, {}, now, 0, false)
        harness.equal(week.progress.swim500, 1, "walking is not swimming")
        harness.equal(week.progress.walk2000, 10, "and swimming carry does not leak into walking")
        swim(50, true)
        harness.equal(week.progress.swim500, 1, "grouped yards do not count")
        swim(-5); swim("x")
        harness.equal(week.progress.swim500, 1, "garbage yards count nothing")
        harness.equal(week.progress.walk2000, 10, "swimming never counts on foot")
        local events
        for _ = 1, 50 do events = swim(10) end
        harness.equal(week.progress.swim500, 501)
        harness.equal(events[1] and events[1].id, "swim500", "completed on the last swim")
        harness.equal(addon.Wallet.Balance(ME), balance + 30 * C)
        harness.equal(Challenges.BookFor("2026-W51", "swim500"), nil, "no book")
        events = swim(10)
        harness.equal(#events, 0, "paid once")
    end,

    ["challenges: a fishing catch counts once per 3 seconds; 20 pay 40 AzeCoin and no book"] = function(harness)
        local addon = fresh(harness)
        local Challenges = addon.Challenges
        local now = addon.Utility.Now()
        local week = Challenges.Week("2026-W50", now)
        week.tasks[#week.tasks + 1] = "fish20"
        local function fish(clock, grouped) return Challenges.Note(ME, "fish", 1, nil, now, clock, grouped or false) end
        local balance = addon.Wallet.Balance(ME)
        fish(100); fish(101); fish(102.9)
        harness.equal(week.progress.fish20, 1, "two loot windows of one catch count once")
        fish(103)
        harness.equal(week.progress.fish20, 2, "3 seconds after the last catch counts again")
        fish(110, true)
        harness.equal(week.progress.fish20, 2, "grouped catches do not count")
        Challenges.Note(ME, "kills", 1, { type = 1 }, now, 120, false)
        harness.equal(week.progress.fish20, 2, "a kill is not a catch")
        local events
        for index = 1, 18 do events = fish(200 + index * 10) end
        harness.equal(week.progress.fish20, 20)
        harness.equal(events[1] and events[1].id, "fish20", "completed on the 20th catch")
        harness.equal(addon.Wallet.Balance(ME), balance + 40 * C)
        harness.equal(Challenges.BookFor("2026-W50", "fish20"), nil, "no book")
        events = fish(1000)
        harness.equal(#events, 0, "paid once")
        harness.equal(week.progress.fish20, 21, "it keeps counting for the ranking")
    end,

    ["challenges: a won duel counts each NPC once; 10 pay 40 AzeCoin and a common book; the set survives a reload"] = function(harness)
        local addon = fresh(harness)
        local Challenges, Items = addon.Challenges, addon.Items
        local now = addon.Utility.Now()
        local week = Challenges.Week("2026-W50")
        week.tasks[#week.tasks + 1] = "duels10"
        local function win(npc, grouped) return Challenges.Note(ME, "duelWins", 1, { npc = npc }, now, 0, grouped or false) end
        local balance = addon.Wallet.Balance(ME)
        win(100); win(100)
        harness.equal(week.progress.duels10, 1, "the same NPC once a week")
        win(101, true); win(nil); win("x"); win(0)
        harness.equal(week.progress.duels10, 1, "grouped and garbage NPCs count nothing")
        kiss(addon, 102, now)
        harness.equal(week.progress.duels10, 1, "a kiss is not a duel"); harness.equal(week.duelled[102], nil)
        win(102)
        harness.equal(week.kissedCount, 1, "and a duel is not a kiss")
        local caught = addon.AzeCaught.State()
        local raw = caught.challenges.weeks["2026-W50"].duelled
        raw[0], raw.x = true, true
        Challenges.SanitizePersisted(caught)   -- a /reload
        week = Challenges.Week("2026-W50")
        harness.equal(week.duelledCount, 2); harness.truthy(week.duelled[100] and not week.duelled[0])
        win(100)
        harness.equal(week.progress.duels10, 2, "the same NPC after a reload")
        local events
        for npc = 200, 207 do events = win(npc) end
        harness.equal(week.progress.duels10, 10)
        harness.equal(events[1] and events[1].id, "duels10")
        harness.equal(addon.Wallet.Balance(ME), balance + 40 * C)
        local book = Challenges.BookFor("2026-W50", "duels10")
        harness.truthy(book and book.rarity == "common", "a common book")
        harness.equal(Items.Count(Items.BookID(book.id)), 1)
        week.duelled, week.duelledCount = nil, nil   -- a save from before duel wins
        Challenges.SanitizePersisted(caught)
        week = Challenges.Week("2026-W50")
        harness.equal(week.duelledCount, 0); harness.equal(next(week.duelled), nil)
        week.duelled = "garbage"
        week = Challenges.Week("2026-W50")
        harness.equal(type(week.duelled), "table", "repaired in memory too")
        win(300)
        Challenges.ResetWeek("2026-W50")
        harness.equal(Challenges.Week("2026-W50").duelledCount, 0, "the dev reset clears them")
    end,

    ["challenges: level 1 kills only: level 2, ?? and an unknown level do not; 20 pay 30 AzeCoin and no book"] = function(harness)
        local addon = fresh(harness)
        local Challenges = addon.Challenges
        local entry = Challenges.BY_ID.lvl1kill20
        harness.equal(Challenges.Matches(entry, { level = 1, myLevel = 60 }), true, "level 1")
        harness.equal(Challenges.Matches(entry, { level = 1 }), true, "my level does not matter")
        harness.equal(Challenges.Matches(entry, { level = 2, myLevel = 1 }), false, "level 2")
        harness.equal(Challenges.Matches(entry, { level = 1, hidden = true }), false, "a skull (??) never counts")
        harness.equal(Challenges.Matches(entry, { myLevel = 1 }), false, "a level never read")
        harness.equal(Challenges.Matches(entry, { level = "1" }), false, "garbage")
        harness.equal(Challenges.Matches(entry, nil), false)
        local week = Challenges.Week("2026-W50")
        week.tasks[#week.tasks + 1] = "lvl1kill20"
        local balance = addon.Wallet.Balance(ME)
        kill(addon, { level = 2 }, 1); kill(addon, {}, 3); kill(addon, { level = 1 }, 5, true)
        harness.equal(week.progress.lvl1kill20, nil, "level 2, unknown and grouped count nothing")
        local events
        for index = 1, 20 do events = kill(addon, { level = 1, myLevel = 40 }, index * 10) end
        harness.equal(week.progress.lvl1kill20, 20)
        local paid
        for _, event in ipairs(events) do if event.id == "lvl1kill20" then paid = true end end
        harness.truthy(paid, "completed on the 20th")
        harness.equal(addon.Wallet.Balance(ME), balance + 30 * C)
        harness.equal(Challenges.BookFor("2026-W50", "lvl1kill20"), nil, "no book")
    end,

    ["challenges: close call kills count below 25% health only; 5 pay 50 AzeCoin and a rare book"] = function(harness)
        local addon = fresh(harness)
        local Challenges = addon.Challenges
        local entry = Challenges.BY_ID.closecall5
        harness.equal(Challenges.Matches(entry, { healthPct = 20 }), true, "20%")
        harness.equal(Challenges.Matches(entry, { healthPct = 24.9 }), true, "just below")
        harness.equal(Challenges.Matches(entry, { healthPct = 25 }), false, "25% is not below 25%")
        harness.equal(Challenges.Matches(entry, { healthPct = 30 }), false, "30%")
        harness.equal(Challenges.Matches(entry, { healthPct = 0 }), false, "dead counts nothing")
        harness.equal(Challenges.Matches(entry, {}), false, "a health never read")
        harness.equal(Challenges.Matches(entry, { healthPct = "10" }), false, "garbage")
        harness.equal(Challenges.Matches(Challenges.BY_ID.kills100, { healthPct = 90 }), true, "other kill tasks ignore health")
        local week = Challenges.Week("2026-W50")
        week.tasks[#week.tasks + 1] = "closecall5"
        local balance = addon.Wallet.Balance(ME)
        kill(addon, { healthPct = 80 }, 1); kill(addon, {}, 3); kill(addon, { healthPct = 10 }, 5, true)
        harness.equal(week.progress.closecall5, nil, "full health, unknown and grouped count nothing")
        local events
        for index = 1, 5 do events = kill(addon, { healthPct = 12 }, index * 10) end
        harness.equal(week.progress.closecall5, 5)
        local paid
        for _, event in ipairs(events) do if event.id == "closecall5" then paid = true end end
        harness.truthy(paid, "completed on the 5th")
        harness.equal(addon.Wallet.Balance(ME), balance + 50 * C)
        local book = Challenges.BookFor("2026-W50", "closecall5")
        harness.equal(book and book.rarity, "rare", "a rare book")
    end,

    ["challenges: the kill streak grows per kill, a death or group ends it, the best stays and a reload keeps it"] = function(harness)
        local addon = fresh(harness)
        local Challenges = addon.Challenges
        local now = addon.Utility.Now()
        local week = Challenges.Week("2026-W50", now)
        week.tasks[#week.tasks + 1] = "untouch"
        for index = 1, 3 do kill(addon, { type = 1 }, index * 10, false, now) end
        harness.equal(week.progress.untouch, 3); harness.equal(week.streakNow, 3)
        local caught = addon.AzeCaught.State()
        caught.challenges.weeks["2026-W50"].streakNow = 3
        harness.equal(Challenges.SanitizePersisted(caught), false, "a /reload keeps the streak")
        week = Challenges.Week("2026-W50", now)
        kill(addon, {}, 100, false, now)
        harness.equal(week.progress.untouch, 4, "it continues after the reload")
        Challenges.EndStreak(now)
        harness.equal(week.streakNow, 0, "a death ends it")
        kill(addon, {}, 200, false, now)
        harness.equal(week.progress.untouch, 4, "the best stays"); harness.equal(week.streakNow, 1)
        kill(addon, {}, 210, true, now)
        harness.equal(week.streakNow, 1, "a grouped kill counts nothing")
        week.streakNow = "x"
        Challenges.SanitizePersisted(caught)
        week = Challenges.Week("2026-W50", now)
        harness.equal(week.streakNow, nil, "a garbage streak is dropped")
        kill(addon, {}, 300, false, now)
        harness.equal(week.streakNow, 1, "and starts again")
        week.streakNow = 10000
        kill(addon, {}, 400, false, now)
        harness.equal(week.streakNow, 10000, "capped at the maximum")
        harness.equal(week.progress.untouch, 10000)
        Challenges.ResetWeek("2026-W50")
        harness.equal(Challenges.Week("2026-W50", now).streakNow, 0, "the dev reset clears it")
    end,

    ["challenges: a kill streak over Monday: the new week starts at 0, a run's kills do not double it"] = function(harness)
        local addon = fresh(harness, W51 - 120)
        local Challenges = addon.Challenges
        local old = Challenges.Week("2026-W50", W51 - 120)
        old.tasks[#old.tasks + 1] = "untouch"
        kill(addon, {}, 10, false, W51 - 100); kill(addon, {}, 20, false, W51 - 90)
        harness.equal(old.progress.untouch, 2)
        local new = Challenges.Week("2026-W51", W51 + 10)
        new.tasks[#new.tasks + 1] = "untouch"
        kill(addon, {}, 30, false, W51 + 10)
        harness.equal(new.streakNow, 1, "the new week starts at 0"); harness.equal(old.progress.untouch, 2, "the old best is final")
        Challenges.Start(ME, W51 + 20, false)
        kill(addon, {}, 40, false, W51 + 30)
        harness.equal(new.streakNow, 2, "one kill during a run raises the streak once")
        Challenges.EndStreak(W51 + 40)
        harness.equal(old.streakNow, 2, "a death ends only the current week's streak")
        harness.equal(new.streakNow, 0)
    end,

    ["challenges: a bunny hop counts a jump after 3 yards on foot, only during its run"] = function(harness)
        local addon = fresh(harness)
        local Challenges, now = addon.Challenges, W50 + 3600
        local week = Challenges.Week("2026-W50", now)
        week.active = "rush_hop"
        local function jump(onFoot, grouped, at)
            return Challenges.Note(ME, "jumps", 1, { onFoot = onFoot ~= false }, at or now + 10, 0, grouped or false)
        end
        local function walkYards(yards) Challenges.Note(ME, "footDistance", yards, { broken = false }, now + 10, 0, false) end
        walkYards(5); jump()
        harness.equal(Challenges.RunOf("2026-W50"), nil, "no run, nothing counts")
        harness.truthy(Challenges.Start(ME, now, false))
        jump()
        harness.equal(week.run.score, 0, "yards before the run do not count for its first jump")
        walkYards(3); jump()
        harness.equal(week.run.score, 1, "3 yards on foot, then a jump")
        jump(); jump()
        harness.equal(week.run.score, 1, "jumping in place counts nothing")
        walkYards(2); jump()
        harness.equal(week.run.score, 1, "2 yards are not enough")
        walkYards(1); jump()
        harness.equal(week.run.score, 2, "every second jump at 2 yards apart")
        walkYards(5); jump(false)
        harness.equal(week.run.score, 2, "mounted or swimming counts nothing")
        jump()
        harness.equal(week.run.score, 3, "the yards stay for the next jump on foot")
        walkYards(5); jump(true, true)
        harness.equal(week.run.score, 3, "nothing counts in a group")
        walkYards(2.5); walkYards(0.6); jump()
        harness.equal(week.run.score, 4, "fractions of a yard add up")
        local ended = Challenges.Tick(now + 300, false)
        harness.equal(ended.id, "rush_hop"); harness.equal(ended.value, 4)
        walkYards(5); jump(true, false, now + 301)
        harness.equal(week.run.score, 4, "after the run nothing counts")
    end,

    ["challenges: the danced set is capped at the talked maximum"] = function(harness)
        local now = W51 + 3600
        local addon = fresh(harness, now)
        local Challenges = addon.Challenges
        local week = Challenges.Week("2026-W51", now)
        week.tasks[#week.tasks + 1] = "dance10"
        for npc = 1, Challenges.MAXIMUM_TALKED + 5 do Challenges.Note(ME, "dance", 1, { npc = npc }, now, 0, false) end
        harness.equal(week.dancedCount, Challenges.MAXIMUM_TALKED)
        harness.equal(week.progress.dance10, Challenges.MAXIMUM_TALKED)
    end,
}
