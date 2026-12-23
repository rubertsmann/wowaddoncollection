-- Survivor balance bots, shared by tests/test_survivor_balance.lua and tools/survivor_balance.lua (not a test file:
-- the runner only loads tests/test_*.lua). Returns { ORDER, PICKS, Play, Measure }.
local LIMIT = 30 * 60   -- seconds: a run still open here counts as "never ends"

local function seeded(seed)
    return function() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
end

-- a pick rule from a priority list: the offered card whose key comes first; unlisted keys last, in offer order
local function byPriority(list)
    local rank = {}
    for index, key in ipairs(list) do rank[key] = index end
    return function(run)
        local best, bestRank = 1, math.huge
        for index, choice in ipairs(run.choices) do
            local value = rank[choice.key] or 1000 + index
            if value < bestRank then best, bestRank = index, value end
        end
        return best
    end
end

local ATTACKS = { "nova", "cleave", "lightning", "starfall", "smite", "knives", "fireball", "axe", "arcane", "shadow",
    "arrows", "icelance", "bolt" }
local WEAPON_FIRST = {}
for _, key in ipairs(ATTACKS) do WEAPON_FIRST[#WEAPON_FIRST + 1] = key end
for _, key in ipairs({ "might", "haste", "reach", "volley", "pierce", "armor", "regen", "barrier", "vitality", "leech",
    "deflect", "thorns" }) do WEAPON_FIRST[#WEAPON_FIRST + 1] = key end
local PASSIVE_FIRST = { "thorns", "barrier", "deflect", "armor", "regen", "revenge", "frostaura", "undying", "laststand",
    "leech", "vitality", "siphon", "overgrowth", "might", "reach", "haste" }
for _, key in ipairs(ATTACKS) do PASSIVE_FIRST[#PASSIVE_FIRST + 1] = key end

-- the strongest crowd control first: what pulls, pushes, slows or hurts on touch (a path menu offers the path keys)
local CROWD_CONTROL = { "shadow", "void", "cleave", "knockout", "nova", "iced", "icelance", "glacier", "knives", "big",
    "wind", "axe", "bouncy" }
for _, key in ipairs(ATTACKS) do CROWD_CONTROL[#CROWD_CONTROL + 1] = key end
for _, key in ipairs({ "frostaura", "thorns", "reach", "haste", "might", "barrier", "armor", "regen" }) do
    CROWD_CONTROL[#CROWD_CONTROL + 1] = key
end

local Bots = {}
Bots.LIMIT = LIMIT
Bots.ORDER = { "first", "last", "second", "weapon-first", "passive-first" }
---@type table<string, fun(run: table): integer>
Bots.PICKS = {
    first = function() return 1 end,
    last = function(run) return #run.choices end,
    second = function(run) return math.min(2, #run.choices) end,
    ["weapon-first"] = byPriority(WEAPON_FIRST),
    ["passive-first"] = byPriority(PASSIVE_FIRST),
    -- not in ORDER (not a balance baseline): it bounds the run length when crowd control piles up
    ["crowd-control"] = byPriority(CROWD_CONTROL),
}

-- One run from the first pick to its end (or LIMIT). Returns the run.
---@param Survivor table
---@param name string
---@param seed integer
function Bots.Play(Survivor, name, seed)
    local pick = Bots.PICKS[name]
    local run = Survivor.NewRun("Bot", 0, seeded(seed * 7919 + 13))
    while not run.finished and run.time < LIMIT do
        Survivor.Advance(run, 0.25)
        while run.choices do assert(Survivor.Choose(run, pick(run))) end
    end
    return run
end

-- `count` seeded runs of one bot: median, mean and longest time, and the mean return per staked coin.
---@param Survivor table
---@param name string
---@param count integer
---@param firstSeed? integer
---@return { median: number, mean: number, longest: number, returnPerStake: number, times: number[] }
function Bots.Measure(Survivor, name, count, firstSeed)
    local times, total, returned = {}, 0, 0
    for seed = firstSeed or 1, (firstSeed or 1) + count - 1 do
        local run = Bots.Play(Survivor, name, seed)
        times[#times + 1] = run.time
        total = total + run.time
        returned = returned + Survivor.PercentAt(run.time) / 100
    end
    local sorted = {}
    for index, time in ipairs(times) do sorted[index] = time end
    table.sort(sorted)
    local middle = #sorted % 2 == 1 and sorted[(#sorted + 1) / 2] or (sorted[#sorted / 2] + sorted[#sorted / 2 + 1]) / 2
    return { median = middle, mean = total / #times, longest = sorted[#sorted], returnPerStake = returned / #times,
        times = times }
end

return Bots
