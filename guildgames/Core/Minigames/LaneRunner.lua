local addonName, addon = ...

-- Survivor Dash, the lane runner seen from behind. Pure Lua: the course, the runner's moves, collisions, gold, the
-- stake, the local stats and the guild section, so it all runs offline. UI/LaneRunnerView.lua draws a run and queues
-- the input (LaneRunner.Press).
--
-- World units are meters: x across the track (lane centres at -LANE_SPACING, 0, LANE_SPACING), y up from the ground,
-- z along the track (the runner is at run.distance). The course comes from a seed alone, never from the player's moves,
-- so every member runs the same course on a server day (LaneRunner.DailySeed).

---@class LaneRunnerModule
local LaneRunner = {}
addon.LaneRunner = LaneRunner

LaneRunner.TICK = 1 / 120               -- fixed simulation step in seconds (no tunnelling at the top speed)
LaneRunner.MAXIMUM_FRAME = 0.1          -- a longer frame (loading screen, hitch) is cut to this, in seconds
LaneRunner.LANE_SPACING = 2.5
LaneRunner.LANE_SPEED = 16              -- sideways, meters per second
LaneRunner.RUNNER_HALF_WIDTH = 0.4
LaneRunner.RUNNER_HALF_DEPTH = 0.3
LaneRunner.RUNNER_HEIGHT, LaneRunner.ROLL_HEIGHT = 1.8, 0.8
LaneRunner.GRAVITY = 32
LaneRunner.JUMP_SPEED = 10              -- apex 1.56 m, 0.63 s in the air
LaneRunner.FAST_FALL = 3                -- gravity factor after a roll was pressed in the air
LaneRunner.ROLL_SECONDS = 0.6
LaneRunner.STEP_UP = 0.35               -- a surface or an obstacle top this much above the feet is stepped onto, not hit
LaneRunner.START_SPEED, LaneRunner.MAXIMUM_SPEED, LaneRunner.ACCELERATION = 12, 28, 0.12
LaneRunner.STUMBLE_SLOW = 0.7           -- speed factor right after a stumble
LaneRunner.STUMBLE_RECOVER_SECONDS = 2
LaneRunner.STUMBLE_WINDOW_SECONDS = 8   -- a second stumble this soon ends the run
LaneRunner.ROOF_HEIGHT = 3.2
LaneRunner.TRAIN_HALF_WIDTH = 1.0
LaneRunner.BARRIER_HALF_WIDTH = 1.1
LaneRunner.BARRIER_DEPTH = 0.4
LaneRunner.LOW_TOP = 1.0                -- a low barrier: jump over it
LaneRunner.HIGH_BOTTOM, LaneRunner.HIGH_TOP = 1.0, 3.0   -- a high barrier: roll under it
LaneRunner.RAMP_LENGTH = 9
LaneRunner.TRAIN_SPEED = 10             -- an oncoming train, meters per second
LaneRunner.TRAIN_TRIGGER = 60           -- an oncoming train starts moving when the runner is this close to its front
LaneRunner.MOVING_LEAD = 36             -- free lane in front of an oncoming train (it covers at most ~33 m of it)
LaneRunner.MOVING_FROM_METERS = 500     -- oncoming trains appear from this distance on
LaneRunner.COIN_COPPER = 1000           -- one coin: 10 silver
LaneRunner.COIN_SPACING = 2
LaneRunner.DAILY_CAP_COPPER = 50 * 10000
LaneRunner.MILESTONE_METERS = 100
LaneRunner.START_GAP = 40               -- free track before the first row
LaneRunner.GAP_START, LaneRunner.GAP_END, LaneRunner.GAP_SHRINK_METERS = 26, 14, 4000
LaneRunner.LOOKAHEAD = 140              -- the course is generated this far ahead of the runner
LaneRunner.BEHIND = 12                  -- objects this far behind the runner are dropped
LaneRunner.MAXIMUM_METERS = 1000000
LaneRunner.MAXIMUM_RECENT = 10
LaneRunner.MAXIMUM_RUNS = 1000000000
local SECONDS_PER_DAY = 86400

---@class LaneRunnerTarget
---@field meters integer the distance to reach
---@field pct integer payout in percent of the stake (stake included)

---@type LaneRunnerTarget[] shortest first; a win nets at most the stake (Games.KINDS.dash.maximumWinFactor = 1)
LaneRunner.TARGETS = {
    { meters = 500, pct = 110 },
    { meters = 1000, pct = 125 },
    { meters = 2000, pct = 150 },
}

---@class LaneRunnerObstacle
---@field id integer
---@field kind "train"|"ramp"|"low"|"high"
---@field lane integer -1, 0 or 1
---@field z number near end
---@field length number
---@field moving? boolean an oncoming train
---@field active? boolean the oncoming train moves
---@field previousZ number z one tick ago (an oncoming train moves)
---@field style integer 1..4, the look of a train (the same for one row)

---@class LaneRunnerCoin
---@field id integer
---@field lane integer
---@field z number
---@field y number
---@field taken? boolean

---@class LaneRunnerRow
---@field z number
---@field length number
---@field kind "barriers"|"trains"|"moving"
---@field lanes string[] per lane (index lane + 2): "open", "coins", "low", "high", "train", "ramp", "moving"

---@class LaneRunnerCourse
---@field seed integer generator state
---@field nextZ number where the next row starts
---@field rows LaneRunnerRow[] generated rows (kept for the tests, pruned with the objects)
---@field obstacles LaneRunnerObstacle[] by z
---@field coins LaneRunnerCoin[] by z
---@field nextID integer

---@class LaneRunnerRun
---@field course LaneRunnerCourse
---@field name string|nil
---@field time number
---@field distance number
---@field speed number
---@field slow number speed factor, back to 1 after a stumble
---@field lane integer
---@field fromLane integer the lane before the last switch
---@field x number
---@field y number feet
---@field vy number
---@field grounded boolean
---@field rolling number seconds of the roll left
---@field rollQueued boolean roll on landing
---@field fastFall boolean
---@field queue string[] pressed actions not handled yet
---@field stumbleLeft number seconds of the stumble window left (the chaser is shown)
---@field finished boolean
---@field endReason? "crash"|"caught"|"quit"
---@field crashedInto? LaneRunnerObstacle
---@field coins integer collected
---@field gold integer copper the collected coins pay (within capLeft)
---@field stripped integer coins collected after the daily cap
---@field capLeft integer copper of the daily cap left when the run started
---@field stake integer copper, 0 free play
---@field targetIndex integer 0 without a stake
---@field reached boolean the target distance was reached
---@field milestones integer
---@field events table[]
---@field carry number

------------------------------------------------------------------ random (own generator: a seed replays the course)

---@param course LaneRunnerCourse
---@return number 0 <= r < 1
local function random(course)
    course.seed = (course.seed * 1103515245 + 12345) % 2147483648
    return course.seed / 2147483648
end

---@param course LaneRunnerCourse
---@param count integer
---@return integer 1..count
local function pickIndex(course, count) return 1 + math.floor(random(course) * count) end

---@param seed any
---@return integer 1..2147483647
local function cleanSeed(seed)
    local value = math.floor(math.abs(tonumber(seed) or 1)) % 2147483648
    return value == 0 and 1 or value
end

---@param now integer
---@return integer
local function dayOf(now) return math.floor((tonumber(now) or 0) / SECONDS_PER_DAY) end

-- The course seed of the server day of `now`: the same on every client that day, different the next day.
---@param now integer
---@return integer
function LaneRunner.DailySeed(now)
    local seed = (dayOf(now) * 2654435761 + 97531) % 2147483647
    -- a few rounds mix neighbouring days apart
    for _ = 1, 3 do seed = (seed * 1103515245 + 12345) % 2147483648 end
    return cleanSeed(seed)
end

------------------------------------------------------------------ course

---@param lane integer
---@return number
function LaneRunner.LaneX(lane) return lane * LaneRunner.LANE_SPACING end

---@param seed any
---@return LaneRunnerCourse
function LaneRunner.NewCourse(seed)
    return { seed = cleanSeed(seed), nextZ = LaneRunner.START_GAP, rows = {}, obstacles = {}, coins = {}, nextID = 0 }
end

---@param course LaneRunnerCourse
---@param fields table
---@return LaneRunnerObstacle
local function addObstacle(course, fields)
    course.nextID = course.nextID + 1
    fields.id, fields.previousZ = course.nextID, fields.z
    course.obstacles[#course.obstacles + 1] = fields
    return fields
end

---@param course LaneRunnerCourse
---@param lane integer
---@param z number
---@param y number
local function addCoin(course, lane, z, y)
    course.nextID = course.nextID + 1
    course.coins[#course.coins + 1] = { id = course.nextID, lane = lane, z = z, y = y }
end

---@param course LaneRunnerCourse
---@param lane integer
---@param z number
---@param length number
---@param y number
local function coinLine(course, lane, z, length, y)
    for offset = 0, length, LaneRunner.COIN_SPACING do addCoin(course, lane, z + offset, y) end
end

-- coins in an arc over a low barrier at `z` (the height of a jump that clears it)
---@param course LaneRunnerCourse
---@param lane integer
---@param z number
local function coinArc(course, lane, z)
    for _, point in ipairs({ { -3, 1.0 }, { -1.5, 1.8 }, { 0, 2.1 }, { 1.5, 1.8 }, { 3, 1.0 } }) do
        addCoin(course, lane, z + point[1], point[2])
    end
end

-- The gap before the next row: shrinks with the distance, never shorter than switching two lanes at the top speed.
---@param z number
---@return number
function LaneRunner.Gap(z)
    local share = addon.Utility.Clamp(z / LaneRunner.GAP_SHRINK_METERS, 0, 1)
    return LaneRunner.GAP_START + (LaneRunner.GAP_END - LaneRunner.GAP_START) * share
end

local PASSABLE = { open = true, coins = true, low = true, high = true, ramp = true }

-- Whether the runner can get through `kind` in its lane (by running, jumping, rolling or a ramp).
---@param kind string
---@return boolean
function LaneRunner.Passable(kind) return PASSABLE[kind] == true end

---@param course LaneRunnerCourse
---@param z number
---@return LaneRunnerRow
local function barrierRow(course, z)
    local lanes, barriers = {}, 0
    for index = 1, 3 do
        local roll = random(course)
        lanes[index] = roll < 0.25 and "open" or roll < 0.45 and "coins" or roll < 0.75 and "low" or "high"
        if lanes[index] == "low" or lanes[index] == "high" then barriers = barriers + 1 end
    end
    if barriers == 0 then lanes[pickIndex(course, 3)] = random(course) < 0.5 and "low" or "high" end
    local length = 8
    for index, kind in ipairs(lanes) do
        local lane = index - 2
        if kind == "low" or kind == "high" then
            addObstacle(course, { kind = kind, lane = lane, z = z + length / 2, length = LaneRunner.BARRIER_DEPTH })
            if kind == "low" and random(course) < 0.6 then coinArc(course, lane, z + length / 2) end
        elseif kind == "coins" then
            coinLine(course, lane, z, length, 0.8)
        end
    end
    return { z = z, length = length, kind = "barriers", lanes = lanes }
end

---@param course LaneRunnerCourse
---@param z number
---@return LaneRunnerRow
local function trainRow(course, z)
    local trainLength = 14 + math.floor(random(course) * 16)
    local style = pickIndex(course, 4)
    local lanes, passable = {}, 0
    for index = 1, 3 do
        local roll = random(course)
        lanes[index] = roll < 0.4 and "train" or roll < 0.65 and "ramp" or "open"
        if PASSABLE[lanes[index]] then passable = passable + 1 end
    end
    if passable == 0 then lanes[pickIndex(course, 3)] = "ramp" end
    local trainZ = z + LaneRunner.RAMP_LENGTH
    for index, kind in ipairs(lanes) do
        local lane = index - 2
        if kind == "train" or kind == "ramp" then
            addObstacle(course, { kind = "train", lane = lane, z = trainZ, length = trainLength, style = style })
            if kind == "ramp" then
                addObstacle(course, { kind = "ramp", lane = lane, z = z, length = LaneRunner.RAMP_LENGTH })
                coinLine(course, lane, trainZ + 2, trainLength - 4, LaneRunner.ROOF_HEIGHT + 0.8)
            end
        else
            local extra = random(course)
            if extra < 0.3 then
                lanes[index] = extra < 0.15 and "low" or "high"
                addObstacle(course, { kind = lanes[index], lane = lane, z = trainZ, length = LaneRunner.BARRIER_DEPTH })
            elseif extra < 0.8 then
                lanes[index] = "coins"
                coinLine(course, lane, trainZ, trainLength - 2, 0.8)
            end
        end
    end
    return { z = z, length = LaneRunner.RAMP_LENGTH + trainLength, kind = "trains", lanes = lanes }
end

---@param course LaneRunnerCourse
---@param z number
---@return LaneRunnerRow
local function movingRow(course, z)
    local movingIndex, trainLength = pickIndex(course, 3), 16
    local lanes = {}
    for index = 1, 3 do
        local lane = index - 2
        if index == movingIndex then
            lanes[index] = "moving"
            addObstacle(course, { kind = "train", lane = lane, z = z + LaneRunner.MOVING_LEAD, length = trainLength, moving = true,
                style = 4 })
        elseif random(course) < 0.5 then
            lanes[index] = "coins"
            coinLine(course, lane, z + 4, LaneRunner.MOVING_LEAD, 0.8)
        else
            lanes[index] = "open"
        end
    end
    return { z = z, length = LaneRunner.MOVING_LEAD + trainLength, kind = "moving", lanes = lanes }
end

-- Generates rows until the course reaches `untilZ` (rows only depend on the seed and their order).
---@param course LaneRunnerCourse
---@param untilZ number
function LaneRunner.Extend(course, untilZ)
    while course.nextZ < untilZ do
        local z = course.nextZ
        local roll = random(course)
        local movingAllowed = z >= LaneRunner.MOVING_FROM_METERS
        local row
        if movingAllowed and roll < 0.12 then
            row = movingRow(course, z)
        elseif roll < 0.56 then
            row = trainRow(course, z)
        else
            row = barrierRow(course, z)
        end
        course.rows[#course.rows + 1] = row
        course.nextZ = z + row.length + LaneRunner.Gap(z)
    end
end

-- Drops objects and rows that lie behind `z`.
---@param course LaneRunnerCourse
---@param z number
local function prune(course, z)
    local function keep(list, endOf)
        local kept = {}
        for _, item in ipairs(list) do if endOf(item) >= z then kept[#kept + 1] = item end end
        return kept
    end
    course.obstacles = keep(course.obstacles, function(obstacle) return obstacle.z + obstacle.length end)
    course.coins = keep(course.coins, function(coin) return coin.z end)
    course.rows = keep(course.rows, function(row) return row.z + row.length end)
end

------------------------------------------------------------------ a run

---@class LaneRunnerOptions
---@field name? string
---@field stake? integer copper (0: free play)
---@field targetIndex? integer
---@field capLeft? integer copper of the daily gold cap left (default the whole cap)

---@param seed any
---@param options? LaneRunnerOptions
---@return LaneRunnerRun
function LaneRunner.New(seed, options)
    options = options or {}
    local course = LaneRunner.NewCourse(seed)
    LaneRunner.Extend(course, LaneRunner.LOOKAHEAD)
    local stake = tonumber(options.stake) or 0
    return { course = course, name = options.name, time = 0, distance = 0, speed = LaneRunner.START_SPEED, slow = 1,
        lane = 0, fromLane = 0, x = 0, y = 0, vy = 0, grounded = true, rolling = 0, rollQueued = false, fastFall = false,
        queue = {}, stumbleLeft = 0, finished = false, coins = 0, gold = 0, stripped = 0,
        capLeft = math.max(0, tonumber(options.capLeft) or LaneRunner.DAILY_CAP_COPPER), stake = stake,
        targetIndex = stake > 0 and (options.targetIndex or 0) or 0, reached = false, milestones = 0, events = {}, carry = 0 }
end

---@param run LaneRunnerRun
---@param event table
local function emit(run, event) run.events[#run.events + 1] = event end

-- The events since the last call (lane, jump, roll, land, fall, coin, stumble, crash, caught, milestone, target),
-- oldest first.
---@param run LaneRunnerRun
---@return table[]
function LaneRunner.TakeEvents(run)
    local events = run.events
    run.events = {}
    return events
end

local ACTIONS = { left = true, right = true, jump = true, roll = true }

-- Queues a pressed action ("left", "right", "jump", "roll"); the next tick handles it. A tap shorter than a frame is
-- never lost.
---@param run LaneRunnerRun
---@param action string
function LaneRunner.Press(run, action)
    if run.finished or not ACTIONS[action] or #run.queue >= 4 then return end
    run.queue[#run.queue + 1] = action
end

---@param run LaneRunnerRun
---@return integer
function LaneRunner.Meters(run) return math.floor(run.distance) end

-- The stake target of the run (nil in free play).
---@param run LaneRunnerRun
---@return LaneRunnerTarget|nil
function LaneRunner.RunTarget(run) return run.stake > 0 and LaneRunner.TARGETS[run.targetIndex] or nil end

-- Whether a coin collected now still pays (false once the daily cap is reached: the coins are shown stripped).
---@param run LaneRunnerRun
---@return boolean
function LaneRunner.CoinsPay(run) return run.gold + LaneRunner.COIN_COPPER <= run.capLeft end

---@param run LaneRunnerRun
---@return number
local function runnerHeight(run) return run.rolling > 0 and LaneRunner.ROLL_HEIGHT or LaneRunner.RUNNER_HEIGHT end

---@param obstacle LaneRunnerObstacle
---@return number
local function halfWidth(obstacle)
    return (obstacle.kind == "low" or obstacle.kind == "high") and LaneRunner.BARRIER_HALF_WIDTH or LaneRunner.TRAIN_HALF_WIDTH
end

---@param obstacle LaneRunnerObstacle
---@param z number
---@param obstacleZ? number default obstacle.z
---@return boolean
local function overlapsDepth(obstacle, z, obstacleZ)
    local near = obstacleZ or obstacle.z
    return near < z + LaneRunner.RUNNER_HALF_DEPTH and near + obstacle.length > z - LaneRunner.RUNNER_HALF_DEPTH
end

---@param obstacle LaneRunnerObstacle
---@param x number
---@return boolean
local function overlapsSide(obstacle, x)
    return math.abs(x - LaneRunner.LaneX(obstacle.lane)) < halfWidth(obstacle) + LaneRunner.RUNNER_HALF_WIDTH
end

-- The surface height under a ramp at `z` (0 at its near end, the roof at its far end).
---@param obstacle LaneRunnerObstacle
---@param z number
---@return number
local function rampHeight(obstacle, z)
    return LaneRunner.ROOF_HEIGHT * addon.Utility.Clamp((z - obstacle.z) / obstacle.length, 0, 1)
end

-- The height the runner stands on at (x, z): the ground, a ramp or a roof. When `feet` is given, a roof counts only
-- within STEP_UP above them (a roof far above is not stood on: its side is hit instead); a ramp always lifts the runner,
-- also one stepped onto from the side.
---@param run LaneRunnerRun
---@param x number
---@param z number
---@param feet? number
---@return number
function LaneRunner.SurfaceAt(run, x, z, feet)
    local height = 0
    for _, obstacle in ipairs(run.course.obstacles) do
        if (obstacle.kind == "train" or obstacle.kind == "ramp") and overlapsSide(obstacle, x)
            and obstacle.z <= z and obstacle.z + obstacle.length >= z then
            local top = obstacle.kind == "ramp" and rampHeight(obstacle, z) or LaneRunner.ROOF_HEIGHT
            if top > height and (feet == nil or obstacle.kind == "ramp" or top <= feet + LaneRunner.STEP_UP) then height = top end
        end
    end
    return height
end

-- The vertical span an obstacle blocks: bottom, top (a ramp blocks nothing: it is a surface).
---@param obstacle LaneRunnerObstacle
---@return number|nil, number|nil
local function blockedSpan(obstacle)
    if obstacle.kind == "train" then return 0, LaneRunner.ROOF_HEIGHT end
    if obstacle.kind == "low" then return 0, LaneRunner.LOW_TOP end
    if obstacle.kind == "high" then return LaneRunner.HIGH_BOTTOM, LaneRunner.HIGH_TOP end
    return nil, nil
end

---@param run LaneRunnerRun
---@param obstacle LaneRunnerObstacle
---@param feet number
---@param height number
---@return boolean
local function overlapsHeight(run, obstacle, feet, height)
    local bottom, top = blockedSpan(obstacle)
    if not bottom then return false end
    if feet >= top - LaneRunner.STEP_UP then return false end
    return feet + height > bottom
end

------------------------------------------------------------------ one tick

---@param run LaneRunnerRun
local function handleAction(run)
    local action = table.remove(run.queue, 1)
    if not action then return end
    if action == "left" or action == "right" then
        local lane = addon.Utility.Clamp(run.lane + (action == "left" and -1 or 1), -1, 1)
        if lane ~= run.lane then
            run.fromLane, run.lane = run.lane, lane
            emit(run, { kind = "lane", lane = lane })
        end
    elseif action == "jump" then
        if run.grounded then
            run.grounded, run.vy, run.rolling = false, LaneRunner.JUMP_SPEED, 0
            emit(run, { kind = "jump" })
        end
    elseif action == "roll" then
        if run.grounded then
            run.rolling = LaneRunner.ROLL_SECONDS
            emit(run, { kind = "roll" })
        else
            run.fastFall, run.rollQueued = true, true
        end
    end
end

---@param run LaneRunnerRun
---@param tick number seconds
local function moveForward(run, tick)
    run.time = run.time + tick
    run.slow = math.min(1, run.slow + (1 - LaneRunner.STUMBLE_SLOW) / LaneRunner.STUMBLE_RECOVER_SECONDS * tick)
    local baseline = math.min(LaneRunner.MAXIMUM_SPEED, LaneRunner.START_SPEED + LaneRunner.ACCELERATION * run.time)
    run.speed = baseline * run.slow
    run.distance = run.distance + run.speed * tick
    for _, obstacle in ipairs(run.course.obstacles) do
        obstacle.previousZ = obstacle.z
        if obstacle.moving then
            if not obstacle.active and obstacle.z - run.distance <= LaneRunner.TRAIN_TRIGGER then
                obstacle.active = true
                emit(run, { kind = "train", obstacle = obstacle })
            end
            if obstacle.active then obstacle.z = obstacle.z - LaneRunner.TRAIN_SPEED * tick end
        end
    end
end

---@param run LaneRunnerRun
---@param tick number seconds
local function moveSideways(run, tick)
    local target = LaneRunner.LaneX(run.lane)
    local step = LaneRunner.LANE_SPEED * tick
    if math.abs(target - run.x) <= step then run.x = target else run.x = run.x + (target > run.x and step or -step) end
end

---@param run LaneRunnerRun
local function startQueuedRoll(run)
    run.fastFall = false
    if run.rollQueued then
        run.rollQueued, run.rolling = false, LaneRunner.ROLL_SECONDS
        emit(run, { kind = "roll" })
    end
end

---@param run LaneRunnerRun
---@param tick number seconds
local function moveVertically(run, tick)
    local surface = LaneRunner.SurfaceAt(run, run.x, run.distance, run.y)
    if run.grounded then
        if surface < run.y - 0.01 then
            run.grounded, run.vy = false, 0
            emit(run, { kind = "fall" })
        else
            run.y = surface
        end
    end
    if not run.grounded then
        local factor = run.fastFall and LaneRunner.FAST_FALL or 1
        run.vy = run.vy - LaneRunner.GRAVITY * factor * tick
        run.y = run.y + run.vy * tick
        surface = LaneRunner.SurfaceAt(run, run.x, run.distance, math.max(run.y, run.y - run.vy * tick))
        if run.y <= surface and run.vy <= 0 then
            run.y, run.vy, run.grounded = surface, 0, true
            emit(run, { kind = "land", roof = surface >= LaneRunner.ROOF_HEIGHT - 0.01 })
            startQueuedRoll(run)
        end
    end
end

---@param run LaneRunnerRun
---@return boolean under a high barrier now
local function underHighBarrier(run)
    for _, obstacle in ipairs(run.course.obstacles) do
        if obstacle.kind == "high" and overlapsDepth(obstacle, run.distance) and overlapsSide(obstacle, run.x) then return true end
    end
    return false
end

---@param run LaneRunnerRun
---@param tick number seconds
local function tickRoll(run, tick)
    if run.rolling <= 0 then return end
    local left = run.rolling - tick
    -- a roll never ends under a high barrier
    if left <= 0 and underHighBarrier(run) then left = tick end
    run.rolling = math.max(0, left)
end

---@param run LaneRunnerRun
---@param obstacle LaneRunnerObstacle
---@param reason "crash"|"caught"
local function finishRun(run, obstacle, reason)
    run.finished, run.endReason, run.crashedInto = true, reason, obstacle
    emit(run, { kind = reason, obstacle = obstacle })
end

---@param run LaneRunnerRun
---@param obstacle LaneRunnerObstacle
---@param previousX number
local function stumble(run, obstacle, previousX)
    if run.stumbleLeft > 0 then
        finishRun(run, obstacle, "caught")
        return
    end
    run.lane, run.fromLane, run.x = run.fromLane, run.fromLane, previousX
    run.stumbleLeft, run.slow = LaneRunner.STUMBLE_WINDOW_SECONDS, LaneRunner.STUMBLE_SLOW
    emit(run, { kind = "stumble", obstacle = obstacle })
end

-- A hit while the runner enters an obstacle's depth is head-on (the run ends); a hit while moving sideways into one
-- that was already beside it is a stumble (back to the lane it came from).
---@param run LaneRunnerRun
---@param previousX number
---@param previousDistance number
local function checkCollisions(run, previousX, previousDistance)
    local height = runnerHeight(run)
    for _, obstacle in ipairs(run.course.obstacles) do
        if overlapsDepth(obstacle, run.distance) and overlapsSide(obstacle, run.x) and overlapsHeight(run, obstacle, run.y, height) then
            local wasBeside = overlapsDepth(obstacle, previousDistance, obstacle.previousZ)
            if wasBeside and not overlapsSide(obstacle, previousX) then
                stumble(run, obstacle, previousX)
            else
                finishRun(run, obstacle, "crash")
            end
            return
        end
    end
end

---@param run LaneRunnerRun
local function collectCoins(run)
    local feet, top = run.y - 0.3, run.y + runnerHeight(run) + 0.5
    for _, coin in ipairs(run.course.coins) do
        if not coin.taken and math.abs(coin.z - run.distance) < 0.7 and math.abs(LaneRunner.LaneX(coin.lane) - run.x) < 1.0
            and coin.y >= feet and coin.y <= top then
            coin.taken = true
            run.coins = run.coins + 1
            local pays = LaneRunner.CoinsPay(run)
            if pays then run.gold = run.gold + LaneRunner.COIN_COPPER else run.stripped = run.stripped + 1 end
            emit(run, { kind = "coin", coin = coin, pays = pays })
        end
    end
end

---@param run LaneRunnerRun
local function checkProgress(run)
    local meters = LaneRunner.Meters(run)
    local reached = math.floor(meters / LaneRunner.MILESTONE_METERS)
    if reached > run.milestones then
        run.milestones = reached
        emit(run, { kind = "milestone", meters = reached * LaneRunner.MILESTONE_METERS })
    end
    local target = LaneRunner.RunTarget(run)
    if target and not run.reached and meters >= target.meters then
        run.reached = true
        emit(run, { kind = "target", meters = target.meters })
    end
end

---@param run LaneRunnerRun
---@param tick number seconds
local function stepOnce(run, tick)
    handleAction(run)
    local previousX, previousDistance = run.x, run.distance
    moveForward(run, tick)
    moveSideways(run, tick)
    moveVertically(run, tick)
    tickRoll(run, tick)
    run.stumbleLeft = math.max(0, run.stumbleLeft - tick)
    checkCollisions(run, previousX, previousDistance)
    if run.finished then return end
    collectCoins(run)
    checkProgress(run)
end

-- Advances an open run by `elapsedSeconds` (cut to MAXIMUM_FRAME) in fixed ticks; extends and prunes the course.
---@param run LaneRunnerRun
---@param elapsedSeconds number
function LaneRunner.Step(run, elapsedSeconds)
    if run.finished then return end
    run.carry = run.carry + math.min(math.max(tonumber(elapsedSeconds) or 0, 0), LaneRunner.MAXIMUM_FRAME)
    while run.carry >= LaneRunner.TICK and not run.finished do
        run.carry = run.carry - LaneRunner.TICK
        stepOnce(run, LaneRunner.TICK)
    end
    LaneRunner.Extend(run.course, run.distance + LaneRunner.LOOKAHEAD)
    prune(run.course, run.distance - LaneRunner.BEHIND)
end

------------------------------------------------------------------ projection (the view draws with it)

LaneRunner.CAMERA_BACK = 5              -- the camera is this far behind the runner
LaneRunner.CAMERA_HEIGHT = 3.4
LaneRunner.FOCAL = 110                  -- pixels per meter at one meter in front of the camera
LaneRunner.HORIZON_Y = 120              -- pixels above the play area's bottom (hidden behind the crest)
LaneRunner.BEND = 0.001                 -- the track bends down with the distance, so its far end drops behind a crest
LaneRunner.NEAR = 0.5                   -- nearer to the camera than this is not drawn
LaneRunner.VISIBLE_DEPTH = 60

-- the visual hills and curve at a track position (meters); they never change collisions
---@param z number
---@return number height
local function hillAt(z) return math.sin(z * 0.045) * 0.9 + math.sin(z * 0.013) * 1.4 end

---@param z number
---@return number
local function curveAt(z) return math.sin(z * 0.006) * 0.012 end

-- Screen position of a world point `depth` meters ahead of the runner (at `distance`), `x` across, `height` up, seen
-- from the camera at `cameraX`: x from the play area's centre, y from its bottom, and the pixels per meter there. nil
-- when the point is behind the near plane.
---@param distance number
---@param depth number
---@param x number
---@param height number
---@param cameraX? number
---@return number|nil screenX
---@return number|nil screenY
---@return number|nil scale
function LaneRunner.Project(distance, depth, x, height, cameraX)
    local forward, right, up = LaneRunner.CameraPoint(distance, depth, x, height, cameraX)
    if forward < LaneRunner.NEAR then return nil, nil, nil end
    local scale = LaneRunner.FOCAL / forward
    return right * scale, LaneRunner.HORIZON_Y + up * scale, scale
end

-- The same world point in the camera's own space, hills and curve included: meters ahead of the camera, to its right
-- and above it. A 3D scene whose camera sits at the origin looking ahead with LaneRunner.FOCAL draws a point placed
-- there exactly where Project puts it. Also for points behind the camera (forward below NEAR).
---@param distance number
---@param depth number
---@param x number
---@param height number
---@param cameraX? number
---@return number forward
---@return number right
---@return number up
function LaneRunner.CameraPoint(distance, depth, x, height, cameraX)
    local forward = depth + LaneRunner.CAMERA_BACK
    local bend = curveAt(distance) * forward * forward
    local hill = hillAt(distance + depth) - hillAt(distance)
    local up = height + hill - LaneRunner.CAMERA_HEIGHT - LaneRunner.BEND * forward * forward
    return forward, x - (cameraX or 0) + bend, up
end

-- Which way the track runs at `depth` in the camera's own space: meters to the right per meter ahead (the slope of
-- CameraPoint's `right` along the lane). A model laid along the lane turns by it to follow the curve.
---@param distance number
---@param depth number
---@return number
function LaneRunner.CameraHeading(distance, depth)
    return 2 * curveAt(distance) * (depth + LaneRunner.CAMERA_BACK)
end

------------------------------------------------------------------ local stats and the daily gold

---@class LaneRunnerState
---@field day integer server day of `paid`
---@field paid integer copper paid on that day
---@field b integer best distance in meters
---@field n integer runs
---@field weeks table<string, integer> period key -> best meters that week
---@field recent { d: integer, g: integer, t: integer }[] newest first (`g` copper)

---@return LaneRunnerState
function LaneRunner.State()
    local database = addon.Store.db
    if type(database.lanes) ~= "table" then database.lanes = {} end
    local state = database.lanes
    state.day, state.paid = state.day or 0, state.paid or 0
    state.b, state.n = state.b or 0, state.n or 0
    if type(state.weeks) ~= "table" then state.weeks = {} end
    if type(state.recent) ~= "table" then state.recent = {} end
    return state
end

-- Copper already paid today and what is left of the daily cap.
---@param now integer
---@return integer paid
---@return integer left
function LaneRunner.PaidToday(now)
    local state = LaneRunner.State()
    local paid = state.day == dayOf(now) and state.paid or 0
    return paid, math.max(0, LaneRunner.DAILY_CAP_COPPER - paid)
end

---@param weeks table<string, integer>
local function pruneWeeks(weeks)
    local keys = {}
    for periodKey in pairs(weeks) do keys[#keys + 1] = periodKey end
    table.sort(keys, function(left, right) return left > right end)
    for index = addon.Games.MAXIMUM_WEEKS + 1, #keys do weeks[keys[index]] = nil end
end

------------------------------------------------------------------ stake

---@return table db.ui
local function settings()
    local database = addon.Store.db
    if type(database.ui) ~= "table" then database.ui = {} end
    return database.ui
end

-- The net of a staked run: a reached target nets Survivor.WinNet of its percent, anything else loses the stake. 0 in
-- free play.
---@param run LaneRunnerRun
---@return integer
function LaneRunner.Net(run)
    local target = LaneRunner.RunTarget(run)
    if not target then return 0 end
    return run.reached and addon.Survivor.WinNet(run.stake, target.pct) or -run.stake
end

-- Starts a run on today's course. A stake on a target is checked like every play and booked as PENDING, so leaving
-- mid-run still loses it; stake 0 or no target (index 0 or nil) is free play (no checks, nothing pending). Returns the
-- run, or nil and the refusal.
---@param myName string|nil
---@param stake any copper, 0 or 1..Games.MAXIMUM_STAKE
---@param targetIndex integer|nil
---@param now integer
---@return LaneRunnerRun|nil
---@return FlipRefusal|"target"|nil
function LaneRunner.Begin(myName, stake, targetIndex, now)
    LaneRunner.ResolvePending(now)   -- a run left open by a crash is lost before the next one starts
    local _, capLeft = LaneRunner.PaidToday(now)
    local options = { name = myName, stake = 0, capLeft = capLeft }
    local free = stake == 0 or targetIndex == nil or targetIndex == 0
    if not free then
        if not LaneRunner.TARGETS[targetIndex] then return nil, "target" end
        local refused = addon.Games.Refusal(myName, stake, true) or addon.Games.RunRefusal(myName)
        if refused then return nil, refused end
        settings().dashPending = { name = myName, c = stake, t = now, ti = targetIndex }
        options.stake, options.targetIndex = stake, targetIndex
    end
    return LaneRunner.New(LaneRunner.DailySeed(now), options)
end

-- A staked run still pending (the game was closed or reloaded mid-run) is booked as lost. Returns true when one was.
---@param now integer
---@return boolean
function LaneRunner.ResolvePending(now)
    local database = addon.Store.db
    local pending = database and database.ui and database.ui.dashPending
    if pending == nil then return false end
    database.ui.dashPending = nil
    if type(pending) ~= "table" or database.readonly then return false end
    local stake = addon.Utility.SafeInteger(pending.c, 1, addon.Games.MAXIMUM_STAKE)
    if not stake or not addon.Utility.IsSafeName(pending.name) then return false end
    local stored = addon.Games.RecordPlay(pending.name, "dash", stake, -stake, now)
    return stored and true or false
end

------------------------------------------------------------------ the end of a run

---@class LaneRunnerResult
---@field meters integer
---@field gold integer copper paid into the pool
---@field stripped integer coins collected after the daily cap
---@field capped boolean the daily cap cut the gold
---@field best boolean a new personal best
---@field net integer the stake's signed net (0 in free play)
---@field paid integer what the money pool got of the net (a win cut to the daily win limit)
---@field reached boolean the target was reached

-- Books a finished run: the stake (when there is one), the gold (daily cap), best, weekly best, recent runs; refreshes
-- my guild section. Nothing is stored while the saved data is read-only.
---@param run LaneRunnerRun
---@param myName string|nil
---@param now integer
---@return LaneRunnerResult
function LaneRunner.Finish(run, myName, now)
    run.finished = true
    local meters = math.min(LaneRunner.Meters(run), LaneRunner.MAXIMUM_METERS)
    local result = { meters = meters, gold = 0, stripped = run.stripped, capped = run.stripped > 0, best = false, net = 0,
        paid = 0, reached = run.reached }
    if addon.Store.db.readonly then return result end
    if run.stake > 0 then
        local pending = settings().dashPending
        if type(pending) == "table" and pending.name == run.name then settings().dashPending = nil end
        result.net = LaneRunner.Net(run)
        local stored, _, paid = addon.Games.RecordPlay(run.name, "dash", run.stake, result.net, now)
        result.paid = stored and paid or 0
    end
    local state = LaneRunner.State()
    local day = dayOf(now)
    if state.day ~= day then state.day, state.paid = day, 0 end
    local gold = math.max(0, math.min(run.gold, LaneRunner.DAILY_CAP_COPPER - state.paid))
    if gold < run.gold then result.capped = true end
    if gold > 0 and addon.Wallet.Earn(myName, gold, "lanes", now, meters .. " m") then
        state.paid = state.paid + gold
        result.gold = gold
    end
    result.best = meters > state.b
    if result.best then state.b = meters end
    state.n = math.min(LaneRunner.MAXIMUM_RUNS, state.n + 1)
    local periodKey = addon.Games.PeriodKey(now)
    if meters > (state.weeks[periodKey] or 0) then state.weeks[periodKey] = meters end
    pruneWeeks(state.weeks)
    table.insert(state.recent, 1, { d = meters, g = result.gold, t = now })
    for index = #state.recent, LaneRunner.MAXIMUM_RECENT + 1, -1 do state.recent[index] = nil end
    LaneRunner.Publish(myName, now)
    return result
end

------------------------------------------------------------------ guild section

-- My section for the guild: { b, n, weeks, recent = { d, g, t } } (protocol 1.10).
---@return table
function LaneRunner.BuildSection()
    local state = LaneRunner.State()
    local section = { b = state.b, n = state.n, weeks = {}, recent = {} }
    for periodKey, meters in pairs(state.weeks) do section.weeks[periodKey] = meters end
    for index, entry in ipairs(state.recent) do section.recent[index] = { d = entry.d, g = entry.g, t = entry.t } end
    return section
end

-- Puts my section into my game record (a new revision, sent with the next sync). Returns true when stored.
---@param myName string|nil
---@param now integer
---@return boolean
function LaneRunner.Publish(myName, now)
    return addon.Games.SetSection(myName, "lanes", LaneRunner.BuildSection(), now)
end

-- A clean copy of a lanes section (mine or a peer's), or nil when anything is wrong. `horizon` bounds the times.
---@param section any
---@param horizon number
---@return table|nil
function LaneRunner.SanitizeSection(section, horizon)
    local SafeInteger = addon.Utility.SafeInteger
    if type(section) ~= "table" or type(section.weeks) ~= "table" or type(section.recent) ~= "table" then return nil end
    local best = SafeInteger(section.b, 0, LaneRunner.MAXIMUM_METERS)
    local runs = SafeInteger(section.n, 0, LaneRunner.MAXIMUM_RUNS)
    if not best or not runs then return nil end
    local clean = { b = best, n = runs, weeks = {}, recent = {} }
    local latestKey = horizon ~= math.huge and addon.Games.PeriodKey(horizon) or nil
    local weekCount = 0
    for periodKey, meters in pairs(section.weeks) do
        weekCount = weekCount + 1
        if weekCount > addon.Games.MAXIMUM_WEEKS or not addon.Games.IsPeriodKey(periodKey) then return nil end
        if latestKey and periodKey > latestKey then return nil end
        local clamped = SafeInteger(meters, 0, LaneRunner.MAXIMUM_METERS)
        if not clamped then return nil end
        clean.weeks[periodKey] = clamped
    end
    if #section.recent > LaneRunner.MAXIMUM_RECENT then return nil end
    for index = 1, #section.recent do
        local entry = section.recent[index]
        if type(entry) ~= "table" then return nil end
        local meters, gold = SafeInteger(entry.d, 0, LaneRunner.MAXIMUM_METERS), SafeInteger(entry.g, 0, LaneRunner.DAILY_CAP_COPPER)
        local playTime = SafeInteger(entry.t, 0, horizon)
        if not meters or not gold or not playTime then return nil end
        clean.recent[index] = { d = meters, g = gold, t = playTime }
    end
    return clean
end

-- Re-validates db.lanes and the pending stake mark on load. Returns true when anything had to be repaired.
---@param savedVariables table
---@return boolean repaired
function LaneRunner.SanitizePersisted(savedVariables)
    local repaired = false
    local ui = savedVariables.ui
    if type(ui) == "table" and ui.dashPending ~= nil then
        local pending = ui.dashPending
        local valid = type(pending) == "table" and addon.Utility.IsSafeName(pending.name)
            and addon.Utility.SafeInteger(pending.c, 1, addon.Games.MAXIMUM_STAKE) ~= nil
        if not valid then ui.dashPending, repaired = nil, true end
    end
    local saved = savedVariables.lanes
    if saved == nil then return repaired end
    local SafeInteger = addon.Utility.SafeInteger
    local horizon = addon.Store.Horizon()
    local section = type(saved) == "table" and LaneRunner.SanitizeSection({ b = saved.b, n = saved.n,
        weeks = type(saved.weeks) == "table" and saved.weeks or {}, recent = type(saved.recent) == "table" and saved.recent or {} }, horizon)
    local clean = section or { b = 0, n = 0, weeks = {}, recent = {} }
    clean.day = type(saved) == "table" and SafeInteger(saved.day, 0, 1000000) or 0
    clean.paid = type(saved) == "table" and SafeInteger(saved.paid, 0, LaneRunner.DAILY_CAP_COPPER) or 0
    savedVariables.lanes = clean
    return repaired or section == nil or type(saved) ~= "table" or clean.day ~= saved.day or clean.paid ~= saved.paid
end
