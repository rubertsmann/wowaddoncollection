-- Survivor passive-build abilities: siphon, overgrowth, revenge, last stand, frost aura and undying, each in a
-- standoff (monsters placed by hand, no spawns), and a replay with all of them.
local NOW = 1794873600   -- 2026-11-17 00:00 UTC

local function seeded(seed)
    return function() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
end

-- a run as it was before the first pick existed: the fire bolt owned, no cards open (for tests that set up abilities)
local function boltRun(Survivor, name, stake, randomFunction)
    local run = Survivor.NewRun(name, stake, randomFunction)
    run.items, run.cooldowns, run.choices = { bolt = 1 }, { bolt = 0.4 }, nil
    return run
end

local function near(harness, value, expected, tolerance, label)
    harness.truthy(math.abs(value - expected) <= tolerance, label .. ": " .. tostring(value) .. " (expected " .. expected .. ")")
end

-- a run with `items`, no spawns, and the given monsters { x, y, radius, speed, damage } (a bear by default)
local function standoff(Survivor, items, monsters)
    local run = boltRun(Survivor, "Me-R", 0, seeded(2))
    run.items, run.spawnTimer = items, 1e9
    for index, spec in ipairs(monsters) do
        run.nextID = index
        run.enemies[index] = { id = index, kind = "bear", x = spec.x, y = spec.y or 0, hp = 1e6, maxHp = 1e6,
            radius = spec.radius or 10, speed = spec.speed or 0, damage = spec.damage or 0, slow = spec.slow or 0, flash = 0 }
    end
    run.shield = Survivor.DefenseStats(run).shield
    return run
end

local function advance(Survivor, run, seconds)
    for _ = 1, math.floor(seconds / Survivor.STEP + 0.5) do Survivor.Advance(run, Survivor.STEP) end
end

local TOUCHING = 24   -- tower radius 14 + bear radius 10

return {
    ["survivor abilities: siphon heals a share of thorns damage; overgrowth turns overflow into a shield hit after the barrier"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { thorns = 5, siphon = 5 }, { { x = TOUCHING } })
        run.hp = 50
        advance(Survivor, run, 2)
        near(harness, run.hp, 50 + 25 * 2 * 0.2, 0.5, "thorns 25/s, siphon 20%")
        -- overgrowth: regeneration at full health fills a shield of up to 10 per level
        local green = standoff(Survivor, { regen = 5, overgrowth = 2 }, {})
        advance(Survivor, green, 6)
        harness.equal(green.overgrowth, 20, "capped at 20")
        harness.equal(Survivor.DefenseStats(green).overgrowth, 20)
        -- damage order: barrier, then overgrowth, then health
        local order = standoff(Survivor, { barrier = 1, overgrowth = 2 }, { { x = TOUCHING, damage = 10 } })
        order.overgrowth = 20
        advance(Survivor, order, 1)
        near(harness, order.shield, 5, 0.4, "the barrier takes the first 10")
        harness.equal(order.overgrowth, 20); harness.equal(order.hp, Survivor.BASE_HP)
        advance(Survivor, order, 1)
        harness.equal(order.shield, 0)
        near(harness, order.overgrowth, 15, 0.4, "then the green shield")
        harness.equal(order.hp, Survivor.BASE_HP)
        advance(Survivor, order, 2)
        harness.equal(order.overgrowth, 0)
        near(harness, order.hp, Survivor.BASE_HP - 5, 0.4, "then health")
    end,

    ["survivor abilities: haste refills the barrier and charges revenge sooner; reach widens the thorns"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local plain = Survivor.DefenseStats(standoff(Survivor, { barrier = 1 }, {}))
        local hasted = Survivor.DefenseStats(standoff(Survivor, { barrier = 1, haste = 2 }, {}))
        near(harness, hasted.shieldPause, plain.shieldPause * 0.88 ^ 2, 1e-9, "haste shortens the pause")
        near(harness, hasted.shieldRefill, plain.shieldRefill / 0.88 ^ 2, 1e-9, "haste speeds the refill")
        harness.equal(Survivor.DefenseStats(standoff(Survivor, { thorns = 1 }, {})).bramble, 0, "thorns alone: only on touch")
        local reached = Survivor.DefenseStats(standoff(Survivor, { thorns = 1, reach = 4 }, {})).bramble
        near(harness, reached, Survivor.TOWER_RADIUS * 0.6, 1e-9, "reach lets thorns hit before the touch")
        local bramble = standoff(Survivor, { thorns = 2, reach = 2 }, {})
        bramble.paths = { thorns = "bramble" }
        local both = Survivor.DefenseStats(bramble).bramble
        near(harness, both, (20 + Survivor.TOWER_RADIUS) * 1.3 - Survivor.TOWER_RADIUS, 1e-9, "reach widens the bramble ring too")
        local items = {}
        for _, item in ipairs(Survivor.ITEMS) do items[item.key] = item end
        harness.truthy(Survivor.Unlocked({ items = { barrier = 1 } }, items.haste), "haste is offered with only the barrier")
        harness.truthy(Survivor.Unlocked({ items = { revenge = 1 } }, items.haste), "haste is offered with only revenge")
        near(harness, Survivor.DefenseStats(standoff(Survivor, { revenge = 1, haste = 3 }, {})).revengeThreshold,
            Survivor.REVENGE_THRESHOLD * 0.88 ^ 3, 1e-9, "haste: revenge needs less damage taken")
        harness.truthy(Survivor.Unlocked({ items = { thorns = 1 } }, items.reach), "reach is offered with only thorns")
    end,

    ["survivor abilities: revenge strikes back every 30 damage taken, barrier included, at most once a second"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { revenge = 2, barrier = 1 }, { { x = TOUCHING, damage = 10 }, { x = 0, y = 55 } })
        local blasts = {}
        for _ = 1, math.floor(3.2 / Survivor.STEP) do
            Survivor.Advance(run, Survivor.STEP)
            for _, event in ipairs(Survivor.TakeEvents(run)) do
                if event.kind == "blast" and event.weapon == "revenge" then blasts[#blasts + 1] = run.time end
            end
        end
        harness.equal(#blasts, 1, "30 damage after 3 s (15 on the barrier, 15 on health)")
        near(harness, blasts[1], 3, 0.1, "at 3 s")
        near(harness, 1e6 - run.enemies[2].hp, 24, 1e-6, "12 x 2 to a monster within 60 px")
        harness.equal(run.enemies[2].x, 0, "revenge does not push")
        -- a flood of damage: still one shockwave a second
        local flood = standoff(Survivor, { revenge = 1 }, { { x = TOUCHING, damage = 3000 } })
        flood.hp, flood.maxHp = 1e9, 1e9
        local count = 0
        for _ = 1, math.floor(3 / Survivor.STEP) do
            flood.hp = 1e9
            Survivor.Advance(flood, Survivor.STEP)
            for _, event in ipairs(Survivor.TakeEvents(flood)) do
                if event.kind == "blast" and event.weapon == "revenge" then count = count + 1 end
            end
        end
        harness.truthy(count >= 2 and count <= 3, "once a second: " .. count)
    end,

    ["survivor abilities: last stand below 40% health takes less damage and heals more; frost aura slows nearby monsters"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local low = standoff(Survivor, { laststand = 2 }, { { x = TOUCHING, damage = 10 } })
        low.hp = 30
        advance(Survivor, low, 1)
        near(harness, low.hp, 30 - 8, 0.4, "20% less damage at 30 health")
        local high = standoff(Survivor, { laststand = 2 }, { { x = TOUCHING, damage = 10 } })
        high.hp = 90
        advance(Survivor, high, 1)
        near(harness, high.hp, 80, 0.4, "full damage above 40%")
        local healing = standoff(Survivor, { laststand = 2, regen = 5 }, {})
        healing.hp = 20
        advance(Survivor, healing, 1)
        near(harness, healing.hp, 28, 0.2, "regeneration 4/s doubled")
        -- frost aura: 2 levels slow by 16% within 55 px of the wall
        local function moved(items, slow)
            local run = standoff(Survivor, items, { { x = 70, radius = 7, speed = 10, slow = slow } })
            advance(Survivor, run, 1)
            return 70 - run.enemies[1].x
        end
        near(harness, moved({}, 0), 10, 1e-6, "plain")
        near(harness, moved({ frostaura = 2 }, 0), 8.4, 1e-6, "inside the aura")
        near(harness, moved({ frostaura = 2 }, 5), 10 * Survivor.SLOW_FLOOR, 1e-6, "stacks with the nova slow, never below the floor")
        local deep = standoff(Survivor, { frostaura = 1 }, { { x = 70, radius = 7, speed = 10, slow = 5 } })
        advance(Survivor, deep, 1)
        near(harness, 70 - deep.enemies[1].x, 10 * math.max(Survivor.SLOW_FLOOR, Survivor.NOVA_SLOW_FACTOR * 0.92), 1e-6,
            "a small aura on the nova slow")
        local far = standoff(Survivor, { frostaura = 2 }, { { x = 140, radius = 7, speed = 10 } })
        advance(Survivor, far, 1)
        near(harness, 140 - far.enemies[1].x, 10, 1e-6, "outside the aura")
    end,

    ["survivor abilities: undying raises the tower once per run, even with two lethal hits and a level-up in the same step"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { undying = 1 }, { { x = TOUCHING, damage = 5000 }, { x = -TOUCHING, damage = 5000 } })
        run.xp = 1000   -- a level-up waits in the same step
        local revives = 0
        local function take()
            for _, event in ipairs(Survivor.TakeEvents(run)) do if event.kind == "revive" then revives = revives + 1 end end
        end
        Survivor.Advance(run, Survivor.STEP); take()
        harness.equal(revives, 1); harness.equal(run.finished, nil)
        near(harness, run.hp, 20, 1e-6, "rises with 20% health")
        harness.truthy(run.choices, "the level-up is offered")
        while run.choices do assert(Survivor.Choose(run, 1)) end
        advance(Survivor, run, 1.5); take()
        harness.equal(run.finished, nil, "no damage for 2 s")
        local guard = 0
        while not run.finished do
            guard = guard + 1; assert(guard < 1000)
            Survivor.Advance(run, Survivor.STEP); take()
            while run.choices do assert(Survivor.Choose(run, 1)) end
        end
        harness.equal(revives, 1, "only once per run"); harness.equal(run.finished, "lost"); harness.equal(run.hp, 0)
        local time = run.time
        Survivor.Advance(run, 1)
        harness.equal(run.time, time, "nothing after the end")
        local stats = Survivor.DefenseStats
        harness.equal(stats(standoff(Survivor, { undying = 2 }, {})).undying, 0.35)
        harness.equal(stats(standoff(Survivor, { undying = 3 }, {})).undying, 0.5)
    end,

    ["survivor abilities: the same seed and picks replay the same run with every new ability"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local function play()
            local run = boltRun(Survivor, "Me-R", 0, seeded(77))
            run.items = { bolt = 3, nova = 2, thorns = 3, siphon = 2, barrier = 2,
                regen = 2, overgrowth = 2, revenge = 2, laststand = 2, frostaura = 2, undying = 1 }
            run.paths = { thorns = "venom", barrier = "retribution" }
            run.shield = Survivor.DefenseStats(run).shield
            while not run.finished and run.time < 420 do
                Survivor.Advance(run, 0.25)
                while run.choices do assert(Survivor.Choose(run, #run.choices)) end
            end
            return run
        end
        local first, second = play(), play()
        harness.equal(first.time, second.time); harness.equal(first.kills, second.kills); harness.equal(first.hp, second.hp)
        harness.equal(first.level, second.level); harness.equal(first.overgrowth, second.overgrowth)
    end,
}
