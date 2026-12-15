local addonName, addon = ...

-- The Challenges panel (seventh game of the full window): this week's tasks with their progress and reward, the time
-- left in the week, and the active challenge card with its Start button. The perfect circle's row has its own Start. A click on a task opens an overlay with every
-- member's progress on it. The texts come from Core/View/Model.lua; the counting is Core/Data/Challenges.lua.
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

-- The bottom edge of the active card below the task rows (must stay within the stage).
---@return integer
function View.LayoutBottom() return LIST_TOP + View.TASK_ROWS * ROW_HEIGHT + 8 + CARD_HEIGHT end
View.STAGE_HEIGHT = STAGE_HEIGHT
local BAR_WIDTH = 200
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

------------------------------------------------------------------ task rows

---@param parent table
---@param index integer
---@return table row
local function createTaskRow(parent, index)
    local Widgets = addon.UI.Widgets
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(WIDTH, ROW_HEIGHT - 4)
    row:SetPoint("TOPLEFT", 4, -LIST_TOP - (index - 1) * ROW_HEIGHT)
    row:EnableMouse(true)
    row.background = row:CreateTexture(nil, "BACKGROUND")
    row.background:SetAllPoints(); row.background:SetColorTexture(1, 1, 1, 0.04)
    row.name = Widgets.CreateFontString(row, "GameFontNormal", "LEFT")
    row.name:SetPoint("TOPLEFT", 6, -4); row.name:SetWidth(190)
    row.reward = Widgets.CreateFontString(row, "GameFontHighlightSmall", "RIGHT")
    row.reward:SetPoint("TOPRIGHT", -6, -5); row.reward:SetWidth(90)
    row.barBack = row:CreateTexture(nil, "ARTWORK")
    row.barBack:SetPoint("BOTTOMLEFT", 6, 4); row.barBack:SetSize(BAR_WIDTH, 12)
    row.barBack:SetColorTexture(0, 0, 0, 0.5)
    row.barFill = row:CreateTexture(nil, "ARTWORK", nil, 1)
    row.barFill:SetPoint("BOTTOMLEFT", row.barBack, "BOTTOMLEFT", 0, 0); row.barFill:SetHeight(12)
    row.progress = Widgets.CreateFontString(row, "GameFontHighlightSmall", "CENTER")
    row.progress:SetPoint("CENTER", row.barBack, "CENTER", 0, 0); row.progress:SetWidth(BAR_WIDTH)
    row.check = row:CreateTexture(nil, "OVERLAY")
    row.check:SetSize(16, 16); row.check:SetPoint("LEFT", row.barBack, "RIGHT", 8, 0)
    addon.UIHelpers.SetTextureOr(row.check, CHECK_ICON, DONE_COLOR)
    row.circleButton = Widgets.CreateButton(row, Text["Start"], 70, 18, function()
        addon.ChallengeTracker.BeginCircle()
        View.Refresh()
    end)
    row.circleButton:SetPoint("BOTTOMRIGHT", -6, 2)
    row.circleButton:Hide()
    -- a book task's spellbook: its icon in the rarity colour's frame, the book in the tooltip
    row.book = CreateFrame("Frame", nil, row)
    row.book:SetSize(18, 18); row.book:SetPoint("BOTTOMRIGHT", -6, 2)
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
    row.name:SetText(entry.name)
    row.reward:SetText(entry.rewardText)
    row.progress:SetText(entry.progressText)
    local color = entry.done and DONE_COLOR or ACCENT
    row.barFill:SetColorTexture(color[1], color[2], color[3], 0.6)
    row.barFill:SetWidth(math.max(1, BAR_WIDTH * entry.fill))
    row.barFill:SetShown(entry.fill > 0)
    row.check:SetShown(entry.done)
    row.circleButton:SetShown(entry.id == "circle")
    row.circleButton:SetEnabled(entry.id == "circle" and not addon.ChallengeTracker.circle)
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

local function buildActiveCard(panel)
    local Widgets = addon.UI.Widgets
    local top = -LIST_TOP - View.TASK_ROWS * ROW_HEIGHT - 8
    local card = CreateFrame("Frame", nil, panel)
    card:SetPoint("TOPLEFT", 4, top); card:SetSize(WIDTH, CARD_HEIGHT)
    local plate = card:CreateTexture(nil, "BACKGROUND")
    plate:SetAllPoints(); plate:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.06)
    local heading = Widgets.CreateFontString(card, "GameFontNormalSmall", "LEFT")
    heading:SetPoint("TOPLEFT", 6, -6); heading:SetText(Text["Active challenge (once a week, solo)"])
    widgets.activeName = Widgets.CreateFontString(card, "GameFontNormalLarge", "LEFT")
    widgets.activeName:SetPoint("TOPLEFT", 6, -22); widgets.activeName:SetWidth(WIDTH - 12)
    widgets.activeDescription = Widgets.CreateFontString(card, "GameFontHighlightSmall", "LEFT")
    widgets.activeDescription:SetPoint("TOPLEFT", 6, -44); widgets.activeDescription:SetWidth(WIDTH - 12)
    widgets.activeStatus = Widgets.CreateFontString(card, "GameFontHighlightSmall", "LEFT")
    widgets.activeStatus:SetPoint("TOPLEFT", 6, -74); widgets.activeStatus:SetWidth(WIDTH - 12)
    widgets.startButton = Widgets.CreateButton(card, Text["Start"], 120, 22, function()
        addon.ChallengeTracker.BeginCountdown()
        View.Refresh()
    end)
    widgets.startButton:SetPoint("BOTTOMLEFT", 6, 6)
    widgets.activeRewards = Widgets.CreateFontString(card, "GameFontHighlightSmall", "RIGHT")
    widgets.activeRewards:SetPoint("BOTTOMRIGHT", -6, 10); widgets.activeRewards:SetWidth(150)
    -- a click on the card (outside Start) opens every member's score on this week's run
    card:EnableMouse(true)
    card:SetScript("OnMouseUp", function()
        local _, weekKey = currentWeek()
        View.OpenProgress(Challenges.Week(weekKey).active)
    end)
    widgets.activeCard = card
end

-- The card's status line and whether Start is offered.
---@param now integer
---@param weekKey string
---@param active ChallengeEntry
---@return string status, boolean canStart
local function activeStatus(now, weekKey, active)
    local running = Challenges.Running()
    if running then
        local left = math.max(0, running.endsAt - now)
        return Format(Text["Running: {time} left, score {score}"], { time = ("%d:%02d"):format(math.floor(left / 60), left % 60),
            score = running.score or 0 }), false
    end
    local run = Challenges.RunOf(weekKey)
    if run then
        local rank
        for _, row in ipairs(Challenges.Ranking(addon.Games.AllRecords(), active.id, weekKey, addon.Utility.Me())) do
            if row.mine then rank = row.rank end
        end
        return Format(Text["Your score: {score} (#{rank}). Next run next week."], { score = run.score or 0, rank = rank or "-" }), false
    end
    local ok, reason = Challenges.CanStart(now, addon.Api.IsGrouped())
    if not ok and reason == "grouped" then return Text["Leave your group to start the challenge: it counts only solo."], false end
    return Format(Text["{minutes} minutes after a 3 second countdown. Joining a group ends it."],
        { minutes = math.floor(active.duration / 60) }), ok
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
    widgets.title = Widgets.CreateFontString(content, "GameFontNormal", "LEFT")
    widgets.title:SetPoint("TOPLEFT", 8, -4); widgets.title:SetText(Text["Weekly challenges"])
    widgets.timeLeft = Widgets.CreateFontString(content, "GameFontHighlightSmall", "RIGHT")
    widgets.timeLeft:SetPoint("TOPRIGHT", -8, -6); widgets.timeLeft:SetWidth(120)
    widgets.taskRows = {}
    for index = 1, View.TASK_ROWS do widgets.taskRows[index] = createTaskRow(content, index) end
    buildActiveCard(content)
    buildOverlay(panel)
end

-- Redraws the tasks, the time left, the active card and an open overlay.
function View.Refresh()
    if not widgets.panel then return end
    local now, weekKey = currentWeek()
    View.state.circleOn = addon.ChallengeTracker.circle ~= nil
    local records = addon.Games.AllRecords()
    widgets.timeLeft:SetText(Format(Text["{time} left"], { time = addon.Model.ChallengeTimeLeft(now) }))
    local rows = addon.Model.ChallengeRows(addon.Utility.Me(), now, records)
    for index, row in ipairs(widgets.taskRows) do fillTaskRow(row, rows[index]) end
    local active = Challenges.BY_ID[Challenges.Week(weekKey).active]
    if active then
        widgets.activeName:SetText(active.name)
        widgets.activeDescription:SetText(active.description)
        local Coins = addon.Games.Coins
        widgets.activeRewards:SetText(Format("{first} / {second} / {third}", { first = Coins(active.rewards[1]),
            second = Coins(active.rewards[2]), third = Coins(active.rewards[3]) }) .. addon.Model.COIN_MARKUP)
        local status, canStart = activeStatus(now, weekKey, active)
        widgets.activeStatus:SetText(status)
        widgets.startButton:SetEnabled(canStart)
    end
    if View.state.progressID then View.OpenProgress(View.state.progressID) end
end

addon.Events.On("CHALLENGES_CHANGED", function() View.Refresh() end)
-- a circle attempt began or ended (the event also comes with every live sample: those redraw nothing here)
addon.Events.On("CIRCLE_CHANGED", function()
    local on = addon.ChallengeTracker.circle ~= nil
    if on == View.state.circleOn then return end
    View.state.circleOn = on
    View.Refresh()
end)
