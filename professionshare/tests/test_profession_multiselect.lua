-- Recipes tab profession filter as a set: rows and categories of every ticked profession, ticks of professions nobody
-- holds any more dropped, the button label.
local BIG = 1700000000
local COOKING, TAILORING, LEATHERWORKING = 185, 197, 165

local ITEMS = {   -- itemID -> classID, subClassID, equipLoc
    [100] = { 4, 2, "INVTYPE_WAIST" },   -- leather belt
    [200] = { 4, 1, "INVTYPE_WAIST" },   -- cloth belt: same slot category as the leather one
    [300] = { 0, 5, "INVTYPE_NON_EQUIP_IGNORE" },   -- food
}
local LOOKUPS = { class = function(itemID) local item = ITEMS[itemID]; if item then return item[1], item[2], item[3] end end }

local function professionRecord(name, professions)
    return { name = name, class = "MAGE", level = 60, rev = BIG, professions = professions }
end

-- Me: cooking 1 (food), tailoring 2 (belt); Anna (German client): Kochkunst 1, Lederverarbeitung 3 (belt)
local function fresh(harness)
    local addon = harness.addon({ now = BIG })
    addon.Store.db.me = "Me-R"
    addon.RecipeDataset = { version = 0, recipes = {}, items = {}, npcs = {} }
    addon.Store.PutCatalog({
        [1] = { name = "Food", produces = 300, reagents = {} },
        [2] = { name = "Cloth Belt", produces = 200, reagents = {} },
        [3] = { name = "Leather Belt", produces = 100, reagents = {} },
    })
    local chars = addon.Store.db.chars
    chars["Me-R"] = professionRecord("Me-R", {
        Cooking = { name = "Cooking", id = COOKING, rank = 225, max = 300, recipes = { [1] = true } },
        Tailoring = { name = "Tailoring", id = TAILORING, rank = 300, max = 300, recipes = { [2] = true } },
    })
    chars["Anna-R"] = professionRecord("Anna-R", {
        Kochkunst = { name = "Kochkunst", id = COOKING, rank = 300, max = 300, recipes = { [1] = true } },
        Lederverarbeitung = { name = "Lederverarbeitung", id = LEATHERWORKING, rank = 300, max = 300, recipes = { [3] = true } },
    })
    return addon
end

local function ids(rows)
    local list = {}
    for _, row in ipairs(rows) do list[#list + 1] = row.recipeID end
    table.sort(list)
    return table.concat(list, ",")
end

local function categoryCounts(groups)
    local list = {}
    for _, group in ipairs(groups) do
        for _, choice in ipairs(group.categories) do list[#list + 1] = choice.key .. "=" .. choice.count end
    end
    table.sort(list)
    return table.concat(list, " ")
end

return {
    ["profession multiselect: none ticked is all, one is that one, two are both"] = function(harness)
        local addon = fresh(harness)
        local build = addon.Model.BuildRecipeRows
        harness.equal(ids(build(addon.Store, { text = "" })), "1,2,3")
        harness.equal(ids(build(addon.Store, { text = "", professions = {} })), "1,2,3", "empty set = all")
        harness.equal(ids(build(addon.Store, { text = "", professions = { [TAILORING] = true } })), "2")
        harness.equal(ids(build(addon.Store, { text = "", professions = { [TAILORING] = true, [LEATHERWORKING] = true } })), "2,3")
        harness.equal(ids(build(addon.Store, { text = "belt", professions = { [COOKING] = true, [LEATHERWORKING] = true } })), "3",
            "search narrows the ticked professions")
    end,

    ["profession multiselect: a German and an English peer give one menu entry per profession"] = function(harness)
        local addon = fresh(harness)
        local keys = {}
        for _, choice in ipairs(addon.Model.Professions(addon.Store)) do keys[#keys + 1] = tostring(choice.key) end
        table.sort(keys)
        harness.equal(table.concat(keys, ","), "165,185,197")
        local rows = addon.Model.BuildRecipeRows(addon.Store, { text = "", professions = { [COOKING] = true } })
        harness.equal(ids(rows), "1")
        harness.equal(#rows[1].crafters, 2, "Kochkunst and Cooking are the same profession")
    end,

    ["profession multiselect: categories are the union, a shared category counts both professions"] = function(harness)
        local addon = fresh(harness)
        local categories = addon.Model.RecipeCategories
        harness.equal(categoryCounts(categories(addon.Store, { professions = { [TAILORING] = true } }, LOOKUPS)), "slot:INVTYPE_WAIST=1")
        harness.equal(categoryCounts(categories(addon.Store, { professions = { [TAILORING] = true, [LEATHERWORKING] = true } }, LOOKUPS)),
            "slot:INVTYPE_WAIST=2", "one shared belt entry, not one per profession")
        harness.equal(categoryCounts(categories(addon.Store, { professions = { [TAILORING] = true, [COOKING] = true } }, LOOKUPS)),
            "class:0:5=1 slot:INVTYPE_WAIST=1")
        local rows = addon.Model.BuildRecipeRows(addon.Store, { text = "", professions = { [TAILORING] = true, [LEATHERWORKING] = true },
            categories = { ["slot:INVTYPE_WAIST"] = true } }, nil, LOOKUPS)
        harness.equal(ids(rows), "2,3", "the shared category shows the belts of both ticked professions")
    end,

    ["profession multiselect: a profession nobody holds any more drops out of the selection"] = function(harness)
        local addon = fresh(harness)
        local live = addon.Model.LiveProfessions
        local choices = addon.Model.Professions(addon.Store)
        harness.equal(live(nil, choices), nil)
        harness.equal(live({}, choices), nil)
        local kept = live({ [TAILORING] = true, [LEATHERWORKING] = true }, choices)
        harness.truthy(kept[TAILORING] and kept[LEATHERWORKING])
        addon.Store.db.chars["Anna-R"] = nil   -- the last leatherworker left
        choices = addon.Model.Professions(addon.Store)
        kept = live({ [TAILORING] = true, [LEATHERWORKING] = true }, choices)
        harness.truthy(kept[TAILORING] and not kept[LEATHERWORKING], "leatherworking dropped, tailoring kept")
        harness.equal(live({ [LEATHERWORKING] = true }, choices), nil, "only a gone profession ticked = all, never an empty list")
        harness.equal(live({ ["Nonsense"] = true }, choices), nil)
    end,

    ["profession multiselect: the button reads all, the one name, or the count"] = function(harness)
        local addon = fresh(harness)
        local label, choices = addon.Model.ProfessionFilterLabel, addon.Model.Professions(addon.Store)
        harness.equal(label(nil, choices), addon.Text["All professions"])
        harness.equal(label({}, choices), addon.Text["All professions"])
        harness.equal(label({ [TAILORING] = true }, choices), addon.Names.Profession(TAILORING))
        harness.equal(label({ [TAILORING] = true, [COOKING] = true }, choices),
            addon.Locale.Format(addon.Text["Professions ({n})"], { n = 2 }))
    end,
}
