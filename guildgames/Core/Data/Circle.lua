local addonName, addon = ...

-- The perfect circle: the scoring of one attempt of the weekly task "circle". The attempt marks a centre, the player
-- walks out (phase 1, not scored) and then walks a loop around it (phase 2). Phase 2 begins at the first moving step
-- past MIN_RADIUS that goes more sideways than outwards, so the walk out to a bigger circle is never scored.
-- Each step between two samples is a segment of length L at midpoint distance m from the centre:
--   R = sum(L * m) / sum(L)                       the circle's radius
--   D = sum(L * |m - R| / R) / sum(L)             the average deviation from it
--   roundness = max(0, 1 - D)
-- Weighting by length means standing still changes nothing. An attempt scores only with a net turn of at least 360
-- degrees around the centre (back and forth cancels out) and R >= MIN_RADIUS.
-- The stored value is roundness_bp * 1000 + radius_tenths: higher wins, and a roundness tie goes to the bigger circle.
-- Pure Lua: the samples come from Core/Game/ChallengeTracker.lua.
---@class CircleModule
local Circle = {}
addon.Circle = Circle

Circle.MIN_RADIUS = 25.0    -- yards; smaller circles are too easy to walk round
Circle.SAMPLE = 0.1         -- seconds between two samples during an attempt
Circle.TIME = 60            -- seconds from the start (after the countdown) to the automatic end
Circle.MAXIMUM = 10000999   -- the highest value: roundness 100%, radius 99.9 yd or more

local FULL_TURN = 2 * math.pi

---@class CircleAttempt
---@field cx number centre
---@field cy number
---@field map integer|nil
---@field started number clock of the start
---@field phase 1|2
---@field x number the last counted point
---@field y number
---@field segments { [1]: number, [2]: number }[] length and midpoint distance per scored step
---@field length number sum of the lengths
---@field weighted number sum of length * midpoint distance
---@field angle number net signed turn around the centre in phase 2 (radians)
---@field distance number the last sample's distance from the centre

-- A new attempt with its centre at `center` (my position when the countdown ended).
---@param center { x: number, y: number, map: integer|nil }
---@param clock number
---@return CircleAttempt
function Circle.New(center, clock)
    return { cx = center.x, cy = center.y, map = center.map, started = clock, phase = 1, x = center.x, y = center.y,
        segments = {}, length = 0, weighted = 0, angle = 0, distance = 0 }
end

---@param attempt CircleAttempt
---@param x number
---@param y number
---@return number
local function fromCenter(attempt, x, y) return math.sqrt((x - attempt.cx) ^ 2 + (y - attempt.cy) ^ 2) end

-- true when the step from the last point to (x, y) goes more around the centre than away from or towards it
---@param attempt CircleAttempt
---@param x number
---@param y number
---@return boolean
local function sideways(attempt, x, y)
    local stepX, stepY = x - attempt.x, y - attempt.y
    local outX, outY = (x + attempt.x) / 2 - attempt.cx, (y + attempt.y) / 2 - attempt.cy
    local out = math.sqrt(outX * outX + outY * outY)
    if out == 0 then return false end
    local radial = math.abs(stepX * outX + stepY * outY) / out
    local tangential = math.abs(stepX * outY - stepY * outX) / out
    return tangential > radial
end

-- One position sample. Returns the reason the attempt is aborted, or nil: "position" (none readable), "map" (another
-- map), "foot" (mounted, flying, swimming, dead ...), "jump" (more than FOOT_JUMP_CAP since the last sample). A step
-- shorter than FOOT_STILL is not counted yet (the next sample measures from the same point).
---@param attempt CircleAttempt
---@param sample { x: number|nil, y: number|nil, map: integer|nil, clock: number, onFoot: boolean }
---@return "position"|"map"|"foot"|"jump"|nil
function Circle.Step(attempt, sample)
    local Challenges = addon.Challenges
    local x, y = sample.x, sample.y
    if type(x) ~= "number" or type(y) ~= "number" then return "position" end
    if sample.map ~= attempt.map then return "map" end
    if not sample.onFoot then return "foot" end
    local step = math.sqrt((x - attempt.x) ^ 2 + (y - attempt.y) ^ 2)
    if step > Challenges.FOOT_JUMP_CAP then return "jump" end
    attempt.distance = fromCenter(attempt, x, y)
    if step < Challenges.FOOT_STILL then return nil end
    if attempt.phase == 1 then
        if attempt.distance < Circle.MIN_RADIUS or not sideways(attempt, x, y) then
            attempt.x, attempt.y = x, y
            return nil
        end
        attempt.phase = 2
    end
    local middle = fromCenter(attempt, (x + attempt.x) / 2, (y + attempt.y) / 2)
    attempt.segments[#attempt.segments + 1] = { step, middle }
    attempt.length = attempt.length + step
    attempt.weighted = attempt.weighted + step * middle
    local fromX, fromY = attempt.x - attempt.cx, attempt.y - attempt.cy
    local toX, toY = x - attempt.cx, y - attempt.cy
    attempt.angle = attempt.angle + math.atan2(fromX * toY - fromY * toX, fromX * toX + fromY * toY)
    attempt.x, attempt.y = x, y
    return nil
end

-- The radius and the average deviation (0..) of phase 2 so far; nil before it has a length.
---@param attempt CircleAttempt
---@return number|nil radius
---@return number|nil deviation
local function shape(attempt)
    if attempt.length <= 0 then return nil, nil end
    local radius = attempt.weighted / attempt.length
    if radius <= 0 then return nil, nil end
    local off = 0
    for _, segment in ipairs(attempt.segments) do off = off + segment[1] * math.abs(segment[2] - radius) end
    return radius, off / attempt.length / radius
end

---@class CircleLive
---@field phase 1|2
---@field distance number yards from the centre now
---@field reached boolean the distance is at least MIN_RADIUS
---@field radius number|nil phase 2: the radius so far
---@field offNow number|nil phase 2: how far off the radius I am now (signed fraction, + outside)
---@field deviation number|nil phase 2: the average deviation so far (fraction)
---@field degrees number phase 2: the net turn so far (0 or more)
---@field left number seconds until the automatic end

-- What the live display shows at `clock`.
---@param attempt CircleAttempt
---@param clock number
---@return CircleLive
function Circle.Live(attempt, clock)
    local radius, deviation = shape(attempt)
    return { phase = attempt.phase, distance = attempt.distance, reached = attempt.distance >= Circle.MIN_RADIUS,
        radius = radius, deviation = deviation, offNow = radius and (attempt.distance - radius) / radius or nil,
        degrees = math.abs(attempt.angle) * 180 / math.pi, left = math.max(0, Circle.TIME - (clock - attempt.started)) }
end

-- The attempt's value, or nil with the reason it scores nothing: "none" (the loop never began), "loop" (less than a
-- full turn), "small" (the radius is below MIN_RADIUS).
---@param attempt CircleAttempt
---@return integer|nil value
---@return "none"|"loop"|"small"|nil reason
function Circle.Finish(attempt)
    local radius, deviation = shape(attempt)
    if attempt.phase ~= 2 or not radius then return nil, "none" end
    if math.abs(attempt.angle) < FULL_TURN - 1e-9 then return nil, "loop" end
    if radius < Circle.MIN_RADIUS then return nil, "small" end
    return Circle.Encode(1 - deviation, radius), nil
end

-- The stored value of a roundness (0..1) and a radius in yards.
---@param roundness number
---@param radius number
---@return integer
function Circle.Encode(roundness, radius)
    local basisPoints = math.floor(math.max(0, math.min(1, roundness)) * 10000 + 1e-6)
    local tenths = math.min(999, math.max(0, math.floor(radius * 10 + 1e-6)))
    return basisPoints * 1000 + tenths
end

-- The roundness (0..1) and the radius (yards) of a stored value, or nil for no valid value.
---@param value any
---@return number|nil roundness
---@return number|nil radius
function Circle.Decode(value)
    if type(value) ~= "number" or value < 0 or value > Circle.MAXIMUM or value ~= math.floor(value) then return nil end
    return math.floor(value / 1000) / 10000, (value % 1000) / 10
end
