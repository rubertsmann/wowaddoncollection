-- tools/recipe-dataset.lua: found records and member recipes from saved data become dataset entries; the written file
-- loads as the addon's dataset, is sorted, and holds no character names.
local Tool = dofile("tools/recipe-dataset.lua")

local SAVED = [[
ProfessionShareDB = {
    ["found"] = {
        ["Finder-R"] = { ["name"] = "Finder-R", ["rev"] = 5,
            ["f"] = { ["9059:t:4588"] = { ["at"] = 1, ["l"] = 125 }, ["9058:i:7451"] = { ["at"] = 2, ["l"] = 100 },
                ["9060:g"] = { ["at"] = 3 }, ["bad:key"] = { ["at"] = 4 } },
            ["p"] = { [4588] = { ["m"] = 1458, ["x"] = 70.4, ["y"] = 57.9, ["n"] = "Arthur Moore", ["loc"] = "enUS" } },
            ["d"] = { ["9062:7452:c:1234"] = { ["at"] = 5, ["m"] = 1437, ["x"] = 10, ["y"] = 20, ["n"] = "Katoom", ["loc"] = "deDE" },
                ["9062:7452:f:0"] = { ["at"] = 6 }, ["9062:1:f:3"] = { ["at"] = 7 } } },
    },
    ["chars"] = {
        ["Crafter-R"] = { ["professions"] = { ["Leatherworking"] = { ["recipes"] = { [9058] = true, [9061] = true } } } },
    },
}
]]

return {
    ["recipe dataset tool: merges found facts and member recipes, writes a loadable sorted file"] = function(harness)
        local dataset = Tool.ReadDataset("local addonName, addon = ...\naddon.RecipeDataset = { version = 3, recipes = { [9059] = { l = 130, s = { \"v:4589\" } } }, items = {}, npcs = {} }\n")
        harness.equal(dataset.version, 3)
        local added = Tool.Merge(dataset, Tool.ReadSavedVariables(SAVED))
        harness.equal(added.recipes, 4, "9058, 9060, 9061, 9062 are new")
        harness.equal(table.concat(dataset.recipes[9062].s, ","):len() > 0 and #dataset.recipes[9062].s, 2, "two drops; fishing with an id is refused")
        harness.equal(dataset.items[7452], 9062); harness.equal(dataset.npcs[1234].names.deDE, "Katoom"); harness.equal(dataset.npcs[1234].m, 1437)
        harness.equal(dataset.recipes[9059].l, 125, "the lowest skill wins")
        harness.equal(#dataset.recipes[9059].s, 2)
        harness.equal(dataset.recipes[9058].s[1], "i:7451"); harness.equal(#dataset.recipes[9058].s, 1, "a real source replaces k")
        harness.equal(dataset.recipes[9060].s[1], "g"); harness.equal(dataset.recipes[9061].s[1], "k")
        harness.equal(dataset.items[7451], 9058)
        harness.equal(dataset.npcs[4588].names.enUS, "Arthur Moore"); harness.equal(dataset.npcs[4588].m, 1458)
        dataset.version = dataset.version + 1
        local text = Tool.Write(dataset)
        harness.truthy(not text:find("Finder", 1, true) and not text:find("Crafter", 1, true), "no character names in the dataset")
        harness.truthy(text:find("[9058] = { l = 100, s = { \"i:7451\" } },", 1, true), "entry line: " .. text:sub(1, 0))
        harness.truthy(text:find("[4588] = { m = 1458, x = 70.4, y = 57.9, names = { enUS = \"Arthur Moore\" } },", 1, true))
        local again = Tool.ReadDataset(text)
        harness.equal(again.version, 4); harness.equal(again.recipes[9059].l, 125); harness.equal(again.items[7451], 9058)
        harness.equal(Tool.Write(again), text, "the same data gives the same file")
        local noChange = Tool.Merge(again, Tool.ReadSavedVariables(SAVED))
        harness.equal(noChange.recipes + noChange.sources + noChange.items + noChange.npcs, 0, "a second merge adds nothing")
    end,

    ["recipe dataset tool: the shipped dataset loads and is valid for the addon"] = function(harness)
        local file = assert(io.open("Core/Data/RecipeDataset.lua", "rb"))
        local text = file:read("*a")
        file:close()
        local dataset = Tool.ReadDataset(text)
        harness.equal(type(dataset.version), "number")
        harness.equal(Tool.Write(dataset), text, "the shipped file is exactly what the tool writes")
        local addon = harness.addon()
        for recipeID, entry in pairs(dataset.recipes) do
            for _, source in ipairs(entry.s) do
                harness.truthy(source == "k" or source == "g" or source:match("^[tiv]:%d+$"), "source of " .. recipeID .. ": " .. source)
            end
        end
        harness.truthy(addon.RecipeDataset.recipes, "the addon loads it")
    end,
}
