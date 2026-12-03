-- The reagent cost tree of the Recipes tab: lines for the quantity, broken down on request, what I hold used once,
-- lines under a reagent held in full shown but not counted, prices per line and the totals.

local SHIRT, BOLT, CLOTH, THREAD, BAR, ORE, COAL, STEEL = 10034, 4339, 4338, 14341, 3575, 2772, 3857, 3859

local function setup(harness)
    local addon = harness.addon()
    addon.Store.PutCatalog({
        [3873] = { name = "Shirt", produces = SHIRT, reagents = { { itemID = BOLT, count = 1 }, { itemID = THREAD, count = 1 } } },
        [3865] = { name = "Bolt of Mageweave", produces = BOLT, reagents = { { itemID = CLOTH, count = 5 } } },
        [3800] = { name = "Other Bolt", produces = BOLT, reagents = { { itemID = THREAD, count = 9 } } },
        [3307] = { name = "Iron Bar", produces = BAR, reagents = { { itemID = ORE, count = 1 } } },
        [3569] = { name = "Steel Bar", produces = STEEL, reagents = { { itemID = BAR, count = 1 }, { itemID = COAL, count = 1 } } },
        [9000] = { name = "Steel Thing", produces = 9001, reagents = { { itemID = STEEL, count = 2 }, { itemID = COAL, count = 3 } } },
    })
    return addon
end

local function byKey(tree)
    local lines = {}
    for _, line in ipairs(tree.lines) do lines[line.key] = line end
    return lines
end

local function order(tree)
    local keys = {}
    for _, line in ipairs(tree.lines) do keys[#keys + 1] = line.key .. "=" .. line.need end
    return table.concat(keys, " ")
end

return {
    ["reagent tree: the recipe's reagents for the quantity, have/need from what I hold"] = function(harness)
        local addon = setup(harness)
        local held = { [BOLT] = 2 }
        local tree = addon.Model.ReagentTree(addon.Store, 3873, 3, nil, { heldCount = function(itemID) return held[itemID] or 0 end })
        harness.equal(tree.known, true)
        harness.equal(order(tree), BOLT .. "=3 " .. THREAD .. "=3")
        local lines = byKey(tree)
        harness.equal(lines[tostring(BOLT)].have, 2); harness.equal(lines[tostring(BOLT)].missing, 1)
        harness.equal(lines[tostring(BOLT)].expandable, true, "a known recipe makes the bolt")
        harness.equal(lines[tostring(THREAD)].expandable, false, "nobody makes the thread")
        harness.equal(tree.priced, false); harness.equal(tree.reagentValue, nil); harness.equal(tree.toBuy, 0)
        harness.equal(addon.Model.ReagentTree(addon.Store, 3873, 0).lines[1].need, 1, "quantity 0 counts as 1")
        harness.equal(addon.Model.ReagentTree(addon.Store, 3873, "x").lines[1].need, 1, "no number counts as 1")
    end,

    ["reagent tree: an opened line shows its reagents for what is missing; my recipe is preferred"] = function(harness)
        local addon = setup(harness)
        local held = { [BOLT] = 1, [CLOTH] = 4 }
        local tree = addon.Model.ReagentTree(addon.Store, 3873, 3, { [tostring(BOLT)] = true },
            { heldCount = function(itemID) return held[itemID] or 0 end })
        harness.equal(order(tree), BOLT .. "=3 " .. BOLT .. ">" .. THREAD .. "=18 " .. THREAD .. "=3",
            "without a known recipe the lowest id (3800) makes the bolt: 2 missing x 9 thread")
        addon.Store.PutCharacter(harness.character("Me-R", 1, { 3865 }))
        tree = addon.Model.ReagentTree(addon.Store, 3873, 3, { [tostring(BOLT)] = true },
            { heldCount = function(itemID) return held[itemID] or 0 end, me = "Me-R" })
        harness.equal(order(tree), BOLT .. "=3 " .. BOLT .. ">" .. CLOTH .. "=10 " .. THREAD .. "=3", "I know 3865: cloth")
        local cloth = byKey(tree)[BOLT .. ">" .. CLOTH]
        harness.equal(cloth.depth, 1); harness.equal(cloth.have, 4); harness.equal(cloth.missing, 6)
        harness.equal(byKey(tree)[tostring(BOLT)].expanded, true)
    end,

    ["reagent tree: what I hold is used once over all lines (RF2)"] = function(harness)
        local addon = setup(harness)
        local held = { [COAL] = 4 }
        -- 2 steel bars (each bar + coal) and 3 coal of its own: the steel line opened first takes 2 coal, the own line 2
        local tree = addon.Model.ReagentTree(addon.Store, 9000, 1, { [tostring(STEEL)] = true },
            { heldCount = function(itemID) return held[itemID] or 0 end })
        local lines = byKey(tree)
        harness.equal(lines[STEEL .. ">" .. COAL].have, 2)
        harness.equal(lines[tostring(COAL)].have, 2, "the rest of the coal")
        harness.equal(lines[tostring(COAL)].missing, 1)
    end,

    ["reagent tree: prices per line and the totals follow the choice"] = function(harness)
        local addon = setup(harness)
        local held = { [ORE] = 1 }
        local prices = { [STEEL] = 1000, [COAL] = 100, [BAR] = 300, [ORE] = 50, [9001] = 5000 }
        local options = { heldCount = function(itemID) return held[itemID] or 0 end, priceOf = function(itemID) return prices[itemID] end }
        local bought = addon.Model.ReagentTree(addon.Store, 9000, 1, nil, options)
        harness.equal(bought.toBuy, 2 * 1000 + 3 * 100, "buy the steel and the coal")
        harness.equal(bought.reagentValue, 2300); harness.equal(bought.itemValue, 5000); harness.equal(bought.produces, 9001)
        local opened = { [tostring(STEEL)] = true, [STEEL .. ">" .. BAR] = true }
        local crafted = addon.Model.ReagentTree(addon.Store, 9000, 1, opened, options)
        harness.equal(order(crafted), STEEL .. "=2 " .. STEEL .. ">" .. BAR .. "=2 " .. STEEL .. ">" .. BAR .. ">" .. ORE .. "=2 "
            .. STEEL .. ">" .. COAL .. "=2 " .. COAL .. "=3")
        local lines = byKey(crafted)
        harness.equal(lines[STEEL .. ">" .. BAR .. ">" .. ORE].value, 50, "one ore held, one bought")
        harness.equal(lines[STEEL .. ">" .. BAR].craftValue, 50); harness.equal(lines[STEEL .. ">" .. BAR].buyValue, 600)
        harness.equal(lines[tostring(STEEL)].craftValue, 50 + 200, "ore and coal for two bars")
        harness.equal(lines[tostring(STEEL)].value, 250); harness.equal(lines[tostring(STEEL)].buyValue, 2000)
        harness.equal(crafted.toBuy, 50 + 200 + 300, "the choice is cheaper")
        harness.equal(crafted.reagentValue, 2300, "the reagents' value does not depend on the choice")
    end,

    ["reagent tree: lines under a reagent held in full are shown, not counted"] = function(harness)
        local addon = setup(harness)
        local held = { [STEEL] = 2 }
        local tree = addon.Model.ReagentTree(addon.Store, 9000, 1, { [tostring(STEEL)] = true },
            { heldCount = function(itemID) return held[itemID] or 0 end, priceOf = function() return 10 end })
        local lines = byKey(tree)
        harness.equal(lines[STEEL .. ">" .. BAR].need, 2, "the full need")
        harness.equal(lines[STEEL .. ">" .. BAR].covered, true)
        harness.equal(lines[tostring(STEEL)].value, 0); harness.equal(lines[tostring(STEEL)].craftValue, 40)
        harness.equal(tree.toBuy, 30, "only the 3 coal of its own")
    end,

    ["reagent tree: missing prices are counted, not guessed"] = function(harness)
        local addon = setup(harness)
        local tree = addon.Model.ReagentTree(addon.Store, 9000, 1, { [tostring(STEEL)] = true },
            { priceOf = function(itemID) if itemID == COAL then return 100 end end })
        local lines = byKey(tree)
        harness.equal(lines[STEEL .. ">" .. BAR].value, nil)
        harness.equal(lines[tostring(STEEL)].craftValue, nil, "one part without a price")
        harness.equal(tree.unpriced, 1, "the bars"); harness.equal(tree.toBuy, 200 + 300)
        harness.equal(tree.reagentValue, nil); harness.equal(tree.itemValue, nil)
    end,

    ["reagent tree: a cycle ends, an unknown recipe has no lines, names are escaped (RF1, RF3, RF5)"] = function(harness)
        local addon = setup(harness)
        addon.Store.PutCatalog({
            [7001] = { name = "A", produces = 7101, reagents = { { itemID = 7102, count = 1 } } },
            [7002] = { name = "B", produces = 7102, reagents = { { itemID = 7101, count = 1 }, { itemID = 7103, count = 1 } } },
            [7003] = { name = "C", produces = 7103, reagents = { { itemID = 7102, count = 1 } } },
        })
        local opened = { ["7102"] = true, ["7102>7103"] = true }
        local tree = addon.Model.ReagentTree(addon.Store, 7001, 1, opened)
        harness.equal(order(tree), "7102=1 7102>7103=1", "7101 is the crafted item, 7102 is on the path")
        harness.equal(byKey(tree)["7102>7103"].expandable, false)
        local unknown = addon.Model.ReagentTree(addon.Store, 123456, 1)
        harness.equal(unknown.known, false); harness.equal(#unknown.lines, 0)
        local named = addon.Model.ReagentTree(addon.Store, 3873, 1, nil, { itemName = function() return "Bad|cffff0000Name" end })
        harness.equal(named.lines[1].name, "Bad||cffff0000Name", "the colour code is shown as text")
    end,
}
