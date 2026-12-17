-- AZEcaught items: catalog guard, buying, the catch boost, traps, saved data.
local NOW = 1794873600
local GUID = "Creature-0-1-2-3-4711-0000ABCDEF"
local ME = "Me-R"

local function fresh(harness, gold)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = ME
    addon.AzeCaught.throws, addon.AzeCaught.rolled, addon.AzeCaught.thrown, addon.AzeCaught.lastThrowAt = {}, {}, {}, nil
    addon.AzeCaught.forceNextCatch = false
    addon.AzeCaught.State().firstCatchDone = true
    if gold then addon.Wallet.Earn(ME, gold * 10000, "dev", NOW) end
    return addon
end

local function constant(value) return function() return value end end

local function target(options)
    options = options or {}
    return { guid = options.guid or GUID, health = options.health == nil and 1 or options.health, name = "Wolf", level = 10,
        classification = options.cls or "normal", tapDenied = options.tapDenied, fighting = options.fighting,
        faction = options.faction, myFaction = options.myFaction == nil and "Alliance" or options.myFaction or nil }
end

local function slurp(path)
    local handle = assert(io.open(path, "rb"))
    local text = handle:read("*a")
    handle:close()
    return text
end

return {
    -- every catalog entry is complete: the guard a new item has to pass
    ["items: the catalog guard (unique ids, known group and kind, kind fields, price, icon, texts translated)"] = function(harness)
        local addon = fresh(harness)
        local Items = addon.Items
        local german = addon.Locale.strings.deDE
        local groups, seen, retired = {}, {}, {}
        for _, group in ipairs(Items.GROUPS) do groups[group.id] = true end
        for _, id in ipairs(Items.RETIRED) do retired[id] = true end
        local source = slurp("Core/Minigames/Items.lua")
        harness.truthy(#Items.CATALOG > 0, "empty catalog")
        for _, item in ipairs(Items.CATALOG) do
            local label = tostring(item.id)
            harness.truthy(type(item.id) == "string" and item.id:match("^[%a][%w]*$") and #item.id <= Items.MAXIMUM_ID_BYTES, label .. ": id")
            harness.truthy(not seen[item.id], label .. ": duplicate id"); seen[item.id] = true
            harness.truthy(not retired[item.id], label .. ": a retired id is reused")
            harness.truthy(groups[item.group], label .. ": unknown group " .. tostring(item.group))
            harness.truthy(Items.EFFECTS[item.kind], label .. ": no effect handler for kind " .. tostring(item.kind))
            harness.truthy(addon.Utility.SafeInteger(item.price, 1, addon.Wallet.MAXIMUM_AMOUNT), label .. ": price")
            harness.truthy(type(item.icon) == "string" and item.icon:find("^Interface\\"), label .. ": icon")
            if item.kind == "booster" then
                harness.truthy(addon.Utility.SafeInteger(item.duration, 1, 86400), label .. ": booster duration")
                harness.truthy(item.boost == "catch" or item.boost == "care", label .. ": unknown boost " .. tostring(item.boost))
            elseif item.kind == "trap" then
                harness.truthy(Items.TIER_RANK[item.tier], label .. ": trap tier")
            elseif item.kind == "charm" then
                local known = { reward = true, best = true, second = true, lure = true }
                harness.truthy(known[item.charm] and type(item.value) == "number" and item.stack == 1, label .. ": charm fields")
            elseif item.kind == "trinket" then
                local known = { autoSleep = true, fastMend = true, heartGuard = true }
                harness.truthy(known[item.trinket] and item.stack == 1, label .. ": trinket fields")
            elseif item.kind == "care" then
                harness.truthy(type(item.fills) == "table" and #item.fills > 0 and item.stack == Items.CARE_STACK, label .. ": care fills and stack")
                for _, need in ipairs(item.fills or {}) do
                    harness.truthy(need == "hunger" or need == "thirst" or need == "affection" or need == "energy", label .. ": unknown need " .. tostring(need))
                end
            elseif item.kind == "heart" then
                harness.truthy(addon.Utility.SafeInteger(item.hearts, 1, 10), label .. ": heart count")
            elseif item.kind == "arenaBuff" then
                local stats = { atk = true, def = true, spd = true, vit = true }
                harness.truthy(stats[item.stat] and type(item.factor) == "number" and item.factor > 1, label .. ": buff stat and factor")
                harness.truthy(addon.Utility.SafeInteger(item.fights, 1, 3), label .. ": buff fights")
            elseif item.kind == "runner" then
                harness.truthy(item.run == "shield" or item.run == "start", label .. ": runner effect")
            elseif item.kind == "battle" then
                harness.truthy(addon.DuelMoves.ITEMS[item.id], label .. ": no duel effect (DuelMoves.RegisterItemEffect)")
            end
            if item.daily ~= nil then harness.truthy(addon.Utility.SafeInteger(item.daily, 1, 99), label .. ": daily limit") end
            harness.truthy(type(item.name) == "string" and item.name ~= "", label .. ": name")
            harness.truthy(type(item.effect) == "string" and item.effect ~= "", label .. ": effect")
        end
        -- the texts are written as Text["..."] in the catalog and translated
        for key in source:gmatch('Text%["(.-)"%]') do harness.truthy(german[key], "untranslated: " .. key) end
    end,

    ["items: buying spends the price, counts up, and refuses funds, a full stack, unknown ids and read-only"] = function(harness)
        local addon = fresh(harness, 5)   -- 20 AzeCoin grant + 5 = 25
        local Items, Wallet = addon.Items, addon.Wallet
        harness.equal(select(2, Items.Buy("charmLuck", ME, NOW)), "funds", "75 AzeCoin is more than 25")
        harness.equal(Items.Buy("swiftTonic", ME, NOW), 1)
        harness.equal(Wallet.Balance(ME), 0, "the exact balance buys")
        harness.equal(select(2, Items.Buy("swiftTonic", ME, NOW)), "funds", "one AzeCoin short")
        harness.equal(Items.Count("swiftTonic"), 1)
        local entries = Wallet.Ledger().entries
        harness.equal(entries[#entries].k, "shop"); harness.equal(entries[#entries].a, -25 * 10000)
        harness.equal(select(2, Items.Buy("nope", ME, NOW)), "unknown")
        Wallet.Earn(ME, 100000 * 10000, "dev", NOW)
        Items.Inventory().meat = Items.MAXIMUM_STACK
        harness.equal(select(2, Items.Buy("meat", ME, NOW)), "stack")
        addon.Store.db.readonly = true
        harness.equal(select(2, Items.Buy("trap", ME, NOW)), "readonly")
    end,

    ["items: Delicious Meat makes every catch roll succeed for 20 s, survives a reload, restarts instead of stacking"] = function(harness)
        local addon = fresh(harness, 100)
        local Items, AzeCaught = addon.Items, addon.AzeCaught
        Items.Buy("meat", ME, NOW)
        harness.truthy(Items.Use("meat", { myName = ME, now = NOW }))
        harness.equal(Items.Count("meat"), 0); harness.equal(Items.Inventory().meat, nil, "an empty stack is removed")
        harness.equal(Items.BoostLeft("meat", NOW + 5), 15)
        assert(AzeCaught.Throw(target({ health = 0.3 }), 10, 100, NOW + 5))
        local result = AzeCaught.OnDeath(GUID, ME, 101, NOW + 6, constant(0.99))
        harness.truthy(result.caught and result.boosted, "a 0.99 roll is caught while boosted")
        harness.truthy(result.reward > 0, "the normal reward is paid")
        -- after a reload the stored end still counts; a clock that went back never gives more than 20 s
        local saved = addon.Store.db
        harness.equal(addon.AzeCaught.SanitizePersisted(saved), 0)
        harness.equal(Items.BoostLeft("meat", NOW + 19), 1)
        harness.equal(Items.BoostLeft("meat", NOW - 1000), 20)
        harness.equal(Items.BoostLeft("meat", NOW + 20), 0)
        -- after the boost a 0.99 roll fails again
        local other = "Creature-0-1-2-3-4712-0000ABCDEF"
        assert(AzeCaught.Throw(target({ guid = other, health = 0.3 }), 10, 200, NOW + 30))
        harness.equal(AzeCaught.OnDeath(other, ME, 201, NOW + 31, constant(0.99)).caught, false)
        -- using it again restarts at 20 s
        Items.Inventory().meat = 2
        Items.Use("meat", { myName = ME, now = NOW + 40 })
        Items.Use("meat", { myName = ME, now = NOW + 50 })
        harness.equal(Items.BoostLeft("meat", NOW + 50), 20)
        harness.equal(Items.Count("meat"), 0)
    end,

    ["items: a throw armed during the boost still succeeds when the NPC dies just after it ended"] = function(harness)
        local addon = fresh(harness)
        local Items, AzeCaught = addon.Items, addon.AzeCaught
        Items.Inventory().meat = 1
        Items.Use("meat", { myName = ME, now = NOW })
        assert(AzeCaught.Throw(target({ health = 0.3 }), 10, 100, NOW + 19))
        harness.truthy(AzeCaught.OnDeath(GUID, ME, 102, NOW + 21, constant(0.99)).caught)
    end,

    ["items: traps catch at any health by tier, never world bosses; a refusal keeps the trap"] = function(harness)
        local addon = fresh(harness)
        local Items, AzeCaught = addon.Items, addon.AzeCaught
        local inventory = Items.Inventory()
        inventory.trap, inventory.trapElite, inventory.trapRare = 2, 1, 1
        local function use(id, options)
            return Items.Use(id, { myName = ME, now = NOW, clock = 100, target = target(options) })
        end
        harness.equal(select(2, use("trap", { cls = "elite" })), "tier"); harness.equal(Items.Count("trap"), 2)
        harness.equal(select(2, use("trapRare", { cls = "worldboss" })), "tier")
        harness.equal(select(2, use("trap", { tapDenied = true })), "tapped")
        harness.equal(select(2, use("trap", { fighting = false })), "nofight")
        harness.equal(select(2, use("trap", { health = 0 })), "dead")
        harness.equal(select(2, use("trap", { guid = "Player-1-0001" })), "unknown")
        harness.equal(select(2, Items.Use("trap", { myName = ME, now = NOW })), "notarget")
        harness.equal(Items.Count("trap"), 2, "every refusal kept the trap")
        local before = addon.Wallet.Balance(ME)
        local ok, result = use("trap", { health = 1 })
        harness.truthy(ok and result.caught and result.trap == "trap", "full health, no fight")
        harness.equal(Items.Count("trap"), 1)
        harness.equal(AzeCaught.State().collection[4711].caught, 1)
        harness.equal(addon.Wallet.Balance(ME) - before, AzeCaught.Reward(AzeCaught.Chance(0, "normal").chance))
        harness.truthy(result.companion, "the first catch became the companion")
        harness.equal(select(2, use("trap")), "rolled", "a trapped NPC cannot be trapped again")
        harness.equal(select(2, AzeCaught.Throw(target({ health = 0.2 }), 10, 105, NOW)), "rolled", "nor roped")
        AzeCaught.ExpireThrows(100 + 61)   -- the rolled mark is forgotten, the NPC is still alive and fighting
        inventory.trap = 1
        harness.equal(select(2, Items.Use("trap", { myName = ME, now = NOW, clock = 161, target = target() })), "rolled",
            "still not trapped again a minute later")
        harness.equal(Items.Count("trap"), 1)
        harness.truthy(Items.TrapAllows(Items.Get("trapElite"), "elite")); harness.truthy(not Items.TrapAllows(Items.Get("trapElite"), "rare"))
        harness.truthy(Items.TrapAllows(Items.Get("trapRare"), "rareelite"))
        harness.truthy(Items.TrapAllows(Items.Get("trapRare"), "normal"))
        harness.truthy(not Items.TrapAllows(Items.Get("meat"), "normal"), "only traps trap")
    end,

    ["items: the Final Trap catches world bosses without a fight, never the own faction"] = function(harness)
        local addon = fresh(harness)
        local Items = addon.Items
        local final = Items.Get("trapFinal")
        harness.truthy(final and final.kind == "trap" and final.stack == 1 and final.price == 2500 * 10000, "the entry")
        for _, cls in ipairs({ "normal", "elite", "rare", "rareelite", "worldboss", "trivial" }) do
            harness.truthy(Items.TrapAllows(final, cls), "final catches " .. cls)
        end
        for _, id in ipairs({ "trap", "trapElite", "trapRare" }) do
            harness.truthy(not Items.TrapAllows(Items.Get(id), "worldboss"), id .. " still refuses a world boss")
        end
        harness.equal(Items.TrapRefusal(final, target({ faction = "Alliance" })), "faction", "my own faction")
        harness.equal(Items.TrapRefusal(final, target({ faction = "Horde" })), nil, "the other faction")
        harness.equal(Items.TrapRefusal(final, target({ faction = "Neutral" })), nil, "neutral")
        harness.equal(Items.TrapRefusal(final, target()), nil, "no faction (a monster)")
        harness.equal(Items.TrapRefusal(final, target({ myFaction = false })), "faction", "my faction unreadable")
        harness.equal(Items.TrapRefusal(Items.Get("trap"), target({ myFaction = false })), nil, "other traps ignore factions")
        harness.equal(Items.TrapRefusal(Items.Get("trap"), target({ faction = "Alliance" })), nil)
        harness.equal(Items.TrapRefusal(Items.Get("trapRare"), target({ cls = "worldboss" })), "tier")

        local inventory = Items.Inventory()
        inventory.trapFinal, inventory.trap = 1, 1
        local function use(id, options, guid)
            options = options or {}
            options.guid = guid
            return Items.Use(id, { myName = ME, now = NOW, clock = 100, target = target(options) })
        end
        harness.equal(select(2, use("trap", { fighting = false })), "nofight", "the Magic Trap still needs a fight")
        harness.equal(select(2, use("trapFinal", { cls = "worldboss", faction = "Alliance" })), "faction")
        harness.equal(select(2, use("trapFinal", { cls = "worldboss", tapDenied = true })), "tapped")
        harness.equal(select(2, use("trapFinal", { cls = "worldboss", health = 0 })), "dead")
        harness.equal(select(2, use("trapFinal", { faction = "Horde" }, "Player-1-0001")), "unknown", "never a player")
        harness.equal(Items.Count("trapFinal"), 1, "every refusal kept it")
        local ok, result = use("trapFinal", { cls = "worldboss", fighting = false, faction = "Horde" })
        harness.truthy(ok and result.caught and result.trap == "trapFinal", "a world boss, not fighting, other faction")
        harness.equal(Items.Count("trapFinal"), 0)
        harness.equal(result.reward, addon.AzeCaught.Reward(addon.AzeCaught.Chance(0, "worldboss").chance))
    end,

    ["items: the gift gives one Final Trap once per account, not while one is owned, not read-only"] = function(harness)
        local addon = fresh(harness)
        local Items = addon.Items
        Items.Inventory().trapFinal = 1
        harness.equal(select(2, Items.ClaimGift("trapFinal")), "owned", "already owns one")
        Items.Inventory().trapFinal = nil
        addon.Store.db.readonly = true
        harness.equal(select(2, Items.ClaimGift("trapFinal")), "readonly")
        addon.Store.db.readonly = nil
        harness.equal(Items.ClaimGift("trapFinal"), 1, "the refusals did not use the gift up")
        harness.equal(Items.Count("trapFinal"), 1)
        Items.Inventory().trapFinal = nil
        harness.equal(select(2, Items.ClaimGift("trapFinal")), "claimed", "once")
        harness.equal(Items.Count("trapFinal"), 0)
        harness.equal(select(2, Items.ClaimGift("meat")), "unknown", "only listed gifts")
        local caught = addon.AzeCaught.State()
        caught.gifts = { trapFinal = true, meat = true, nope = true, [3] = true }
        Items.SanitizePersisted(caught)
        harness.equal(caught.gifts.trapFinal, true); harness.equal(caught.gifts.meat, nil); harness.equal(caught.gifts.nope, nil)
        caught.gifts = { trapFinal = "yes" }
        harness.truthy(Items.SanitizePersisted(caught), "repaired")
        harness.equal(caught.gifts.trapFinal, nil)
        caught.gifts = "x"
        Items.SanitizePersisted(caught)
        harness.equal(type(caught.gifts), "table")
        harness.truthy(not Items.SanitizePersisted(caught), "clean gifts need no repair")
    end,

    ["items: saved items and boosts are sanitized (unknown ids, bad counts, capped stacks)"] = function(harness)
        local addon = fresh(harness)
        local caught = addon.AzeCaught.State()
        caught.items = { meat = 5, trap = -1, trapRare = "3", gone = 4, trapElite = 1e9, [7] = 1 }
        caught.boosts = { meat = NOW + 10, trap = NOW + 10, nope = 1, [3] = 4 }
        harness.truthy(addon.AzeCaught.SanitizePersisted(addon.Store.Character(), ME) > 0)
        harness.equal(caught.items.meat, 5); harness.equal(caught.items.trap, nil); harness.equal(caught.items.trapRare, nil)
        harness.equal(caught.items.gone, nil); harness.equal(caught.items.trapElite, addon.Items.MAXIMUM_STACK)
        harness.equal(caught.boosts.meat, NOW + 10); harness.equal(caught.boosts.trap, nil, "traps have no boost")
        caught.items, caught.boosts = "x", 5
        addon.AzeCaught.SanitizePersisted(addon.Store.Character(), addon.Store.db.me)
        harness.equal(type(caught.items), "table"); harness.equal(type(caught.boosts), "table")
        harness.equal(addon.AzeCaught.SanitizePersisted(addon.Store.Character(), addon.Store.db.me), 0, "clean data needs no repair")
    end,

    ["items: Owned lists by group in catalog order; using what is not owned is refused"] = function(harness)
        local addon = fresh(harness)
        local Items = addon.Items
        Items.Inventory().trapRare, Items.Inventory().meat = 1, 3
        local owned = Items.Owned("catch")
        harness.equal(#owned, 2); harness.equal(owned[1].item.id, "meat"); harness.equal(owned[2].count, 1)
        harness.equal(select(2, Items.Use("trap", { myName = ME, now = NOW, target = target() })), "none")
        harness.equal(select(2, Items.Use("nope", { myName = ME, now = NOW })), "unknown")
        harness.equal(Items.EffectText(Items.Get("meat")), "Every catch roll succeeds for 20 seconds.")
    end,

    ["items: every price is whole AzeCoin, a quarter of the old gold price; the Final Trap costs 2500"] = function(harness)
        local addon = fresh(harness)
        local expected = { meat = 13, trap = 125, trapElite = 250, trapRare = 375, trapFinal = 2500, charmLuck = 75, charmSteady = 75,
            charmSecond = 75, charmLure = 75, feast = 1, toy = 1, energyDrink = 1, elixir = 1, warPaint = 63, barkSkin = 63, swiftTonic = 25,
            dashShield = 3, headStart = 1, bomb = 25, healingDraught = 20, greaterDraught = 50, smellingSalts = 40, sleepingBed = 700,
            heartMedallion = 200, phoenixFeather = 90, rallyingHorn = 30, stoneskinFlask = 30, caltrops = 25, purifyingSalts = 25,
            mirrorShard = 80, surgeonSatchel = 700, heartLocket = 900, campfireKit = 100, mysteryTome = 200 }
        for id, coins in pairs(expected) do harness.equal(addon.Items.Get(id).price, coins * 10000, id) end
        for _, item in ipairs(addon.Items.CATALOG) do harness.equal(item.price % 10000, 0, item.id .. " whole AzeCoin") end
    end,

    ["items: the Sleeping Bed is bought once, worn in its own slot beside the charm, taken off, never used up"] = function(harness)
        local addon = fresh(harness, 760)
        local Items = addon.Items
        harness.equal(Items.Buy("sleepingBed", ME, NOW), 1)
        harness.equal(addon.Wallet.Balance(ME), 80 * 10000, "20 grant + 760 - 700")
        harness.equal(select(2, Items.Buy("sleepingBed", ME, NOW)), "stack", "owned once")
        harness.equal(Items.Buy("charmLuck", ME, NOW), 1)
        assert(Items.Use("charmLuck", { myName = ME, now = NOW }))
        local ok, result = Items.Use("sleepingBed", { myName = ME, now = NOW })
        harness.truthy(ok and result.worn, "worn")
        harness.equal(Items.Worn().id, "sleepingBed"); harness.equal(Items.Equipped().id, "charmLuck", "both slots")
        harness.truthy(Items.TrinketActive("autoSleep"))
        ok, result = Items.Use("sleepingBed", { myName = ME, now = NOW })
        harness.truthy(ok and not result.worn, "taken off")
        harness.equal(Items.Worn(), nil); harness.equal(Items.Count("sleepingBed"), 1, "kept")
        harness.equal(Items.Owned("trinkets")[1].item.id, "sleepingBed")
    end,

    ["items: a battle item is only used by a duel: outside one it is refused and kept"] = function(harness)
        local addon = fresh(harness, 100)
        local Items = addon.Items
        harness.equal(Items.Buy("healingDraught", ME, NOW), 1)
        harness.equal(addon.Wallet.Balance(ME), 100 * 10000, "20 grant + 100 - 20")
        harness.equal(select(2, Items.Use("healingDraught", { myName = ME, now = NOW })), "duel")
        harness.equal(Items.Count("healingDraught"), 1, "kept")
        harness.truthy(Items.Use("healingDraught", { myName = ME, now = NOW, duel = true }))
        harness.equal(Items.Count("healingDraught"), 0, "used up by the duel")
        harness.equal(Items.Owned("duel")[1], nil)
    end,
}
