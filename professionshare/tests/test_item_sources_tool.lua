-- tools/item-sources.lua: the item list for the scraper, the Classic part replaced from a scrape, the guild's loot
-- folded in as place keys (never a name), and a writer that reproduces the shipped file.
local function tool() return dofile("tools/item-sources.lua") end

local function slurp(path)
    local file = assert(io.open(path, "rb"))
    local text = file:read("*a"); file:close()
    return text
end

return {
    ["item sources tool: the shipped dataset reads and writes back unchanged"] = function(harness)
        local Tool = tool()
        local text = slurp(Tool.DATASET_PATH)
        local dataset = Tool.ReadDataset(text)
        harness.equal(Tool.Write(dataset, text), text)
    end,

    ["item sources tool: the fold keeps place keys only, the places seen most, and no names"] = function(harness)
        local Tool = tool()
        harness.truthy(Tool.IsPlaceKey("i289")); harness.truthy(Tool.IsPlaceKey("i289:c10508")); harness.truthy(Tool.IsPlaceKey("m1:2:3"))
        harness.equal(Tool.IsPlaceKey("u"), false); harness.equal(Tool.IsPlaceKey("Secret-Name"), false); harness.equal(Tool.IsPlaceKey(5), false)
        local dataset = { version = 3, items = { [7] = { d = { { 1, 2, 3 } }, f = { "i1" } } }, recipes = {} }
        local saved = { { lootp = {
            ["Alice-Realm"] = { name = "Alice-Realm", rev = 1, items = { [7] = { i1 = { n = 1, t = 1 }, i2 = { n = 5, t = 1 }, u = { n = 9, t = 1 } },
                [8] = { ["m1:2:3:c4"] = { n = 2, t = 1 }, ["Alice-Realm"] = { n = 3, t = 1 } } } },
            ["Bob-Realm"] = { name = "Bob-Realm", rev = 1, items = { [8] = { i9 = { n = "x" } }, bad = {} } },
        } } }
        harness.equal(Tool.Fold(dataset, saved), 2)
        harness.equal(table.concat(dataset.items[7].f, ","), "i1,i2"); harness.equal(dataset.items[7].d[1][1], 1, "the rest stays")
        harness.equal(table.concat(dataset.items[8].f, ","), "m1:2:3:c4")
        local text = Tool.Write(dataset)
        harness.equal(text:find("Alice", 1, true), nil, "no character name in the file"); harness.equal(text:find("Bob", 1, true), nil)
        harness.equal(Tool.Fold(dataset, saved), 0, "folding the same data again adds nothing")
        local reread = Tool.ReadDataset(text)
        harness.equal(reread.items[8].f[1], "m1:2:3:c4"); harness.equal(reread.version, 3)
    end,

    ["item sources tool: a scrape replaces the Classic part and keeps the folded places"] = function(harness)
        local Tool = tool()
        local dataset = { version = 1, recipes = { [5] = { t = { { 1, 1 } } } },
            items = { [7] = { d = { { 1, 2, 3 } }, f = { "i1" } }, [9] = { v = { { 4, 5 } } } } }
        local scraped = Tool.ReadReturned([[return { items = { [7] = { v = { { 3005, 1519 } }, q = { 77 }, w = true },
            [10] = { d = { { 10508, 2057, 12.5 }, { "x" } }, c = { 3915, -1 } }, ["bad"] = {} },
            recipes = { [3915] = { t = { { 1103, 1519 } }, i = { 4345 } }, [3] = {} } }]])
        local counts = Tool.ReplaceClassic(dataset, scraped)
        harness.equal(counts.items, 2); harness.equal(counts.recipes, 1)
        harness.equal(dataset.items[7].d, nil, "the old Classic drops went"); harness.equal(dataset.items[7].f[1], "i1", "f stays")
        harness.equal(dataset.items[7].w, 1); harness.equal(dataset.items[7].q[1], 77)
        harness.equal(dataset.items[9], nil, "an item the scrape no longer lists and with no f is gone")
        harness.equal(#dataset.items[10].d, 1, "a malformed drop is left out"); harness.equal(#dataset.items[10].c, 1)
        harness.equal(dataset.recipes[5], nil); harness.equal(dataset.recipes[3915].i[1], 4345)
        local text = Tool.Write(dataset)
        local addon = {}
        assert(loadstring(text))("ProfessionShare", addon)
        harness.equal(addon.ItemSourceDataset.items[10].d[1][3], 12.5, "the written file loads in the game's way")
        harness.equal(addon.ItemSourceDataset.recipes[3915].t[1][1], 1103)
        local sandboxed = pcall(Tool.ReadReturned, "os.exit(3)")
        harness.equal(sandboxed, false, "the scrape file runs without the standard library")
    end,

    ["item sources tool: the list covers quest items, recipe items, products, reagents and looted items"] = function(harness)
        local Tool = tool()
        local itemIDs, spellIDs = Tool.List({
            questLines = { quests = { [1] = { need = { { 100, 2 } }, reward = { 101 }, choice = { 102 } } } },
            recipes = { recipes = { [500] = { s = { "k" } } }, items = { [200] = 501 } },
            saved = { {
                found = { ["Fin-R"] = { f = { ["502:i:201"] = {}, ["503:t:9"] = {} } } },
                chars = { ["A-R"] = { professions = { x = { recipes = { [504] = true } } } } },
                lootp = { ["A-R"] = { items = { [300] = {} } } },
                recipeIndex = { recipes = { [500] = { o = 400, g = { 401, 2, 402, 1 } }, [999] = { o = 666 } } },
                catalog = { [504] = { produces = 403, reagents = { { itemID = 404, count = 1 } } } },
            } },
        })
        harness.equal(table.concat(itemIDs, ","), "100,101,102,200,201,300,400,401,402,403,404",
            "a recipe nobody proved on Forever (999) adds no product")
        harness.equal(table.concat(spellIDs, ","), "500,501,502,503,504")
    end,
}
