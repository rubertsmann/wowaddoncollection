-- Survivor monster movement (Survivor.Motion, generated from survivor/src/rules/motion.ts): every preset of
-- Survivor.FORCES does what its kind says, slows pick the strongest and stop at the floor, and no other rules file
-- moves a monster itself.

local nextID = 0
local function enemy(x, y, speed)
    nextID = nextID + 1
    return { id = nextID, x = x, y = y, speed = speed or 24, radius = 7, hp = 10, slow = 0, root = 0, chill = 0 }
end

local KINDS = { impulse = "monster", hold = "monster", slow = "monster", pull = "field", push = "field", ring = "field" }

-- a run with no monsters but `monsters`, for field tests
local function fieldRun(monsters)
    return { enemies = monsters, events = {}, fields = {} }
end

local function count(events, kind)
    local seen = 0
    for _, event in ipairs(events) do if event.kind == kind then seen = seen + 1 end end
    return seen
end

local function readSource(name)
    local handle = assert(io.open("survivor/src/rules/" .. name, "rb"))
    local text = handle:read("*a")
    handle:close()
    return text
end

return {
    ["survivor motion: every force preset is listed once and has a known kind"] = function(harness)
        local Survivor = harness.addon().Survivor
        local listed = {}
        for _, key in ipairs(Survivor.FORCE_KEYS) do
            harness.truthy(not listed[key], key .. " is listed twice")
            listed[key] = true
            local force = Survivor.FORCES[key]
            harness.truthy(force, key .. " has no preset")
            harness.truthy(KINDS[force.kind], key .. ": unknown kind " .. tostring(force.kind))
            if force.kind == "hold" or force.kind == "slow" then harness.truthy(force.timer, key .. " counts no timer") end
            if KINDS[force.kind] == "field" then
                harness.truthy(force.radius and force.seconds, key .. ": a field needs a radius and seconds")
            end
        end
        for key in pairs(Survivor.FORCES) do harness.truthy(listed[key], key .. " is missing from FORCE_KEYS") end
    end,

    ["survivor motion: an impulse slides the monster straight away from the tower and stops"] = function(harness)
        local Survivor = harness.addon().Survivor
        local monster = enemy(30, 40)
        Survivor.Motion.Apply("cleave", monster)
        harness.equal(monster.x, 30, "a kick does not jump")
        local away = Survivor.FORCES.cleave.pixels
        local steps = 0
        while (monster.vx ~= 0 or monster.vy ~= 0) and steps < 300 do
            Survivor.Motion.Slide(monster, Survivor.STEP)
            steps = steps + 1
            if steps == 6 then harness.truthy(monster.x - 30 > 0.9 * 0.6 * away, "most of the slide is done after 0.2 s") end
        end
        harness.truthy(steps < 300, "the slide stops")
        harness.truthy(math.abs(monster.x - (30 + 0.6 * away)) < 0.1, "x slid along the line from the tower")
        harness.truthy(math.abs(monster.y - (40 + 0.8 * away)) < 0.1, "y slid along the line from the tower")
    end,

    ["survivor motion: slow monsters take weaker knockback, none more than the preset"] = function(harness)
        local Survivor = harness.addon().Survivor
        local function slid(speed)
            local monster = enemy(60, 0, speed)
            Survivor.Motion.Apply("cleave", monster)
            for _ = 1, 60 do Survivor.Motion.Slide(monster, Survivor.STEP) end
            return monster.x - 60
        end
        local away = Survivor.FORCES.cleave.pixels
        harness.truthy(math.abs(slid(24) - away) < 0.1, "a spider slides the preset's pixels")
        harness.truthy(math.abs(slid(14) - away * 14 / 24) < 0.1, "a bear slides less")
        harness.truthy(math.abs(slid(46) - away * Survivor.FORCE_RESPONSE_MAX) < 0.1, "a wolf slides no further than the preset")
        harness.truthy(math.abs(slid(1) - away * Survivor.FORCE_RESPONSE_MIN) < 0.1, "even a crawler slides the minimum")
    end,

    ["survivor motion: a slide never enters the contact ring nor runs out past the arena"] = function(harness)
        local Survivor = harness.addon().Survivor
        local inward = enemy(40, 0)
        inward.vx = -Survivor.MAX_FORCE_SPEED * 5
        for _ = 1, 30 do Survivor.Motion.Slide(inward, Survivor.STEP) end
        harness.truthy(inward.x >= Survivor.TOWER_RADIUS + inward.radius - 1e-9, "stops on the contact ring")
        local outward = enemy(Survivor.HALF_WIDTH - 5, 0)
        Survivor.Motion.Apply("phoenix", outward)
        for _ = 1, 60 do Survivor.Motion.Slide(outward, Survivor.STEP) end
        harness.truthy(outward.x <= Survivor.HALF_WIDTH, "stays inside the arena")
    end,

    ["survivor motion: a hold stops walking and takes each monster once"] = function(harness)
        local Survivor = harness.addon().Survivor
        local monster = enemy(50, 0)
        Survivor.Motion.Apply("bramble", monster, 2)
        harness.equal(Survivor.Motion.SpeedFactor(monster, 0), 0)
        harness.equal(Survivor.Motion.SpeedFactor(monster, 0.5), 0, "the frost aura does not undo a root")
        Survivor.Motion.Tick(monster, 1)
        harness.equal(Survivor.Motion.SpeedFactor(monster, 0), 1)
        Survivor.Motion.Apply("bramble", monster, 2)
        harness.equal(Survivor.Motion.SpeedFactor(monster, 0), 1, "bramble roots a monster only once")
    end,

    ["survivor motion: the strongest slow wins and the frost aura stops at the floor"] = function(harness)
        local Survivor = harness.addon().Survivor
        local monster = enemy(50, 0)
        Survivor.Motion.Apply("chill", monster, 1)
        harness.equal(Survivor.Motion.SpeedFactor(monster, 0), Survivor.CHILL_FACTOR)
        Survivor.Motion.Apply("nova", monster)
        harness.equal(Survivor.Motion.SpeedFactor(monster, 0), Survivor.NOVA_SLOW_FACTOR)
        harness.equal(Survivor.Motion.SpeedFactor(monster, 0.9), Survivor.SLOW_FLOOR)
    end,

    ["survivor motion: a walk never passes the contact ring"] = function(harness)
        local Survivor = harness.addon().Survivor
        local monster = enemy(30, 0, 1000)
        local walked = Survivor.Motion.Walk(monster, 30, 21, 1, Survivor.STEP)
        harness.equal(walked, 9)
        harness.truthy(math.abs(monster.x - 21) < 1e-9, "stops on the ring")
    end,

    ["survivor motion: only motion.ts writes a monster's position"] = function(harness)
        for _, name in ipairs({ "rules.ts", "data.ts", "types.ts", "mathx.ts" }) do
            local text = readSource(name)
            for line in text:gmatch("[^\n]+") do
                harness.truthy(not line:match("enemy%.[xy]%s*=[^=]") and not line:match("target%.[xy]%s*=[^=]"),
                    name .. " moves a monster itself: use Motion (" .. line .. ")")
            end
        end
    end,

    ["survivor motion: a pull draws monsters in its radius to the centre, never past it, slow ones slower"] = function(harness)
        local Survivor = harness.addon().Survivor
        local spider, bear, far = enemy(100, 0, 24), enemy(60, 40, 14), enemy(-100, 0, 24)
        local run = fieldRun({ spider, bear, far })
        Survivor.Motion.Open(run, "void", 60, 0)
        harness.equal(count(run.events, "field"), 1, "opening emits one field event")
        local pull = Survivor.FORCES.void.speed
        Survivor.Motion.Fields(run, spider, Survivor.STEP)
        harness.truthy(math.abs(spider.x - (100 - pull * Survivor.STEP)) < 1e-9, "a spider is pulled at full speed")
        Survivor.Motion.Fields(run, bear, Survivor.STEP)
        harness.truthy(math.abs(bear.y - (40 - pull * 14 / 24 * Survivor.STEP)) < 1e-9, "a bear is pulled slower")
        Survivor.Motion.Fields(run, far, Survivor.STEP)
        harness.equal(far.x, -100, "outside the radius nothing moves")
        for _ = 1, 60 do Survivor.Motion.Fields(run, spider, Survivor.STEP) end
        harness.truthy(math.abs(spider.x - 60) < 1e-9 and math.abs(spider.y) < 1e-9, "stops on the centre, never past it")
    end,

    ["survivor motion: a pull next to the tower stops monsters on the contact ring"] = function(harness)
        local Survivor = harness.addon().Survivor
        local monster = enemy(40, 0)
        local run = fieldRun({ monster })
        Survivor.Motion.Open(run, "void", 0, 0)
        for _ = 1, 60 do Survivor.Motion.Fields(run, monster, Survivor.STEP) end
        harness.truthy(math.abs(monster.x - (Survivor.TOWER_RADIUS + monster.radius)) < 1e-9, "on the ring: " .. monster.x)
    end,

    ["survivor motion: a push field drives monsters out, never past the arena edge"] = function(harness)
        local Survivor = harness.addon().Survivor
        Survivor.FORCES.testpush = { kind = "push", speed = 300, radius = 400, seconds = 5 }
        local monster = enemy(100, 0)
        local run = fieldRun({ monster })
        Survivor.Motion.Open(run, "testpush", 0, 0)
        for _ = 1, 60 do Survivor.Motion.Fields(run, monster, Survivor.STEP) end
        harness.equal(monster.x, Survivor.HALF_WIDTH, "held at the arena edge")
        Survivor.FORCES.testpush = nil
    end,

    ["survivor motion: a ring's edge runs out and kicks each monster once, away from its centre"] = function(harness)
        local Survivor = harness.addon().Survivor
        local near, out, beyond = enemy(30, 0), enemy(0, -40), enemy(80, 0)
        local run = fieldRun({ near, out, beyond })
        local ring = Survivor.Motion.Open(run, "shockwave", 0, 0, 50)
        harness.equal(Survivor.Motion.Reach(ring), 0, "the edge starts at the centre")
        local kicks, firstKick = 0, {}
        for stepIndex = 1, 12 do
            Survivor.Motion.Age(run, Survivor.STEP)
            for _, monster in ipairs(run.enemies) do
                local before = monster.vx or 0
                local beforeY = monster.vy or 0
                Survivor.Motion.Fields(run, monster, Survivor.STEP)
                if (monster.vx or 0) ~= before or (monster.vy or 0) ~= beforeY then
                    kicks = kicks + 1
                    firstKick[monster.id] = firstKick[monster.id] or stepIndex
                end
            end
        end
        harness.equal(kicks, 2, "the two inside the ring, once each")
        harness.truthy(firstKick[near.id] < firstKick[out.id], "the edge passes the nearer one first")
        harness.truthy(near.vx > 0 and out.vy < 0, "kicked away from the centre")
        harness.equal(beyond.vx, nil, "past the ring's radius nothing moves")
        harness.equal(#run.fields, 0, "the ring closed after its seconds")
    end,

    ["survivor motion: at most MAXIMUM_FIELDS fields; fields end after their seconds, on undying and at run end"] = function(harness)
        local Survivor = harness.addon().Survivor
        local run = fieldRun({})
        for index = 1, Survivor.MAXIMUM_FIELDS + 2 do Survivor.Motion.Open(run, "void", index, 0) end
        harness.equal(#run.fields, Survivor.MAXIMUM_FIELDS)
        harness.equal(run.fields[1].x, 3, "the oldest closed first")
        harness.equal(count(run.events, "fieldend"), 2)
        for _ = 1, math.ceil(Survivor.FORCES.void.seconds / Survivor.STEP) do Survivor.Motion.Age(run, Survivor.STEP) end
        harness.equal(#run.fields, 0, "all ended after their seconds")
        harness.equal(count(run.events, "fieldend"), Survivor.MAXIMUM_FIELDS + 2, "each closed once")
        -- in a run: undying and the end close every field
        local live = Survivor.NewRun("Me-R", 0, function() return 0.5 end)
        live.items, live.choices, live.spawnTimer = { undying = 1 }, nil, 1e9
        live.enemies = { { id = 1, kind = "bear", x = 24, y = 0, hp = 1e6, maxHp = 1e6, radius = 10, speed = 0, damage = 1e6, slow = 0, flash = 0 } }
        Survivor.Motion.Open(live, "void", -120, 80)   -- away from the bear, which must reach the tower
        Survivor.Advance(live, Survivor.STEP)
        harness.equal(count(Survivor.TakeEvents(live), "revive"), 1, "the tower rose")
        harness.equal(#live.fields, 0, "the tower rose: the field closed")
        Survivor.Motion.Open(live, "void", -120, 80)   -- away from the bear, which must reach the tower
        live.invulnerable = 0
        for _ = 1, 10 do Survivor.Advance(live, Survivor.STEP) end
        harness.equal(live.finished, "lost")
        harness.equal(#live.fields, 0, "the run ended: the field closed")
    end,

    ["survivor motion: every preset the rules name exists, and every monster preset is used"] = function(harness)
        local Survivor = harness.addon().Survivor
        local used = {}
        local text = readSource("rules.ts")
        for key in text:gmatch('Motion%.Apply%("([%w_]+)"') do used[key] = true end
        for key in text:gmatch('Motion%.Open%([%w_]+, "([%w_]+)"') do used[key] = true end
        for key in pairs(used) do harness.truthy(Survivor.FORCES[key], "rules.ts names an unknown preset: " .. key) end
        for key, force in pairs(Survivor.FORCES) do
            if KINDS[force.kind] == "monster" then harness.truthy(used[key], key .. " is never applied: remove it or use it") end
        end
    end,

    ["survivor motion: a crowd-control bot never holds the monsters off for good"] = function(harness)
        local Survivor = harness.addon({ now = 1794873600 }).Survivor
        local bots = assert(loadfile("tests/survivor_bots.lua"))()
        local longest, holes = 0, 0
        for seed = 1, 20 do
            local run = bots.Play(Survivor, "crowd-control", seed)
            longest = math.max(longest, run.time)
            if run.paths and run.paths.shadow == "void" then holes = holes + 1 end
        end
        harness.truthy(holes > 0, "some runs took the void path")
        harness.truthy(longest < bots.LIMIT, "a crowd-control run lasted " .. longest .. " s")
        print(string.format("    crowd-control bot: longest run %.0f s, void path in %d of 20 runs", longest, holes))
    end,
}
