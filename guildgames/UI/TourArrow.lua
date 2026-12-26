local addonName, addon = ...

-- Shows the first steps tour (Core/View/Tour.lua): the helper arrow at the current step's button with a short note and
-- its buttons (back, next, end), then the one-time tips. It only reads where the other frames are, so nothing is
-- anchored to them, and it waits out of sight in combat, in dungeons, during a duel and while a game runs.
---@class TourArrowModule
local TourArrow = {}
addon.TourArrow = TourArrow

local Text, Format = addon.Text, addon.Locale.Format
local Tour = addon.Tour

TourArrow.LOOK_EVERY = 0.2       -- seconds between two looks for the target
TourArrow.FIRST_LOOK = 3         -- seconds after the login
TourArrow.TIP_SEEN_SECONDS = 8   -- a tip shown this long counts as seen once its target is gone

---@type table<string, table> frame, arrow and the note's parts by the names of Tour.NoteLayout
local widgets = {}
TourArrow.widgets = widgets

---@class TourPointer what arrow and note show now
---@field kind "step"|"tip"
---@field key string
---@field target table the frame it points at
---@field side TourSide
---@field text string
---@field isReturn boolean|nil it points at the way back to the step

---@type { pointer: TourPointer|nil, tipSeconds: number, tipKey: string|nil }
local state = { pointer = nil, tipSeconds = 0, tipKey = nil }
TourArrow.state = state

local function settings() return addon.UIHelpers.Settings() end

------------------------------------------------------------------ reading the other frames

---@param frame table|nil
---@return boolean
local function isVisible(frame)
    if type(frame) ~= "table" or type(frame.IsVisible) ~= "function" then return false end
    local ok, visible = pcall(frame.IsVisible, frame)
    return ok and addon.Api.NotSecret(visible) and true or false
end

---@param frame table
---@param method string
---@return number|nil
local function measure(frame, method)
    if type(frame[method]) ~= "function" then return nil end
    local ok, value = pcall(frame[method], frame)
    value = ok and addon.Api.NotSecret(value) or nil
    return type(value) == "number" and value or nil
end

-- A frame's place on the screen in UIParent units, or nil when the client does not tell.
---@param frame table
---@return TourRect|nil
local function screenRect(frame)
    local left, right, bottom, top = measure(frame, "GetLeft"), measure(frame, "GetRight"), measure(frame, "GetBottom"), measure(frame, "GetTop")
    if not (left and right and bottom and top) then return nil end
    local screenScale = measure(UIParent, "GetEffectiveScale") or 1
    local scale = (measure(frame, "GetEffectiveScale") or 1) / (screenScale > 0 and screenScale or 1)
    return { left = left * scale, right = right * scale, bottom = bottom * scale, top = top * scale }
end

TourArrow.ScreenRect = screenRect

---@return boolean
local function isFullShown() return isVisible(addon.UI.parts.header) end

------------------------------------------------------------------ the targets

-- the full window's targets that are no game icon and no AzeCaught tab
local FULL_TARGETS = {
    wallet = function() return addon.GamesTab.widgets.balanceHover end,
    leaderboard = function() return addon.UI.parts.sidebarButton end,
    changelog = function() return addon.UI.parts.changeLogButton end,
    grip = function() return addon.UI.parts.grip end,
    minimal = function() return addon.UI.parts.switchButton end,
    dungeons = function() return addon.AzeCaughtPanel.widgets.dungeonsButton end,
}

-- Where the arrow points for `step` now: its own button, or the way back to it.
---@param step TourStep
---@return table|nil target
---@return boolean|nil isReturn
function TourArrow.StepTarget(step)
    local PetView, GamesTab, Panel = addon.PetView, addon.GamesTab, addon.AzeCaughtPanel
    if step.place == "pet" then
        if not PetView.IsShown() then return nil end
        return step.key == "switch" and PetView.widgets.switch or PetView.widgets.pet
    end
    if not isFullShown() then
        if PetView.IsShown() then return PetView.widgets.switch, true end
        return nil
    end
    local gameButtons = GamesTab.widgets.gameButtons or {}
    if step.view then
        if GamesTab.state.game ~= step.game then return gameButtons[step.game], true end
        local tab = (Panel.widgets.viewButtons or {})[step.view]
        if step.key == step.view then return tab end
        if Panel.state.view ~= step.view then return tab, true end
    end
    local find = FULL_TARGETS[step.key]
    if find then return find() end
    return gameButtons[step.game]
end

local function duelButton(isNpc)
    local button = addon.DuelInvite.widgets.button
    if button and (button.npc and true or false) == isNpc then return button end
end

---@type table<string, fun(): table|nil>
local TIP_TARGETS = {
    bag = function() return addon.CatchItems.widgets.bag end,
    bubble = function() return addon.DungeonBubble.widgets.frame end,
    npcduel = function() return duelButton(true) end,
    playerduel = function() return duelButton(false) end,
    rest = function() return addon.InnkeeperTab.widgets.tab end,
    box = function() return addon.InnkeeperTab.widgets.box end,
    shop = function() return addon.InnkeeperTab.widgets.shop end,
    party = function() return addon.AzeCaughtPanel.widgets.partyButton end,
    care = function() return (addon.PetView.widgets.gauges or {}).feed end,
    train = function() return addon.PetView.widgets.trainButton end,
    carousel = function() return addon.PetView.widgets.next end,
}
TourArrow.TIP_TARGETS = TIP_TARGETS

-- Whether nothing may be shown at all, and whether only the tips that belong to combat and dungeons may.
---@return boolean isBlocked
---@return boolean isRestricted
function TourArrow.Waits()
    local question = addon.OutsideDuelsPrompt.widgets.frame
    if addon.GamesTab.IsBusy() or addon.Duels.Busy() or isVisible(question) then return true, true end
    local instance = addon.Api.InInstance()
    return false, addon.Api.InCombat() or (instance ~= nil and instance ~= "none")
end

-- What to point at now, or nil.
---@return TourPointer|nil
function TourArrow.Find()
    local isBlocked, isRestricted = TourArrow.Waits()
    if isBlocked then return nil end
    local ui = settings()
    local step = Tour.Current(ui)
    if step then
        if isRestricted then return nil end
        if step.place == "pet" and isFullShown() then
            Tour.SkipPetSteps(ui)
            step = Tour.Current(ui)
            if not step then return nil end
        end
        local target, isReturn = TourArrow.StepTarget(step)
        if not target or not isVisible(target) then return nil end
        local text = isReturn and Tour.ReturnText() or step.text()
        if not isReturn and step.view and addon.AzeCaughtPanel.ViewLocked(step.view) then
            text = text .. "\n" .. Text["Catch a companion first: your next catch becomes it."]
        end
        return { kind = "step", key = step.key, target = target, side = step.side, text = text, isReturn = isReturn or nil }
    end
    for _, tip in ipairs(Tour.TIPS) do
        if not Tour.IsTipSeen(ui, tip.key) and (tip.anywhere or not isRestricted) then
            local target = TIP_TARGETS[tip.key]()
            if target and isVisible(target) and screenRect(target) then
                return { kind = "tip", key = tip.key, target = target, side = tip.side, text = tip.text() }
            end
        end
    end
    return nil
end

-- Whether the tour itself is pointing at something (the arena guide's arrow waits then).
---@return boolean
function TourArrow.IsTouring() return state.pointer ~= nil and state.pointer.kind == "step" end

------------------------------------------------------------------ the note's buttons

-- Opens what `step` is about.
---@param step TourStep|nil
local function open(step)
    if not step or addon.GamesTab.IsBusy() then return end
    if step.place == "pet" then
        if not addon.PetView.IsShown() then addon.UI.SetMode("minimal") end
        return
    end
    addon.UI.ShowFull()
    if step.game then addon.GamesTab.SelectGame(step.game) end
    if step.view and not addon.AzeCaughtPanel.ViewLocked(step.view) then addon.AzeCaughtPanel.SelectView(step.view) end
end

---@param direction 1|-1
function TourArrow.Go(direction)
    local ui, pointer = settings(), state.pointer
    if not pointer then return end
    if pointer.kind == "tip" then
        Tour.MarkTip(ui, pointer.key)
    elseif pointer.isReturn and direction > 0 then
        open(Tour.Current(ui))
    else
        local step = Tour.Move(ui, direction)
        addon.Log.Debug("tour.step", "the tour moved", { from = pointer.key, to = step and step.key or Tour.DONE })
        open(step)
    end
    TourArrow.Look()
end

-- The cross: ends the tour, or turns the remaining tips off.
function TourArrow.Close()
    local ui, pointer = settings(), state.pointer
    if pointer and pointer.kind == "tip" then Tour.EndTips(ui) else Tour.End(ui) end
    addon.Log.Information("tour.end", "the tour or its tips were closed", { at = pointer and pointer.key })
    TourArrow.Look()
end

-- Starts from the first step, every tip included.
function TourArrow.Start()
    if not addon.db then return end
    Tour.Start(settings())
    addon.Log.Information("tour.start", "the tour was started")
    local isBlocked, isRestricted = TourArrow.Waits()
    if isBlocked or isRestricted then
        addon.Print(Text["The tour starts as soon as you are out of combat, dungeons and running games."])
    else
        open(Tour.Current(settings()))
    end
    TourArrow.Look()
end

------------------------------------------------------------------ drawing

local function build()
    if widgets.frame then return end
    local Widgets = addon.UI.Widgets
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetFrameStrata("DIALOG"); frame:EnableMouse(true); frame:Hide()
    local plate = frame:CreateTexture(nil, "BACKGROUND")
    plate:SetAllPoints(); plate:SetColorTexture(0.05, 0.05, 0.07, 0.95)
    addon.UIHelpers.AddBorder(frame, { 0.9, 0.2, 0.15, 0.9 }, 0)
    widgets.frame = frame
    widgets.arrow = addon.HelperArrow.Create(UIParent)
    widgets.arrow:SetFrameStrata("DIALOG")
    widgets.text = Widgets.CreateFontString(frame, "GameFontHighlightSmall", "LEFT")
    pcall(widgets.text.SetWordWrap, widgets.text, true)
    pcall(widgets.text.SetJustifyV, widgets.text, "TOP")
    widgets.counter = Widgets.CreateFontString(frame, "GameFontDisableSmall", "LEFT")
    local function button(name, kind, label, action, ...)
        local arguments = { ... }
        widgets[name] = Widgets.CreateIconButton(frame, kind, Tour.NOTE_BUTTON, label, function()
            addon.Log.Protected("tour.click", "the tour's button failed", action, unpack(arguments))
        end)
    end
    button("back", "back", Text["Back"], TourArrow.Go, -1)
    button("next", "nextpage", Text["Next"], TourArrow.Go, 1)
    button("close", "decline", Text["End the tour"], TourArrow.Close)
end

-- Fills the note for `pointer` and gives every part its rectangle.
---@param pointer TourPointer
local function fill(pointer)
    local isTip, ui = pointer.kind == "tip", settings()
    widgets.text:SetWidth(Tour.NOTE_WIDTH - 2 * Tour.NOTE_PADDING)
    widgets.text:SetHeight(0)   -- the height of the note before would cut this text and be measured instead of its own
    widgets.text:SetText(pointer.text)
    local layout = Tour.NoteLayout(tonumber(widgets.text:GetStringHeight()) or 36, isTip)
    widgets.frame:SetSize(layout.width, layout.height)
    widgets.noteWidth, widgets.noteHeight = layout.width, layout.height
    for _, name in ipairs({ "back", "counter" }) do widgets[name]:SetShown(not isTip) end
    for _, rect in ipairs(layout.rects) do
        local region = widgets[rect.name]
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", widgets.frame, "TOPLEFT", rect.left, -rect.top)
        region:SetSize(rect.right - rect.left, rect.bottom - rect.top)
    end
    widgets.counter:SetText(Tour.Counter(ui))
    local isLast = isTip or Tour.Neighbour(ui, 1) == nil
    widgets.next:SetKind(isLast and "accept" or "nextpage")
    widgets.next:SetLabel(isTip and Text["Got it"] or isLast and Text["End the tour"] or Text["Next"])
    widgets.back:SetEnabled(Tour.Neighbour(ui, -1) ~= nil)
    widgets.close:SetLabel(isTip and Text["No more tips"] or Text["End the tour"])
end

-- Puts arrow and note where the target is now; hides both while it is off the screen.
---@param elapsedSeconds number
local function place(elapsedSeconds)
    local pointer = state.pointer
    if not pointer then return end
    local target = screenRect(pointer.target)
    local width, height = measure(UIParent, "GetWidth") or 1920, measure(UIParent, "GetHeight") or 1080
    local spot = target and Tour.Place(target, pointer.side, widgets.noteWidth, widgets.noteHeight, width, height)
    widgets.frame:SetShown(spot ~= nil); widgets.arrow:SetShown(spot ~= nil)
    if not spot then return end
    if widgets.side ~= spot.side then
        widgets.side = spot.side
        addon.HelperArrow.Turn(widgets.arrow, spot.side)
    end
    local push = Tour.ARROW_SWING * addon.HelperArrow.Wave(widgets.arrow, elapsedSeconds)
    local x = spot.arrow.x + (spot.side == "right" and push or spot.side == "left" and -push or 0)
    local y = spot.arrow.y + (spot.side == "above" and push or spot.side == "below" and -push or 0)
    widgets.arrow:ClearAllPoints()
    widgets.arrow:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
    widgets.frame:ClearAllPoints()
    widgets.frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", spot.note.left, spot.note.bottom)
end

---@return boolean the account already played: a creature caught, a game played or the arena guide begun
function TourArrow.HasPlayed()
    if settings().arenaGuide ~= nil then return true end
    for name, character in pairs(addon.db.characters or {}) do
        local caught = type(character) == "table" and character.caught
        if type(caught) == "table" and (caught.firstCatchDone or next(caught.roster or {}) ~= nil) then return true end
        if addon.Games.Mine(name) then return true end
    end
    return false
end

-- Looks for the target anew and shows, changes or hides arrow and note.
function TourArrow.Look()
    if not addon.db then return end
    local ui = settings()
    if not Tour.State(ui).step then Tour.Decide(ui, TourArrow.HasPlayed()) end
    local wasTouring, old = TourArrow.IsTouring(), state.pointer
    local pointer = TourArrow.Find()
    -- a tip whose target went away after a while was seen
    if state.tipKey and not (pointer and pointer.key == state.tipKey) then
        if state.tipSeconds >= TourArrow.TIP_SEEN_SECONDS then Tour.MarkTip(ui, state.tipKey) end
        state.tipKey, state.tipSeconds = nil, 0
    end
    if pointer and pointer.kind == "tip" then state.tipKey = pointer.key end
    state.pointer = pointer
    if pointer then
        build()
        if not old or old.kind ~= pointer.kind or old.key ~= pointer.key or old.text ~= pointer.text then fill(pointer) end
        place(0)
    elseif widgets.frame then
        widgets.frame:Hide(); widgets.arrow:Hide()
    end
    if wasTouring ~= TourArrow.IsTouring() then addon.AzeCaughtPanel.UpdateGuide() end
end

local driver = CreateFrame("Frame")
TourArrow.driver = driver
driver.untilLook, driver.isRunning = TourArrow.FIRST_LOOK, false
driver:Hide()

-- One frame: the arrow bobs and follows its target; every LOOK_EVERY seconds the target is looked up again. An error
-- stops the driver until the next login instead of repeating many times a second.
---@param elapsedSeconds number
function TourArrow.Tick(elapsedSeconds)
    if driver.isRunning then
        driver:Hide()
        if widgets.frame then widgets.frame:Hide(); widgets.arrow:Hide() end
        return
    end
    driver.isRunning = true
    addon.Log.Protected("tour.look", "the tour failed", function()
        driver.untilLook = driver.untilLook - elapsedSeconds
        if state.tipKey and widgets.frame:IsShown() then state.tipSeconds = state.tipSeconds + elapsedSeconds end
        if driver.untilLook <= 0 then
            driver.untilLook = TourArrow.LOOK_EVERY
            TourArrow.Look()
            if not Tour.Current(settings()) and not Tour.HasTips(settings()) then driver:Hide() end
        end
        place(elapsedSeconds)
        driver.isRunning = false
    end)
end
driver:SetScript("OnUpdate", function(_, elapsedSeconds) TourArrow.Tick(tonumber(elapsedSeconds) or 0) end)

local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "PLAYER_LOGIN")
events:SetScript("OnEvent", function() driver:Show() end)

-- /gg tour: shows the tour from the start; /gg tour off: ends it, with its tips
addon.SlashCommands.tour = function(arguments)
    if (arguments or ""):lower():match("^%s*off%s*$") then
        Tour.End(settings()); Tour.EndTips(settings())
        TourArrow.Look()
        addon.Print(Format(Text["The tour is off. {command} shows it again."], { command = addon.SLASH_COMMANDS[1] .. " tour" }))
        return
    end
    TourArrow.Start()
    driver.isRunning = false
    driver:Show()
end
