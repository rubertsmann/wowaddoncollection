local addonName, addon = ...

-- The minimal window: only the companions, no text. A circle is one companion: the round pet in the middle, four
-- round care gauges around its lower half (a ring that fills clockwise with the need), the hearts top right and the
-- training button at the bottom (a click opens the four stat icons; a click anywhere else closes them). The first
-- circle also has the switch to the full window top left. Layout "carousel": one circle for the shown companion, with
-- previous / next in the bottom corners when more than one is active (a red badge when another one needs care).
-- Layout "circles": one circle per active companion, each moved on its own. Values, prices and refusals are in the
-- tooltips. It stands in for the whole window (UI.SetMode); options (start mode, opacity, size, lock, hide in combat,
-- layout) live in db.ui.petView and are read through Model.PetViewSettings.
---@class PetViewModule
local PetView = {}
addon.PetView = PetView

local AzeCaught = addon.AzeCaught
local Model = addon.Model
local Text, Format = addon.Text, addon.Locale.Format

local PET_SIZE, GAUGE_SIZE, CORNER_SIZE = 96, 30, 22
-- white anti-aliased shapes shipped with the addon (tinted with SetVertexColor), so circles stay smooth at any size
local TEXTURES = "Interface\\AddOns\\" .. addonName .. "\\UI\\Textures\\"
local DISC_TEXTURE, RING_TEXTURE, THIN_RING_TEXTURE = TEXTURES .. "Disc", TEXTURES .. "Ring", TEXTURES .. "RingThin"
-- 64 arcs of Ring in an 8 x 8 grid: cell n shows n/64 of the ring, clockwise from 12 o'clock (Model.RingArc)
local ARCS_TEXTURE, ARC_COLUMNS = TEXTURES .. "RingArcs", 8
local THIN_ARCS_TEXTURE = TEXTURES .. "RingArcsThin"   -- the same grid of a thin ring (the health ring)
local RING_TRACK = { 0.16, 0.16, 0.18, 0.95 }
local OUTLINE_COLOR = { 0.95, 0.78, 0.3 }
local FADE_SECONDS = 0.2
local REFRESH_SECONDS = 0.5
local PLACEHOLDER_ICON = "Interface\\Icons\\Ability_Hunter_BeastTaming"
local TRAIN_ICON = "Interface\\Icons\\Spell_Nature_Strength"
local FULL_VIEW_ICON = "Interface\\Buttons\\UI-Panel-BiggerButton-Up"
local MINIMAL_VIEW_ICON = "Interface\\Buttons\\UI-Panel-SmallerButton-Up"
PetView.FULL_VIEW_ICON, PetView.MINIMAL_VIEW_ICON = FULL_VIEW_ICON, MINIMAL_VIEW_ICON

local CIRCLE_GAP = 8   -- between a new circle and the one before it
local PREVIOUS_ICON = "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up"
local NEXT_ICON = "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up"
local BADGE_COLOR = { 1, 0.15, 0.15, 1 }

---@class PetCircle the frames of one circle; `index` 1 is the first circle (the window)
---@field index integer
---@field uid string|nil the companion it shows now
---@field lastHearts integer|nil

---@type PetCircle frames of the first circle
local widgets = { index = 1 }
PetView.widgets = widgets
---@type PetCircle[] every built circle by index (1 = widgets)
local circles = { widgets }
PetView.circles = circles
---@type { hiddenByCombat: boolean, hovered: boolean, alpha: number, coolingDown: boolean }
local state = { hiddenByCombat = false, hovered = false, alpha = 1, coolingDown = false }
PetView.state = state

---@return table the raw saved table (db.ui.petView), created on first use
local function saved()
    local ui = addon.UIHelpers.Settings()
    if type(ui.petView) ~= "table" then ui.petView = {} end
    return ui.petView
end

---@return table the options with defaults and limits
function PetView.Settings() return Model.PetViewSettings(addon.UIHelpers.Settings().petView) end

-- Changes one option and applies it at once.
---@param key "startMode"|"opacity"|"scale"|"locked"|"hideInCombat"|"mode"|"open"|"layout"|"neverClose"
---@param value any
function PetView.Set(key, value)
    saved()[key] = value
    local clean = PetView.Settings()
    saved()[key] = clean[key]
    AzeCaught.Journal("DEBUG", "petView.option", "a pet view option changed", { key = key, value = tostring(clean[key]) })
    PetView.Apply()
end

---@param region table
---@param parent table the frame that owns the mask
local function makeRound(region, parent)
    pcall(function()
        local mask = parent:CreateMaskTexture()
        mask:SetTexture(addon.Catcher.CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(region)
        region:AddMaskTexture(mask)
    end)
end

---@param parent table
---@param size number
---@param color number[]
---@param layer string
---@param subLevel? integer
---@return table texture
local function disc(parent, size, color, layer, subLevel)
    return PetView.Shape(parent, DISC_TEXTURE, size, color, layer, subLevel)
end

-- A shipped shape texture, centred on `parent` and tinted. Without the file it falls back to a masked colour square.
---@param parent table
---@param path string
---@param size number
---@param color number[]
---@param layer string
---@param subLevel? integer
---@return table texture
function PetView.Shape(parent, path, size, color, layer, subLevel)
    local texture = parent:CreateTexture(nil, layer, nil, subLevel)
    texture:SetSize(size, size); texture:SetPoint("CENTER")
    -- transparent outside the image: a turned texture must not repeat into its corners
    if texture:SetTexture(path, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") == false then
        texture:SetColorTexture(1, 1, 1, 1)
        makeRound(texture, parent)
    end
    texture:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
    return texture
end

---@class RoundPortrait
---@field frame table the portrait frame (`size` x `size`), placed by the caller
---@field disc table the dark disc behind the model
---@field ring table the thin gold ring
---@field view ModelViewObject a `portrait` view, centred a little low

---@class RoundPortraitOptions
---@field area string journal area of the view
---@field discColor? number[] default dark, 0.9
---@field ringColor? number[] default gold
---@field view? table more ModelView options (companion, turn, zoom, idle, ...)

-- A round creature portrait: a dark disc in a thin gold ring, a `portrait` model view on top (a model cannot be
-- masked, it has no background). Every round portrait of the addon is built here.
---@param parent table
---@param size number
---@param options RoundPortraitOptions
---@return RoundPortrait
function PetView.Portrait(parent, size, options)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(size, size)
    local backdrop = disc(frame, size, options.discColor or { 0.04, 0.04, 0.06, 0.9 }, "BACKGROUND")
    local ringColor = options.ringColor or { OUTLINE_COLOR[1], OUTLINE_COLOR[2], OUTLINE_COLOR[3], 0.95 }
    local ring = PetView.Shape(frame, THIN_RING_TEXTURE, size + 4, ringColor, "BORDER")
    local viewOptions = { preset = "portrait", width = size - 6, height = size - 6, area = options.area }
    for key, value in pairs(options.view or {}) do viewOptions[key] = value end
    local view = addon.ModelView.New(frame, viewOptions)
    view.frame:SetPoint("CENTER", 0, -2)
    return { frame = frame, disc = backdrop, ring = ring, view = view }
end

---@param owner table
---@param lines { [1]: string, [2]: number[]|nil }[]
local function showTooltip(owner, lines)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    for index, line in ipairs(lines) do
        local color = line[2] or { 1, 1, 1 }
        if index == 1 then GameTooltip:SetText(line[1], color[1], color[2], color[3])
        else GameTooltip:AddLine(line[1], color[1], color[2], color[3], true) end
    end
    GameTooltip:Show()
    state.tooltipOwner = owner
end

-- Hides the tooltip at once, if it is still one of this view's.
local function hideTooltip()
    local owner = state.tooltipOwner
    state.tooltipOwner = nil
    if owner and GameTooltip and GameTooltip:GetOwner() == owner then GameTooltip:Hide() end
end

------------------------------------------------------------------ gauges

-- The companion circle `circle` shows: the shown one in the carousel, the n-th active one in "circles".
---@param circle PetCircle
---@return CompanionState|nil
function PetView.CircleCompanion(circle)
    if PetView.Settings().layout == "circles" then return AzeCaught.ActiveList()[circle.index] end
    return circle.index == 1 and AzeCaught.Shown() or nil
end

---@param button table
---@param key "feed"|"water"|"pet"|"sleep"
local function gaugeTooltip(button, key)
    local companion = AzeCaught.CareTarget(button.circle.uid)
    local Panel = addon.AzeCaughtPanel
    local action = (key == "sleep" and companion and companion.asleep) and "wake" or key
    local lines = {}
    local money = Model.MoneyWords
    if action == "feed" then lines[1] = { Format(Text["Feed for {gold}"], { gold = money(AzeCaught.FOOD_PRICE) }) }
    elseif action == "water" then lines[1] = { Format(Text["Water for {gold}"], { gold = money(AzeCaught.WATER_PRICE) }) }
    elseif action == "pet" then lines[1] = { Text["Petting is free."] }
    elseif action == "wake" then lines[1] = { Text["Wake"] }
    else lines[1] = { Format(Text["Sleeps {time}; refills energy."], { time = Model.Duration(AzeCaught.SLEEP_DURATION) }) } end
    if companion then
        local need = Model.GAUGE_NEED[key]
        local value = tonumber(companion[need]) or 0
        lines[#lines + 1] = { Format(Text["{need}: {value}%"], { need = Panel.NeedLabel(need), value = math.floor(value + 0.5) }),
            Model.GaugeColor(AzeCaught.ZoneOf(companion, need)) }
        if companion.asleep and key == "sleep" then
            lines[#lines + 1] = { Format(Text["Asleep, wakes in {time}"], { time = Model.Duration(companion.asleep) }), { 0.7, 0.7, 1 } }
        end
    end
    if button.unusable then lines[#lines + 1] = { Panel.CareRefusalText(button.unusable), { 1, 0.4, 0.4 } } end
    showTooltip(button, lines)
end

---@param circle PetCircle
---@param key "feed"|"water"|"pet"|"sleep"
---@return table button
local function createGauge(circle, key)
    local button = CreateFrame("Button", nil, circle.frame)
    button.circle = circle
    button:SetSize(GAUGE_SIZE, GAUGE_SIZE)
    button.back = disc(button, GAUGE_SIZE - 2, { 0, 0, 0, 0.75 }, "BACKGROUND")
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(GAUGE_SIZE - 10, GAUGE_SIZE - 10); icon:SetPoint("CENTER")
    makeRound(icon, button)
    button.icon = icon
    local highlight = disc(button, GAUGE_SIZE - 10, { 1, 1, 1, 0.25 }, "HIGHLIGHT")
    button.highlight = highlight
    -- the ring: a dark track and, on top, the arc cell for the share (no rotation or clipping needed)
    button.track = PetView.Shape(button, RING_TEXTURE, GAUGE_SIZE, RING_TRACK, "BORDER")
    button.arc = PetView.Shape(button, ARCS_TEXTURE, GAUGE_SIZE, { 1, 1, 1, 1 }, "OVERLAY")
    button:RegisterForClicks("LeftButtonUp")
    button:SetScript("OnClick", function(self)
        addon.AzeCaughtPanel.ClickCare(key, PetView.CareTarget(circle))
        PetView.Refresh()
        if self:IsMouseOver() then gaugeTooltip(self, key) end
    end)
    button:SetScript("OnEnter", function(self) state.hovered = true; gaugeTooltip(self, key) end)
    button:SetScript("OnLeave", hideTooltip)
    return button
end

---@param button table
---@param key "feed"|"water"|"pet"|"sleep"
---@param companion CompanionState|nil
local function fillGauge(button, key, companion)
    local Panel = addon.AzeCaughtPanel
    local action = (key == "sleep" and companion and companion.asleep) and "wake" or key
    addon.UIHelpers.SetTextureOr(button.icon, Panel.CARE_ICONS[action], Panel.ACTION_COLOR[action] or { 1, 1, 1 })
    local share, color = 0, Model.GaugeColor(nil)
    if companion then
        local need = Model.GAUGE_NEED[key]
        local neverNeeded = not AzeCaught.ProfileOf(companion).intervals[need]
        share = neverNeeded and 1 or Model.GaugeShare(companion[need])
        color = neverNeeded and Model.GaugeColor(nil) or Model.GaugeColor(AzeCaught.ZoneOf(companion, need))
    end
    PetView.FillRing(button, share, color)
    local usable, reason = false, "none"
    if companion then usable, reason = AzeCaught.CareAvailability(action, addon.Utility.Me(), companion.uid) end
    button.unusable = not usable and reason or nil
    local enabled = usable and not state.coolingDown
    button:SetEnabled(enabled)
    pcall(button.icon.SetDesaturated, button.icon, not enabled)
    button.icon:SetAlpha(enabled and 1 or 0.45)
end

-- Shows `share` (0..1) of the ring in `color`, clockwise from 12 o'clock; nothing at 0.
---@param button table
---@param share number
---@param color number[]
function PetView.FillRing(button, share, color)
    local cell = Model.RingArc(share, ARC_COLUMNS * ARC_COLUMNS)
    button.arc:SetShown(cell ~= nil)
    if not cell then return end
    button.arc:SetTexCoord(Model.ArcTexCoord(cell, ARC_COLUMNS))
    button.arc:SetVertexColor(color[1], color[2], color[3], 1)
end

------------------------------------------------------------------ build

---@param circle? PetCircle default the first
---@return CareTarget
function PetView.CareTarget(circle)
    circle = circle or widgets
    return { parent = circle.frame, view = circle.modelView, uid = circle.uid }
end

---@param circle? PetCircle default the first
---@return number left, number top the circle's top-left corner in UIParent units
function PetView.TopLeft(circle)
    local frame = (circle or widgets).frame
    local scale = tonumber(frame:GetScale()) or 1
    return (tonumber(frame:GetLeft()) or 0) * scale, (tonumber(frame:GetTop()) or 0) * scale
end

-- Puts a circle's top-left corner at (left, top) in UIParent units, kept on the screen.
---@param left number|nil
---@param top number|nil
---@param circle? PetCircle default the first
function PetView.Place(left, top, circle)
    local frame = (circle or widgets).frame
    local scale = PetView.Settings().scale
    local screenWidth = tonumber(UIParent and UIParent:GetWidth()) or 1920
    local screenHeight = tonumber(UIParent and UIParent:GetHeight()) or 1080
    local width, height = (tonumber(frame:GetWidth()) or 0) * scale, (tonumber(frame:GetHeight()) or 0) * scale
    left, top = Model.KeepOnScreen(left, top, width, height, screenWidth, screenHeight)
    frame:SetScale(scale)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left / scale, top / scale)
end

-- The first circle's spot is the window's (left, top); every other circle keeps its own, by companion.
---@param circle? PetCircle default the first
local function savePosition(circle)
    circle = circle or widgets
    local left, top = PetView.TopLeft(circle)
    if circle.index == 1 then
        saved().left, saved().top = left, top
    elseif circle.uid then
        if type(saved().circles) ~= "table" then saved().circles = {} end
        saved().circles[circle.uid] = { left = left, top = top }
    end
end

local mouseOver = addon.UIHelpers.MouseOver

-- Builds circle `index` once (1 = the window: with the switch, the placeholder and the carousel controls).
---@param index integer
---@return PetCircle
local function buildCircle(index)
    local circle = circles[index] or { index = index }
    circles[index] = circle
    if circle.frame then return circle end
    local first = index == 1
    local layout = Model.PetViewLayout(PET_SIZE, GAUGE_SIZE, CORNER_SIZE)
    local frame = CreateFrame("Frame", first and (addon.FRAME_PREFIX .. "PetView") or nil, UIParent)
    frame:SetSize(layout.width, layout.height)
    frame:SetFrameStrata("MEDIUM")
    frame:SetMovable(true); frame:SetClampedToScreen(true)
    frame:EnableMouse(true); frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        if PetView.Settings().locked then return end
        self.dragging = true
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = false
        self:StopMovingOrSizing()
        savePosition(circle)
    end)
    frame:Hide()
    circle.frame = frame

    local function at(region, point)
        region:SetPoint("CENTER", frame, "TOPLEFT", point.x, point.y)
    end

    -- the pet: a dark disc in a thin gold ring, the model on top (a model cannot be masked, it has no background)
    -- the pet frame takes the clicks and the drag: no turning or zooming here
    local portrait = PetView.Portrait(frame, PET_SIZE, { area = first and "petView" or "petCircle", discColor = { 0.04, 0.04, 0.06, 0.85 },
        view = { companion = true, turn = false, zoom = false } })
    local pet = portrait.frame
    at(pet, layout.pet)
    circle.backdrop, circle.outline, circle.pet = portrait.disc, portrait.ring, pet
    circle.modelView = portrait.view
    circle.model = circle.modelView.frame
    if first then PetView.BuildFirstExtras(circle, pet, layout, at) end

    -- the health ring between the portrait and the gauges: empties as the companion loses health (hidden when full)
    local healthRing = CreateFrame("Frame", nil, frame)
    healthRing:SetSize(layout.healthRing.size, layout.healthRing.size); at(healthRing, layout.healthRing)
    healthRing.arc = PetView.Shape(healthRing, THIN_ARCS_TEXTURE, layout.healthRing.size, { 1, 1, 1, 1 }, "ARTWORK")
    healthRing:Hide()
    circle.healthRing = healthRing

    -- the four gauges around the lower half
    circle.gauges = {}
    for _, key in ipairs(Model.PET_VIEW_GAUGES) do
        local gauge = createGauge(circle, key)
        at(gauge, layout.gauges[key])
        circle.gauges[key] = gauge
    end

    -- the hearts, top right: the count is in the tooltip only
    local heart = CreateFrame("Frame", nil, frame)
    heart:SetSize(CORNER_SIZE, CORNER_SIZE); at(heart, layout.heart)
    disc(heart, CORNER_SIZE, { 0, 0, 0, 0.75 }, "BACKGROUND")
    local heartIcon = heart:CreateTexture(nil, "ARTWORK")
    heartIcon:SetSize(CORNER_SIZE - 4, CORNER_SIZE - 4); heartIcon:SetPoint("CENTER")
    addon.UIHelpers.SetTextureOr(heartIcon, addon.AzeCaughtPanel.HEART_ICON, { 0.9, 0.1, 0.2 })
    makeRound(heartIcon, heart)
    heart:EnableMouse(true)
    heart:SetScript("OnEnter", function(self)
        state.hovered = true
        local companion = AzeCaught.CareTarget(circle.uid)
        if not companion then return end
        showTooltip(self, { { Format(Text["Hearts: {n}"], { n = companion.hearts }), companion.hearts < 0 and { 0.7, 0.2, 0.2 } or { 1, 0.3, 0.4 } },
            { addon.Utility.Escape(addon.Utility.ShortText(AzeCaught.ShownName(companion), 28)), { 1, 0.82, 0.2 } },
            { Text["Click: heart history"], { 0.6, 0.6, 0.6 } } })
    end)
    heart:SetScript("OnLeave", hideTooltip)
    heart:SetScript("OnMouseUp", function()
        local companion = AzeCaught.CareTarget(circle.uid)
        if companion then addon.HeartHistory.Toggle(companion.uid) end
    end)
    circle.heart, circle.heartIcon = heart, heartIcon

    PetView.BuildTraining(circle, layout.train, at)

    -- live: needs decay, sleep ends; the opacity follows the mouse
    local sinceRefresh = 0
    frame:SetScript("OnUpdate", function(self, elapsedSeconds)
        -- a button disabled under the mouse (care cooldown) gets no OnLeave: the tooltip would linger and fade slowly
        local owner = state.tooltipOwner
        if owner and (GameTooltip:GetOwner() ~= owner) then state.tooltipOwner = nil
        elseif owner and (not owner:IsVisible() or not mouseOver(owner)) then hideTooltip() end
        local hovered = mouseOver(self) or self.dragging or (circle.trainMenu and circle.trainMenu:IsShown() and mouseOver(circle.trainMenu))
        local settings = PetView.Settings()
        local target = hovered and 1 or settings.opacity
        local alpha = first and state.alpha or (circle.alpha or settings.opacity)
        alpha = alpha + (target - alpha) * math.min(1, elapsedSeconds * 8)
        if first then state.alpha = alpha else circle.alpha = alpha end
        if not (first and addon.Animate.IsTweening("petView")) then self:SetAlpha(alpha) end
        if first then PetView.PulseBadges(circle) end
        sinceRefresh = sinceRefresh + elapsedSeconds
        if sinceRefresh < REFRESH_SECONDS then return end
        sinceRefresh = 0
        if first then addon.Log.Protected("petView.refresh", "refreshing the pet view failed", PetView.Refresh)
        else addon.Log.Protected("petView.refresh", "refreshing a pet circle failed", PetView.RefreshCircle, circle) end
        addon.Log.Protected("petView.emote", "an idle emote failed", circle.modelView.Tick)
    end)
    frame:SetScript("OnHide", function() hideTooltip(); PetView.CloseTraining(circle) end)
    frame:SetScript("OnShow", function()
        if first then PetView.Refresh() else PetView.RefreshCircle(circle) end
        circle.modelView.Reload("petViewShown")   -- the model resets on show
    end)
    if first then
        addon.Events.On("CAUGHT_CHANGED", function() if frame:IsShown() then PetView.Refresh() end end)
        addon.Events.On("CARE_COOLDOWN", function() if frame:IsShown() then PetView.Refresh() end end)
    end
    AzeCaught.Journal("DEBUG", "petView.build", "a pet circle was built", { index = index, width = layout.width, height = layout.height })
    return circle
end

local function build() return buildCircle(1).frame end
PetView.Build = build

-- The first circle's own parts: the placeholder (no companion), the switch to the full window and the carousel's
-- previous / next with their badges.
---@param circle PetCircle
---@param pet table
---@param layout table
---@param at fun(region: table, point: table)
function PetView.BuildFirstExtras(circle, pet, layout, at)
    local frame = circle.frame
    -- no companion: a dimmed placeholder; a click opens the full window at AZEcaught
    local placeholder = CreateFrame("Button", nil, pet)
    placeholder:SetSize(PET_SIZE - 30, PET_SIZE - 30); placeholder:SetPoint("CENTER")
    local placeholderIcon = placeholder:CreateTexture(nil, "ARTWORK"); placeholderIcon:SetAllPoints()
    addon.UIHelpers.SetTextureOr(placeholderIcon, PLACEHOLDER_ICON, { 0.5, 0.5, 0.5 })
    makeRound(placeholderIcon, placeholder)
    pcall(placeholderIcon.SetDesaturated, placeholderIcon, true)
    placeholderIcon:SetAlpha(0.5)
    placeholder:SetScript("OnClick", function() PetView.OpenFullAtCaught() end)
    placeholder:SetScript("OnEnter", function(self)
        state.hovered = true
        showTooltip(self, { { Text["No companion yet."] }, { Text["Click: open AZEcaught."], { 0.7, 0.7, 0.7 } } })
    end)
    placeholder:SetScript("OnLeave", hideTooltip)
    circle.placeholder = placeholder

    -- the switch to the full window, top left (the full window has its switch at the same spot)
    local switch = CreateFrame("Button", nil, frame)
    switch:SetSize(CORNER_SIZE, CORNER_SIZE); at(switch, layout.switch)
    disc(switch, CORNER_SIZE, { 0, 0, 0, 0.75 }, "BACKGROUND")
    local switchIcon = switch:CreateTexture(nil, "ARTWORK")
    switchIcon:SetSize(CORNER_SIZE - 2, CORNER_SIZE - 2); switchIcon:SetPoint("CENTER")
    addon.UIHelpers.SetTextureOr(switchIcon, FULL_VIEW_ICON, { OUTLINE_COLOR[1], OUTLINE_COLOR[2], OUTLINE_COLOR[3] })
    disc(switch, CORNER_SIZE - 4, { 1, 1, 1, 0.2 }, "HIGHLIGHT")
    switch:RegisterForClicks("LeftButtonUp")
    switch:SetScript("OnClick", function() addon.UI.SetMode("full") end)
    switch:SetScript("OnEnter", function(self) state.hovered = true; showTooltip(self, { { Text["Full view"] } }) end)
    switch:SetScript("OnLeave", hideTooltip)
    circle.switch = switch

    -- the carousel: previous / next in the bottom corners, a red badge when another active companion needs care
    circle.badges = {}
    for _, key in ipairs({ "previous", "next" }) do
        local button = CreateFrame("Button", nil, frame)
        button:SetSize(CORNER_SIZE, CORNER_SIZE); at(button, layout[key])
        disc(button, CORNER_SIZE, { 0, 0, 0, 0.75 }, "BACKGROUND")
        local icon = button:CreateTexture(nil, "ARTWORK")
        icon:SetSize(CORNER_SIZE - 2, CORNER_SIZE - 2); icon:SetPoint("CENTER")
        addon.UIHelpers.SetTextureOr(icon, key == "previous" and PREVIOUS_ICON or NEXT_ICON, { OUTLINE_COLOR[1], OUTLINE_COLOR[2], OUTLINE_COLOR[3] })
        disc(button, CORNER_SIZE - 4, { 1, 1, 1, 0.2 }, "HIGHLIGHT")
        local badge = disc(button, 9, BADGE_COLOR, "OVERLAY")
        badge:ClearAllPoints(); badge:SetPoint("CENTER", button, "TOPRIGHT", -3, -3); badge:Hide()
        circle.badges[key] = badge
        button:RegisterForClicks("LeftButtonUp")
        button:SetScript("OnClick", function(self)
            PetView.Cycle(key == "previous" and -1 or 1)
            if self:IsMouseOver() then PetView.CarouselTooltip(self, key) end
        end)
        button:SetScript("OnEnter", function(self) state.hovered = true; PetView.CarouselTooltip(self, key) end)
        button:SetScript("OnLeave", hideTooltip)
        button:Hide()
        circle[key] = button
    end
end

-- Shows the previous (-1) or next (+1) active companion in both carousels, with a ring on the pet.
---@param step integer
function PetView.Cycle(step)
    if not AzeCaught.CycleShown(step) then return end
    AzeCaught.Journal("DEBUG", "petView.carousel", "the shown companion changed", { uid = AzeCaught.State().shownID })
    addon.Animate.Ring("petCarousel", widgets.frame, widgets.model, 30, PET_SIZE + 20, { OUTLINE_COLOR[1], OUTLINE_COLOR[2], OUTLINE_COLOR[3] })
    addon.Api.PlaySound(addon.Api.SoundKitFor({ "IG_ABILITY_PAGE_TURN", "IG_MAINMENU_OPTION_CHECKBOX_ON" }))
    addon.Events.Fire("CAUGHT_CHANGED")
end

-- The tooltip of previous / next: which companion comes, and every other active companion that needs care now.
---@param button table
---@param key "previous"|"next"
function PetView.CarouselTooltip(button, key)
    local carousel = Model.CarouselState(AzeCaught.ActiveList(), AzeCaught.State().shownID)
    if carousel.count < 2 then hideTooltip() return end
    local target = carousel.pages[(carousel.index - 1 + (key == "previous" and -1 or 1)) % carousel.count + 1]
    local title = key == "previous" and Text["Previous companion"] or Text["Next companion"]
    local lines = { { title, { 1, 0.82, 0 } },
        { target.name },
        { Format(Text["{n} of {max} active"], { n = carousel.index, max = carousel.count }), { 0.7, 0.7, 0.7 } } }
    for _, page in ipairs(carousel.alerts) do
        lines[#lines + 1] = { PetView.AlertText(page), { 1, 0.35, 0.35 } }
    end
    showTooltip(button, lines)
end

-- "{name} needs care: {need}" for a carousel page with an alert.
---@param page CarouselPage
---@return string
function PetView.AlertText(page)
    return Format(Text["{name} needs care: {need}"], { name = page.name, need = addon.AzeCaughtPanel.NeedLabel(page.alert) })
end

-- The badges pulse while shown.
---@param circle PetCircle
function PetView.PulseBadges(circle)
    if not circle.badges then return end
    local alpha = 0.55 + 0.45 * math.sin((addon.Api.Clock() or 0) * 5)
    for _, badge in pairs(circle.badges) do if badge:IsShown() then badge:SetAlpha(alpha) end end
end

------------------------------------------------------------------ training menu

-- The training button (a small round icon under the pet) and its menu: the four stat icons in a row below it. A click
-- on an icon trains that stat; the running training shows its time on its icon, the others are greyed out. A click
-- anywhere else closes the menu (GLOBAL_MOUSE_DOWN; without it a screen-wide catcher takes that click).
---@param circle PetCircle
---@param point { x: number, y: number }
---@param at fun(region: table, point: table)
function PetView.BuildTraining(circle, point, at)
    local frame = circle.frame
    local button = CreateFrame("Button", nil, frame)
    button:SetSize(CORNER_SIZE, CORNER_SIZE); at(button, point)
    disc(button, CORNER_SIZE, { 0, 0, 0, 0.75 }, "BACKGROUND")
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(CORNER_SIZE - 4, CORNER_SIZE - 4); icon:SetPoint("CENTER")
    addon.UIHelpers.SetTextureOr(icon, TRAIN_ICON, { 1, 0.75, 0.2 })
    makeRound(icon, button)
    button.icon = icon
    -- a training runs: a thin gold ring around the button
    button.ring = PetView.Shape(button, THIN_RING_TEXTURE, CORNER_SIZE + 4, { 1, 0.82, 0, 0.95 }, "BORDER")
    button.ring:Hide()
    disc(button, CORNER_SIZE - 4, { 1, 1, 1, 0.2 }, "HIGHLIGHT")
    button:RegisterForClicks("LeftButtonUp")
    button:SetScript("OnClick", function() PetView.ToggleTraining(circle) end)
    button:SetScript("OnEnter", function(self)
        state.hovered = true
        local lines = { { Text["Training"], { 1, 0.82, 0 } } }
        local current = addon.ArenaView.FighterState(circle.uid)
        if current and current.training and current.left then
            lines[2] = { Format(Text["Training {stat}: {time} left (play time)"], { stat = addon.ArenaView.STAT_TEXT[current.training.stat],
                time = ("%d:%02d"):format(math.floor(current.left / 60), math.floor(current.left) % 60) }) }
        else
            lines[2] = { Text["Not training."], { 0.7, 0.7, 0.7 } }
        end
        showTooltip(self, lines)
    end)
    button:SetScript("OnLeave", hideTooltip)
    circle.trainButton = button

    local STAT_SIZE, GAP = 28, 6
    local count = #addon.Arena.STATS
    local menu = CreateFrame("Frame", nil, frame)
    menu:SetSize(count * STAT_SIZE + (count + 1) * GAP, STAT_SIZE + 2 * GAP)
    menu:SetFrameLevel(frame:GetFrameLevel() + 20)
    menu:EnableMouse(true)
    local plate = menu:CreateTexture(nil, "BACKGROUND"); plate:SetAllPoints(); plate:SetColorTexture(0.04, 0.04, 0.06, 0.9)
    menu:Hide()
    circle.trainMenu = menu
    circle.trainIcons = {}
    for index, stat in ipairs(addon.Arena.STATS) do
        local statIcon = addon.ArenaView.CreateStatIcon(menu, stat, STAT_SIZE, false)
        statIcon:SetPoint("TOPLEFT", GAP + (index - 1) * (STAT_SIZE + GAP), -GAP)
        statIcon:HookScript("OnClick", function() PetView.RefreshTraining(circle) end)
        circle.trainIcons[stat] = statIcon
    end
    local listens, catcher = addon.UIHelpers.CloseOnClickAway(menu, { button }, function() PetView.CloseTraining(circle) end,
        frame:GetFrameLevel() - 1)
    circle.trainCatcher = catcher
    AzeCaught.Journal("DEBUG", "petView.train", "the training menu was built", { globalMouse = listens and true or false })
end

-- Opens a circle's training menu below its training button (above it when there is no room below), or closes it.
---@param circle? PetCircle default the first
function PetView.ToggleTraining(circle)
    circle = circle or widgets
    local companion = PetView.CircleCompanion(circle)
    circle.uid = companion and companion.uid or nil
    local menu = circle.trainMenu
    if not menu then return end
    if menu:IsShown() then PetView.CloseTraining(circle) return end
    if not addon.ArenaView.FighterState(circle.uid) then return end
    hideTooltip()
    menu:ClearAllPoints()
    local bottom = tonumber(circle.trainButton:GetBottom()) or 1000
    if bottom - menu:GetHeight() - 6 < 0 then menu:SetPoint("BOTTOM", circle.trainButton, "TOP", 0, 4)
    else menu:SetPoint("TOP", circle.trainButton, "BOTTOM", 0, -4) end
    menu:Show()
    if circle.trainCatcher then circle.trainCatcher:Show() end
    PetView.RefreshTraining(circle)
end

-- Closes a circle's training menu (nil: every circle's).
---@param circle? PetCircle
function PetView.CloseTraining(circle)
    for _, each in ipairs(circle and { circle } or circles) do
        if each.trainMenu then each.trainMenu:Hide() end
        if each.trainCatcher then each.trainCatcher:Hide() end
    end
end

-- A circle's training button (shown with a companion, a gold ring while a stat trains) and its open menu's icons.
---@param circle? PetCircle default the first
function PetView.RefreshTraining(circle)
    circle = circle or widgets
    if not circle.trainButton then return end
    for _, statIcon in pairs(circle.trainIcons) do statIcon.uid = circle.uid end
    local current = circle.uid and addon.ArenaView.FighterState(circle.uid) or nil
    circle.trainButton:SetShown(current ~= nil)
    circle.trainButton.ring:SetShown(current ~= nil and current.training ~= nil and current.left ~= nil)
    if not current then PetView.CloseTraining(circle) return end
    if circle.trainMenu:IsShown() then
        for _, statIcon in pairs(circle.trainIcons) do addon.ArenaView.FillStatIcon(statIcon, current) end
    end
end

------------------------------------------------------------------ refresh, show, hide

-- One circle shows its companion (PetView.CircleCompanion): model, gauges, health ring, hearts, training.
---@param circle PetCircle
function PetView.RefreshCircle(circle)
    if not circle.frame then return end
    local companion = PetView.CircleCompanion(circle)
    if not companion or companion.uid ~= circle.uid then circle.lastHearts = nil end
    circle.uid = companion and companion.uid or nil
    state.coolingDown = addon.AzeCaughtPanel.CareCooldownLeft() > 0
    if circle.placeholder then circle.placeholder:SetShown(companion == nil) end
    circle.model:SetShown(companion ~= nil)
    circle.heart:SetShown(companion ~= nil)
    circle.modelView.Show(companion)
    for key, gauge in pairs(circle.gauges) do fillGauge(gauge, key, companion) end
    local health = companion and Model.HealthView(companion)
    circle.healthRing:SetShown(health ~= nil and health.shown)
    if health and health.shown then   -- fainted: the whole ring in grey
        PetView.FillRing(circle.healthRing, health.state == "fainted" and 1 or math.max(health.share, 0.016), health.color)
    end
    PetView.RefreshTraining(circle)
    if companion then
        local hearts = tonumber(companion.hearts) or 0
        local negative = hearts < 0
        pcall(circle.heartIcon.SetDesaturated, circle.heartIcon, negative)
        if negative then circle.heartIcon:SetVertexColor(0.55, 0.12, 0.12) else circle.heartIcon:SetVertexColor(1, 1, 1) end
        if circle.lastHearts and hearts > circle.lastHearts then addon.Animate.Pulse(circle.heartIcon, 1.6, 0.4) end
        circle.lastHearts = hearts
    end
end

-- The first circle, the carousel controls and (layout "circles") one more circle per further active companion.
function PetView.Refresh()
    if not widgets.frame then return end
    PetView.RefreshCircle(widgets)
    local carousel = Model.CarouselState(AzeCaught.ActiveList(), AzeCaught.State().shownID)
    local showArrows = PetView.Settings().layout == "carousel" and carousel.count > 1
    for _, key in ipairs({ "previous", "next" }) do
        widgets[key]:SetShown(showArrows)
        widgets.badges[key]:SetShown(showArrows and #carousel.alerts > 0)
    end
    PetView.SyncCircles()
end

-- Layout "circles": circle n shows the n-th active companion; a circle without one hides. The carousel hides them all.
function PetView.SyncCircles()
    local list = PetView.Settings().layout == "circles" and AzeCaught.ActiveList() or {}
    local windowShown = widgets.frame and widgets.frame:IsShown() and not state.closing
    for index = 2, math.max(#list, #circles) do
        local companion = list[index]
        local circle = circles[index]
        if companion and windowShown then
            local fresh = not (circle and circle.frame)
            circle = buildCircle(index)
            if fresh or circle.uid ~= companion.uid or not circle.frame:IsShown() then
                circle.uid = companion.uid
                PetView.PlaceCircle(circle)
                circle.alpha = state.alpha
                circle.frame:SetAlpha(state.alpha)
                circle.frame:Show()
            end
            PetView.RefreshCircle(circle)
        elseif circle and circle.frame and circle.frame:IsShown() then
            if circle.frame.dragging then circle.frame.dragging = false; circle.frame:StopMovingOrSizing(); savePosition(circle) end
            hideTooltip()
            PetView.CloseTraining(circle)
            circle.frame:Hide()
            circle.uid = nil
        end
    end
end

-- Puts circle n (n > 1) where its companion was last, or right of the circle before it.
---@param circle PetCircle
function PetView.PlaceCircle(circle)
    local position = PetView.Settings().circles[circle.uid]
    if position then PetView.Place(position.left, position.top, circle) return end
    local previous = circles[circle.index - 1] or widgets
    local scale = PetView.Settings().scale
    local left, top = PetView.TopLeft(previous)
    local width, height = (tonumber(previous.frame:GetWidth()) or 0) * scale, (tonumber(previous.frame:GetHeight()) or 0) * scale
    local screenWidth = tonumber(UIParent and UIParent:GetWidth()) or 1920
    local screenHeight = tonumber(UIParent and UIParent:GetHeight()) or 1080
    left, top = Model.NextCirclePosition({ left = left, top = top, width = width, height = height }, CIRCLE_GAP, screenWidth, screenHeight)
    PetView.Place(left, top, circle)
    savePosition(circle)
end

-- Opacity, size and position from the options (called after every option change).
function PetView.Apply()
    if not widgets.frame then return end
    local settings = PetView.Settings()
    local left, top = settings.left, settings.top
    if widgets.frame:IsShown() and tonumber(widgets.frame:GetLeft()) then left, top = PetView.TopLeft() end
    PetView.Place(left, top)
    savePosition()
    state.alpha = settings.opacity
    widgets.frame:SetAlpha(settings.opacity)
    for index = 2, #circles do
        local circle = circles[index]
        if circle.frame and circle.frame:IsShown() then
            local circleLeft, circleTop = PetView.TopLeft(circle)
            PetView.Place(circleLeft, circleTop, circle)
            savePosition(circle)
            circle.alpha = settings.opacity
            circle.frame:SetAlpha(settings.opacity)
        end
    end
    if widgets.frame:IsShown() then PetView.Refresh() end
end

---@return boolean
function PetView.IsShown() return (widgets.frame and widgets.frame:IsShown() and not state.closing) and true or false end

-- Shows the view with its top-left corner at (left, top), or where it was last.
---@param left? number
---@param top? number
function PetView.Show(left, top)
    local frame = build()
    local settings = PetView.Settings()
    PetView.Place(left or settings.left, top or settings.top)
    savePosition()
    saved().open = true
    state.closing = false
    if InCombatLockdown and InCombatLockdown() and settings.hideInCombat then
        state.hiddenByCombat = true
        return
    end
    state.alpha = settings.opacity
    frame:SetAlpha(0)
    frame:Show()
    addon.Animate.Tween("petView", FADE_SECONDS, function(elapsed) frame:SetAlpha(state.alpha * elapsed / FADE_SECONDS) end,
        function() frame:SetAlpha(state.alpha) end)
    PetView.SyncCircles()
end

-- Hides the view. `keepOpen` (combat) remembers it as open, so it comes back.
---@param animate boolean
---@param keepOpen? boolean
function PetView.Hide(animate, keepOpen)
    local frame = widgets.frame
    if not keepOpen then saved().open = false; state.hiddenByCombat = false end
    if not frame or not frame:IsShown() then return end
    if frame.dragging then frame.dragging = false; frame:StopMovingOrSizing(); savePosition() end
    hideTooltip()
    for index = 2, #circles do
        local circle = circles[index]
        if circle.frame and circle.frame:IsShown() then
            if circle.frame.dragging then circle.frame.dragging = false; circle.frame:StopMovingOrSizing(); savePosition(circle) end
            circle.frame:Hide()
        end
    end
    if not animate then addon.Animate.FinishTween("petView"); frame:Hide(); return end
    state.closing = true
    local fromAlpha = frame:GetAlpha() or 1
    addon.Animate.Tween("petView", FADE_SECONDS, function(elapsed) frame:SetAlpha(fromAlpha * (1 - elapsed / FADE_SECONDS)) end,
        function() state.closing = false; frame:Hide() end)
end

-- The full window at AZEcaught (the placeholder's click).
function PetView.OpenFullAtCaught()
    addon.UI.SetMode("full")
    if addon.GamesTab.SelectGame then addon.GamesTab.SelectGame("caught") end
end

------------------------------------------------------------------ combat and login

local eventFrame = CreateFrame("Frame")
for _, gameEvent in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_LOGIN" }) do
    pcall(eventFrame.RegisterEvent, eventFrame, gameEvent)
end
eventFrame:SetScript("OnEvent", function(_, gameEvent)
    addon.Log.Protected("petView.event", "a pet view event failed (" .. tostring(gameEvent) .. ")", function()
        if not addon.db then return end
        local settings = PetView.Settings()
        if gameEvent == "PLAYER_LOGIN" then
            -- open at logout or reload: open again
            if settings.open and settings.mode == "minimal" then PetView.Show() end
        elseif gameEvent == "PLAYER_REGEN_DISABLED" then
            if settings.hideInCombat and PetView.IsShown() then
                state.hiddenByCombat = true
                PetView.Hide(true, true)
            end
        elseif gameEvent == "PLAYER_REGEN_ENABLED" then
            if state.hiddenByCombat then
                state.hiddenByCombat = false
                if settings.open and settings.mode == "minimal" then PetView.Show() end
            end
        end
    end)
end)
