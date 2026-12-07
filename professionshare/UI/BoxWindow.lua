local addonName, addon = ...

-- One lockbox job in a small window: sender, rogue, boxes, state, and the history as message-style rows (who, when,
-- what: each opened box with its items and copper). Opened from the lockbox panel (Details) or with /ps boxes, which
-- without an id shows my newest job and lists the others in the chat.
---@class BoxWindowModule
local BoxWindow = {}
addon.BoxWindow = BoxWindow

local Text, Format = addon.Text, addon.Locale.Format
local Widgets = LibStub("LibGuildSync-1.0").Widgets

local WIDTH, HEIGHT, ROW_HEIGHT, VISIBLE_ROWS = 460, 360, 30, 9

---@type table|nil
local frame
---@type string|nil
local shownJobID

---@param itemID integer
---@return string
local function itemName(itemID) return addon.Api.ItemName(itemID) or ("#" .. itemID) end

local function build()
    if frame then return end
    frame = Widgets.CreateDialogFrame(addon.FRAME_PREFIX .. "BoxWindow", addon.Log)
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame.title = Widgets.CreateFontString(frame, "GameFontNormal")
    frame.title:SetPoint("TOP", 0, -8)
    frame.header = Widgets.CreateFontString(frame, "GameFontHighlightSmall")
    frame.header:SetPoint("TOPLEFT", 14, -30); frame.header:SetWidth(WIDTH - 28); frame.header:SetJustifyH("LEFT")
    frame.list = addon.MailPanel.CreateScrollArea(frame, WIDTH - 44, VISIBLE_ROWS * ROW_HEIGHT)
    frame.list:SetPoint("TOPLEFT", 12, -92)
    frame.rows = {}
    frame.closeButton = Widgets.CreateButton(frame, Text["Close"], 80, 22, function() frame:Hide() end)
    frame.closeButton:SetPoint("BOTTOMRIGHT", -12, 10)
    if UISpecialFrames then table.insert(UISpecialFrames, frame:GetName()) end
end

function BoxWindow.Refresh()
    if not (frame and frame:IsShown() and shownJobID) then return end
    local boxJob = addon.boxJobs and addon.boxJobs:Get(shownJobID)
    if not boxJob then frame:Hide() return end
    local BoxRows, now = addon.BoxRows, addon.Utility.Now()
    local short = function(name) return addon.Utility.ShortName(name) or name end
    frame.title:SetText(Text["Lockbox job"])
    local _, copper = addon.BoxJobs.ReturnPlan(boxJob, false)
    frame.header:SetText(Format(Text["From {sender} to {rogue}: {boxes}"], { sender = short(boxJob.s), rogue = short(boxJob.r),
        boxes = BoxRows.ItemsText(boxJob.bx, itemName) }) .. "\n" .. Text["State"] .. ": " .. BoxRows.StateText(boxJob)
        .. "\n" .. Text["Gold found"] .. ": " .. BoxRows.MoneyText(copper))
    local history = BoxRows.History(boxJob, itemName)
    for index, entry in ipairs(history) do
        local row = frame.rows[index]
        if not row then
            row = CreateFrame("Frame", nil, frame.list.content)
            row:SetSize(WIDTH - 50, ROW_HEIGHT)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
            row.who = Widgets.CreateFontString(row, "GameFontNormalSmall")
            row.who:SetPoint("TOPLEFT", 2, -2); row.who:SetJustifyH("LEFT")
            row.text = Widgets.CreateFontString(row, "GameFontHighlightSmall")
            row.text:SetPoint("TOPLEFT", row.who, "BOTTOMLEFT", 0, -2); row.text:SetPoint("RIGHT", -4, 0); row.text:SetJustifyH("LEFT")
            frame.rows[index] = row
        end
        row.who:SetText(("%s  |cff808080%s|r"):format(short(entry.who), BoxRows.AgoText(math.max(0, now - entry.t))))
        row.text:SetText(addon.Utility.Escape(entry.text))
        row:Show()
    end
    for index = #history + 1, #frame.rows do frame.rows[index]:Hide() end
    frame.list:SetContentHeight(#history * ROW_HEIGHT)
end

---@param boxJobID string
function BoxWindow.Show(boxJobID)
    build()
    shownJobID = boxJobID
    frame:Show()
    BoxWindow.Refresh()
end

-- /ps boxes [n]: my lockbox jobs in the chat; with a number the window shows that one (default: the newest)
---@param argument string|nil
addon.SlashCommands.boxes = function(argument)
    local myName = addon.Utility.Me()
    if not (addon.boxJobs and myName) then return end
    local jobs = addon.boxJobs:List(myName, true)
    if #jobs == 0 then addon.Print(Text["No lockbox jobs."]) return end
    for index, view in ipairs(addon.BoxRows.Build(jobs, myName, addon.Utility.Now(), itemName)) do
        addon.Print(("%d. %s, %s: %s"):format(index, view.stateText, addon.Utility.ShortName(view.other) or view.other, view.boxesText))
    end
    local chosen = jobs[tonumber(argument) or 1]
    if chosen then BoxWindow.Show(chosen.id) end
end

if addon.Events then addon.Events.On("DATA_CHANGED", function() BoxWindow.Refresh() end) end
