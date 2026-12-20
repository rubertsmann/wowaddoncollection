-- Survivor (third game): the payout curve, pending stake (a /reload mid-run pays what was reached), simulation rules,
-- item picks, record validation of the survivor section and its own leaderboard.
local NOW = 1794873600   -- 2026-11-17 00:00 UTC
local C = 10000          -- base units per AzeCoin

local function fresh(harness)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = "Me-R"
    addon.Wallet.Ledger().earned = 100000 * C
    return addon
end

-- a seeded random function (same runs every time)
local function seeded(seed)
    return function() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
end

-- a run as it was before the first pick existed: the fire bolt owned, no cards open (for tests that set up abilities)
local function boltRun(Survivor, name, stake, randomFunction)
    local run = Survivor.NewRun(name, stake, randomFunction)
    run.items, run.cooldowns, run.choices = { bolt = 1 }, { bolt = 0.4 }, nil
    return run
end

-- plays a run to its end: `pick` chooses the card index (default the first card)
local function playOut(addon, run, pick)
    local guard = 0
    while not run.finished do
        guard = guard + 1
        assert(guard < 100000, "the run never ended")
        addon.Survivor.Advance(run, 0.1)
        while run.choices do assert(addon.Survivor.Choose(run, pick and pick(run) or 1)) end
    end
    return run
end

return {
    ["survivor: no fixed targets; the payout rises linearly from 105% at 1:00 to 150% at 10:00; a win nets at most the stake"] = function(harness)
        local addon = fresh(harness)
        local Survivor = addon.Survivor
        harness.equal(Survivor.TARGETS, nil); harness.equal(Survivor.ENDLESS, nil); harness.equal(Survivor.Target, nil)
        local expected = { [0] = 0, [59] = 0, [59.99] = 0, [60] = 105, [71] = 105, [71.99] = 105, [72] = 106, [120] = 110,
            [277] = 123, [330] = 127, [540] = 145, [599.9] = 149, [600] = 150, [1500] = 150, [36000] = 150 }
        for time, pct in pairs(expected) do harness.equal(Survivor.PercentAt(time), pct, "at " .. time) end
        local previous = 0
        for time = 0, 900, 0.5 do
            local pct = Survivor.PercentAt(time)
            harness.truthy(pct >= previous, "never falls"); previous = pct
        end
        harness.equal(Survivor.MAXIMUM_SECONDS, 600)
        harness.truthy(Survivor.MAXIMUM_PERCENT <= 200, "the net stays inside maximumWinFactor")
        harness.equal(Survivor.WinNet(100 * C, Survivor.MAXIMUM_PERCENT), 50 * C)
        harness.equal(addon.Games.KINDS.survivor.maximumWinFactor, 1)
        harness.equal(addon.Games.KINDS.survivor.field, "tower")
        harness.equal(addon.Games.ORDER[3], "survivor")
        harness.equal(Survivor.WinNet(1 * C, 105), 1 * C, "a 1 AzeCoin stake still nets 1 AzeCoin")
        harness.equal(Survivor.WinNet(19 * C, 105), 1 * C, "whole AzeCoin, rounded down")
        harness.equal(Survivor.WinNet(1000 * C, 105), 50 * C)
        harness.equal(Survivor.WinNet(1000000000, 140), 400000000)
        for _, item in ipairs(Survivor.ITEMS) do harness.truthy(Survivor.ITEM_BY_KEY[item.key] == item) end
    end,

    ["survivor: a run is booked as pending at the start and settled at the end (the percent reached pays)"] = function(harness)
        local addon = fresh(harness)
        local run = assert(addon.Survivor.Begin("Me-R", 300 * C, NOW, seeded(3)))
        local pending = addon.Store.Character().survivorPending
        harness.equal(pending.c, 300 * C); harness.equal(pending.name, "Me-R")
        harness.equal(addon.Games.Get("Me-R"), nil, "nothing recorded yet")
        run.time = 120
        local net = addon.Survivor.Settle(run, NOW + 100)
        harness.equal(net, 30 * C, "110% of 300 AzeCoin")
        harness.equal(addon.Store.Character().survivorPending, nil)
        local mine = addon.Games.Get("Me-R")
        harness.equal(mine.tower.total.won, net); harness.equal(mine.tower.total.wins, 1)
        harness.equal(mine.tower.recent[1].n, net)
        harness.equal(mine.total.wins + mine.total.losses, 0, "the coin section has no play")
        harness.truthy(addon.Games.Sanitize(mine), "my own record passes peer validation")
        -- a lost (or given up) run costs the stake
        local second = assert(addon.Survivor.Begin("Me-R", 50 * C, NOW + 200, seeded(4)))
        second.time = 59   -- given up before 1:00: the stake is lost
        harness.equal(addon.Survivor.Settle(second, NOW + 210), -50 * C)
        harness.equal(addon.Games.Get("Me-R").tower.total.lost, 50 * C)
    end,

    ["survivor: a run left open by a reload is lost at the next login; garbage pending data is dropped"] = function(harness)
        local addon = fresh(harness)
        assert(addon.Survivor.Begin("Me-R", 700 * C, NOW, seeded(5)))
        -- /reload before 1:00: the run is gone, the pending mark stays in the saved data
        harness.equal(addon.Survivor.ResolvePending(NOW + 60), true)
        harness.equal(addon.Games.Get("Me-R").tower.total.lost, 700 * C)
        harness.equal(addon.Store.Character().survivorPending, nil)
        harness.equal(addon.Survivor.ResolvePending(NOW + 61), false, "only once")
        for _, garbage in ipairs({ "x", { c = -5, name = "Me-R" }, { c = 10, name = "bad name|cff" }, { c = 1.5, name = "Me-R" } }) do
            addon.Store.Character().survivorPending = garbage
            harness.equal(addon.Survivor.ResolvePending(NOW + 70), false)
            harness.equal(addon.Store.Character().survivorPending, nil)
        end
        harness.equal(addon.Games.Get("Me-R").tower.total.losses, 1)
        -- starting a new run settles a stale pending one first
        addon.Store.Character().survivorPending = { name = "Me-R", c = 20 * C, t = NOW }
        assert(addon.Survivor.Begin("Me-R", 30 * C, NOW + 80, seeded(6)))
        harness.equal(addon.Games.Get("Me-R").tower.total.losses, 2)
        harness.equal(addon.Store.Character().survivorPending.c, 30 * C)
    end,

    ["survivor: refused stakes and a readonly db start nothing"] = function(harness)
        local addon = fresh(harness)
        for _, stake in ipairs({ -1, 1.5, addon.Games.MAXIMUM_STAKE + 1, "5", 5 }) do
            harness.equal(select(2, addon.Survivor.Begin("Me-R", stake, NOW, seeded(1))), "stake")
        end
        harness.equal(select(2, addon.Survivor.Begin("bad|name", 10 * C, NOW, seeded(1))), "name")
        addon.Store.db.readonly = true
        harness.equal(select(2, addon.Survivor.Begin("Me-R", 10 * C, NOW, seeded(1))), "readonly")
        harness.equal(addon.Store.Character().survivorPending, nil)
    end,

    ["survivor: the simulation pauses for item picks and ends only at 0 health"] = function(harness)
        local addon = fresh(harness)
        local Survivor = addon.Survivor
        for seed = 1, 12 do
            local run = boltRun(Survivor, "Me-R", 100, seeded(seed))
            local sawChoice = false
            while not run.finished do
                Survivor.Advance(run, 0.1)
                if run.choices then
                    sawChoice = true
                    local time, enemies = run.time, #run.enemies
                    Survivor.Advance(run, 1)
                    harness.equal(run.time, time, "paused while a choice waits"); harness.equal(#run.enemies, enemies)
                    harness.truthy(#run.choices >= 1 and #run.choices <= Survivor.OFFER_SIZE)
                    local seen = {}
                    for _, choice in ipairs(run.choices) do
                        harness.equal(seen[choice.key], nil, "offers are distinct"); seen[choice.key] = true
                        harness.truthy(choice.level <= Survivor.ITEM_BY_KEY[choice.key].maximum)
                    end
                    while run.choices do assert(Survivor.Choose(run, #run.choices)) end
                end
            end
            harness.truthy(sawChoice, "kills give levels")
            harness.equal(run.finished, "lost"); harness.equal(run.hp, 0)
            harness.truthy(run.kills > 0)
            local time = run.time
            Survivor.Advance(run, 5)
            harness.equal(run.time, time, "nothing moves after the end")
        end
    end,

    ["survivor: the same seed and picks replay the same run"] = function(harness)
        local addon = fresh(harness)
        local first = playOut(addon, boltRun(addon.Survivor, "Me-R", 1, seeded(42)))
        local second = playOut(addon, boltRun(addon.Survivor, "Me-R", 1, seeded(42)))
        harness.equal(first.finished, second.finished); harness.equal(first.time, second.time)
        harness.equal(first.kills, second.kills); harness.equal(first.level, second.level)
    end,

    ["survivor: items level up to their maximum; vitality raises and heals health"] = function(harness)
        local addon = fresh(harness)
        local Survivor = addon.Survivor
        local run = boltRun(Survivor, "Me-R", 1, seeded(9))
        run.hp = 40
        run.choices = { { key = "vitality", level = 1 } }
        assert(Survivor.Choose(run, 1))
        harness.equal(run.maxHp, Survivor.BASE_HP + 25); harness.equal(run.hp, 65); harness.equal(run.choices, nil)
        harness.equal(Survivor.Choose(run, 1), false, "no choice open")
        local boltBefore = Survivor.WeaponStats(run, "bolt")
        harness.equal(Survivor.WeaponStats(run, "nova"), nil, "the nova is not owned yet")
        for _, item in ipairs(Survivor.ITEMS) do run.items[item.key] = item.maximum end
        local boltAfter = Survivor.WeaponStats(run, "bolt")
        harness.truthy(boltAfter.damage > boltBefore.damage and boltAfter.cooldown < boltBefore.cooldown and boltAfter.shots > boltBefore.shots)
        run.choices = { { key = "vitality", level = 6 } }
        assert(Survivor.Choose(run, 1))
        harness.equal(run.items.vitality, Survivor.ITEM_BY_KEY.vitality.maximum, "never past the maximum")
    end,

    ["survivor: Sanitize bounds the tower section (a win nets 1c..stake); the board is its own"] = function(harness)
        local addon = fresh(harness)
        local run = assert(addon.Survivor.Begin("Me-R", 100 * C, NOW, seeded(2)))
        run.time = 480   -- 8:00: 140%
        addon.Survivor.Settle(run, NOW + 1)
        addon.Games.Flip("Coin-R", 10 * C, "H", NOW, function() return 0.1 end)
        local good = addon.Utility.DeepCopy(addon.Games.Get("Me-R"))
        harness.truthy(addon.Games.Sanitize(good))
        local tooMuch = addon.Utility.DeepCopy(good)
        tooMuch.tower.recent[1].n = 100 * C + 1
        harness.equal(addon.Games.Sanitize(tooMuch), nil, "a win netting more than the stake")
        local nothing = addon.Utility.DeepCopy(good)
        nothing.tower.recent[1].n = 0
        harness.equal(addon.Games.Sanitize(nothing), nil, "a win netting nothing")
        local records = addon.Games.AllRecords()
        local tower = addon.Games.Section(records["Me-R"], "survivor")
        harness.equal(tower.total.won - tower.total.lost, 40 * C)
        local feed = addon.Model.BuildFlipFeedRows(records, nil, 15, "survivor")
        harness.equal(#feed, 1); harness.equal(feed[1].nameRaw, "Me-R")
        harness.equal(addon.Model.BuildFlipFeedRows(records, nil, 15, "coin")[1].nameRaw, "Coin-R")
        addon.Games.Simulate(5, NOW, seeded(8))
        for _, record in pairs(addon.Games.simulated) do
            harness.truthy(addon.Games.Sanitize(record), "simulated records stay inside the bounds")
        end
    end,

    ["survivor payout: before 1:00 the stake is lost; a fallen tower still pays the percent reached"] = function(harness)
        local Survivor = fresh(harness).Survivor
        local run = boltRun(Survivor, "Me-R", 100 * C, seeded(1))
        run.time = 30; harness.equal(Survivor.Net(run), -100 * C)
        run.time = 125; harness.equal(Survivor.Net(run), 10 * C, "110% at 2:05")
        run.finished = "lost"; harness.equal(Survivor.Net(run), 10 * C, "the tower fell, the percent reached still pays")
        run.time = 1500; harness.equal(Survivor.Net(run), 50 * C, "150% from 10:00 on")
    end,

    ["survivor payout: never ends by time, raises the pending percent per whole percent, a reload pays what was reached"] = function(harness)
        local addon = fresh(harness)
        local Survivor = addon.Survivor
        local run = assert(Survivor.Begin("Me-R", 100 * C, NOW, seeded(11)))
        local milestones = {}
        while run.time < 130 do
            assert(not run.finished, "the tower is kept alive")
            run.hp, run.maxHp = 1e9, 1e9   -- an unkillable tower: only the clock matters
            Survivor.Advance(run, 0.2)
            while run.choices do Survivor.Choose(run, 1) end
            for _, event in ipairs(Survivor.TakeEvents(run)) do
                if event.kind == "milestone" then milestones[#milestones + 1] = event.pct end
            end
        end
        harness.equal(run.finished, nil, "a run does not stop at a time")
        harness.equal(#milestones, 2); harness.equal(milestones[1], 105); harness.equal(milestones[2], 110)
        harness.equal(addon.Store.Character().survivorPending.pct, Survivor.PercentAt(run.time))
        -- between two whole percents the mark keeps the lower one (never rounded up)
        while run.time < 143.9 do
            run.hp, run.maxHp = 1e9, 1e9
            Survivor.Advance(run, Survivor.STEP)
            while run.choices do Survivor.Choose(run, 1) end
        end
        harness.equal(addon.Store.Character().survivorPending.pct, 111, "2:23 pays 111%, not 112%")
        -- past 10:00 the run goes on, the payout stays at the cap, one capped event
        run.time, run.minutesReached, run.enemies = 595, 9, {}
        local capped = 0
        while run.time < 615 do
            run.hp, run.maxHp = 1e9, 1e9
            Survivor.Advance(run, 0.2)
            while run.choices do Survivor.Choose(run, 1) end
            for _, event in ipairs(Survivor.TakeEvents(run)) do
                if event.kind == "capped" then capped = capped + 1; harness.equal(event.pct, 150) end
                harness.truthy(event.kind ~= "milestone", "no milestone past the cap")
            end
        end
        harness.equal(capped, 1); harness.equal(run.finished, nil, "the run goes on after 10:00")
        harness.equal(addon.Store.Character().survivorPending.pct, 150)
        -- /reload now: 150% is paid
        harness.equal(Survivor.ResolvePending(NOW + 200), true)
        harness.equal(addon.Games.Get("Me-R").tower.recent[1].n, 50 * C)
        harness.truthy(addon.Games.Sanitize(addon.Games.Get("Me-R")), "a 150% play passes peer validation (1.13 peers too)")
        addon.Store.Character().survivorPending = { name = "Me-R", c = 100 * C, t = NOW, pct = 130 }
        Survivor.ResolvePending(NOW + 200)
        harness.equal(addon.Games.Get("Me-R").tower.recent[1].n, 30 * C, "an old mark of 130% is still booked")
        addon.Store.Character().survivorPending = { name = "Me-R", c = 100 * C, t = NOW, pct = 151 }
        Survivor.ResolvePending(NOW + 201)
        harness.equal(addon.Games.Get("Me-R").tower.recent[1].n, -100 * C, "a percent over the cap is not trusted")
        -- a mark written by the 2x..64x version: the same minute at today's percent, never 64x
        addon.Store.Character().survivorPending = { name = "Me-R", c = 100 * C, t = NOW, factor = 64 }
        Survivor.ResolvePending(NOW + 202)
        harness.equal(addon.Games.Get("Me-R").tower.recent[1].n, 30 * C, "factor 64 (6:00) pays 130%")
        addon.Store.Character().survivorPending = { name = "Me-R", c = 100 * C, t = NOW, factor = 4 }
        Survivor.ResolvePending(NOW + 203)
        harness.equal(addon.Games.Get("Me-R").tower.recent[1].n, 10 * C, "factor 4 (2:00) pays 110%")
        addon.Store.Character().survivorPending = { name = "Me-R", c = 100 * C, t = NOW, factor = 65 }
        Survivor.ResolvePending(NOW + 204)
        harness.equal(addon.Games.Get("Me-R").tower.recent[1].n, -100 * C, "a factor over the old cap is not trusted")
        -- cash out: settle while the run is open
        local second = assert(Survivor.Begin("Me-R", 10 * C, NOW + 300, seeded(12)))
        second.time = 61
        harness.equal(Survivor.Settle(second, NOW + 400), 1 * C, "105% of 10 AzeCoin nets the minimum 1 AzeCoin")
    end,

    ["survivor weapons: every ranged weapon fires and hurts; chains zap, explosions and strikes blast, the axe comes back"] = function(harness)
        local Survivor = fresh(harness).Survivor
        harness.equal(#Survivor.WEAPON_KEYS, 13)
        for key in pairs(Survivor.RANGED) do harness.truthy(Survivor.ITEM_BY_KEY[key], key .. " is an item") end
        for _, key in ipairs(Survivor.WEAPON_KEYS) do
            local run = boltRun(Survivor, "Me-R", 1, seeded(3))
            run.items = { [key] = 3 }
            run.cooldowns = {}
            -- rings of tough monsters around the tower, outside the melee reach
            -- (two rings, so a piercing shot has a monster behind the first one)
            for index = 1, 16 do
                local angle, distance = index * math.pi / 4, index <= 8 and 60 or 95
                run.nextID = run.nextID + 1
                run.enemies[index] = { id = run.nextID, kind = "bear", x = math.cos(angle) * distance, y = math.sin(angle) * distance,
                    hp = 1e6, maxHp = 1e6, radius = 10, speed = 0, damage = 0, slow = 0, flash = 0 }
            end
            run.spawnTimer = 1e9
            local kinds, caught = {}, false
            for _ = 1, 150 do
                Survivor.Advance(run, Survivor.STEP)
                for _, event in ipairs(Survivor.TakeEvents(run)) do kinds[event.kind] = (kinds[event.kind] or 0) + 1 end
                if key == "axe" and kinds.shot and #run.projectiles == 0 then caught = true end
            end
            local damaged = 0
            for _, enemy in ipairs(run.enemies) do if enemy.hp < 1e6 then damaged = damaged + 1 end end
            harness.truthy(damaged > 0, key .. " hurt nothing")
            if key == "lightning" then harness.truthy(kinds.zap, "chain lightning zaps") end
            if key == "fireball" or key == "smite" or key == "starfall" then harness.truthy(kinds.blast, key .. " blasts") end
            if key == "icelance" or key == "nova" then
                local slowed = false
                for _, enemy in ipairs(run.enemies) do if enemy.slow > 0 then slowed = true end end
                harness.truthy(slowed, key .. " slows")
            end
            if key == "shadow" or key == "axe" or key == "lightning" or key == "starfall" then
                harness.truthy(damaged >= 2, key .. " hits several monsters")
            end
            if key == "axe" then harness.truthy(caught, "the axe returns to the tower") end
        end
    end,

    ["survivor groups: at most five attacks, five upgrades and five passive effects; a full group offers only owned ones"] = function(harness)
        local Survivor = fresh(harness).Survivor
        harness.equal(Survivor.MAXIMUM.active, 5); harness.equal(Survivor.MAXIMUM.upgrade, 5); harness.equal(Survivor.MAXIMUM.passive, 5)
        harness.equal(Survivor.MAXIMUM_WEAPONS, nil)
        local counts = { active = 0, upgrade = 0, passive = 0 }
        for _, item in ipairs(Survivor.ITEMS) do counts[item.kind] = counts[item.kind] + 1 end
        harness.equal(counts.active, 13); harness.equal(counts.upgrade, 15); harness.equal(counts.passive, 11)
        local run = boltRun(Survivor, "Me-R", 1, seeded(5))
        run.items = { bolt = 1, cleave = 1, nova = 1, arcane = 1, shadow = 1, armor = 1, vitality = 1, regen = 1, thorns = 1,
            deflect = 1, might = 1, haste = 1, volley = 1, pierce = 1, reach = 1 }
        for _ = 1, 300 do
            for _, choice in ipairs(Survivor.Offer(run)) do
                harness.truthy(run.items[choice.key], "every group is full, offered a new one: " .. choice.key)
            end
        end
        run.items.shadow = nil
        local seenNew = {}
        for _ = 1, 300 do
            for _, choice in ipairs(Survivor.Offer(run)) do
                if not run.items[choice.key] then
                    seenNew[choice.key] = true
                    harness.equal(Survivor.ITEM_BY_KEY[choice.key].kind, "active", "only the group with room offers new ones")
                end
            end
        end
        harness.truthy(next(seenNew), "with four attacks a new one is offered again")
    end,

    ["survivor groups: every upgrade is gated by what it upgrades, nothing else is"] = function(harness)
        local Survivor = fresh(harness).Survivor
        for _, item in ipairs(Survivor.ITEMS) do
            if item.kind == "upgrade" then
                harness.truthy(item.requires and #item.requires > 0, item.key .. " names what it upgrades")
                for _, key in ipairs(item.requires) do harness.truthy(Survivor.ITEM_BY_KEY[key], item.key .. " requires " .. key) end
            else
                harness.equal(item.requires, nil, item.key .. " is never gated")
            end
        end
        local run = boltRun(Survivor, "Me-R", 1, seeded(7))
        local function offered(times)
            local seen = {}
            for _ = 1, times do for _, choice in ipairs(Survivor.Offer(run)) do seen[choice.key] = true end end
            return seen
        end
        local start = offered(400)
        for _, key in ipairs({ "venom", "bramble", "siphon", "bulwark", "retribution", "overgrowth" }) do
            harness.equal(start[key], nil, key .. " is locked with only the fire bolt")
        end
        for _, key in ipairs({ "might", "haste", "volley", "pierce", "revenge", "laststand", "frostaura", "undying" }) do
            harness.truthy(start[key], key .. " is open from the start")
        end
        harness.equal(start.reach, nil, "reach waits for an area ability")
        run.items.thorns, run.items.barrier = 1, 1
        local opened = offered(400)
        for _, key in ipairs({ "venom", "bramble", "siphon", "bulwark", "retribution" }) do harness.truthy(opened[key], key .. " opens") end
        harness.equal(opened.overgrowth, nil, "overgrowth waits for regen, leech or siphon")
        run.items.siphon = 1
        harness.truthy(offered(400).overgrowth, "siphon opens overgrowth")
        run.items.frostaura = 1
        harness.truthy(offered(400).reach, "frost aura opens reach")
    end,

    ["survivor groups: the heal fallback heals 25 and adds no ability; never an empty or duplicate card"] = function(harness)
        local Survivor = fresh(harness).Survivor
        local run = boltRun(Survivor, "Me-R", 1, seeded(3))
        for _, item in ipairs(Survivor.ITEMS) do run.items[item.key] = item.maximum end
        local offer = Survivor.Offer(run)
        harness.equal(#offer, 1); harness.equal(offer[1].key, "heal")
        run.hp, run.choices = 40, offer
        local before = Survivor.GroupCounts(run)
        assert(Survivor.Choose(run, 1))
        harness.equal(run.hp, 65); harness.equal(run.items.heal, nil)
        local after = Survivor.GroupCounts(run)
        for group, count in pairs(before) do harness.equal(after[group], count) end
        -- one group full, others with a few open: always 1..OFFER_SIZE distinct cards
        for seed = 1, 60 do
            local random = seeded(seed)
            local mixed = boltRun(Survivor, "Me-R", 1, random)
            for _, item in ipairs(Survivor.ITEMS) do
                if random() < 0.5 then mixed.items[item.key] = math.max(1, math.floor(random() * item.maximum) + 1) end
            end
            local cards, seen = Survivor.Offer(mixed), {}
            harness.truthy(#cards >= 1 and #cards <= Survivor.OFFER_SIZE)
            for _, card in ipairs(cards) do
                harness.equal(seen[card.key], nil, "duplicate " .. card.key); seen[card.key] = true
                if card.key ~= "heal" then harness.truthy(card.level <= Survivor.ITEM_BY_KEY[card.key].maximum) end
            end
        end
    end,

    ["survivor upgrades: volley adds a shot to every ranged weapon, penetration pierce, reach widens areas"] = function(harness)
        local Survivor = fresh(harness).Survivor
        local run = boltRun(Survivor, "Me-R", 1, seeded(1))
        run.items = { bolt = 1, fireball = 1, cleave = 1, lightning = 1, smite = 1, starfall = 1 }
        local bolt, fireball, cleave = Survivor.WeaponStats(run, "bolt"), Survivor.WeaponStats(run, "fireball"),
            Survivor.WeaponStats(run, "cleave")
        local lightning, smite, starfall = Survivor.WeaponStats(run, "lightning"), Survivor.WeaponStats(run, "smite"),
            Survivor.WeaponStats(run, "starfall")
        run.items.volley, run.items.pierce, run.items.reach = 2, 3, 4
        harness.equal(Survivor.WeaponStats(run, "bolt").count, bolt.count + 2)
        harness.equal(Survivor.WeaponStats(run, "bolt").pierce, bolt.pierce + 3)
        harness.equal(Survivor.WeaponStats(run, "lightning").count, lightning.count + 2, "volley: one more chain jump")
        harness.equal(Survivor.WeaponStats(run, "smite").count, smite.count + 2, "volley: one more smite")
        harness.equal(Survivor.WeaponStats(run, "starfall").count, starfall.count + 2, "volley: one more star")
        harness.equal(Survivor.WeaponStats(run, "lightning").pierce, nil, "penetration stays with the missiles")
        harness.equal(Survivor.WeaponStats(run, "cleave").count, nil, "volley leaves the cleave alone")
        local volley
        for _, item in ipairs(Survivor.ITEMS) do if item.key == "volley" then volley = item end end
        harness.truthy(Survivor.Unlocked({ items = { smite = 1 } }, volley), "volley is offered with only smite")
        harness.truthy(math.abs(Survivor.WeaponStats(run, "fireball").splash - fireball.splash * 1.6) < 1e-9)
        harness.truthy(math.abs(Survivor.WeaponStats(run, "cleave").radius - cleave.radius * 1.6) < 1e-9)
    end,

    ["survivor upgrades: thorns and deflect hurt attackers, deflect and the barrier spare health, leech heals on kills"] = function(harness)
        local Survivor = fresh(harness).Survivor
        -- one monster pressed against the tower; no weapons, no spawns
        local function standoff(items, seconds)
            local run = boltRun(Survivor, "Me-R", 1, seeded(2))
            run.items, run.spawnTimer = items, 1e9
            run.enemies[1] = { id = 1, kind = "bear", x = 24, y = 0, hp = 1e6, maxHp = 1e6, radius = 10, speed = 0, damage = 10,
                slow = 0, flash = 0 }
            if items.barrier then run.shield = Survivor.DefenseStats(run).shield end
            for _ = 1, math.floor(seconds / Survivor.STEP + 0.5) do Survivor.Advance(run, Survivor.STEP) end
            return run, 1e6 - run.enemies[1].hp
        end
        local plain, plainDamage = standoff({}, 2)
        harness.truthy(math.abs((Survivor.BASE_HP - plain.hp) - 20) < 0.5, "10 per second for 2 s")
        harness.equal(plainDamage, 0)
        local _, thornsDamage = standoff({ thorns = 2 }, 2)
        harness.truthy(math.abs(thornsDamage - 20) < 0.5, "2 levels of thorns: 10 per second")
        local deflected, reflected = standoff({ deflect = 3 }, 2)
        harness.truthy(math.abs((Survivor.BASE_HP - deflected.hp) - 14) < 0.5, "30% turned away")
        harness.truthy(math.abs(reflected - 18) < 0.5, "and sent back three times over")
        local shielded = standoff({ barrier = 1 }, 1)
        harness.truthy(math.abs((Survivor.BASE_HP - shielded.hp) - 0) < 0.5 and shielded.shield < 15, "the barrier takes the first hits")
        shielded.enemies = {}
        for _ = 1, math.floor((Survivor.BARRIER_PAUSE + 1) / Survivor.STEP) do Survivor.Advance(shielded, Survivor.STEP) end
        harness.truthy(math.abs(shielded.shield - 15) < 1e-6, "refilled after the pause")
        local leeching = boltRun(Survivor, "Me-R", 1, seeded(3))
        leeching.items, leeching.hp = { leech = 5 }, 50
        leeching.choices = { { key = "leech", level = 5 } }
        harness.equal(Survivor.DefenseStats(leeching).leech, 3)
    end,

    ["survivor frenzy: steep until 6:00, gentle after; 200 seeded runs with three card strategies all end"] = function(harness)
        local Survivor = fresh(harness).Survivor
        local function near(value, expected, label) harness.truthy(math.abs(value - expected) < 1e-9, label .. ": " .. value) end
        harness.equal(Survivor.FRENZY_GENTLE_FROM, 360, "difficulty is its own constant: the payout cap at 10:00 does not move it")
        near(Survivor.Frenzy(240), 1, "4:00"); near(Survivor.Frenzy(300), 2.5, "5:00 (as before)"); near(Survivor.Frenzy(360), 6.25, "6:00 (as before)")
        near(Survivor.Frenzy(420), 6.25 * 1.05, "7:00"); near(Survivor.Frenzy(600), 6.25 * 1.05 ^ 4, "10:00")
        local strategies = {
            first = function() return 1 end,
            last = function(run) return #run.choices end,
            second = function(run) return math.min(2, #run.choices) end,
        }
        local longest = 0
        for _, pick in pairs(strategies) do
            for seed = 1, 200 do
                local run = boltRun(Survivor, "Me-R", 100, seeded(seed * 7919 + 13))
                while not run.finished and run.time <= 1800 do
                    Survivor.Advance(run, 0.25)
                    while run.choices do assert(Survivor.Choose(run, pick(run))) end
                end
                longest = math.max(longest, run.time)
            end
        end
        harness.truthy(longest <= 1800, "the longest run lasted " .. longest .. " s")
        -- the bots never reach 6:00, so the end of a strong run is pinned by the curve (and by the full-build runs in
        -- test_survivor_cap): at 20:00 monsters have over 1000x their health and over 100x their damage
        local _, healthAt20 = Survivor.Difficulty(1200)
        harness.truthy(healthAt20 > 1000 and (1 + 1200 / 90) * Survivor.Frenzy(1200) > 100, "monsters at 20:00: health x" .. healthAt20)
    end,

    ["survivor early monsters: through tower level 5 most level-1 attacks kill a spider with one hit, then the cap lifts"] = function(harness)
        local Survivor = fresh(harness).Survivor
        local run = Survivor.NewRun("Me-R", 0, seeded(5))
        run.choices = nil
        local spider = Survivor.ENEMY_BY_KEY.spider.hp
        for level = 1, Survivor.EARLY_LEVELS do
            run.level, run.time = level, 60   -- a slow tower: the time curve alone is far above the cap
            harness.equal(Survivor.HealthFactor(run), Survivor.EARLY_HEALTH[level], "level " .. level)
        end
        run.level = 1
        local oneShots, attacks = 0, 0
        for _, item in ipairs(Survivor.ITEMS) do
            if item.kind == "active" then
                run.items = { [item.key] = 1 }
                attacks = attacks + 1
                if Survivor.WeaponStats(run, item.key).damage >= spider * Survivor.HealthFactor(run) then oneShots = oneShots + 1 end
            end
        end
        harness.truthy(oneShots * 2 > attacks, oneShots .. " of " .. attacks .. " level-1 attacks kill a spider at once")
        -- the first bigger rise comes after level 5, and a few levels later the time curve rules again
        run.level, run.time = Survivor.EARLY_LEVELS + 1, 60
        harness.truthy(Survivor.HealthFactor(run) > Survivor.EARLY_HEALTH[Survivor.EARLY_LEVELS] * 3, "the cap lifts at level 6")
        local _, atMinute = Survivor.Difficulty(60)
        run.level = Survivor.EARLY_LEVELS + 2
        harness.equal(Survivor.HealthFactor(run), atMinute, "level 7 at 1:00 meets the time curve")
        -- a young tower early in the run still meets the time curve when it is lower
        run.level, run.time = 1, 0
        harness.equal(Survivor.HealthFactor(run), math.min(1, Survivor.EARLY_HEALTH[1]))
    end,

    ["survivor start: no fire bolt; the first cards open at once and always hold an attack until one is owned"] = function(harness)
        local addon = fresh(harness)
        local Survivor = addon.Survivor
        for seed = 1, 200 do
            local run = Survivor.NewRun("Me-R", 0, seeded(seed))
            harness.equal(next(run.items), nil, "the tower starts empty")
            harness.truthy(run.choices and #run.choices == Survivor.OFFER_SIZE, "the first cards are open")
            local attacks = 0
            for _, choice in ipairs(run.choices) do
                if Survivor.ITEM_BY_KEY[choice.key].kind == "active" then attacks = attacks + 1 end
            end
            harness.truthy(attacks >= 1, "seed " .. seed .. ": an attack on the first cards")
            -- nothing moves before the pick
            Survivor.Advance(run, 1)
            harness.equal(run.time, 0)
        end
        -- a passive taken first: the next cards still hold an attack
        for seed = 1, 100 do
            local run = Survivor.NewRun("Me-R", 0, seeded(seed))
            run.choices = { { key = "armor", level = 1 } }
            Survivor.Choose(run, 1)
            local offer = Survivor.Offer(run)
            local attack = false
            for _, choice in ipairs(offer) do attack = attack or Survivor.ITEM_BY_KEY[choice.key].kind == "active" end
            harness.truthy(attack, "seed " .. seed .. ": still an attack offered")
        end
        -- once an attack is owned the guarantee is off (a draw of passives only can happen)
        local run = Survivor.NewRun("Me-R", 0, seeded(3))
        run.choices = { { key = "cleave", level = 1 } }
        Survivor.Choose(run, 1)
        harness.equal(run.items.cleave, 1); harness.equal(run.choices, nil, "the run goes on after the first pick")
    end,
}
