local addonName, addon = ...

-- The Recipes tab as a table. Pure (no frames): its column definition (ColumnTable), the item-quality colour of a
-- name and the saved window size.
-- Settings live in the SavedVariables `ui` table (local to this account, never sent): every read is validated and falls
-- back to the default, so a corrupted or future value can never break the window.
---@class RecipeTableModule
local RecipeTable = {}
addon.RecipeTable = RecipeTable

local Text = addon.Text

---@alias RecipeColumnKey "name"|"itemLevel"|"requiredLevel"|"profession"|"skill"|"category"|"auctionPrice"|"vendorPrice"|"craftCost"|"bestCost"|"flip"|"bestFlip"
---@alias RecipeColumn TableColumn
---@alias RecipeSort TableSort
---@alias RecipeCell TableCell

-- Auctionator's prices can be read (Api loads after this file; tests replace it)
---@return boolean
function RecipeTable.AuctionPricesAvailable()
    return addon.Api ~= nil and addon.Api.HasAuctionPrices() == true
end

-- The craft price option (`ui.craftPrices`, account-wide, on unless switched off) and Auctionator prices: only then are
-- craft costs worked out and their columns in the table.
---@param interfaceSettings table|nil
---@return boolean
function RecipeTable.CraftPricesOn(interfaceSettings)
    if not RecipeTable.AuctionPricesAvailable() then return false end
    return not (type(interfaceSettings) == "table" and interfaceSettings.craftPrices == false)
end

---@param interfaceSettings table|nil
---@return boolean the option as stored (on unless switched off), whether Auctionator is there or not
function RecipeTable.CraftPricesSetting(interfaceSettings)
    return not (type(interfaceSettings) == "table" and interfaceSettings.craftPrices == false)
end

---@param interfaceSettings table|nil
---@param on boolean
function RecipeTable.SetCraftPrices(interfaceSettings, on)
    if type(interfaceSettings) ~= "table" then return end
    if on then interfaceSettings.craftPrices = nil else interfaceSettings.craftPrices = false end
end

-- columns, settings, layout and sort come from ColumnTable; "name" is always shown, the others are optional
do
    local function craftPrices(interfaceSettings) return RecipeTable.CraftPricesOn(interfaceSettings) end
    local definition = addon.ColumnTable.New({
        columns = {
            { key = "name", width = nil, numeric = false, justify = "LEFT", field = "name", label = function() return RecipeTable.NameHeader() end },
            { key = "itemLevel", width = 58, numeric = true, justify = "RIGHT", field = "itemLevel", label = function() return Text["Item level"] end },
            { key = "requiredLevel", width = 58, numeric = true, justify = "RIGHT", field = "requiredLevel", label = function() return Text["Req. level"] end },
            { key = "profession", width = 104, numeric = false, justify = "LEFT", field = "profession", label = function() return Text["Profession"] end },
            { key = "skill", width = 44, numeric = true, justify = "RIGHT", field = "skill", label = function() return Text["Skill"] end },
            { key = "category", width = 104, numeric = false, justify = "LEFT", field = "categoryLabel", label = function() return Text["Category"] end },
            { key = "auctionPrice", width = 80, numeric = true, justify = "RIGHT", field = "auctionPrice", label = function() return Text["AH price"] end },
            { key = "vendorPrice", width = 72, numeric = true, justify = "RIGHT", field = "vendorPrice", label = function() return Text["Vendor price"] end },
            { key = "craftCost", width = 80, numeric = true, justify = "RIGHT", field = "craftCost", label = function() return Text["Craft cost"] end, available = craftPrices },
            { key = "bestCost", width = 80, numeric = true, justify = "RIGHT", field = "bestCost", label = function() return Text["Best cost"] end, available = craftPrices },
            { key = "flip", width = 84, numeric = true, justify = "RIGHT", field = "flip", label = function() return Text["Flip"] end, available = craftPrices },
            { key = "bestFlip", width = 84, numeric = true, justify = "RIGHT", field = "bestFlip", label = function() return Text["Best flip"] end, available = craftPrices },
        },
        columnsSetting = "recipeColumns", sortSetting = "recipeSort",
        defaultSort = { key = "itemLevel", descending = true }, idField = "recipeID",
    })
    for fieldName, value in pairs(definition) do RecipeTable[fieldName] = value end
end
RecipeTable.MINIMUM_WIDTH, RecipeTable.MINIMUM_HEIGHT = 780, 520

------------------------------------------------------------------ side flaps

-- The window's tabs and its actions (Options, change log) as square icon flaps outside its right edge, like the
-- spellbook's skill line tabs: tabs from the top, then a wider gap, then the actions. `size` is the flap edge, `outside`
-- how far a flap reaches past the window's right edge (the clamp inset).
RecipeTable.SIDE_TABS = { size = 32, gap = 12, top = 36, actionGap = 28, outside = 34 }

-- Top and bottom of every flap, in pixels below the window's top edge, for the shown tabs and the actions in order.
---@param tabKeys string[] shown tabs, top to bottom (a hidden tab is left out, so it leaves no gap)
---@param actionKeys string[] actions below the tabs
---@return { key: string, kind: "tab"|"action", top: number, bottom: number }[]
function RecipeTable.SideTabLayout(tabKeys, actionKeys)
    local sideTabs, layout, top = RecipeTable.SIDE_TABS, {}, RecipeTable.SIDE_TABS.top
    for index, tabKey in ipairs(tabKeys or {}) do
        if index > 1 then top = top + sideTabs.gap end
        layout[#layout + 1] = { key = tabKey, kind = "tab", top = top, bottom = top + sideTabs.size }
        top = top + sideTabs.size
    end
    for index, actionKey in ipairs(actionKeys or {}) do
        top = top + ((index == 1 and #layout > 0) and sideTabs.actionGap or (index > 1 and sideTabs.gap or 0))
        layout[#layout + 1] = { key = actionKey, kind = "action", top = top, bottom = top + sideTabs.size }
        top = top + sideTabs.size
    end
    return layout
end

------------------------------------------------------------------ filter bar

-- The Recipes tab filter bar, left to right: width of each control and the gap before it. The search box is wide enough
-- for its placeholder hint ("fulltext search") in every language.
---@type { key: string, width: number, gap: number }[]
RecipeTable.FILTER_BAR = {
    { key = "search", width = 245, gap = 0 },
    { key = "profession", width = 130, gap = 10 },
    { key = "category", width = 115, gap = 8 },
    { key = "players", width = 95, gap = 8 },
    { key = "show", width = 105, gap = 8 },
}
-- The tab frame is inset 12 px on each side of the window.
RecipeTable.TAB_INSET = 12

---@param key string
---@return { key: string, width: number, gap: number }|nil
function RecipeTable.FilterBarControl(key)
    for _, control in ipairs(RecipeTable.FILTER_BAR) do
        if control.key == key then return control end
    end
    return nil
end

-- Left and right edge of every filter bar control.
---@return { key: string, left: number, right: number }[]
function RecipeTable.FilterBarLayout()
    local layout, right = {}, 0
    for _, control in ipairs(RecipeTable.FILTER_BAR) do
        local left = right + control.gap
        right = left + control.width
        layout[#layout + 1] = { key = control.key, left = left, right = right }
    end
    return layout
end

------------------------------------------------------------------ footer

-- A strip along the window's bottom edge, below every tab: the sync status light at its left end, on the Recipes tab my
-- profession buttons right of it and, while every profession is at 0, the "<- CLICK HERE" hint right of those.
-- `bottom` is its distance from the window's bottom edge, `gap` the space between it and the tab above, `right` the
-- room kept free at its right end for the resize grip.
RecipeTable.FOOTER = { bottom = 8, height = 20, gap = 6, right = 24, light = 16, lightGap = 8, hintGap = 10 }
RecipeTable.PROFESSION_ICONS = { size = 20, gap = 4, maximum = 5 }

-- How far every tab ends above the window's bottom edge.
---@return number
function RecipeTable.TabBottomInset()
    local footer = RecipeTable.FOOTER
    return footer.bottom + footer.height + footer.gap
end

-- Left and right edge (pixels from the footer's left end) of the light, of every profession button ("icon1" leftmost)
-- and where the hint starts ("hint", right = left: its width is the text's).
---@param iconCount integer profession buttons shown (0 .. PROFESSION_ICONS.maximum)
---@param lightShown boolean
---@return { key: string, left: number, right: number }[]
function RecipeTable.FooterLayout(iconCount, lightShown)
    local footer, icons, layout, right = RecipeTable.FOOTER, RecipeTable.PROFESSION_ICONS, {}, 0
    if lightShown then
        layout[1] = { key = "light", left = 0, right = footer.light }
        right = footer.light + footer.lightGap
    end
    local count = math.max(0, math.min(iconCount or 0, icons.maximum))
    for iconIndex = 1, count do
        local left = right + (iconIndex > 1 and icons.gap or 0)
        layout[#layout + 1] = { key = "icon" .. iconIndex, left = left, right = left + icons.size }
        right = left + icons.size
    end
    if count > 0 then layout[#layout + 1] = { key = "hint", left = right + footer.hintGap, right = right + footer.hintGap } end
    return layout
end

------------------------------------------------------------------ name header

-- The Name column header carries the number of shown recipes, e.g. "Name (12)"; nil before the first refresh.
---@type integer|nil
RecipeTable.shownCount = nil

---@return string
function RecipeTable.NameHeader()
    local count = RecipeTable.shownCount
    if type(count) ~= "number" then return addon.Text["Name"] end
    return addon.Locale.Format(addon.Text["Name ({n})"], { n = count })
end

------------------------------------------------------------------ window size

---@param value any
---@return boolean
local function isSize(value) return type(value) == "number" and value == value and value > 0 and value < 100000 end

-- the saved window size clamped to [minimum, screen]; nil when nothing (valid) is saved
---@param interfaceSettings table|nil
---@param screenWidth number
---@param screenHeight number
---@return number|nil width
---@return number|nil height
function RecipeTable.WindowSize(interfaceSettings, screenWidth, screenHeight)
    local storedSize = type(interfaceSettings) == "table" and type(interfaceSettings.windowSize) == "table"
        and interfaceSettings.windowSize or nil
    if not storedSize or not isSize(storedSize.width) or not isSize(storedSize.height) then return nil end
    local function clamp(value, minimum, maximum)
        value = math.floor(value + 0.5)
        if maximum and maximum >= minimum and value > maximum then value = maximum end
        return math.max(minimum, value)
    end
    return clamp(storedSize.width, RecipeTable.MINIMUM_WIDTH, screenWidth),
        clamp(storedSize.height, RecipeTable.MINIMUM_HEIGHT, screenHeight)
end

---@param interfaceSettings table|nil
---@param width number
---@param height number
function RecipeTable.SetWindowSize(interfaceSettings, width, height)
    if type(interfaceSettings) ~= "table" or not isSize(width) or not isSize(height) then return end
    interfaceSettings.windowSize = { width = width, height = height }
end

------------------------------------------------------------------ colour

-- the usual item quality colours (poor .. heirloom), used when the client offers none
---@type table<integer, string>
local QUALITY_HEX = { [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000",
    [6] = "e6cc80", [7] = "00ccff" }

---@param quality any
---@return string|nil "rrggbb"
function RecipeTable.QualityHex(quality) return QUALITY_HEX[quality] end

-- `text` must already be escaped (Model); the colour code wraps it
---@param text string
---@param hex string|nil
---@return string
function RecipeTable.Coloured(text, hex)
    if type(hex) ~= "string" or not hex:match("^%x%x%x%x%x%x$") then return text end
    return "|cff" .. hex .. text .. "|r"
end
