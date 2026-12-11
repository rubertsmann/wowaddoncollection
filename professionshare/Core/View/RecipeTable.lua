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

------------------------------------------------------------------ filter bar

-- The Recipes tab filter bar, left to right: width of each control and the gap before it. My profession buttons sit at
-- the right end of the same row (PROFESSION_ICONS), so the bar ends before the leftmost of them.
---@type { key: string, width: number, gap: number }[]
RecipeTable.FILTER_BAR = {
    { key = "profession", width = 130, gap = 0 },
    { key = "category", width = 115, gap = 8 },
    { key = "players", width = 95, gap = 8 },
    { key = "search", width = 120, gap = 10 },
    { key = "show", width = 105, gap = 8 },
}
RecipeTable.PROFESSION_ICONS = { size = 24, gap = 4, maximum = 5, margin = 8 }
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

-- Left and right edge of every filter bar control and of the profession buttons ("icon1" is the rightmost) in a tab of
-- the given width.
---@param tabWidth number
---@param iconCount integer profession buttons shown (0 .. PROFESSION_ICONS.maximum)
---@return { key: string, left: number, right: number }[]
function RecipeTable.FilterBarLayout(tabWidth, iconCount)
    local layout, right = {}, 0
    for _, control in ipairs(RecipeTable.FILTER_BAR) do
        local left = right + control.gap
        right = left + control.width
        layout[#layout + 1] = { key = control.key, left = left, right = right }
    end
    local icons = RecipeTable.PROFESSION_ICONS
    local iconRight = tabWidth
    for iconIndex = 1, math.min(iconCount or 0, icons.maximum) do
        layout[#layout + 1] = { key = "icon" .. iconIndex, left = iconRight - icons.size, right = iconRight }
        iconRight = iconRight - icons.size - icons.gap
    end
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
