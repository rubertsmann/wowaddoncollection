-- Recipe drops: a recipe item looted from a creature, an object or by fishing, kept in the found record's `d` (keys,
-- validation, limits, dataset pruning, sources, history, the found rows), the record of a peer that does not know drops,
-- and the detail panel's source lines that fit.
local BIG = 1700000000
local RECIPE, OTHER_RECIPE, ITEM, CREATURE, CHEST = 9058, 9059, 7451, 1234, 5678

local function fresh(harness, me)
    local addon = harness.addon({ now = BIG })
    addon.Store.db.me = me or "Me-R"
    addon.RecipeDataset = { version = 0, recipes = {}, items = {}, npcs = {} }
    return addon
end

-- the clean copy a client without drops builds (name, rev, f, p only, as Discovery.Sanitize of 2.1.0 does)
local function olderSanitize(addon, record)
    local clean = addon.Discovery.Sanitize(record)
    return clean and { name = clean.name, rev = clean.rev, f = clean.f, p = clean.p } or nil
end

return {
    ["drops: keys round-trip; malformed keys are refused"] = function(harness)
        local Discovery = fresh(harness).Discovery
        local key = Discovery.DropKey(RECIPE, ITEM, "c", CREATURE)
        harness.equal(key, "9058:7451:c:1234")
        local recipeID, itemID, from, fromID = Discovery.ParseDropKey(key)
        harness.equal(recipeID, RECIPE); harness.equal(itemID, ITEM); harness.equal(from, "c"); harness.equal(fromID, CREATURE)
        harness.truthy(Discovery.ParseDropKey("9058:7451:f:0"), "fishing has id 0")
        for _, bad in ipairs({ "9058:7451:f:5", "9058:7451:c:0", "9058:7451:x:1", "0:7451:c:1", "9058:c:1", "a:b:c:d", 12,
            "9058:7451:c:99999999999" }) do
            harness.equal(Discovery.ParseDropKey(bad), nil, tostring(bad))
        end
    end,

    ["drops: only new drops are recorded, each once; the dataset and other records count as known"] = function(harness)
        local addon = fresh(harness, "Me-R")
        local Discovery = addon.Discovery
        local drop = { recipeID = RECIPE, itemID = ITEM, from = "c", fromID = CREATURE, m = 1437, x = 50.5, y = 20, n = "Katoom", loc = "deDE" }
        harness.equal(Discovery.RecordDrops("Me-R", { drop }, BIG), 1)
        local revision = Discovery.Get("Me-R").rev
        harness.equal(Discovery.RecordDrops("Me-R", { drop }, BIG + 5), 0, "the same drop again")
        harness.equal(Discovery.Get("Me-R").rev, revision, "nothing new: the revision stays")
        Discovery.Put({ name = "Peer-R", rev = 1, f = {}, p = {}, d = { ["9058:7451:o:" .. CHEST] = { at = 1 } } })
        harness.equal(Discovery.RecordDrops("Me-R", { { recipeID = RECIPE, itemID = ITEM, from = "o", fromID = CHEST } }, BIG), 0,
            "another member has it")
        addon.RecipeDataset.recipes[RECIPE] = { s = { "d:" .. ITEM .. ":f:0" } }
        harness.equal(Discovery.RecordDrops("Me-R", { { recipeID = RECIPE, itemID = ITEM, from = "f", fromID = 0 } }, BIG), 0,
            "the dataset has it")
        harness.equal(Discovery.RecordDrops("Me-R", { { recipeID = RECIPE, itemID = ITEM, from = "f", fromID = 3 } }, BIG), 0,
            "fishing with an id is malformed")
        harness.truthy(Discovery.ProvenRecipes(addon.Store)[RECIPE], "a drop proves the recipe")
    end,

    ["drops: a record keeps the newest drops; sanitize refuses oversized or malformed drops"] = function(harness)
        local addon = fresh(harness, "Me-R")
        local Discovery = addon.Discovery
        local drops = {}
        for index = 1, Discovery.MAXIMUM_DROPS + 10 do
            drops[index] = { recipeID = 100000 + index, itemID = ITEM, from = "c", fromID = CREATURE }
        end
        harness.equal(Discovery.RecordDrops("Me-R", drops, BIG), Discovery.MAXIMUM_DROPS + 10)
        harness.equal(addon.Utility.Count(Discovery.Get("Me-R").d), Discovery.MAXIMUM_DROPS)
        harness.truthy(Discovery.Sanitize(Discovery.Get("Me-R")), "a full record is still valid")
        local tooMany = { name = "X-R", rev = 1, f = {}, d = {} }
        for index = 1, Discovery.MAXIMUM_DROPS + 1 do tooMany.d[index .. ":1:c:1"] = { at = 1 } end
        harness.equal(addon.Utility.Count(Discovery.Sanitize(tooMany).d), Discovery.MAXIMUM_DROPS, "too many: cut")
        harness.equal(Discovery.Sanitize({ name = "X-R", rev = 1, f = {}, d = { ["1:1:c:1"] = { at = 1, n = "a|cffff" } } }), nil,
            "| in a name")
        harness.equal(Discovery.Sanitize({ name = "X-R", rev = 1, f = {}, d = { ["1:1:c:1"] = { at = 1, y = -1 } } }), nil)
        harness.equal(next(Discovery.Sanitize({ name = "X-R", rev = 1, f = {}, d = { ["1:1:q:1"] = { at = 1 } } }).d), nil,
            "unknown source skipped")
        harness.equal(Discovery.Sanitize({ name = "X-R", rev = 1, f = {}, d = "x" }), nil)
        local clean = Discovery.Sanitize({ name = "X-R", rev = 1, f = {} })
        harness.truthy(clean and clean.d and next(clean.d) == nil, "a record without drops gets an empty d")
    end,

    ["drops: a client without drops keeps the rest of the record"] = function(harness)
        local addon = fresh(harness, "Me-R")
        local record = { name = "New-R", rev = 7, p = { [4588] = { n = "Arthur" } },
            f = { [RECIPE .. ":t:4588"] = { at = 1 } }, d = { [RECIPE .. ":" .. ITEM .. ":c:" .. CREATURE] = { at = 2, n = "Katoom" } } }
        local older = olderSanitize(addon, record)
        harness.truthy(older and older.f[RECIPE .. ":t:4588"], "the trainer fact is kept")
        harness.equal(older.d, nil, "the drops are left out")
        harness.truthy(addon.Discovery.Put(older), "and stored")
        harness.truthy(addon.Discovery.Get("New-R").d, "stored records always have d")
    end,

    ["drops: a newer dataset drops covered drops on load"] = function(harness)
        local addon = fresh(harness, "Me-R")
        local saved = { found = { ["Me-R"] = { name = "Me-R", rev = BIG, f = {}, p = {}, d = {
            [RECIPE .. ":" .. ITEM .. ":c:" .. CREATURE] = { at = BIG }, [OTHER_RECIPE .. ":" .. ITEM .. ":o:" .. CHEST] = { at = BIG } } } } }
        addon.RecipeDataset.recipes[RECIPE] = { s = { "d:" .. ITEM .. ":c:" .. CREATURE } }
        addon.Discovery.SanitizePersisted(saved)
        harness.equal(saved.found["Me-R"].d[RECIPE .. ":" .. ITEM .. ":c:" .. CREATURE], nil)
        harness.truthy(saved.found["Me-R"].d[OTHER_RECIPE .. ":" .. ITEM .. ":o:" .. CHEST])
    end,

    ["drops: sources, history and found rows show drops from creatures, objects and fishing"] = function(harness)
        local addon = fresh(harness, "Me-R")
        local Discovery = addon.Discovery
        addon.RecipeDataset.recipes[RECIPE] = { s = { "v:4589", "d:" .. ITEM .. ":c:" .. CREATURE } }
        addon.RecipeDataset.npcs[CREATURE] = { m = 1437, x = 10, y = 20, names = { enUS = "Katoom" } }
        Discovery.RecordDrops("Me-R", {
            { recipeID = RECIPE, itemID = ITEM, from = "o", fromID = CHEST, m = 1437, x = 1, y = 2 },
            { recipeID = RECIPE, itemID = ITEM, from = "f", fromID = 0, m = 1437 },
        }, BIG)
        local sources = Discovery.Sources(addon.Store, RECIPE)
        local kinds = {}
        for _, source in ipairs(sources) do kinds[#kinds + 1] = source.kind .. (source.from or "") end
        harness.equal(table.concat(kinds, ","), "v,dc,df,do", "vendor first, then drops by source")
        local lines = addon.Model.RecipeSourceLines(addon.Store, RECIPE, nil, function() return "Wetlands" end)
        harness.equal(lines[2], "Drops from Katoom (Wetlands 10.0, 20.0)")
        harness.equal(lines[3], "Fished up (Wetlands)")
        harness.equal(lines[4], "Found in an object (Wetlands 1.0, 2.0)")
        local history = Discovery.History()
        harness.equal(#history, 2); harness.equal(history[1].kind, "d")
        local rows = addon.Model.FoundRecipeRows(addon.Store, "fished", nil, nil, nil)
        harness.equal(#rows, 1, "the found rows search the drop text")
    end,

    ["drops: the detail panel shows the lines that fit and a count of the rest"] = function(harness)
        local Model = fresh(harness).Model
        local function more(count) return "+" .. count end
        harness.equal(table.concat(Model.FitLines({ "a", "b" }, 3, more), ","), "a,b")
        harness.equal(table.concat(Model.FitLines({ "a", "b", "c", "d" }, 3, more), ","), "a,b,+2")
        harness.equal(#Model.FitLines({ "a" }, 0, more), 0, "no room: nothing")
        harness.equal(table.concat(Model.FitLines({ "a", "b" }, 1, more), ","), "+2")
    end,
}
