local addonName, addon = ...

-- The hearts history of one companion: a small movable window, opened by a click on a companion's heart (the
-- AZEcaught panel and the pet view). Every heart change with its time, reason, +/- and the hearts after it, newest
-- first, from the companion's own ledger (AzeCaught.HeartLedger); the rows come from Model.HeartHistory.
---@class HeartHistoryModule
local HeartHistory = {}
addon.HeartHistory = HeartHistory

local Text = addon.Text

HeartHistory.WIDTH, HeartHistory.HEIGHT = 300, 330
HeartHistory.LIST_TOP, HeartHistory.ROWS = 50, 12
-- column layout (x, width) inside the list (WIDTH - 16 wide)
HeartHistory.COLUMNS = { when = { 2, 50 }, what = { 56, 140 }, delta = { 200, 36 }, after = { 240, 42 } }
HeartHistory.LIST_WIDTH = HeartHistory.WIDTH - 16

HeartHistory.widgets = {}
HeartHistory.uid = nil
local widgets = HeartHistory.widgets

---@param parent table
---@param spec { [1]: integer, [2]: integer }
---@param justify string
---@return table
local function column(parent, spec, justify)
    local text = addon.UI.Widgets.CreateFontString(parent, "GameFontHighlightSmall", justify)
    text:SetPoint("LEFT", spec[1], 0); text:SetWidth(spec[2])
    if text.SetWordWrap then text:SetWordWrap(false) end
    return text
end

---@param parent table
---@return table row
local function createRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    local columns = HeartHistory.COLUMNS
    row.when = column(row, columns.when, "LEFT")
    row.what = column(row, columns.what, "LEFT")
    row.delta = column(row, columns.delta, "RIGHT")
    row.after = column(row, columns.after, "RIGHT")
    return row
end

---@param row table
---@param entry HeartHistoryRow
local function fillRow(row, entry)
    row.when:SetText("|cff999999" .. addon.UI.Widgets.TimeAgo(entry.t) .. "|r")
    row.what:SetText(entry.text)
    row.delta:SetText((entry.delta < 0 and "|cffff5050" or "|cff66ff66") .. ("%+d"):format(entry.delta) .. "|r")
    row.after:SetText("|cffff4060" .. entry.after .. "|r")
end

local function build()
    local Widgets = addon.UI.Widgets
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(HeartHistory.WIDTH, HeartHistory.HEIGHT)
    frame:SetPoint("CENTER", 0, 40)
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
    local back = frame:CreateTexture(nil, "BACKGROUND"); back:SetAllPoints(); back:SetColorTexture(0.05, 0.04, 0.07, 0.97)
    local edge = frame:CreateTexture(nil, "BORDER"); edge:SetHeight(2)
    edge:SetPoint("TOPLEFT"); edge:SetPoint("TOPRIGHT"); edge:SetColorTexture(1, 0.25, 0.4, 0.7)
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18); icon:SetPoint("TOPLEFT", 8, -7)
    addon.UIHelpers.SetTextureOr(icon, addon.AzeCaughtPanel.HEART_ICON, { 0.9, 0.1, 0.2 })
    widgets.title = Widgets.CreateFontString(frame, "GameFontNormal", "LEFT")
    widgets.title:SetPoint("TOPLEFT", 30, -9); widgets.title:SetWidth(HeartHistory.WIDTH - 64)
    if widgets.title.SetWordWrap then widgets.title:SetWordWrap(false) end
    local close = Widgets.CreateIconButton(frame, "decline", 20, Text["Close"], function() HeartHistory.Open(nil) end)
    close:SetPoint("TOPRIGHT", -6, -6)
    local header = CreateFrame("Frame", nil, frame)
    header:SetSize(HeartHistory.LIST_WIDTH, 16); header:SetPoint("TOPLEFT", 8, -32)
    for key, label in pairs({ when = Text["When"], what = Text["What"], delta = "+/-", after = Text["Hearts"] }) do
        local text = column(header, HeartHistory.COLUMNS[key], (key == "when" or key == "what") and "LEFT" or "RIGHT")
        text:SetFontObject("GameFontNormalSmall"); text:SetText(label)
    end
    widgets.list = Widgets.CreateScrollList(frame, HeartHistory.LIST_WIDTH, Widgets.ROW_HEIGHT * HeartHistory.ROWS, createRow, fillRow)
    widgets.list:SetPoint("TOPLEFT", 8, -HeartHistory.LIST_TOP)
    widgets.empty = Widgets.CreateFontString(frame, "GameFontDisableSmall", "LEFT")
    widgets.empty:SetPoint("TOPLEFT", 10, -HeartHistory.LIST_TOP - 4); widgets.empty:SetText(Text["No heart changes yet."])
    frame:Hide()
    widgets.frame = frame
end

-- Opens the history of companion `uid` (nil closes it); a second click on the same companion closes it too.
---@param uid string|nil
---@return boolean shown
function HeartHistory.Toggle(uid)
    if widgets.frame and widgets.frame:IsShown() and HeartHistory.uid == uid then return HeartHistory.Open(nil) end
    return HeartHistory.Open(uid)
end

-- Opens (or refreshes) the history of companion `uid`; nil or an unknown companion closes it.
---@param uid string|nil
---@return boolean shown
function HeartHistory.Open(uid)
    local companion = uid and addon.AzeCaught.Companion(uid)
    if not companion then
        HeartHistory.uid = nil
        if widgets.frame then widgets.frame:Hide() end
        return false
    end
    if not widgets.frame then build() end
    HeartHistory.uid = uid
    -- the heart icon stands for "hearts": the name and the count, no words
    widgets.title:SetText(addon.Utility.Escape(addon.Utility.ShortText(addon.AzeCaught.ShownName(companion), 24))
        .. "  |cffff4060" .. companion.hearts .. "|r")
    local rows = addon.Model.HeartHistory(uid)
    widgets.list:SetData(rows)
    widgets.empty:SetShown(#rows == 0)
    widgets.frame:Show()
    return true
end

-- an open history follows the companion's changes
addon.Events.On("CAUGHT_CHANGED", function()
    if widgets.frame and widgets.frame:IsShown() then HeartHistory.Open(HeartHistory.uid) end
end)
