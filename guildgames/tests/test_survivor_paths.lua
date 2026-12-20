-- Survivor split paths: the prompt schedule (element and path menus take turns), the two-step path menu (ability, then
-- its paths), Back, the skip when no ability has a path left, and the path's effect on the run.
local NOW = 1794873600   -- 2026-11-17 00:00 UTC

local function seeded(seed)
    return function() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
end

-- a run with `items`, no spawns and no cards
local function standoff(Survivor, items)
    local run = Survivor.NewRun("Me-R", 0, seeded(2))
    run.items, run.choices, run.spawnTimer = items, nil, 1e9
    run.maxHp = Survivor.MaxHealth(run); run.hp = run.maxHp
    run.shield = Survivor.DefenseStats(run).shield
    return run
end

local function kinds(Survivor, run)
    local seen = {}
    for _, event in ipairs(Survivor.TakeEvents(run)) do seen[event.kind] = (seen[event.kind] or 0) + 1 end
    return seen
end

-- levels the run up once and takes the level-up card (a card that frees no element target)
local function levelUp(Survivor, run)
    run.xp = run.xpNext
    Survivor.Advance(run, Survivor.STEP)
    run.choices = { { key = "armor", level = (run.items.armor or 0) + 1 } }
    assert(Survivor.Choose(run, 1))
end

local function near(harness, actual, expected, message)
    harness.truthy(math.abs(actual - expected) < 1e-9, (message or "near") .. ": " .. tostring(actual) .. " vs " .. tostring(expected))
end

-- a monster that stands still and does not die (`hp` given: it may)
local function dummy(id, x, y, hp)
    return { id = id, kind = "bear", x = x, y = y, hp = hp or 1e6, maxHp = hp or 1e6, radius = 6, speed = 0, damage = 0,
        slow = 0, flash = 0 }
end

-- advances `seconds` in small calls (Advance skips more than 0.25 s at once); `each` runs after every call
local function play(Survivor, run, seconds, each)
    for _ = 1, math.floor(seconds / 0.05 + 0.5) do
        Survivor.Advance(run, 0.05)
        if each then each() end
    end
end

-- the damage a fireball (`path` or plain) deals in `seconds` to monsters placed at `spots`
local function fireballDamage(Survivor, path, spots, seconds)
    local run = standoff(Survivor, { fireball = 3 })
    run.paths.fireball = path
    for index, spot in ipairs(spots) do run.enemies[index] = dummy(index, spot[1], spot[2]) end
    play(Survivor, run, seconds)
    local total = 0
    for _, enemy in ipairs(run.enemies) do total = total + enemy.maxHp - enemy.hp end
    return total
end

return {
    ["survivor paths: element menus at 5, 13, 21, 29 and path menus at 9, 17, 25 take turns"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local element, path = {}, {}
        for level = 1, 30 do
            local kind = Survivor.PromptKind(level)
            if kind == "element" then element[#element + 1] = level elseif kind == "path" then path[#path + 1] = level
            else harness.equal(kind, nil, "level " .. level) end
        end
        harness.equal(table.concat(element, ","), "5,13,21,29")
        harness.equal(table.concat(path, ","), "9,17,25")
    end,

    ["survivor paths: cards first, then the ability, then its paths; Back returns to the same abilities; the run pauses"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { bolt = 1, vitality = 2, undying = 1 })
        run.level = 8
        levelUp(Survivor, run)
        harness.equal(run.level, 9)
        harness.truthy(run.pathPrompt, "the path menu opens after the card")
        harness.equal(#run.choices, 2)
        harness.equal(run.choices[1].key, "vitality"); harness.equal(run.choices[1].pick, "pathAbility")
        harness.equal(run.choices[1].level, 2)
        harness.equal(run.choices[2].key, "undying")
        local time = run.time
        Survivor.Advance(run, 1)
        harness.equal(run.time, time, "paused while the menu is open")
        harness.equal(Survivor.PathBack(run), false, "nothing to go back to yet")
        assert(Survivor.Choose(run, 2))
        harness.equal(run.choices[1].key, "phoenix"); harness.equal(run.choices[2].key, "eternal")
        harness.equal(run.choices[1].pick, "path")
        assert(Survivor.PathBack(run))
        harness.equal(run.choices[1].key, "vitality"); harness.equal(run.choices[2].key, "undying")
        assert(Survivor.Choose(run, 1)); assert(Survivor.Choose(run, 2))
        harness.equal(run.paths.vitality, "colossus")
        harness.equal(run.pathPrompt, nil); harness.equal(run.choices, nil)
        harness.equal(kinds(Survivor, run).path, 1)
        harness.equal(Survivor.PathLevel(run, "colossus"), 2, "a path has the level of its ability")
        harness.equal(Survivor.PathLevel(run, "heartwood"), 0)
        Survivor.Advance(run, 1)
        harness.truthy(run.time > time, "the run goes on")
    end,

    ["survivor paths: one path per ability; a later menu offers only the others; a maxed ability can still take one"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { vitality = Survivor.ITEM_BY_KEY.vitality.maximum, undying = 1 })
        run.paths.vitality = "heartwood"
        harness.equal(table.concat(Survivor.PathAbilities(run), ","), "undying")
        run.paths.vitality = nil
        harness.equal(table.concat(Survivor.PathAbilities(run), ","), "vitality,undying", "maxed, in item order")
        harness.equal(table.concat(Survivor.PathAbilities(standoff(Survivor, { bolt = 3, armor = 2 })), ","), "",
            "abilities without paths are never offered")
    end,

    ["survivor paths: a path menu with no ability left is skipped with an event and never kept"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { bolt = 1 })
        run.level = 8
        levelUp(Survivor, run)
        harness.equal(run.level, 9)
        harness.equal(run.pathPrompt, nil, "no menu")
        harness.equal(run.choices, nil)
        harness.equal(run.pathDue, 0, "not kept for later")
        harness.equal(kinds(Survivor, run).pathSkip, 1)
        -- a later vitality card does not bring the skipped menu back
        run.choices = { { key = "vitality", level = 1 } }
        assert(Survivor.Choose(run, 1))
        harness.equal(run.pathPrompt, nil)
    end,

    ["survivor paths: a step past an element and a path level opens both after the cards, never at once"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { bolt = 1, cleave = 1, vitality = 1 })
        run.level, run.xp = 4, 0
        for level = 4, 8 do run.xp = run.xp + 3 + 2 * level end   -- levels 5 to 9 in one step
        Survivor.Advance(run, Survivor.STEP)
        harness.equal(run.level, 9)
        harness.equal(run.elementDue, 1); harness.equal(run.pathDue, 1)
        local order = {}
        local guard = 0
        while run.choices do
            guard = guard + 1; assert(guard < 50)
            harness.truthy(not (run.elementPrompt and run.pathPrompt), "two menus open at once")
            local pick = run.choices[1].pick or "card"
            if order[#order] ~= pick then order[#order + 1] = pick end
            assert(Survivor.Choose(run, 1))
        end
        harness.equal(table.concat(order, ","), "card,element,target,pathAbility,path")
        harness.equal(run.paths.vitality, "heartwood")
    end,

    ["survivor paths: a bad index is refused; a path pick lowers the maximum health and keeps the health under it"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { vitality = 4 })
        run.pathPrompt = { abilities = { "vitality" } }
        run.choices = { { key = "vitality", level = 4, pick = "pathAbility" } }
        harness.equal(Survivor.Choose(run, 2), false)
        harness.equal(Survivor.Choose(run, 0), false)
        assert(Survivor.Choose(run, 1))
        harness.equal(Survivor.Choose(run, 3), false)
        harness.equal(run.maxHp, 200)
        assert(Survivor.Choose(run, 2))
        harness.equal(run.maxHp, 150, "colossus keeps half of vitality's health")
        harness.equal(run.hp, 150)
    end,

    ["survivor paths: fireball napalm: a smaller explosion leaves burning ground; ticks every 0.5 s; it goes out"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { fireball = 3 })
        local plain = Survivor.WeaponStats(run, "fireball")
        run.paths.fireball = "napalm"
        local stats = Survivor.WeaponStats(run, "fireball")
        near(harness, stats.splash, plain.splash * Survivor.NAPALM_SPLASH, "the explosion is smaller")
        harness.equal(stats.cooldown, plain.cooldown); harness.equal(stats.damage, plain.damage)
        run.enemies[1] = dummy(1, 60, 0)
        local patch
        play(Survivor, run, 1, function() patch = patch or run.zones[1] end)
        harness.truthy(patch, "a hit leaves a patch")
        harness.equal(patch.kind, "napalm")
        near(harness, patch.radius, stats.splash, "as big as the explosion")
        near(harness, patch.damage, stats.damage * Survivor.NAPALM_SHARE)
        -- ground alone: a monster inside is hurt once at once, then every GROUND_TICK
        local ground = standoff(Survivor, {})
        ground.zones = { { weapon = "fireball", kind = "napalm", x = 0, y = 50, radius = 20, damage = 3, life = 3, maxLife = 3 } }
        ground.enemies = { dummy(1, 10, 50), dummy(2, 60, 50) }
        play(Survivor, ground, 0.9)
        near(harness, ground.enemies[1].maxHp - ground.enemies[1].hp, 6, "two ticks in 0.9 s")
        harness.equal(ground.enemies[2].hp, ground.enemies[2].maxHp, "outside: untouched")
        play(Survivor, ground, 2.2)
        harness.equal(#ground.zones, 0, "out after NAPALM_SECONDS")
    end,

    ["survivor paths: fireball napalm keeps at most 3 patches; overlapping patches never hurt twice per tick"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { fireball = 5, volley = 3 })
        run.paths.fireball = "napalm"
        for index = 1, 8 do run.enemies[index] = dummy(index, 40 + 10 * index, (index % 2) * 30 - 15) end
        local most = 0
        play(Survivor, run, 8, function() most = math.max(most, #run.zones) end)
        harness.equal(most, Survivor.NAPALM_PATCHES)
        local ground = standoff(Survivor, {})
        ground.zones = {}
        for index = 1, 3 do
            ground.zones[index] = { weapon = "fireball", kind = "napalm", x = 0, y = 50, radius = 20, damage = 3, life = 3, maxLife = 3 }
        end
        ground.enemies = { dummy(1, 0, 50) }
        play(Survivor, ground, 0.4)
        near(harness, ground.enemies[1].maxHp - ground.enemies[1].hp, 3, "one tick, not three")
    end,

    ["survivor paths: fireball flamesnake: no explosion, slower, a wavy flame to the edge that hits each monster once"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        for level = 1, Survivor.ITEM_BY_KEY.fireball.maximum do
            local run = standoff(Survivor, { fireball = level })
            local plain = Survivor.WeaponStats(run, "fireball")
            run.paths.fireball = "flamesnake"
            local stats = Survivor.WeaponStats(run, "fireball")
            near(harness, stats.cooldown, plain.cooldown * Survivor.FLAMESNAKE_COOLDOWN, "level " .. level)
            harness.equal(stats.splash, nil, "no explosion, level " .. level)
            harness.equal(stats.count, plain.count, "level " .. level)
        end
        local run = standoff(Survivor, { fireball = 1 })
        run.paths.fireball = "flamesnake"
        local damage = Survivor.WeaponStats(run, "fireball").damage
        -- on the wave's zero points (every half wave) the flame passes the centre line
        for index = 1, 3 do run.enemies[index] = dummy(index, 30 * index, 0) end
        local swayed, gone = 0, nil
        play(Survivor, run, 1.6, function()
            local flame = run.projectiles[1]
            if flame then swayed = math.max(swayed, math.abs(flame.y)) elseif not gone then gone = run.time end
        end)
        harness.truthy(swayed > Survivor.FLAMESNAKE_SWAY * 0.9 and swayed <= Survivor.FLAMESNAKE_SWAY + 1e-9, "it sways")
        harness.truthy(gone and gone < 1, "gone at the arena edge")
        for _, enemy in ipairs(run.enemies) do
            local taken = enemy.maxHp - enemy.hp
            harness.truthy(taken >= damage * Survivor.FLAMESNAKE_SHARE - 1e-9, "the flame hit " .. enemy.id)
            harness.truthy(taken < damage * 2 * Survivor.FLAMESNAKE_SHARE, "the flame hit only once: " .. enemy.id)
        end
    end,

    ["survivor paths: fireball flamesnake: the trail burns 1 s, at most 40 segments; ground ends on undying"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { fireball = 5, volley = 3 })
        run.paths.fireball = "flamesnake"
        for index = 1, 6 do run.enemies[index] = dummy(index, 60 * math.cos(index), 60 * math.sin(index)) end
        local most, oldest = 0, 0
        play(Survivor, run, 6, function()
            most = math.max(most, #run.zones)
            for _, zone in ipairs(run.zones) do
                harness.equal(zone.kind, "trail")
                oldest = math.max(oldest, zone.maxLife - zone.life)
            end
            for _, projectile in ipairs(run.projectiles) do harness.truthy(projectile.snake, "only flames, nothing spawned") end
        end)
        harness.equal(most, Survivor.FLAMESNAKE_SEGMENTS, "capped")
        harness.truthy(oldest <= Survivor.FLAMESNAKE_SECONDS, "a segment burns at most FLAMESNAKE_SECONDS")
        local fallen = standoff(Survivor, { undying = 1 })
        fallen.zones = { { weapon = "fireball", kind = "napalm", x = 0, y = 50, radius = 20, damage = 3, life = 3, maxLife = 3 } }
        fallen.hp = 0
        Survivor.Advance(fallen, Survivor.STEP)
        harness.equal(fallen.finished, nil, "rose again")
        harness.equal(#fallen.zones, 0, "the ground went out")
    end,

    ["survivor paths: fireball sidegrade: napalm wins on a standing pack, flamesnake on a line, neither everywhere"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local pack, line = {}, {}
        for index = 1, 6 do pack[index] = { 70 + 6 * (index % 3), 6 * math.floor((index - 1) / 3) } end
        for index = 1, 6 do line[index] = { 25 * index, 0 } end
        local result = {}
        for _, path in ipairs({ "plain", "napalm", "flamesnake" }) do
            result[path] = { pack = fireballDamage(Survivor, path ~= "plain" and path or nil, pack, 20),
                line = fireballDamage(Survivor, path ~= "plain" and path or nil, line, 20) }
        end
        -- 20 s at fireball level 3 (plain / napalm / flamesnake): pack 1619 / 2714 / 1632, line 845 / 802 / 1597
        harness.truthy(result.napalm.pack > 1.4 * result.plain.pack, "napalm burns a standing pack")
        harness.truthy(result.napalm.line < result.plain.line, "napalm's smaller explosion loses on a line")
        harness.truthy(result.flamesnake.line > 1.4 * result.plain.line, "the flame runs down a line")
        harness.truthy(result.flamesnake.pack < 1.1 * result.plain.pack, "no explosion: no gain on a pack")
    end,
}
