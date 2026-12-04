-- Misc Items, Trainers mode: every known trainer with its profession, place and what it teaches (Model rows, profession
-- choices, the column table).
local BIG = 1700000000

local CLASSIC_LEATHER, CLASSIC_TAILOR = 2945, 2948
local ARMOR, BRACER, BELT, ROBE, UNKNOWN = 9058, 9059, 9060, 9061, 9999
local ARTHUR, BRENDA, NOBODY, SHIPPED = 4588, 4589, 4590, 4591

local function fresh(harness)
    local addon = harness.addon({ now = BIG })
    addon.Store.db.me = "Me-R"
    addon.RecipeDataset = { version = 0, recipes = {
        [ROBE] = { l = 75, s = { "t:" .. SHIPPED } },
    }, items = {}, npcs = { [SHIPPED] = { m = 1453, x = 40, y = 50, names = { enUS = "Shipped Tailor" } } } }
    local RecipeIndex = addon.RecipeIndex
    RecipeIndex.Begin("1.60.1.1", "enUS", BIG)
    RecipeIndex.Put(ARMOR, { n = "Rugged Armor", s = CLASSIC_LEATHER, o = 5001, g = { 2318, 4 } })
    RecipeIndex.Put(BRACER, { n = "Green Whelp Bracers", s = CLASSIC_LEATHER, o = 5002, g = { 2319, 2 } })
    RecipeIndex.Put(BELT, { n = "Shiny Belt", s = CLASSIC_LEATHER, o = 5003, g = { 2840, 6 } })
    RecipeIndex.Put(ROBE, { n = "Linen Robe", s = CLASSIC_TAILOR, o = 5004, g = { 2996, 3 } })
    RecipeIndex.Finish(BIG)
    -- Arthur: armor found by me first, bracer and belt later by Anna (only new facts are recorded); he also teaches a
    -- recipe the index does not know
    addon.Discovery.Put({ name = "Me-R", rev = BIG, p = { [ARTHUR] = { m = 1458, x = 70.4, y = 57.9, n = "Arthur", loc = "enUS" } },
        f = { [ARMOR .. ":t:" .. ARTHUR] = { at = BIG - 100, l = 50 } } })
    addon.Discovery.Put({ name = "Anna-R", rev = BIG, p = {
            [ARTHUR] = { m = 1458, x = 70.4, y = 57.9, n = "Arthur", loc = "enUS" },
            [BRENDA] = { m = 1519, x = 10, y = 20, n = "Bren|cffff0000da", loc = "enUS" } },
        f = { [BRACER .. ":t:" .. ARTHUR] = { at = BIG - 50, l = 120 }, [BELT .. ":t:" .. ARTHUR] = { at = BIG - 40, l = 90 },
            [UNKNOWN .. ":t:" .. ARTHUR] = { at = BIG - 30 }, [BELT .. ":t:" .. BRENDA] = { at = BIG - 20, l = 95 },
            [ARMOR .. ":t:" .. NOBODY] = { at = BIG - 10 } } })
    return addon
end

local function byKey(rows)
    local out, count = {}, 0
    for _, row in ipairs(rows) do out[row.key] = row; count = count + 1 end
    return out, count
end

local function mapName(mapID) return ({ [1458] = "Undercity", [1519] = "Stormwind", [1453] = "Stormwind" })[mapID] end

return {
    ["trainers: one row per trainer and profession, recipes of every finder merged, first finder"] = function(harness)
        local addon = fresh(harness)
        local rows, count = byKey(addon.Model.BuildTrainerRows(addon.Store, { me = "Me-R" }, mapName))
        harness.equal(count, 4, "Arthur, Brenda, nobody's place, the shipped tailor")
        local arthur = rows[ARTHUR .. "#165"]
        harness.equal(arthur.name, "Arthur"); harness.equal(arthur.profession, "Leatherworking")
        harness.equal(arthur.place, "Undercity 70.4, 57.9"); harness.equal(arthur.recipeCount, 4)
        harness.equal(arthur.skillMin, 50); harness.equal(arthur.skillMax, 120); harness.equal(arthur.skillText, "50-120")
        harness.equal(arthur.finderRaw, "Me-R", "the earliest fact"); harness.equal(arthur.at, BIG - 100); harness.truthy(arthur.mine)
    end,

    ["trainers: an entry the index does not know counts for the trainer's one profession, no second row"] = function(harness)
        local addon = fresh(harness)
        local rows, count = byKey(addon.Model.BuildTrainerRows(addon.Store, {}, mapName))
        harness.equal(rows[ARTHUR .. "#?"], nil, "a trainer teaches one profession: no ? row beside it")
        harness.equal(count, 4)
        local arthur = rows[ARTHUR .. "#165"]
        harness.equal(arthur.recipeCount, 4, "three leatherworking recipes and the unknown entry (e.g. a skill rank)")
        harness.equal(arthur.skillText, "50-120")
    end,

    ["trainers: a trainer of whom only unknown entries are known keeps a ? row"] = function(harness)
        local addon = fresh(harness)
        addon.Discovery.Put({ name = "Cleo-R", rev = BIG, p = {}, f = { [UNKNOWN .. ":t:4600"] = { at = BIG - 5 } } })
        local rows = byKey(addon.Model.BuildTrainerRows(addon.Store, {}, mapName))
        local unknown = rows["4600#?"]
        harness.truthy(unknown); harness.equal(unknown.profession, "?"); harness.equal(unknown.recipeCount, 1)
        harness.equal(unknown.skillText, "-"); harness.equal(unknown.finderRaw, "Cleo-R"); harness.equal(unknown.mine, false)
    end,

    ["trainers: peer npc names are escaped, a trainer without a place shows its id"] = function(harness)
        local addon = fresh(harness)
        local rows = byKey(addon.Model.BuildTrainerRows(addon.Store, {}, mapName))
        local brenda = rows[BRENDA .. "#165"]
        harness.equal(brenda.name, "Bren||cffff0000da"); harness.equal(brenda.skillText, "95")
        local nobody = rows[NOBODY .. "#165"]
        harness.equal(nobody.name, "#" .. NOBODY); harness.equal(nobody.place, "")
    end,

    ["trainers: the shipped dataset's trainers show without a finder"] = function(harness)
        local addon = fresh(harness)
        local rows = byKey(addon.Model.BuildTrainerRows(addon.Store, {}, mapName))
        local shipped = rows[SHIPPED .. "#197"]
        harness.truthy(shipped); harness.equal(shipped.name, "Shipped Tailor"); harness.equal(shipped.profession, "Tailoring")
        harness.equal(shipped.place, "Stormwind 40.0, 50.0"); harness.equal(shipped.finder, ""); harness.equal(shipped.skillText, "75")
    end,

    ["trainers: profession filter, stale keys ignored, search over trainer, profession and place"] = function(harness)
        local addon = fresh(harness)
        local Model = addon.Model
        local _, tailoring = byKey(Model.BuildTrainerRows(addon.Store, { professions = { [197] = true } }, mapName))
        harness.equal(tailoring, 1)
        local _, stale = byKey(Model.BuildTrainerRows(addon.Store, { professions = { [171] = true } }, mapName))
        harness.equal(stale, 4)
        local _, search = byKey(Model.BuildTrainerRows(addon.Store, { text = "leather undercity" }, mapName))
        harness.equal(search, 1)
    end,

    ["trainers: recipes of a row sorted by skill then name; profession choices with counts"] = function(harness)
        local addon = fresh(harness)
        local rows = byKey(addon.Model.BuildTrainerRows(addon.Store, {}, mapName))
        local recipes = addon.Model.TrainerRecipes(addon.Store, rows[ARTHUR .. "#165"])
        harness.equal(#recipes, 4)
        harness.equal(recipes[1].name, "Rugged Armor"); harness.equal(recipes[1].l, 50)
        harness.equal(recipes[3].name, "Green Whelp Bracers"); harness.equal(recipes[4].l, nil, "unknown skill last")
        local choices = addon.Model.TrainerProfessionChoices(addon.Store)
        harness.equal(#choices, 2, "a ? row is no profession to choose")
        harness.equal(choices[1].name, "Leatherworking"); harness.equal(choices[1].count, 3)
        harness.equal(choices[2].key, 197)
    end,

    ["trainers: the Misc mode, its columns and default sort (profession A-Z)"] = function(harness)
        local addon = fresh(harness)
        local MiscTables = addon.MiscTables
        local settings = {}
        MiscTables.SetMode(settings, "trainers")
        harness.equal(MiscTables.GetMode(settings), "trainers")
        harness.equal(MiscTables.ModeLabel("trainers"), "Trainers")
        local columnTable = MiscTables.Table("trainers")
        local rows = addon.Model.BuildTrainerRows(addon.Store, {}, mapName)
        columnTable.Sort(rows, columnTable.GetSort(settings))
        harness.equal(rows[#rows].profession, "Tailoring")
        harness.equal(columnTable.ColumnShown(settings, "at"), false)
        columnTable.ClickHeader(settings, "recipes")
        columnTable.Sort(rows, columnTable.GetSort(settings))
        harness.equal(rows[1].recipeCount, 4)
    end,
}
