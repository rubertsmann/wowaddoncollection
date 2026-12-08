-- Circle: the pure scoring of the perfect circle weekly task (walk out, then a loop around a marked spot).
local function circleModule(harness) return harness.addon().Circle end

-- feeds samples { x, y, [map], [onFoot] } 0.1 s apart into an attempt; returns the first abort reason
local function feed(Circle, attempt, points, clock)
    clock = clock or attempt.started
    for _, point in ipairs(points) do
        clock = clock + 0.1
        local reason = Circle.Step(attempt, { x = point[1], y = point[2], map = point.map or 1, clock = clock,
            onFoot = point.onFoot ~= false })
        if reason then return reason, clock end
    end
    return nil, clock
end

-- a straight walk from (x1, y1) to (x2, y2) in `steps` steps (the start point not included)
local function line(x1, y1, x2, y2, steps)
    local points = {}
    for index = 1, steps do
        points[#points + 1] = { x1 + (x2 - x1) * index / steps, y1 + (y2 - y1) * index / steps }
    end
    return points
end

-- `turns` loops (signed: negative is clockwise) around (0, 0) starting at angle 0, radius rx/ry, `perLoop` points each
local function loop(rx, ry, turns, perLoop)
    local points = {}
    local total = math.floor(math.abs(turns) * perLoop + 0.5)
    for index = 1, total do
        local angle = (turns < 0 and -1 or 1) * 2 * math.pi * index / perLoop
        points[#points + 1] = { rx * math.cos(angle), ry * math.sin(angle) }
    end
    return points
end

local function concat(...)
    local all = {}
    for _, list in ipairs({ ... }) do for _, point in ipairs(list) do all[#all + 1] = point end end
    return all
end

local function score(Circle, points)
    local attempt = Circle.New({ x = 0, y = 0, map = 1 }, 0)
    local reason = feed(Circle, attempt, points)
    assert(reason == nil, "unexpected abort " .. tostring(reason))
    return Circle.Finish(attempt)
end

return {
    ["circle: a perfect circle scores about 100% with its radius"] = function(harness)
        local Circle = circleModule(harness)
        local value = score(Circle, concat(line(0, 0, 30, 0, 10), loop(30, 30, 1.05, 60)))
        local roundness, radius = Circle.Decode(value)
        harness.truthy(roundness >= 0.999, "roundness " .. roundness)
        harness.truthy(math.abs(radius - 30) < 0.5, "radius " .. radius)
    end,

    ["circle: an ellipse scores lower than a circle"] = function(harness)
        local Circle = circleModule(harness)
        local round = Circle.Decode(score(Circle, concat(line(0, 0, 30, 0, 10), loop(30, 30, 1.05, 60))))
        local ellipse = Circle.Decode(score(Circle, concat(line(0, 0, 45, 0, 10), loop(45, 30, 1.05, 60))))
        harness.truthy(ellipse < round - 0.05, ("ellipse %.4f vs round %.4f"):format(ellipse, round))
        harness.truthy(ellipse > 0.5, "an ellipse is still a loop: " .. ellipse)
    end,

    ["circle: standing still at the right distance changes nothing"] = function(harness)
        local Circle = circleModule(harness)
        local points = concat(line(0, 0, 30, 0, 10), loop(30, 30, 0.5, 60))
        local stand = points[#points]
        for index = 1, 500 do points[#points + 1] = { stand[1] + (index % 2) * 0.03, stand[2] } end   -- jitter under FOOT_STILL
        local rest = loop(30, 30, 1.05, 60)
        for index = 31, #rest do points[#points + 1] = rest[index] end
        local still = Circle.Decode(score(Circle, points))
        local plain = Circle.Decode(score(Circle, concat(line(0, 0, 30, 0, 10), loop(30, 30, 1.05, 60))))
        harness.truthy(math.abs(still - plain) < 0.002, ("still %.4f vs plain %.4f"):format(still, plain))
    end,

    ["circle: the walk out to a big circle is not scored"] = function(harness)
        local Circle = circleModule(harness)
        local value = score(Circle, concat(line(0, 0, 75, 0, 25), loop(75, 75, 1.05, 120)))
        local roundness, radius = Circle.Decode(value)
        harness.truthy(roundness >= 0.995, "roundness " .. roundness)
        harness.truthy(math.abs(radius - 75) < 1, "radius " .. radius)
    end,

    ["circle: phase 1 shows the distance and when the minimum is reached"] = function(harness)
        local Circle = circleModule(harness)
        local attempt = Circle.New({ x = 0, y = 0, map = 1 }, 0)
        feed(Circle, attempt, line(0, 0, 10, 0, 2))
        local live = Circle.Live(attempt, 0.2)
        harness.equal(live.phase, 1); harness.equal(live.reached, false)
        harness.truthy(math.abs(live.distance - 10) < 1e-9)
        feed(Circle, attempt, line(10, 0, 26, 0, 4), 0.2)
        live = Circle.Live(attempt, 0.6)
        harness.equal(live.phase, 1, "walking straight out does not start the loop"); harness.equal(live.reached, true)
        feed(Circle, attempt, { { 26, 3 } }, 0.6)
        harness.equal(Circle.Live(attempt, 0.7).phase, 2, "the first sideways step starts it")
        harness.equal(Circle.Live(attempt, 0.7).left, Circle.TIME - 0.7)
    end,

    ["circle: a sideways step inside the minimum radius does not start the loop"] = function(harness)
        local Circle = circleModule(harness)
        local attempt = Circle.New({ x = 0, y = 0, map = 1 }, 0)
        feed(Circle, attempt, concat(line(0, 0, 20, 0, 4), loop(20, 20, 1.2, 40)))
        harness.equal(Circle.Live(attempt, 2).phase, 1)
        local value, reason = Circle.Finish(attempt)
        harness.equal(value, nil); harness.equal(reason, "none")
    end,

    ["circle: a half circle or back and forth is no circle"] = function(harness)
        local Circle = circleModule(harness)
        local attempt = Circle.New({ x = 0, y = 0, map = 1 }, 0)
        feed(Circle, attempt, concat(line(0, 0, 30, 0, 10), loop(30, 30, 0.5, 60)))
        local value, reason = Circle.Finish(attempt)
        harness.equal(value, nil); harness.equal(reason, "loop")
        attempt = Circle.New({ x = 0, y = 0, map = 1 }, 0)
        local half = loop(30, 30, 0.5, 60)
        local points = concat(line(0, 0, 30, 0, 10), half)
        for index = #half - 1, 1, -1 do points[#points + 1] = half[index] end
        points[#points + 1] = { 30, 0 }
        points = concat(points, half)
        for index = #half - 1, 1, -1 do points[#points + 1] = half[index] end
        feed(Circle, attempt, points)
        value, reason = Circle.Finish(attempt)
        harness.equal(value, nil, "two times 180 degrees there and back cancel out"); harness.equal(reason, "loop")
    end,

    ["circle: clockwise counts like counterclockwise; more laps all count"] = function(harness)
        local Circle = circleModule(harness)
        local clockwise = Circle.Decode(score(Circle, concat(line(0, 0, 30, 0, 10), loop(30, 30, -1.05, 60))))
        harness.truthy(clockwise >= 0.999, "clockwise " .. clockwise)
        local attempt = Circle.New({ x = 0, y = 0, map = 1 }, 0)
        feed(Circle, attempt, concat(line(0, 0, 30, 0, 10), loop(30, 30, 2.5, 60)))
        harness.truthy(Circle.Live(attempt, 16).degrees > 880, "degrees " .. Circle.Live(attempt, 16).degrees)
    end,

    ["circle: a loop smaller than the minimum radius is no circle"] = function(harness)
        local Circle = circleModule(harness)
        -- walks out past 25 yd, then loops closer in: the loop's average distance stays below 25
        local attempt = Circle.New({ x = 0, y = 0, map = 1 }, 0)
        local points = line(0, 0, 26, 0, 3)
        for index = 1, 70 do
            local angle = 2 * math.pi * index / 60
            points[#points + 1] = { 26 * math.cos(angle) * (index <= 2 and 1 or 0.85), 26 * math.sin(angle) * (index <= 2 and 1 or 0.85) }
        end
        feed(Circle, attempt, points)
        local value, reason = Circle.Finish(attempt)
        harness.equal(value, nil); harness.equal(reason, "small")
    end,

    ["circle: value encoding, decoding and the tie-break to the bigger circle"] = function(harness)
        local Circle = circleModule(harness)
        harness.equal(Circle.Encode(0.99375, 6.14), 9937061)
        local roundness, radius = Circle.Decode(9937061)
        harness.equal(roundness, 0.9937); harness.equal(radius, 6.1)
        harness.equal(Circle.Encode(1, 500), Circle.MAXIMUM)
        harness.equal(Circle.Encode(-0.5, 3), 30, "a negative roundness is 0")
        harness.truthy(Circle.Encode(0.95, 10) > Circle.Encode(0.95, 3), "a tie goes to the bigger circle")
        harness.truthy(Circle.Encode(0.951, 2.2) > Circle.Encode(0.95, 30), "roundness first")
        harness.equal(Circle.Decode(nil), nil)
        harness.equal(Circle.Decode(-3), nil)
    end,

    ["circle: aborts on another map, no position, leaving foot or a jump"] = function(harness)
        local Circle = circleModule(harness)
        local start = line(0, 0, 6, 0, 10)
        for reason, bad in pairs({ map = { 6, 1, map = 2 }, position = { nil, nil }, foot = { 6, 1, onFoot = false },
            jump = { 30, 0 } }) do
            local attempt = Circle.New({ x = 0, y = 0, map = 1 }, 0)
            harness.equal(feed(Circle, attempt, concat(start, { bad })), reason)
        end
    end,
}
