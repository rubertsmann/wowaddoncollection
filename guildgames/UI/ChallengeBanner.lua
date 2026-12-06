local addonName, addon = ...

-- The challenge announcements on the screen, outside the GuildGames window: a banner for each completed challenge (mine
-- and other members'), the "3, 2, 1, Go!" before a run and the HUD while my run is on. Banners queue: one every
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

    local ticker = CreateFrame("Frame", nil, UIParent)
    local waited = 0
    ticker:SetScript("OnUpdate", function(_, elapsed)
        waited = waited + (elapsed or 0)
        if waited < UPDATE_EVERY then return end
        waited = 0
        addon.Log.Protected("challenge.banner", "the challenge banner failed", function()
            Banner.Update(Api.Clock())
            Banner.RefreshHud(addon.Utility.Now())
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

------------------------------------------------------------------ events

addon.Events.On("CHALLENGE_COUNTDOWN", function(left) Banner.ShowCountdown(left) end)
addon.Events.On("CHALLENGES_CHANGED", function() Banner.RefreshHud(addon.Utility.Now()) end)
addon.Events.On("CHALLENGE_MULTIKILL", function(state) showMultikill(state) end)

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
