-- Survivor golden runs, shared by tests/test_survivor_golden.lua and tools/survivor_golden.lua (not a test file: the
-- runner only loads tests/test_*.lua). Plays the bots of tests/survivor_bots.lua on fixed seeds and returns one line
-- per sample: every number of the run state that the rules change, written with full precision, so two Survivor
-- implementations that play the same give the same lines. Returns { BOTS, SEEDS, SECONDS, EVERY, Lines }.
local Bots = dofile("tests/survivor_bots.lua")

local Golden = {}
Golden.BOTS = Bots.ORDER
Golden.SEEDS = { 1, 2, 3, 4, 5, 6, 7, 8 }
Golden.SECONDS = 600   -- a run still open here is stopped
Golden.EVERY = 2       -- seconds between samples

local function seeded(seed)
    return function() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
end

local function number(value) return string.format("%.17g", value or 0) end

-- the owned abilities as "key=level" in item order, and the elements as "key=element"
local function owned(Survivor, run)
    local items, elements = {}, {}
    for _, item in ipairs(Survivor.ITEMS) do
        local level = run.items[item.key]
        if level and level > 0 then items[#items + 1] = item.key .. "=" .. level end
        if run.elements[item.key] then elements[#elements + 1] = item.key .. "=" .. run.elements[item.key] end
    end
    return table.concat(items, ","), table.concat(elements, ",")
end

-- a sum over the monsters and projectiles that moves with every position, health and id
local function fingerprint(run)
    local enemies, shots = 0, 0
    for index, enemy in ipairs(run.enemies) do
        enemies = enemies + index * (enemy.x + 3 * enemy.y + 7 * enemy.hp) + enemy.id
    end
    for index, projectile in ipairs(run.projectiles) do
        shots = shots + index * (projectile.x + 3 * projectile.y + 7 * projectile.life)
    end
    return enemies, shots
end

local EVENT_KINDS = { "shot", "hit", "kill", "cleave", "nova", "blast", "zap", "hurt", "shieldbreak", "levelup",
    "milestone", "capped", "revive", "lost", "element", "bomb" }

-- The sample lines of one bot on one seed.
---@param Survivor table
---@param bot string
---@param seed integer
---@return string[]
function Golden.Lines(Survivor, bot, seed)
    local pick = Bots.PICKS[bot]
    local run = Survivor.NewRun("Bot", 0, seeded(seed * 7919 + 13))
    local counts, lines, nextSample = {}, {}, 0
    local function take()
        for _, event in ipairs(Survivor.TakeEvents(run)) do counts[event.kind] = (counts[event.kind] or 0) + 1 end
    end
    while true do
        while run.choices do assert(Survivor.Choose(run, pick(run))) end
        take()
        if run.time >= nextSample - 1e-9 or run.finished then
            local items, elements = owned(Survivor, run)
            local enemies, shots = fingerprint(run)
            local events = {}
            for index, kind in ipairs(EVENT_KINDS) do events[index] = counts[kind] or 0 end
            lines[#lines + 1] = table.concat({ number(run.time), number(run.hp), number(run.maxHp), run.level, run.xp,
                run.kills, #run.enemies, #run.projectiles, run.backlog, number(run.shield), number(run.overgrowth),
                number(enemies), number(shots), items, elements, table.concat(events, " ") }, "|")
            nextSample = nextSample + Golden.EVERY
        end
        if run.finished or run.time >= Golden.SECONDS then break end
        Survivor.Advance(run, Survivor.STEP)
    end
    return lines
end

return Golden
