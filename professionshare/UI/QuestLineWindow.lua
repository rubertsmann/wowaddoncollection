local addonName, addon = ...

-- One quest line in a movable window: a class and a faction picker, then one scroll list with a collapsible header per
-- quest (step, state, name, items ready, rewards) and, under an open one, where it starts and ends and the items it
-- asks for (my count, how it is got, who in the guild crafts or holds it). Opened from the Quests tab. The rows and
-- their cells come from Core/View/QuestLineView.lua (pure; its layout has an overlap test).
---@class QuestLineWindowModule
local QuestLineWindow = {}
addon.QuestLineWindow = QuestLineWindow

local Text, Format = addon.Text, addon.Locale.Format
local Widgets = LibStub("LibGuildSync-1.0").Widgets

local WIDTH, HEIGHT = 600, 500
local LIST_WIDTH = WIDTH - 44                    -- inside the inset, left of the scroll bar
local LIST_TOP, LIST_BOTTOM = 60, 12
local REFRESH_DELAY = 0.3                        -- quest log and bag events come in bursts
local MAXIMUM_DETAIL_NAMES = 4
local QUESTION_MARK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local MAP_ICON = "Interface\\Icons\\INV_Misc_Map_01"
local CHECK_BOX = "Interface\\Buttons\\UI-CheckBox-Up"
local CHECK_MARK = "Interface\\Buttons\\UI-CheckBox-Check"
local MANUAL_COLOR = { 1, 0.6, 0.1 }             -- a tick box set by hand
local CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local STATE_ICONS = { done = "Interface\\RaidFrame\\ReadyCheck-Ready", log = "Interface\\GossipFrame\\ActiveQuestIcon",
    open = "Interface\\GossipFrame\\AvailableQuestIcon" }
local ROLE_ICONS = { giver = "Interface\\GossipFrame\\AvailableQuestIcon", ender = "Interface\\GossipFrame\\ActiveQuestIcon" }
local SOURCE_ICONS = { c = "Interface\\Icons\\Trade_BlackSmithing", v = "Interface\\GossipFrame\\VendorGossipIcon",
    d = "Interface\\Icons\\INV_Misc_Bag_10", o = "Interface\\Icons\\INV_Box_01", q = "Interface\\GossipFrame\\AvailableQuestIcon" }

---@type table|nil
local frame
---@class QuestLineWindowState
local state = {
    key = nil,                 ---@type string|nil the line shown
    viewer = {},               ---@type QuestLineViewer
    toggled = {},              ---@type table<string, table<integer, boolean>> per line and class/faction: quest -> open
    dirty = false,
}
---@type fun(shown: boolean)|nil
local onVisibilityChanged

---@return QuestLineLookups
local function lookups()
    local Api = addon.Api
    return { questName = Api.QuestName, questState = Api.QuestState, areaName = Api.AreaName,
        creatureName = Api.CreatureName, itemName = Api.ItemName, held = Api.ItemCount,
        lootPlaces = addon.Drops and addon.Drops.placeLookups or nil }
end

---@param classToken string|nil
---@return string
local function className(classToken)
    local names = type(LOCALIZED_CLASS_NAMES_MALE) == "table" and LOCALIZED_CLASS_NAMES_MALE or {}
    return names[classToken or ""] or tostring(classToken)
end

---@param side string|nil
---@return string
local function sideName(side)
    if side == "A" then return FACTION_ALLIANCE or "Alliance" end
    return FACTION_HORDE or "Horde"
end

---@return table<integer, boolean>
local function toggledForView()
    local viewKey = ("%s:%s:%s"):format(tostring(state.key), tostring(state.viewer.class), tostring(state.viewer.side))
    state.toggled[viewKey] = state.toggled[viewKey] or {}
    return state.toggled[viewKey]
end

------------------------------------------------------------------ rows

---@param parent table
---@param kind "quest"|"place"|"item"
---@return table
local function placeCells(parent, kind)
    local cells = {}
    for _, cellRect in ipairs(addon.QuestLineView.RowCells(kind, LIST_WIDTH)) do cells[cellRect.key] = cellRect end
    parent.cells = cells
    return cells
end

---@param region table
---@param cellRect QuestLineCell
local function putInCell(region, cellRect)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", cellRect.left, -cellRect.top)
    region:SetSize(cellRect.width, cellRect.height)
end

---@param owner table
---@param itemID integer
---@param extraLines? fun(tooltip: table)
local function showItemTooltip(owner, itemID, extraLines)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink("item:" .. itemID)
    if extraLines then extraLines(GameTooltip) end
    addon.ItemClicks.AddTooltipHint(GameTooltip, { itemID = itemID })
    GameTooltip:Show()
end

-- A small map icon button, unplaced (also the More info panel's).
---@param parent table
---@return table
function QuestLineWindow.NewMapButton(parent)
    local button = CreateFrame("Button", nil, parent)
    button.icon = button:CreateTexture(nil, "ARTWORK"); button.icon:SetAllPoints()
    button.icon:SetTexture(MAP_ICON)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return button
end

-- a small map icon button in a cell (quest, place and item rows)
---@param row table
---@param cellRect QuestLineCell
---@return table
local function createMapButton(row, cellRect)
    local button = QuestLineWindow.NewMapButton(row)
    putInCell(button, cellRect)
    return button
end

-- Opens the world map at a pin (QuestLineView.Pin, ItemSources' LootPin) with the game's map pin on it; one chat line
-- either way.
---@param pin QuestLinePin|LootPin
local function showPin(pin)
    local Api = addon.Api
    local mapID = pin.map or Api.MapForArea(pin.area)
    if not mapID then
        addon.Print(Format(Text["The world map does not know this zone: {place}"], { place = pin.text }))
        return
    end
    local pinned = Api.ShowOnMap(mapID, pin.x / 100, pin.y / 100)
    addon.Print(Format(pinned and Text["Map pin set: {place}"] or Text["On the map: {place}"], { place = pin.text }))
end

-- fills a map button: active with a pin, greyed out with the reason without one
---@param button table
---@param pin QuestLinePin|LootPin|nil
---@param title string
---@param emptyText? string the tooltip without a pin (default: no position known)
local function fillMapButton(button, pin, title, emptyText)
    button.icon:SetDesaturated(pin == nil)
    button.icon:SetAlpha(pin and 1 or 0.35)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 0.82, 0, 1, true)
        if pin then
            GameTooltip:AddLine(pin.text, 1, 1, 1, true)
            if type(pin.last) == "number" and pin.last > 0 then
                GameTooltip:AddLine(Format(Text["Last loot: {time}"], { time = Widgets.TimeAgo(pin.last, Text) }), 0.6, 0.8, 1)
            end
            GameTooltip:AddLine(Text["Click: show on the world map"], 0.5, 0.5, 0.5)
        else
            GameTooltip:AddLine(emptyText or Text["No position known for this place."], 0.6, 0.6, 0.6, true)
        end
        GameTooltip:Show()
    end)
    button:SetScript("OnClick", function() if pin then showPin(pin) end end)
end
QuestLineWindow.FillMapButton = fillMapButton

---@param list table
---@return table
local function createQuestRow(list)
    local row = CreateFrame("Button", nil, list.content)
    local hover = row:CreateTexture(nil, "HIGHLIGHT"); hover:SetAllPoints(); hover:SetColorTexture(1, 1, 1, 0.08)
    row.background = row:CreateTexture(nil, "BACKGROUND"); row.background:SetAllPoints(); row.background:SetColorTexture(1, 1, 1, 0.05)
    local cells = placeCells(row, "quest")
    row.toggle = row:CreateTexture(nil, "ARTWORK"); putInCell(row.toggle, cells.toggle)
    row.state = row:CreateTexture(nil, "ARTWORK"); putInCell(row.state, cells.state)
    row.label = Widgets.CreateFontString(row, "GameFontNormalSmall", "LEFT"); putInCell(row.label, cells.label)
    row.name = Widgets.CreateFontString(row, "GameFontNormal", "LEFT"); putInCell(row.name, cells.name)
    if row.name.SetWordWrap then row.name:SetWordWrap(false) end
    row.ready = Widgets.CreateFontString(row, "GameFontHighlightSmall", "RIGHT"); putInCell(row.ready, cells.ready)
    row.rewards = {}
    for slot = 1, addon.QuestLineView.LAYOUT.quest.rewardSlots do
        local button = CreateFrame("Button", nil, row)
        putInCell(button, cells["reward" .. slot])
        button.icon = button:CreateTexture(nil, "ARTWORK"); button.icon:SetAllPoints()
        button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.rewards[slot] = button
    end
    -- red question mark: what the game showed differs from the data (QuestCheck); a click opens the differences
    row.mark = CreateFrame("Button", nil, row)
    putInCell(row.mark, cells.mark)
    row.mark.icon = row.mark:CreateTexture(nil, "ARTWORK"); row.mark.icon:SetAllPoints()
    row.mark.icon:SetTexture(QUESTION_MARK_ICON)
    row.mark.icon:SetVertexColor(1, 0.15, 0.15)
    row.mark:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- tick box: done or not, as the game says or as set by hand (QuestProgress)
    row.check = CreateFrame("Button", nil, row)
    putInCell(row.check, cells.check)
    row.check.box = row.check:CreateTexture(nil, "ARTWORK"); row.check.box:SetAllPoints(); row.check.box:SetTexture(CHECK_BOX)
    row.check.mark = row.check:CreateTexture(nil, "OVERLAY"); row.check.mark:SetAllPoints(); row.check.mark:SetTexture(CHECK_MARK)
    row.check:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row.map = createMapButton(row, cells.map)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return row
end

---@param list table
---@return table
local function createPlaceRow(list)
    local row = CreateFrame("Frame", nil, list.content)
    local cells = placeCells(row, "place")
    row.icon = row:CreateTexture(nil, "ARTWORK"); putInCell(row.icon, cells.icon)
    row.text = Widgets.CreateFontString(row, "GameFontHighlightSmall", "LEFT"); putInCell(row.text, cells.text)
    if row.text.SetWordWrap then row.text:SetWordWrap(false) end
    row.map = createMapButton(row, cells.map)
    return row
end

---@param list table
---@return table
local function createItemRow(list)
    local row = CreateFrame("Button", nil, list.content)
    local hover = row:CreateTexture(nil, "HIGHLIGHT"); hover:SetAllPoints(); hover:SetColorTexture(1, 1, 1, 0.08)
    local cells = placeCells(row, "item")
    row.iconButton = CreateFrame("Button", nil, row); putInCell(row.iconButton, cells.icon)
    row.iconButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.icon = row.iconButton:CreateTexture(nil, "ARTWORK"); row.icon:SetAllPoints()
    row.iconButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row.name = Widgets.CreateFontString(row, "GameFontHighlight", "LEFT"); putInCell(row.name, cells.name)
    row.count = Widgets.CreateFontString(row, "GameFontHighlightSmall", "RIGHT"); putInCell(row.count, cells.count)
    row.sourceButton = CreateFrame("Button", nil, row); putInCell(row.sourceButton, cells.source)
    row.source = row.sourceButton:CreateTexture(nil, "ARTWORK"); row.source:SetAllPoints()
    row.sourceButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row.details = Widgets.CreateFontString(row, "GameFontDisableSmall", "LEFT"); putInCell(row.details, cells.details)
    row.map = createMapButton(row, cells.map)
    for _, fontString in ipairs({ row.name, row.details }) do
        if fontString.SetWordWrap then fontString:SetWordWrap(false) end
    end
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if row.RegisterForClicks then row:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    return row
end

local CREATE_ROW = { quest = createQuestRow, place = createPlaceRow, item = createItemRow }

---@param questRow QuestLineRow
---@return string
local function stateText(questRow)
    if questRow.state == "done" then return Text["Done"] end
    if questRow.state == "log" then return Text["In your quest log"] end
    if questRow.state == "open" then return Text["Not started"] end
    return Text["Quest state unknown"]
end

---@param state "done"|"log"|"open"|nil
---@return string
local function doneText(state)
    if state == "done" then return Text["done"] end
    if state == nil then return Text["unknown"] end
    return Text["not done"]
end

---@param row table
---@param questRow QuestLineRow
local function fillCheck(row, questRow)
    local done = questRow.state == "done"
    row.check.mark:SetShown(done)
    local red, green, blue = 1, 1, 1
    if questRow.manual then red, green, blue = MANUAL_COLOR[1], MANUAL_COLOR[2], MANUAL_COLOR[3] end
    row.check.box:SetVertexColor(red, green, blue)
    row.check.mark:SetVertexColor(red, green, blue)
    row.check:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(done and Text["Done"] or Text["Not done"], 1, 1, 1)
        if questRow.manual then
            GameTooltip:AddLine(Format(Text["Set by hand (the game says: {state})"], { state = doneText(questRow.gameState) }),
                MANUAL_COLOR[1], MANUAL_COLOR[2], MANUAL_COLOR[3], true)
            GameTooltip:AddLine(Text["Ends by itself when the game's answer changes."], 0.6, 0.6, 0.6, true)
            GameTooltip:AddLine(Text["Click: undo"], 0.5, 0.5, 0.5)
        else
            GameTooltip:AddLine(done and Text["Click: mark as not done"] or Text["Click: mark as done"], 0.5, 0.5, 0.5)
        end
        GameTooltip:Show()
    end)
    row.check:SetScript("OnClick", function(self)
        addon.QuestProgress.Set(questRow.questID, not done, questRow.gameState, addon.Utility.Me(), addon.Utility.Now())
        addon.Events.Fire("QUESTS_CHANGED")
        QuestLineWindow.Refresh()
        local onEnter = self:GetScript("OnEnter")
        if onEnter and self:IsMouseOver() then onEnter(self) end
    end)
end

---@param row table
---@param questRow QuestLineRow
local function fillQuestRow(row, questRow)
    row.toggle:SetTexture(questRow.open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
    row.state:SetTexture(STATE_ICONS[questRow.state or ""])
    row.state:SetShown(STATE_ICONS[questRow.state or ""] ~= nil)
    row.label:SetText(questRow.label)
    row.name:SetText(questRow.name)
    row.name:SetAlpha(questRow.state == "done" and 0.6 or 1)
    local readyColor = (questRow.needs > 0 and questRow.ready == questRow.needs) and "|cff33ff99" or "|cffffffff"
    row.ready:SetText(questRow.needs > 0 and (readyColor .. questRow.ready .. "/" .. questRow.needs .. "|r") or "")
    local rewardItems = {}
    for _, itemID in ipairs(questRow.reward) do rewardItems[#rewardItems + 1] = { itemID = itemID } end
    for _, itemID in ipairs(questRow.choice) do rewardItems[#rewardItems + 1] = { itemID = itemID, choice = true } end
    for slot, button in ipairs(row.rewards) do
        local reward = rewardItems[slot]
        button:SetShown(reward ~= nil)
        if reward then
            button.icon:SetTexture(addon.Api.ItemIcon and addon.Api.ItemIcon(reward.itemID) or QUESTION_MARK_ICON)
            button:SetScript("OnEnter", function(self)
                showItemTooltip(self, reward.itemID, function(tooltip)
                    tooltip:AddLine(reward.choice and Text["Reward: one of these to choose"] or Text["Reward"], 0.6, 0.8, 1)
                    if questRow.seenReward then tooltip:AddLine(Text["(seen in game)"], 0.6, 0.6, 0.6) end
                end)
            end)
            button:SetScript("OnClick", function(self, mouseButton)
                local target = { itemID = reward.itemID }
                if not addon.ItemClicks.Item(target, mouseButton) then addon.ItemMenu.RowClick(self, target, mouseButton) end
            end)
        end
    end
    fillCheck(row, questRow)
    fillMapButton(row.map, questRow.pin, questRow.pinRole == "ender" and Text["Next: turn it in"] or Text["Next: get the quest"])
    row.map:SetShown(questRow.state ~= "done")
    row.mark:SetShown(questRow.conflicts > 0)
    row.mark:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(questRow.conflicts == 1 and Text["1 field differs from what the game showed"]
            or Format(Text["{n} fields differ from what the game showed"], { n = questRow.conflicts }), 1, 0.3, 0.3, 1, true)
        GameTooltip:AddLine(Text["Click: show the differences"], 0.5, 0.5, 0.5)
        GameTooltip:Show()
    end)
    row.mark:SetScript("OnClick", function() addon.QuestCheckWindow.Show(questRow.questID) end)
    row:SetScript("OnClick", function()
        toggledForView()[questRow.questID] = not questRow.open
        QuestLineWindow.Refresh()
    end)
    row:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not pcall(GameTooltip.SetHyperlink, GameTooltip, ("quest:%d"):format(questRow.questID)) then
            GameTooltip:SetText(questRow.name)
        end
        GameTooltip:AddLine(stateText(questRow), 1, 1, 1)
        if questRow.manual then
            GameTooltip:AddLine(Format(Text["Set by hand (the game says: {state})"], { state = doneText(questRow.gameState) }),
                MANUAL_COLOR[1], MANUAL_COLOR[2], MANUAL_COLOR[3], true)
        end
        if questRow.money > 0 then
            GameTooltip:AddLine(Format(Text["Costs {money}"], { money = addon.Model.MoneyText(questRow.money) }), 1, 0.82, 0)
            if questRow.seenMoney then GameTooltip:AddLine(Text["(seen in game)"], 0.6, 0.6, 0.6) end
        end
        if questRow.conflicts > 0 then
            GameTooltip:AddLine(questRow.conflicts == 1 and Text["1 field differs from what the game showed"]
                or Format(Text["{n} fields differ from what the game showed"], { n = questRow.conflicts }), 1, 0.3, 0.3, true)
        end
        GameTooltip:AddLine(questRow.open and Text["Click: hide the details"] or Text["Click: show the details"], 0.5, 0.5, 0.5)
        GameTooltip:Show()
    end)
end

---@param row table
---@param placeRow QuestLineRow
local function fillPlaceRow(row, placeRow)
    row.icon:SetTexture(ROLE_ICONS[placeRow.role])
    local roleText = placeRow.role == "giver" and Text["Starts at"] or Text["Turn in at"]
    local seenText = placeRow.seen and (" |cff999999" .. Text["(seen in game)"] .. "|r") or ""
    row.text:SetText(("|cffaaaaaa%s|r %s%s"):format(roleText, placeRow.place and placeRow.place.text or "", seenText))
    fillMapButton(row.map, placeRow.pin, roleText)
end

-- Right-click menu of an item row: the shared item menu (UI/ItemMenu.lua) with More info, an order for the missing
-- count and, with Auctionator, the buy list entries; the recipe entries stay, greyed out, without a recipe.
---@param owner table
---@param itemRow QuestLineRow
local function showItemMenu(owner, itemRow)
    local menu = addon.QuestLineView.ItemMenu(itemRow, false)
    addon.ItemMenu.Show(owner, { itemID = itemRow.itemID, recipeID = menu.recipeID, quantity = menu.quantity,
        name = itemRow.name }, true)
end

---@param row table
---@param itemRow QuestLineRow
local function fillItemRow(row, itemRow)
    local Api = addon.Api
    row.icon:SetTexture(Api.ItemIcon and Api.ItemIcon(itemRow.itemID) or QUESTION_MARK_ICON)
    row.name:SetText(itemRow.name)
    local countColor = itemRow.enough and "|cff33ff99" or "|cffffffff"
    row.count:SetText(("%s%d|r / %d"):format(countColor, itemRow.have, itemRow.need))
    row.source:SetTexture(SOURCE_ICONS[itemRow.source or ""] or QUESTION_MARK_ICON)
    row.details:SetText(addon.QuestLineView.DetailsText(itemRow, MAXIMUM_DETAIL_NAMES))
    fillMapButton(row.map, itemRow.lootPin, Text["Last looted here"], Text["Nobody in the guild has looted it outside an instance yet."])
    row.map:SetShown(itemRow.lootPin ~= nil or itemRow.source == "d" or itemRow.source == "o")
    local recipeID = itemRow.recipes and itemRow.recipes[1]
    local function fullTooltip(owner)
        showItemTooltip(owner, itemRow.itemID, function(tooltip)
            tooltip:AddLine(" ")
            tooltip:AddLine(itemRow.sourceText, 1, 0.82, 0)
            for _, crafter in ipairs(itemRow.crafters or {}) do
                tooltip:AddDoubleLine(addon.Utility.ShortName(crafter.name), ("%d/%d"):format(crafter.rank or 0, crafter.max or 0), 1, 1, 1, 0.7, 0.7, 0.7)
            end
            if #(itemRow.holders or {}) > 0 then
                tooltip:AddLine(Text["Held by guild members"], 1, 0.82, 0)
                for _, holder in ipairs(itemRow.holders) do
                    tooltip:AddDoubleLine(addon.Utility.ShortName(holder.who),
                        Format(Text["{bag} bags, {bank} bank"], { bag = holder.bag, bank = holder.bank }), 1, 1, 1, 0.7, 0.7, 0.7)
                end
            end
            if recipeID then tooltip:AddLine(Text["Click: show the recipe"], 0.5, 0.5, 0.5) end
            if MenuUtil and MenuUtil.CreateContextMenu then
                tooltip:AddLine(Text["Right-click: more info, order or buy it"], 0.5, 0.5, 0.5)
            end
        end)
    end
    row:SetScript("OnEnter", fullTooltip)
    row.iconButton:SetScript("OnEnter", fullTooltip)
    row.sourceButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(itemRow.sourceText); GameTooltip:Show()
    end)
    local function onClick(owner, mouseButton)
        if addon.ItemClicks.Item({ itemID = itemRow.itemID, recipeID = recipeID }, mouseButton) then return end
        if mouseButton == "RightButton" then showItemMenu(owner, itemRow) return end
        if recipeID and addon.UI then
            addon.UI.Show()
            addon.UI.SelectTab("recipes")
            addon.UI.SelectRecipe(recipeID)
        end
    end
    row:SetScript("OnClick", onClick)
    row.iconButton:SetScript("OnClick", onClick)
end

local FILL_ROW = { quest = fillQuestRow, place = fillPlaceRow, item = fillItemRow }

------------------------------------------------------------------ window

---@param dropdownParent table
---@param width number
---@param label fun(): string
---@param choices fun(): { value: string, text: string }[]
---@param isSelected fun(value: string): boolean
---@param select fun(value: string)
---@return table
local function createPicker(dropdownParent, width, label, choices, isSelected, select)
    local ok, dropdown = pcall(CreateFrame, "DropdownButton", nil, dropdownParent, "WowStyle1DropdownTemplate")
    if ok and type(dropdown) == "table" and dropdown.SetupMenu then
        dropdown:SetWidth(width)
        dropdown:SetupMenu(function(_, rootMenu)
            for _, choice in ipairs(choices()) do
                rootMenu:CreateRadio(choice.text, isSelected, function(value) select(value) end, choice.value)
            end
        end)
        dropdown.refreshLabel = function() end
        return dropdown
    end
    -- no menus on this client: a button that steps through the choices
    local button = Widgets.CreateButton(dropdownParent, label(), width, 22, function(self)
        local list = choices()
        for index, choice in ipairs(list) do
            if isSelected(choice.value) then
                select(list[index % #list + 1].value)
                break
            end
        end
        Widgets.SetButtonLabel(self, label())
    end)
    button.refreshLabel = function() Widgets.SetButtonLabel(button, label()) end
    return button
end

local function build()
    if frame then return end
    frame = Widgets.CreateDialogFrame(addon.FRAME_PREFIX .. "QuestLineWindow", addon.Log)
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetScript("OnShow", function() if onVisibilityChanged then onVisibilityChanged(true) end end)
    frame:SetScript("OnHide", function() if onVisibilityChanged then onVisibilityChanged(false) end end)
    frame.title = Widgets.CreateFontString(frame, "GameFontNormal")
    frame.title:SetPoint("TOP", 0, -6)
    local closeOk, closeButton = pcall(CreateFrame, "Button", nil, frame, "UIPanelCloseButton")
    if closeOk and type(closeButton) == "table" then closeButton:SetPoint("TOPRIGHT", 2, 2) end

    frame.classPicker = createPicker(frame, 130, function() return className(state.viewer.class) end,
        function()
            local list = {}
            for _, classToken in ipairs(CLASS_ORDER) do list[#list + 1] = { value = classToken, text = className(classToken) } end
            return list
        end,
        function(value) return state.viewer.class == value end,
        function(value) state.viewer.class = value; QuestLineWindow.Refresh() end)
    frame.classPicker:SetPoint("TOPLEFT", 14, -28)
    frame.sidePicker = createPicker(frame, 110, function() return sideName(state.viewer.side) end,
        function() return { { value = "A", text = sideName("A") }, { value = "H", text = sideName("H") } } end,
        function(value) return state.viewer.side == value end,
        function(value) state.viewer.side = value; QuestLineWindow.Refresh() end)
    frame.sidePicker:SetPoint("LEFT", frame.classPicker, "RIGHT", 8, 0)
    frame.progress = Widgets.CreateFontString(frame, "GameFontHighlightSmall", "RIGHT")
    frame.progress:SetPoint("TOPRIGHT", -16, -32)
    frame.progress:SetPoint("LEFT", frame.sidePicker, "RIGHT", 8, 0)

    frame.list = addon.MailPanel.CreateScrollArea(frame, LIST_WIDTH, HEIGHT - LIST_TOP - LIST_BOTTOM)
    frame.list:SetPoint("TOPLEFT", 12, -LIST_TOP)
    frame.pools = { quest = {}, place = {}, item = {} }
    frame.emptyText = Widgets.CreateFontString(frame, "GameFontDisable")
    frame.emptyText:SetPoint("CENTER", frame.list, "CENTER", 0, 0)
    frame.emptyText:SetText(Text["No quests of this line for this class and faction."])

    -- quest log, bag and guild data come in bursts: redraw once after they settle
    local elapsedSinceDirty = 0
    frame:SetScript("OnUpdate", function(_, elapsed)
        if not state.dirty then return end
        elapsedSinceDirty = elapsedSinceDirty + elapsed
        if elapsedSinceDirty >= REFRESH_DELAY then
            elapsedSinceDirty = 0
            QuestLineWindow.Refresh()
        end
    end)
    local function markDirty() if frame:IsShown() then state.dirty = true end end
    addon.Events.On("DATA_CHANGED", markDirty)
    addon.Events.On("ITEM_INFO", markDirty)
    addon.Events.On("QUESTS_CHANGED", markDirty)
    if UISpecialFrames then table.insert(UISpecialFrames, frame:GetName()) end
end

-- Draws the shown line again (rows are pooled per kind and placed by QuestLineView.Stack).
function QuestLineWindow.Refresh()
    if not frame or not frame:IsShown() or not state.key then return end
    state.dirty = false
    local view = addon.QuestLineView.Build(state.key, state.viewer, lookups(), toggledForView())
    if not view then frame:Hide() return end
    frame.title:SetText(view.title)
    frame.progress:SetText(Format(Text["{done} of {total} quests done"], { done = view.done, total = view.quests }))
    for _, picker in ipairs({ frame.classPicker, frame.sidePicker }) do
        if picker.refreshLabel then picker.refreshLabel() end
        if picker.GenerateMenu then picker:GenerateMenu() end
    end
    local used = { quest = 0, place = 0, item = 0 }
    local tops, contentHeight = addon.QuestLineView.Stack(view.rows)
    for index, viewRow in ipairs(view.rows) do
        local kind = viewRow.kind
        used[kind] = used[kind] + 1
        local pool = frame.pools[kind]
        local row = pool[used[kind]]
        if not row then
            row = CREATE_ROW[kind](frame.list)
            pool[used[kind]] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -tops[index])
        row:SetSize(LIST_WIDTH, addon.QuestLineView.LAYOUT[kind].height)
        FILL_ROW[kind](row, viewRow)
        row:Show()
    end
    for kind, pool in pairs(frame.pools) do
        for index = used[kind] + 1, #pool do pool[index]:Hide() end
    end
    frame.emptyText:SetShown(#view.rows == 0)
    frame.list:SetContentHeight(contentHeight)
end

-- Opens a line beside `anchor` for my class and faction (the pickers change them), or closes it when that line is
-- already open. `onChange(shown)` is called whenever the window shows or hides.
---@param key string
---@param anchor table|nil the main window
---@param onChange? fun(shown: boolean)
---@return boolean shown
function QuestLineWindow.Toggle(key, anchor, onChange)
    build()
    onVisibilityChanged = onChange
    if frame:IsShown() and state.key == key then frame:Hide() return false end
    local Api = addon.Api
    if state.key ~= key or not state.viewer.class then
        state.viewer = { class = Api.PlayerClass and Api.PlayerClass() or nil,
            side = addon.QuestLines.SideOf(Api.PlayerFaction and Api.PlayerFaction() or nil) }
    end
    state.viewer.me = addon.Utility.Me()
    state.key = key
    frame:ClearAllPoints()
    if anchor then
        frame:SetPoint("TOPLEFT", anchor, "TOPRIGHT", addon.RecipeTable.SIDE_TABS.outside + 4, 0)
    else
        frame:SetPoint("CENTER")
    end
    frame:Show()
    QuestLineWindow.Refresh()
    frame.list:SetVerticalScroll(0)
    return true
end

---@return string|nil the line shown, nil while closed
function QuestLineWindow.ShownKey() return (frame and frame:IsShown()) and state.key or nil end
