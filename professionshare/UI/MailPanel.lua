local addonName, addon = ...

-- The mailbox order panel, next to the open mailbox: the mails planned from the orders (my requests a crafter claimed:
-- the reagents; my claims: the crafted item), the orders of others I could mail the item for, and the mails already
-- sent (greyed until their order closes). Per mail: Create mail (the compose window, UI/MailCompose.lua: choose the
-- items, create the mail, send it), Finished and Remove. A row of filter
-- checkboxes picks what is listed (db.ui.mailPanelFilter). The title bar collapses the panel; the options page decides
-- whether it starts collapsed.
---@class MailPanelModule
local MailPanel = {}
addon.MailPanel = MailPanel

local Text, Format = addon.Text, addon.Locale.Format
local Widgets = LibStub("LibGuildSync-1.0").Widgets

local MAXIMUM_ROWS = 8
local ROW_HEIGHT, PANEL_WIDTH, HEADER_HEIGHT = 38, 420, 66
local ICON_FINISH, ICON_REMOVE = "Interface\\RaidFrame\\ReadyCheck-Ready", "Interface\\RaidFrame\\ReadyCheck-NotReady"
local ICON_COLLAPSE, ICON_EXPAND = "Interface\\Buttons\\UI-MinusButton-Up", "Interface\\Buttons\\UI-PlusButton-Up"

---@type table|nil
local panel
-- the mailbox was open at the last refresh (a new visit resets the collapsed state to the option)
local wasOpen = false

---@return table
local function uiState()
    local db = addon.db
    if type(db) ~= "table" then return {} end
    if type(db.ui) ~= "table" then db.ui = {} end
    return db.ui
end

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

---@param parent table
---@param texture string
---@param size integer
---@param onClick function
---@return table
local function iconButton(parent, texture, size, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(size, size)
    button:SetNormalTexture(texture)
    button:SetHighlightTexture(texture, "ADD")
    button:SetScript("OnClick", onClick)
    return button
end

-- "Create mail": the compose window for the row's job (an offer is queued first)
---@param row table
local function onCreateClick(row)
    if row.jobID then addon.MailCompose.Open(row.jobID, row.offer) end
end

-- a click on the title of a reagent mail with several crafters: the next crafter gets it (only before anything went out)
---@param row table
local function cycleRecipient(row)
    local mailQueue = addon.MailSender.Queue()
    local job = mailQueue and row.jobID and mailQueue:Get(row.jobID)
    local order = job and job.mode == "mats" and addon.orders and addon.orders:Get(job.orderID)
    if not order or job.partial or job.closed then return end
    local others = addon.MailQueue.OtherClaimers(addon.orders, order, addon.Utility.Me())
    if #others < 2 then return end
    local nextIndex = 1
    for index, crafter in ipairs(others) do
        if crafter == job.recipient then nextIndex = index % #others + 1 end
    end
    addon.MailSender.Release(job.id)
    mailQueue:SetRecipient(job.id, others[nextIndex])
    addon.Events.Fire("DATA_CHANGED", "mail")
end

---@param parent table
---@param index integer
---@return table row
local function createRow(parent, index)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(PANEL_WIDTH - 20, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", 10, -HEADER_HEIGHT - (index - 1) * ROW_HEIGHT)
    row.highlight = row:CreateTexture(nil, "BACKGROUND"); row.highlight:SetAllPoints()
    row.highlight:SetColorTexture(0.2, 0.8, 0.4, 0.15)
    row.title = Widgets.CreateFontString(row, "GameFontHighlightSmall")
    row.title:SetPoint("TOPLEFT", 2, -3); row.title:SetPoint("RIGHT", -150, 0); row.title:SetJustifyH("LEFT")
    if row.title.SetWordWrap then row.title:SetWordWrap(false) end
    row.detail = Widgets.CreateFontString(row, "GameFontDisableSmall")
    row.detail:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -3); row.detail:SetPoint("RIGHT", -150, 0); row.detail:SetJustifyH("LEFT")
    if row.detail.SetWordWrap then row.detail:SetWordWrap(false) end
    row:SetScript("OnClick", function() cycleRecipient(row) end)
    row.removeButton = iconButton(row, ICON_REMOVE, 18, function() if row.jobID then addon.MailSender.Remove(row.jobID) end end)
    row.removeButton:SetPoint("RIGHT", 0, 0)
    addTooltip(row.removeButton, Text["Remove"], Text["Hides this mail. It is not planned again for this order."])
    row.finishButton = iconButton(row, ICON_FINISH, 18, function() if row.jobID then addon.MailSender.Finish(row.jobID) end end)
    row.finishButton:SetPoint("RIGHT", row.removeButton, "LEFT", -2, 0)
    addTooltip(row.finishButton, Text["Finished"], Text["Nothing more to send for this order: closes the mail and tells the guild."])
    row.mainButton = Widgets.CreateButton(row, Text["Create mail"], 96, 20, function() onCreateClick(row) end)
    row.mainButton:SetPoint("RIGHT", row.finishButton, "LEFT", -4, 0)
    addTooltip(row.mainButton, Text["Create mail"], Text["Opens the mail with the order's mats and crafted item: choose what goes in, then create and send it."])
    return row
end

---@return MailPanelFilter
local function currentFilter() return addon.Model.MailPanelFilter(uiState().mailPanelFilter) end

---@param key string
---@param checked boolean
local function setFilter(key, checked)
    local filter = currentFilter()
    filter[key] = checked
    uiState().mailPanelFilter = filter
    MailPanel.Refresh()
end

-- the filter checkboxes, left to right: label and tooltip per key of Model.MAIL_PANEL_FILTER_KEYS
---@return table<string, { label: string, tooltip: string }>
local function filterTexts()
    return {
        mine = { label = Text["My requests"], tooltip = Text["Reagent mails for your requests a crafter claimed."] },
        claimed = { label = Text["I claimed"], tooltip = Text["Mails of the crafted item for orders you claimed."] },
        can = { label = Text["I can craft"], tooltip = Text["Offers: open orders of others whose recipe you know."] },
        all = { label = Text["All orders"], tooltip = Text["Offers: every open order of others."] },
        sent = { label = Text["Sent"], tooltip = Text["Mails already sent, finished or confirmed (greyed until the order closes)."] },
    }
end

local function build()
    if panel or type(MailFrame) ~= "table" then return end
    panel = Widgets.CreateDialogFrame(nil, addon.Log)
    panel:SetParent(MailFrame)
    panel:SetWidth(PANEL_WIDTH)
    panel:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 4, 0)
    panel:SetFrameStrata("HIGH")
    panel.collapseButton = iconButton(panel, ICON_COLLAPSE, 16, function()
        local state = uiState()
        state.mailPanelCollapsed = not state.mailPanelCollapsed or nil
        MailPanel.Refresh()
    end)
    panel.collapseButton:SetPoint("TOPLEFT", 10, -6)
    addTooltip(panel.collapseButton, Text["Collapse / expand"], Text["The options page decides whether the panel starts collapsed."])
    panel.title = Widgets.CreateFontString(panel, "GameFontNormal")
    panel.title:SetPoint("TOP", 0, -6)
    panel.filterChecks = {}
    local texts, previousLabel = filterTexts(), nil
    for _, key in ipairs(addon.Model.MAIL_PANEL_FILTER_KEYS) do
        local check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        check:SetSize(22, 22)
        if previousLabel then check:SetPoint("LEFT", previousLabel, "RIGHT", 6, 0) else check:SetPoint("TOPLEFT", 8, -24) end
        check:SetScript("OnClick", function(self) setFilter(key, self:GetChecked() and true or false) end)
        local label = Widgets.CreateFontString(panel, "GameFontHighlightSmall")
        label:SetPoint("LEFT", check, "RIGHT", 0, 0)
        label:SetText(texts[key].label)
        addTooltip(check, texts[key].label, texts[key].tooltip)
        check.label, previousLabel = label, label
        panel.filterChecks[key] = check
    end
    panel.statusText = Widgets.CreateFontString(panel, "GameFontDisableSmall")
    panel.statusText:SetPoint("TOPLEFT", 12, -48); panel.statusText:SetPoint("RIGHT", -12, 0); panel.statusText:SetJustifyH("LEFT")
    if panel.statusText.SetWordWrap then panel.statusText:SetWordWrap(false) end
    panel.rows = {}
    for index = 1, MAXIMUM_ROWS do panel.rows[index] = createRow(panel, index) end
    panel.moreText = Widgets.CreateFontString(panel, "GameFontDisableSmall")
    panel.moreText:SetJustifyH("LEFT")
    panel.emptyText = Widgets.CreateFontString(panel, "GameFontDisable")
    panel.emptyText:SetPoint("TOPLEFT", 12, -HEADER_HEIGHT - 4); panel.emptyText:SetPoint("RIGHT", -12, 0)
    panel.emptyText:SetJustifyH("LEFT")
    panel.emptyText:SetText(Text["No orders to mail. Your requests a crafter claimed and your claims show up here."])
    panel.listButton = Widgets.CreateButton(panel, Text["Mail tab"], 80, 20, function()
        if addon.UI.Show then addon.UI.Show() end
        addon.UI.SelectTab("mail")
    end)
end

---@param viewRow MailViewRow
---@return string
local function closedText(viewRow)
    if viewRow.closed == "sent" then return "|cff33ff99" .. Text["Sent"] .. "|r" end
    if viewRow.closed == "confirmed" then return "|cff33ff99" .. Text["The crafter has all mats"] .. "|r" end
    return "|cff33ff99" .. Text["Finished"] .. "|r"
end

---@param row table
---@param viewRow MailViewRow
---@param offer MailJob|nil
local function fillRow(row, viewRow, offer)
    local MailSender = addon.MailSender
    row.jobID, row.offer = viewRow.id, offer
    local modeText = viewRow.mode == "mats" and Text["Mats"] or Text["Item"]
    local title = ("|cffffd100%s|r %s: %dx %s"):format(modeText,
        Format(Text["to {name}"], { name = addon.Utility.ShortName(viewRow.recipient) }), viewRow.qty, viewRow.label)
    if viewRow.closed then
        row.title:SetText("|cff808080" .. title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "|r")
        row.detail:SetText(closedText(viewRow))
    else
        row.title:SetText(title)
        local detail = Format(Text["{ready} ready, {missing} missing"], { ready = viewRow.ready, missing = viewRow.missingCount })
        if viewRow.partial then detail = Text["partly sent"] .. ", " .. detail end
        if offer then detail = Text["not planned"] .. ", " .. detail end
        if viewRow.missingText ~= "" then detail = detail .. " |cffff7777(" .. viewRow.missingText .. ")|r" end
        row.detail:SetText(detail)
    end
    local isCurrent = viewRow.isCurrent
    row.highlight:SetShown(isCurrent)
    local open = not viewRow.closed
    row.mainButton:SetShown(open); row.finishButton:SetShown(open and not offer)
    row.removeButton:SetShown(not offer)
    if open then row.mainButton:SetEnabled(MailSender.state ~= "filling" and MailSender.state ~= "sending") end
    row:Show()
end

---@return table|nil the panel frame (the compose window sits next to it)
function MailPanel.Frame() return panel end

function MailPanel.Refresh()
    local MailSender = addon.MailSender
    local isOpen = MailSender and MailSender.MailboxOpen() or false
    if isOpen and not wasOpen then uiState().mailPanelCollapsed = uiState().mailPanelStartCollapsed or nil end
    wasOpen = isOpen
    if not isOpen then
        if panel then panel:Hide() end
        return
    end
    build()
    if not panel then return end
    local state = uiState()
    local mailQueue = MailSender.Planned()
    local jobs = mailQueue and mailQueue:List() or {}
    local myName = addon.Utility.Me()
    local filter = currentFilter()
    local offers = (mailQueue and (filter.can or filter.all)) and mailQueue:Candidates(addon.Store, addon.orders, myName, filter.all) or {}
    local ordered, offerByID = addon.Model.MailPanelJobs(jobs, offers, filter)
    local viewRows = addon.Model.BuildMailRows(ordered, MailSender.MailableCounts(), addon.Api.ItemName,
        MailSender.current and MailSender.current.jobID, addon.Store)
    local openCount = #(mailQueue and mailQueue:Open() or {})
    panel.title:SetText(Format(Text["Order mails ({open} open)"], { open = openCount }))
    panel.collapseButton:SetNormalTexture(state.mailPanelCollapsed and ICON_EXPAND or ICON_COLLAPSE)
    local collapsed = state.mailPanelCollapsed == true
    for key, check in pairs(panel.filterChecks) do
        check:SetShown(not collapsed); check.label:SetShown(not collapsed)
        check:SetChecked(filter[key] == true)
    end
    panel.statusText:SetShown(not collapsed)
    panel.statusText:SetText(addon.UI.MailStatusText and addon.UI.MailStatusText() or "")
    local shownRows = collapsed and 0 or math.min(#viewRows, MAXIMUM_ROWS)
    for index = 1, MAXIMUM_ROWS do
        local row = panel.rows[index]
        if index <= shownRows then fillRow(row, viewRows[index], offerByID[viewRows[index].id])
        else row:Hide(); row.jobID, row.offer = nil, nil end
    end
    panel.emptyText:SetShown(not collapsed and #viewRows == 0)
    panel.moreText:ClearAllPoints(); panel.moreText:SetPoint("TOPLEFT", 12, -HEADER_HEIGHT - 4 - shownRows * ROW_HEIGHT)
    panel.moreText:SetText((not collapsed and #viewRows > MAXIMUM_ROWS) and Format(Text["{n} more on the Mail tab."], { n = #viewRows - MAXIMUM_ROWS }) or "")
    panel.listButton:SetShown(not collapsed)
    panel.listButton:ClearAllPoints(); panel.listButton:SetPoint("BOTTOMRIGHT", -10, 10)
    if collapsed then
        panel:SetHeight(28)
    else
        local bodyHeight = #viewRows == 0 and 30 or shownRows * ROW_HEIGHT
        panel:SetHeight(HEADER_HEIGHT + bodyHeight + 44)
    end
    panel:Show()
end

if addon.Events then addon.Events.On("DATA_CHANGED", function() MailPanel.Refresh() end) end
