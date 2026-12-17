local addonName, addon = ...

-- The Challenges panel (seventh game of the full window): this week's tasks with their progress and reward, the time
-- left in the week, and the active challenge card with its Start button. The perfect circle's row has its own Start. A click on a task opens an overlay with every
-- member's progress on it. The texts come from Core/View/Model.lua; the counting is Core/Data/Challenges.lua. Every
-- part is placed from View.Layout (docs/ui-rules.md): each text keeps to its own box, shrinks, then ends in "...", and
-- the full text is in the tooltip.
---@class ChallengesViewModule
local View = {}
addon.ChallengesView = View

local Challenges = addon.Challenges
local Text, Format = addon.Text, addon.Locale.Format

local WIDTH = 290
local ROW_HEIGHT = 40
local LIST_TOP = 26
local CARD_HEIGHT = 128
local STAGE_HEIGHT = 376
-- one row per weekly task and per special task that can join the week
View.TASK_ROWS = Challenges.WEEKLY_COUNT + #Challenges.SPECIAL

View.STAGE_HEIGHT = STAGE_HEIGHT
View.STAGE_WIDTH = 300
local BAR_WIDTH = 170
local FIT = 0.8   -- smallest text scale before "..."

-- Every part of the view in panel pixels from the top left, with its layer: the title and the time left; per task row
-- (layer view) its name and reward on top, the progress bar, check, spellbook and circle Start below (layer row) and
-- the progress text on the bar (layer bar); the active card (layer view) with its heading, name, description (two
-- lines), status line, Start and rewards (layer card). Every column is fixed, so no text sizes the layout.
---@param rows? integer task rows (default View.TASK_ROWS)
---@return { width: number, height: number, rects: table[], byName: table<string, table> }
function View.Layout(rows)
    rows = rows or View.TASK_ROWS
    local rects, byName = {}, {}
    local function add(name, layer, left, top, right, bottom)
        local rect = { name = name, layer = layer, left = left, top = top, right = right, bottom = bottom }
        rects[#rects + 1] = rect
        byName[name] = rect
    end
    add("title", "view", 8, 4, 176, 20)
    add("timeLeft", "view", 180, 4, 292, 20)
    for index = 1, rows do
        local l, t, prefix = 4, LIST_TOP + (index - 1) * ROW_HEIGHT, "task" .. index
        add(prefix, "view", l, t, l + WIDTH, t + ROW_HEIGHT - 4)
        add(prefix .. "Name", "row", l + 6, t + 2, l + 194, t + 16)
        add(prefix .. "Reward", "row", l + 198, t + 2, l + 284, t + 16)
        add(prefix .. "Bar", "row", l + 6, t + 20, l + 6 + BAR_WIDTH, t + 32)
        add(prefix .. "Progress", "bar", l + 8, t + 20, l + 4 + BAR_WIDTH, t + 32)
        add(prefix .. "Check", "row", l + 180, t + 19, l + 194, t + 33)
        add(prefix .. "Book", "row", l + 198, t + 18, l + 214, t + 34)
        add(prefix .. "Circle", "row", l + 218, t + 18, l + 284, t + 34)
    end
    local top = LIST_TOP + rows * ROW_HEIGHT + 8
    add("card", "view", 4, top, 4 + WIDTH, top + CARD_HEIGHT)
    add("cardHeading", "card", 10, top + 4, 288, top + 16)
    add("cardName", "card", 10, top + 20, 288, top + 38)
    add("cardDescription", "card", 10, top + 42, 288, top + 66)
    add("cardStatus", "card", 10, top + 70, 288, top + 84)
    add("cardStart", "card", 10, top + 100, 130, top + 122)
    add("cardRewards", "card", 136, top + 104, 288, top + 118)
    return { width = View.STAGE_WIDTH, height = STAGE_HEIGHT, rects = rects, byName = byName }
end

-- The bottom edge of the active card below the task rows (must stay within the stage).
---@return integer
function View.LayoutBottom() return View.Layout().byName.card.bottom end

-- Places `region` at `rect` (panel pixels) inside `owner`, whose own rect is `ownerRect` (nil: the panel).
---@param region table
---@param owner table
---@param rect table
---@param ownerRect? table
local function place(region, owner, rect, ownerRect)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", owner, "TOPLEFT", rect.left - (ownerRect and ownerRect.left or 0),
        -(rect.top - (ownerRect and ownerRect.top or 0)))
    region:SetSize(rect.right - rect.left, rect.bottom - rect.top)
end
local ACCENT = { 1, 0.82, 0.2 }
local DONE_COLOR = { 0.35, 0.85, 0.35 }
local CHECK_ICON = "Interface\\RaidFrame\\ReadyCheck-Ready"

View.widgets = {}
View.state = { progressID = nil, circleOn = false }
local widgets = View.widgets

---@return integer now, string weekKey
local function currentWeek()
    local now = addon.Utility.Now()
    return now, addon.Games.PeriodKey(now)
end

-- The circle row's button from my attempt's phase (Model.CircleStartState).
---@return CircleStartView
function View.CircleState()
    local Tracker = addon.ChallengeTracker
    local during = Tracker.circle
    local blocked
    if Tracker.countdown or Challenges.Running() then blocked = "run" elseif addon.Api.IsGrouped() then blocked = "grouped" end
    return addon.Model.CircleStartState({ attempt = during ~= nil and during.attempt ~= nil,
        countdown = during and not during.attempt and (during.shown or Challenges.COUNTDOWN) or nil, blocked = blocked })
end

-- A button shows a start state: its word (the button keeps its size), on or off, the reason in its tooltip.
---@param button table
---@param view ChallengeStartView|CircleStartView
local function applyButton(button, view)
    button:SetText(view.label)
    button:SetEnabled(view.enabled)
    button.tooltip = view.tooltip
end

------------------------------------------------------------------ task rows

---@param parent table
---@param index integer
---@param layout table View.Layout()
---@return table row
local function createTaskRow(parent, index, layout)
    local Widgets = addon.UI.Widgets
    local rects, prefix = layout.byName, "task" .. index
    local own = rects[prefix]
    local row = CreateFrame("Frame", nil, parent)
    place(row, parent, own)
    row:EnableMouse(true)
    row.background = row:CreateTexture(nil, "BACKGROUND")
    row.background:SetAllPoints(); row.background:SetColorTexture(1, 1, 1, 0.04)
    row.name = Widgets.CreateFontString(row, "GameFontNormal", "LEFT")
    place(row.name, row, rects[prefix .. "Name"], own)
    row.reward = Widgets.CreateFontString(row, "GameFontHighlightSmall", "RIGHT")
    place(row.reward, row, rects[prefix .. "Reward"], own)
    row.barBack = row:CreateTexture(nil, "ARTWORK")
    place(row.barBack, row, rects[prefix .. "Bar"], own)
    row.barBack:SetColorTexture(0, 0, 0, 0.5)
    row.barFill = row:CreateTexture(nil, "ARTWORK", nil, 1)
    row.barFill:SetPoint("TOPLEFT", row.barBack, "TOPLEFT", 0, 0)
    row.barFill:SetHeight(rects[prefix .. "Bar"].bottom - rects[prefix .. "Bar"].top)
    row.progress = Widgets.CreateFontString(row, "GameFontHighlightSmall", "CENTER")
    place(row.progress, row, rects[prefix .. "Progress"], own)
    row.check = row:CreateTexture(nil, "OVERLAY")
    place(row.check, row, rects[prefix .. "Check"], own)
    addon.UIHelpers.SetTextureOr(row.check, CHECK_ICON, DONE_COLOR)
    -- Start, the countdown digit, then Stop while the attempt runs (like the banner's Stop)
    row.circleButton = Widgets.CreateButton(row, Text["Start"], 66, 16, function()
        local Tracker = addon.ChallengeTracker
        if Tracker.circle and Tracker.circle.attempt then Tracker.StopCircle() else Tracker.BeginCircle() end
        View.Refresh()
    end)
    row.circleButton:HookScript("OnEnter", function(self)
        if not (GameTooltip and self.tooltip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.tooltip, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    row.circleButton:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    place(row.circleButton, row, rects[prefix .. "Circle"], own)
    row.circleButton:Hide()
    -- a book task's spellbook: its icon in the rarity colour's frame, the book in the tooltip
    row.book = CreateFrame("Frame", nil, row)
    place(row.book, row, rects[prefix .. "Book"], own)
    row.book.border = row.book:CreateTexture(nil, "BACKGROUND"); row.book.border:SetAllPoints()
    row.book.icon = row.book:CreateTexture(nil, "ARTWORK"); row.book.icon:SetPoint("TOPLEFT", 1, -1); row.book.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    pcall(row.book.icon.SetTexCoord, row.book.icon, 0.08, 0.92, 0.08, 0.92)
    row.book:EnableMouse(true)
    row.book:SetScript("OnEnter", function(self)
        local ability = self.ability
        if not (GameTooltip and ability) then return end
        local color = addon.DuelAbilities.RARITIES[ability.rarity].color
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(addon.Items.Get(addon.Items.BookID(ability.id)).name, color[1], color[2], color[3])
        GameTooltip:AddLine(Text["Reaching the target pays this spellbook with the AzeCoin."], 1, 1, 1, true)
        GameTooltip:AddLine(addon.Model.DuelMoveStats(ability), 1, 0.82, 0)
        GameTooltip:AddLine(ability.description, 0.8, 0.8, 0.8, true)
        local learners = addon.Model.DuelLearnersText(ability)
        if learners then GameTooltip:AddLine(learners, 1, 0.5, 0.5, true) end
        GameTooltip:Show()
    end)
    row.book:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    row.book:Hide()
    row:SetScript("OnMouseUp", function(self) if self.taskID then View.OpenProgress(self.taskID) end end)
    row:SetScript("OnEnter", function(self)
        self.background:SetColorTexture(1, 1, 1, 0.1)
        if not (GameTooltip and self.description) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.name:GetText() or "")
        GameTooltip:AddLine(self.description, 1, 1, 1, true)
        if self.podiumText then GameTooltip:AddLine(self.podiumText, 1, 0.82, 0, true) end
        GameTooltip:AddLine(Text["Click: every member's progress"], 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function(self)
        self.background:SetColorTexture(1, 1, 1, 0.04)
        if GameTooltip then GameTooltip:Hide() end
    end)
    return row
end

---@param row table
---@param entry ChallengeViewRow|nil
local function fillTaskRow(row, entry)
    row.taskID = entry and entry.id or nil
    row:SetShown(entry ~= nil)
    if not entry then return end
    row.description = entry.description
    row.podiumText = entry.podiumText
    local FitText = addon.UI.Widgets.FitText
    FitText(row.name, entry.name, FIT)
    FitText(row.reward, entry.rewardText, FIT)
    FitText(row.progress, entry.progressText, FIT)
    local color = entry.done and DONE_COLOR or ACCENT
    row.barFill:SetColorTexture(color[1], color[2], color[3], 0.6)
    row.barFill:SetWidth(math.max(1, BAR_WIDTH * entry.fill))
    row.barFill:SetShown(entry.fill > 0)
    row.check:SetShown(entry.done)
    row.circleButton:SetShown(entry.id == "circle")
    if entry.id == "circle" then applyButton(row.circleButton, View.CircleState()) end
    row.book.ability = entry.book
    row.book:SetShown(entry.book ~= nil)
    if entry.book then
        local color = addon.DuelAbilities.RARITIES[entry.book.rarity].color
        row.book.border:SetColorTexture(color[1], color[2], color[3], 0.9)
        addon.UIHelpers.SetTextureOr(row.book.icon, entry.book.icon, color)
        if row.book.icon.SetDesaturated then row.book.icon:SetDesaturated(entry.done) end
    end
end

------------------------------------------------------------------ the active challenge card

---@param panel table
---@param layout table View.Layout()
local function buildActiveCard(panel, layout)
    local Widgets = addon.UI.Widgets
    local rects = layout.byName
    local own = rects.card
    local card = CreateFrame("Frame", nil, panel)
    place(card, panel, own)
    local plate = card:CreateTexture(nil, "BACKGROUND")
    plate:SetAllPoints(); plate:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.06)
    local heading = Widgets.CreateFontString(card, "GameFontNormalSmall", "LEFT")
    place(heading, card, rects.cardHeading, own)
    Widgets.FitText(heading, Text["Active challenge (once a week, solo)"], FIT)
    widgets.activeName = Widgets.CreateFontString(card, "GameFontNormalLarge", "LEFT")
    place(widgets.activeName, card, rects.cardName, own)
    widgets.activeDescription = Widgets.CreateFontString(card, "GameFontHighlightSmall", "LEFT")
    place(widgets.activeDescription, card, rects.cardDescription, own)
    if widgets.activeDescription.SetJustifyV then widgets.activeDescription:SetJustifyV("TOP") end
    if widgets.activeDescription.SetMaxLines then pcall(widgets.activeDescription.SetMaxLines, widgets.activeDescription, 2) end
    widgets.activeStatus = Widgets.CreateFontString(card, "GameFontHighlightSmall", "LEFT")
    place(widgets.activeStatus, card, rects.cardStatus, own)
    widgets.startButton = Widgets.CreateButton(card, Text["Start"], 120, 22, function()
        addon.ChallengeTracker.BeginCountdown()
        View.Refresh()
    end)
    place(widgets.startButton, card, rects.cardStart, own)
    widgets.startButton:HookScript("OnEnter", function(self)
        if not (GameTooltip and self.tooltip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.tooltip, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    widgets.startButton:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    widgets.activeRewards = Widgets.CreateFontString(card, "GameFontHighlightSmall", "RIGHT")
    place(widgets.activeRewards, card, rects.cardRewards, own)
    -- a click on the card (outside Start) opens every member's score on this week's run; the tooltip has every text
    -- in full
    card:EnableMouse(true)
    card:SetScript("OnMouseUp", function()
        local _, weekKey = currentWeek()
        View.OpenProgress(Challenges.Week(weekKey).active)
    end)
    card:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(widgets.activeName:GetText() or "")
        GameTooltip:AddLine(widgets.activeDescription:GetText() or "", 1, 1, 1, true)
        GameTooltip:AddLine(widgets.activeStatus:GetText() or "", 1, 0.82, 0, true)
        GameTooltip:AddLine(Text["Click: every member's progress"], 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    card:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    widgets.activeCard = card
end

-- The card's Start button and status line from the run's real state (Model.ChallengeStartState).
---@param now integer
---@param weekKey string
---@param active ChallengeEntry
---@return ChallengeStartView
function View.StartState(now, weekKey, active)
    local Tracker = addon.ChallengeTracker
    local running = Challenges.Running()
    local run = not running and Challenges.RunOf(weekKey) or nil
    local rank
    if run then
        for _, row in ipairs(Challenges.Ranking(addon.Games.AllRecords(), active.id, weekKey, addon.Utility.Me())) do
            if row.mine then rank = row.rank end
        end
    end
    return addon.Model.ChallengeStartState({ now = now, minutes = math.floor(active.duration / 60), running = running,
        run = run, rank = rank, grouped = addon.Api.IsGrouped(), countdown = Tracker.countdown and Tracker.countdown.shown,
        circle = Tracker.circle ~= nil })
end

------------------------------------------------------------------ the progress overlay

---@param parent table
---@return table row
local function createProgressRow(parent)
    local Widgets = addon.UI.Widgets
    local row = CreateFrame("Frame", nil, parent)
    row.background = row:CreateTexture(nil, "BACKGROUND")
    row.background:SetAllPoints(); row.background:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.12)
    row.rank = Widgets.CreateFontString(row, "GameFontHighlightSmall", "RIGHT")
    row.rank:SetPoint("LEFT", 0, 0); row.rank:SetWidth(24)
    row.name = Widgets.CreateFontString(row, "GameFontHighlightSmall", "LEFT")
    row.name:SetPoint("LEFT", 30, 0); row.name:SetWidth(150)
    row.value = Widgets.CreateFontString(row, "GameFontHighlightSmall", "RIGHT")
    row.value:SetPoint("LEFT", 182, 0); row.value:SetWidth(90)
    return row
end

---@param row table
---@param entry ChallengeProgressRow
local function fillProgressRow(row, entry)
    row.background:SetShown(entry.mine)
    row.rank:SetText(tostring(entry.rank))
    row.name:SetText(entry.name)
    local color = entry.done and DONE_COLOR or { 1, 1, 1 }
    row.value:SetText(entry.text)
    row.value:SetTextColor(color[1], color[2], color[3])
end

local function buildOverlay(panel)
    local Widgets = addon.UI.Widgets
    local overlay = CreateFrame("Frame", nil, panel)
    overlay:SetAllPoints(panel)
    overlay:SetFrameLevel((panel:GetFrameLevel() or 1) + 10)
    overlay:EnableMouse(true)
    local plate = overlay:CreateTexture(nil, "BACKGROUND")
    plate:SetAllPoints(); plate:SetColorTexture(0.05, 0.05, 0.07, 0.96)
    widgets.overlayTitle = Widgets.CreateFontString(overlay, "GameFontNormal", "LEFT")
    widgets.overlayTitle:SetPoint("TOPLEFT", 8, -6); widgets.overlayTitle:SetWidth(WIDTH - 40)
    local close = Widgets.CreateButton(overlay, "x", 22, 20, function() View.OpenProgress(nil) end)
    close:SetPoint("TOPRIGHT", -4, -4)
    widgets.progressList = Widgets.CreateScrollList(overlay, WIDTH - 10, addon.UI.Widgets.ROW_HEIGHT * 14, createProgressRow, fillProgressRow)
    widgets.progressList:SetPoint("TOPLEFT", 6, -30)
    widgets.progressEmpty = Widgets.CreateFontString(overlay, "GameFontDisable", "CENTER")
    widgets.progressEmpty:SetPoint("TOP", 0, -90); widgets.progressEmpty:SetWidth(WIDTH - 20)
    widgets.progressEmpty:SetText(Text["Nobody has progress on this task yet."])
    overlay:Hide()
    widgets.overlay = overlay
end

-- Opens the overlay with every member's progress on task `id` this week; nil closes it.
---@param id string|nil
function View.OpenProgress(id)
    if not widgets.overlay then return end
    local entry = id and Challenges.BY_ID[id]
    View.state.progressID = entry and id or nil
    widgets.content:SetShown(not entry)
    if not entry then widgets.overlay:Hide() return end
    local _, weekKey = currentWeek()
    local rows = addon.Model.ChallengeProgressRows(addon.Games.AllRecords(), id, weekKey, addon.Utility.Me())
    widgets.overlayTitle:SetText(entry.name)
    widgets.progressList:SetData(rows)
    widgets.progressEmpty:SetShown(#rows == 0)
    widgets.overlay:Show()
end

------------------------------------------------------------------ build and refresh

---@param panel table the stage panel GamesTab made for "challenges"
function View.Build(panel)
    local Widgets = addon.UI.Widgets
    widgets.panel = panel
    -- the task list and the active card; hidden while the progress overlay is open
    local content = CreateFrame("Frame", nil, panel)
    content:SetAllPoints(panel)
    widgets.content = content
    local layout = View.Layout()
    widgets.title = Widgets.CreateFontString(content, "GameFontNormal", "LEFT")
    place(widgets.title, content, layout.byName.title)
    Widgets.FitText(widgets.title, Text["Weekly challenges"], FIT)
    widgets.timeLeft = Widgets.CreateFontString(content, "GameFontHighlightSmall", "RIGHT")
    place(widgets.timeLeft, content, layout.byName.timeLeft)
    widgets.taskRows = {}
    for index = 1, View.TASK_ROWS do widgets.taskRows[index] = createTaskRow(content, index, layout) end
    buildActiveCard(content, layout)
    buildOverlay(panel)
    if panel.HookScript then
        panel:HookScript("OnShow", function() View.Refresh() end)
        panel:HookScript("OnHide", function() View.UpdateTicker() end)
    end
end

-- Redraws the tasks, the time left, the active card and an open overlay.
function View.Refresh()
    if not widgets.panel then return end
    local now, weekKey = currentWeek()
    View.state.circleOn = addon.ChallengeTracker.circle ~= nil
    local records = addon.Games.AllRecords()
    local FitText = addon.UI.Widgets.FitText
    FitText(widgets.timeLeft, Format(Text["{time} left"], { time = addon.Model.ChallengeTimeLeft(now) }), FIT)
    local rows = addon.Model.ChallengeRows(addon.Utility.Me(), now, records)
    for index, row in ipairs(widgets.taskRows) do fillTaskRow(row, rows[index]) end
    local active = Challenges.BY_ID[Challenges.Week(weekKey).active]
    if active then
        FitText(widgets.activeName, active.name, FIT)
        widgets.activeDescription:SetText(active.description)
        local Coins = addon.Games.Coins
        FitText(widgets.activeRewards, Format("{first} / {second} / {third}", { first = Coins(active.rewards[1]),
            second = Coins(active.rewards[2]), third = Coins(active.rewards[3]) }) .. addon.Model.COIN_MARKUP, FIT)
        local start = View.StartState(now, weekKey, active)
        FitText(widgets.activeStatus, start.status, FIT)
        applyButton(widgets.startButton, start)
    end
    if View.state.progressID then View.OpenProgress(View.state.progressID) end
    View.UpdateTicker()
end

-- While the panel is on screen during a run, the time left ticks once a second; hidden or without a run, no ticker.
function View.UpdateTicker()
    local wanted = widgets.panel and widgets.panel:IsVisible() and Challenges.Running() ~= nil
    if wanted and not View.ticker and C_Timer and C_Timer.NewTicker then
        View.ticker = C_Timer.NewTicker(1, function()
            addon.Log.Protected("challenges.view", "the challenges view tick failed", View.Refresh)
        end)
    elseif not wanted and View.ticker then
        if type(View.ticker) == "table" and View.ticker.Cancel then View.ticker:Cancel() end
        View.ticker = nil
    end
end

addon.Events.On("CHALLENGES_CHANGED", function() View.Refresh() end)
-- "3, 2, 1" of the run or of a circle attempt, "Go!" (0) or a cancel (nil): both buttons follow
addon.Events.On("CHALLENGE_COUNTDOWN", function() View.Refresh() end)
-- a circle attempt began or ended (the event also comes with every live sample: those redraw nothing here)
addon.Events.On("CIRCLE_CHANGED", function()
    local on = addon.ChallengeTracker.circle ~= nil
    if on == View.state.circleOn then return end
    View.state.circleOn = on
    View.Refresh()
end)
