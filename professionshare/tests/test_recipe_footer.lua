-- The window footer (Core/View/RecipeTable.lua FooterLayout): the sync light at the left, my profession buttons right of
-- it, the hint after them; nothing overlaps, it fits the narrowest window, and the table keeps rows at the minimum height.

local function byKey(layout)
    local found = {}
    for _, rect in ipairs(layout) do found[rect.key] = rect end
    return found
end

return {
    ["footer: light, buttons and hint never overlap for 0..5 buttons, light on and off"] = function(harness)
        local RecipeTable = harness.addon().RecipeTable
        local footer, icons = RecipeTable.FOOTER, RecipeTable.PROFESSION_ICONS
        local footerWidth = RecipeTable.MINIMUM_WIDTH - RecipeTable.TAB_INSET - footer.right
        for _, lightShown in ipairs({ true, false }) do
            for iconCount = 0, icons.maximum do
                local layout = RecipeTable.FooterLayout(iconCount, lightShown)
                local found = byKey(layout)
                local label = ("%d buttons, light %s"):format(iconCount, tostring(lightShown))
                harness.equal(found.light ~= nil, lightShown, label .. ": light only when shown")
                for index = 2, #layout do
                    harness.truthy(layout[index].left >= layout[index - 1].right,
                        ("%s: %s does not touch %s"):format(label, layout[index].key, layout[index - 1].key))
                end
                if iconCount > 0 then
                    harness.equal(found.icon1.left, lightShown and footer.light + footer.lightGap or 0,
                        label .. ": first button right of the light, or at the left end without it")
                    harness.equal(found["icon" .. iconCount].right - found["icon" .. iconCount].left, 20, "buttons are 20 px")
                    -- the hint text ("<- CLICK HERE", about 150 px in the large font) still fits before the resize grip
                    harness.truthy(found.hint.left + 150 <= footerWidth, label .. ": the hint fits")
                else
                    harness.equal(found.hint, nil, label .. ": no hint without buttons")
                end
            end
        end
        harness.equal(#RecipeTable.FooterLayout(99, true), 1 + icons.maximum + 1, "at most 5 buttons")
    end,

    ["footer: the tabs end above it and the recipe table keeps rows at the minimum height"] = function(harness)
        local RecipeTable = harness.addon().RecipeTable
        local footer = RecipeTable.FOOTER
        harness.truthy(RecipeTable.TabBottomInset() >= footer.bottom + footer.height, "tabs end above the footer")
        harness.truthy(footer.light <= footer.height and RecipeTable.PROFESSION_ICONS.size <= footer.height,
            "light and buttons fit the footer's height")
        -- the table starts 36 (tab top) + 54 (filter row and header) below the window top
        local tableHeight = RecipeTable.MINIMUM_HEIGHT - 36 - 54 - RecipeTable.TabBottomInset()
        harness.truthy(tableHeight >= 10 * 20, "at least ten 20 px rows stay visible")
    end,
}
