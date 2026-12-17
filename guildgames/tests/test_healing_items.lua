-- Healing Draught and Smelling Salts outside a duel: heal, cap, refusals (the item is kept), revive, a running duel.
local NOW = 1794873600
local ME = "Me-R"

-- an addon with one caught beast (active) and `draughts`, `salts` owned; returns addon, the companion
local function withCompanion(harness, draughts, salts)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = ME
    local entry = addon.AzeCaught.NoteFound({ npc = 5300, name = "Hippogryph", level = 40, classification = "normal", display = 3210,
        stats = { type = 1 } }, NOW)
    entry.caught = 1
    assert(addon.AzeCaught.Select(5300, NOW))
    for _ = 1, draughts or 0 do addon.Items.Give("healingDraught", "test") end
    for _ = 1, salts or 0 do addon.Items.Give("smellingSalts", "test") end
    return addon, addon.AzeCaught.Roster()[1]
end

return {
    ["healing items: a draught heals 35% up to full; refused at full and on a fainted companion, kept"] = function(harness)
        local addon, companion = withCompanion(harness, 3, 0)
        local Items, Wounds = addon.Items, addon.Wounds
        harness.equal(Items.WoundRefusal("healingDraught", companion), "full")
        local ok, reason = Items.UseOnCompanion("healingDraught", companion)
        harness.equal(ok, nil); harness.equal(reason, "full")
        harness.equal(Items.Count("healingDraught"), 3, "RF1: kept at full health")
        Wounds.Set(companion, 40)
        harness.equal(Items.WoundRefusal("healingDraught", companion), nil)
        local used, result = Items.UseOnCompanion("healingDraught", companion)
        harness.truthy(used, "heals a wounded companion")
        harness.equal(Wounds.Pct(companion), 75)
        harness.equal(result.before, 40); harness.equal(result.after, 75); harness.equal(result.revived, false)
        harness.equal(Items.Count("healingDraught"), 2, "used up")
        Wounds.Set(companion, 90)
        harness.truthy(Items.UseOnCompanion("healingDraught", companion))
        harness.equal(Wounds.Pct(companion), 100, "capped at full")
        Wounds.Set(companion, 0)
        harness.equal(select(2, Items.UseOnCompanion("healingDraught", companion)), "fainted", "a fainted one needs salts")
        harness.equal(Items.Count("healingDraught"), 1)
    end,

    ["healing items: salts revive a fainted companion to 25%; refused on one that stands, kept"] = function(harness)
        local addon, companion = withCompanion(harness, 0, 2)
        local Items, Wounds = addon.Items, addon.Wounds
        Wounds.Set(companion, 50)
        harness.equal(select(2, Items.UseOnCompanion("smellingSalts", companion)), "notfainted")
        harness.equal(Items.Count("smellingSalts"), 2, "RF1: kept")
        Wounds.Set(companion, 0)
        local ok, result = Items.UseOnCompanion("smellingSalts", companion)
        harness.truthy(ok, "revives")
        harness.equal(Wounds.Pct(companion), 25); harness.equal(result.revived, true)
        harness.equal(Items.Count("smellingSalts"), 1)
        harness.equal(Wounds.IsFainted(companion), false)
    end,

    ["healing items: a greater draught heals 65% up to full; refused at full and fainted, kept; the draught still heals 35%"] = function(harness)
        local addon, companion = withCompanion(harness, 1, 0)
        local Items, Wounds = addon.Items, addon.Wounds
        for _ = 1, 3 do Items.Give("greaterDraught", "test") end
        harness.equal(select(2, Items.UseOnCompanion("greaterDraught", companion)), "full")
        Wounds.Set(companion, 10)
        local used, result = Items.UseOnCompanion("greaterDraught", companion)
        harness.truthy(used); harness.equal(Wounds.Pct(companion), 75); harness.equal(result.revived, false)
        Wounds.Set(companion, 40)
        harness.truthy(Items.UseOnCompanion("greaterDraught", companion))
        harness.equal(Wounds.Pct(companion), 100, "capped at full")
        Wounds.Set(companion, 0)
        harness.equal(select(2, Items.UseOnCompanion("greaterDraught", companion)), "fainted", "RF1: a heal is not a revive")
        harness.equal(Items.Count("greaterDraught"), 1, "kept when refused")
        Wounds.Set(companion, 40)
        harness.truthy(Items.UseOnCompanion("healingDraught", companion))
        harness.equal(Wounds.Pct(companion), 75, "RF2: the Healing Draught still heals 35%")
    end,

    ["healing items: refused while a duel runs, without the item, without a companion; the duel use is unchanged"] = function(harness)
        local addon, companion = withCompanion(harness, 1, 0)
        local Items, Wounds = addon.Items, addon.Wounds
        Wounds.Set(companion, 40)
        harness.equal(select(2, Items.UseOnCompanion("healingDraught", companion, true)), "busy", "RF2: a running duel")
        harness.equal(Items.Count("healingDraught"), 1)
        harness.equal(Items.WoundRefusal("smellingSalts", companion), "none")
        harness.equal(select(2, Items.UseOnCompanion("smellingSalts", companion)), "none")
        harness.equal(select(2, Items.UseOnCompanion("healingDraught", nil)), "nocompanion")
        harness.equal(select(2, Items.UseOnCompanion("meat", companion)), "unknown", "only the healing items")
        harness.equal(select(2, Items.Use("healingDraught", { myName = ME, now = NOW })), "duel", "no companion: a duel item")
        harness.truthy(Items.Use("healingDraught", { myName = ME, now = NOW, duel = true }), "R3: the duel use")
        harness.equal(Wounds.Pct(companion), 40, "the duel use leaves the stored share alone")
        harness.equal(Items.Count("healingDraught"), 0)
        local ids = {}
        for _, item in ipairs(Items.CompanionItems()) do if item.wound then ids[#ids + 1] = item.id end end
        harness.equal(table.concat(ids, ","), "healingDraught,greaterDraught,smellingSalts,phoenixFeather")
    end,

    ["healing items: read-only saved data refuses and keeps the item; a journal line on use"] = function(harness)
        local addon, companion = withCompanion(harness, 2, 0)
        local Items, Wounds = addon.Items, addon.Wounds
        Wounds.Set(companion, 40)
        local lines = {}
        local journal = addon.AzeCaught.Journal
        addon.AzeCaught.Journal = function(level, key, ...) lines[#lines + 1] = key; return journal(level, key, ...) end
        addon.Store.db.readonly = true
        harness.equal(select(2, Items.UseOnCompanion("healingDraught", companion)), "readonly")
        harness.equal(Items.Count("healingDraught"), 2)
        addon.Store.db.readonly = nil
        harness.truthy(Items.UseOnCompanion("healingDraught", companion))
        local text = table.concat(lines, " ")
        harness.truthy(text:find("wounds.item", 1, true), "the heal is journaled: " .. text)
    end,

    ["companion items: care, heart and healing items in catalog order; care and hearts on the companion given"] = function(harness)
        local addon, companion = withCompanion(harness, 0, 0)
        local Items, AzeCaught = addon.Items, addon.AzeCaught
        local ids = {}
        for _, item in ipairs(Items.CompanionItems()) do ids[#ids + 1] = item.id end
        harness.equal(table.concat(ids, " "), "feast toy energyDrink heartMedallion healingDraught greaterDraught smellingSalts phoenixFeather",
            "the Care Elixir acts on every companion and is not one of them")
        harness.equal(Items.CompanionRefusal("feast", companion), "none")
        Items.Give("feast", "test")
        companion.hunger, companion.thirst = 100, 100
        harness.equal(Items.CompanionRefusal("feast", companion), "full")
        companion.thirst = 10
        harness.equal(Items.CompanionRefusal("feast", companion), nil)
        companion.asleep = 1
        harness.equal(Items.CompanionRefusal("feast", companion), "asleep")
        companion.asleep = nil
        harness.truthy(Items.UseOnCompanion("feast", companion))
        harness.equal(companion.thirst, 100)
        Items.Give("heartMedallion", "test")
        local hearts = companion.hearts
        companion.hearts = AzeCaught.MAXIMUM_HEARTS
        harness.equal(Items.CompanionRefusal("heartMedallion", companion), "maximum")
        companion.hearts = hearts
        harness.equal(Items.CompanionRefusal("heartMedallion", companion), nil)
        harness.truthy(Items.UseOnCompanion("heartMedallion", companion))
        harness.equal(companion.hearts, hearts + 1)
        harness.equal(Items.CompanionRefusal("meat", companion), "unknown")
        harness.equal(Items.CompanionRefusal("toy", nil), "nocompanion")
    end,
}
