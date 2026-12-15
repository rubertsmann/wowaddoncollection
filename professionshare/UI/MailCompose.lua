local addonName, addon = ...

-- The compose view of one order mail, laid over the mailbox panel's list by "Create mail": three sections, "Mats" (the
-- order's reagents), "Crafted" (its crafted item) and "Items to send". The recommended items (reagents for a reagent
-- mail, the item for an item mail) start in "Items to send". A click on a line (also with Shift) moves it between its
-- section and "Items to send"; a shift-click on a bag item adds that stack. "+" on a reagent line shows the reagents
-- it is made from one level deeper (as deep as known recipes go), indented under it. The button below reads "Create Empty Mail" while nothing is chosen, else "Create Mail" (fills the Send Mail form
-- with exactly those items), then "Send".
---@class MailComposeModule
local MailCompose = {}
addon.MailCompose = MailCompose

local Text, Format = addon.Text, addon.Locale.Format
local Widgets = LibStub("LibGuildSync-1.0").Widgets

local LINE_HEIGHT, HEADER_HEIGHT, SCROLL_BAR = 20, 18, 26
local UPPER_HEIGHT, SEND_HEIGHT = 120, 100
local TOGGLE_SIZE, INDENT = 14, 14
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
    if not state.jobID or not addon.UI.RequireSharing() then return end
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
    line:SetSize(parent:GetWidth(), LINE_HEIGHT)
    line:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local hover = line:CreateTexture(nil, "HIGHLIGHT"); hover:SetAllPoints(); hover:SetColorTexture(1, 1, 1, 0.08)
    -- "+" breaks a reagent down into its own reagents (one level), "-" folds them away again
    line.toggle = CreateFrame("Button", nil, line)
    line.toggle:SetSize(TOGGLE_SIZE, TOGGLE_SIZE)
    line.toggle.text = Widgets.CreateFontString(line.toggle, "GameFontNormal")
    line.toggle.text:SetPoint("CENTER", 0, 0)
    line.toggle:SetScript("OnClick", function(self) MailCompose.ToggleTree(self:GetParent().key) end)
    line.toggle:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self:GetParent().expanded and Text["Hide the reagents of this item."]
            or Text["Show the reagents this item is made from."], 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    line.toggle:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    line.icon = line:CreateTexture(nil, "ARTWORK"); line.icon:SetSize(16, 16); line.icon:SetPoint("LEFT", 2, 0)
    -- the stack's auction value at the right edge (empty without Auctionator or a price)
    line.price = Widgets.CreateFontString(line, "GameFontHighlightSmall")
    line.price:SetPoint("RIGHT", -2, 0); line.price:SetJustifyH("RIGHT")
    line.label = Widgets.CreateFontString(line, "GameFontHighlightSmall")
    line.label:SetPoint("LEFT", line.icon, "RIGHT", 4, 0); line.label:SetPoint("RIGHT", line.price, "LEFT", -6, 0)
    line.label:SetJustifyH("LEFT")
    if line.label.SetWordWrap then line.label:SetWordWrap(false) end
    line:SetScript("OnClick", function(self, mouseButton)
        if self.itemID and addon.ItemClicks.Item({ itemID = self.itemID }, mouseButton) then return end
        if self.key and addon.Model.ComposeToggle(state.entries, state.selection, self.key) then selectionChanged() end
    end)
    line:SetScript("OnEnter", function(self)
        if not self.itemID or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.itemID) else GameTooltip:SetText(self.label:GetText() or "") end
        GameTooltip:AddLine(self.inSend and Text["Click: take it out of the mail."] or Text["Click: put it into the mail."], 0.6, 0.8, 1, true)
        addon.ItemClicks.AddTooltipHint(GameTooltip, { itemID = self.itemID })
        GameTooltip:Show()
    end)
    line:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    return line
end

-- The view lies over the panel's list (same panel, no second window): back button and title, Mats and Crafted in one
-- scroll area, "Items to send" in a second one that is always shown, the hint and the main button at the bottom.
local function build()
    if frame then return end
    local panelFrame = addon.MailPanel.Frame and addon.MailPanel.Frame()
    if not panelFrame then return end
    frame = CreateFrame("Frame", addon.FRAME_PREFIX .. "MailComposeFrame", panelFrame)
    frame:SetPoint("TOPLEFT", panelFrame, "TOPLEFT", 4, -24)
    frame:SetPoint("BOTTOMRIGHT", panelFrame, "BOTTOMRIGHT", -4, 4)
    frame:SetFrameLevel(panelFrame:GetFrameLevel() + 30)
    frame:EnableMouse(true)   -- clicks stay on the view, not on the rows under it
    local background = frame:CreateTexture(nil, "BACKGROUND"); background:SetAllPoints()
    background:SetColorTexture(0.06, 0.06, 0.07, 1)
    frame:SetScript("OnHide", function() state.jobID, state.sending = nil, false end)
    local width = panelFrame:GetWidth() - 8
    frame.backButton = Widgets.CreateButton(frame, Text["Back"], 60, 20, function() frame:Hide() end)
    frame.backButton:SetPoint("TOPLEFT", 6, -4)
    frame.title = Widgets.CreateFontString(frame, "GameFontNormal")
    frame.title:SetPoint("LEFT", frame.backButton, "RIGHT", 8, 0); frame.title:SetPoint("RIGHT", frame, "RIGHT", -8, 0)
    frame.title:SetJustifyH("LEFT")
    if frame.title.SetWordWrap then frame.title:SetWordWrap(false) end
    frame.upper = addon.MailPanel.CreateScrollArea(frame, width - SCROLL_BAR - 8, UPPER_HEIGHT)
    frame.upper:SetPoint("TOPLEFT", 8, -30)
    frame.sendHeader = Widgets.CreateFontString(frame, "GameFontNormalSmall")
    frame.sendHeader:SetPoint("TOPLEFT", 8, -30 - UPPER_HEIGHT - 6); frame.sendHeader:SetJustifyH("LEFT")
    frame.sendHeader:SetText(Text["Items to send"])
    frame.send = addon.MailPanel.CreateScrollArea(frame, width - SCROLL_BAR - 8, SEND_HEIGHT)
    frame.send:SetPoint("TOPLEFT", 8, -30 - UPPER_HEIGHT - 6 - HEADER_HEIGHT)
    frame.mainButton = Widgets.CreateButton(frame, Text["Create Mail"], 150, 22, onMainClick)
    frame.mainButton:SetPoint("BOTTOMLEFT", 8, 6)
    -- what the mail is worth at the auction house (Auctionator), right of the button
    frame.summary = Widgets.CreateFontString(frame, "GameFontHighlightSmall")
    frame.summary:SetPoint("LEFT", frame.mainButton, "RIGHT", 8, 0); frame.summary:SetPoint("RIGHT", frame, "RIGHT", -8, 0)
    frame.summary:SetJustifyH("RIGHT")
    if frame.summary.SetWordWrap then frame.summary:SetWordWrap(false) end
    frame.hint = Widgets.CreateFontString(frame, "GameFontDisableSmall")
    frame.hint:SetJustifyH("LEFT"); frame.hint:SetPoint("BOTTOMLEFT", frame.mainButton, "TOPLEFT", 0, 4)
    frame.hint:SetPoint("RIGHT", frame, "RIGHT", -8, 0)
    frame.hint:SetText(Text["Click a line to move it. Shift-click an item in your bags to add it to the mail."])
    frame.headers, frame.emptyTexts = {}, {}
    for _, key in ipairs({ "mats", "crafted" }) do
        frame.headers[key] = Widgets.CreateFontString(frame.upper.content, "GameFontNormalSmall")
        frame.headers[key]:SetJustifyH("LEFT")
        frame.emptyTexts[key] = Widgets.CreateFontString(frame.upper.content, "GameFontDisableSmall")
        frame.emptyTexts[key]:SetJustifyH("LEFT")
    end
    frame.emptyTexts.send = Widgets.CreateFontString(frame.send.content, "GameFontDisableSmall")
    frame.emptyTexts.send:SetJustifyH("LEFT"); frame.emptyTexts.send:SetPoint("TOPLEFT", 4, -2)
    frame.emptyTexts.send:SetText(Text["Nothing chosen: the mail goes out empty."])
    frame.lines = { upper = {}, send = {} }
    frame:Hide()
end

-- the pooled line `index` of a scroll area
---@param pool table[]
---@param area table
---@param index integer
---@return table
local function poolLine(pool, area, index)
    local line = pool[index] or createLine(area.content)
    pool[index] = line
    return line
end

---@param line table
---@param composeLine ComposeLine
---@param inSend boolean
local function fillLine(line, composeLine, inSend)
    line.key, line.itemID, line.inSend, line.composeLine = composeLine.key, composeLine.itemID, inSend, composeLine
    line.expanded = composeLine.expanded
    local indent = 2 + (composeLine.depth or 0) * INDENT
    local hasToggle = composeLine.category == "mats" and (composeLine.expandable or composeLine.expanded)
    line.toggle:ClearAllPoints(); line.toggle:SetPoint("LEFT", indent, 0)
    line.toggle.text:SetText(composeLine.expanded and "-" or "+")
    line.toggle:SetShown(hasToggle and true or false)
    line.icon:ClearAllPoints(); line.icon:SetPoint("LEFT", indent + TOGGLE_SIZE + 2, 0)
    line.icon:SetTexture((addon.Api.ItemIcon and addon.Api.ItemIcon(composeLine.itemID)) or QUESTION_MARK_ICON)
    local text
    if inSend then
        local tag = composeLine.category == "mats" and Text["Mats"] or composeLine.category == "crafted" and Text["Crafted"] or Text["Bags"]
        text = ("%dx %s  |cff888888(%s)|r"):format(composeLine.count, composeLine.name, tag)
    else
        local color = composeLine.have > 0 and "ffffff" or "808080"
        text = ("|cff%s%s|r  %s"):format(color, composeLine.name, addon.Model.ComposeCountText(composeLine.have, composeLine.need))
    end
    line.label:SetText(text)
    line.price:SetText(composeLine.value and ((inSend and "" or "|cff999999") .. addon.Model.MoneyText(composeLine.value)) or "")
    line.icon:SetDesaturated(not inSend and composeLine.have == 0)
    line:Show()
end

function MailCompose.Refresh()
    if not frame or not frame:IsShown() then return end
    local MailSender = addon.MailSender
    local job = currentJob()
    local collapsed = type(addon.db) == "table" and type(addon.db.ui) == "table" and addon.db.ui.mailPanelCollapsed == true
    if collapsed or not MailSender.MailboxOpen() or not job or job.closed or (state.sending and not formIsMine()) then
        frame:Hide()
        return
    end
    if state.sending and MailSender.state == "ready" then state.sending = false end   -- the send failed: try again
    frame.title:SetText(Format(Text["Mail to {name}: {qty}x {label}"], { name = addon.Utility.ShortName(job.recipient), qty = job.qty,
        label = addon.Utility.Escape(addon.Model.MailJobRecipeName(addon.Store, job)) }))
    local priceOf = addon.Api.HasAuctionPrices() and addon.Api.AuctionPrice or nil
    local view = addon.Model.ComposeView(state.entries, state.selection, addon.Api.ItemName, MailSender.MailableCounts(), priceOf)
    if view.priced then
        local summary = Format(Text["Mail: {value}"], { value = addon.Model.MoneyText(view.mailValue) })
        if view.unpriced > 0 then
            summary = summary .. "  |cff999999" .. Format(Text["({n} without price)"], { n = view.unpriced }) .. "|r"
        end
        frame.summary:SetText(summary)
    else
        frame.summary:SetText("")
    end
    -- Mats and Crafted share one scroll area
    local top, used = 0, 0
    for _, section in ipairs({ { key = "mats", title = Text["Mats"], lines = view.mats },
        { key = "crafted", title = Text["Crafted"], lines = view.crafted } }) do
        local header = frame.headers[section.key]
        header:ClearAllPoints(); header:SetPoint("TOPLEFT", 2, top); header:SetText(section.title)
        top = top - HEADER_HEIGHT
        local emptyText = frame.emptyTexts[section.key]
        emptyText:ClearAllPoints(); emptyText:SetPoint("TOPLEFT", 6, top)
        emptyText:SetText(Text["All in the mail."]); emptyText:SetShown(#section.lines == 0)
        if #section.lines == 0 then top = top - LINE_HEIGHT end
        for _, composeLine in ipairs(section.lines) do
            used = used + 1
            local line = poolLine(frame.lines.upper, frame.upper, used)
            line:ClearAllPoints(); line:SetPoint("TOPLEFT", 0, top)
            fillLine(line, composeLine, false)
            top = top - LINE_HEIGHT
        end
        top = top - 4
    end
    for index = used + 1, #frame.lines.upper do frame.lines.upper[index]:Hide(); frame.lines.upper[index].key = nil end
    frame.upper:SetContentHeight(-top)
    -- Items to send: its own scroll area, always shown
    for index, composeLine in ipairs(view.send) do
        local line = poolLine(frame.lines.send, frame.send, index)
        line:ClearAllPoints(); line:SetPoint("TOPLEFT", 0, -(index - 1) * LINE_HEIGHT)
        fillLine(line, composeLine, true)
    end
    for index = #view.send + 1, #frame.lines.send do frame.lines.send[index]:Hide(); frame.lines.send[index].key = nil end
    frame.emptyTexts.send:SetShown(#view.send == 0)
    frame.send:SetContentHeight(#view.send * LINE_HEIGHT)
    local button = frame.mainButton
    if formIsMine() and (MailSender.state == "ready" or MailSender.state == "sending") then
        button:SetText(Text["Send"])
        button:SetEnabled(MailSender.state == "ready")
    else
        button:SetText(next(view.items) and Text["Create Mail"] or Text["Create Empty Mail"])
        button:SetEnabled(MailSender.state ~= "filling" and MailSender.state ~= "sending")
    end
end

-- Opens the view for a queued job, or for an offer (MailQueue:Candidates), which is queued first.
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

-- "+" / "-" on a reagent line: shows its reagents one level deeper, or folds them (and what of them was chosen) away.
---@param key string|nil
function MailCompose.ToggleTree(key)
    local job = currentJob()
    if not key or not job then return end
    local Model = addon.Model
    local changed = Model.ComposeCollapse(state.entries, state.selection, key)
        or Model.ComposeExpand(addon.Store, job, state.entries, state.selection, key, addon.MailSender.MailableCounts())
    if changed then selectionChanged() end
end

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
