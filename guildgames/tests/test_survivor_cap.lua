-- Survivor alive cap: never more monsters alive than the arena draws, spawns past the cap wait in a counted backlog,
-- the same seed plays the same, and the long-run tuning (the best build lasts about 13 minutes, a build without slow
-- and knockback still ends before 8:00).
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

-- an endless run whose tower cannot fall and has no weapons: monsters pile up at the fastest spawn rate
local function crowded(addon, seed)
    local run = boltRun(addon.Survivor, "Me-R", 0, seeded(seed))
    run.items, run.time = {}, 300
    return run
end

local function advanceUnkillable(Survivor, run, seconds)
    for _ = 1, math.floor(seconds / Survivor.STEP + 0.5) do
        run.hp, run.maxHp = 1e9, 1e9
        Survivor.Advance(run, Survivor.STEP)
        while run.choices do assert(Survivor.Choose(run, 1)) end   -- kills level up; a waiting card pauses the run
    end
end

-- the end build of a strong run: six weapons and every passive at their highest level
local FULL = { nova = 4, cleave = 5, lightning = 5, starfall = 5, smite = 5, knives = 5, might = 5, haste = 5, armor = 5,
    regen = 5, barrier = 5, deflect = 5, thorns = 5, leech = 5, vitality = 5, reach = 4, volley = 2, pierce = 3 }

-- plays an endless run with `items` from the start to its end; returns the seconds survived
local function survive(Survivor, items, seed)
    local run = boltRun(Survivor, "Me-R", 0, seeded(seed))
    run.items = {}
    for key, level in pairs(items) do run.items[key] = level end
    run.maxHp = Survivor.MaxHealth(run)
    run.hp, run.shield = run.maxHp, Survivor.DefenseStats(run).shield
    while not run.finished and run.time < 1800 do
        Survivor.Advance(run, 0.25)
        while run.choices do assert(Survivor.Choose(run, 1)) end
    end
    return run.time, run
end

return {
    ["survivor cap: never more than MAXIMUM_ENEMIES alive; spawns past it wait in the backlog and walk in later"] = function(harness)
        local addon = harness.addon({ now = NOW })
        local Survivor = addon.Survivor
        harness.equal(Survivor.MAXIMUM_ENEMIES, 120)
        local run = crowded(addon, 3)
        local reached = false
        for _ = 1, math.floor(60 / Survivor.STEP) do
            run.hp, run.maxHp = 1e9, 1e9
            Survivor.Advance(run, Survivor.STEP)
            harness.truthy(#run.enemies <= Survivor.MAXIMUM_ENEMIES, "alive " .. #run.enemies)
            if #run.enemies == Survivor.MAXIMUM_ENEMIES then reached = true end
        end
        harness.truthy(reached, "the cap was reached")
        harness.equal(run.maxAlive, Survivor.MAXIMUM_ENEMIES)
        harness.truthy(run.backlog > 0, "spawns wait: " .. run.backlog)
        -- a bomb frees every place (the dead leave at the end of the next step): the backlog walks in, up to the cap
        local waiting = run.backlog
        harness.truthy(waiting > Survivor.MAXIMUM_ENEMIES, "waiting " .. waiting)
        Survivor.Bomb(run)
        advanceUnkillable(Survivor, run, 2 * Survivor.STEP)
        harness.equal(#run.enemies, Survivor.MAXIMUM_ENEMIES)
        for _, enemy in ipairs(run.enemies) do harness.truthy(enemy.hp > 0, "only fresh monsters") end
        harness.truthy(run.backlog < waiting, "the backlog drains")
    end,

    ["survivor cap: the backlog is a capped counter, not a growing list"] = function(harness)
        local addon = harness.addon({ now = NOW })
        local Survivor = addon.Survivor
        local run = crowded(addon, 4)
        advanceUnkillable(Survivor, run, 30)
        run.backlog = Survivor.MAXIMUM_BACKLOG
        advanceUnkillable(Survivor, run, 10)
        harness.equal(run.backlog, Survivor.MAXIMUM_BACKLOG, "full: new spawns are dropped")
        harness.equal(type(run.backlog), "number")
        harness.equal(#run.enemies, Survivor.MAXIMUM_ENEMIES)
    end,

    ["survivor cap: the same seed plays the same with the cap engaged"] = function(harness)
        local addon = harness.addon({ now = NOW })
        local Survivor = addon.Survivor
        local first, second = crowded(addon, 9), crowded(addon, 9)
        first.items, second.items = { nova = 2, cleave = 2 }, { nova = 2, cleave = 2 }
        advanceUnkillable(Survivor, first, 45)
        advanceUnkillable(Survivor, second, 45)
        harness.equal(first.backlog, second.backlog); harness.equal(first.nextID, second.nextID)
        harness.equal(first.kills, second.kills); harness.equal(#first.enemies, #second.enemies)
        for index, enemy in ipairs(first.enemies) do
            local other = second.enemies[index]
            harness.equal(enemy.id, other.id); harness.equal(enemy.x, other.x); harness.equal(enemy.hp, other.hp)
        end
    end,

    ["survivor cap: the best build lasts about 13 minutes, one without slow and knockback still ends before 8:00"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        for _, seed in ipairs({ 1, 2 }) do
            local seconds, run = survive(Survivor, FULL, seed)
            harness.truthy(seconds >= 11 * 60 and seconds <= 16 * 60, "full build, seed " .. seed .. ": " .. seconds .. " s")
            harness.equal(run.finished, "lost")
            harness.equal(run.maxAlive, Survivor.MAXIMUM_ENEMIES, "late runs reach the cap")
        end
        local plain = {}
        for key, level in pairs(FULL) do plain[key] = level end
        plain.nova, plain.cleave, plain.fireball, plain.axe = nil, nil, 5, 5
        Survivor.FORCES.dog.pixels = 0   -- the axe takes the dog path, whose shove is a knockback too
        local seconds = survive(Survivor, plain, 1)
        harness.truthy(seconds < 8 * 60, "no slow, no knockback: " .. seconds .. " s")
    end,
}
