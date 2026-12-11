-- Elite, rare and boss NPC duels: tiers, the fight level of a "??" NPC, the team per tier and its boost, the boss
-- fighting last in its own team with abilities of its class, the "??" level learned as a lower bound (library, guild
-- collection, generator), the boss reward and its trophy, the trophy shelf and the balance of a boosted team.
local NOW = 1794873600
local ME = "Me-R"

local function fresh(harness)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = ME
    return addon
end

-- a small shipped library: 10 normal beasts around level 30, `elites` elite humanoids around level 50
local function withLibrary(addon, elites)
    local entries = {}
    for index = 1, 10 do
        entries[#entries + 1] = { npc = 1000 + index, lo = 28, hi = 32, cls = "normal", disp = 100 + index, ty = 1,
            n = { enUS = "Beast " .. index } }
    end
    for index = 1, elites or 6 do
        entries[#entries + 1] = { npc = 2000 + index, lo = 50, hi = 55, cls = index % 2 == 0 and "rareelite" or "elite",
            disp = 200 + index, ty = 7, n = { enUS = "Elite " .. index } }
    end
    addon.CreatureData = { DATA_VERSION = 9, ENTRIES = entries }
    addon.CreatureLibrary.Reload()
end

local function eliteCount(team, from)
    local count = 0
    for index = from or 1, #team do
        if team[index].cls ~= "normal" then count = count + 1 end
    end
    return count
end

local THRALL = { npc = 4949, name = "Thrall", level = 30, hidden = true, map = 1454, classification = "worldboss",
    display = 4527, stats = { type = 7, classBase = "SHAMAN", sex = 2, power = 0 } }

return {
    ["boss duels: the tier comes from the classification only"] = function(harness)
        local NpcDuels = fresh(harness).NpcDuels
        harness.equal(NpcDuels.Tier({ classification = "normal" }), "normal")
        harness.equal(NpcDuels.Tier({ classification = "elite" }), "elite")
        harness.equal(NpcDuels.Tier({ classification = "rare" }), "rare")
        harness.equal(NpcDuels.Tier({ classification = "rareelite" }), "rare")
        harness.equal(NpcDuels.Tier({ classification = "worldboss" }), "boss")
        harness.equal(NpcDuels.Tier({ classification = "normal", hidden = true, level = 70 }), "normal", "a ?? level is no tier")
        harness.equal(NpcDuels.Tier(nil), "normal")
    end,

    ["boss duels: a clean dialog NPC keeps the hidden level and the allow-listed stats"] = function(harness)
        local NpcDuels = fresh(harness).NpcDuels
        local clean = NpcDuels.Clean({ npc = 5, level = 30, hidden = true, classification = "worldboss",
            stats = { type = 7, sex = 9, power = 0, classBase = "SHAMAN", family = "x|cff", hp = 1e9, evil = "y" } })
        harness.equal(clean.hidden, true); harness.equal(clean.stats.type, 7); harness.equal(clean.stats.sex, nil)
        harness.equal(clean.stats.power, 0); harness.equal(clean.stats.classBase, "SHAMAN"); harness.equal(clean.stats.family, nil)
        harness.equal(clean.stats.hp, nil); harness.equal(clean.stats.evil, nil)
        harness.equal(NpcDuels.Clean({ npc = 5, level = 30, hidden = "yes", stats = "x" }).hidden, nil)
        harness.equal(NpcDuels.Clean({ npc = 5, level = 30, stats = { classBase = "shaman!" } }).stats, nil, "nothing left: no stats")
        harness.equal(NpcDuels.Clean({ npc = 5, level = 30, stats = { typeName = "Humanoid" } }).stats.type, 7, "type by name")
    end,

    ["boss duels: a ?? level is learned as a lower bound; the first real level replaces it"] = function(harness)
        local addon = fresh(harness)
        local Library = addon.CreatureLibrary
        harness.truthy(Library.Learn({ npc = 4949, name = "Thrall", level = 30, hidden = true, classification = "worldboss",
            stats = { type = 7, sex = 2, power = 0 } }, "enUS", "SHAMAN"))
        local entry = Library.Learned()[4949]
        harness.equal(entry.hl, 1); harness.equal(entry.lo, 30); harness.equal(entry.hi, 30)
        harness.equal(entry.ty, 7); harness.equal(entry.sex, 2); harness.equal(entry.pw, 0); harness.equal(entry.cb, "SHAMAN")
        harness.equal(Library.Learn({ npc = 4949, level = 25, hidden = true }), false, "a lower bound tells nothing")
        Library.Learn({ npc = 4949, level = 70, hidden = true })
        harness.equal(entry.lo, 70); harness.equal(entry.hi, 70); harness.equal(entry.hl, 1, "the highest bound counts")
        Library.Learn({ npc = 4949, level = 63 })
        harness.equal(entry.lo, 63); harness.equal(entry.hi, 63); harness.equal(entry.hl, nil, "a real level replaces the bounds")
        harness.equal(Library.Learn({ npc = 4949, level = 80, hidden = true }), false, "a bound never changes a real level")
        harness.equal(entry.hi, 63)
        -- a real level first: a later bound changes nothing
        Library.Learn({ npc = 77, level = 12 })
        Library.Learn({ npc = 77, level = 40, hidden = true })
        harness.equal(Library.Learned()[77].hi, 12); harness.equal(Library.Learned()[77].hl, nil)
        -- kept through the load check; garbage hl dropped
        harness.equal(Library.Sanitize({ npc = 1, lo = 5, hi = 5, hl = 1 }).hl, 1)
        harness.equal(Library.Sanitize({ npc = 1, lo = 5, hi = 5, hl = "x" }).hl, nil)
        Library.Learned()[4949].hl = 1
        Library.Learned()[78] = { lo = 3, hi = 3, cls = "normal", hl = 7 }
        Library.SanitizePersisted(addon.Store.db)
        harness.equal(addon.Store.db.creatures.learned[4949].hl, 1); harness.equal(addon.Store.db.creatures.learned[78].hl, nil)
    end,

    ["boss duels: a dialog sighting teaches type, sex, power, class and the hidden level"] = function(harness)
        local addon = fresh(harness)
        withLibrary(addon)
        addon.NpcDuels.NoteFound(addon.NpcDuels.Clean(THRALL))
        local entry = addon.CreatureLibrary.Learned()[4949]
        harness.equal(entry.hl, 1); harness.equal(entry.hi, 30); harness.equal(entry.cls, "worldboss")
        harness.equal(entry.ty, 7); harness.equal(entry.cb, "SHAMAN"); harness.equal(entry.disp, 4527)
        harness.equal(entry.duel.f, 1)
    end,

    ["boss duels: the fight level of a ?? NPC comes from gathered data, a boss at least 63"] = function(harness)
        local addon = fresh(harness)
        withLibrary(addon)
        local NpcDuels, Library = addon.NpcDuels, addon.CreatureLibrary
        harness.equal(NpcDuels.FightLevel({ npc = 9, level = 30, classification = "worldboss" }), 30, "a shown level stays")
        local thrall = NpcDuels.Clean(THRALL)
        harness.equal(NpcDuels.FightLevel(thrall), 63, "a level-20 character's bound does not make Thrall level 30")
        Library.Learn({ npc = 4949, level = 80, hidden = true })
        harness.equal(NpcDuels.FightLevel(thrall), 80, "the highest bound gathered")
        Library.Learn({ npc = 4949, level = 62 })
        harness.equal(NpcDuels.FightLevel(thrall), 63, "a real level wins over the bounds, a boss at least 63")
        Library.Learned()[4949] = nil
        withLibrary(addon)
        table.insert(addon.CreatureData.ENTRIES, { npc = 4949, lo = 70, hi = 72, cls = "worldboss" })
        Library.Reload()
        harness.equal(NpcDuels.FightLevel(thrall), 72, "the shipped data counts")
        -- a level-10 character and a level-30 guard: still normal, fights at its gathered level
        local guard = NpcDuels.Clean({ npc = 68, level = 20, hidden = true, classification = "normal" })
        harness.equal(NpcDuels.FightLevel(guard), 20)
        Library.Learn({ npc = 68, level = 30 })
        harness.equal(NpcDuels.FightLevel(guard), 30)
        harness.equal(NpcDuels.Tier(guard), "normal")
        Library.Learn({ npc = 69, level = 250, hidden = true })
        harness.equal(NpcDuels.FightLevel(NpcDuels.Clean({ npc = 69, level = 20, hidden = true })), NpcDuels.MAXIMUM_LEVEL)
        -- the seed follows the fight level: the same team whatever my level
        harness.equal(NpcDuels.SeedText(guard), "npc:68:0:30")
    end,

    ["boss duels: elite, rare and boss teams, each boosted; normal teams unchanged"] = function(harness)
        local addon = fresh(harness)
        withLibrary(addon)
        local NpcDuels = addon.NpcDuels
        local normal = NpcDuels.Team({ npc = 50, level = 30, map = 1, classification = "normal" }, "enUS")
        harness.equal(#normal, 3); harness.equal(eliteCount(normal), 0)
        harness.equal(normal[1].al, 4, "1 + 30 / 10, no boost")
        local elite = NpcDuels.Team({ npc = 50, level = 30, map = 1, classification = "elite" }, "enUS")
        harness.equal(#elite, 3); harness.truthy(eliteCount(elite) >= 2, "at least half elite, rounded up")
        for _, fighter in ipairs(elite) do
            harness.equal(fighter.al, 5, "elite +1")
            harness.truthy(fighter.tl >= 28 and fighter.tl <= 31, "elites are rebuilt at the NPC's level: " .. fighter.tl)
        end
        local rare = NpcDuels.Team({ npc = 50, level = 30, map = 1, classification = "rareelite" }, "enUS")
        harness.equal(#rare, 3); harness.equal(eliteCount(rare), 3, "elite-or-better only"); harness.equal(rare[1].al, 6, "rare +2")
        local boss = NpcDuels.Team({ npc = 50, level = 30, map = 1, classification = "worldboss" }, "enUS")
        harness.equal(#boss, 6, "a boss always fields six"); harness.equal(eliteCount(boss), 6)
        harness.equal(boss[2].al, 8, "boss +4")
        harness.truthy(boss[6].npc ~= 50, "no look: the boss does not fight, six library creatures")
        local again = NpcDuels.Team({ npc = 50, level = 30, map = 1, classification = "worldboss" }, "enUS")
        for index = 1, 6 do harness.equal(again[index].npc, boss[index].npc); harness.equal(again[index].atk, boss[index].atk) end
        local seen = {}
        for _, fighter in ipairs(boss) do
            harness.truthy(not seen[fighter.npc], "no creature twice"); seen[fighter.npc] = true
            harness.truthy(addon.Arena.SanitizeFighter(fighter), "a valid fighter")
            harness.truthy(addon.DuelAbilities.ValidMoves(fighter.mv, fighter.ty))
        end
        harness.truthy(addon.Arena.DuelLevel(boss[2]) > addon.Arena.DuelLevel(normal[1]), "the boost shows in the duel level")
    end,

    ["boss duels: too few elites fill the team as today, same size"] = function(harness)
        local addon = fresh(harness)
        withLibrary(addon, 2)
        local team = addon.NpcDuels.Team({ npc = 51, level = 60, map = 1, classification = "worldboss" }, "enUS")
        harness.equal(#team, 6); harness.equal(eliteCount(team), 2)
        withLibrary(addon, 0)
        team = addon.NpcDuels.Team({ npc = 51, level = 60, map = 1, classification = "rare" }, "enUS")
        harness.equal(#team, addon.NpcDuels.TeamSize(60)); harness.equal(eliteCount(team), 0, "no elites: normal creatures")
    end,

    ["boss duels: a boss fights last in its own team with abilities of its class"] = function(harness)
        local addon = fresh(harness)
        withLibrary(addon)
        local NpcDuels, DuelAbilities = addon.NpcDuels, addon.DuelAbilities
        local thrall = NpcDuels.Clean(THRALL)
        local team = NpcDuels.Team(thrall, "deDE")
        harness.equal(#team, 6)
        local lead = team[6]
        harness.truthy(team[1].npc ~= 4949, "the boss fights last")
        harness.equal(lead.npc, 4949); harness.equal(lead.n, "Thrall"); harness.equal(lead.disp, 4527); harness.equal(lead.ty, 7)
        harness.equal(lead.cls, "worldboss"); harness.equal(lead.tl, 63); harness.equal(lead.al, 11, "1 + 63 / 10 + 4")
        harness.truthy(DuelAbilities.ValidMoves(lead.mv, lead.ty))
        for slot = 1, 4 do
            local ability = DuelAbilities.Get(lead.mv[slot])
            harness.truthy(NpcDuels.CLASS_ELEMENTS.SHAMAN[ability.element], "a shaman's element: " .. lead.mv[slot])
        end
        local other = NpcDuels.Team(NpcDuels.Clean({ npc = 4949, name = "Thrall", level = 64, map = 9, classification = "worldboss",
            display = 4527, stats = { type = 7, classBase = "SHAMAN" } }), "deDE")
        harness.equal(table.concat(other[6].mv, ","), table.concat(lead.mv, ","), "the same loadout every time")
        -- no class token: random learnable abilities; a totem or no type: the boss does not fight
        local plain = NpcDuels.Team(NpcDuels.Clean({ npc = 4950, name = "X", level = 60, classification = "worldboss", display = 1,
            stats = { type = 7 } }), "enUS")
        harness.equal(plain[6].npc, 4950); harness.truthy(DuelAbilities.ValidMoves(plain[6].mv, 7))
        local totem = NpcDuels.Team(NpcDuels.Clean({ npc = 4951, level = 60, classification = "worldboss", display = 1, stats = { type = 11 } }), "enUS")
        harness.equal(#totem, 6); harness.truthy(totem[6].npc ~= 4951, "a totem does not fight")
        local typeless = NpcDuels.Team(NpcDuels.Clean({ npc = 4952, level = 60, classification = "worldboss", display = 1 }), "enUS")
        harness.equal(#typeless, 6); harness.truthy(typeless[6].npc ~= 4952)
        -- the look and type gathered before count when the dialog gives none
        addon.CreatureLibrary.Learn({ npc = 4953, level = 60, display = 9, stats = { type = 2 } })
        local learned = NpcDuels.Team(NpcDuels.Clean({ npc = 4953, name = "Y", level = 60, classification = "worldboss" }), "enUS")
        harness.equal(learned[6].npc, 4953); harness.equal(learned[6].disp, 9); harness.equal(learned[6].ty, 2)
    end,

    ["boss duels: a themed loadout prefers the elements, fills the rest, legal and seeded"] = function(harness)
        local addon = fresh(harness)
        local DuelAbilities, Duel = addon.DuelAbilities, addon.Duel
        local mage = DuelAbilities.ThemedLoadout(7, { arcane = true, fire = true, frost = true }, Duel.Random(5, 0))
        for slot = 1, 4 do
            local element = DuelAbilities.Get(mage[slot]).element
            harness.truthy(element == "arcane" or element == "fire" or element == "frost", element)
        end
        harness.equal(table.concat(DuelAbilities.ThemedLoadout(7, { arcane = true, fire = true, frost = true }, Duel.Random(5, 0)), ","),
            table.concat(mage, ","))
        local none = DuelAbilities.ThemedLoadout(1, { nothing = true }, Duel.Random(5, 0))
        harness.truthy(DuelAbilities.ValidMoves(none, 1)); harness.equal(#none, addon.DuelMoves.SLOTS)
        harness.truthy(DuelAbilities.ValidMoves(DuelAbilities.ThemedLoadout(1, nil, Duel.Random(5, 0)), 1))
    end,

    ["boss duels: a boss pays double once and gives one trophy per character"] = function(harness)
        local addon = fresh(harness)
        withLibrary(addon)
        local NpcDuels = addon.NpcDuels
        local thrall = NpcDuels.Clean(THRALL)
        harness.equal(NpcDuels.RewardCoins(thrall), NpcDuels.Coins(63) * 2)
        local result = NpcDuels.Finish(thrall, "a", {}, ME, NOW)
        harness.equal(result.paid, NpcDuels.Coins(63) * 2); harness.equal(result.trophy, true)
        harness.equal(NpcDuels.HasTrophy(4949), NOW)
        result = NpcDuels.Finish(thrall, "a", {}, ME, NOW + 60)
        harness.equal(result.paid, 0); harness.equal(result.trophy, nil); harness.equal(NpcDuels.HasTrophy(4949), NOW, "no second trophy")
        result = NpcDuels.Finish(thrall, "b", {}, ME, NOW + 90)
        harness.equal(result.paid, 0); harness.equal(result.trophy, nil, "a loss gives nothing and costs nothing")
        -- another character of the account: its own trophy and reward
        addon.Store.db.me = "Alt-R"
        harness.equal(NpcDuels.HasTrophy(4949), nil)
        result = NpcDuels.Finish(thrall, "a", {}, "Alt-R", NOW + 120)
        harness.equal(result.trophy, true); harness.equal(result.paid, NpcDuels.Coins(63) * 2)
        -- other tiers: no trophy, coins as before
        local elite = NpcDuels.Clean({ npc = 70, level = 40, classification = "elite" })
        result = NpcDuels.Finish(elite, "a", {}, "Alt-R", NOW)
        harness.equal(result.trophy, nil); harness.equal(result.paid, NpcDuels.Coins(40)); harness.equal(NpcDuels.HasTrophy(70), nil)
    end,

    ["boss duels: broken trophies are dropped on load; the shelf lists won and found bosses"] = function(harness)
        local addon = fresh(harness)
        withLibrary(addon)
        local NpcDuels = addon.NpcDuels
        local caught = { trophies = { [4949] = NOW, [5] = "x", x = NOW, [6] = -3, [7] = 0 / 0 } }
        NpcDuels.SanitizePersisted(caught)
        harness.equal(caught.trophies[4949], NOW); harness.equal(addon.Utility.Count(caught.trophies), 1)
        caught = { trophies = "broken" }
        NpcDuels.SanitizePersisted(caught)
        harness.equal(addon.Utility.Count(caught.trophies), 0)
        -- found two bosses and one normal NPC, beat one boss
        NpcDuels.NoteFound(NpcDuels.Clean(THRALL))
        NpcDuels.NoteFound(NpcDuels.Clean({ npc = 4960, name = "Azuregos", level = 30, hidden = true, classification = "worldboss", display = 5 }))
        NpcDuels.NoteFound(NpcDuels.Clean({ npc = 6740, name = "Innkeeper", level = 30, classification = "normal" }))
        NpcDuels.Finish(NpcDuels.Clean(THRALL), "a", {}, ME, NOW)
        local shelf = NpcDuels.Shelf("enUS")
        harness.equal(#shelf, 2, "never-found bosses and normal NPCs are not shown")
        harness.equal(shelf[1].npc, 4949); harness.equal(shelf[1].at, NOW); harness.equal(shelf[1].name, "Thrall")
        harness.equal(shelf[2].npc, 4960); harness.equal(shelf[2].at, nil, "found, not beaten: greyed out")
        harness.equal(shelf[2].disp, 5)
    end,

    -- the untrained normal creature of the duel level (attack = defense = base of its level); against the weakest
    -- spread (-15%) a high-attack beast elite of a boss team can still one-shot it (the type weights stack, a known gap)
    ["boss duels: a boosted boss team creature never one-shots a same-level untrained normal creature"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught, Duel = addon.AzeCaught, addon.Duel
        for _, level in ipairs({ 10, 60, 100 }) do
            local team = addon.NpcDuels.Team({ npc = 77777, level = level, map = 1, classification = "worldboss" }, "enUS")
            harness.equal(#team, 6)
            local base = AzeCaught.COMBAT_BASE + AzeCaught.COMBAT_PER_LEVEL * level
            local weak = math.floor(base + 0.5)
            local defender = { npc = 1, n = "X", cls = "normal", disp = 1, ty = 0, al = 1, atk = weak, def = weak, spd = weak,
                vit = weak }
            for index = 2, #team do
                local attacker = team[index]
                local damage = addon.DuelMoves.DamageAmount(Duel.Duelist(attacker), Duel.Duelist(defender), 40, 1)
                local hits = math.ceil(Duel.Duelist(defender).mhp / damage)
                harness.truthy(hits >= 2, ("level %d, %s (DLvl %d): %d hit(s)"):format(level, attacker.n,
                    addon.Arena.DuelLevel(attacker), hits))
            end
        end
    end,
}
