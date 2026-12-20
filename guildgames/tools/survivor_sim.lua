-- Headless Survivor runs, for balancing without the game:
--   luajit tools/survivor_sim.lua [runs per build] [first seed]      (run from the guildgames folder)
-- Plays endless runs with three bot builds (full: the best end build from the start; half: every item at half level;
-- weak: a random card from the bolt on) on fixed seeds and
-- prints how long they last, and per minute: alive monsters, monsters past the arena's draw pool, and the tower damage
-- that came from monsters past the draw pool (monsters the player could not see).
GetServerTime = os.time   -- the client's server clock; Utility.Now() needs it outside the game
dofile("Libs/LibStub/LibStub.lua")
local xmlHandle = assert(io.open("Libs/LibGuildSync/LibGuildSync.xml", "rb"))
for fileName in xmlHandle:read("*a"):gmatch('<Script%s+file="([^"]+)"') do dofile("Libs/LibGuildSync/" .. fileName) end
xmlHandle:close()
local addon = { PROTOCOL_MAJOR = 1, PROTOCOL_MINOR = 0, PROTOCOL = 1, PREFIX = "GGames", SlashCommands = {}, Print = print }
for _, path in ipairs({ "Core/Base/Utility.lua", "Core/Base/Log.lua", "Core/Debug/Trace.lua", "Core/Base/Locale.lua",
    "Core/Data/Store.lua", "Core/Data/Games.lua", "Core/Minigames/Survivor.lua", "Core/Minigames/SurvivorBetting.lua" }) do
    assert(loadfile(path))("GuildGames", addon)
end
local Survivor = addon.Survivor
local runCount = tonumber(arg[1]) or 8
local firstSeed = tonumber(arg[2]) or 1
local DRAW_POOL = 120        -- the arena's enemy texture pool
local LIMIT = 30 * 60        -- seconds: a run this long is stopped

local function seeded(seed)
    return function() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
end

-- the item order of the bots' picks (weapons that keep monsters off the tower first)
local PRIORITY = { "nova", "cleave", "lightning", "starfall", "smite", "knives", "might", "haste", "armor", "regen",
    "barrier", "deflect", "thorns", "leech", "vitality", "reach", "volley", "pierce", "fireball", "axe", "bolt", "arcane",
    "shadow", "arrows", "icelance" }
local RANK = {}
for index, key in ipairs(PRIORITY) do RANK[key] = index end

local function byPriority(run)
    local best, bestRank = 1, math.huge
    for index, choice in ipairs(run.choices) do
        local rank = RANK[choice.key] or 99
        if rank < bestRank then best, bestRank = index, rank end
    end
    return best
end

-- the end build of a strong run: six weapons and every passive at their highest level (an upper bound)
local FULL = { nova = 4, cleave = 5, lightning = 5, starfall = 5, smite = 5, knives = 5, might = 5, haste = 5, armor = 5,
    regen = 5, barrier = 5, deflect = 5, thorns = 5, leech = 5, vitality = 5, reach = 4, volley = 2, pierce = 3 }

---@type table<string, { start: (fun(): table<string, integer>)|nil, pick: fun(run: table, pickRandom: fun(): number): integer }>
local BUILDS = {
    -- starts with the full build: how long the best build can last
    full = { start = function() local items = {} for key, level in pairs(FULL) do items[key] = level end return items end,
        pick = byPriority },
    -- starts with every item at half its level, then picks by priority
    half = { start = function() local items = {} for key, level in pairs(FULL) do items[key] = math.ceil(level / 2) end return items end,
        pick = byPriority },
    -- starts empty like a player (the first cards always hold an attack) and picks a random card
    weak = { pick = function(run, pickRandom) return math.min(#run.choices, 1 + math.floor(pickRandom() * #run.choices)) end },
}
local BUILD_ORDER = { "full", "half", "weak" }

-- the tower damage this step from touching monsters: all of it, and the part from list positions past the draw pool
local function contactDamage(run)
    local defense = Survivor.DefenseStats(run)
    local total, hidden = 0, 0
    for index, enemy in ipairs(run.enemies) do
        local length = math.sqrt(enemy.x * enemy.x + enemy.y * enemy.y)
        if enemy.hp > 0 and length <= Survivor.TOWER_RADIUS + enemy.radius + 0.001 then
            local damage = enemy.damage * defense.armor * (1 - defense.deflect) * Survivor.STEP
            total = total + damage
            if index > DRAW_POOL then hidden = hidden + damage end
        end
    end
    return total, hidden
end

local function play(buildName, seed)
    local run = Survivor.NewRun("Sim", 0, seeded(seed))
    local pickRandom = seeded(seed + 7919)
    local build = BUILDS[buildName]
    if build.start then
        run.items = build.start()
        run.maxHp = Survivor.MaxHealth(run)
        run.hp, run.shield, run.choices = run.maxHp, Survivor.DefenseStats(run).shield, nil
    end
    local minutes = {}
    local hiddenTotal, maxAlive = 0, 0
    while not run.finished and run.time < LIMIT do
        local minute = math.floor(run.time / 60) + 1
        local row = minutes[minute] or { alive = 0, hidden = 0, damage = 0, total = 0, samples = 0 }
        minutes[minute] = row
        local total, damage = contactDamage(run)
        Survivor.Advance(run, Survivor.STEP)
        while run.choices do assert(Survivor.Choose(run, build.pick(run, pickRandom))) end
        local alive = #run.enemies
        maxAlive = math.max(maxAlive, alive)
        row.alive, row.hidden, row.samples = row.alive + alive, row.hidden + math.max(0, alive - DRAW_POOL), row.samples + 1
        row.damage, row.total, hiddenTotal = row.damage + damage, row.total + total, hiddenTotal + damage
    end
    return { time = run.time, minutes = minutes, hidden = hiddenTotal, maxAlive = maxAlive, backlog = run.backlog or 0,
        level = run.level }
end

local function clock(seconds) return ("%d:%02d"):format(math.floor(seconds / 60), math.floor(seconds % 60)) end

for _, buildName in ipairs(BUILD_ORDER) do
    local results, sum = {}, 0
    for seed = firstSeed, firstSeed + runCount - 1 do
        local result = play(buildName, seed)
        results[#results + 1] = result
        sum = sum + result.time
    end
    local times = {}
    for index, result in ipairs(results) do times[index] = result.time end
    table.sort(times)
    local line = {}
    for _, seconds in ipairs(times) do line[#line + 1] = clock(seconds) end
    print(("%s build, %d runs: mean %s, median %s; ends: %s"):format(buildName, #results, clock(sum / #results),
        clock(times[math.floor((#times + 1) / 2)]), table.concat(line, " ")))
    print("  minute  alive(avg)  past-pool(avg)  contact-damage(sum)  from-past-pool(sum)  runs")
    local minuteCount = 0
    for _, result in ipairs(results) do minuteCount = math.max(minuteCount, #result.minutes) end
    for minute = 1, minuteCount do
        local alive, hidden, damage, total, samples, runs = 0, 0, 0, 0, 0, 0
        for _, result in ipairs(results) do
            local row = result.minutes[minute]
            if row then
                alive, hidden, damage, total = alive + row.alive, hidden + row.hidden, damage + row.damage, total + row.total
                samples, runs = samples + row.samples, runs + 1
            end
        end
        print(("  %6d  %10.1f  %14.1f  %19.1f  %19.1f  %4d"):format(minute, alive / samples, hidden / samples, total, damage, runs))
    end
    local hiddenAll, maxAlive, backlog = 0, 0, 0
    for _, result in ipairs(results) do
        hiddenAll, maxAlive, backlog = hiddenAll + result.hidden, math.max(maxAlive, result.maxAlive), math.max(backlog, result.backlog)
    end
    print(("  hidden damage in all runs: %.1f; most alive at once: %d; largest backlog at the end: %d"):format(hiddenAll,
        maxAlive, backlog))
end
