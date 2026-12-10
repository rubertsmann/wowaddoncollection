-- The duel level (Arena.DuelLevel) and the rarity factors of the combat stats: what every fight context shows, and
-- the hits a basic attack needs between creatures of the same level whatever their rarity.
local NOW = 1794873600
local ME = "Me-R"

local function fresh(harness)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = ME
    addon.AzeCaught.throws, addon.AzeCaught.rolled, addon.AzeCaught.thrown, addon.AzeCaught.lastThrowAt = {}, {}, {}, nil
    addon.AzeCaught.again, addon.AzeCaught.forceNextCatch = {}, false
    addon.AzeCaught.State().firstCatchDone = true
    return addon
end

-- An untrained fighter at arena level 1 of a creature with this base, rarity and spread (type weights 1/1/1):
-- the stats Arena.Fighter gives it (vitality from attack and defense).
local function fighter(addon, level, rarity, attackSpread, defenseSpread)
    local AzeCaught = addon.AzeCaught
    local base = (AzeCaught.COMBAT_BASE + AzeCaught.COMBAT_PER_LEVEL * level) * AzeCaught.COMBAT_RARITY[rarity]
    local atk = math.floor(base * attackSpread + 0.5)
    local def = math.floor(base * defenseSpread + 0.5)
    return { npc = 1, n = "X", cls = rarity, disp = 1, ty = 0, al = 1, atk = atk, def = def, spd = atk,
        vit = math.floor((atk + def) / 2 + 0.5) }
end

-- Basic attacks (power 40, the highest roll) `attacker` needs to knock out `defender`.
local function hitsToKill(addon, attacker, defender)
    local Duel = addon.Duel
    local a, b = Duel.Duelist(attacker), Duel.Duelist(defender)
    local damage = addon.DuelMoves.DamageAmount(a, b, 40, 1)
    return math.ceil(b.mhp / damage)
end

return {
    ["duel level: rarity factors are a slight bonus, elite below rare"] = function(harness)
        local addon = harness.addon()
        local rarity = addon.AzeCaught.COMBAT_RARITY
        harness.equal(rarity.normal, 1); harness.equal(rarity.elite, 1.05); harness.equal(rarity.rare, 1.1)
        harness.equal(rarity.rareelite, 1.2); harness.equal(rarity.worldboss, 1.3)
        -- the same NPC id (same spread) as a world boss and as a normal creature: at most x1.3 apart
        local AzeCaught = addon.AzeCaught
        local boss = AzeCaught.CombatStats(4949, { lvl = 60, cls = "worldboss" })
        local normal = AzeCaught.CombatStats(4949, { lvl = 60, cls = "normal" })
        for _, key in ipairs({ "attack", "defense", "speed" }) do
            harness.truthy(boss[key] / normal[key] <= 1.31, key .. " world boss over normal at most x1.3")
        end
    end,

    ["duel level: the level of an untrained normal creature with the same attack and defense; garbage gives 1"] = function(harness)
        local addon = harness.addon()
        local DuelLevel = addon.Arena.DuelLevel
        for _, level in ipairs({ 1, 10, 20, 60, 100 }) do
            local base = 10 + 2 * level
            harness.equal(DuelLevel({ atk = base, def = base }), level, "untrained normal level " .. level)
        end
        harness.equal(DuelLevel({ atk = 686, def = 505 }), 293, "a 1.5.0 snapshot without tl")
        harness.equal(DuelLevel({ atk = 70, def = 50 }), 25, "the average of attack and defense")
        harness.equal(DuelLevel(nil), 1); harness.equal(DuelLevel("x"), 1); harness.equal(DuelLevel({}), 1)
        harness.equal(DuelLevel({ atk = "big", def = 0 / 0 }), 1, "strings and NaN count as 1")
        harness.equal(DuelLevel({ atk = 0, def = -50 }), 1)
        harness.equal(DuelLevel({ atk = "40", def = "40" }), 15, "numeric strings are read")
        harness.equal(DuelLevel({ atk = math.huge, def = math.huge }), (addon.Arena.MAXIMUM_STAT - 10) / 2, "huge stats clamp")
    end,

    ["duel level: the expected numbers of the rarity change"] = function(harness)
        local addon = harness.addon()
        local DuelLevel = addon.Arena.DuelLevel
        local function rescale(value, old, new) return math.floor(value / old * new + 0.5) end
        -- Jaina (world boss x3 -> x1.3) and Isillien (elite x1.5 -> x1.05), stats from a 1.5.0 SavedVariables file
        harness.equal(DuelLevel({ atk = rescale(686, 3, 1.3), def = rescale(505, 3, 1.3) }), 124)
        harness.equal(DuelLevel({ atk = 220, def = 227 }), 107); harness.equal(DuelLevel({ atk = rescale(220, 1.5, 1.05), def = rescale(227, 1.5, 1.05) }), 73)
        harness.equal(DuelLevel({ atk = 153, def = 153 }), 72, "a normal level-60 NPC duel creature at arena level 7")
        harness.equal(DuelLevel({ atk = 50, def = 50 }), 20)
    end,

    ["duel level: same level never one-shots, whatever the rarity (basic attack, highest roll, worst spread)"] = function(harness)
        local addon = harness.addon()
        local matchups = { { "worldboss", "normal" }, { "worldboss", "elite" }, { "elite", "normal" }, { "rareelite", "normal" },
            { "normal", "normal" } }
        for _, level in ipairs({ 10, 60, 100 }) do
            for _, pair in ipairs(matchups) do
                -- the strongest attacker (+15% attack) against the weakest defender (-15% defense and vitality)
                local attacker = fighter(addon, level, pair[1], 1.15, 1.15)
                local defender = fighter(addon, level, pair[2], 0.85, 0.85)
                local hits = hitsToKill(addon, attacker, defender)
                harness.truthy(hits >= 2, ("%s vs %s at level %d: %d hit(s)"):format(pair[1], pair[2], level, hits))
                -- the weaker side still gets through: the world boss is not untouchable
                local back = hitsToKill(addon, defender, attacker)
                harness.truthy(back <= 25, ("%s vs %s at level %d: %d hits back"):format(pair[2], pair[1], level, back))
            end
        end
        -- even spread: a world boss needs 3 hits on a normal one, the normal one 6 on the boss
        local boss, normal = fighter(addon, 60, "worldboss", 1, 1), fighter(addon, 60, "normal", 1, 1)
        harness.equal(hitsToKill(addon, boss, normal), 3)
        harness.equal(hitsToKill(addon, normal, boss), 6)
        harness.equal(hitsToKill(addon, normal, fighter(addon, 60, "normal", 1, 1)), 4, "normal mirror")
    end,

    ["duel level: roster rows and the catch view show it; world boss bars stay in range at low levels"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught, Model = addon.AzeCaught, addon.Model
        local guid = "Creature-0-1-2-3-4949-00000001"
        assert(AzeCaught.Throw({ guid = guid, health = 0.1, name = "Wolf", level = 10 }, 10, 10, NOW))
        AzeCaught.forceNextCatch = true
        local result = assert(AzeCaught.OnDeath(guid, ME, 11, NOW, function() return 0.99 end))
        local companion = AzeCaught.Companion(result.uid)
        local rows = Model.BuildRosterRows(AzeCaught.Roster(), AzeCaught.State().collection, AzeCaught.Active())
        harness.equal(rows[1].duelLevel, addon.Arena.DuelLevel(addon.Arena.Fighter(companion)))
        harness.truthy(rows[1].duelLevel >= 1)
        -- the catch view: the duel level of the untrained creature at arena level 1
        local entry = { n = "Thrall", lvl = 30, cls = "worldboss" }
        local view = Model.BuildNpcInfo(4949, entry)
        local combat = AzeCaught.CombatStats(4949, entry)
        harness.equal(view.duelLevel, addon.Arena.DuelLevel({ atk = combat.attack, def = combat.defense }))
        for _, stat in ipairs(view.combat) do harness.equal(stat.over, false, stat.key .. " of a level-30 world boss fits the bar") end
    end,
}
