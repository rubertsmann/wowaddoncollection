-- Recipes tab player filter: rows and crafters narrowed to the checked players, the Players menu choices, and how the
-- filter combines with Mine only, Category, search and Not learned.
local BIG = 1700000000

local LEATHER, CLASSIC_LEATHER = 165, 2945
local ARMOR_RECIPE, BRACER_RECIPE, BELT_RECIPE = 9058, 9059, 9060

local function professionRecord(name, professions)
    return { name = name, class = "MAGE", level = 60, rev = BIG, professions = professions }
end

-- Me: cooking 1, 2 and tailoring 3; Anna: cooking 2; Ben: tailoring 3, 4, 5
local function fresh(harness)
    local addon = harness.addon({ now = BIG })
    addon.Store.db.me = "Me-R"
    addon.RecipeDataset = { version = 0, recipes = {}, items = {}, npcs = {} }
    local chars = addon.Store.db.chars
    chars["Me-R"] = professionRecord("Me-R", {
        Cooking = { name = "Cooking", id = 185, rank = 225, max = 300, recipes = { [1] = true, [2] = true } },
        Tailoring = { name = "Tailoring", id = 197, rank = 300, max = 300, recipes = { [3] = true } },
    })
    chars["Anna-R"] = professionRecord("Anna-R", {
        Kochkunst = { name = "Kochkunst", id = 185, rank = 300, max = 300, recipes = { [2] = true } },
    })
    chars["Ben-R"] = professionRecord("Ben-R", {
        Tailoring = { name = "Tailoring", id = 197, rank = 150, max = 225, recipes = { [3] = true, [4] = true, [5] = true } },
    })
    return addon
end

local function ids(rows)
    local list = {}
    for _, row in ipairs(rows) do list[#list + 1] = row.recipeID end
    table.sort(list)
    return table.concat(list, ",")
end

local function crafterList(rows, recipeID)
    for _, row in ipairs(rows) do
        if row.recipeID == recipeID then
            local names = {}
            for index, name in ipairs(row.crafters) do names[index] = name end
            table.sort(names)
            return table.concat(names, ",") .. "#" .. row.crafterCount
        end
    end
    return "missing"
end

local function choicesByKey(choices)
    local byKey = {}
    for _, choice in ipairs(choices) do byKey[choice.key] = choice end
    return byKey
end

return {
    ["recipe players: nothing checked shows every recipe with every crafter"] = function(harness)
        local addon = fresh(harness)
        for _, players in ipairs({ false, {} }) do
            local rows = addon.Model.BuildRecipeRows(addon.Store, { text = "", me = "Me-R", players = players or nil })
            harness.equal(ids(rows), "1,2,3,4,5")
            harness.equal(crafterList(rows, 2), "Anna-R,Me-R#2")
            harness.equal(crafterList(rows, 3), "Ben-R,Me-R#2")
        end
    end,

    ["recipe players: rows a checked player knows, crafters narrowed to the checked players"] = function(harness)
        local addon = fresh(harness)
        local rows = addon.Model.BuildRecipeRows(addon.Store, { text = "", me = "Me-R", players = { ["Ben-R"] = true } })
        harness.equal(ids(rows), "3,4,5")
        harness.equal(crafterList(rows, 3), "Ben-R#1", "Me knows it too, but is not checked")
        rows = addon.Model.BuildRecipeRows(addon.Store, { text = "", me = "Me-R", players = { ["Ben-R"] = true, ["Anna-R"] = true } })
        harness.equal(ids(rows), "2,3,4,5", "at least one checked player knows it")
        harness.equal(crafterList(rows, 2), "Anna-R#1")
    end,

    ["recipe players: combines with profession, Category and search"] = function(harness)
        local addon = fresh(harness)
        local players = { ["Me-R"] = true }
        harness.equal(ids(addon.Model.BuildRecipeRows(addon.Store, { text = "", players = players, professions = { [197] = true } })), "3")
        harness.equal(ids(addon.Model.BuildRecipeRows(addon.Store, { text = "", players = players, professions = { [185] = true } })), "1,2")
        harness.equal(ids(addon.Model.BuildRecipeRows(addon.Store,
            { text = "", players = players, categories = { [addon.Model.CATEGORY_NONE] = true } })), "1,2,3")
        harness.equal(ids(addon.Model.BuildRecipeRows(addon.Store,
            { text = "", players = players, categories = { ["slot:INVTYPE_HEAD"] = true } })), "")
        harness.equal(ids(addon.Model.BuildRecipeRows(addon.Store, { text = "tailoring", players = players })), "3")
    end,

    ["recipe players: Mine only without me among the checked players is an empty list, not an error"] = function(harness)
        local addon = fresh(harness)
        harness.equal(ids(addon.Model.BuildRecipeRows(addon.Store,
            { text = "", me = "Me-R", mineOnly = true, players = { ["Ben-R"] = true } })), "")
        local rows = addon.Model.BuildRecipeRows(addon.Store,
            { text = "", me = "Me-R", mineOnly = true, players = { ["Ben-R"] = true, ["Me-R"] = true } })
        harness.equal(ids(rows), "1,2,3")
        harness.equal(crafterList(rows, 3), "Me-R#1")
    end,

    ["recipe players: a checked player whose record is gone is ignored, the live ones still filter"] = function(harness)
        local addon = fresh(harness)
        harness.equal(ids(addon.Model.BuildRecipeRows(addon.Store, { text = "", players = { ["Gone-R"] = true } })), "1,2,3,4,5",
            "only stale keys: no filter, never an empty list nobody can explain")
        harness.equal(ids(addon.Model.BuildRecipeRows(addon.Store,
            { text = "", players = { ["Gone-R"] = true, ["Anna-R"] = true } })), "2")
        harness.equal(#addon.Model.BuildRecipeRows(addon.Store, { text = "", players = "garbage" }), 5, "a non-table is no filter")
    end,

    ["recipe players: Category counts follow the checked players"] = function(harness)
        local addon = fresh(harness)
        local groups = addon.Model.RecipeCategories(addon.Store, { players = { ["Anna-R"] = true } })
        local total = 0
        for _, group in ipairs(groups) do
            for _, choice in ipairs(group.categories) do total = total + choice.count end
        end
        harness.equal(total, 1)
    end,

    ["recipe players: menu choices count the recipes in scope, sorted by name"] = function(harness)
        local addon = fresh(harness)
        local choices = addon.Model.RecipePlayerChoices(addon.Store, { me = "Me-R" })
        harness.equal(#choices, 3)
        harness.equal(choices[1].key, "Anna-R"); harness.equal(choices[2].key, "Ben-R"); harness.equal(choices[3].key, "Me-R")
        local byKey = choicesByKey(choices)
        harness.equal(byKey["Anna-R"].count, 1); harness.equal(byKey["Ben-R"].count, 3); harness.equal(byKey["Me-R"].count, 3)
        harness.equal(byKey["Me-R"].name, addon.Utility.Escape(addon.Utility.ShortName("Me-R") or "Me-R"))
        byKey = choicesByKey(addon.Model.RecipePlayerChoices(addon.Store, { professions = { [197] = true } }))
        harness.equal(byKey["Anna-R"], nil, "no tailoring recipe: not offered")
        harness.equal(byKey["Me-R"].count, 1); harness.equal(byKey["Ben-R"].count, 3)
        byKey = choicesByKey(addon.Model.RecipePlayerChoices(addon.Store, { me = "Me-R", mineOnly = true }))
        harness.equal(byKey["Ben-R"], nil); harness.equal(byKey["Me-R"].count, 3)
    end,

    ["recipe players: a checked player with no recipe in scope stays in the menu with 0, so it can be unchecked"] = function(harness)
        local addon = fresh(harness)
        local byKey = choicesByKey(addon.Model.RecipePlayerChoices(addon.Store,
            { professions = { [197] = true }, players = { ["Anna-R"] = true, ["Gone-R"] = true } }))
        harness.equal(byKey["Anna-R"].count, 0)
        harness.equal(byKey["Gone-R"].count, 0)
        harness.equal(byKey["Ben-R"].count, 3, "the other players are still offered with their full count")
    end,

    ["recipe players: menu ignores search, Category and Not learned, and escapes peer names"] = function(harness)
        local addon = fresh(harness)
        local evilName = "Ev|cffff0000il-R"
        addon.Store.db.chars[evilName] = professionRecord(evilName, { Cooking = { name = "Cooking", id = 185, recipes = { [1] = true } } })
        local choices = addon.Model.RecipePlayerChoices(addon.Store,
            { text = "zzz", categories = { ["slot:INVTYPE_HEAD"] = true }, notLearned = true })
        local byKey = choicesByKey(choices)
        harness.equal(byKey["Me-R"].count, 3)
        harness.equal(byKey[evilName].name, addon.Utility.Escape(addon.Utility.ShortName(evilName) or evilName))
        harness.truthy(byKey[evilName].name:find("||c", 1, true), "the colour code is escaped in a menu label")
        harness.equal(#addon.Model.RecipePlayerChoices({ db = { chars = {} } }, {}), 0, "empty store")
    end,

    ["recipe players: Not learned uses the professions of the checked players"] = function(harness)
        local addon = harness.addon({ now = BIG })
        addon.Store.db.me = "Me-R"
        addon.RecipeDataset = { version = 0, recipes = {}, items = {}, npcs = {} }
        local RecipeIndex = addon.RecipeIndex
        RecipeIndex.Begin("1.60.1.1", "enUS", BIG)
        RecipeIndex.Put(ARMOR_RECIPE, { n = "Rugged Armor", s = CLASSIC_LEATHER, o = 5001, g = { 2318, 4 } })
        RecipeIndex.Put(BRACER_RECIPE, { n = "Green Whelp Bracers", s = CLASSIC_LEATHER, o = 5002, g = { 2319, 2 } })
        RecipeIndex.Put(BELT_RECIPE, { n = "Shiny Belt", s = 2938, o = 5003, g = { 2840, 6 } })
        RecipeIndex.Finish(BIG)
        local chars = addon.Store.db.chars
        chars["Me-R"] = professionRecord("Me-R", {
            Leatherworking = { name = "Leatherworking", id = LEATHER, rank = 100, max = 300, recipes = { [ARMOR_RECIPE] = true } } })
        chars["Ben-R"] = professionRecord("Ben-R", {
            Leatherworking = { name = "Leatherworking", id = LEATHER, rank = 100, max = 300, recipes = { [BRACER_RECIPE] = true } } })
        chars["Anna-R"] = professionRecord("Anna-R", {
            Cooking = { name = "Cooking", id = 185, rank = 100, max = 300, recipes = { [1] = true } } })
        addon.RecipeDataset.recipes[BELT_RECIPE] = { s = { "t:1" } }   -- blacksmithing, proven; nobody has blacksmithing
        local function notLearned(state)
            state.text, state.me, state.notLearned = "", "Me-R", true
            local list = {}
            for _, row in ipairs(addon.Model.BuildRecipeRows(addon.Store, state)) do
                if row.learned == false then list[#list + 1] = row.recipeID end
            end
            table.sort(list)
            return table.concat(list, ",")
        end
        harness.equal(notLearned({}), tostring(BELT_RECIPE), "everybody in scope: only the recipe nobody knows")
        harness.equal(notLearned({ players = { ["Ben-R"] = true } }), tostring(ARMOR_RECIPE),
            "Ben's leatherworking, the recipe Ben does not know; never blacksmithing")
        harness.equal(notLearned({ players = { ["Anna-R"] = true } }), "", "Anna's cooking: every proven cooking recipe is known")
        harness.equal(notLearned({ players = { ["Ben-R"] = true }, mineOnly = true }), "", "Mine only without me: nothing")
        harness.equal(notLearned({ players = { ["Gone-R"] = true } }), tostring(BELT_RECIPE), "only stale keys: no filter")
    end,
}
