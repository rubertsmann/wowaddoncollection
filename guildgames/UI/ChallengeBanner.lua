local addonName, addon = ...

-- The challenge announcements on the screen, outside the GuildGames window: a banner for each completed challenge (mine
-- and other members'), the "3, 2, 1, Go!" before a run or a circle attempt, the HUD while my run is on and the live
-- display of a circle attempt with its Stop button. Banners queue: one every
-- SHOW_SECONDS, at most QUEUE_LIMIT waiting, the rest summed in one "+N more" banner. The banner and sound toggles are
-- Challenges.Settings().
---@class ChallengeBannerModule
local Banner = {}
addon.ChallengeBanner = Banner

local Challenges, Api = addon.Challenges, addon.Api
local Text, Format = addon.Text, addon.Locale.Format

local SHOW_SECONDS = 5
local QUEUE_LIMIT = 10
local UPDATE_EVERY = 0.25
local MULTIKILL_BAR = 180
local MULTIKILL_FADE = 2.5     -- seconds a broken multikill takes to fade out
local CIRCLE_BAR = 200
local CIRCLE_RESULT_SECONDS = 6 -- seconds the result of a circle attempt stays
local COMPLETION_SOUND = { "UI_QUEST_ROLLING_FORWARD_01", "LEVELUPSOUND", "IG_MAINMENU_OPTION_CHECKBOX_ON" }

Banner.widgets = {}
Banner.queue = {}
Banner.overflow = 0          -- banners dropped beyond QUEUE_LIMIT, shown as "+N more"
Banner.shownAt = nil         -- clock of the banner on screen, nil when none is

local widgets = Banner.widgets

local function build()
    if widgets.frame then return end
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(420, 40); frame:SetPoint("TOP", UIParent, "TOP", 0, -140)
    frame:SetFrameStrata("HIGH")
    frame:Hide()
    widgets.frame = frame
    local text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    text:SetPoint("CENTER"); text:SetWidth(420)
    widgets.text = text

    local countdown = UIParent:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    countdown:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    countdown:Hide()
    widgets.countdown = countdown

    local hud = CreateFrame("Frame", nil, UIParent)
    hud:SetSize(260, 22); hud:SetPoint("TOP", UIParent, "TOP", 0, -100)
    hud:Hide()
    widgets.hud = hud
    local hudText = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    hudText:SetPoint("CENTER")
    widgets.hudText = hudText

    -- the multikill in progress: "Multikill x3 (best 4)" over a bar that drains while the next kill can extend it
    local multikill = CreateFrame("Frame", nil, UIParent)
    multikill:SetSize(200, 30); multikill:SetPoint("TOP", UIParent, "TOP", 0, -186)
    multikill:Hide()
    widgets.multikill = multikill
    local multikillText = multikill:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    multikillText:SetPoint("TOP", 0, 0)
    widgets.multikillText = multikillText
    local barBack = multikill:CreateTexture(nil, "BACKGROUND")
    barBack:SetPoint("BOTTOM", 0, 0); barBack:SetSize(MULTIKILL_BAR, 6); barBack:SetColorTexture(0, 0, 0, 0.6)
    local bar = multikill:CreateTexture(nil, "ARTWORK")
    bar:SetPoint("LEFT", barBack, "LEFT", 0, 0); bar:SetHeight(6); bar:SetColorTexture(1, 0.5, 0.1, 0.9)
    bar.fraction = 1
    widgets.multikillBar = bar
    -- every frame while shown: the window is about a second, the ticker below is too coarse for it
    multikill:SetScript("OnUpdate", function()
        addon.Log.Protected("challenge.multikill", "the multikill countdown failed", Banner.UpdateMultikill, Api.Clock())
    end)

    -- the circle attempt: what to do now, the loop so far (bar), the shape numbers, Stop
    local circle = CreateFrame("Frame", nil, UIParent)
    circle:SetSize(300, 84); circle:SetPoint("TOP", UIParent, "TOP", 0, -226)
    circle:Hide()
    widgets.circle = circle
    local circleBack = circle:CreateTexture(nil, "BACKGROUND")
    circleBack:SetAllPoints(); circleBack:SetColorTexture(0, 0, 0, 0.45)
    local circleTitle = circle:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    circleTitle:SetPoint("TOP", 0, -6); circleTitle:SetWidth(290)
    widgets.circleTitle = circleTitle
    local circleDetail = circle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    circleDetail:SetPoint("TOP", 0, -30); circleDetail:SetWidth(290)
    widgets.circleDetail = circleDetail
    local loopBack = circle:CreateTexture(nil, "ARTWORK")
    loopBack:SetPoint("BOTTOMLEFT", 8, 10); loopBack:SetSize(CIRCLE_BAR, 8); loopBack:SetColorTexture(0, 0, 0, 0.6)
    widgets.circleBarBack = loopBack
    local loopBar = circle:CreateTexture(nil, "ARTWORK", nil, 1)
    loopBar:SetPoint("LEFT", loopBack, "LEFT", 0, 0); loopBar:SetHeight(8); loopBar:SetColorTexture(0.35, 0.85, 0.35, 0.9)
    widgets.circleBar = loopBar
    widgets.circleStop = addon.UI.Widgets.CreateButton(circle, Text["Stop"], 70, 20, function()
        addon.Log.Protected("challenge.circleStop", "stopping the circle failed", addon.ChallengeTracker.StopCircle)
    end)
    widgets.circleStop:SetPoint("BOTTOMRIGHT", -8, 4)

    local ticker = CreateFrame("Frame", nil, UIParent)
    local waited = 0
    ticker:SetScript("OnUpdate", function(_, elapsed)
        waited = waited + (elapsed or 0)
        if waited < UPDATE_EVERY then return end
        waited = 0
        addon.Log.Protected("challenge.banner", "the challenge banner failed", function()
            Banner.Update(Api.Clock())
            Banner.RefreshHud(addon.Utility.Now())
            Banner.RefreshCircle()
        end)
    end)
    widgets.ticker = ticker
end

---@param text string
local function show(text, clock)
    build()
    widgets.text:SetText(text)
    widgets.frame:Show()
    Banner.shownAt = clock
end

-- Queues a banner; shows it at once when none is on screen. Returns the text shown now, or nil.
---@param text string
---@return string|nil
function Banner.Push(text)
    local clock = Api.Clock()
    if not Banner.shownAt then show(text, clock) return text end
    if #Banner.queue < QUEUE_LIMIT then Banner.queue[#Banner.queue + 1] = text else Banner.overflow = Banner.overflow + 1 end
    return nil
end

-- Moves the queue on: the banner on screen stays SHOW_SECONDS, then the next one (or "+N more") or none. Returns the
-- text of a banner shown now, or nil.
---@param clock number
---@return string|nil
function Banner.Update(clock)
    if not Banner.shownAt or clock - Banner.shownAt < SHOW_SECONDS then return nil end
    local text = table.remove(Banner.queue, 1)
    if not text and Banner.overflow > 0 then
        text = Format(Text["+{count} more"], { count = Banner.overflow })
        Banner.overflow = 0
    end
    if text then show(text, clock) return text end
    Banner.shownAt = nil
    if widgets.frame then widgets.frame:Hide() end
    return nil
end

-- A completion banner (toggle) with its sound (toggle).
---@param text string
local function announce(text)
    local settings = Challenges.Settings()
    if settings.banner then Banner.Push(text) end
    if settings.sound then Api.PlaySoundNamed(COMPLETION_SOUND) end
end

---@param name any another member's "Name-Realm" from a synced record
---@return string the name without realm, made safe to show
local function shortName(name)
    local short = tostring(name):match("^([^%-]+)") or tostring(name)
    return addon.Utility.Escape(short)
end

------------------------------------------------------------------ countdown and run HUD

-- "3", "2", "1", "Go!" (0) or hidden (nil).
---@param left integer|nil
function Banner.ShowCountdown(left)
    build()
    if left == nil then widgets.countdown:Hide() return end
    widgets.countdown:SetText(left > 0 and tostring(left) or Text["Go!"])
    widgets.countdown:Show()
    if left == 0 and C_Timer and C_Timer.After then
        C_Timer.After(1, function() if widgets.countdown:GetText() == Text["Go!"] then widgets.countdown:Hide() end end)
    end
end

-- The HUD while my run is on: its name, the time left (m:ss) and the score.
---@param now integer
function Banner.RefreshHud(now)
    build()
    local run = Challenges.Running()
    local entry = run and Challenges.BY_ID[run.id]
    if not entry then widgets.hud:Hide() return end
    local left = math.max(0, run.endsAt - now)
    widgets.hudText:SetText(Format(Text["{name}: {time} left, score {score}"],
        { name = entry.name, time = ("%d:%02d"):format(math.floor(left / 60), left % 60), score = run.score or 0 }))
    widgets.hud:Show()
end

------------------------------------------------------------------ multikill in progress

---@param fraction number 0..1 of the window left
local function setMultikillBar(fraction)
    widgets.multikillBar.fraction = fraction
    widgets.multikillBar:SetWidth(math.max(1, MULTIKILL_BAR * fraction))
end

-- Shows the multikill in progress (from Challenges.MultikillState) at full strength. Without one, a display still on
-- screen keeps its last count with an empty bar and fades out over MULTIKILL_FADE seconds from `clock`.
---@param state { count: integer, left: number, window: number, best: integer }|nil
---@param clock number|nil
local function showMultikill(state, clock)
    build()
    local multikill = widgets.multikill
    if state then
        Banner.multikillFadeFrom = nil
        local multikillText = widgets.multikillText
        multikillText:SetText(Format(Text["Multikill x{count} (best {best})"], { count = state.count, best = state.best }))
        setMultikillBar(math.max(0, math.min(1, state.left / state.window)))
        multikill:SetAlpha(1)
        multikill:Show()
        return
    end
    if not multikill:IsShown() then return end
    clock = clock or Api.Clock()
    Banner.multikillFadeFrom = Banner.multikillFadeFrom or clock
    local alpha = 1 - (clock - Banner.multikillFadeFrom) / MULTIKILL_FADE
    if alpha <= 0 then
        Banner.multikillFadeFrom = nil
        multikill:Hide()
        return
    end
    setMultikillBar(0)
    multikill:SetAlpha(alpha)
end

-- One frame of the countdown: the bar drains; when the window ran out the display fades out.
---@param clock number
function Banner.UpdateMultikill(clock)
    showMultikill(Challenges.MultikillState(clock), clock)
end

------------------------------------------------------------------ the circle attempt

-- The live display's lines for an attempt's state (Circle.Live): title, detail, the loop bar's fraction and whether
-- the title is green (far enough out in phase 1).
---@param live CircleLive
---@return string title, string detail, number fraction, boolean good
function Banner.CircleLines(live)
    if live.phase == 1 then
        local title = Format(Text["Walk out: {distance} / {minimum} yd"],
            { distance = ("%.1f"):format(live.distance), minimum = ("%.1f"):format(addon.Circle.MIN_RADIUS) })
        local detail = live.reached and Text["Far enough: turn and walk around the spot."] or Text["Walk away from the spot."]
        return title, detail .. " " .. Format(Text["{seconds} s left"], { seconds = math.ceil(live.left) }), 0, live.reached
    end
    local title = Format(Text["Loop {degrees} of 360 degrees, {seconds} s left"],
        { degrees = math.floor(live.degrees), seconds = math.ceil(live.left) })
    local detail = Format(Text["Radius {radius} yd, off now {off}%, average off {average}%"], {
        radius = ("%.1f"):format(live.radius or live.distance),
        off = ("%+.1f"):format((live.offNow or 0) * 100), average = ("%.1f"):format((live.deviation or 0) * 100) })
    return title, detail, math.min(1, live.degrees / 360), live.degrees >= 360
end

-- Shows the live display while an attempt runs, its result for CIRCLE_RESULT_SECONDS after, else hides it.
function Banner.RefreshCircle()
    local tracker = addon.ChallengeTracker
    if not widgets.circle and not (tracker.circle or tracker.circleResult) then return end
    build()
    local live = tracker.CircleLive()
    local result = tracker.circleResult
    local circle = widgets.circle
    if live then
        local title, detail, fraction, good = Banner.CircleLines(live)
        widgets.circleTitle:SetText(title)
        if good then widgets.circleTitle:SetTextColor(0.35, 0.85, 0.35) else widgets.circleTitle:SetTextColor(1, 0.82, 0) end
        widgets.circleDetail:SetText(detail)
        widgets.circleBar:SetWidth(math.max(1, CIRCLE_BAR * fraction))
        widgets.circleBar:SetShown(fraction > 0)
        widgets.circleBarBack:Show()
        widgets.circleStop:Show()
        circle:Show()
        return
    end
    if result and Api.Clock() - result.clock < CIRCLE_RESULT_SECONDS then
        widgets.circleTitle:SetText(result.text or "")
        if result.value then widgets.circleTitle:SetTextColor(0.35, 0.85, 0.35) else widgets.circleTitle:SetTextColor(1, 0.4, 0.3) end
        widgets.circleDetail:SetText("")
        widgets.circleBar:Hide(); widgets.circleBarBack:Hide(); widgets.circleStop:Hide()
        circle:Show()
        return
    end
    circle:Hide()
end

------------------------------------------------------------------ events

addon.Events.On("CHALLENGE_COUNTDOWN", function(left) Banner.ShowCountdown(left) end)
addon.Events.On("CHALLENGES_CHANGED", function() Banner.RefreshHud(addon.Utility.Now()) end)
addon.Events.On("CHALLENGE_MULTIKILL", function(state) showMultikill(state) end)
addon.Events.On("CIRCLE_CHANGED", function() Banner.RefreshCircle() end)

addon.Events.On("CHALLENGE_COMPLETED", function(event)
    local entry = Challenges.BY_ID[event.id]
    if not entry then return end
    if event.kind == "runEnded" then
        announce(Format(Text["Challenge over: {task}, score {score}"], { task = entry.name, score = event.value or 0 }))
        Banner.RefreshHud(addon.Utility.Now())
    else
        announce(Format(Text["Challenge done: {task}"], { task = entry.name }))
    end
end)

addon.Events.On("CHALLENGE_PEER", function(found)
    for _, completion in ipairs(found) do
        local entry = Challenges.BY_ID[completion.id]
        if entry then
            announce(Format(Text["{name} completed {task}"], { name = shortName(completion.name), task = entry.name }))
        end
    end
end)
