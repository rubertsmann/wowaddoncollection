-- Care items use themselves: a need about to turn critical takes an owned care item that fills it, before the zone
-- change; care items stack to 100; the Energy Drink fills energy.
local NOW = 1794873600
local ME = "Me-R"

local function fresh(harness, coins)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = ME
    addon.AzeCaught.throws, addon.AzeCaught.rolled, addon.AzeCaught.thrown, addon.AzeCaught.lastThrowAt = {}, {}, {}, nil
    addon.AzeCaught.again, addon.AzeCaught.forceNextCatch = {}, false
    addon.AzeCaught.State().firstCatchDone = true
    if coins then addon.Wallet.Earn(ME, coins * 10000, "dev", NOW) end
    return addon
end

-- catches NPC `npc` once through the real throw and roll
local function catch(addon, npc, serial)
    local AzeCaught = addon.AzeCaught
    local guid = ("Creature-0-1-2-3-%d-%08X"):format(npc, serial)
    AzeCaught.lastThrowAt = nil
    assert(AzeCaught.Throw({ guid = guid, health = 0.1, name = "Npc" .. npc, level = 10 }, 10, serial * 10, NOW))
    AzeCaught.forceNextCatch = true
    assert(AzeCaught.OnDeath(guid, ME, serial * 10 + 1, NOW, function() return 0.99 end).caught, "caught")
end

-- `count` active companions of different NPCs, in catch order
local function team(addon, count)
    local AzeCaught = addon.AzeCaught
    for index = 1, count do catch(addon, 100 + index, index) end
    local list = {}
    for index = 1, count do
        for _, companion in pairs(AzeCaught.State().roster) do
            if companion.npc == 100 + index then list[index] = companion end
        end
        if not AzeCaught.IsActive(list[index].uid) then assert(AzeCaught.Activate(list[index].uid, NOW)) end
    end
    return list
end

return {
    ["auto care: a need about to turn critical uses an owned item, no streak break, no hearts lost"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught, Items = addon.AzeCaught, addon.Items
        local companion = team(addon, 1)[1]
        companion.careStreak, companion.fedStreak = 4, 3
        companion.affection = AzeCaught.CRITICAL_LEVEL + 0.0001
        local result = AzeCaught.Tick(1, NOW)
        harness.equal(#result.autoCared, 0, "no toy owned: nothing used")
        harness.equal(companion.zones.affection, "critical")
        harness.equal(companion.careStreak, 0, "without an item the streak breaks as before")
        companion.careStreak = 4
        Items.Inventory().toy = 2
        companion.hunger = 30
        result = AzeCaught.Tick(1, NOW)
        harness.equal(#result.autoCared, 1); harness.equal(result.autoCared[1].item.id, "toy")
        harness.equal(result.autoCared[1].companion, companion)
        harness.truthy(result.changed)
        harness.equal(companion.affection, 100); harness.equal(companion.zones.affection, "ok")
        harness.equal(Items.Count("toy"), 1)
        harness.equal(#AzeCaught.Tick(1, NOW).autoCared, 0, "full: not used again")
        companion.hunger = AzeCaught.CRITICAL_LEVEL + 0.0001
        local hearts = companion.hearts
        Items.Inventory().feast = 1
        harness.equal(AzeCaught.Tick(1, NOW).autoCared[1].item.id, "feast")
        harness.equal(companion.zones.hunger, "ok", "never turned critical")
        harness.equal(companion.fedStreak, 3); harness.equal(companion.careStreak, 4)
        harness.equal(companion.hearts, hearts)
        harness.equal(Items.Count("feast"), 0); harness.equal(Items.Inventory().feast, nil)
    end,

    ["auto care: one Feast fills hunger and thirst when both are low"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught, Items = addon.AzeCaught, addon.Items
        local companion = team(addon, 1)[1]
        companion.hunger, companion.thirst = 3, 0
        Items.Inventory().feast = 5
        local result = AzeCaught.Tick(1, NOW)
        harness.equal(#result.autoCared, 1, "one item for both needs")
        harness.equal(companion.hunger, 100); harness.equal(companion.thirst, 100)
        harness.equal(Items.Count("feast"), 4)
    end,

    ["auto care: nothing for a sleeping companion, a need its profile lacks, or read-only data"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught, Items = addon.AzeCaught, addon.Items
        local companion = team(addon, 1)[1]
        Items.Inventory().feast = 3
        companion.hunger, companion.asleep = 5, 600
        harness.equal(#AzeCaught.Tick(1, NOW).autoCared, 0, "asleep")
        harness.equal(Items.Count("feast"), 3)
        companion.asleep = nil
        harness.equal(#AzeCaught.Tick(1, NOW).autoCared, 1, "awake: fed")

        local undead = fresh(harness)
        local dead = team(undead, 1)[1]
        undead.AzeCaught.State().collection[dead.npc].st = { type = 6 }
        undead.AzeCaught.ForgetProfile(dead.npc)
        harness.equal(undead.AzeCaught.ProfileOf(dead).intervals.thirst, nil, "undead never thirst")
        undead.Items.Inventory().feast = 2
        dead.thirst = 0
        harness.equal(#undead.Items.AutoCare(dead, NOW), 0, "no Feast for a thirst it never has")
        harness.equal(undead.Items.Count("feast"), 2)

        local frozen = fresh(harness)
        local pet = team(frozen, 1)[1]
        frozen.Items.Inventory().feast = 1
        pet.hunger = 5
        frozen.Store.db.readonly = true
        harness.equal(#frozen.Items.AutoCare(pet, NOW), 0, "read-only")
        harness.equal(frozen.Items.Count("feast"), 1)
    end,

    ["auto care: an Energy Drink keeps the companion awake before the Sleeping Bed; manual use too"] = function(harness)
        local addon = fresh(harness, 10)
        local AzeCaught, Items = addon.AzeCaught, addon.Items
        local companion = team(addon, 1)[1]
        harness.equal(Items.Get("energyDrink").kind, "care")
        harness.equal(Items.Buy("energyDrink", ME, NOW), 1)
        companion.energy = 50
        local ok, result = Items.Use("energyDrink", { myName = ME, now = NOW, uid = companion.uid })
        harness.truthy(ok); harness.equal(result.filled[1], "energy"); harness.equal(companion.energy, 100)
        harness.equal(select(2, Items.Use("energyDrink", { myName = ME, now = NOW })), "none")
        Items.Inventory().sleepingBed = 1
        assert(Items.Use("sleepingBed", { myName = ME, now = NOW }))
        Items.Inventory().energyDrink = 1
        companion.energy = 2
        local tick = AzeCaught.Tick(1, NOW)
        harness.equal(#tick.autoCared, 1); harness.equal(tick.autoCared[1].item.id, "energyDrink")
        harness.equal(#tick.autoSlept, 0, "the drink came first")
        harness.equal(companion.asleep, nil); harness.equal(companion.energy, 100)
        companion.energy = 2
        harness.equal(#AzeCaught.Tick(1, NOW).autoSlept, 1, "no drink left: the bed")
    end,

    ["auto care: two companions low, one item: the first gets it, the other's need turns critical"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught, Items = addon.AzeCaught, addon.Items
        local list = team(addon, 2)
        list[1].affection, list[2].affection = 10, 10
        Items.Inventory().toy = 1
        local result = AzeCaught.Tick(1, NOW)
        harness.equal(#result.autoCared, 1)
        local fed = result.autoCared[1].companion
        local other = fed == list[1] and list[2] or list[1]
        harness.equal(fed.affection, 100)
        harness.equal(other.zones.affection, "critical")
    end,

    ["auto care: care items stack to 100, other items keep 99; saved counts survive the sanitizer"] = function(harness)
        local addon = fresh(harness, 5)
        local Items = addon.Items
        for _, id in ipairs({ "feast", "toy", "elixir", "energyDrink" }) do harness.equal(Items.Get(id).stack, 100, id) end
        Items.Inventory().feast = 99
        harness.equal(Items.Buy("feast", ME, NOW), 100, "the 100th")
        harness.equal(select(2, Items.Buy("feast", ME, NOW)), "stack")
        Items.Inventory().meat = 99
        harness.equal(Items.BuyRefusal("meat", ME), "stack", "others stay at 99")
        local caught = { items = { feast = 100, toy = 500, meat = 150, charmLuck = 1 } }
        Items.SanitizePersisted(caught)
        harness.equal(caught.items.feast, 100); harness.equal(caught.items.toy, 100)
        harness.equal(caught.items.meat, Items.MAXIMUM_STACK); harness.equal(caught.items.charmLuck, 1)
    end,
}
