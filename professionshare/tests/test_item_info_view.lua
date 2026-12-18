-- The shared item menu and the item info panel, pure part (Core/View/ItemInfoView.lua): which entries a row's menu
-- has, which item and recipe a click target means, the panel rows from a merge, and cells that never overlap.
local BIG = 1700000000
local RECIPE, PRODUCT = 3915, 4344

local function fresh(harness)
    local addon = harness.addon({ now = BIG })
    addon.Store.db.me = "Me-R"
    return addon
end

local function keys(menu)
    local list = {}
    for index, entry in ipairs(menu.entries) do list[index] = entry.key .. (entry.enabled and "" or "-") end
    return table.concat(list, ",")
end

return {
    ["item menu: More info everywhere, recipe entries only with a recipe (quest lines keep them greyed)"] = function(harness)
        local View = fresh(harness).ItemInfoView
        harness.equal(keys(View.Menu({ itemID = 1 }, true)), "info", "no recipe: More info only")
        harness.equal(keys(View.Menu({ itemID = 1, recipeID = RECIPE }, false)), "info,order")
        harness.equal(keys(View.Menu({ itemID = 1, recipeID = RECIPE }, true)), "info,order,buyItem,buyMats")
        harness.equal(keys(View.Menu({ itemID = 1 }, true, true)), "info,order-,buyItem-,buyMats-", "quest lines: greyed")
        harness.equal(keys(View.Menu({ recipeID = RECIPE }, false)), "info-,order", "a recipe without an item: no More info")
        harness.equal(View.Menu({ itemID = 1, quantity = 500 }, false).quantity, 99)
        harness.equal(View.Menu({ itemID = 1, quantity = -3 }, false).quantity, 1)
        harness.equal(View.Menu(nil, false).entries[1].enabled, false)
    end,

    ["item menu: a recipe row means its crafted item, an item row its known recipe"] = function(harness)
        local addon = fresh(harness)
        local View = addon.ItemInfoView
        harness.equal(View.MenuTarget(nil), nil); harness.equal(View.MenuTarget({}), nil)
        local target = View.MenuTarget({ itemID = 7 })
        harness.equal(target.itemID, 7); harness.equal(target.recipeID, nil)
        addon.Store.db.catalog[RECIPE] = { produces = PRODUCT, reagents = {} }
        target = View.MenuTarget({ recipeID = RECIPE })
        harness.equal(target.itemID, PRODUCT); harness.equal(target.recipeID, RECIPE)
        harness.equal(View.MenuTarget({ recipeID = 99 }).itemID, nil, "unknown recipe: no item, the recipe stays")
    end,

    ["item info: rows per group, badges and extra column, disagreements last, empty text"] = function(harness)
        local addon = fresh(harness)
        local View = addon.ItemInfoView
        local rows = View.Rows(nil)
        harness.equal(#rows, 1); harness.equal(rows[1].kind, "empty"); harness.equal(rows[1].text, "No source known yet")
        harness.equal(View.Rows({ empty = true, groups = {}, mismatches = {} })[1].kind, "empty")
        rows = View.Rows({ empty = false, mismatches = { "odd" }, groups = {
            { key = "drops", lines = { { kind = "drop", text = "A", badge = "D+F", count = 3, chance = 12.5 },
                { kind = "drop", text = "B", badge = "D", chance = 2.4 } } },
            { key = "crafters", lines = { { kind = "crafter", text = "C", badge = "F", skill = 300, online = true } } } } })
        local kinds = {}
        for index, row in ipairs(rows) do kinds[index] = row.kind end
        harness.equal(table.concat(kinds, ","), "header,line,line,header,line,mismatchHeader,mismatch")
        harness.equal(rows[1].text, "Drops"); harness.equal(rows[4].text, "Crafted by")
        harness.equal(rows[2].extra, "x3  12%"); harness.equal(rows[3].extra, "2.4%"); harness.equal(rows[5].extra, "300")
        harness.equal(rows[2].badge, "D+F")
        harness.truthy(View.BadgeTooltip("D")); harness.truthy(View.BadgeTooltip("F")); harness.truthy(View.BadgeTooltip("D+F"))
        harness.equal(View.BadgeTooltip(nil), nil)
    end,

    ["item info: badge, text, map and extra cells never overlap and stay inside the list"] = function(harness)
        local View = fresh(harness).ItemInfoView
        for _, width in ipairs({ 376, 300, 200, 120, 60 }) do
            local cells = View.Cells(width)
            local order = { cells.badge, cells.text, cells.map, cells.extra }
            for index = 2, #order do
                harness.truthy(order[index - 1].left + order[index - 1].width <= order[index].left,
                    ("width %d: cell %d overlaps cell %d"):format(width, index - 1, index))
            end
            harness.truthy(cells.extra.left + cells.extra.width <= width, "inside the list at " .. width)
            for _, cell in ipairs(order) do harness.truthy(cell.width >= 0) end
        end
        harness.truthy(View.Cells(376).text.width > 200, "the text gets the room at the panel's width")
    end,
}
