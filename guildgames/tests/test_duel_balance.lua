-- Companion duel balance with the abilities (DuelBot plays both sides through the engine). A sample runs with the
-- suite and pins the pace; DUEL_BALANCE=full runs every pairing of a rarity and prints the mirror win shares (the
-- numbers to tune the catalog by; the 60% mirror goal is a report, not pinned yet).

local function fighter(level)
    return { npc = 100, n = "Wolf", cls = "normal", disp = 1, ty = 0, al = 1, atk = level, def = level, spd = level, vit = level }
end

-- the common or rare move a boss move is prepared with, beside it in both teams' lists (none: "rake")
local PARTNERS = { boss3886 = "rendingBite", boss4830 = "rendingBite", boss4543 = "rendingBite", boss4278 = "guard", boss4832 = "sporeCloud",
    boss8567 = "venomFang", boss5720 = "venomFang", boss6910 = "toxicCloud", boss10507 = "toxicCloud", boss7795 = "mendingLight",
    boss9041 = "manaShield", boss10430 = "immolate", boss10811 = "immolate" }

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

    ["duel balance: a quarter more speed is worth something, but does not decide the fight"] = function(harness)
        local addon = harness.addon()
        local striking, wins, games = {}, 0, FULL and 2000 or 600
        for _, entry in ipairs(addon.DuelAbilities.LIST) do
            if not entry.boss and (entry.power or 0) > 0 then striking[#striking + 1] = entry.id end
        end
        for index = 1, games do
            local level = 60 + (index * 37) % 120
            local fast, even = fighter(level), fighter(level)
            fast.spd = math.floor(level * 1.25 + 0.5)
            local moves = { striking[1 + (index * 7) % #striking], striking[1 + (index * 7 + 1 + index % 11) % #striking], "attack", "block" }
            local side = index % 2 == 0 and "b" or "a"
            local state = addon.DuelBot.Simulate({ side == "a" and fast or even }, { side == "b" and fast or even }, "spd#" .. index, { a = { moves }, b = { moves } })
            if state.winner == side then wins = wins + 1 elseif state.winner == "draw" then wins = wins + 0.5 end
        end
        local share = wins / games
        if FULL then print(("+25%% speed: %.1f%% of %d fights"):format(share * 100, games)) end
        harness.truthy(share >= 0.55 and share <= 0.72, ("+25%% speed wins %.1f%%"):format(share * 100))
    end,

    ["duel balance: every boss move kind holds its own against the catalog's legendaries, without a runaway"] = function(harness)
        local addon = harness.addon()
        local DuelBot, catalog = addon.DuelBot, addon.DuelAbilities
        local legendaries, byKind = {}, {}
        for _, entry in ipairs(catalog.LIST) do
            if entry.rarity == "legendary" and not entry.boss then legendaries[#legendaries + 1] = entry.id end
            -- every signature move on its own, one move of each shared kind
            local key = entry.kind == "signature" and entry.id or entry.kind
            if entry.boss and not byKind[key] then byKind[key] = entry.id end
        end
        local damaging, faints = 0, 0
        for _, kind in ipairs(addon.Utility.SortedKeys(byKind)) do
            local id, wins, games = byKind[kind], 0, 0
            for index, other in ipairs(legendaries) do
                for round = 1, (FULL and 20 or 4) do
                    local level = 60 + ((index * 41 + round * 13) % 300)
                    local partner = PARTNERS[id] or "rake"
                    local mine, theirs = { id, partner, "headbutt", "block" }, { other, partner, "headbutt", "block" }   -- learned filler, as a real boss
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
            if FULL then print(("boss move %-9s (%s): %.0f%% of %d against the legendaries"):format(kind, id, share * 100, games)) end
            harness.truthy(share >= 0.25 and share <= 0.75, ("boss move %s (%s) wins %.0f%%"):format(kind, catalog.Get(id).name, share * 100))
        end
        harness.truthy(damaging / faints >= 3, ("boss moves: %.2f damaging turns per faint"):format(damaging / faints))
    end,

    ["duel balance: a prepared boss move together with any other legendary is no runaway"] = function(harness)
        local addon = harness.addon()
        local DuelBot, catalog = addon.DuelBot, addon.DuelAbilities
        local empty = addon.Duel.New({ fighter(60) }, { fighter(60) }, "pairs")
        local legendaries, others, prepared = {}, {}, {}
        for _, entry in ipairs(catalog.LIST) do
            if entry.rarity == "legendary" and not entry.boss then legendaries[#legendaries + 1] = entry.id end
            if entry.rarity == "legendary" and (not entry.boss or entry.kind == "signature") then others[#others + 1] = entry.id end
            if entry.boss and addon.DuelEffects.Ready(entry, empty, "a") ~= nil then prepared[#prepared + 1] = entry.id end
        end
        harness.truthy(#prepared >= 20, "prepared boss moves: " .. #prepared)
        for _, id in ipairs(prepared) do
            local wins, games = 0, 0
            for index, second in ipairs(others) do
                for round = 1, (second ~= id) and (FULL and 20 or 2) or 0 do
                    local level = 60 + ((index * 41 + round * 13) % 300)
                    local first = (index + round * 3) % #legendaries
                    local mine = { id, second, "rake", "block" }
                    local theirs = { legendaries[first + 1], legendaries[(first + 4) % #legendaries + 1], "rake", "block" }
                    local a, b = mine, theirs
                    if round % 2 == 0 then a, b = theirs, mine end
                    local state = DuelBot.Simulate({ fighter(level), fighter(level) }, { fighter(level), fighter(level) },
                        ("pair#%s#%s#%d"):format(id, second, round), { a = { a, a }, b = { b, b } })
                    games = games + 1
                    if state.winner == (round % 2 == 0 and "b" or "a") then wins = wins + 1 elseif state.winner == "draw" then wins = wins + 0.5 end
                end
            end
            if FULL then print(("pairs of %-10s %.0f%% of %d"):format(id, wins / games * 100, games)) end
            harness.truthy(wins / games <= 0.75, ("%s with another legendary wins %.0f%%"):format(catalog.Get(id).name, wins / games * 100))
        end
    end,
}
