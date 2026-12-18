local addonName, addon = ...

-- The quest check panel: opened by the red question mark of a quest row in the quest line window. A small movable
-- window with the quest at the top and one scroll list below: per difference the field, the shipped data's value and
-- what the game showed (with when), then what the data lacks. Rows come from QuestLineView.CheckRows.
---@class QuestCheckWindowModule
local QuestCheckWindow = {}
addon.QuestCheckWindow = QuestCheckWindow

local Text, Format = addon.Text, addon.Locale.Format
local Widgets = LibStub("LibGuildSync-1.0").Widgets

local WIDTH, HEIGHT = 460, 360
local LIST_WIDTH = WIDTH - 44
local LIST_TOP, LIST_BOTTOM = 58, 14
local ROW_HEIGHT, HEADER_GAP, FIELD_GAP, INDENT = 16, 6, 4, 14
local EXTRA_WIDTH = 96

---@type table|nil
local frame
---@type integer|nil
local shownQuestID

---@return QuestLineLookups
local function lookups()
    local Api = addon.Api
    return { questName = Api.QuestName, questState = Api.QuestState, areaName = Api.AreaName,
        creatureName = Api.CreatureName, itemName = Api.ItemName, held = Api.ItemCount }
end

---@param timestamp integer
---@return string
local function timeAgo(timestamp) return Widgets.TimeAgo(timestamp, Text) end

local ROW_COLORS = { field = "ffd100", data = "dddddd", seen = "ff8080", empty = "999999", header = "ff8040" }

---@param row table
local function showRowTooltip(row)
    local checkRow = row.checkRow
    if not checkRow then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if checkRow.itemID then
        GameTooltip:SetHyperlink("item:" .. checkRow.itemID)
        GameTooltip:AddLine(checkRow.text, 1, 1, 1, true)
    else
        GameTooltip:SetText(checkRow.text, 1, 1, 1, 1, true)
        for _, itemID in ipairs(checkRow.items or {}) do
            GameTooltip:AddLine(addon.Api.ItemName(itemID) or ("item:" .. itemID), 0.6, 0.8, 1)
        end
    end
    if checkRow.extra then GameTooltip:AddLine(checkRow.extra, 0.6, 0.6, 0.6) end
    GameTooltip:Show()
end

---@return table row
local function createRow()
    local row = CreateFrame("Button", nil, frame.list.content)
    local hover = row:CreateTexture(nil, "HIGHLIGHT"); hover:SetAllPoints(); hover:SetColorTexture(1, 1, 1, 0.06)
    row.text = Widgets.CreateFontString(row, "GameFontHighlightSmall", "LEFT")
    row.extra = Widgets.CreateFontString(row, "GameFontHighlightSmall", "RIGHT")
    for _, fontString in ipairs({ row.text, row.extra }) do
        if fontString.SetWordWrap then fontString:SetWordWrap(false) end
    end
    row.extra:SetPoint("RIGHT", row, "RIGHT", 0, 0); row.extra:SetWidth(EXTRA_WIDTH)
    row:SetScript("OnEnter", showRowTooltip)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row:SetScript("OnClick", function(self, mouseButton)
        local itemID = self.checkRow and self.checkRow.itemID
        if itemID then addon.ItemClicks.Item({ itemID = itemID }, mouseButton) end
    end)
    return row
end

---@param row table
---@param checkRow QuestCheckRow
local function fillRow(row, checkRow)
    row.checkRow = checkRow
    local isTitle = checkRow.kind == "header" or checkRow.kind == "field"
    row.text:SetFontObject(checkRow.kind == "header" and "GameFontNormal" or "GameFontHighlightSmall")
    row.text:ClearAllPoints()
    local indent = isTitle and 0 or INDENT
    row.text:SetPoint("LEFT", row, "LEFT", indent, 0)
    row.text:SetWidth(LIST_WIDTH - indent - (checkRow.extra and (EXTRA_WIDTH + 4) or 0))
    row.text:SetText("|cff" .. (ROW_COLORS[checkRow.kind] or "ffffff") .. checkRow.text .. "|r")
    row.extra:SetText(checkRow.extra and ("|cff999999" .. checkRow.extra .. "|r") or "")
end

local function layoutRows()
    local rows = addon.QuestLineView.CheckRows(shownQuestID, lookups(), timeAgo)
    local top = 0
    for index, checkRow in ipairs(rows) do
        local row = frame.rows[index]
        if not row then
            row = createRow()
            frame.rows[index] = row
        end
        if index > 1 and checkRow.kind == "header" then top = top + HEADER_GAP end
        if index > 1 and checkRow.kind == "field" then top = top + FIELD_GAP end
        fillRow(row, checkRow)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -top)
        row:SetSize(LIST_WIDTH, ROW_HEIGHT)
        row:Show()
        top = top + ROW_HEIGHT
    end
    for index = #rows + 1, #frame.rows do frame.rows[index]:Hide() end
    frame.list:SetContentHeight(top)
end

local function fillHeader()
    frame.name:SetText(("%s  |cff999999%s|r"):format(addon.QuestLineView.QuestName(shownQuestID, lookups()),
        Format(Text["Quest {id}"], { id = shownQuestID })))
end

local function build()
    if frame then return end
    frame = Widgets.CreateDialogFrame(addon.FRAME_PREFIX .. "QuestCheckWindow", addon.Log)
    frame:SetSize(WIDTH, HEIGHT)
    -- opened from the quest line window (DIALOG), so one strata above it
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    if frame.SetToplevel then frame:SetToplevel(true) end
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame.title = Widgets.CreateFontString(frame, "GameFontNormal")
    frame.title:SetPoint("TOP", 0, -6)
    frame.title:SetText(Text["Differences to the game"])
    local closeOk, closeButton = pcall(CreateFrame, "Button", nil, frame, "UIPanelCloseButton")
    if closeOk and type(closeButton) == "table" then closeButton:SetPoint("TOPRIGHT", 2, 2) end
    frame.nameButton = CreateFrame("Button", nil, frame)
    frame.nameButton:SetPoint("TOPLEFT", 14, -28)
    frame.nameButton:SetPoint("RIGHT", frame, "RIGHT", -14, 0)
    frame.nameButton:SetHeight(22)
    frame.name = Widgets.CreateFontString(frame.nameButton, "GameFontHighlight", "LEFT")
    frame.name:SetAllPoints()
    if frame.name.SetWordWrap then frame.name:SetWordWrap(false) end
    frame.nameButton:SetScript("OnEnter", function(self)
        if not shownQuestID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not pcall(GameTooltip.SetHyperlink, GameTooltip, ("quest:%d"):format(shownQuestID)) then
            GameTooltip:SetText(frame.name:GetText() or "")
        end
        GameTooltip:Show()
    end)
    frame.nameButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame.list = addon.MailPanel.CreateScrollArea(frame, LIST_WIDTH, HEIGHT - LIST_TOP - LIST_BOTTOM)
    frame.list:SetPoint("TOPLEFT", 12, -LIST_TOP)
    frame.rows = {}
    -- a new frame counts as shown, so without this the first Show would skip the placement and leave it unanchored
    frame:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, frame:GetName()) end
end

-- Shows the differences of a quest (the same quest again: refreshed, not closed).
---@param questID any
function QuestCheckWindow.Show(questID)
    if type(questID) ~= "number" then return end
    build()
    shownQuestID = questID
    if not frame:IsShown() or (frame.GetNumPoints and frame:GetNumPoints() == 0) then
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "CENTER", 220, 40)
    end
    frame:Show()
    if frame.Raise then frame:Raise() end
    fillHeader()
    layoutRows()
    frame.list:SetVerticalScroll(0)
    addon.Log.Debug("ui.questCheck", "the quest check panel opened", { questID = questID })
end

function QuestCheckWindow.Refresh()
    if not frame or not frame:IsShown() or not shownQuestID then return end
    fillHeader()
    layoutRows()
end

if addon.Events then addon.Events.On("QUESTS_CHANGED", function() QuestCheckWindow.Refresh() end) end
