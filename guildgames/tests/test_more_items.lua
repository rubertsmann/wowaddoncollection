-- The second item batch outside a duel: Phoenix Feather (revive), the duel-only battle items, Field Surgeon's Satchel,
-- Heart Locket, Campfire Kit and Mystery Tome.
local NOW = 1794873600
local ME = "Me-R"
local HOUR = 3600

-- an addon with `count` caught beasts (the first active); returns addon, the first companion
local function withCompanion(harness, count)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = ME
    addon.AzeCaught.State().firstCatchDone = true
    local entry = addon.AzeCaught.NoteFound({ npc = 5300, name = "Hippogryph", level = 40, classification = "normal", display = 3210,
        stats = { type = 1 } }, NOW)
    entry.caught = count or 1
    assert(addon.AzeCaught.Select(5300, NOW))
    return addon, addon.AzeCaught.Roster()[1]
end

local function wear(addon, id)
    addon.Items.Give(id, "test")
    assert(addon.Items.Use(id, { myName = ME, now = NOW }))
end

-- `seconds` of active time in 5 s ticks, moving the server clock along
local function live(harness, addon, seconds)
    for _ = 1, seconds / 5 do
        harness.clock = harness.clock + 5
        addon.AzeCaught.Tick(5, harness.clock)
    end
end

local function neglectThirst(addon, companion)
    local AzeCaught = addon.AzeCaught
    companion.thirst = 1; companion.zones.thirst = AzeCaught.ZoneOf(companion, "thirst")
    companion.hunger, companion.affection, companion.energy = 100, 100, 100
end

return {
    ["more items: Phoenix Feather gets a fainted companion up at 60%; refused on a standing one, kept"] = function(harness)
        local addon, companion = withCompanion(harness)
        local Items, Wounds = addon.Items, addon.Wounds
        Items.Give("phoenixFeather", "test")
        Wounds.Set(companion, 40)
        harness.equal(select(2, Items.UseOnCompanion("phoenixFeather", companion)), "notfainted")
        harness.equal(Items.Count("phoenixFeather"), 1, "kept")
        Wounds.Set(companion, 0)
        local used, result = Items.UseOnCompanion("phoenixFeather", companion)
        harness.truthy(used); harness.equal(result.revived, true)
        harness.equal(Wounds.Pct(companion), 60)
        harness.equal(Items.Count("phoenixFeather"), 0)
    end,

    ["more items: the duel-only battle items are refused outside a duel and are not on the Items tab"] = function(harness)
        local addon, companion = withCompanion(harness)
        local Items = addon.Items
        local onTab = {}
        for _, item in ipairs(Items.CompanionItems()) do onTab[item.id] = true end
        for _, id in ipairs({ "rallyingHorn", "stoneskinFlask", "caltrops", "purifyingSalts", "mirrorShard" }) do
            Items.Give(id, "test")
            harness.equal(select(2, Items.Use(id, { myName = ME, now = NOW })), "duel", id .. ": RF2 the inventory refuses")
            harness.equal(Items.Count(id), 1, id .. ": kept")
            harness.equal(onTab[id], nil, id .. ": not on the Items tab")
            harness.equal(select(2, Items.UseOnCompanion(id, companion)), "unknown", id)
        end
        local battle = 0
        for _, item in ipairs(Items.CATALOG) do if item.kind == "battle" then battle = battle + 1 end end
        harness.equal(battle, addon.DuelView and addon.DuelView.ITEM_SLOTS or 9, "every battle item has a slot in the duel Items menu")
    end,

    ["more items: the Satchel doubles the recovery from the moment it is worn; critical needs still stop it"] = function(harness)
        local addon, companion = withCompanion(harness)
        local Wounds, Items, AzeCaught = addon.Wounds, addon.Items, addon.AzeCaught
        local caught = AzeCaught.State()
        local start = caught.activeSeconds
        Wounds.Set(companion, 10, start)
        harness.equal(Wounds.RegenPerHour(), 25)
        harness.equal(Wounds.Pct(companion, start + HOUR), 35, "without: +25 per hour")
        caught.activeSeconds = start + HOUR
        wear(addon, "surgeonSatchel")
        harness.equal(Wounds.RegenPerHour(), 50)
        harness.equal(companion.hpPct, 35, "RF1: the hour before was settled at 25")
        harness.equal(Wounds.Pct(companion, start + 2 * HOUR), 85, "with: +50 per hour")
        companion.hunger = 1
        harness.equal(Wounds.Pct(companion, start + 2 * HOUR), 35, "RF2: a critical need stops it, satchel or not")
        companion.hunger = 100
        caught.activeSeconds = start + 2 * HOUR
        assert(Items.Use("surgeonSatchel", { myName = ME, now = NOW }))
        harness.equal(Items.Worn(), nil, "taken off")
        harness.equal(companion.hpPct, 85, "settled at 50 before it came off")
        harness.equal(Wounds.RegenPerHour(), 25, "RF3: back to 25")
        Items.Inventory().surgeonSatchel = nil
        harness.equal(Wounds.RegenPerHour(), 25)
    end,

    ["more items: the Heart Locket keeps the first neglect heart per companion and UTC day; booked; sanitised"] = function(harness)
        local addon, companion = withCompanion(harness)
        local AzeCaught = addon.AzeCaught
        companion.hearts = 5
        wear(addon, "heartLocket")
        neglectThirst(addon, companion)
        live(harness, addon, 2 * AzeCaught.NEGLECT_STEP)
        harness.equal(companion.hearts, 4, "RF1: two losses, one kept")
        local ledger = AzeCaught.HeartLedger(companion.uid)
        harness.equal(ledger[1].r, AzeCaught.LOCKET_REASON); harness.equal(ledger[1].d, 0)
        harness.equal(ledger[2].r, "neglect"); harness.equal(ledger[2].d, -1)
        harness.equal(addon.Model.HeartHistory(companion.uid)[2].text, addon.Items.Get("heartLocket").name)
        harness.equal(companion.locketDay, addon.Wallet.DayOf(harness.clock))
        -- the next UTC day keeps one again
        harness.clock = (addon.Wallet.DayOf(harness.clock) + 1) * 86400 + 60
        neglectThirst(addon, companion)
        live(harness, addon, AzeCaught.NEGLECT_STEP)
        harness.equal(companion.hearts, 4, "RF3: a new day, kept again")
        -- garbage on load is dropped, a valid day and the delta-0 row are kept
        companion.locketDay = "x"
        AzeCaught.SanitizePersisted(addon.Store.Character(), ME)
        local reloaded = AzeCaught.State().roster[companion.uid]
        harness.equal(reloaded.locketDay, nil, "RF2: garbage dropped")
        harness.equal(reloaded.hl[1].r, AzeCaught.LOCKET_REASON, "the kept-heart row survives the load")
        -- without the locket every loss goes through
        assert(addon.Items.Use("heartLocket", { myName = ME, now = NOW }))
        local before = reloaded.hearts
        neglectThirst(addon, reloaded)
        live(harness, addon, AzeCaught.NEGLECT_STEP)
        harness.equal(reloaded.hearts, before - 1)
    end,

    ["more items: the Campfire Kit rests the party like an innkeeper; refused rested or in a duel, kept"] = function(harness)
        local addon, companion = withCompanion(harness, 2)
        local Items, Wounds, AzeCaught = addon.Items, addon.Wounds, addon.AzeCaught
        for _ = 1, 2 do Items.Give("campfireKit", "test") end
        for _, member in ipairs(AzeCaught.Party()) do
            for _, need in ipairs(AzeCaught.NEEDS) do member[need] = 100 end
        end
        harness.equal(select(2, Items.Use("campfireKit", { myName = ME, now = NOW })), "rested", "RF1: all rested")
        harness.equal(Items.Count("campfireKit"), 2, "kept")
        Wounds.Set(companion, 0)
        companion.hunger = 30
        harness.equal(select(2, Items.Use("campfireKit", { myName = ME, now = NOW, busy = true })), "busy", "RF2: a duel runs")
        harness.equal(Wounds.Pct(companion), 0, "nothing changed")
        local ok, result = Items.Use("campfireKit", { myName = ME, now = NOW })
        harness.truthy(ok); harness.equal(#result.rested, 1)
        harness.equal(Wounds.Pct(companion), 100, "revived and healed"); harness.equal(companion.hunger, 100)
        harness.equal(Items.Count("campfireKit"), 1)
        -- RF3: the same rule as the innkeeper (one helper)
        Wounds.Set(companion, 30)
        local rested = addon.Innkeeper.RestParty(AzeCaught.Party())
        harness.equal(#rested, 1); harness.equal(Wounds.Pct(companion), 100)
        harness.equal(Items.Get("campfireKit").kind, "rest", "never a care item: auto care never uses it")
    end,

    ["more items: the Mystery Tome rolls the rarity by its weights, never a boss or legendary book; expected value below its price"] = function(harness)
        local addon = withCompanion(harness)
        local Items, DuelAbilities = addon.Items, addon.DuelAbilities
        local function rolls(...)
            local list, index = { ... }, 0
            return function() index = index + 1; return list[index] or 0 end
        end
        for _, case in ipairs({ { 0.1, "common" }, { 0.8, "rare" }, { 0.97, "epic" }, { 0.9999, "epic" } }) do
            local book = assert(Items.MysteryBook(rolls(case[1], 0)))
            harness.equal(DuelAbilities.Get(book.ability).rarity, case[2], tostring(case[1]))
        end
        for _ = 1, 200 do
            local book = assert(Items.MysteryBook(math.random))
            local ability = DuelAbilities.Get(book.ability)
            harness.truthy(not ability.boss and ability.rarity ~= "legendary" and not ability.retired, book.id)
        end
        local value, total = 0, 0
        for _, entry in ipairs(Items.MYSTERY_WEIGHTS) do
            value = value + entry.weight * DuelAbilities.RARITIES[entry.rarity].bookPrice
            total = total + entry.weight
        end
        harness.truthy(value / total < Items.Get("mysteryTome").price / 10000, "R5: expected " .. value / total)
        Items.Give("mysteryTome", "test")
        local ok, result = Items.Use("mysteryTome", { myName = ME, now = NOW, random = rolls(0.1, 0) })
        harness.truthy(ok)
        harness.equal(Items.Count(result.book.id), 1, "the book is given"); harness.equal(Items.Count("mysteryTome"), 0)
        Items.Give("mysteryTome", "test")
        Items.Inventory()[result.book.id] = Items.MAXIMUM_STACK
        harness.equal(select(2, Items.Use("mysteryTome", { myName = ME, now = NOW, random = rolls(0.1, 0) })), "stack", "RF1")
        harness.equal(Items.Count("mysteryTome"), 1, "kept")
    end,
}
