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

-- the damage a shadow bolt at level 3 (`path` or plain) deals in `seconds` to monsters of `hp` (nil: they never die) at
-- `spots`, counting each monster's damage up to its health
local function shadowDamage(Survivor, path, spots, hp, seconds)
    local run = standoff(Survivor, { shadow = 3 })
    run.paths.shadow = path; run.xpNext = 1e9
    local placed = {}
    for index, spot in ipairs(spots) do placed[index] = dummy(index, spot[1], spot[2], hp); run.enemies[index] = placed[index] end
    play(Survivor, run, seconds)
    local total = 0
    for _, enemy in ipairs(placed) do total = total + math.min(enemy.maxHp, enemy.maxHp - enemy.hp) end
    return total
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

-- thorns at level 5 (`path` or plain) against a wave of walkers of `hp` closing in for 30 s: damage dealt (each
-- monster's up to its health) and damage the tower took
local function thornsWave(Survivor, path, hp)
    local run = standoff(Survivor, { thorns = 5 })
    run.paths.thorns = path; run.xpNext = 1e9
    run.maxHp, run.hp = 1e6, 1e6
    local placed = {}
    for index = 1, 36 do
        local angle, out = index * 2.4, 40 + 5 * index
        local walker = dummy(index, out * math.cos(angle), out * 0.66 * math.sin(angle), hp)
        walker.speed, walker.damage = 12, 3
        placed[index] = walker; run.enemies[index] = walker
    end
    play(Survivor, run, 30)
    local dealt = 0
    for _, enemy in ipairs(placed) do dealt = dealt + math.min(enemy.maxHp, enemy.maxHp - enemy.hp) end
    return dealt, 1e6 - run.hp
end

-- barrier 5 (`path` or plain) against monsters that come in bouts: `count` attackers of `dps` each touch the tower for
-- `touch` seconds, then step back for `rest` seconds, for 60 s. Damage the tower took and damage dealt back.
local function barrierBouts(Survivor, path, count, dps, touch, rest)
    local run = standoff(Survivor, { barrier = 5 })
    run.xpNext = 1e9
    if path then
        run.pathPrompt = { abilities = { "barrier" } }
        run.choices = { { key = "barrier", level = 5, pick = "pathAbility" } }
        assert(Survivor.Choose(run, 1)); assert(Survivor.Choose(run, path == "bulwark" and 1 or 2))
    end
    run.maxHp, run.hp = 1e6, 1e6
    local attackers = {}
    for index = 1, count do
        attackers[index] = dummy(index, 0, 0); attackers[index].damage = dps; run.enemies[index] = attackers[index]
    end
    local clock = 0
    play(Survivor, run, 60, function()
        clock = clock + 0.05
        local touching = clock % (touch + rest) < touch
        for index, enemy in ipairs(attackers) do
            local angle, out = index * 2.4, touching and Survivor.TOWER_RADIUS + 6 or 200
            enemy.x, enemy.y = out * math.cos(angle), out * math.sin(angle)
        end
    end)
    local dealt = 0
    for _, enemy in ipairs(attackers) do dealt = dealt + enemy.maxHp - enemy.hp end
    return 1e6 - run.hp, dealt
end

-- the damage starfall at level 3 (`path` or plain) plus `extra` items deals in `seconds` to monsters placed at `spots`
local function starfallDamage(Survivor, path, extra, spots, seconds)
    local items = { starfall = 3 }
    for key, level in pairs(extra or {}) do items[key] = level end
    local run = standoff(Survivor, items)
    run.paths.starfall = path; run.xpNext = 1e9
    for index, spot in ipairs(spots) do run.enemies[index] = dummy(index, spot[1], spot[2]) end
    play(Survivor, run, seconds)
    local total = 0
    for _, enemy in ipairs(run.enemies) do total = total + enemy.maxHp - enemy.hp end
    return total
end

-- an attack (`path` or plain) at `level` against a fixed field of standing monsters for `seconds`: the run, the damage
-- dealt (each monster's up to its health), the most units, fields, zones and projectiles seen at once, and a number
-- that sums up the run's end state (damage, places, timers, events) to tell two runs apart
local function attackField(Survivor, key, path, level, seconds)
    local run = standoff(Survivor, { [key] = level, undying = 1 })
    run.paths[key] = path; run.xpNext = 1e9
    run.maxHp, run.hp = 1e6, 1e6
    local placed = {}
    for index = 1, 24 do
        local angle, out = index * 2.4, 34 + 4 * index
        placed[index] = dummy(index, out * math.cos(angle), out * 0.7 * math.sin(angle), index % 2 == 0 and 60 or nil)
        run.enemies[index] = placed[index]
    end
    local most = { units = 0, fields = 0, zones = 0, projectiles = 0 }
    local events = 0
    play(Survivor, run, seconds, function()
        for name in pairs(most) do most[name] = math.max(most[name], #(run[name] or {})) end
        events = events + #Survivor.TakeEvents(run)
    end)
    local dealt, state = 0, events
    for _, enemy in ipairs(placed) do
        dealt = dealt + math.min(enemy.maxHp, enemy.maxHp - enemy.hp)
        -- each timer its own weight: a path that swaps one timer for another of the same length still shows
        state = state + enemy.x + enemy.y + (enemy.slow or 0) + 2 * (enemy.chill or 0) + 3 * (enemy.root or 0)
            + 5 * (enemy.stun or 0) + 7 * (enemy.iced or 0)
    end
    return run, dealt, most, dealt + state
end

return {
    ["survivor paths: every split path adds 10% damage: attacks, thorns, revenge, barrier, phoenix; plain abilities stay"] = function(harness)
        local Survivor = harness.addon().Survivor
        harness.equal(Survivor.PATH_DAMAGE, 1.1)
        -- paths that change no hit share themselves: the hit is the plain one plus the bonus
        for key, path in pairs({ bolt = "ring", cleave = "infinite", nova = "iced", axe = "dog", arcane = "beam", lightning = "tesla",
            fireball = "napalm", shadow = "imps" }) do
            local run = standoff(Survivor, { [key] = 3, might = 1 })
            local plain = Survivor.WeaponStats(run, key).damage
            run.paths[key] = path
            near(harness, Survivor.WeaponStats(run, key).damage, 1.1 * plain, key .. " - " .. path)
            run.paths = { vitality = "heartwood" }
            harness.equal(Survivor.WeaponStats(run, key).damage, plain, "another ability's path changes nothing")
        end
        for _, path in ipairs({ "wrath", "retaliate" }) do
            local run = standoff(Survivor, { revenge = 2 })
            local plain = Survivor.DefenseStats(run).revenge
            run.paths.revenge = path
            near(harness, Survivor.DefenseStats(run).revenge, 1.1 * plain, path)
        end
    end,

    ["survivor paths: bolt ring: picking it puts every bolt in the ring at once, spaced; spent ones return twice as fast"] = function(harness)
        local Survivor = harness.addon().Survivor
        for level = 1, Survivor.ITEM_BY_KEY.bolt.maximum do
            local run = standoff(Survivor, { bolt = level, volley = 1 })
            run.xpNext = 1e9
            local plain = Survivor.WeaponStats(run, "bolt")
            run.pathPrompt = { abilities = { "bolt" }, ability = "bolt" }
            run.choices = { { key = "volcano", level = level, pick = "path" }, { key = "ring", level = level, pick = "path" } }
            assert(Survivor.Choose(run, 2))
            local stats = Survivor.WeaponStats(run, "bolt")
            harness.equal(#run.units, plain.count, "level " .. level .. ": all bolts before a step ran")
            near(harness, stats.cooldown, plain.cooldown * 0.5, "level " .. level)
            for index, unit in ipairs(run.units) do
                local other = run.units[index % #run.units + 1]
                near(harness, math.sqrt(unit.x ^ 2 + unit.y ^ 2), Survivor.RING_RADIUS, "on the ring")
                if plain.count > 1 then
                    near(harness, math.sqrt((unit.x - other.x) ^ 2 + (unit.y - other.y) ^ 2),
                        2 * Survivor.RING_RADIUS * math.sin(math.pi / plain.count), "evenly spaced")
                end
            end
            play(Survivor, run, 2)
            harness.equal(#run.units, plain.count, "never more than the bolt would fire")
            run.units = { run.units[1] }
            run.cooldowns.bolt = stats.cooldown
            play(Survivor, run, stats.cooldown * (plain.count - 1) + 0.2)
            harness.equal(#run.units, plain.count, "one back per halved cooldown")
        end
    end,

    ["survivor paths: every attack path, every level: it plays, hits, changes the attack, keeps its spawns in bounds"] = function(harness)
        local Survivor = harness.addon().Survivor
        for _, item in ipairs(Survivor.ITEMS) do
            if item.kind == "active" and item.paths then
                local _, _, _, plain = attackField(Survivor, item.key, nil, 3, 8)
                for _, path in ipairs(item.paths) do
                    for level = 1, item.maximum do
                        local label = item.key .. " - " .. path .. " " .. level
                        local _, dealt, most, state = attackField(Survivor, item.key, path, level, 8)
                        harness.truthy(dealt > 0, label .. " hits nothing")
                        if level == 3 then harness.truthy(math.abs(state - plain) > 1e-6, label .. " leaves the run exactly as plain") end
                        harness.truthy(most.fields <= Survivor.MAXIMUM_FIELDS, label .. ": fields " .. most.fields)
                        harness.truthy(most.units <= 40, label .. ": units " .. most.units)
                        harness.truthy(most.zones <= 40, label .. ": zones " .. most.zones)
                        harness.truthy(most.projectiles <= 200, label .. ": projectiles " .. most.projectiles)
                    end
                end
            end
        end
    end,

    ["survivor paths: every attack path: undying clears its units, fields, zones and statuses"] = function(harness)
        local Survivor = harness.addon().Survivor
        for _, item in ipairs(Survivor.ITEMS) do
            for _, path in ipairs(item.kind == "active" and item.paths or {}) do
                local run = attackField(Survivor, item.key, path, item.maximum, 6)
                run.hp = 0
                Survivor.Advance(run, Survivor.STEP)
                harness.truthy(run.hp > 0, path .. ": the tower rose again")
                harness.equal(#(run.units or {}), 0, path .. " units")
                harness.equal(#(run.fields or {}), 0, path .. " fields")
                harness.equal(#(run.zones or {}), 0, path .. " zones")
                for _, enemy in ipairs(run.enemies) do
                    for _, key in ipairs(Survivor.STATUS_ORDER) do
                        if Survivor.STATUSES[key].undying then
                            harness.equal(Survivor.Blocks.Status.Left(enemy, key), 0, path .. ": " .. key .. " on a monster")
                        end
                    end
                end
            end
        end
    end,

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
        local run = standoff(Survivor, { armor = 1, vitality = 2, undying = 1 })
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
        harness.equal(table.concat(Survivor.PathAbilities(standoff(Survivor, { might = 3, armor = 2 })), ","), "",
            "abilities without paths are never offered")
    end,

    ["survivor paths: a path menu with no ability left is skipped with an event and never kept"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { armor = 1 })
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
        harness.equal(run.paths.bolt, "volcano", "the first ability in item order, its first path")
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
        harness.equal(stats.cooldown, plain.cooldown); near(harness, stats.damage, plain.damage * Survivor.PATH_DAMAGE)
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
        harness.truthy(result.napalm.line < Survivor.PATH_DAMAGE * result.plain.line, "napalm's smaller explosion gains less than the path bonus on a line")
        harness.truthy(result.flamesnake.line > 1.4 * result.plain.line, "the flame runs down a line")
        harness.truthy(result.flamesnake.pack < 1.1 * Survivor.PATH_DAMAGE * result.plain.pack, "no explosion: no gain on a pack")
    end,

    ["survivor paths: shadow imps: the bolt never passes on, every level; penetration does nothing"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        for level = 1, Survivor.ITEM_BY_KEY.shadow.maximum do
            local run = standoff(Survivor, { shadow = level, pierce = 2 })
            local plain = Survivor.WeaponStats(run, "shadow")
            run.paths.shadow = "imps"; run.xpNext = 1e9
            local stats = Survivor.WeaponStats(run, "shadow")
            harness.equal(stats.pierce, 0, "level " .. level)
            near(harness, stats.damage, plain.damage * Survivor.PATH_DAMAGE); harness.equal(stats.cooldown, plain.cooldown); harness.equal(stats.count, plain.count)
        end
    end,

    ["survivor paths: shadow imps: a bolt kill leaves an imp that runs to the next monster and blows up; its kill makes none"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { shadow = 1 })
        run.paths.shadow = "imps"; run.xpNext = 1e9
        local hit = Survivor.WeaponStats(run, "shadow").damage
        local target, neighbour = dummy(2, 100, 0), dummy(3, 110, 0, 5)
        run.enemies = { dummy(1, 40, 0, 1), target, neighbour }
        local imp, spawned, blasts = nil, 0, 0
        play(Survivor, run, 2, function()
            imp = imp or (run.imps and run.imps[1])
            local seen = kinds(Survivor, run)
            spawned = spawned + (seen.imp or 0)
        end)
        harness.truthy(imp, "the kill left an imp")
        near(harness, imp.damage, hit * Survivor.IMP_SHARE, "60% of the hit")
        near(harness, imp.radius, Survivor.IMP_RADIUS)
        harness.equal(spawned, 1, "the imp's kill made no imp")
        harness.truthy(neighbour.hp <= 0, "the blast killed the monster next to the one it ran to")
        harness.truthy(target.maxHp - target.hp >= hit * Survivor.IMP_SHARE - 1e-9, "the blast hit the one it ran to")
        harness.equal(#run.imps, 0, "the imp is gone after blowing up")
        local wide = standoff(Survivor, { shadow = 1, reach = 2 })
        wide.paths.shadow = "imps"; wide.xpNext = 1e9
        wide.enemies = { dummy(1, 40, 0, 1), dummy(2, 140, 0) }
        play(Survivor, wide, 0.6)
        near(harness, wide.imps[1].radius, Survivor.IMP_RADIUS * 1.3, "reach widens the blast")
    end,

    ["survivor paths: shadow imps: at most 6 alive, they fade without monsters, end on undying"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { shadow = 1, volley = 7 })
        run.paths.shadow = "imps"; run.xpNext = 1e9
        for index = 1, 8 do
            local angle = index * math.pi / 4
            run.enemies[index] = dummy(index, 40 * math.cos(angle), 40 * math.sin(angle), 1)
        end
        local most, faded = 0, nil
        play(Survivor, run, 4, function()
            most = math.max(most, #(run.imps or {}))
            if most > 0 and #run.imps == 0 and not faded then faded = run.time end
        end)
        harness.equal(most, Survivor.IMP_MAXIMUM, "capped")
        harness.truthy(faded and faded <= Survivor.IMP_SECONDS + 1, "faded without a monster to run to")
        local fallen = standoff(Survivor, { undying = 1, shadow = 1 })
        fallen.paths.shadow = "imps"
        fallen.imps = { { id = 1, x = 50, y = 50, damage = 5, radius = 25, life = 3 } }
        fallen.hp = 0
        Survivor.Advance(fallen, Survivor.STEP)
        harness.equal(fallen.finished, nil, "rose again")
        harness.equal(#fallen.imps, 0, "the imps went with it")
    end,

    ["survivor paths: shadow void: slower, one pass-through less, every level"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        for level = 1, Survivor.ITEM_BY_KEY.shadow.maximum do
            local run = standoff(Survivor, { shadow = level })
            local plain = Survivor.WeaponStats(run, "shadow")
            run.paths.shadow = "void"; run.xpNext = 1e9
            local stats = Survivor.WeaponStats(run, "shadow")
            near(harness, stats.cooldown, plain.cooldown * Survivor.VOID_COOLDOWN, "level " .. level)
            harness.equal(stats.pierce, math.max(0, plain.pierce - Survivor.VOID_PIERCE), "level " .. level)
            near(harness, stats.damage, plain.damage * Survivor.PATH_DAMAGE)
        end
    end,

    ["survivor paths: shadow void: the 10th bolt kill opens one hole there; kills while open wait"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { shadow = 1, volley = 1 })
        run.paths.shadow = "void"; run.xpNext = 1e9
        local hit = Survivor.WeaponStats(run, "shadow").damage
        run.voidKills = Survivor.VOID_KILLS - 1
        run.enemies = { dummy(1, 40, 0, 1), dummy(2, -40, 0, 1) }
        local opened
        play(Survivor, run, 1, function()
            for _, event in ipairs(Survivor.TakeEvents(run)) do if event.kind == "field" then opened = opened or event end end
        end)
        harness.truthy(opened, "a hole opened")
        harness.equal(opened.field, "void")
        harness.truthy(math.abs(math.abs(opened.x) - 40) < 10 and math.abs(opened.y) < 1e-9, "where the monster died")
        harness.equal(#run.fields, 1, "one hole at a time")
        harness.equal(run.voidKills, 1, "the other kill counts toward the next")
        near(harness, run.fields[1].damage, hit * Survivor.VOID_SHARE)
        near(harness, run.fields[1].core, Survivor.VOID_CORE)
        near(harness, run.fields[1].radius, Survivor.FORCES.void.radius)
        local wide = standoff(Survivor, { shadow = 1, reach = 2 })
        wide.paths.shadow = "void"; wide.xpNext = 1e9
        wide.voidKills = Survivor.VOID_KILLS - 1
        wide.enemies = { dummy(1, 40, 0, 1) }
        play(Survivor, wide, 0.6)
        near(harness, wide.fields[1].core, Survivor.VOID_CORE * 1.3, "reach widens the core")
        near(harness, wide.fields[1].radius, Survivor.FORCES.void.radius * 1.3, "and the pull")
    end,

    ["survivor paths: kills by a volcano's fireballs, an imp's blast or a hole's core bring no new volcano, imp or hole"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { bolt = 1 })
        run.paths.bolt = "volcano"; run.xpNext = 1e9
        run.cooldowns.bolt = 1e9   -- no bolts: only the volcano kills
        run.volcanoKills = Survivor.VOLCANO_KILLS - 1
        run.units = { { id = 1, kind = "volcano", x = 0, y = 60, angle = 0, radius = 0, damage = 50,
            life = Survivor.VOLCANO_SECONDS, timer = 0, hits = {}, left = 0 } }
        for index = 1, 12 do
            local angle = index * math.pi / 6
            run.enemies[index] = dummy(index, math.cos(angle) * 25, 60 + math.sin(angle) * 25, 1)
        end
        local kills = run.kills
        play(Survivor, run, Survivor.VOLCANO_SECONDS)
        harness.truthy(run.kills > kills, "the volcano killed something")
        harness.equal(run.volcanoKills, Survivor.VOLCANO_KILLS - 1, "none of it counts toward the next volcano")
        harness.equal(#run.units, 0, "and none rose")

        local imps = standoff(Survivor, { shadow = 1 })
        imps.paths.shadow = "imps"; imps.xpNext = 1e9
        imps.cooldowns.shadow = 1e9
        imps.imps = { { id = 1, x = 40, y = 0, damage = 50, radius = Survivor.IMP_RADIUS, life = Survivor.IMP_SECONDS } }
        imps.nextImpID = 1
        imps.enemies = { dummy(1, 60, 0, 1), dummy(2, 62, 6, 1) }
        play(Survivor, imps, 1)
        harness.truthy(imps.kills >= 1, "the blast killed")
        harness.equal(#imps.imps, 0, "no new imp")
        harness.equal(imps.nextImpID, 1, "none was made")
    end,

    ["survivor paths: shadow void: the core hits 4 times in 2 s; only bolt kills count; the hole ends on undying"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { shadow = 1 })
        run.paths.shadow = "void"; run.xpNext = 1e9
        run.cooldowns.shadow = 1e9   -- no bolts: only the hole hurts
        run.voidKills = Survivor.VOID_KILLS - 1
        local field = Survivor.Motion.Open(run, "void", 0, 60)
        field.damage, field.core, field.tickIn = 3, Survivor.VOID_CORE, Survivor.VOID_TICK
        local inside, outside, weak = dummy(1, 0, 60), dummy(2, 100, 60), dummy(3, 5, 60, 4)
        run.enemies = { inside, outside, weak }
        play(Survivor, run, 3)
        near(harness, inside.maxHp - inside.hp, 12, "four ticks")
        harness.equal(outside.hp, outside.maxHp, "outside the pull: untouched")
        harness.truthy(weak.hp <= 0, "the core killed one")
        harness.equal(run.voidKills, Survivor.VOID_KILLS - 1, "a core kill does not count")
        harness.equal(#run.fields, 0, "closed after its seconds, no new hole")
        local fallen = standoff(Survivor, { undying = 1, shadow = 1 })
        fallen.paths.shadow = "void"
        local hole = Survivor.Motion.Open(fallen, "void", 0, 60)
        hole.damage, hole.core, hole.tickIn = 3, Survivor.VOID_CORE, Survivor.VOID_TICK
        fallen.hp = 0
        Survivor.Advance(fallen, Survivor.STEP)
        harness.equal(fallen.finished, nil, "rose again")
        harness.equal(#fallen.fields, 0, "the hole closed")
    end,

    ["survivor paths: shadow sidegrade: imps win on a tight pack, void on a spread swarm, both lose on a line"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local swarm, line, pack = {}, {}, {}
        for index = 1, 40 do
            local angle, out = index * 2.4, 50 + 2 * index
            swarm[index] = { out * math.cos(angle), out * 0.66 * math.sin(angle) }
        end
        for index = 1, 6 do line[index] = { 25 * index, 0 } end
        for index = 1, 30 do pack[index] = { 90 + 8 * (index % 5), 8 * math.floor(index / 5) - 20 } end
        local result = {}
        for _, path in ipairs({ "plain", "imps", "void" }) do
            local taken = path ~= "plain" and path or nil
            result[path] = { swarm = shadowDamage(Survivor, taken, swarm, 20, 20), line = shadowDamage(Survivor, taken, line, nil, 20),
                pack = shadowDamage(Survivor, taken, pack, 60, 20) }
        end
        -- 20 s at shadow bolt level 3 (plain / imps / void): swarm 580 / 420 / 766, line 1092 / 286 / 702, pack 824 / 1418 / 516
        harness.truthy(result.imps.pack > 1.4 * result.plain.pack, "imps chain through a tight pack")
        harness.truthy(result.imps.line < result.plain.line, "imps lose the pass-throughs on a line")
        harness.truthy(result.void.swarm > 1.15 * result.plain.swarm, "the hole gathers a spread swarm")
        harness.truthy(result.void.line < result.plain.line, "void's slower bolt loses on a line")
        harness.truthy(result.void.pack < result.plain.pack, "few kills in a tough pack: few holes")
    end,

    ["survivor paths: thorns venom: thorns 40%, a poison of 3 a level refreshed never added, every level"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        for level = 1, Survivor.ITEM_BY_KEY.thorns.maximum do
            local run = standoff(Survivor, { thorns = level, might = 1 })
            local plain = Survivor.DefenseStats(run)
            harness.equal(plain.venom, 0, "plain thorns never poison")
            run.paths.thorns = "venom"
            local stats = Survivor.DefenseStats(run)
            near(harness, stats.thorns, plain.thorns * Survivor.VENOM_THORNS * Survivor.PATH_DAMAGE, "level " .. level .. ": 40% of the thorns")
            near(harness, stats.venom, Survivor.VENOM_POISON * level * Survivor.PATH_DAMAGE * plain.thorns / (5 * level), "level " .. level .. ": poison x might")
            harness.equal(stats.bramble, 0); harness.equal(stats.root, 0)
        end
        local run = standoff(Survivor, { thorns = 1 })
        run.paths.thorns = "venom"; run.xpNext = 1e9
        local enemy = dummy(1, Survivor.TOWER_RADIUS + 6, 0)
        run.enemies = { enemy }
        play(Survivor, run, 2)
        harness.truthy(math.abs(enemy.poison - Survivor.VENOM_SECONDS) <= 0.05 + 1e-9, "refreshed while thorns keep hitting")
        near(harness, enemy.poisonDps, Survivor.VENOM_POISON * Survivor.PATH_DAMAGE)
        harness.truthy(math.abs((1e6 - enemy.hp) - (2.2 * 2 + 3.3 * 2)) < 0.4, "thorns 2.2/s and poison 3.3/s for 2 s: " .. (1e6 - enemy.hp))
        enemy.x = 200
        local before = enemy.hp
        play(Survivor, run, 4)
        harness.truthy(math.abs((before - enemy.hp) - 3.3 * Survivor.VENOM_SECONDS) < 0.4, "the poison ticks 3 s, then stops")
        harness.equal(enemy.poison, 0)
    end,

    ["survivor paths: thorns venom: a dying monster's poison jumps once to the nearest within 40 px, never again"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { thorns = 1 })
        run.paths.thorns = "venom"; run.xpNext = 1e9
        local dying, near1, near2, far = dummy(1, 100, 0, 0.5), dummy(2, 130, 0), dummy(3, 100, 28), dummy(4, 100, -80)
        dying.poison, dying.poisonDps = 2, 3
        near2.poison, near2.poisonDps = 5, 9   -- a longer poison already there: kept, never added to
        run.enemies = { dying, near1, near2, far }
        local jumps = 0
        play(Survivor, run, 0.5, function() jumps = jumps + (kinds(Survivor, run).poisonjump or 0) end)
        harness.truthy(dying.hp <= 0, "the poison killed it")
        harness.equal(jumps, 1)
        harness.equal(near2.poisonDps, 9, "the nearest (22 px to its rim) kept its longer poison")
        harness.equal(near1.poison, nil, "only one monster takes the jump")
        harness.equal(far.poison, nil, "80 px: too far")
        -- a jumped poison never jumps again
        local chain = standoff(Survivor, { thorns = 1 })
        chain.paths.thorns = "venom"; chain.xpNext = 1e9
        local first, second, third = dummy(1, 100, 0, 0.5), dummy(2, 125, 0, 0.5), dummy(3, 150, 0)
        first.poison, first.poisonDps = 2, 3
        chain.enemies = { first, second, third }
        jumps = 0
        play(Survivor, chain, 1, function() jumps = jumps + (kinds(Survivor, chain).poisonjump or 0) end)
        harness.truthy(first.hp <= 0 and second.hp <= 0, "both died of the poison")
        harness.equal(jumps, 1, "the jumped poison killed the second without jumping on")
        harness.equal(third.poison, nil)
    end,

    ["survivor paths: thorns bramble: thorns 60%, a ring of 10 px and a root of 0.3 s a level, every level"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        for level = 1, Survivor.ITEM_BY_KEY.thorns.maximum do
            local run = standoff(Survivor, { thorns = level })
            local plain = Survivor.DefenseStats(run)
            harness.equal(plain.bramble, 0, "plain thorns need contact"); harness.equal(plain.root, 0)
            run.paths.thorns = "bramble"
            local stats = Survivor.DefenseStats(run)
            near(harness, stats.thorns, plain.thorns * Survivor.BRAMBLE_THORNS * Survivor.PATH_DAMAGE, "level " .. level .. ": 60% of the thorns")
            near(harness, stats.bramble, Survivor.BRAMBLE_STEP * level, "level " .. level .. ": the ring")
            near(harness, stats.root, Survivor.BRAMBLE_ROOT * level, "level " .. level .. ": the root")
            harness.equal(stats.venom, 0)
        end
        local run = standoff(Survivor, { thorns = 2 })
        run.paths.thorns = "bramble"; run.xpNext = 1e9
        local inside, outside = dummy(1, Survivor.TOWER_RADIUS + 6 + 15, 0), dummy(2, -(Survivor.TOWER_RADIUS + 6 + 30), 0)
        run.enemies = { inside, outside }
        play(Survivor, run, 1)
        harness.truthy(math.abs((1e6 - inside.hp) - 6.6) < 0.4, "15 px out: thorns 6.6/s hit")
        harness.equal(outside.hp, 1e6, "30 px out: beyond the 20 px ring")
    end,

    ["survivor paths: thorns sidegrade: venom deals about as much, bramble keeps more off the tower"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local result = {}
        for _, path in ipairs({ "plain", "venom", "bramble" }) do
            result[path] = {}
            for _, hp in ipairs({ 150, 400 }) do
                local dealt, taken = thornsWave(Survivor, path ~= "plain" and path or nil, hp)
                result[path][hp] = { dealt = dealt, taken = taken }
            end
        end
        -- 30 s at thorns 5, 36 walkers (plain / venom / bramble): 150 hp dealt 5400 each, taken 652 / 651 / 508;
        -- 400 hp dealt 14354 / 14354 / 13520, taken 1726 / 1726 / 2131
        for _, hp in ipairs({ 150, 400 }) do
            local plain, venom = result.plain[hp], result.venom[hp]
            harness.truthy(math.abs(venom.dealt / plain.dealt - 1) <= 0.15, hp .. " hp: venom deals within 15% of plain")
            harness.truthy(math.abs(venom.taken / plain.taken - 1) <= 0.15, hp .. " hp: and lets as much through")
            harness.truthy(math.abs(result.bramble[hp].dealt / plain.dealt - 1) <= 0.15, hp .. " hp: bramble deals within 15%")
        end
        harness.truthy(result.bramble[150].taken < 0.85 * result.plain[150].taken, "bramble kills weak walkers before they touch")
        harness.truthy(result.bramble[400].taken > result.plain[400].taken, "but tough ones get through its weaker thorns")
    end,

    ["survivor paths: barrier bulwark: 10 a level, back after 1.5 s at 40/s, every level; the pick fills it"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        for level = 1, Survivor.ITEM_BY_KEY.barrier.maximum do
            local run = standoff(Survivor, { barrier = level })
            local plain = Survivor.DefenseStats(run)
            harness.equal(plain.shield, 15 * level); harness.equal(plain.bulwark, false); harness.equal(plain.shieldReflect, 0)
            run.paths.barrier = "bulwark"
            local stats = Survivor.DefenseStats(run)
            harness.equal(stats.shield, Survivor.BULWARK_SHIELD * level, "level " .. level)
            harness.equal(stats.shieldPause, Survivor.BULWARK_PAUSE); harness.equal(stats.shieldRefill, Survivor.BULWARK_REFILL)
            harness.equal(stats.shieldBreakPause, Survivor.BULWARK_PAUSE); harness.equal(stats.retribution, 0)
            harness.equal(stats.bulwark, true)
        end
        local run = standoff(Survivor, { barrier = 3 })
        run.shield = 0
        run.pathPrompt = { abilities = { "barrier" } }
        run.choices = { { key = "barrier", level = 3, pick = "pathAbility" } }
        assert(Survivor.Choose(run, 1)); assert(Survivor.Choose(run, 1))
        harness.equal(run.paths.barrier, "bulwark")
        harness.equal(run.shield, 30, "taking the path fills the shield")
        harness.equal(run.shieldWhole, true, "and it is ready to block a whole hit")
    end,

    ["survivor paths: barrier bulwark: the hit that breaks a full shield is blocked whole, once per fill"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { barrier = 1 })
        run.paths.barrier = "bulwark"; run.xpNext = 1e9
        run.shield, run.shieldWhole = 10, true
        local hitter = dummy(1, Survivor.TOWER_RADIUS + 6, 0)
        hitter.damage = 600   -- 20 a step: twice the shield
        run.enemies = { hitter }
        local hp = run.hp
        Survivor.Advance(run, Survivor.STEP)
        local seen = kinds(Survivor, run)
        harness.equal(seen.shieldbreak, 1); harness.equal(seen.shieldblock, 1)
        harness.equal(run.hp, hp, "the 10 past the shield never reach the health")
        harness.equal(run.shield, 0); harness.equal(run.shieldWhole, nil)
        Survivor.Advance(run, Survivor.STEP)
        near(harness, run.hp, hp - 20, "the next hit lands")
        -- a part refill: the next break spills over
        hitter.x = 200
        play(Survivor, run, Survivor.BULWARK_PAUSE + 0.15)
        harness.truthy(run.shield > 0 and run.shield < 10, "part refilled: " .. run.shield)
        hp = run.hp
        hitter.x = Survivor.TOWER_RADIUS + 6
        Survivor.Advance(run, Survivor.STEP)
        seen = kinds(Survivor, run)
        harness.equal(seen.shieldblock, nil, "a part refilled shield blocks no whole hit")
        harness.truthy(run.hp < hp, "the rest spills over")
        -- full again: a blue pulse, and the next break is blocked whole again
        hitter.x = 200
        local full = 0
        play(Survivor, run, 3, function() full = full + (kinds(Survivor, run).shieldfull or 0) end)
        harness.equal(full, 1, "one pulse when full"); harness.equal(run.shieldWhole, true); harness.equal(run.shield, 10)
        hp = run.hp
        hitter.x = Survivor.TOWER_RADIUS + 6
        Survivor.Advance(run, Survivor.STEP)
        harness.equal(kinds(Survivor, run).shieldblock, 1); harness.equal(run.hp, hp)
        -- the plain barrier never blocks whole and never pulses
        local plain = standoff(Survivor, { barrier = 1 })
        plain.xpNext = 1e9
        local other = dummy(1, Survivor.TOWER_RADIUS + 6, 0)
        other.damage = 900
        plain.enemies = { other }
        hp = plain.hp
        Survivor.Advance(plain, Survivor.STEP)
        harness.equal(kinds(Survivor, plain).shieldblock, nil)
        near(harness, plain.hp, hp - 15, "30 a step: 15 past the shield")
        other.x = 200
        full = 0
        play(Survivor, plain, 5, function() full = full + (kinds(Survivor, plain).shieldfull or 0) end)
        harness.equal(full, 0); harness.equal(plain.shieldWhole, nil)
    end,

    ["survivor paths: barrier retribution: 25% of the absorbed damage back, a blast of the shield, 4.5 s wait, every level"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        for level = 1, Survivor.ITEM_BY_KEY.barrier.maximum do
            local run = standoff(Survivor, { barrier = level })
            run.paths.barrier = "retribution"
            local stats = Survivor.DefenseStats(run)
            harness.equal(stats.shield, 15 * level, "level " .. level .. ": the plain shield")
            near(harness, stats.retribution, 15 * level * Survivor.PATH_DAMAGE, "level " .. level .. ": the blast is the whole shield plus the path bonus")
            near(harness, stats.shieldReflect, Survivor.RETRIBUTION_REFLECT * Survivor.PATH_DAMAGE)
            harness.equal(stats.shieldPause, Survivor.BARRIER_PAUSE); harness.equal(stats.shieldBreakPause, Survivor.RETRIBUTION_PAUSE)
            harness.equal(stats.bulwark, false)
        end
        -- two attackers (6/s and 3/s) against a shield that holds: 9 absorbed a second, 2.25 sent back by share
        local run = standoff(Survivor, { barrier = 5 })
        run.paths.barrier = "retribution"; run.xpNext = 1e9
        local strong, weak = dummy(1, Survivor.TOWER_RADIUS + 6, 0), dummy(2, -(Survivor.TOWER_RADIUS + 6), 0)
        strong.damage, weak.damage = 6, 3
        run.enemies = { strong, weak }
        local sparks = 0
        play(Survivor, run, 1, function() sparks = sparks + (kinds(Survivor, run).shieldspark or 0) end)
        harness.truthy(math.abs((1e6 - strong.hp) - 1.65) < 0.05, "the strong one takes 25% of its 6: " .. (1e6 - strong.hp))
        harness.truthy(math.abs((1e6 - weak.hp) - 0.825) < 0.05, "the weak one 25% of its 3: " .. (1e6 - weak.hp))
        harness.truthy(sparks >= 8 and sparks <= 10, "a spark per monster every 0.25 s at most: " .. sparks)
        -- deflected damage never reaches the shield, so it is never sent back twice
        local deflecting = standoff(Survivor, { barrier = 5, deflect = 5 })
        deflecting.paths.barrier = "retribution"; deflecting.xpNext = 1e9
        local hitter = dummy(1, Survivor.TOWER_RADIUS + 6, 0)
        hitter.damage = 10
        deflecting.enemies = { hitter }
        play(Survivor, deflecting, 1)
        local deflect = Survivor.DefenseStats(deflecting)
        local expected = 10 * deflect.deflect * deflect.reflect + 10 * (1 - deflect.deflect) * 0.25 * Survivor.PATH_DAMAGE
        harness.truthy(math.abs((1e6 - hitter.hp) - expected) < 1e-6, "deflect plus 25% of the rest: " .. (1e6 - hitter.hp))
        -- the break: a blast of the shield in 55 px, then 4.5 s before the refill even if the hits go on
        local breaking = standoff(Survivor, { barrier = 2 })
        breaking.paths.barrier = "retribution"; breaking.xpNext = 1e9
        breaking.maxHp, breaking.hp = 1e6, 1e6
        local biter, close, far = dummy(1, Survivor.TOWER_RADIUS + 6, 0), dummy(2, 0, 50), dummy(3, 0, -120)
        biter.damage = 60
        breaking.enemies = { biter, close, far }
        local blasts = 0
        play(Survivor, breaking, 1, function()
            for _, event in ipairs(Survivor.TakeEvents(breaking)) do
                if event.kind == "blast" and event.weapon == "retribution" then blasts = blasts + 1 end
            end
        end)
        harness.equal(blasts, 1)
        near(harness, 1e6 - close.hp, 33, "50 px away: the whole shield of 30, plus 10%")
        harness.equal(far.hp, 1e6, "120 px: out of reach")
        play(Survivor, breaking, 2)
        biter.x = 200
        play(Survivor, breaking, 4.4)
        harness.equal(breaking.shield, 0, "4.4 s after the last hit: still waiting")
        play(Survivor, breaking, 0.3)
        harness.truthy(breaking.shield > 0, "refilling after 4.5 s")
        play(Survivor, breaking, 4)
        harness.equal(breaking.shield, 30)
        -- a hit with no break keeps the plain 3 s wait
        breaking.shield = 20
        biter.x = Survivor.TOWER_RADIUS + 6; biter.damage = 3
        Survivor.Advance(breaking, Survivor.STEP)
        biter.x = 200
        play(Survivor, breaking, 3.1)
        harness.truthy(breaking.shield > 20, "no break: 3 s")
    end,

    ["survivor paths: barrier sidegrade: bulwark wins on steady small bouts, loses on a lone burst; retribution hits back"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        -- bouts: attackers, damage per second each, seconds touching, seconds away (60 s at barrier 5)
        local BOUTS = { steady = { 3, 10, 0.5, 2 }, paced = { 2, 30, 1, 3 }, heavy = { 4, 40, 2, 6 }, burst = { 1, 150, 1, 5 },
            swarm = { 6, 10, 1, 1 }, lone = { 1, 150, 1, 15 } }
        local taken, dealt = {}, {}
        for _, path in ipairs({ "plain", "bulwark", "retribution" }) do
            taken[path], dealt[path] = {}, {}
            for name, bout in pairs(BOUTS) do
                taken[path][name], dealt[path][name] = barrierBouts(Survivor, path ~= "plain" and path or nil, bout[1], bout[2], bout[3], bout[4])
            end
        end
        -- taken (plain / bulwark / retribution): steady 287 / 0 / 287, paced 824 / 150 / 824, heavy 2058 / 2128 / 2268,
        -- burst 1064 / 1000 / 1334, swarm 1427 / 1452 / 1427, lone 300 / 400 / 300; retribution sends back 244 to 2472
        harness.truthy(taken.bulwark.steady < 0.5 * taken.plain.steady, "bulwark: steady small bouts never get through")
        harness.truthy(taken.bulwark.paced < 0.5 * taken.plain.paced, "bulwark: paced bouts")
        harness.truthy(taken.bulwark.lone > taken.plain.lone, "bulwark: a lone burst gets more through the smaller shield")
        for _, name in ipairs({ "heavy", "burst", "swarm" }) do
            harness.truthy(math.abs(taken.bulwark[name] / taken.plain[name] - 1) <= 0.15, "bulwark within 15% on " .. name)
        end
        local plainAll, retributionAll = 0, 0
        for name in pairs(BOUTS) do
            plainAll, retributionAll = plainAll + taken.plain[name], retributionAll + taken.retribution[name]
            harness.truthy(taken.retribution[name] >= taken.plain[name], "retribution never takes less (" .. name .. ")")
            harness.truthy(dealt.retribution[name] > 0, "retribution hits back (" .. name .. ")")
            harness.equal(dealt.plain[name], 0); harness.equal(dealt.bulwark[name], 0)
        end
        harness.truthy(plainAll / retributionAll >= 0.85, "retribution survives at least 0.85x of plain: " .. plainAll / retributionAll)
    end,

    ["survivor paths: starfall prickly: 80% into the target only, a star of 40% per second, every level"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        for level = 1, 5 do
            local plain = Survivor.WeaponStats(standoff(Survivor, { starfall = level }), "starfall")
            local run = standoff(Survivor, { starfall = level })
            run.paths.starfall = "prickly"
            local stats = Survivor.WeaponStats(run, "starfall")
            near(harness, stats.damage, plain.damage * Survivor.PRICKLY_HIT * Survivor.PATH_DAMAGE, "hit at " .. level)
            near(harness, stats.prick, plain.damage * Survivor.PRICKLY_PRICK * Survivor.PATH_DAMAGE, "prick at " .. level)
            harness.equal(stats.radius, nil, "no blast at " .. level)
            harness.equal(stats.count, plain.count, "stars at " .. level)
            harness.equal(stats.mark, nil)
        end
    end,

    ["survivor paths: starfall prickly: the star sticks in its target only, refreshed, never added"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { starfall = 1 })
        run.paths.starfall = "prickly"; run.xpNext = 1e9
        local target = dummy(1, 0, 80)
        local beside = dummy(2, 0, 80 + 2 * 6 + Survivor.PRICKLY_REACH + 10)   -- past the prick reach
        run.enemies = { target, beside }
        run.cooldowns.starfall = 0
        Survivor.Advance(run, Survivor.STEP)
        local hit = Survivor.WeaponStats(run, "starfall").damage
        -- both monsters are struck (3 stars, 2 monsters), each for the hit only
        near(harness, target.maxHp - target.hp, hit, "the target takes 80%")
        near(harness, target.star, Survivor.PRICKLY_SECONDS - Survivor.STEP, "a star stuck in it (ticked once this step)")
        near(harness, target.starDps, 6 * Survivor.PATH_DAMAGE * Survivor.PRICKLY_PRICK)
        -- the next volley refreshes the star, it never adds up
        play(Survivor, run, 2.5)
        run.cooldowns.starfall = 0
        Survivor.Advance(run, Survivor.STEP)
        harness.truthy(target.star <= Survivor.PRICKLY_SECONDS + 1e-9, "refreshed, not added: " .. target.star)
        near(harness, target.starDps, 6 * Survivor.PATH_DAMAGE * Survivor.PRICKLY_PRICK, "the same prick")
    end,

    ["survivor paths: starfall prickly: the star pricks touching monsters, never its carrier, ends with time, death and undying"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { armor = 1 })
        run.xpNext = 1e9
        local carrier, close, far = dummy(1, 0, 80), dummy(2, 0, 80 + 12 + Survivor.PRICKLY_REACH - 1), dummy(3, 0, 80 + 12 + Survivor.PRICKLY_REACH + 2)
        carrier.star, carrier.starDps = 3, 10
        run.enemies = { carrier, close, far }
        local pricks = 0
        play(Survivor, run, 1, function()
            for _, event in ipairs(Survivor.TakeEvents(run)) do if event.kind == "prick" then pricks = pricks + 1 end end
        end)
        harness.truthy(math.abs((close.maxHp - close.hp) - 10) < 0.2, "10 per second to the touching one: " .. close.maxHp - close.hp)
        harness.equal(carrier.hp, carrier.maxHp, "never the carrier")
        harness.equal(far.hp, far.maxHp, "out of reach")
        harness.truthy(pricks >= 3 and pricks <= 5, "a spark at most every 0.25 s: " .. pricks)
        play(Survivor, run, 2.5)
        harness.equal(carrier.star, 0, "the star ran out")
        local after = close.hp
        play(Survivor, run, 1)
        harness.equal(close.hp, after, "no pricks without the star")
        -- the carrier dies: the star goes with it and never moves on
        carrier.star, carrier.starDps = 3, 10
        carrier.hp = 0
        play(Survivor, run, 0.5)
        harness.equal(close.star, nil, "the star never moves to another monster")
        harness.equal(close.hp, after)
        -- undying clears the stars
        local fallen = standoff(Survivor, { undying = 1 })
        local stuck = dummy(1, 0, 80); stuck.star, stuck.starDps = 3, 10
        fallen.enemies = { stuck }; fallen.hp = 0
        Survivor.Advance(fallen, Survivor.STEP)
        harness.equal(stuck.star, nil, "the stuck stars fell out on rising")
    end,

    ["survivor paths: starfall prickly: the pricks carry starfall's element on the thorns line"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { armor = 1 })
        run.xpNext = 1e9; run.elements.starfall = "fire"
        local carrier, close = dummy(1, 0, 80), dummy(2, 0, 95)
        carrier.star, carrier.starDps = 3, 10
        run.enemies = { carrier, close }
        Survivor.Advance(run, Survivor.STEP)
        near(harness, close.burnDps, 10 * Survivor.ELEMENT_EFFECTS.fire.thorns, "burns like thorns")
        near(harness, close.burn, Survivor.THORNS_BURN_SECONDS - Survivor.STEP, "ticked once this step")
    end,

    ["survivor paths: starfall highlight: 50% hit, a mark of 8.8% per level times might, every level"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        for level = 1, 5 do
            for might = 0, 2 do
                local plain = Survivor.WeaponStats(standoff(Survivor, { starfall = level, might = might }), "starfall")
                local run = standoff(Survivor, { starfall = level, might = might })
                run.paths.starfall = "highlight"
                local stats = Survivor.WeaponStats(run, "starfall")
                near(harness, stats.damage, plain.damage * Survivor.HIGHLIGHT_HIT * Survivor.PATH_DAMAGE, "hit at " .. level)
                near(harness, stats.mark, Survivor.HIGHLIGHT_MARK * level * (1 + 0.2 * might), "mark at " .. level .. ", might " .. might)
                near(harness, stats.radius, plain.radius, "the blast stays")
                harness.equal(stats.prick, nil)
            end
        end
    end,

    ["survivor paths: starfall highlight: marked monsters take more from everything but starfall, refreshed, never added"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local run = standoff(Survivor, { starfall = 5 })
        run.paths.starfall = "highlight"; run.xpNext = 1e9
        local target = dummy(1, 0, 80)
        run.enemies = { target }
        run.cooldowns.starfall = 0
        Survivor.Advance(run, Survivor.STEP)
        local stats = Survivor.WeaponStats(run, "starfall")
        near(harness, target.maxHp - target.hp, stats.damage, "starfall's own hit is not raised by the fresh mark")
        near(harness, target.mark, Survivor.HIGHLIGHT_SECONDS - Survivor.STEP, "marked")
        near(harness, target.markBonus, 5 * Survivor.HIGHLIGHT_MARK)
        -- a second star on the marked monster: still only the plain hit
        local before = target.hp
        run.cooldowns.starfall = 0
        Survivor.Advance(run, Survivor.STEP)
        near(harness, before - target.hp, stats.damage, "starfall never feeds its own mark")
        harness.truthy(target.mark <= Survivor.HIGHLIGHT_SECONDS, "refreshed, not added")
        near(harness, target.markBonus, 5 * Survivor.HIGHLIGHT_MARK, "the bonus is never added")
        -- another source: a burn deals 40% more while the mark lasts
        local burnt = standoff(Survivor, { armor = 1 })
        local marked, plain = dummy(1, 0, 80), dummy(2, 0, -80)
        marked.mark, marked.markBonus = 4, 0.4
        marked.burn, marked.burnDps, plain.burn, plain.burnDps = 1, 10, 1, 10
        burnt.enemies = { marked, plain }
        play(Survivor, burnt, 1)
        near(harness, (marked.maxHp - marked.hp) / (plain.maxHp - plain.hp), 1.4, "40% more from the burn")
        -- the mark runs out
        play(Survivor, burnt, 3.1)
        harness.equal(marked.mark, 0)
    end,

    ["survivor paths: starfall sidegrade: prickly wins on a tight pack, loses on lone monsters; highlight raises the build"] = function(harness)
        local Survivor = harness.addon({ now = NOW }).Survivor
        local LAYOUTS = {
            lone = { { 0, 80 }, { 0, -90 }, { 100, 0 } },
            pack = { { 0, 80 }, { 13, 85 }, { -13, 85 }, { 0, 95 }, { 10, 100 }, { -10, 100 } },
        }
        local result = {}
        for _, path in ipairs({ "plain", "prickly", "highlight" }) do
            result[path] = {}
            for name, spots in pairs(LAYOUTS) do
                result[path][name] = starfallDamage(Survivor, path ~= "plain" and path or nil, nil, spots, 20)
            end
            result[path].build = starfallDamage(Survivor, path ~= "plain" and path or nil, { bolt = 3, knives = 3, arrows = 3, lightning = 3 }, LAYOUTS.pack, 20)
        end
        print(string.format("starfall 20 s (plain / prickly / highlight): lone %d / %d / %d, pack %d / %d / %d, build %d / %d / %d",
            result.plain.lone, result.prickly.lone, result.highlight.lone, result.plain.pack, result.prickly.pack,
            result.highlight.pack, result.plain.build, result.prickly.build, result.highlight.build))
        harness.truthy(result.prickly.lone < result.plain.lone, "prickly loses on lone monsters")
        harness.truthy(result.prickly.pack > result.plain.pack, "prickly wins on a tight pack")
        harness.truthy(result.highlight.lone < result.plain.lone, "highlight alone hits less")
        harness.truthy(result.highlight.build > result.plain.build * 0.85, "highlight with other attacks keeps up")
    end,
}
