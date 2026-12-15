local addonName, addon = ...

-- The lockbox view of the mailbox panel (its Lockboxes side tab, UI/MailTabs.lua), in the order panel's place, with
-- two sub-tabs: Sending (open at every mailbox visit) and Unlocking (the rogue's work), whose tab and the side tab
-- carry a count of the jobs waiting for me as the rogue, unless that is switched off in Options > Mailbox.
--   Sending: the lockboxes in my bags as icons (click to include, up to 12; grey = left out), a rogue (a dropdown of the
--   guild's rogues, who can open every chosen box first), Create mail and Send; the job exists once the mail went out.
--   Unlocking: every mail of boxes sent to me with its boxes (grey = still locked) and one secure button per row that
--   walks that mail: Unlock (Pick Lock on its next locked box, one click per box, out of combat), then Create mail (the
--   mail back with the boxes), then Send. Details (UI/BoxWindow.lua), Cancel (sender, no progress), Return (rogue,
--   gives up).
---@class LockboxPanelModule
local LockboxPanel = {}
addon.LockboxPanel = LockboxPanel

local Text, Format = addon.Text, addon.Locale.Format
local Widgets = LibStub("LibGuildSync-1.0").Widgets

local PANEL_WIDTH, LINE_HEIGHT, ROW_HEIGHT = 420, 18, 32
local ARROW_SIZE, LABEL_WIDTH, SLOT_SIZE, SLOT_GAP, BUTTON_WIDTH, ACTION_WIDTH = 16, 104, 26, 3, 62, 80
-- a frameless arrow pointing right; flipped for incoming, tinted red or green
local ARROW = "Interface\\ChatFrame\\ChatFrameExpandArrow"
local ICON_SIZE, ICON_GAP = 36, 6
local ICONS_PER_ROW = math.floor((PANEL_WIDTH - 24 + ICON_GAP) / (ICON_SIZE + ICON_GAP))
local MAXIMUM_BOX_KINDS, MAXIMUM_JOB_ROWS = 2 * ICONS_PER_ROW, 6
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

---@type table|nil
local panel
---@type table<integer, boolean> lockbox kinds the player chose to send
local selected = {}
---@type string|nil the chosen rogue
local chosenRogue
---@type "sending"|"unlocking" the sub-tab shown; back to sending when the mailbox closes
local subTab = "sending"

---@param itemID integer
---@return string
local function itemName(itemID) return addon.Api.ItemName(itemID) or ("#" .. itemID) end

---@param owner table
---@param title string
---@param body? string
local function addTooltip(owner, title, body)
    owner:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title)
        if body then GameTooltip:AddLine(body, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

---@param boxJob BoxJob
local function changedJob(boxJob)
    if addon.Communication.BroadcastBoxJob then addon.Communication.BroadcastBoxJob(boxJob) end
    addon.Events.Fire("DATA_CHANGED", "boxes")
end

------------------------------------------------------------------ sender

-- { [itemID] = count } of the lockboxes in my bags
---@return table<integer, integer>
local function bagBoxCounts()
    local counts = {}
    for _, box in ipairs(addon.Api.BagLockboxes()) do counts[box.itemID] = (counts[box.itemID] or 0) + 1 end
    return counts
end

-- what goes into the mail: the chosen kinds, all of each, up to 12 boxes in item id order
---@param counts table<integer, integer>
---@return table<integer, integer> boxes
---@return integer[] itemIDs
local function boxesToSend(counts)
    local boxes, itemIDs, left = {}, {}, addon.Lockboxes.MAXIMUM_BOXES
    for _, itemID in ipairs(addon.Utility.SortedKeys(counts)) do
        if selected[itemID] and left > 0 then
            local count = math.min(counts[itemID], left)
            boxes[itemID], left = count, left - count
            itemIDs[#itemIDs + 1] = itemID
        end
    end
    return boxes, itemIDs
end

-- the guild's rogues as the dropdown ranks them for `itemIDs`
---@param itemIDs integer[]
---@return LockboxRogue[]
local function rogues(itemIDs)
    local candidates = {}
    for _, record in ipairs(addon.Store.ListCharacters()) do
        if record.class == "ROGUE" then
            candidates[#candidates + 1] = { name = record.name, skill = record.lp, online = addon.Api.IsOnline(record.name) == true,
                lastSeen = record.rev }
        end
    end
    return addon.Lockboxes.RankRogues(candidates, itemIDs, addon.Utility.Me())
end

---@param rogue LockboxRogue
---@return string
local function rogueLabel(rogue)
    local skill = rogue.skill and tostring(rogue.skill) or "?"
    local text = ("%s (%s)"):format(addon.Utility.ShortName(rogue.name) or rogue.name, skill)
    if rogue.canOpen == false then return "|cff808080" .. text .. "|r" end
    if rogue.online then return "|cff33ff99" .. text .. "|r" end
    return text
end

local function createBoxMail()
    if not addon.UI.RequireSharing() then return end
    local counts = bagBoxCounts()
    local boxes, itemIDs = boxesToSend(counts)
    if #itemIDs == 0 or not chosenRogue then return end
    local mailQueue, myName = addon.MailSender.Queue(), addon.Utility.Me()
    if not (mailQueue and myName) then return end
    for _, job in ipairs(mailQueue:Open()) do   -- one lockbox mail in the making at a time
        if job.mode == "box" then addon.MailSender.Release(job.id); mailQueue:Remove(job.id) end
    end
    local jobID = addon.MailQueue.NewBoxJobID(myName, addon.Utility.Now())
    local mailJob = addon.MailQueue.BoxMailJob(jobID, chosenRogue, boxes, Text["Lockboxes"], addon.Utility.Now())
    if not mailJob or not mailQueue:Add(mailJob) then return end
    local started, reason = addon.MailSender.FillJob(mailJob.id)
    if not started then addon.Log.Information("box.create", "the lockbox mail could not be filled", { reason = reason }) end
    addon.Events.Fire("DATA_CHANGED", "mail")
end

---@return boolean
local function boxMailReady()
    local MailSender = addon.MailSender
    local current = MailSender.current
    local mailQueue = MailSender.Queue()
    local job = current and mailQueue and mailQueue:Get(current.jobID)
    return MailSender.state == "ready" and job ~= nil and (job.mode == "box" or job.mode == "boxret")
end

------------------------------------------------------------------ rogue

-- What the Send Mail form holds of the mail `mailJobID`: "ready", "filling" or nil.
---@param mailJobID string
---@return "ready"|"filling"|nil
local function formHolds(mailJobID)
    local MailSender = addon.MailSender
    if not (MailSender.current and MailSender.current.jobID == mailJobID) then return nil end
    if MailSender.state == "ready" then return "ready" end
    if MailSender.state == "filling" then return "filling" end
    return nil
end

-- Sets up the secure button of job row `index` for `action` (BoxRows.RogueAction; nil hides it). Out of combat only:
-- a secure button's attributes and visibility are locked in combat. Unlock casts Pick Lock on the job's next locked
-- box in the bags (a macro: a protected action needs the click); Create mail and Send run in PostClick.
---@param index integer
---@param boxJob BoxJob|nil
---@param action BoxRogueAction|nil
---@param bagBoxes BagLockbox[]
local function setUpActionButton(index, boxJob, action, bagBoxes)
    local button = panel and panel.actionButtons[index]
    if not button or addon.SecureDock.InCombat() then return end
    button.jobID, button.action = boxJob and boxJob.id, action
    button:SetAttribute("type", nil)
    if not (boxJob and action) then button:Hide() return end
    button:Show()
    local enabled, tipBody = true, nil
    if action.kind == "unlock" then
        local step = addon.boxJobs:NextStep(bagBoxes, addon.Utility.Me(), boxJob.id)
        local pickLock = addon.Api.PickLockName()
        Widgets.SetButtonLabel(button, Format(Text["Unlock ({n})"], { n = action.left }))
        if step and pickLock then
            button:SetAttribute("type", "macro")
            button:SetAttribute("macrotext", ("/cast %s\n/use %d %d"):format(pickLock, step.bag, step.slot))
            tipBody = Format(Text["Pick Lock on {box}. One click per box; when all are unlocked this button creates the mail back."],
                { box = itemName(step.itemID) })
        else
            enabled = false
            tipBody = Text["None of this mail's locked boxes is in your bags (still in the mailbox, or you cannot pick locks)."]
        end
    elseif action.kind == "send" then
        Widgets.SetButtonLabel(button, Text["Send"])
        tipBody = Text["Sends the unlocked boxes back to their owner."]
    else
        Widgets.SetButtonLabel(button, Text["Create mail"])
        enabled = action.kind == "fill"
        tipBody = Text["Fills the Send Mail form with the boxes, back to their owner."]
    end
    button:SetEnabled(enabled)
    button.tipBody = tipBody
end

---@param index integer
---@return table|nil
local function createActionButton(index)
    local ok, button = pcall(CreateFrame, "Button", nil, addon.SecureDock.Holder(), "SecureActionButtonTemplate,UIPanelButtonTemplate")
    if not (ok and button) then
        addon.Log.Error("lockbox.actionButton", "the secure row button could not be created", { error = tostring(button) })
        return nil
    end
    button:SetSize(ACTION_WIDTH - 2, 20)
    button:RegisterForClicks("AnyDown")   -- on Forever a secure action runs on the press
    button:HookScript("PreClick", function(self)
        if self.action and self.action.kind == "unlock" and self.jobID then addon.BoxUnlocker.Expect(self.jobID) end
    end)
    button:HookScript("PostClick", function(self)
        local action, jobID = self.action, self.jobID
        if not (action and jobID) then return end
        if action.kind == "fill" then
            addon.MailSender.FillJob(jobID .. ":boxret")
        elseif action.kind == "send" then
            if addon.UI.RequireSharing() then addon.MailSender.Send() end
        elseif C_Timer then
            C_Timer.After(1.5, function() LockboxPanel.Refresh() end)
        end
    end)
    button:SetScript("OnEnter", function(self)
        if not (GameTooltip and self.tipBody) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(Text["Lockboxes"])
        GameTooltip:AddLine(self.tipBody, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    addon.SecureDock.Register(button, panel, function(self)
        local row = panel.jobRows[index]
        if row then self:SetAllPoints(row.buttons[1]) end
    end)
    return button
end

------------------------------------------------------------------ building

-- the tooltip of a lockbox icon: the item, the skill it needs, what a click does
---@param button table
local function showBoxTooltip(button)
    if not GameTooltip then return end
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then GameTooltip:SetItemByID(button.itemID)
    else GameTooltip:SetHyperlink("item:" .. button.itemID) end
    local skill = addon.Lockboxes.Skill(button.itemID)
    GameTooltip:AddLine(Format(Text["Needs Lockpicking {skill}"], { skill = skill and tostring(skill) or "?" }), 1, 0.82, 0)
    GameTooltip:AddLine(selected[button.itemID] and Text["Included: click to leave it out."] or Text["Click to include it."], 0.6, 0.6, 0.6)
    addon.ItemClicks.AddTooltipHint(GameTooltip, { itemID = button.itemID })
    GameTooltip:Show()
end

-- one lockbox kind as an icon with its count; grey while left out, coloured with a glow once included
---@param index integer
---@return table
local function createBoxButton(index)
    local button = CreateFrame("Button", nil, panel)
    button:SetSize(ICON_SIZE, ICON_SIZE)
    button.icon = button:CreateTexture(nil, "ARTWORK"); button.icon:SetAllPoints()
    button.count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal"); button.count:SetPoint("BOTTOMRIGHT", -2, 2)
    button.glow = button:CreateTexture(nil, "OVERLAY")
    button.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border"); button.glow:SetBlendMode("ADD")
    button.glow:SetSize(ICON_SIZE * 1.8, ICON_SIZE * 1.8); button.glow:SetPoint("CENTER")
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnClick", function(self, mouseButton)
        if self.itemID and addon.ItemClicks.Item({ itemID = self.itemID }, mouseButton) then return end
        if mouseButton == "RightButton" then return end
        selected[self.itemID] = not selected[self.itemID] or nil
        LockboxPanel.Refresh()
        if GameTooltip and GameTooltip:IsOwned(self) then showBoxTooltip(self) end
    end)
    button:SetScript("OnEnter", showBoxTooltip)
    button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    panel.boxButtons[index] = button
    return button
end

---@param button table
---@param itemID integer
---@param count integer
local function fillBoxButton(button, itemID, count)
    local isSelected = selected[itemID] == true
    button.itemID = itemID
    button.icon:SetTexture(addon.Api.ItemIcon(itemID) or FALLBACK_ICON)
    button.icon:SetDesaturated(not isSelected)
    button.icon:SetAlpha(isSelected and 1 or 0.6)
    button.glow:SetShown(isSelected)
    button.count:SetText(count > 1 and tostring(count) or "")
end

---@param parent table
---@return table row a line with a text and up to three buttons on the right
local function createRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(PANEL_WIDTH - 24, ROW_HEIGHT)
    -- direction: red arrow right = going out from me, green arrow left = coming in to me
    row.arrow = CreateFrame("Frame", nil, row)
    row.arrow:SetSize(ARROW_SIZE + 8, ARROW_SIZE + 8); row.arrow:SetPoint("LEFT", -4, 0)
    row.arrow.texture = row.arrow:CreateTexture(nil, "ARTWORK")
    row.arrow.texture:SetSize(ARROW_SIZE + 8, ARROW_SIZE + 8); row.arrow.texture:SetPoint("CENTER")
    row.arrow:SetScript("OnEnter", function(self)
        if not (GameTooltip and self.tooltip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.tooltip); GameTooltip:Show()
    end)
    row.arrow:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    -- who (first line) and what state (second line)
    row.name = Widgets.CreateFontString(row, "GameFontNormalSmall")
    row.name:SetPoint("TOPLEFT", ARROW_SIZE + 4, -3); row.name:SetWidth(LABEL_WIDTH); row.name:SetJustifyH("LEFT")
    row.text = Widgets.CreateFontString(row, "GameFontHighlightSmall")
    row.text:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2); row.text:SetWidth(LABEL_WIDTH); row.text:SetJustifyH("LEFT")
    for _, fontString in ipairs({ row.name, row.text }) do if fontString.SetWordWrap then fontString:SetWordWrap(false) end end
    row.slots = {}
    row.more = Widgets.CreateFontString(row, "GameFontDisableSmall")
    row.buttons = {}
    for index = 1, 3 do
        local button = Widgets.CreateButton(row, "", 60, 20, function() if row.actions[index] then row.actions[index]() end end)
        if index == 1 then button:SetPoint("RIGHT", 0, 0) else button:SetPoint("RIGHT", row.buttons[index - 1], "LEFT", -2, 0) end
        row.buttons[index] = button
    end
    row.actions = {}
    return row
end

-- one item slot of a row, bag style: the slot frame, the icon, the count, the item's tooltip
---@param row table
---@param index integer
---@return table
local function rowSlot(row, index)
    if row.slots[index] then return row.slots[index] end
    local slot = CreateFrame("Button", nil, row)
    slot:SetSize(SLOT_SIZE, SLOT_SIZE)
    slot.frame = slot:CreateTexture(nil, "BACKGROUND")
    slot.frame:SetTexture("Interface\\Buttons\\UI-Quickslot2")
    slot.frame:SetSize(SLOT_SIZE * 64 / 37, SLOT_SIZE * 64 / 37); slot.frame:SetPoint("CENTER")
    slot.icon = slot:CreateTexture(nil, "ARTWORK"); slot.icon:SetPoint("TOPLEFT", 1, -1); slot.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    slot.count = slot:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall"); slot.count:SetPoint("BOTTOMRIGHT", -1, 1)
    slot:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    slot:SetScript("OnEnter", function(self)
        if not (GameTooltip and self.itemID) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.itemID) else GameTooltip:SetHyperlink("item:" .. self.itemID) end
        if self.itemCount and self.itemCount > 1 then GameTooltip:AddLine(self.itemCount .. "x", 1, 1, 1) end
        if self.isLocked ~= nil then
            GameTooltip:AddLine(self.isLocked and Text["Still locked"] or Text["Unlocked"], self.isLocked and 1 or 0.2, self.isLocked and 0.4 or 1, 0.2)
        end
        GameTooltip:Show()
    end)
    slot:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    slot:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    slot:SetScript("OnClick", function(self, mouseButton)
        if self.itemID then addon.ItemClicks.Item({ itemID = self.itemID }, mouseButton) end
    end)
    row.slots[index] = slot
    return slot
end

---@class LockboxRowSpec
---@field name string first line: the other member
---@field text string second line: the state
---@field direction "in"|"out"
---@field arrowTip string
---@field slots { itemID: integer, count: integer, locked?: boolean }[] a locked box shows grey
---@field buttons { label: string, onClick?: function, enabled?: boolean, secure?: boolean }[] right to left; `secure` keeps the place of the row's secure action button

---@param row table
---@param spec LockboxRowSpec
local function fillRow(row, spec)
    local buttons = spec.buttons
    row.name:SetText(spec.name)
    row.text:SetText(spec.text)
    local isOut = spec.direction == "out"
    row.arrow.texture:SetTexture(ARROW)
    if isOut then row.arrow.texture:SetTexCoord(0, 1, 0, 1) else row.arrow.texture:SetTexCoord(1, 0, 0, 1) end
    row.arrow.texture:SetDesaturated(false)
    if isOut then row.arrow.texture:SetVertexColor(1, 0.15, 0.15) else row.arrow.texture:SetVertexColor(0.2, 1, 0.2) end
    row.arrow.tooltip = spec.arrowTip
    -- as many slots as fit between the label and the buttons; "+n" for the rest
    local room = (PANEL_WIDTH - 24) - (ARROW_SIZE + 4 + LABEL_WIDTH + 6) - #buttons * BUTTON_WIDTH
        - ((buttons[1] and buttons[1].secure) and (ACTION_WIDTH - BUTTON_WIDTH) or 0)
    local fits = math.max(0, math.floor((room + SLOT_GAP) / (SLOT_SIZE + SLOT_GAP)))
    local slots = spec.slots or {}
    local shown = #slots > fits and math.max(0, fits - 1) or #slots
    for index = 1, math.max(shown, #row.slots) do
        local entry = slots[index]
        local slot = row.slots[index]
        if entry and index <= shown then
            slot = rowSlot(row, index)
            slot.itemID, slot.itemCount, slot.isLocked = entry.itemID, entry.count, entry.locked
            slot.icon:SetTexture(addon.Api.ItemIcon(entry.itemID) or FALLBACK_ICON)
            slot.icon:SetDesaturated(entry.locked == true)
            slot.icon:SetAlpha(entry.locked and 0.6 or 1)
            slot.count:SetText(entry.count > 1 and tostring(entry.count) or "")
            slot:ClearAllPoints()
            slot:SetPoint("LEFT", ARROW_SIZE + 4 + LABEL_WIDTH + 6 + (index - 1) * (SLOT_SIZE + SLOT_GAP), 0)
            slot:Show()
        elseif slot then
            slot:Hide()
        end
    end
    row.more:ClearAllPoints()
    row.more:SetPoint("LEFT", ARROW_SIZE + 4 + LABEL_WIDTH + 6 + shown * (SLOT_SIZE + SLOT_GAP), 0)
    row.more:SetText(#slots > shown and ("+" .. (#slots - shown)) or "")
    for index, button in ipairs(row.buttons) do
        local spec = buttons[index]
        row.actions[index] = spec and spec.onClick or nil
        button:SetShown(spec ~= nil and not spec.secure)
        button.minimumWidth = (spec and spec.secure) and (ACTION_WIDTH - 2) or 60
        if spec then
            Widgets.SetButtonLabel(button, spec.label)
            button:SetEnabled(spec.enabled ~= false)
        end
    end
    row:Show()
end

-- the rogues for the chosen boxes, as the dropdown lists them
---@return LockboxRogue[]
local function rankedRogues()
    local _, itemIDs = boxesToSend(bagBoxCounts())
    return rogues(itemIDs)
end

---@param name string
local function chooseRogue(name)
    chosenRogue = name
    LockboxPanel.Refresh()
end

-- The rogue picker: a dropdown of every guild rogue (who can open the chosen boxes first, online first; grey: skill too
-- low; "?": skill not known yet). A cycle button on clients without menu dropdowns.
---@return table
local function createRogueDropdown()
    local tip = Text["Green: online. Grey: their Lockpicking skill is too low for a chosen box. ?: skill not known yet."]
    local ok, dropdown = pcall(CreateFrame, "DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
    if ok and type(dropdown) == "table" and dropdown.SetupMenu then
        dropdown:SetWidth(200)
        dropdown:SetupMenu(function(_, rootMenu)
            local function isChosen(name) return name == chosenRogue end
            for _, rogue in ipairs(rankedRogues()) do
                local entry = rootMenu:CreateRadio(rogueLabel(rogue), isChosen, chooseRogue, rogue.name)
                if entry and entry.SetTooltip and GameTooltip_SetTitle and GameTooltip_AddNormalLine then
                    entry:SetTooltip(function(tooltip)
                        GameTooltip_SetTitle(tooltip, addon.Utility.ShortName(rogue.name) or rogue.name)
                        GameTooltip_AddNormalLine(tooltip, rogue.canOpen == false
                            and Format(Text["{name} needs Lockpicking {skill} for these boxes."], { name = addon.Utility.ShortName(rogue.name) or rogue.name, skill = rogue.needed })
                            or tip)
                    end)
                end
            end
        end)
        return dropdown
    end
    addon.Log.Debug("lockbox.rogueDropdown", "the client has no menu dropdown; a cycle button is used")
    local button = Widgets.CreateButton(panel, "", 200, 20, function()
        local ranked = rankedRogues()
        if #ranked == 0 then return end
        local nextIndex = 1
        for index, rogue in ipairs(ranked) do if rogue.name == chosenRogue then nextIndex = index % #ranked + 1 end end
        chooseRogue(ranked[nextIndex].name)
    end)
    addTooltip(button, Text["Rogue"], Text["Click to pick the next rogue. Green: online. Grey: their Lockpicking skill is too low for a chosen box. ?: skill not known yet."])
    return button
end

---@param label string
local function setRogueLabel(label)
    local dropdown = panel.rogueButton
    if dropdown.OverrideText then dropdown:OverrideText(label)
    else Widgets.SetButtonLabel(dropdown, label) end
end

local function build()
    if panel or type(MailFrame) ~= "table" then return end
    panel = Widgets.CreateDialogFrame(nil, addon.Log)
    panel:SetParent(MailFrame)
    panel:SetWidth(PANEL_WIDTH)
    panel:SetFrameStrata("HIGH")
    panel.title = Widgets.CreateFontString(panel, "GameFontNormal")
    panel.title:SetPoint("TOP", 0, -6)
    panel.title:SetText(Text["Lockboxes"])
    panel.subTabs = {}
    for index, key in ipairs({ "sending", "unlocking" }) do
        local label = key == "sending" and Text["Sending"] or Text["Unlocking"]
        local button = Widgets.CreateButton(panel, label, 120, 22, function()
            subTab = key
            LockboxPanel.Refresh()
        end)
        button:SetPoint("TOPLEFT", 12 + (index - 1) * 124, -26)
        local badge = CreateFrame("Frame", nil, button); badge:SetSize(18, 14); badge:SetPoint("TOPRIGHT", 4, 6)
        badge:SetFrameLevel((tonumber(button:GetFrameLevel()) or 1) + 2)
        local background = badge:CreateTexture(nil, "BACKGROUND"); background:SetAllPoints(); background:SetColorTexture(0.75, 0.05, 0.05, 0.95)
        badge.text = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); badge.text:SetPoint("CENTER", 0, 0)
        badge:Hide()
        button.badge = badge
        panel.subTabs[key] = button
    end
    -- a gold bar under the sub-tab shown
    panel.subTabMarker = panel:CreateTexture(nil, "OVERLAY")
    panel.subTabMarker:SetColorTexture(1, 0.82, 0, 0.95); panel.subTabMarker:SetSize(112, 3)
    panel.lines = {}
    for index = 1, MAXIMUM_JOB_ROWS + 8 do
        panel.lines[index] = Widgets.CreateFontString(panel, "GameFontHighlightSmall")
        panel.lines[index]:SetJustifyH("LEFT"); panel.lines[index]:SetWidth(PANEL_WIDTH - 24)
    end
    panel.boxButtons = {}
    panel.rogueButton = createRogueDropdown()
    panel.createButton = Widgets.CreateButton(panel, Text["Create mail"], 96, 20, createBoxMail)
    panel.sendButton = Widgets.CreateButton(panel, Text["Send"], 70, 20, function()
        if addon.UI.RequireSharing() then addon.MailSender.Send() end
    end)
    addTooltip(panel.sendButton, Text["Send"], Text["Sends the filled lockbox mail. The lockbox job starts once the mail went out."])
    -- the job rows exist from the start: each holds the place of its secure action button (Pick Lock is protected)
    panel.jobRows, panel.actionButtons = {}, {}
    for index = 1, MAXIMUM_JOB_ROWS do
        panel.jobRows[index] = createRow(panel)
        panel.jobRows[index]:Hide()
        panel.actionButtons[index] = createActionButton(index)
    end
end

------------------------------------------------------------------ refresh

---@param top number
---@param lineIndex integer
---@param text string
---@return number top
---@return integer lineIndex
local function line(top, lineIndex, text)
    local fontString = panel.lines[lineIndex]
    if not fontString then return top, lineIndex end
    fontString:ClearAllPoints(); fontString:SetPoint("TOPLEFT", 12, -top)
    fontString:SetText(text); fontString:Show()
    return top + LINE_HEIGHT, lineIndex + 1
end

function LockboxPanel.Refresh()
    local MailSender = addon.MailSender
    if not (MailSender and MailSender.MailboxOpen()) or not addon.boxJobs or not addon.Model.MailViewOn(addon.db and addon.db.ui, "boxes") then
        if panel then panel:Hide() end
        addon.MailTabs.Refresh()
        selected, chosenRogue, subTab = {}, nil, "sending"
        return
    end
    local myName = addon.Utility.Me()
    local now = addon.Utility.Now()
    local isRogue = addon.Api.GetPlayerInformation().class == "ROGUE"
    if addon.MailTabs.View() ~= "boxes" then
        if panel then panel:Hide() end
        addon.MailTabs.Refresh()
        return
    end
    build()
    if not panel then return end
    local top, lineIndex = 56, 1
    for _, fontString in ipairs(panel.lines) do fontString:Hide() end
    local todo = LockboxPanel.TodoCount()
    for key, button in pairs(panel.subTabs) do
        if key == subTab then
            button:LockHighlight()
            panel.subTabMarker:ClearAllPoints(); panel.subTabMarker:SetPoint("TOP", button, "BOTTOM", 0, -1)
        else
            button:UnlockHighlight()
        end
        local count = key == "unlocking" and todo or 0
        button.badge:SetShown(count > 0)
        button.badge.text:SetText(count > 99 and "99+" or tostring(count))
    end
    local isSending = subTab == "sending"
    for _, button in ipairs(panel.boxButtons) do button:Hide() end
    for _, widget in ipairs({ panel.rogueButton, panel.createButton, panel.sendButton }) do widget:SetShown(isSending) end

    if isSending then
        -- send lockboxes: one icon per kind in my bags
        local counts = bagBoxCounts()
        local kinds = addon.Utility.SortedKeys(counts)
        if #kinds == 0 then
            top, lineIndex = line(top, lineIndex, "|cff808080" .. Text["No lockboxes in your bags."] .. "|r")
        else
            top, lineIndex = line(top, lineIndex, Text["Click the lockboxes to send (up to 12)."])
        end
        local shownKinds = math.min(#kinds, MAXIMUM_BOX_KINDS)
        for index = 1, math.max(#kinds, #panel.boxButtons) do
            local itemID = kinds[index]
            local button = panel.boxButtons[index]
            if itemID and index <= MAXIMUM_BOX_KINDS then
                button = button or createBoxButton(index)
                fillBoxButton(button, itemID, counts[itemID])
                local column, row = (index - 1) % ICONS_PER_ROW, math.floor((index - 1) / ICONS_PER_ROW)
                button:ClearAllPoints()
                button:SetPoint("TOPLEFT", 12 + column * (ICON_SIZE + ICON_GAP), -top - row * (ICON_SIZE + ICON_GAP))
                button:Show()
            elseif button then
                button:Hide()
            end
        end
        if shownKinds > 0 then top = top + math.ceil(shownKinds / ICONS_PER_ROW) * (ICON_SIZE + ICON_GAP) + 2 end
        local boxes, itemIDs = boxesToSend(counts)
        local ranked = rogues(itemIDs)
        local chosen
        for _, rogue in ipairs(ranked) do if rogue.name == chosenRogue then chosen = rogue end end
        if not chosen then chosen = ranked[1]; chosenRogue = chosen and chosen.name end
        panel.rogueButton:ClearAllPoints(); panel.rogueButton:SetPoint("TOPLEFT", 12, -top - 2)
        setRogueLabel(chosen and (Text["Rogue"] .. ": " .. rogueLabel(chosen)) or Text["No rogue known"])
        panel.rogueButton:SetEnabled(#ranked > 0)
        panel.createButton:ClearAllPoints(); panel.createButton:SetPoint("LEFT", panel.rogueButton, "RIGHT", 6, 0)
        panel.createButton:SetEnabled(#itemIDs > 0 and chosen ~= nil and chosen.canOpen ~= false
            and MailSender.state ~= "filling" and MailSender.state ~= "sending")
        panel.sendButton:ClearAllPoints(); panel.sendButton:SetPoint("LEFT", panel.createButton, "RIGHT", 4, 0)
        panel.sendButton:SetEnabled(boxMailReady())
        top = top + 26
        if next(boxes) and chosen and chosen.canOpen == false then
            top, lineIndex = line(top, lineIndex, "|cffff7777" .. Format(Text["{name} needs Lockpicking {skill} for these boxes."],
                { name = addon.Utility.ShortName(chosen.name) or chosen.name, skill = chosen.needed }) .. "|r")
        end
    else
        if not isRogue then
            top, lineIndex = line(top, lineIndex, "|cff808080" .. Text["Only rogues unlock lockboxes. Your rogue sees here what waits for them."] .. "|r")
        end
        MailSender.Planned()   -- the return mails of jobs whose boxes are all unlocked
    end
    -- my jobs; as the rogue each row has its action button
    local mailQueue = MailSender.Queue()
    local bagBoxes = isSending and {} or addon.Api.BagLockboxes()
    local timeoutMode, timeoutDays = addon.BoxJobs.TimeoutSetting(addon.db and addon.db.ui)
    local rows = {}
    for _, view in ipairs(addon.BoxRows.Build(addon.boxJobs:List(myName, false), myName, now, itemName)) do
        if view.isSender == isSending then rows[#rows + 1] = view end
    end
    local heading = isSending and Text["Lockboxes I sent"] or Text["Lockboxes sent to me"]
    if #rows > 0 then top, lineIndex = line(top + 4, lineIndex, "|cffffd100" .. heading .. "|r") end
    for index = 1, MAXIMUM_JOB_ROWS do
        local view = rows[index]
        local row = panel.jobRows[index]
        local boxJob, action
        if view then
            row:ClearAllPoints(); row:SetPoint("TOPLEFT", 12, -top)
            local other = addon.Utility.ShortName(view.other) or view.other
            local text = view.stateText
            if view.noProgress then text = "|cffff7777" .. Text["No progress"] .. "|r" end
            local buttons = {}
            if not isSending then
                boxJob = addon.boxJobs:Get(view.id)
                local returnMail = mailQueue and mailQueue:Get(view.id .. ":boxret")
                action = boxJob and addon.BoxRows.RogueAction(boxJob, returnMail, formHolds(view.id .. ":boxret"))
                buttons[1] = { label = "", secure = true }
                if boxJob and timeoutMode ~= "off" and addon.BoxJobs.TimedOut(boxJob, now, timeoutDays) then
                    text = "|cffffd100" .. Text["Timed out"] .. "|r"
                end
            end
            if view.canReturnUnopened then
                buttons[#buttons + 1] = { label = Text["Return"], onClick = function() LockboxPanel.ReturnUnopened(view.id) end }
            end
            if view.canCancel then
                buttons[#buttons + 1] = { label = Text["Cancel"], onClick = function() LockboxPanel.Cancel(view.id) end }
            end
            buttons[#buttons + 1] = { label = Text["Details"], onClick = function() addon.BoxWindow.Show(view.id) end }
            fillRow(row, { name = other, text = text, direction = view.direction, slots = view.slots, buttons = buttons,
                arrowTip = Format(view.direction == "out" and Text["Outgoing: from you to {name}"] or Text["Incoming: from {name} to you"], { name = other }) })
            top = top + ROW_HEIGHT
        else
            row:Hide()
        end
        setUpActionButton(index, boxJob, action, bagBoxes)
    end

    -- in the order panel's place, at least as tall
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 4, 0)
    panel:SetHeight(math.max(top + 10, addon.MailPanel and addon.MailPanel.HEIGHT or 0))
    panel:Show()
    addon.MailTabs.Refresh()
end

---@return table|nil
function LockboxPanel.Frame() return panel end

-- Shows the Sending or Unlocking sub-tab.
---@param key "sending"|"unlocking"
function LockboxPanel.ShowSubTab(key)
    subTab = key == "unlocking" and "unlocking" or "sending"
    LockboxPanel.Refresh()
end

-- How many lockbox jobs wait for me as the rogue (0 when the notifications are off): the badges of the tabs.
---@return integer
function LockboxPanel.TodoCount()
    local myName = addon.Utility.Me()
    if not (addon.boxJobs and myName) or not addon.BoxRows.NotifyOn(addon.db and addon.db.ui) then return 0 end
    return addon.BoxRows.RogueTodo(addon.boxJobs:List(myName, false), myName)
end

------------------------------------------------------------------ actions

-- The rogue gives up on the boxes still locked: `unopened` is written and the return mail is planned.
---@param boxJobID string
function LockboxPanel.ReturnUnopened(boxJobID)
    if not addon.UI.RequireSharing() then return end
    local myName = addon.Utility.Me()
    local boxJob = addon.boxJobs and addon.boxJobs:Get(boxJobID)
    if not (boxJob and myName) or boxJob.r ~= myName then return end
    if not addon.BoxJobs.LastEvent(boxJob, "unopened") then addon.boxJobs:AddEvent(boxJobID, "unopened", myName) end
    local mailQueue = addon.MailSender.Queue()
    if mailQueue then addon.MailSender.PlanBoxReturns(mailQueue) end
    changedJob(boxJob)
end

-- The sender cancels a job without progress (the mail itself comes back by the game's own return after 30 days).
---@param boxJobID string
function LockboxPanel.Cancel(boxJobID)
    if not addon.UI.RequireSharing() then return end
    local myName = addon.Utility.Me()
    local boxJob = addon.boxJobs and addon.boxJobs:Get(boxJobID)
    if not (boxJob and myName) or boxJob.s ~= myName then return end
    if addon.boxJobs:AddEvent(boxJobID, "cancel", myName) then changedJob(boxJob) end
end

if addon.Events then addon.Events.On("DATA_CHANGED", function() LockboxPanel.Refresh() end) end
