local addonName, addon = ...

-- The item info panel ("More info" in the item menu): where an item comes from. A small movable window with the item
-- at the top and one scroll list below: the item's level and price, the source groups of ItemSources.Merge (drops,
-- vendors, the recipe, quests, crafters), each line with its badge (D Classic data, F seen on Forever, D+F both), what
-- the guild's data says (ItemFacts: who holds it, who looted it, its orders), the disagreements and the last change.
-- A drop line seen on Forever with a map position has a map icon that pins its newest place on the world map.
-- Rows and cells come from Core/View/ItemInfoView.lua; names from this client.
---@class ItemInfoWindowModule
local ItemInfoWindow = {}
addon.ItemInfoWindow = ItemInfoWindow

local Text, Format = addon.Text, addon.Locale.Format
local Widgets = LibStub("LibGuildSync-1.0").Widgets
local ItemInfoView = addon.ItemInfoView

local WIDTH, HEIGHT = 460, 480
local LIST_WIDTH = WIDTH - 44
local HEADER_HEIGHT, LIST_TOP, LIST_BOTTOM = 34, 64, 30
local ROW_HEIGHT, HEADER_GAP = 16, 6
local QUESTION_MARK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local BADGE_COLOR = { D = "ffd100", F = "33ff99", ["D+F"] = "66ccff" }

---@type table|nil
local frame
---@type integer|nil
local shownItemID

---@param timestamp integer
---@return string
local function timeAgo(timestamp) return Widgets.TimeAgo(timestamp, Text) end

-- names for the panel: the loot place names of the tooltip line, plus zones, quests, recipes, items, online state
---@type ItemSourceLookups
local lookups = setmetatable({
    areaName = function(zoneID) return addon.Api.AreaName(zoneID) end,
    questName = function(questID) return addon.Api.QuestName(questID) end,
    recipeName = function(recipeID) return addon.Names.Recipe(recipeID, addon.Store.GetRecipe(recipeID)) end,
    itemName = function(itemID) return addon.Api.ItemName(itemID) end,
    isOnline = function(playerName) return addon.Api.IsOnline(playerName) end,
}, { __index = function(_, key) return addon.Drops and addon.Drops.placeLookups[key] or nil end })
ItemInfoWindow.lookups = lookups

---@param row table
---@param infoRow ItemInfoRow
---@param cells ItemInfoCells
local function fillRow(row, infoRow, cells)
    row.badge:SetText("")
    row.extra:SetText("")
    row.map:Hide()
    row.text:ClearAllPoints()
    row.infoRow = infoRow
    if infoRow.kind == "header" or infoRow.kind == "mismatchHeader" then
        row.text:SetFontObject("GameFontNormal")
        row.text:SetPoint("LEFT", row, "LEFT", 0, 0)
        row.text:SetWidth(LIST_WIDTH)
        row.text:SetText(infoRow.kind == "mismatchHeader" and ("|cffff8040" .. infoRow.text .. "|r") or infoRow.text)
        return
    end
    row.text:SetFontObject("GameFontHighlightSmall")
    if infoRow.kind == "detail" or infoRow.kind == "updated" then
        row.text:SetPoint("LEFT", row, "LEFT", 0, 0)
        row.text:SetWidth(LIST_WIDTH)
        row.text:SetText((infoRow.kind == "detail" and "|cffdddddd" or "|cff999999") .. infoRow.text .. "|r")
        return
    end
    if infoRow.kind == "empty" then
        row.text:SetPoint("LEFT", row, "LEFT", 0, 0)
        row.text:SetWidth(LIST_WIDTH)
        row.text:SetText("|cff999999" .. infoRow.text .. "|r")
        return
    end
    if infoRow.kind == "mismatch" then
        row.text:SetPoint("LEFT", row, "LEFT", cells.text.left, 0)
        row.text:SetWidth(LIST_WIDTH - cells.text.left)
        row.text:SetText("|cffffb080" .. infoRow.text .. "|r")
        return
    end
    row.text:SetPoint("LEFT", row, "LEFT", cells.text.left, 0)
    row.text:SetWidth(cells.text.width)
    local line = infoRow.line
    local text = infoRow.text
    if line and line.online and (line.kind == "crafter" or line.kind == "holder" or line.kind == "looter") then
        text = "|cff33ff99" .. text .. "|r"
    end
    row.text:SetText(text)
    if infoRow.badge then row.badge:SetText("|cff" .. (BADGE_COLOR[infoRow.badge] or "ffffff") .. infoRow.badge .. "|r") end
    row.extra:SetText("|cffaaaaaa" .. (infoRow.extra or "") .. "|r")
    if line and line.pin and addon.QuestLineWindow then
        addon.QuestLineWindow.FillMapButton(row.map, line.pin, Text["Looted here"])
        row.map:Show()
    end
end

---@param row table
local function showRowTooltip(row)
    local infoRow = row.infoRow
    local line = infoRow and infoRow.line
    if not line then
        if infoRow and (infoRow.kind == "mismatch" or infoRow.kind == "fact" or infoRow.kind == "detail") then
            GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
            if infoRow.kind == "mismatch" then GameTooltip:SetText(infoRow.text, 1, 0.7, 0.5, 1, true)
            else GameTooltip:SetText(infoRow.text, 1, 1, 1, 1, true) end
            if infoRow.extra and infoRow.extra ~= "" then GameTooltip:AddLine(infoRow.extra, 0.6, 0.8, 1) end
            GameTooltip:Show()
        end
        return
    end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if line.kind == "recipeItem" and line.itemID then
        GameTooltip:SetHyperlink("item:" .. line.itemID)
    else
        GameTooltip:SetText(infoRow.text, 1, 1, 1, 1, true)
    end
    local badgeText = ItemInfoView.BadgeTooltip(line.badge)
    if badgeText then GameTooltip:AddLine(badgeText, 0.7, 0.7, 0.7, true) end
    if line.count then GameTooltip:AddLine(Format(Text["Looted {n} times by the guild"], { n = line.count }), 0.6, 0.8, 1) end
    if line.chance then GameTooltip:AddLine(Format(Text["Drop chance (Classic data): {chance}%"], { chance = line.chance }), 0.6, 0.8, 1) end
    if (line.kind == "holder" or line.kind == "looter") and infoRow.extra and infoRow.extra ~= "" then
        GameTooltip:AddLine(infoRow.extra, 0.6, 0.8, 1)
    end
    if line.kind == "crafter" or line.kind == "holder" or line.kind == "looter" then
        GameTooltip:AddLine(line.online and Text["Online: click to whisper"] or Text["Offline"], 0.6, 0.8, 1)
    end
    GameTooltip:Show()
end

---@param row table
local function clickRow(row)
    local line = row.infoRow and row.infoRow.line
    if not line then return end
    local isPerson = line.kind == "crafter" or line.kind == "holder" or line.kind == "looter"
    if isPerson and line.online and line.name and addon.UI and addon.UI.Whisper then
        addon.UI.Whisper(line.name, function()
            return addon.Model.ChatText(addon.Api.ItemLink(shownItemID), addon.Api.ItemName(shownItemID))
        end)
    elseif line.kind == "recipeItem" and line.itemID then
        addon.ItemClicks.Item({ itemID = line.itemID }, "LeftButton")
    end
end

---@return table row
local function createRow()
    local row = CreateFrame("Button", nil, frame.list.content)
    local hover = row:CreateTexture(nil, "HIGHLIGHT"); hover:SetAllPoints(); hover:SetColorTexture(1, 1, 1, 0.06)
    row.badge = Widgets.CreateFontString(row, "GameFontNormalSmall", "CENTER")
    row.text = Widgets.CreateFontString(row, "GameFontHighlightSmall", "LEFT")
    row.extra = Widgets.CreateFontString(row, "GameFontHighlightSmall", "RIGHT")
    for _, fontString in ipairs({ row.badge, row.text, row.extra }) do
        if fontString.SetWordWrap then fontString:SetWordWrap(false) end
    end
    local cells = ItemInfoView.Cells(LIST_WIDTH)
    row.badge:SetPoint("LEFT", row, "LEFT", cells.badge.left, 0); row.badge:SetWidth(cells.badge.width)
    row.extra:SetPoint("LEFT", row, "LEFT", cells.extra.left, 0); row.extra:SetWidth(cells.extra.width)
    row.map = addon.QuestLineWindow.NewMapButton(row)
    row.map:SetPoint("LEFT", row, "LEFT", cells.map.left, 0)
    row.map:SetSize(cells.map.width, cells.map.width)
    row.map:Hide()
    row:SetScript("OnEnter", showRowTooltip)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row:SetScript("OnClick", clickRow)
    return row
end

local function layoutRows()
    local merged = shownItemID and addon.ItemSources.Merge(shownItemID, lookups)
    local facts = shownItemID and addon.ItemFacts.Collect(shownItemID, { orders = addon.orders, me = addon.Utility.Me(),
        isOnline = lookups.isOnline, details = addon.Api.ItemDetails })
    local rows = ItemInfoView.Rows(merged, facts, timeAgo)
    local cells = ItemInfoView.Cells(LIST_WIDTH)
    local top = 0
    for index, infoRow in ipairs(rows) do
        local row = frame.rows[index]
        if not row then
            row = createRow()
            frame.rows[index] = row
        end
        local isHeader = infoRow.kind == "header" or infoRow.kind == "mismatchHeader"
        if isHeader and index > 1 then top = top + HEADER_GAP end
        fillRow(row, infoRow, cells)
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
    local Api = addon.Api
    frame.icon:SetTexture(Api.ItemIcon(shownItemID) or QUESTION_MARK_ICON)
    frame.name:SetText(Api.ItemLink(shownItemID) or Api.ItemName(shownItemID) or Format(Text["Item #{id}"], { id = shownItemID }))
end

local function build()
    if frame then return end
    frame = Widgets.CreateDialogFrame(addon.FRAME_PREFIX .. "ItemInfoWindow", addon.Log)
    frame:SetSize(WIDTH, HEIGHT)
    -- opened from the other dialogs (quest lines, orders), so one strata above them; DIALOG would share theirs
    -- and could be drawn behind the window it was opened from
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
    frame.title:SetText(Text["Where it comes from"])
    frame.iconButton = CreateFrame("Button", nil, frame)
    frame.iconButton:SetSize(HEADER_HEIGHT - 4, HEADER_HEIGHT - 4)
    frame.iconButton:SetPoint("TOPLEFT", 14, -28)
    frame.icon = frame.iconButton:CreateTexture(nil, "ARTWORK"); frame.icon:SetAllPoints()
    frame.iconButton:SetScript("OnEnter", function(self)
        if not shownItemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink("item:" .. shownItemID)
        GameTooltip:Show()
    end)
    frame.iconButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame.iconButton:SetScript("OnClick", function(_, mouseButton)
        if shownItemID then addon.ItemClicks.Item({ itemID = shownItemID }, mouseButton) end
    end)
    frame.name = Widgets.CreateFontString(frame, "GameFontHighlight", "LEFT")
    frame.name:SetPoint("LEFT", frame.iconButton, "RIGHT", 8, 0)
    frame.name:SetPoint("RIGHT", frame, "RIGHT", -14, 0)
    if frame.name.SetWordWrap then frame.name:SetWordWrap(false) end
    frame.list = addon.MailPanel.CreateScrollArea(frame, LIST_WIDTH, HEIGHT - LIST_TOP - LIST_BOTTOM)
    frame.list:SetPoint("TOPLEFT", 12, -LIST_TOP)
    frame.legend = Widgets.CreateFontString(frame, "GameFontDisableSmall", "LEFT")
    frame.legend:SetPoint("BOTTOMLEFT", 14, 10)
    frame.legend:SetPoint("RIGHT", frame, "RIGHT", -14, 0)
    if frame.legend.SetWordWrap then frame.legend:SetWordWrap(false) end
    frame.legend:SetText(Text["D Classic data   F seen on Forever   D+F both"])
    frame.rows = {}
    -- a new frame counts as shown, so without this the first Show would skip the placement and leave it unanchored
    frame:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, frame:GetName()) end
end

-- Shows the panel for an item (the same item again: refreshed, not closed).
---@param itemID any
function ItemInfoWindow.Show(itemID)
    if type(itemID) ~= "number" then return end
    build()
    shownItemID = itemID
    if not frame:IsShown() or (frame.GetNumPoints and frame:GetNumPoints() == 0) then
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "CENTER", 220, 40)
    end
    frame:Show()
    if frame.Raise then frame:Raise() end
    fillHeader()
    layoutRows()
    frame.list:SetVerticalScroll(0)
    addon.Log.Debug("ui.itemInfo", "the item info panel opened", { itemID = itemID })
end

function ItemInfoWindow.Refresh()
    if not frame or not frame:IsShown() or not shownItemID then return end
    fillHeader()
    layoutRows()
end

if addon.Events then addon.Events.On("DATA_CHANGED", function() ItemInfoWindow.Refresh() end) end
