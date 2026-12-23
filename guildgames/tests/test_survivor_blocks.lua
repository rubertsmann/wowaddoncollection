-- Survivor's shared building blocks (Survivor.Blocks, generated from survivor/src/rules/status.ts, areas.ts, chain.ts,
-- target.ts and units.ts): statuses meet by their row's rule, shapes hit what touches them, a chain takes every monster
-- once in a fixed order, targets are picked the same way every time, and units keep one id counter.

local nextID = 0
local function enemy(x, y, extra)
    nextID = nextID + 1
    local monster = { id = nextID, x = x, y = y, speed = 24, radius = 7, hp = 10, slow = 0, root = 0, chill = 0 }
    for key, value in pairs(extra or {}) do monster[key] = value end
    return monster
end

local function blocks(harness) return harness.addon().Survivor.Blocks end

local function ids(list)
    local out = {}
    for index, monster in ipairs(list) do out[index] = monster.id end
    return table.concat(out, ",")
end

return {
    ["survivor blocks: every status row names a known rule and its own fields"] = function(harness)
        local Survivor = harness.addon().Survivor
        local rules = { strongest = true, replace = true, refresh = true, stack = true }
        local seen = 0
        for _, key in ipairs(Survivor.STATUS_ORDER) do
            local row = Survivor.STATUSES[key]
            harness.truthy(row, key .. " is in STATUS_ORDER but not in STATUSES")
            harness.truthy(rules[row.rule], key .. " has an unknown rule")
            harness.truthy((row.rule == "stack") == (row.stacks ~= nil), key .. ": only a stacking status counts stacks")
            harness.truthy(row.rule ~= "refresh" or row.power == nil, key .. ": a refreshing status has no power")
            seen = seen + 1
        end
        local rows = 0
        for _ in pairs(Survivor.STATUSES) do rows = rows + 1 end
        harness.equal(rows, seen)
    end,

    ["survivor blocks: strongest keeps the stronger power and the longer time"] = function(harness)
        local Status = blocks(harness).Status
        local monster = enemy(0, 0)
        Status.Apply(monster, "burn", 2, 5)
        Status.Apply(monster, "burn", 1, 3)
        harness.equal(monster.burn, 2)
        harness.equal(monster.burnDps, 5)
        harness.equal(Status.Get(monster, "burn"), 5)
        Status.Apply(monster, "burn", 3, 8)
        harness.equal(monster.burn, 3)
        harness.equal(monster.burnDps, 8)
        -- a status that ran out starts fresh: its old power is not kept
        monster.burn = 0
        Status.Apply(monster, "burn", 1, 2)
        harness.equal(monster.burnDps, 2)
    end,

    ["survivor blocks: replace sets both anew, refresh keeps the longer time"] = function(harness)
        local Status = blocks(harness).Status
        local monster = enemy(0, 0)
        Status.Apply(monster, "poison", 4, 9)
        Status.Apply(monster, "poison", 1, 2)
        harness.equal(monster.poison, 1)
        harness.equal(monster.poisonDps, 2)
        Status.Apply(monster, "iced", 2)
        Status.Apply(monster, "iced", 1)
        harness.equal(Status.Left(monster, "iced"), 2)
        harness.equal(Status.Get(monster, "iced"), 0)
    end,

    ["survivor blocks: stacks add up, share one timer and all go when it runs out"] = function(harness)
        local Status = blocks(harness).Status
        local monster = enemy(0, 0)
        Status.Apply(monster, "bleed", 3, 2)
        Status.Apply(monster, "bleed", 3, 2)
        Status.Apply(monster, "bleed", 3, 2)
        harness.equal(monster.bleedStacks, 3)
        harness.equal(Status.Get(monster, "bleed"), 6)
        Status.Tick(monster, "bleed", 2)
        harness.equal(monster.bleedStacks, 3)
        Status.Apply(monster, "bleed", 3, 2)
        harness.equal(monster.bleed, 3)
        harness.equal(monster.bleedStacks, 4)
        Status.Tick(monster, "bleed", 5)
        harness.equal(Status.Left(monster, "bleed"), 0)
        harness.equal(monster.bleedStacks, 0)
        harness.equal(Status.Get(monster, "bleed"), 0)
        Status.Apply(monster, "bleed", 3, 2)
        harness.equal(monster.bleedStacks, 1)
    end,

    ["survivor blocks: undying ends only the statuses whose row says so"] = function(harness)
        local Survivor = harness.addon().Survivor
        local Status = Survivor.Blocks.Status
        local monster = enemy(0, 0)
        for _, key in ipairs(Survivor.STATUS_ORDER) do Status.Apply(monster, key, 5, 1) end
        Status.Undying({ monster })
        for _, key in ipairs(Survivor.STATUS_ORDER) do
            local ends = Survivor.STATUSES[key].undying == true
            harness.equal(Status.Left(monster, key) == 0, ends, key)
        end
    end,

    ["survivor blocks: circles, segments and the lying 8 hit what touches them"] = function(harness)
        local Areas = blocks(harness).Areas
        harness.truthy(Areas.Circle(enemy(26, 0), 0, 0, 20))
        harness.truthy(not Areas.Circle(enemy(28, 0), 0, 0, 20))
        harness.truthy(Areas.Segment(enemy(50, 10), 0, 0, 100, 0, 8))
        harness.truthy(not Areas.Segment(enemy(50, 12), 0, 0, 100, 0, 8))
        -- past the segment's end the gap is to the end point
        harness.equal(Areas.SegmentGap(enemy(110, 0), 0, 0, 100, 0), 10)
        local eight = Areas.Eight(100)
        harness.equal(#eight, 32)
        local tip = Areas.EightAt(100, 0)
        harness.equal(tip[1], 100)
        harness.equal(tip[2], 0)
        harness.truthy(Areas.Band(enemy(100, 0), eight, 10))
        harness.truthy(Areas.Band(enemy(0, 0), eight, 10), "the 8 crosses the tower")
        harness.truthy(not Areas.Band(enemy(0, 60), eight, 10))
    end,

    ["survivor blocks: a new pulse ticks at once, then at its rate whatever the step"] = function(harness)
        local Areas = blocks(harness).Areas
        for _, step in ipairs({ 0.05, 0.1, 0.25 }) do
            local left, times = nil, {}
            for index = 1, math.floor(10 / step + 0.5) do
                local ticked
                left, ticked = Areas.Pulse(left, step, 0.5)
                if ticked then times[#times + 1] = index * step end
            end
            harness.equal(times[1], step, "step " .. step .. ": the first tick")
            -- the first gap carries the start's overshoot; every later gap is the rate
            for index = 3, #times do
                harness.truthy(math.abs(times[index] - times[index - 1] - 0.5) < 1e-6, "step " .. step .. " gap " .. index)
            end
            harness.truthy(#times >= 19, "step " .. step .. ": " .. #times .. " ticks in 10 s")
        end
    end,

    ["survivor blocks: a chain takes each monster once, nearest first, within its limits"] = function(harness)
        local Chain = blocks(harness).Chain
        local a, b, c, d, far = enemy(0, 0), enemy(30, 0), enemy(0, 20), enemy(60, 0), enemy(300, 0)
        local dead = enemy(10, 0, { hp = 0 })
        local run = { enemies = { far, d, c, b, a, dead } }
        local reached, links = Chain.Walk(run, a, { range = 35 })
        harness.equal(ids(reached), ids({ a, c, b, d }))
        harness.equal(#links, 3)
        harness.equal(links[3][1], b)
        harness.equal(links[3][2], d)
        harness.equal(ids((Chain.Walk(run, a, { range = 35, fanout = 1 }))), ids({ a, c }), "c has no one left in range")
        harness.equal(ids((Chain.Walk(run, a, { range = 35, depth = 1 }))), ids({ a, c, b }))
        harness.equal(ids((Chain.Walk(run, a, { range = 35, cap = 2 }))), ids({ a, c }))
        -- edge to edge: two 7 px monsters 30 apart are 16 apart at their edges
        harness.equal(ids((Chain.Walk(run, a, { range = 16, edge = true, depth = 1 }))), ids({ a, c, b }))
        -- two chains of one pulse share their list: the second takes no monster twice
        local seen = {}
        Chain.Walk(run, a, { range = 35, depth = 1, seen = seen })
        local second = Chain.Walk(run, b, { range = 35, seen = seen })
        harness.equal(ids(second), ids({ b, d }))
    end,

    ["survivor blocks: targets are picked in a fixed order"] = function(harness)
        local Target = blocks(harness).Target
        local a, b, c = enemy(10, 0, { hp = 5 }), enemy(-10, 0, { hp = 30 }), enemy(0, 50, { hp = 30 })
        local dead = enemy(1, 0, { hp = 0 })
        local run = { enemies = { c, b, a, dead } }
        harness.equal(Target.Nearest(run, 0, 0, 100), a, "a tie goes to the lower id")
        harness.equal(Target.Nearest(run, 0, 0, 100, { [a.id] = true }), b)
        harness.equal(Target.Nearest(run, 0, 0, 5), nil)
        harness.equal(ids(Target.Farthest(run)), ids({ c, a, b }))
        harness.equal(ids(Target.Toughest(run)), ids({ b, c, a }))
        harness.equal(Target.ByID(run, b.id), b)
        harness.equal(Target.ByID(run, dead.id), nil)
        harness.equal(Target.ByID(run, nil), nil)
    end,

    ["survivor blocks: units get ids from one counter, count by kind and go together"] = function(harness)
        local Units = blocks(harness).Units
        local run = {}
        local first = Units.Add(run, { kind = "volcano" })
        local second = Units.Add(run, { kind = "block" })
        Units.Add(run, { kind = "block" })
        harness.equal(first.id, 1)
        harness.equal(second.id, 2)
        harness.equal(Units.Count(run, "block"), 2)
        harness.equal(Units.Count(run, "ringbolt"), 0)
        run.beams = { {} }
        Units.Clear(run)
        harness.equal(#run.units, 0)
        harness.equal(#run.beams, 0)
        harness.equal(Units.Add(run, { kind = "volcano" }).id, 4, "ids are never reused in a run")
    end,
}
