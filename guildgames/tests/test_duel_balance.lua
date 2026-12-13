-- Companion duel balance with the abilities (DuelBot plays both sides through the engine). A sample runs with the
-- suite and pins the pace; DUEL_BALANCE=full runs every pairing of a rarity and prints the mirror win shares (the
-- numbers to tune the catalog by; the 60% mirror goal is a report, not pinned yet).

local function fighter(level)
    return { npc = 100, n = "Wolf", cls = "normal", disp = 1, ty = 0, al = 1, atk = level, def = level, spd = level, vit = level }
end

local FULL = os.getenv("DUEL_BALANCE") == "full"

-- Mirror fights of one rarity: every ability against every other of the same rarity (both sides each way), on equal
-- type-0 fighters, each with { ability, attack, block, guard }. Returns per ability: wins, games; and the totals.
local function mirrors(addon, rarity, step)
    local DuelBot = addon.DuelBot
    local list = {}
    for _, entry in ipairs(addon.DuelAbilities.LIST) do if entry.rarity == rarity and not entry.boss then list[#list + 1] = entry.id end end
    local results, totals = {}, { damaging = 0, faints = 0, games = 0 }
    for _, id in ipairs(list) do results[id] = { wins = 0, games = 0 } end
    for first = 1, #list do
        for second = first + 1, #list, step do
            for round = 1, 2 do
                local a, b = list[first], list[second]
                if round == 2 then a, b = b, a end
                local level = 60 + ((first * 31 + second * 17 + round) % 300)
                local state, counts = DuelBot.Simulate({ fighter(level), fighter(level) }, { fighter(level), fighter(level) },
                    ("bal#%s#%s"):format(a, b), {
                        a = { { a, "attack", "block", "guard" }, { a, "attack", "block", "guard" } },
                        b = { { b, "attack", "block", "guard" }, { b, "attack", "block", "guard" } } })
                results[a].games, results[b].games = results[a].games + 1, results[b].games + 1
                if state.winner == "a" then results[a].wins = results[a].wins + 1
                elseif state.winner == "b" then results[b].wins = results[b].wins + 1
                else results[a].wins, results[b].wins = results[a].wins + 0.5, results[b].wins + 0.5 end
                totals.damaging, totals.faints, totals.games = totals.damaging + counts.damaging, totals.faints + counts.faints, totals.games + 1
            end
        end
    end
    return results, totals, list
end

-- The pace of the base game under the same bots: damaging turns per faint with only the 4 base moves.
local function basePace(addon)
    local damaging, faints = 0, 0
    local moves = { "attack", "block", "guard", "focus" }
    for seed = 1, 150 do
        local level = 60 + (seed * 37) % 300
        local _, counts = addon.DuelBot.Simulate({ fighter(level), fighter(level) }, { fighter(level), fighter(level) },
            "base#" .. seed, { a = { moves, moves }, b = { moves, moves } })
        damaging, faints = damaging + counts.damaging, faints + counts.faints
    end
    return damaging / faints
end

return {
    ["duel balance: at least 3 damaging turns per faint and at most 1.25 of the base pace per rarity"] = function(harness)
        local addon = harness.addon()
        local worst = {}
        local base = basePace(addon)
        if FULL then print(("base moves: %.2f damaging turns per faint"):format(base)) end
        for _, rarity in ipairs({ "common", "rare", "epic", "legendary" }) do
            local results, totals, list = mirrors(addon, rarity, FULL and 1 or 6)
            local perFaint = totals.damaging / math.max(1, totals.faints)
            if FULL then print(("%s: %d games, %.2f damaging turns per faint (%.2f of the base)"):format(rarity, totals.games, perFaint, perFaint / base)) end
            harness.truthy(perFaint >= 3 and perFaint <= base * 1.25, rarity .. " damaging turns per faint " .. perFaint)
            table.sort(list, function(left, right) return results[left].wins / results[left].games > results[right].wins / results[right].games end)
            for _, id in ipairs(list) do
                local share = results[id].wins / results[id].games
                if FULL then print(("  %-18s %5.1f%% of %d"):format(id, share * 100, results[id].games)) end
                if share > 0.6 then worst[#worst + 1] = ("%s %.0f%%"):format(id, share * 100) end
            end
        end
        if FULL then print(("over 60%% of their mirrors: %d: %s"):format(#worst, table.concat(worst, ", "))) end
    end,

    ["duel balance: every boss move kind holds its own against the catalog's legendaries, without a runaway"] = function(harness)
        local addon = harness.addon()
        local DuelBot, catalog = addon.DuelBot, addon.DuelAbilities
        local legendaries, byKind = {}, {}
        for _, entry in ipairs(catalog.LIST) do
            if entry.rarity == "legendary" and not entry.boss then legendaries[#legendaries + 1] = entry.id end
            if entry.boss and not byKind[entry.kind] then byKind[entry.kind] = entry.id end
        end
        local damaging, faints = 0, 0
        for _, kind in ipairs(addon.Utility.SortedKeys(byKind)) do
            local id, wins, games = byKind[kind], 0, 0
            for index, other in ipairs(legendaries) do
                for round = 1, (FULL and 4 or 2) do
                    local level = 60 + ((index * 41 + round * 13) % 300)
                    local mine, theirs = { id, "rake", "headbutt", "block" }, { other, "rake", "headbutt", "block" }   -- learned filler, as a real boss
                    local a, b = mine, theirs
                    if round % 2 == 0 then a, b = theirs, mine end
                    local state, counts = DuelBot.Simulate({ fighter(level), fighter(level) }, { fighter(level), fighter(level) },
                        ("boss#%s#%s#%d"):format(id, other, round), { a = { a, a }, b = { b, b } })
                    local mineSide = round % 2 == 0 and "b" or "a"
                    games = games + 1
                    if state.winner == mineSide then wins = wins + 1 elseif state.winner == "draw" then wins = wins + 0.5 end
                    damaging, faints = damaging + counts.damaging, faints + counts.faints
                end
            end
            local share = wins / games
            if FULL then print(("boss move %-8s (%s): %.0f%% of %d against the legendaries"):format(kind, id, share * 100, games)) end
            harness.truthy(share >= 0.25 and share <= 0.75, ("boss move kind %s wins %.0f%%"):format(kind, share * 100))
        end
        harness.truthy(damaging / faints >= 3, ("boss moves: %.2f damaging turns per faint"):format(damaging / faints))
    end,
}
