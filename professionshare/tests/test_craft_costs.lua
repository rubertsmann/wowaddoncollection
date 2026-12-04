-- Craft cost and flip columns of the Recipes table: the mats of one craft at their buy price (AH, else vendor), the
-- best cost (each mat bought or crafted from its own mats, whichever is cheaper, down to the lowest level), the flips,
-- loops, bad counts, depth and how often a price is asked.

local SHIRT, BOLT, CLOTH, THREAD, BAR, ORE, COAL, STEEL = 10034, 4339, 4338, 14341, 3575, 2772, 3857, 3859

local function setup(harness, catalog)
    local addon = harness.addon()
    addon.Store.PutCatalog(catalog or {
        [3873] = { name = "Shirt", produces = SHIRT, reagents = { { itemID = BOLT, count = 1 }, { itemID = THREAD, count = 1 } } },
        [3865] = { name = "Bolt of Mageweave", produces = BOLT, reagents = { { itemID = CLOTH, count = 5 } } },
        [3800] = { name = "Other Bolt", produces = BOLT, reagents = { { itemID = THREAD, count = 9 } } },
        [3307] = { name = "Iron Bar", produces = BAR, reagents = { { itemID = ORE, count = 1 } } },
        [3569] = { name = "Steel Bar", produces = STEEL, reagents = { { itemID = BAR, count = 1 }, { itemID = COAL, count = 1 } } },
        [9000] = { name = "Steel Thing", produces = 9001, reagents = { { itemID = STEEL, count = 2 }, { itemID = COAL, count = 3 } } },
    })
    return addon
end

-- matPrice from two tables (AH, vendor), counting the calls per item
local function prices(ah, vendor)
    local calls = {}
    return function(itemID)
        calls[itemID] = (calls[itemID] or 0) + 1
        return ah[itemID], vendor and vendor[itemID]
    end, calls
end

return {
    ["craft costs: craft cost is the recipe's mats for one craft at their AH price, else their vendor price"] = function(harness)
        local addon = setup(harness)
        local matPrice = prices({ [STEEL] = 500, [COAL] = 100 }, { [COAL] = 50 })
        local costs = addon.Model.CraftCosts(addon.Store, matPrice)
        harness.equal(costs.plain(9000), 2 * 500 + 3 * 100, "the AH price first, even when a vendor is cheaper")
        local vendorOnly = addon.Model.CraftCosts(addon.Store, prices({ [STEEL] = 500 }, { [COAL] = 50 }))
        harness.equal(vendorOnly.plain(9000), 2 * 500 + 3 * 50, "no AH price: the vendor price")
        local unpriced = addon.Model.CraftCosts(addon.Store, prices({ [STEEL] = 500 }, {}))
        harness.equal(unpriced.plain(9000), nil, "one mat without any price: no craft cost")
        harness.equal(costs.plain(424242), nil, "a recipe the catalog does not know")
    end,

    ["craft costs: best cost crafts a mat from its own mats when that is cheaper, down to the lowest level"] = function(harness)
        local addon = setup(harness)
        -- steel 500 at the AH; bar 300 or ore 100; coal 100 -> steel crafted = 100 + 100 = 200
        local costs = addon.Model.CraftCosts(addon.Store, prices({ [STEEL] = 500, [BAR] = 300, [ORE] = 100, [COAL] = 100 }))
        harness.equal(costs.bestItem(BAR), 100, "the bar from ore")
        harness.equal(costs.bestItem(STEEL), 200, "the steel from bar (from ore) and coal")
        harness.equal(costs.best(9000), 2 * 200 + 3 * 100)
        harness.equal(costs.plain(9000), 2 * 500 + 3 * 100, "the craft cost stays at the AH price of the recipe's own mats")
        local cheapSteel = addon.Model.CraftCosts(addon.Store, prices({ [STEEL] = 150, [BAR] = 300, [ORE] = 100, [COAL] = 100 }))
        harness.equal(cheapSteel.bestItem(STEEL), 150, "buying is cheaper: bought")
    end,

    ["craft costs: best cost uses the cheapest buy price and the cheapest of several recipes"] = function(harness)
        local addon = setup(harness)
        local costs = addon.Model.CraftCosts(addon.Store, prices({ [CLOTH] = 10, [THREAD] = 20 }, { [THREAD] = 5 }))
        harness.equal(costs.bestItem(THREAD), 5, "the vendor is cheaper than the AH")
        harness.equal(costs.bestItem(BOLT), 45, "9 thread (45) beats 5 cloth (50)")
        harness.equal(costs.best(3873), 45 + 5)
        local noBuy = addon.Model.CraftCosts(addon.Store, prices({ [CLOTH] = 10 }))
        harness.equal(noBuy.bestItem(BOLT), 50, "the bolt has no price of its own and the thread none: cloth")
        harness.equal(noBuy.best(3873), nil, "the thread has no price and nothing makes it")
    end,

    ["craft costs: what I hold is never counted"] = function(harness)
        local addon = setup(harness)
        addon.Store.PutCharacter(harness.character("Me-R", 1, { 9000 }))
        local rows = addon.Model.BuildRecipeRows(addon.Store, { text = "" }, nil,
            { matPrice = prices({ [STEEL] = 500, [COAL] = 100, [BAR] = 300, [ORE] = 100 }),
              auctionPrice = function(itemID) return itemID == 9001 and 2000 or nil end,
              heldCount = function() error("held counts are not used") end })
        harness.equal(#rows, 1)
        harness.equal(rows[1].craftCost, 1300); harness.equal(rows[1].bestCost, 700)
        harness.equal(rows[1].flip, 700); harness.equal(rows[1].bestFlip, 1300)
    end,

    ["craft costs: flips are blank without an item price and negative when the mats cost more"] = function(harness)
        local addon = setup(harness)
        addon.Store.PutCharacter(harness.character("Me-R", 1, { 9000, 3873 }))
        local rows = addon.Model.BuildRecipeRows(addon.Store, { text = "" }, nil,
            { matPrice = prices({ [STEEL] = 500, [COAL] = 100, [CLOTH] = 10, [THREAD] = 20 }),
              auctionPrice = function(itemID) return itemID == 9001 and 1000 or nil end })
        local byRecipe = {}
        for _, row in ipairs(rows) do byRecipe[row.recipeID] = row end
        harness.equal(byRecipe[9000].flip, -300); harness.equal(byRecipe[9000].bestFlip, -300)
        harness.equal(byRecipe[3873].craftCost, nil, "the bolt has no price: no craft cost")
        harness.equal(byRecipe[3873].bestCost, 70, "the bolt from cloth (50) plus thread (20)")
        harness.equal(byRecipe[3873].flip, nil, "no price for the shirt"); harness.equal(byRecipe[3873].bestFlip, nil)
    end,

    ["craft costs: without a price source nothing is worked out"] = function(harness)
        local addon = setup(harness)
        addon.Store.PutCharacter(harness.character("Me-R", 1, { 9000 }))
        local rows = addon.Model.BuildRecipeRows(addon.Store, { text = "" }, nil, { auctionPrice = function() return 2000 end })
        harness.equal(rows[1].craftCost, nil); harness.equal(rows[1].bestCost, nil)
        harness.equal(rows[1].flip, nil); harness.equal(rows[1].bestFlip, nil)
    end,

    ["craft costs: loops and a recipe that uses its own item end with the buy price"] = function(harness)
        local A, B = 500, 501
        local addon = setup(harness, {
            [1] = { produces = A, reagents = { { itemID = B, count = 1 } } },
            [2] = { produces = B, reagents = { { itemID = A, count = 1 } } },
            [3] = { produces = 502, reagents = { { itemID = 502, count = 1 }, { itemID = A, count = 2 } } },
        })
        local costs = addon.Model.CraftCosts(addon.Store, prices({ [A] = 100, [B] = 30, [502] = 7 }))
        harness.equal(costs.bestItem(A), 30, "A from B")
        harness.equal(costs.bestItem(B), 30, "B is bought (crafting it from A ends at A's own buy price)")
        harness.equal(costs.best(3), 7 + 2 * 30, "its own item counts with its buy price")
        local unpriced = addon.Model.CraftCosts(addon.Store, prices({}))
        harness.equal(unpriced.bestItem(A), nil, "a loop without any price has no cost")
    end,

    ["craft costs: a bad reagent count makes the recipe unusable"] = function(harness)
        for _, count in ipairs({ 0, 1.5, 5000, "2", -1 }) do
            local addon = setup(harness, {
                [1] = { produces = 600, reagents = { { itemID = 601, count = count }, { itemID = 602, count = 1 } } },
                [2] = { produces = 700, reagents = { { itemID = 600, count = 1 } } },
            })
            local costs = addon.Model.CraftCosts(addon.Store, prices({ [600] = 900, [601] = 1, [602] = 1 }))
            harness.equal(costs.plain(1), nil, "count " .. tostring(count))
            harness.equal(costs.best(1), nil, "count " .. tostring(count))
            harness.equal(costs.bestItem(600), 900, "count " .. tostring(count) .. ": 600 is only bought")
        end
        local addon = setup(harness, { [1] = { produces = 600, reagents = { { itemID = "x", count = 1 } } } })
        harness.equal(addon.Model.CraftCosts(addon.Store, prices({})).plain(1), nil, "a reagent without an item id")
    end,

    ["craft costs: the breakdown stops after six levels"] = function(harness)
        -- item 800 + n is made from one 800 + n + 1; only the bottom item 810 is cheap
        local catalog = {}
        for level = 0, 9 do catalog[100 + level] = { produces = 800 + level, reagents = { { itemID = 800 + level + 1, count = 1 } } } end
        local addon = setup(harness, catalog)
        local ah = { [810] = 1 }
        for level = 0, 9 do ah[800 + level] = 1000 - level end
        local costs = addon.Model.CraftCosts(addon.Store, prices(ah))
        harness.equal(costs.best(100), 994, "six levels under the recipe: 806 is bought, the cheap bottom is not reached")
        harness.equal(costs.plain(100), 999)
    end,

    ["craft costs: each item's price is asked once per calculator, whatever the number of recipes"] = function(harness)
        local catalog, shared = {}, { 900, 901, 902, 903, 904 }
        for recipeID = 1, 3000 do
            catalog[recipeID] = { produces = 10000 + recipeID, reagents = {
                { itemID = shared[recipeID % 5 + 1], count = 2 }, { itemID = shared[(recipeID + 1) % 5 + 1], count = 1 },
                { itemID = 10000 + (recipeID % 50) + 1, count = 1 } } }
        end
        local addon = setup(harness, catalog)
        local ah = {}
        for itemID = 900, 904 do ah[itemID] = 10 end
        for recipeID = 1, 3000 do ah[10000 + recipeID] = 100 end
        local matPrice, calls = prices(ah)
        local costs = addon.Model.CraftCosts(addon.Store, matPrice)
        local started = os.clock()
        for recipeID = 1, 3000 do costs.plain(recipeID); costs.best(recipeID) end
        local elapsed = os.clock() - started
        local distinct, most = 0, 0
        for _, count in pairs(calls) do distinct = distinct + 1; most = math.max(most, count) end
        harness.equal(most, 1, "every price asked once")
        harness.truthy(distinct <= 3000 + 5, "only items that occur: " .. distinct)
        harness.truthy(elapsed < 0.5, ("3000 recipes in %.3f s"):format(elapsed))
    end,

    ["craft price option: off or without Auctionator the four columns are not in the table, the menu or the sort"] = function(harness)
        local addon = harness.addon()
        local RecipeTable = addon.RecipeTable
        local keys = { "craftCost", "bestCost", "flip", "bestFlip" }
        local function shownKeys(ui)
            local shown = {}
            for _, column in ipairs(RecipeTable.VisibleColumns(ui)) do shown[column.key] = true end
            return shown
        end
        local function inList(list, key)
            for _, listKey in ipairs(list) do if listKey == key then return true end end
            return false
        end
        local ui = { recipeColumns = { bestFlip = true }, recipeSort = { key = "bestFlip", descending = true } }
        -- no Auctionator (tests have no Api): the option counts as off
        harness.equal(RecipeTable.CraftPricesOn(ui), false)
        harness.equal(RecipeTable.CraftPricesSetting(ui), true, "the stored option itself is on")
        for _, key in ipairs(keys) do
            harness.equal(shownKeys(ui)[key], nil, key .. " not shown")
            harness.equal(inList(RecipeTable.MenuKeys(ui), key), false, key .. " not in the menu")
            harness.equal(inList(RecipeTable.SortKeys(ui), key), false, key .. " not a sort key")
        end
        harness.equal(RecipeTable.GetSort(ui).key, "itemLevel", "a saved sort on Best flip falls back to the default")
        harness.equal(#RecipeTable.MenuKeys(ui), 7, "the other optional columns stay")

        RecipeTable.AuctionPricesAvailable = function() return true end
        harness.equal(RecipeTable.CraftPricesOn(ui), true, "on by default with Auctionator")
        for _, key in ipairs(keys) do
            harness.equal(shownKeys(ui)[key], true, key .. " shown")
            harness.equal(inList(RecipeTable.MenuKeys(ui), key), true, key .. " in the menu")
        end
        harness.equal(RecipeTable.GetSort(ui).key, "bestFlip", "the saved sort is used again")
        RecipeTable.SetColumn(ui, "flip", false)
        harness.equal(shownKeys(ui).flip, nil, "each column can still be switched off")

        RecipeTable.SetCraftPrices(ui, false)
        harness.equal(ui.craftPrices, false)
        harness.equal(RecipeTable.CraftPricesOn(ui), false)
        harness.equal(shownKeys(ui).bestCost, nil)
        harness.equal(RecipeTable.GetSort(ui).key, "itemLevel")
        RecipeTable.SetCraftPrices(ui, true)
        harness.equal(ui.craftPrices, nil, "on is the default: nothing stored")
        harness.equal(RecipeTable.CraftPricesOn({ craftPrices = "yes" }), true, "a garbage value counts as on")
        RecipeTable.SetCraftPrices(nil, false)   -- no settings table: nothing happens
    end,

    ["craft costs: rows sort by flip with negatives below zero and blanks last"] = function(harness)
        local RecipeTable = harness.addon().RecipeTable
        RecipeTable.AuctionPricesAvailable = function() return true end
        local rows = { { name = "a", recipeID = 1, flip = -5 }, { name = "b", recipeID = 2 }, { name = "c", recipeID = 3, flip = 40 },
            { name = "d", recipeID = 4, flip = 0 } }
        RecipeTable.Sort(rows, { key = "flip", descending = true })
        harness.equal(rows[1].name .. rows[2].name .. rows[3].name .. rows[4].name, "cdab")
        RecipeTable.Sort(rows, { key = "flip", descending = false })
        harness.equal(rows[1].name .. rows[2].name .. rows[3].name .. rows[4].name, "adcb")
    end,

    ["signed money text: green plus from zero up, red minus below"] = function(harness)
        local Model = harness.addon().Model
        harness.equal(Model.SignedMoneyText(10203), "|cff33ff33+" .. Model.MoneyText(10203) .. "|r")
        harness.equal(Model.SignedMoneyText(0), "|cff33ff33+" .. Model.MoneyText(0) .. "|r")
        harness.equal(Model.SignedMoneyText(-250), "|cffff5555-" .. Model.MoneyText(250) .. "|r")
    end,
}
