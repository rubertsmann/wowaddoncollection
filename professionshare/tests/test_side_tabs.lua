-- The window's side flaps (Core/View/RecipeTable.lua SideTabLayout): tabs top to bottom, a wider gap before the
-- actions, nothing overlaps, and every flap fits beside the window at its minimum height.

local ALL_TABS = { "recipes", "orders", "mail", "available", "quests", "feedback", "debug" }
local ACTIONS = { "options", "changelog" }

local function checkNoOverlap(harness, layout, windowHeight)
    for index, flap in ipairs(layout) do
        harness.truthy(flap.top >= 4, flap.key .. " starts inside the window's top edge")
        harness.truthy(flap.bottom <= windowHeight - 4, flap.key .. " ends 4 px above the window's bottom edge")
        local nextFlap = layout[index + 1]
        if nextFlap then
            harness.truthy(nextFlap.top - flap.bottom >= 2, flap.key .. " and " .. nextFlap.key .. " keep 2 px apart")
        end
    end
end

return {
    ["side tabs: every tab count with Options and the change log fits at the minimum window height"] = function(harness)
        local RecipeTable = harness.addon().RecipeTable
        for tabCount = 4, #ALL_TABS do
            local tabKeys = {}
            for index = 1, tabCount do tabKeys[index] = ALL_TABS[index] end
            local layout = RecipeTable.SideTabLayout(tabKeys, ACTIONS)
            harness.equal(#layout, tabCount + #ACTIONS)
            checkNoOverlap(harness, layout, RecipeTable.MINIMUM_HEIGHT)
        end
    end,

    ["side tabs: a hidden tab leaves no gap and the actions sit below a wider gap"] = function(harness)
        local RecipeTable = harness.addon().RecipeTable
        local sideTabs = RecipeTable.SIDE_TABS
        local layout = RecipeTable.SideTabLayout({ "recipes", "orders", "mail", "available" }, { "options" })
        harness.equal(layout[1].top, sideTabs.top)
        harness.equal(layout[2].top - layout[1].bottom, sideTabs.gap, "tabs are evenly spaced")
        harness.equal(layout[4].key, "available")
        harness.equal(layout[5].kind, "action")
        harness.equal(layout[5].top - layout[4].bottom, sideTabs.actionGap, "the actions are set apart from the tabs")
        harness.truthy(sideTabs.actionGap > sideTabs.gap)
    end,

    ["side tabs: actions alone start at the top, empty input gives no flaps"] = function(harness)
        local RecipeTable = harness.addon().RecipeTable
        local layout = RecipeTable.SideTabLayout({}, { "options", "changelog" })
        harness.equal(layout[1].top, RecipeTable.SIDE_TABS.top)
        harness.equal(layout[2].top - layout[1].bottom, RecipeTable.SIDE_TABS.gap)
        harness.equal(#RecipeTable.SideTabLayout(nil, nil), 0)
    end,
}
