local addonName, addon = ...

-- The compose window of one order mail, opened from "Create mail" in the mailbox panel: three sections, "Mats" (the
-- order's reagents), "Crafted" (its crafted item) and "Items to send". The recommended items (reagents for a reagent
-- mail, the item for an item mail) start in "Items to send". A click on a line (also with Shift) moves it between its
-- section and "Items to send"; a shift-click on a bag item adds that stack. The button below reads "Create Empty Mail"
-- while nothing is chosen, else "Create Mail" (fills the Send Mail form with exactly those items), then "Send".
---@class MailComposeModule
local MailCompose = {}
addon.MailCompose = MailCompose

local Text, Format = addon.Text, addon.Locale.Format
local Widgets = LibStub("LibGuildSync-1.0").Widgets

local WIDTH, LINE_HEIGHT, HEADER_HEIGHT = 330, 20, 18
local QUESTION_MARK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

---@type table|nil
local frame
---@class ComposeState
---@field jobID string|nil
---@field entries ComposeEntry[]
---@field selection table<string, integer>
---@field sending boolean Send was clicked; the window closes once the mail went out
local state = { jobID = nil, entries = {}, selection = {}, sending = false }
MailCompose.state = state

---@return MailJob|nil
local function currentJob()
    local mailQueue = addon.MailSender.Queue()
    return mailQueue and state.jobID and mailQueue:Get(state.jobID) or nil
end

---@return boolean the Send Mail form holds this window's mail
local function formIsMine()
    local current = addon.MailSender.current
    return current ~= nil and current.jobID == state.jobID
end

-- the chosen items changed: a form filled for the old choice goes back to the bags
local function selectionChanged()
    if formIsMine() then addon.MailSender.Release(state.jobID) end
    MailCompose.Refresh()
end

---@param reason string|nil
local function explain(reason)
    if reason == "notEmpty" then addon.Print(Text["The mail form holds other items: take them out first."])
    elseif reason == "nothingInBags" then addon.Print(Text["Nothing in your bags for this mail."])
    elseif reason == "money" then addon.Print(Text["Gold or COD in the mail: send it with the mailbox's own Send button."]) end
end

local function onMainClick()
    local MailSender = addon.MailSender
    if not state.jobID then return end
    if formIsMine() and MailSender.state == "ready" then
        state.sending = true
        local sent, reason = MailSender.Send()
        if not sent then state.sending = false; explain(reason) end
        return
    end
    local view = addon.Model.ComposeView(state.entries, state.selection, addon.Api.ItemName, MailSender.MailableCounts())
    if next(view.items) == nil then
        local _, reason = MailSender.CreateEmpty(state.jobID)
        explain(reason)
    else
        local _, reason = MailSender.FillJob(state.jobID, view.items)
        explain(reason)
    end
end

---@param parent table
---@return table
local function createLine(parent)
    local line = CreateFrame("Button", nil, parent)
    line:SetSize(WIDTH - 24, LINE_HEIGHT)
    line:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local hover = line:CreateTexture(nil, "HIGHLIGHT"); hover:SetAllPoints(); hover:SetColorTexture(1, 1, 1, 0.08)
    line.icon = line:CreateTexture(nil, "ARTWORK"); line.icon:SetSize(16, 16); line.icon:SetPoint("LEFT", 2, 0)
    line.label = Widgets.CreateFontString(line, "GameFontHighlightSmall")
    line.label:SetPoint("LEFT", line.icon, "RIGHT", 4, 0); line.label:SetPoint("RIGHT", -2, 0); line.label:SetJustifyH("LEFT")
    if line.label.SetWordWrap then line.label:SetWordWrap(false) end
    line:SetScript("OnClick", function(self)
        if self.key and addon.Model.ComposeToggle(state.entries, state.selection, self.key) then selectionChanged() end
    end)
    line:SetScript("OnEnter", function(self)
        if not self.itemID or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.itemID) else GameTooltip:SetText(self.label:GetText() or "") end
        GameTooltip:AddLine(self.inSend and Text["Click: take it out of the mail."] or Text["Click: put it into the mail."], 0.6, 0.8, 1, true)
        GameTooltip:Show()
    end)
    line:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    return line
end

local function build()
    if frame then return end
    frame = Widgets.CreateDialogFrame(addon.FRAME_PREFIX .. "MailComposeFrame", addon.Log)
    frame:SetWidth(WIDTH)
    frame:SetFrameStrata("HIGH")
    frame:SetScript("OnHide", function() state.jobID, state.sending = nil, false end)
    frame.title = Widgets.CreateFontString(frame, "GameFontNormal")
    frame.title:SetPoint("TOPLEFT", 12, -6); frame.title:SetPoint("RIGHT", -28, 0); frame.title:SetJustifyH("LEFT")
    if frame.title.SetWordWrap then frame.title:SetWordWrap(false) end
    frame.headers = {}
    for _, key in ipairs({ "mats", "crafted", "send" }) do
        frame.headers[key] = Widgets.CreateFontString(frame, "GameFontNormalSmall")
        frame.headers[key]:SetJustifyH("LEFT")
    end
    frame.hint = Widgets.CreateFontString(frame, "GameFontDisableSmall")
    frame.hint:SetJustifyH("LEFT"); frame.hint:SetWidth(WIDTH - 24)
    frame.hint:SetText(Text["Click a line to move it. Shift-click an item in your bags to add it to the mail."])
    frame.emptyTexts = {}
    for _, key in ipairs({ "mats", "crafted", "send" }) do
        frame.emptyTexts[key] = Widgets.CreateFontString(frame, "GameFontDisableSmall")
        frame.emptyTexts[key]:SetJustifyH("LEFT")
    end
    frame.lines = {}
    frame.mainButton = Widgets.CreateButton(frame, Text["Create Mail"], 150, 22, onMainClick)
end

---@param line table
---@param composeLine ComposeLine
---@param inSend boolean
local function fillLine(line, composeLine, inSend)
    line.key, line.itemID, line.inSend = composeLine.key, composeLine.itemID, inSend
    line.icon:SetTexture((addon.Api.ItemIcon and addon.Api.ItemIcon(composeLine.itemID)) or QUESTION_MARK_ICON)
    local text
    if inSend then
        local tag = composeLine.category == "mats" and Text["Mats"] or composeLine.category == "crafted" and Text["Crafted"] or Text["Bags"]
        text = ("%dx %s  |cff888888(%s)|r"):format(composeLine.count, composeLine.name, tag)
    else
        local color = composeLine.have > 0 and "ffffff" or "808080"
        text = ("|cff%s%s|r  |cff888888%s|r"):format(color, composeLine.name,
            Format(Text["have {have}, order needs {need}"], { have = composeLine.have, need = composeLine.need }))
    end
    line.label:SetText(text)
    line.icon:SetDesaturated(not inSend and composeLine.have == 0)
    line:Show()
end

function MailCompose.Refresh()
    if not frame or not frame:IsShown() then return end
    local MailSender = addon.MailSender
    local job = currentJob()
    if not MailSender.MailboxOpen() or not job or job.closed or (state.sending and not formIsMine()) then
        frame:Hide()
        return
    end
    if state.sending and MailSender.state == "ready" then state.sending = false end   -- the send failed: try again
    local panelFrame = addon.MailPanel.Frame and addon.MailPanel.Frame()
    frame:ClearAllPoints()
    if panelFrame and panelFrame:IsShown() then frame:SetPoint("TOPLEFT", panelFrame, "TOPRIGHT", 4, 0)
    else frame:SetPoint("CENTER", UIParent, "CENTER", 200, 0) end
    frame.title:SetText(Format(Text["Mail to {name}: {qty}x {label}"], { name = addon.Utility.ShortName(job.recipient), qty = job.qty,
        label = addon.Utility.Escape(addon.Model.MailJobRecipeName(addon.Store, job)) }))
    local view = addon.Model.ComposeView(state.entries, state.selection, addon.Api.ItemName, MailSender.MailableCounts())
    local sections = {
        { key = "mats", title = Text["Mats"], lines = view.mats, empty = Text["All in the mail."] },
        { key = "crafted", title = Text["Crafted"], lines = view.crafted, empty = Text["All in the mail."] },
        { key = "send", title = Text["Items to send"], lines = view.send, empty = Text["Nothing chosen: the mail goes out empty."] },
    }
    local top, used = -30, 0
    for _, section in ipairs(sections) do
        local header = frame.headers[section.key]
        header:ClearAllPoints(); header:SetPoint("TOPLEFT", 12, top); header:SetText(section.title)
        top = top - HEADER_HEIGHT
        local emptyText = frame.emptyTexts[section.key]
        emptyText:ClearAllPoints(); emptyText:SetPoint("TOPLEFT", 16, top)
        emptyText:SetText(section.empty); emptyText:SetShown(#section.lines == 0)
        if #section.lines == 0 then top = top - LINE_HEIGHT end
        for _, composeLine in ipairs(section.lines) do
            used = used + 1
            local line = frame.lines[used] or createLine(frame)
            frame.lines[used] = line
            line:ClearAllPoints(); line:SetPoint("TOPLEFT", 12, top)
            fillLine(line, composeLine, section.key == "send")
            top = top - LINE_HEIGHT
        end
        top = top - 6
    end
    for index = used + 1, #frame.lines do frame.lines[index]:Hide(); frame.lines[index].key = nil end
    frame.hint:ClearAllPoints(); frame.hint:SetPoint("TOPLEFT", 12, top)
    top = top - (frame.hint:GetStringHeight() or 12) - 8
    local button = frame.mainButton
    if formIsMine() and (MailSender.state == "ready" or MailSender.state == "sending") then
        button:SetText(Text["Send"])
        button:SetEnabled(MailSender.state == "ready")
    else
        button:SetText(next(view.items) and Text["Create Mail"] or Text["Create Empty Mail"])
        button:SetEnabled(MailSender.state ~= "filling" and MailSender.state ~= "sending")
    end
    button:ClearAllPoints(); button:SetPoint("TOPLEFT", 12, top)
    frame:SetHeight(-top + 34)
end

-- Opens the window for a queued job, or for an offer (MailQueue:Candidates), which is queued first.
---@param jobID string
---@param offer? MailJob
function MailCompose.Open(jobID, offer)
    local MailSender = addon.MailSender
    if offer and not MailSender.Adopt(offer) then return end
    local mailQueue = MailSender.Queue()
    local job = mailQueue and mailQueue:Get(jobID)
    if not job or job.closed then return end
    build()
    if not frame then return end
    if state.jobID ~= jobID then
        state.jobID, state.sending = jobID, false
        state.entries = addon.Model.ComposeEntries(addon.Store, job, MailSender.MailableCounts())
        state.selection = addon.Model.ComposeDefaultSelection(state.entries)
    end
    frame:Show()
    MailCompose.Refresh()
end

function MailCompose.Close() if frame then frame:Hide() end end

-- A shift-click on a bag item while the window is open adds that stack to "Items to send". The client opens its stack
-- split box on the same click; it is closed again right after.
---@param link any
---@param itemLocation any
function MailCompose.OnModifiedItemClick(link, itemLocation)
    if not frame or not frame:IsShown() or not state.jobID then return end
    if not (IsShiftKeyDown and IsShiftKeyDown()) then return end
    local MailSender = addon.MailSender
    local bagStack
    if type(itemLocation) == "table" and type(itemLocation.GetBagAndSlot) == "function" then
        local ok, bagID, slot = pcall(itemLocation.GetBagAndSlot, itemLocation)
        if ok and bagID and slot then bagStack = MailSender.StackAt(bagID, slot) end
    end
    local itemID = bagStack and bagStack.itemID or tonumber(tostring(link or ""):match("item:(%d+)"))
    if not itemID or (bagStack and bagStack.bound == true) then return end
    local bagTotal = MailSender.MailableCounts()[itemID] or 0
    if addon.Model.ComposeAddFromBags(state.entries, state.selection, itemID, bagStack and bagStack.count or bagTotal, bagTotal) then
        selectionChanged()
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function() if StackSplitFrame and StackSplitFrame:IsShown() then StackSplitFrame:Hide() end end)
        end
    end
end

if hooksecurefunc and type(HandleModifiedItemClick) == "function" then
    hooksecurefunc("HandleModifiedItemClick", function(link, itemLocation) MailCompose.OnModifiedItemClick(link, itemLocation) end)
end
if addon.Events then addon.Events.On("DATA_CHANGED", function() MailCompose.Refresh() end) end
