-- Survivor Dash (lane runner): the course generator, moves, collisions, gold and its cap, the stake, saved data, the
-- guild section and the projection.
local NOW = 1794873600   -- 2026-11-17 00:00 UTC
local ME = "Me-R"
local FRAME = 1 / 60
local DAY = 86400

local function fresh(harness)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = ME
    return addon
end

-- a run on a hand-made course: `obstacles` and `coins` only, nothing generated
local function handMade(LaneRunner, obstacles, coins, options)
    local run = LaneRunner.New(1, options)
    local course = run.course
    course.obstacles, course.coins, course.rows, course.nextZ = {}, {}, {}, 1e9
    for index, obstacle in ipairs(obstacles or {}) do
        obstacle.id, obstacle.previousZ = index, obstacle.z
        course.obstacles[index] = obstacle
    end
    for index, coin in ipairs(coins or {}) do
        coin.id = 1000 + index
        course.coins[index] = coin
    end
    return run
end

local function runFor(LaneRunner, run, seconds, perFrame)
    for _ = 1, math.floor(seconds / FRAME + 0.5) do
        if perFrame then perFrame(run) end
        LaneRunner.Step(run, FRAME)
        if run.finished then return end
    end
end

-- runs until the runner reaches `z` (or the run ends)
local function runTo(LaneRunner, run, z, perFrame)
    for _ = 1, 100000 do
        if run.finished or run.distance >= z then return end
        if perFrame then perFrame(run) end
        LaneRunner.Step(run, FRAME)
    end
end

-- A careful player: dodges blocked lanes early, jumps low barriers, rolls under high ones.
local function autopilot(LaneRunner)
    local function laneThreat(run, lane, reach)
        local x = LaneRunner.LaneX(lane)
        local nearest
        for _, obstacle in ipairs(run.course.obstacles) do
            if obstacle.lane == lane and obstacle.z + obstacle.length > run.distance - 0.5 and obstacle.z - run.distance < reach then
                local hasRamp = false
                if obstacle.kind == "train" and not obstacle.moving then
                    for _, other in ipairs(run.course.obstacles) do
                        if other.kind == "ramp" and other.lane == lane and math.abs(other.z + other.length - obstacle.z) < 0.01 then hasRamp = true end
                    end
                end
                local onTop = run.y >= LaneRunner.ROOF_HEIGHT - 0.5
                local blocked = obstacle.kind == "train" and not hasRamp and not onTop
                if obstacle.moving and not onTop then blocked = true end
                if blocked and (not nearest or obstacle.z < nearest) then nearest = obstacle.z end
            end
        end
        return nearest, x
    end
    return function(run)
        local reach = run.speed * 1.6 + 20
        local mine = laneThreat(run, run.lane, reach)
        local barrierClose = false
        for _, obstacle in ipairs(run.course.obstacles) do
            local ahead = obstacle.z + obstacle.length - run.distance
            if (obstacle.kind == "low" or obstacle.kind == "high") and ahead > -0.5 and ahead < run.speed * 0.35 + 1 then barrierClose = true end
        end
        if mine and not barrierClose and run.grounded and run.rolling <= 0 and run.x == LaneRunner.LaneX(run.lane) then
            local best, bestLane
            for _, lane in ipairs({ run.lane - 1, run.lane + 1, run.lane - 2, run.lane + 2 }) do
                if lane >= -1 and lane <= 1 then
                    local threat = laneThreat(run, lane, reach)
                    if not threat and not best then best, bestLane = true, lane end
                end
            end
            if bestLane then LaneRunner.Press(run, bestLane < run.lane and "left" or "right") end
        end
        for _, obstacle in ipairs(run.course.obstacles) do
            local ahead = obstacle.z - run.distance
            if obstacle.lane == run.lane and math.abs(run.x - LaneRunner.LaneX(run.lane)) < 0.3 then
                if obstacle.kind == "low" and ahead > 0 and ahead < run.speed * 0.2 + 0.6 and run.grounded and run.y < 0.5 then
                    LaneRunner.Press(run, "jump")
                elseif obstacle.kind == "high" and ahead > 0 and ahead < run.speed * 0.12 + 0.6 and run.rolling <= 0 and run.y < 0.5 then
                    LaneRunner.Press(run, "roll")
                end
            end
        end
    end
end

local function courseFingerprint(LaneRunner, seed, untilZ)
    local course = LaneRunner.NewCourse(seed)
    LaneRunner.Extend(course, untilZ)
    local parts = {}
    for _, row in ipairs(course.rows) do parts[#parts + 1] = ("%.2f:%s:%s"):format(row.z, row.kind, table.concat(row.lanes, ",")) end
    for _, obstacle in ipairs(course.obstacles) do
        parts[#parts + 1] = ("%s@%d:%.2f+%.2f"):format(obstacle.kind, obstacle.lane, obstacle.z, obstacle.length)
    end
    return table.concat(parts, ";"), course
end

return {
    ["lanes: targets pay a percent, at most the stake; the staked plays are a casino game of their own"] = function(harness)
        local addon = fresh(harness)
        local LaneRunner = addon.LaneRunner
        for index, target in ipairs(LaneRunner.TARGETS) do
            harness.truthy(target.pct > 100 and target.pct <= 200, "target " .. index)
            if index > 1 then harness.truthy(target.meters > LaneRunner.TARGETS[index - 1].meters) end
        end
        local kind = addon.Games.KINDS.dash
        harness.equal(kind.field, "dash"); harness.equal(kind.maximumWinFactor, 1); harness.equal(kind.minimumWinNet, 1)
        harness.truthy(LaneRunner.MOVING_LEAD > LaneRunner.TRAIN_SPEED * LaneRunner.TRAIN_TRIGGER
            / (LaneRunner.START_SPEED * LaneRunner.STUMBLE_SLOW + LaneRunner.TRAIN_SPEED),
            "an oncoming train never reaches back into the row before it")
    end,

    ["lanes: the same seed gives the same course; the daily seed changes with the server day"] = function(harness)
        local LaneRunner = fresh(harness).LaneRunner
        local first = courseFingerprint(LaneRunner, 4242, 3000)
        harness.equal(courseFingerprint(LaneRunner, 4242, 3000), first, "same seed, same course")
        harness.truthy(courseFingerprint(LaneRunner, 4243, 3000) ~= first, "another seed, another course")
        harness.equal(LaneRunner.DailySeed(NOW), LaneRunner.DailySeed(NOW + DAY - 1), "one seed per server day")
        local seen = {}
        for day = 0, 30 do
            local seed = LaneRunner.DailySeed(NOW + day * DAY)
            harness.truthy(not seen[seed], "day " .. day .. " repeats a seed")
            seen[seed] = true
        end
        -- a course generated in small steps (as a run extends it) equals one generated at once
        local course = LaneRunner.NewCourse(99)
        for z = 10, 3000, 7 do LaneRunner.Extend(course, z) end
        local stepped = {}
        for _, row in ipairs(course.rows) do stepped[#stepped + 1] = ("%.2f:%s:%s"):format(row.z, row.kind, table.concat(row.lanes, ",")) end
        local _, whole = courseFingerprint(LaneRunner, 99, 3000)
        for index, row in ipairs(whole.rows) do
            if row.z < 2990 then harness.equal(stepped[index], ("%.2f:%s:%s"):format(row.z, row.kind, table.concat(row.lanes, ","))) end
        end
    end,

    ["lanes: 10 000 generated rows each leave a passable lane, with room to switch lanes between rows"] = function(harness)
        local LaneRunner = fresh(harness).LaneRunner
        local switchDistance = 2 * LaneRunner.LANE_SPACING / LaneRunner.LANE_SPEED * LaneRunner.MAXIMUM_SPEED
        local rows, movingBefore = 0, 0
        for seed = 1, 20 do
            local course = LaneRunner.NewCourse(seed * 7919)
            LaneRunner.Extend(course, 60000)
            local previous
            for _, row in ipairs(course.rows) do
                rows = rows + 1
                local passable = false
                for _, kind in ipairs(row.lanes) do if LaneRunner.Passable(kind) then passable = true end end
                harness.truthy(passable, "row at " .. row.z .. " (" .. row.kind .. ") blocks every lane")
                if row.kind == "moving" and row.z < LaneRunner.MOVING_FROM_METERS then movingBefore = movingBefore + 1 end
                if previous then
                    harness.truthy(row.z - (previous.z + previous.length) >= switchDistance, "gap before " .. row.z)
                end
                previous = row
            end
        end
        harness.truthy(rows >= 10000, "only " .. rows .. " rows")
        harness.equal(movingBefore, 0, "no oncoming train before " .. LaneRunner.MOVING_FROM_METERS .. " m")
    end,

    ["lanes: A/D switch one lane and stop at the edge; a short tap is never lost"] = function(harness)
        local LaneRunner = fresh(harness).LaneRunner
        local run = handMade(LaneRunner)
        LaneRunner.Press(run, "right")
        runFor(LaneRunner, run, 0.2)
        harness.equal(run.lane, 1); harness.equal(run.x, LaneRunner.LANE_SPACING, "the switch takes under 0.2 s")
        LaneRunner.Press(run, "right")
        runFor(LaneRunner, run, 0.1)
        harness.equal(run.lane, 1, "no lane beyond the right edge")
        LaneRunner.Press(run, "left"); LaneRunner.Press(run, "left")
        runFor(LaneRunner, run, 0.4)
        harness.equal(run.lane, -1, "two taps in one frame are two switches")
        harness.equal(run.x, -LaneRunner.LANE_SPACING)
    end,

    ["lanes: a jump clears a low barrier, a roll passes under a high one; standing hits both head-on"] = function(harness)
        local LaneRunner = fresh(harness).LaneRunner
        local function barrierRun(kind, action)
            local run = handMade(LaneRunner, { { kind = kind, lane = 0, z = 20, length = LaneRunner.BARRIER_DEPTH } })
            runTo(LaneRunner, run, 40, function(current)
                local ahead = 20 - current.distance
                if action and ahead > 0 and ahead < current.speed * 0.15 + 0.5 then LaneRunner.Press(current, action) end
            end)
            return run
        end
        harness.equal(barrierRun("low", "jump").finished, false, "jumped over the low barrier")
        harness.equal(barrierRun("high", "roll").finished, false, "rolled under the high barrier")
        local standing = barrierRun("low", nil)
        harness.equal(standing.endReason, "crash"); harness.equal(standing.crashedInto.kind, "low")
        harness.equal(barrierRun("high", nil).endReason, "crash")
        harness.equal(barrierRun("high", "jump").endReason, "crash", "a jump does not clear a high barrier")
        -- a roll pressed in the air falls fast and rolls on landing
        local run = handMade(LaneRunner)
        LaneRunner.Press(run, "jump"); runFor(LaneRunner, run, 0.1)
        LaneRunner.Press(run, "roll")
        local landedAt
        runFor(LaneRunner, run, 1, function(current) if current.grounded and not landedAt then landedAt = current.time end end)
        harness.truthy(landedAt and landedAt < 0.1 + 0.25, "fast fall")
        harness.truthy(run.rolling > 0 or run.time - landedAt >= LaneRunner.ROLL_SECONDS - 0.02, "rolled on landing")
    end,

    ["lanes: a ramp lifts the runner onto the roof; it falls off the roof end and lands on the ground"] = function(harness)
        local LaneRunner = fresh(harness).LaneRunner
        local run = handMade(LaneRunner, {
            { kind = "ramp", lane = 0, z = 20, length = LaneRunner.RAMP_LENGTH },
            { kind = "train", lane = 0, z = 20 + LaneRunner.RAMP_LENGTH, length = 20 },
        })
        runTo(LaneRunner, run, 20 + LaneRunner.RAMP_LENGTH / 2)
        harness.truthy(math.abs(run.y - LaneRunner.ROOF_HEIGHT / 2) < 0.4, "halfway up the ramp: " .. run.y)
        runTo(LaneRunner, run, 40)
        harness.equal(run.finished, false, "no crash at the train front")
        harness.equal(run.y, LaneRunner.ROOF_HEIGHT, "on the roof")
        local events = {}
        runTo(LaneRunner, run, 60, function(current)
            for _, event in ipairs(LaneRunner.TakeEvents(current)) do events[#events + 1] = event.kind end
        end)
        harness.equal(run.y, 0); harness.truthy(run.grounded)
        harness.truthy(table.concat(events, ","):find("fall", 1, true) and table.concat(events, ","):find("land", 1, true), table.concat(events, ","))
    end,

    ["lanes: from a roof a jump and a lane switch land on the next train's roof"] = function(harness)
        local LaneRunner = fresh(harness).LaneRunner
        local run = handMade(LaneRunner, {
            { kind = "ramp", lane = 0, z = 10, length = LaneRunner.RAMP_LENGTH },
            { kind = "train", lane = 0, z = 10 + LaneRunner.RAMP_LENGTH, length = 20 },
            { kind = "train", lane = 1, z = 25, length = 40 },
        })
        runTo(LaneRunner, run, 30)
        harness.equal(run.y, LaneRunner.ROOF_HEIGHT)
        LaneRunner.Press(run, "jump"); LaneRunner.Press(run, "right")
        runTo(LaneRunner, run, 50)
        harness.equal(run.finished, false)
        harness.equal(run.lane, 1); harness.equal(run.y, LaneRunner.ROOF_HEIGHT, "landed on the other roof")
    end,

    ["lanes: a train front ends the run; a side hit stumbles back, a second one in the window is caught"] = function(harness)
        local LaneRunner = fresh(harness).LaneRunner
        local headOn = handMade(LaneRunner, { { kind = "train", lane = 0, z = 20, length = 20 } })
        runTo(LaneRunner, headOn, 30)
        harness.equal(headOn.endReason, "crash")
        -- the train is beside the runner, then it switches into it
        local run = handMade(LaneRunner, { { kind = "train", lane = 1, z = 10, length = 200 } })
        runTo(LaneRunner, run, 20)
        local speedBefore = run.speed
        LaneRunner.Press(run, "right")
        local stumbled
        runFor(LaneRunner, run, 0.3, function(current)
            for _, event in ipairs(LaneRunner.TakeEvents(current)) do if event.kind == "stumble" then stumbled = true end end
        end)
        harness.truthy(stumbled, "stumbled"); harness.equal(run.finished, false)
        harness.equal(run.lane, 0, "back in its lane"); harness.equal(run.x, 0)
        harness.truthy(run.speed < speedBefore, "slowed")
        harness.truthy(run.stumbleLeft > 0, "the chaser is shown")
        LaneRunner.Press(run, "right")
        runFor(LaneRunner, run, 0.3)
        harness.equal(run.endReason, "caught", "a second stumble within the window ends the run")
        -- after the window a side hit is a stumble again
        local later = handMade(LaneRunner, { { kind = "train", lane = 1, z = 10, length = 2000 } })
        runTo(LaneRunner, later, 20)
        LaneRunner.Press(later, "right"); runFor(LaneRunner, later, 0.3)
        runFor(LaneRunner, later, LaneRunner.STUMBLE_WINDOW_SECONDS + 0.5)
        harness.equal(later.stumbleLeft, 0)
        LaneRunner.Press(later, "right"); runFor(LaneRunner, later, 0.3)
        harness.equal(later.finished, false, "the window ended")
    end,

    ["lanes: an oncoming train starts moving near the runner and ends the run head-on"] = function(harness)
        local LaneRunner = fresh(harness).LaneRunner
        local run = handMade(LaneRunner, { { kind = "train", lane = 0, z = 100, length = 16, moving = true } })
        local started
        runTo(LaneRunner, run, 200, function(current)
            for _, event in ipairs(LaneRunner.TakeEvents(current)) do if event.kind == "train" then started = current.distance end end
        end)
        harness.truthy(started and 100 - started <= LaneRunner.TRAIN_TRIGGER + 1, "started at " .. tostring(started))
        harness.equal(run.endReason, "crash")
        harness.truthy(run.distance < 100, "met before its start position: " .. run.distance)
    end,

    ["lanes: a long frame is cut and stepped in ticks: no passing through a barrier"] = function(harness)
        local LaneRunner = fresh(harness).LaneRunner
        local run = handMade(LaneRunner)
        LaneRunner.Step(run, 5)
        harness.truthy(run.time <= LaneRunner.MAXIMUM_FRAME + 1e-9, "a 5 s frame is cut")
        local slow = handMade(LaneRunner, { { kind = "low", lane = 0, z = 30, length = LaneRunner.BARRIER_DEPTH } })
        slow.time = 1000   -- top speed
        for _ = 1, 200 do LaneRunner.Step(slow, 0.1) if slow.finished then break end end
        harness.equal(slow.endReason, "crash", "10 frames per second still hit the barrier")
    end,

    ["lanes: coins pay up to the daily cap, later ones are stripped; an unfinished run pays nothing"] = function(harness)
        local addon = fresh(harness)
        local LaneRunner = addon.LaneRunner
        local coins = {}
        for index = 1, 20 do coins[index] = { lane = 0, z = 10 + index * 2, y = 0.8 } end
        local run = handMade(LaneRunner, {}, coins, { capLeft = 5 * LaneRunner.COIN_COPPER })
        local paidEvents, strippedEvents = 0, 0
        runTo(LaneRunner, run, 60, function(current)
            for _, event in ipairs(LaneRunner.TakeEvents(current)) do
                if event.kind == "coin" then if event.pays then paidEvents = paidEvents + 1 else strippedEvents = strippedEvents + 1 end end
            end
        end)
        harness.equal(run.coins, 20); harness.equal(paidEvents, 5); harness.equal(strippedEvents, 15)
        harness.equal(run.gold, 5 * LaneRunner.COIN_COPPER); harness.equal(LaneRunner.CoinsPay(run), false)
        harness.equal(LaneRunner.State().paid, 0, "nothing is paid before the run is finished")
        local before = addon.Wallet.Balance(ME)
        local result = LaneRunner.Finish(run, ME, NOW)
        harness.equal(result.gold, 5 * LaneRunner.COIN_COPPER); harness.truthy(result.capped)
        harness.equal(addon.Wallet.Balance(ME) - before, 5 * LaneRunner.COIN_COPPER)
        local paid, left = LaneRunner.PaidToday(NOW)
        harness.equal(paid, 5 * LaneRunner.COIN_COPPER); harness.equal(left, LaneRunner.DAILY_CAP_COPPER - paid)
        -- the cap already reached at the start: nothing pays
        LaneRunner.State().paid = LaneRunner.DAILY_CAP_COPPER
        local _, capLeft = LaneRunner.PaidToday(NOW)
        harness.equal(capLeft, 0)
        local capped = handMade(LaneRunner, {}, { { lane = 0, z = 12, y = 0.8 } }, { capLeft = capLeft })
        runTo(LaneRunner, capped, 20)
        harness.equal(capped.stripped, 1)
        harness.equal(LaneRunner.Finish(capped, ME, NOW + 10).gold, 0)
        -- a stale run (its cap was read before another run paid) is still cut to today's cap at the end
        local stale = handMade(LaneRunner, {}, { { lane = 0, z = 12, y = 0.8 } })
        runTo(LaneRunner, stale, 20)
        harness.equal(LaneRunner.Finish(stale, ME, NOW + 20).gold, 0)
        -- the next server day starts a fresh cap
        local _, tomorrow = LaneRunner.PaidToday(NOW + DAY)
        harness.equal(tomorrow, LaneRunner.DAILY_CAP_COPPER)
    end,

    ["lanes: Finish books best, weekly best, recent runs and publishes the guild section"] = function(harness)
        local addon = fresh(harness)
        local LaneRunner = addon.LaneRunner
        local run = handMade(LaneRunner)
        run.distance = 734.6
        local result = LaneRunner.Finish(run, ME, NOW)
        harness.equal(result.meters, 734); harness.truthy(result.best)
        local state = LaneRunner.State()
        harness.equal(state.b, 734); harness.equal(state.n, 1)
        harness.equal(state.weeks[addon.Games.PeriodKey(NOW)], 734)
        harness.equal(state.recent[1].d, 734)
        local section = addon.Games.Get(ME).lanes
        harness.truthy(section and section.b == 734, "published")
        run = handMade(LaneRunner); run.distance = 100
        harness.equal(LaneRunner.Finish(run, ME, NOW + 5).best, false)
        harness.equal(LaneRunner.State().b, 734)
        -- read-only saved data stores nothing
        addon.Store.db.readonly = true
        run = handMade(LaneRunner); run.distance = 5000
        LaneRunner.Finish(run, ME, NOW + 6)
        addon.Store.db.readonly = nil
        harness.equal(LaneRunner.State().b, 734)
    end,

    ["lanes: a stake is pending during the run; the reached target pays its percent, else it is lost"] = function(harness)
        local addon = fresh(harness)
        local LaneRunner = addon.LaneRunner
        local run = assert(LaneRunner.Begin(ME, 1000, 2, NOW))
        harness.equal(addon.db.ui.dashPending.c, 1000); harness.equal(addon.db.ui.dashPending.ti, 2)
        harness.equal(addon.Wallet.PendingStake(ME), 1000, "the pool counts the pending stake")
        harness.equal(addon.Games.RunRefusal(ME), "run", "the coin flip waits")
        harness.equal(select(2, addon.Games.Flip(ME, 100, "H", NOW, function() return 0.1 end)), "run")
        run.distance = LaneRunner.TARGETS[2].meters + 5
        LaneRunner.Step(run, FRAME)
        harness.truthy(run.reached)
        local result = LaneRunner.Finish(run, ME, NOW + 60)
        harness.equal(result.net, addon.Survivor.WinNet(1000, LaneRunner.TARGETS[2].pct))
        harness.equal(result.paid, result.net)
        harness.equal(addon.db.ui.dashPending, nil)
        harness.equal(addon.Games.Get(ME).dash.total.wins, 1)
        -- not reached: lost
        local short = assert(LaneRunner.Begin(ME, 500, 1, NOW + 100))
        short.distance = 100
        harness.equal(LaneRunner.Finish(short, ME, NOW + 120).net, -500)
        harness.equal(addon.Games.Get(ME).dash.total.losses, 1)
        -- free play: nothing pending or stored
        local free = assert(LaneRunner.Begin(ME, 0, 3, NOW + 200))
        harness.equal(addon.db.ui.dashPending, nil); harness.equal(free.stake, 0)
        harness.equal(LaneRunner.Finish(free, ME, NOW + 210).net, 0)
        harness.equal(addon.Games.Get(ME).dash.total.losses, 1)
        -- refusals
        harness.equal(select(2, LaneRunner.Begin(ME, 1000, 9, NOW)), "target")
        harness.equal(select(2, LaneRunner.Begin(ME, 10 ^ 12, 1, NOW)), "stake")
        harness.equal(select(2, LaneRunner.Begin(ME, addon.Wallet.Balance(ME) + 1, 1, NOW)), "funds")
    end,

    ["lanes: a /reload mid-run loses the stake exactly once; garbage marks are dropped"] = function(harness)
        local addon = fresh(harness)
        local LaneRunner = addon.LaneRunner
        assert(LaneRunner.Begin(ME, 700, 1, NOW))
        local before = addon.Wallet.Balance(ME)
        harness.equal(LaneRunner.ResolvePending(NOW + 30), true)
        harness.equal(LaneRunner.ResolvePending(NOW + 31), false, "only once")
        harness.equal(addon.Games.Get(ME).dash.total.lost, 700)
        harness.equal(addon.Wallet.Balance(ME), before, "the pending stake was already off the balance")
        for _, garbage in ipairs({ "x", { name = ME, c = -5 }, { name = "bad|name", c = 10 }, { c = 10 } }) do
            addon.db.ui.dashPending = garbage
            harness.equal(LaneRunner.ResolvePending(NOW + 40), false)
            harness.equal(addon.db.ui.dashPending, nil)
        end
        harness.equal(addon.Games.Get(ME).dash.total.losses, 1)
    end,

    ["lanes: a staked win goes through the casino daily win limit"] = function(harness)
        local addon = fresh(harness)
        local LaneRunner = addon.LaneRunner
        addon.Wallet.Earn(ME, 100000 * 10000, "dev", NOW)
        addon.Wallet.CasinoDay(NOW).n = addon.Wallet.DAILY_WIN_CAP - 100
        local run = assert(LaneRunner.Begin(ME, 100000, 1, NOW))
        run.reached = true
        local result = LaneRunner.Finish(run, ME, NOW + 10)
        harness.equal(result.net, addon.Survivor.WinNet(100000, LaneRunner.TARGETS[1].pct))
        harness.equal(result.paid, 100, "cut to the limit left")
    end,

    ["lanes: the guild section is sanitized; a bad one is dropped alone; saved data is repaired"] = function(harness)
        local addon = fresh(harness)
        local LaneRunner = addon.LaneRunner
        local horizon = NOW + DAY
        local week = addon.Games.PeriodKey(NOW)
        local good = { b = 900, n = 4, weeks = { [week] = 900 }, recent = { { d = 900, g = 3000, t = NOW } } }
        local clean = LaneRunner.SanitizeSection(good, horizon)
        harness.equal(clean.b, 900); harness.equal(clean.recent[1].g, 3000)
        local extra = { b = 1, n = 1, weeks = {}, recent = {}, x = "drop me" }
        harness.equal(LaneRunner.SanitizeSection(extra, horizon).x, nil, "unknown keys are dropped")
        local garbage = {
            "x", { b = "1", n = 1, weeks = {}, recent = {} }, { b = 1e12, n = 1, weeks = {}, recent = {} },
            { b = 1, n = 1, weeks = { nope = 1 }, recent = {} }, { b = 1, n = 1, weeks = {}, recent = { { d = 1, g = 1e12, t = NOW } } },
            { b = 1, n = 1, weeks = {}, recent = { { d = 1, g = 1, t = NOW + 10 * DAY } } }, { b = 1, n = 1, weeks = {}, recent = { "x" } },
        }
        for index, section in ipairs(garbage) do harness.equal(LaneRunner.SanitizeSection(section, horizon), nil, "garbage " .. index) end
        local record = { name = "Peer-R", rev = NOW, total = { won = 0, lost = 0, wins = 0, losses = 0 }, weeks = {}, recent = {},
            lanes = { b = "bad", n = 1, weeks = {}, recent = {} } }
        local sanitized = addon.Games.Sanitize(record)
        harness.truthy(sanitized, "the record stays"); harness.equal(sanitized.lanes, nil, "the bad section is dropped")
        record.lanes = good
        harness.equal(addon.Games.Sanitize(record).lanes.b, 900)
        -- a record from a peer that never played keeps working without the sections (older peers drop the keys)
        record.lanes = nil
        harness.truthy(addon.Games.Sanitize(record))
        -- persisted
        local saved = { lanes = { b = -4, n = "x", day = "y", paid = 1e15, weeks = 5, recent = 7 }, ui = { dashPending = { c = "no" } } }
        harness.equal(LaneRunner.SanitizePersisted(saved), true)
        harness.equal(saved.lanes.b, 0); harness.equal(saved.lanes.paid, 0); harness.equal(saved.ui.dashPending, nil)
        local fine = { lanes = { b = 5, n = 1, day = 3, paid = 1000, weeks = {}, recent = {} } }
        harness.equal(LaneRunner.SanitizePersisted(fine), false)
        harness.equal(fine.lanes.paid, 1000)
    end,

    ["lanes: a camera-space point projects with the focal length to the same screen point as Project"] = function(harness)
        local LaneRunner = fresh(harness).LaneRunner
        for _, case in ipairs({ { 0, 0, 0, 0, 0 }, { 137.5, 12, 2.5, 3.2, 0.8 }, { 2000, 45, -2.5, 1, -1.1 } }) do
            local screenX, screenY, scale = LaneRunner.Project(case[1], case[2], case[3], case[4], case[5])
            local forward, right, up = LaneRunner.CameraPoint(case[1], case[2], case[3], case[4], case[5])
            harness.truthy(math.abs(forward - (case[2] + LaneRunner.CAMERA_BACK)) < 1e-9, "forward is the depth from the camera")
            harness.truthy(math.abs(right * LaneRunner.FOCAL / forward - screenX) < 1e-9, "same x")
            harness.truthy(math.abs(LaneRunner.HORIZON_Y + up * LaneRunner.FOCAL / forward - screenY) < 1e-9, "same y")
            harness.truthy(math.abs(LaneRunner.FOCAL / forward - scale) < 1e-9, "same scale")
        end
        local forward = LaneRunner.CameraPoint(0, -LaneRunner.CAMERA_BACK - 3, 0, 0)
        harness.truthy(forward < 0, "a point behind the camera still has a position")
    end,
    ["lanes: the camera-space heading is the slope of the lane through CameraPoint"] = function(harness)
        local LaneRunner = fresh(harness).LaneRunner
        local bent = 0
        for distance = 0, 6000, 37 do
            for _, depth in ipairs({ 2, 15, 40 }) do
                local forward1, right1 = LaneRunner.CameraPoint(distance, depth - 0.01, 1, 0)
                local forward2, right2 = LaneRunner.CameraPoint(distance, depth + 0.01, 1, 0)
                local slope = (right2 - right1) / (forward2 - forward1)
                local heading = LaneRunner.CameraHeading(distance, depth)
                harness.truthy(math.abs(heading - slope) < 1e-6, ("heading %f slope %f"):format(heading, slope))
                if math.abs(heading) > 1e-3 then bent = bent + 1 end
            end
        end
        harness.truthy(bent > 0, "the course bends somewhere")
    end,
    ["lanes: the projection: nearer is larger, lanes are symmetric, behind the camera is not drawn"] = function(harness)
        local LaneRunner = fresh(harness).LaneRunner
        for _, distance in ipairs({ 0, 137.5, 2000 }) do
            local _, _, nearScale = LaneRunner.Project(distance, 0, 0, 0)
            local _, _, farScale = LaneRunner.Project(distance, 30, 0, 0)
            harness.truthy(nearScale > farScale, "nearer is larger")
            local left = LaneRunner.Project(distance, 10, -LaneRunner.LANE_SPACING, 0)
            local middle = LaneRunner.Project(distance, 10, 0, 0)
            local right = LaneRunner.Project(distance, 10, LaneRunner.LANE_SPACING, 0)
            harness.truthy(math.abs((left + right) / 2 - middle) < 1e-9, "symmetric lanes")
            local _, ground = LaneRunner.Project(distance, 5, 0, 0)
            local _, roof = LaneRunner.Project(distance, 5, 0, LaneRunner.ROOF_HEIGHT)
            harness.truthy(roof > ground, "higher is drawn higher")
        end
        harness.equal(LaneRunner.Project(0, -LaneRunner.CAMERA_BACK, 0, 0), nil)
        local _, feet = LaneRunner.Project(0, 0, 0, 0)
        harness.truthy(feet > 10 and feet < 80, "the runner's feet are near the bottom of the play area: " .. feet)
    end,

    ["lanes: a careful player survives 1500 m on several daily courses"] = function(harness)
        local addon = fresh(harness)
        local LaneRunner = addon.LaneRunner
        local pilot = autopilot(LaneRunner)
        for day = 0, 5 do
            local run = LaneRunner.New(LaneRunner.DailySeed(NOW + day * DAY))
            runTo(LaneRunner, run, 1500, pilot)
            harness.truthy(not run.finished, ("day %d: %s at %.0f m by %s in lane %d"):format(day, tostring(run.endReason), run.distance,
                run.crashedInto and run.crashedInto.kind or "?", run.crashedInto and run.crashedInto.lane or 9))
            harness.truthy(run.coins > 0, "coins collected")
        end
    end,
}
