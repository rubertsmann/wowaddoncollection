-- Survivor life (maximum health, vitality growth, the vitality and undying paths heartwood/colossus and phoenix/eternal, undying,
-- overgrowth, the thorns - bramble root) and elemental afflictions (prompt levels, the two-step menu, the bank, every element
-- on every target type), in standoffs (monsters placed by hand, no spawns) and seeded replays.
local NOW = 1794873600   -- 2026-11-17 00:00 UTC

local function seeded(seed)
    return function() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
end

local function near(harness, value, expected, tolerance, label)
    harness.truthy(math.abs(value - expected) <= tolerance, label .. ": " .. tostring(value) .. " (expected " .. expected .. ")")
end

-- a run with `items`, no spawns, no cards, and the given monsters { x, y, radius, speed, damage, hp } (a bear by default)
local function standoff(Survivor, items, monsters, elements)
    local run = Survivor.NewRun("Me-R", 0, seeded(2))
    run.items, run.choices, run.spawnTimer = items, nil, 1e9
    run.elements = elements or {}
    run.maxHp = Survivor.MaxHealth(run); run.hp = run.maxHp
    for index, spec in ipairs(monsters or {}) do
        run.nextID = index
        run.enemies[index] = { id = index, kind = "bear", x = spec.x, y = spec.y or 0, hp = spec.hp or 1e6, maxHp = spec.hp or 1e6,
            radius = spec.radius or 10, speed = spec.speed or 0, damage = spec.damage or 0, slow = 0, flash = 0 }
    end
    run.shield = Survivor.DefenseStats(run).shield
    return run
end

local function advance(Survivor, run, seconds)
    for _ = 1, math.floor(seconds / Survivor.STEP + 0.5) do Survivor.Advance(run, Survivor.STEP) end
end

local function kinds(Survivor, run)
    local seen = {}
    for _, event in ipairs(Survivor.TakeEvents(run)) do seen[event.kind] = (seen[event.kind] or 0) + 1 end
    return seen
end

local TOUCHING = 24   -- tower radius 14 + bear radius 10

return {
    ["survivor life: maximum health in one place; vitality grows with the tower level and heals what it adds"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, {}, {})
        harness.equal(Survivor.MaxHealth(run), Survivor.BASE_HP)
        run.level, run.hp = 11, 50
        run.choices = { { key = "vitality", level = 1 } }
        assert(Survivor.Choose(run, 1))
        harness.equal(run.maxHp, Survivor.BASE_HP + 25 + 10, "+25 and +1 for each of 10 levels")
        harness.equal(run.hp, 50 + 35, "the gain is healed")
        -- the next tower level adds one more per vitality level
        run.items.vitality, run.xp = 2, run.xpNext
        Survivor.Advance(run, Survivor.STEP)
        harness.equal(run.level, 12)
        harness.equal(run.maxHp, Survivor.BASE_HP + 2 * (25 + 11))
        -- the vitality paths: heartwood has no fixed part but grows 1.5 a tower level, colossus keeps half
        run.paths.vitality = "heartwood"
        harness.equal(Survivor.MaxHealth(run), Survivor.BASE_HP + 2 * 1.5 * 11)
        run.paths.vitality = "colossus"
        harness.equal(Survivor.MaxHealth(run), Survivor.BASE_HP + 2 * (25 + 11) * 0.5)
        run.paths.vitality = nil
        -- a larger maximum set by hand is never shrunk by a card
        run.maxHp, run.hp = 1e9, 1e9
        run.choices = { { key = "vitality", level = 3 } }
        assert(Survivor.Choose(run, 1))
        harness.equal(run.maxHp, 1e9, "never shrinks")
        -- a fallen tower is not healed by a level-up in its last step
        local fallen = standoff(Survivor, { vitality = 3 }, {})
        fallen.hp, fallen.xp = 0, fallen.xpNext
        Survivor.Advance(fallen, Survivor.STEP)
        harness.equal(fallen.finished, "lost"); harness.equal(fallen.hp, 0)
    end,

    ["survivor life: the split paths are data on their ability, never cards; overgrowth opens with undying alone"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        harness.equal(table.concat(Survivor.ITEM_BY_KEY.vitality.paths, ","), "heartwood,colossus")
        harness.equal(table.concat(Survivor.ITEM_BY_KEY.undying.paths, ","), "phoenix,eternal")
        for _, key in ipairs({ "heartwood", "colossus", "phoenix", "eternal" }) do
            harness.equal(Survivor.ITEM_BY_KEY[key], nil, key .. " is no card")
        end
        local run = standoff(Survivor, { vitality = 1, undying = 1 }, {})
        for _ = 1, 300 do
            for _, choice in ipairs(Survivor.Offer(run)) do harness.equal(Survivor.PATH_BY_KEY[choice.key], nil, "offered a path") end
        end
        harness.truthy(Survivor.Unlocked(standoff(Survivor, { undying = 1 }, {}), Survivor.ITEM_BY_KEY.overgrowth))
    end,

    ["survivor life: colossus turns maximum health into damage; overgrowth holds 10% of maximum health a level"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local plain = standoff(Survivor, { bolt = 1, vitality = 4 }, {})
        local giant = standoff(Survivor, { bolt = 1, vitality = 4 }, {})
        giant.paths.vitality = "colossus"; giant.maxHp = Survivor.MaxHealth(giant)
        harness.equal(Survivor.MaxHealth(giant), 150, "half of vitality's 100")
        near(harness, Survivor.WeaponStats(giant, "bolt").damage / Survivor.WeaponStats(plain, "bolt").damage, 1 + 0.11 * 1.5, 1e-9,
            "+11% per 100 health at 150 health")
        near(harness, Survivor.DefenseStats(giant).thorns, 0, 1e-9, "no thorns owned")
        local green = standoff(Survivor, { regen = 5, overgrowth = 2, vitality = 4 }, {})
        harness.equal(Survivor.DefenseStats(green).overgrowth, 0.2 * 200)
        advance(Survivor, green, 20)
        near(harness, green.overgrowth, 40, 1e-6, "regeneration fills it to 20% of 200")
    end,

    ["survivor life: undying rises safe for 2 / 2.5 / 3 s and fills overgrowth; phoenix bursts and pushes; eternal recharges"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local stats = Survivor.DefenseStats
        harness.equal(stats(standoff(Survivor, { undying = 1 }, {})).undyingSafe, 2)
        harness.equal(stats(standoff(Survivor, { undying = 3 }, {})).undyingSafe, 3)
        -- overgrowth full on rising
        local run = standoff(Survivor, { undying = 2, overgrowth = 2 }, { { x = TOUCHING, damage = 1e5 } })
        Survivor.Advance(run, Survivor.STEP)
        harness.equal(run.finished, nil); near(harness, run.hp, 35, 1e-6, "35% health")
        harness.equal(run.overgrowth, 20, "the green shield is full")
        harness.equal(run.invulnerable, 2.5)
        -- phoenix: a burst of 44% maximum health per undying level (40% and the path bonus), monsters pushed out, no safe seconds
        local burning = standoff(Survivor, { undying = 2 }, { { x = TOUCHING, damage = 1e5 }, { x = -60, hp = 50 } })
        burning.paths.undying = "phoenix"
        Survivor.Advance(burning, Survivor.STEP)
        local seen = kinds(Survivor, burning)
        harness.equal(seen.revive, 1)
        harness.equal(burning.invulnerable or 0, 0, "phoenix rises without safe seconds")
        near(harness, 1e6 - burning.enemies[1].hp, 0.88 * Survivor.BASE_HP, 1e-6, "burst of 88% of 100 health")
        local pushed = burning.enemies[1]
        for _ = 1, 60 do Survivor.Motion.Slide(pushed, Survivor.STEP) end   -- the knockback slides out
        near(harness, pushed.x, TOUCHING + Survivor.PHOENIX_PUSH * Survivor.Motion.Response(pushed), 0.1, "pushed back")
        harness.equal(burning.kills, 1, "the small one died in the burst")
        harness.equal(burning.undyingReady, math.huge, "used: no eternal")
        -- eternal: two rises 180 s apart, each with half the health; without it one
        local function rises(items, path)
            local tower = standoff(Survivor, items, { { x = TOUCHING, damage = 1e5 } })
            tower.paths.undying = path
            local count = 0
            for _ = 1, math.floor(200 / Survivor.STEP) do
                if tower.finished then break end
                Survivor.Advance(tower, Survivor.STEP)
                count = count + (kinds(Survivor, tower).revive or 0)
                tower.enemies[1].hp = 1e6
                while tower.choices do assert(Survivor.Choose(tower, 1)) end
                if tower.time > 1 and tower.time < 180 then tower.invulnerable = 1 end   -- keep it alive until the recharge
            end
            return count, tower
        end
        local once = rises({ undying = 1 })
        local twice, tower = rises({ undying = 1 }, "eternal")
        harness.equal(once, 1); harness.equal(twice, 2, "eternal: risen again after 180 s")
        harness.equal(Survivor.DefenseStats(tower).undying, Survivor.UNDYING_HEALTH[1] * 0.5, "with half the health")
        harness.equal(tower.finished, "lost")
        -- eternal taken after the rise starts the recharge then
        local late = standoff(Survivor, { undying = 3 }, {})
        late.undyingReady = math.huge
        late.pathPrompt = { abilities = { "undying" }, ability = "undying" }
        late.choices = { { key = "eternal", level = 3, pick = "path" } }
        assert(Survivor.Choose(late, 1))
        harness.equal(late.undyingReady, 120)
    end,

    ["survivor life: thorns - bramble reaches 10 px a level and roots a monster entering it once"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { thorns = 2 }, { { x = 120, speed = 20 } })
        run.paths = { thorns = "bramble" }
        harness.equal(Survivor.DefenseStats(run).bramble, 20); harness.equal(Survivor.DefenseStats(run).root, 0.6)
        local enemy = run.enemies[1]
        local stoppedAt, guard = nil, 0
        while not enemy.rooted do guard = guard + 1; assert(guard < 1000); Survivor.Advance(run, Survivor.STEP) end
        stoppedAt = enemy.x
        advance(Survivor, run, 0.5)
        harness.equal(enemy.x, stoppedAt, "rooted: it does not move")
        advance(Survivor, run, 2)
        harness.truthy(enemy.x < stoppedAt, "the root wears off")
        near(harness, enemy.x, TOUCHING, 1e-6, "and it reaches the wall (once per monster)")
        harness.equal(enemy.root, 0)
    end,

    ["survivor elements: prompt levels 5, 13, 21; cards first, then the element menu; Back keeps the same elements"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local due = {}
        for level = 1, 30 do if Survivor.PromptKind(level) == "element" then due[#due + 1] = level end end
        harness.equal(table.concat(due, ","), "5,13,21,29")
        local run = standoff(Survivor, { bolt = 1, cleave = 1, thorns = 1 }, {})
        run.level, run.xp = 4, run.xpNext
        Survivor.Advance(run, Survivor.STEP)
        harness.equal(run.level, 5)
        harness.truthy(run.choices and run.choices[1].pick == nil, "the level-up cards come first")
        harness.equal(run.elementDue, 1)
        assert(Survivor.Choose(run, 1))
        harness.truthy(run.elementPrompt, "then the element menu")
        local offer = {}
        for index, choice in ipairs(run.choices) do
            harness.equal(choice.pick, "element"); offer[index] = choice.key
        end
        harness.equal(#offer, Survivor.ELEMENT_OFFER)
        harness.truthy(offer[1] ~= offer[2] and offer[2] ~= offer[3] and offer[1] ~= offer[3], "three different elements")
        local time = run.time
        Survivor.Advance(run, 1)
        harness.equal(run.time, time, "paused while the menu is open")
        harness.equal(Survivor.ElementBack(run), false, "nothing to go back to yet")
        assert(Survivor.Choose(run, 1))
        harness.equal(run.choices[1].pick, "target"); harness.equal(run.choices[1].element, offer[1])
        assert(Survivor.ElementBack(run))
        for index, choice in ipairs(run.choices) do harness.equal(choice.key, offer[index], "the same elements after Back") end
        assert(Survivor.Choose(run, 2))
        local target = run.choices[1].key
        assert(Survivor.Choose(run, 1))
        harness.equal(run.elements[target], offer[2]); harness.equal(run.elementPrompt, nil); harness.equal(run.choices, nil)
        local seen = kinds(Survivor, run)
        harness.equal(seen.element, 1)
        Survivor.Advance(run, 1)
        harness.truthy(run.time > time, "the run goes on")
    end,

    ["survivor elements: targets are owned attacks, thorns, deflect and revenge without one; never a native pair"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { fireball = 1, icelance = 1, lightning = 1, bolt = 1, thorns = 1, deflect = 1, revenge = 1,
            armor = 1, might = 1, barrier = 1 }, {})
        harness.equal(table.concat(Survivor.ElementTargets(run), ","), "bolt,lightning,fireball,icelance,thorns,deflect,revenge")
        harness.equal(table.concat(Survivor.ElementTargets(run, "fire"), ","), "bolt,lightning,icelance,thorns,deflect,revenge")
        harness.equal(table.concat(Survivor.ElementTargets(run, "frost"), ","), "bolt,lightning,fireball,thorns,deflect,revenge")
        harness.equal(table.concat(Survivor.ElementTargets(run, "storm"), ","), "bolt,fireball,icelance,thorns,deflect,revenge")
        run.elements.bolt = "earth"
        harness.equal(Survivor.ElementTargets(run)[1], "lightning", "one element per ability")
        -- with only the fireball free, fire is never offered
        local single = standoff(Survivor, { fireball = 1 }, {})
        for _ = 1, 100 do
            for _, key in ipairs(Survivor.ElementOffer(single)) do harness.truthy(key ~= "fire", "fire offered for the fireball") end
        end
    end,

    ["survivor elements: a prompt with nothing free banks one (at most one), opened when a new ability is taken"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { bolt = 1, armor = 1 }, {}, { bolt = "fire" })
        run.level, run.xp = 12, run.xpNext
        Survivor.Advance(run, Survivor.STEP)
        run.choices = { { key = "armor", level = 2 } }   -- a card that frees no target
        assert(Survivor.Choose(run, 1))
        harness.equal(run.elementPrompt, nil, "nothing free: no menu")
        harness.equal(run.elementBank, 1)
        run.elementDue = 2
        Survivor.Advance(run, Survivor.STEP)
        harness.equal(run.elementBank, 1, "the bank holds one")
        harness.equal(run.elementDue, 0)
        run.choices = { { key = "cleave", level = 1 } }
        assert(Survivor.Choose(run, 1))
        harness.truthy(run.elementPrompt, "a new attack opens the banked menu")
        harness.equal(run.elementBank, 0)
        assert(Survivor.Choose(run, 1)); assert(Survivor.Choose(run, 1))
        harness.truthy(run.elements.cleave, "the cleave took it")
        harness.equal(run.elementPrompt, nil)
    end,

    ["survivor elements: a step past two prompt levels opens two menus after the cards, nothing lost or doubled"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { bolt = 1, cleave = 1, nova = 1 }, {})
        run.level = 4
        run.xp = 0
        for level = 4, 12 do run.xp = run.xp + 3 + 2 * level end   -- levels 5 to 13 in one step
        Survivor.Advance(run, Survivor.STEP)
        harness.equal(run.level, 13)
        harness.equal(run.elementDue, 2)
        local cards, menus = 0, 0
        while run.choices do
            if run.choices[1].pick == "element" then menus = menus + 1 elseif run.choices[1].pick == nil then
                cards = cards + 1
                harness.equal(menus, 0, "every level-up card before the first element menu")
            end
            assert(Survivor.Choose(run, 1))
        end
        harness.equal(cards, 9); harness.equal(menus, 2)
        local count = 0
        for _ in pairs(run.elements) do count = count + 1 end
        harness.equal(count, 2)
    end,

    ["survivor elements: every element on attacks, thorns, deflect and revenge; strike back never pushes"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local STEP = Survivor.STEP
        -- attacks: the cleave hits once (cooldown far away after)
        local function cleave(element, monsters)
            local run = standoff(Survivor, { cleave = 1 }, monsters or { { x = 40 } }, { cleave = element })
            run.cooldowns.cleave = 0
            Survivor.Advance(run, STEP)
            return run
        end
        local damage = Survivor.WeaponStats(standoff(Survivor, { cleave = 1 }, {}), "cleave").damage
        local fire = cleave("fire")
        near(harness, fire.enemies[1].burnDps, 0.3 * damage / 3, 1e-9, "fire: 30% of the hit over 3 s")
        near(harness, fire.enemies[1].burn, 3, Survivor.STEP + 1e-9, "for 3 s")
        local frost = cleave("frost")
        near(harness, frost.enemies[1].chill, 1, Survivor.STEP + 1e-9, "frost: 1 s chill")
        local storm = cleave("storm", { { x = 40 }, { x = 200, y = 0 }, { x = 40, y = 45 } })
        near(harness, 1e6 - storm.enemies[3].hp, 0.4 * damage, 1e-6, "storm: out of the cleave, hit by the arc (45 px)")
        harness.equal(storm.enemies[2].hp, 1e6, "200 px: out of the arc")
        local shadowRun = standoff(Survivor, { cleave = 1 }, { { x = 40, hp = 1 } }, { cleave = "shadow" })
        shadowRun.hp, shadowRun.cooldowns.cleave = 50, 0
        Survivor.Advance(shadowRun, STEP)
        near(harness, shadowRun.hp, 50 + 0.005 * Survivor.BASE_HP, 1e-9, "shadow: a kill heals 0.5% of maximum health")
        local earth = standoff(Survivor, { cleave = 1 }, { { x = 40, hp = 1 }, { x = 40, y = 20 } }, { cleave = "earth" })
        local shaken = earth.enemies[2]   -- the dead one leaves the list
        earth.cooldowns.cleave = 0
        Survivor.Advance(earth, STEP)
        near(harness, 1e6 - shaken.hp, damage + 0.25 * damage, 1e-6, "earth: the kill quakes around the corpse")
        for _ = 1, 60 do Survivor.Motion.Slide(shaken, Survivor.STEP) end   -- the knockback slides out
        near(harness, math.sqrt(shaken.x ^ 2 + shaken.y ^ 2), math.sqrt(40 ^ 2 + 20 ^ 2)
            + (Survivor.CLEAVE_KNOCKBACK + Survivor.QUAKE_PUSH) * Survivor.Motion.Response(shaken),
            0.1, "attacks push in the quake (and the cleave's own knockback)")
        local arcane = standoff(Survivor, { cleave = 1, bolt = 1 }, {}, { cleave = "arcane" })
        near(harness, Survivor.WeaponStats(arcane, "cleave").radius, Survivor.WeaponStats(standoff(Survivor, { cleave = 1 }, {}), "cleave").radius * 1.1,
            1e-9, "arcane: 10% more reach")
        -- thorns (contact ticks)
        local function thorns(element, items, monsters)
            local all = { thorns = 2 }
            for key, level in pairs(items or {}) do all[key] = level end
            local run = standoff(Survivor, all, monsters or { { x = TOUCHING } }, { thorns = element })
            advance(Survivor, run, 1)
            return run
        end
        harness.truthy(thorns("fire").enemies[1].burn > 0, "thorns fire burns")
        harness.truthy(thorns("frost").enemies[1].chill > 0, "thorns frost chills")
        local stormThorns = thorns("storm", nil, { { x = TOUCHING }, { x = TOUCHING + 50 } })
        near(harness, 1e6 - stormThorns.enemies[2].hp, 0.4 * 10, 0.2, "thorns storm: 40% of the thorns arcs on")
        local drained = thorns("shadow", { vitality = 1 })
        drained.hp = 10
        advance(Survivor, drained, 1)
        near(harness, drained.hp, 10 + 0.03 * 10, 0.05, "thorns shadow: 3% of thorns damage")
        harness.equal(Survivor.DefenseStats(standoff(Survivor, { thorns = 1 }, {}, { thorns = "arcane" })).bramble, 10,
            "thorns arcane: 10 px of ring without bramble")
        -- deflect
        local function deflect(element, monsters)
            local run = standoff(Survivor, { deflect = 2 }, monsters or { { x = TOUCHING, damage = 10 } }, { deflect = element })
            advance(Survivor, run, 1)
            return run
        end
        harness.truthy(deflect("fire").enemies[1].burn > 0, "deflect fire burns")
        harness.truthy(deflect("frost").enemies[1].chill > 0, "deflect frost chills")
        harness.equal(Survivor.DefenseStats(standoff(Survivor, { deflect = 1 }, {}, { deflect = "arcane" })).reflect, 3.5)
        -- strike back never pushes: earth on thorns and deflect leaves a standing monster where it is
        for _, element in ipairs({ "earth", "storm", "fire", "frost", "shadow", "arcane" }) do
            local still = deflect(element, { { x = TOUCHING, damage = 10 }, { x = -TOUCHING, damage = 10, hp = 1 } })
            harness.equal(still.enemies[1].x, TOUCHING, element .. " on deflect pushes nothing")
            local thornsStill = thorns(element, nil, { { x = TOUCHING }, { x = -TOUCHING, hp = 1 } })
            harness.equal(thornsStill.enemies[1].x, TOUCHING, element .. " on thorns pushes nothing")
        end
        -- revenge: earth reaches further, arcane needs 24, storm chains outside, fire burns
        local function revenge(element, monsters)
            local run = standoff(Survivor, { revenge = 1 }, monsters, { revenge = element })
            run.revengeCharge = Survivor.DefenseStats(run).revengeThreshold
            run.enemies[1].damage = 1
            Survivor.Advance(run, STEP)
            return run
        end
        harness.equal(Survivor.DefenseStats(standoff(Survivor, { revenge = 1 }, {}, { revenge = "arcane" })).revengeThreshold, 24)
        local quaked = revenge("earth", { { x = TOUCHING }, { x = 80 } })
        near(harness, 1e6 - quaked.enemies[2].hp, 12, 1e-6, "earth: 75 px of shockwave reach the monster at 80 px (wall 70)")
        local chained = revenge("storm", { { x = TOUCHING }, { x = 120 }, { x = -130 }, { x = 140, y = 30 } })
        local hitOutside = 0
        for index = 2, 4 do if chained.enemies[index].hp < 1e6 then hitOutside = hitOutside + 1 end end
        harness.equal(hitOutside, 2, "storm: two monsters outside the shockwave")
        harness.truthy(revenge("fire", { { x = TOUCHING } }).enemies[1].burn > 0, "revenge fire burns")
        harness.truthy(revenge("frost", { { x = TOUCHING } }).enemies[1].chill == 1.5, "revenge frost chills 1.5 s")
        harness.equal(revenge("earth", { { x = TOUCHING } }).enemies[1].x, TOUCHING, "revenge never pushes")
    end,

    ["survivor elements: burn ticks beside the poison; frost never stacks on the nova slow"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { thorns = 1 }, { { x = TOUCHING } }, { thorns = "fire" })
        run.paths = { thorns = "venom" }
        advance(Survivor, run, 1)
        local enemy = run.enemies[1]
        harness.truthy(enemy.burn > 0 and enemy.poison > 0, "both run")
        enemy.x = 200
        local before = enemy.hp
        advance(Survivor, run, 1)
        near(harness, before - enemy.hp, 3.3 + 0.5 * 2.2, 0.3, "poison 3.3/s and burn 1.1/s (half of thorns 2.2/s) tick together")
        -- the frost element alone: 70% speed; with the nova slow only the nova's 45%
        local function moved(chill, slow)
            local walker = standoff(Survivor, {}, { { x = 120, speed = 10 } })
            walker.enemies[1].chill, walker.enemies[1].slow = chill, slow
            advance(Survivor, walker, 1)
            return 120 - walker.enemies[1].x
        end
        near(harness, moved(5, 0), 10 * Survivor.CHILL_FACTOR, 1e-6, "chilled")
        near(harness, moved(5, 5), 10 * Survivor.NOVA_SLOW_FACTOR, 1e-6, "the stronger slow wins")
    end,

    ["survivor elements: every slow at once still lets monsters reach the wall (no endless hold)"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        -- every slow and the bramble root, frost on every ability that takes it; wolves that cannot die walk in
        -- (no cleave: its knockback with the nova and the frost aura held fast monsters before elements existed)
        local items = { nova = 4, icelance = 5, knives = 5, smite = 5, starfall = 5, frostaura = 4, thorns = 5,
            revenge = 5, deflect = 5, reach = 4, haste = 5 }
        local wolves = {}
        for index = 1, 6 do
            local angle = index * math.pi / 3
            wolves[index] = { x = 130 * math.cos(angle), y = 90 * math.sin(angle), radius = 7, speed = 46, hp = 1e12 }
        end
        local run = standoff(Survivor, items, wolves, { nova = "frost", starfall = "frost", knives = "frost", smite = "frost",
            thorns = "frost", deflect = "frost", revenge = "frost" })
        run.paths = { thorns = "bramble" }
        local touched = 0
        for _ = 1, math.floor(30 / Survivor.STEP) do
            run.hp, run.maxHp = 1e9, 1e9
            Survivor.Advance(run, Survivor.STEP)
            while run.choices do assert(Survivor.Choose(run, 1)) end
            touched = 0
            for _, enemy in ipairs(run.enemies) do
                if math.sqrt(enemy.x * enemy.x + enemy.y * enemy.y) <= Survivor.TOWER_RADIUS + enemy.radius + 1e-6 then touched = touched + 1 end
            end
            if touched > 0 then break end
        end
        harness.truthy(touched > 0, "a wolf reached the wall within 30 s")
    end,

    ["survivor elements: the same seed and picks replay the same run with element menus"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local function play()
            local run = Survivor.NewRun("Me-R", 0, seeded(31))
            run.items, run.choices = { bolt = 3, nova = 2, cleave = 2, thorns = 2 }, nil
            local menus = 0
            while not run.finished and run.time < 400 do
                Survivor.Advance(run, 0.25)
                while run.choices do
                    if run.choices[1].pick == "element" then menus = menus + 1 end
                    assert(Survivor.Choose(run, #run.choices))
                end
            end
            return run, menus
        end
        local first, firstMenus = play()
        local second, secondMenus = play()
        harness.truthy(firstMenus >= 1, "an element menu was opened: " .. firstMenus)
        harness.equal(firstMenus, secondMenus)
        harness.equal(first.time, second.time); harness.equal(first.kills, second.kills); harness.equal(first.level, second.level)
        for key, element in pairs(first.elements) do harness.equal(second.elements[key], element, key) end
    end,
}
