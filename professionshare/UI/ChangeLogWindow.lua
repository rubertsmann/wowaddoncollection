local addonName, addon = ...

-- The version history (addon.ChangeLog.ENTRIES) in a small movable window: one scroll list, newest version first,
-- each version a header row followed by its lines. Opened from the change log flap of the main window.
---@class ChangeLogWindowModule
local ChangeLogWindow = {}
addon.ChangeLogWindow = ChangeLogWindow

local Text = addon.Text
local Widgets = LibStub("LibGuildSync-1.0").Widgets

local WIDTH, HEIGHT = 440, 460
local LIST_WIDTH = WIDTH - 44                    -- inside the inset, left of the scroll bar
local LIST_TOP, LIST_BOTTOM = 32, 12
local BULLET_INDENT, ROW_GAP, VERSION_GAP = 14, 3, 10
local MAXIMUM_WRAPPED_LINES = 2

---@type table|nil
local frame
---@type fun(shown: boolean)|nil
local onVisibilityChanged

---@param row table
---@param changeLogRow ChangeLogRow
local function fillRow(row, changeLogRow)
    if changeLogRow.kind == "version" then
        row.bullet:Hide()
        row.text:SetFontObject("GameFontNormal")
        row.text:SetPoint("TOPLEFT", 0, 0)
        row.text:SetWidth(LIST_WIDTH)
        row.text:SetText(changeLogRow.date and ("%s  |cff808080%s|r"):format(changeLogRow.text, changeLogRow.date) or changeLogRow.text)
    else
        row.bullet:Show()
        row.text:SetFontObject("GameFontHighlightSmall")
        row.text:SetPoint("TOPLEFT", BULLET_INDENT, 0)
        row.text:SetWidth(LIST_WIDTH - BULLET_INDENT)
        row.text:SetText(changeLogRow.text)
    end
end

-- builds one row per change log row once (the data is static) and stacks them by their wrapped text height
local function layoutRows()
    local list = frame.list
    local rows = addon.ChangeLog.Rows(addon.ChangeLog.ENTRIES)
    local top = 0
    for index, changeLogRow in ipairs(rows) do
        local row = frame.rows[index]
        if not row then
            row = CreateFrame("Frame", nil, list.content)
            row.bullet = Widgets.CreateFontString(row, "GameFontHighlightSmall")
            row.bullet:SetPoint("TOPLEFT", 4, 0); row.bullet:SetText("-")
            row.text = Widgets.CreateFontString(row, "GameFontHighlightSmall")
            row.text:SetJustifyH("LEFT"); row.text:SetJustifyV("TOP")
            if row.text.SetWordWrap then row.text:SetWordWrap(true) end
            if row.text.SetMaxLines then row.text:SetMaxLines(MAXIMUM_WRAPPED_LINES) end
            frame.rows[index] = row
        end
        if changeLogRow.kind == "version" and index > 1 then top = top + VERSION_GAP end
        fillRow(row, changeLogRow)
        local height = math.ceil(math.max(tonumber(row.text:GetStringHeight()) or 0, 12))
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -top)
        row:SetSize(LIST_WIDTH, height)
        row:Show()
        top = top + height + ROW_GAP
    end
    for index = #rows + 1, #frame.rows do frame.rows[index]:Hide() end
    list:SetContentHeight(top)
end

local function build()
    if frame then return end
    frame = Widgets.CreateDialogFrame(addon.FRAME_PREFIX .. "ChangeLogWindow", addon.Log)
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
    frame.title:SetText(Text["Change log"] .. "  |cff808080v" .. tostring(addon.VERSION) .. "|r")
    frame.list = addon.MailPanel.CreateScrollArea(frame, LIST_WIDTH, HEIGHT - LIST_TOP - LIST_BOTTOM)
    frame.list:SetPoint("TOPLEFT", 12, -LIST_TOP)
    frame.rows = {}
    if UISpecialFrames then table.insert(UISpecialFrames, frame:GetName()) end
end

-- Opens the window beside `anchor` (right of its side flaps; the screen clamp keeps it visible) at the newest
-- version, or closes it when it is open. `onChange(shown)` is called whenever the window shows or hides.
---@param anchor table|nil the main window
---@param onChange? fun(shown: boolean)
---@return boolean shown
function ChangeLogWindow.Toggle(anchor, onChange)
    build()
    onVisibilityChanged = onChange
    if frame:IsShown() then frame:Hide() return false end
    frame:ClearAllPoints()
    if anchor then
        frame:SetPoint("TOPLEFT", anchor, "TOPRIGHT", addon.RecipeTable.SIDE_TABS.outside + 4, 0)
    else
        frame:SetPoint("CENTER")
    end
    frame:Show()
    layoutRows()
    frame.list:SetVerticalScroll(0)
    return true
end
