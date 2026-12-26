-- The next-spell window: a big icon for the spell to press now and small icons for the ones after it (as many as
-- configured); neighbouring icons on the same priority level share a border.
local _, addon = ...

local Display = {}
addon.Display = Display

local BIG_SIZE, SMALL_SIZE, GAP = 56, 34, 10
local SLIDE_PIXELS, SLIDE_SECONDS = 26, 0.18
local BORDER_INSET = 3
local BORDER_COLOR = { 1, 0.82, 0, 0.9 }

local frame, icons
local borders, badges = {}, {}
local BADGE_SIZE = 16
local lastSpells = {}

-- The window's size for the configured number of small icons.
local function resize()
    local count = addon.Store.NextCount()
    local width = BIG_SIZE + count * (SMALL_SIZE + GAP)
    frame:SetSize(width, BIG_SIZE + 14)
    icons[1].name:SetWidth(math.max(width, 120))
end

local function border(index)
    if borders[index] then return borders[index] end
    local box = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    box:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10 })
    box:SetBackdropBorderColor(unpack(BORDER_COLOR))
    box:SetFrameLevel(frame:GetFrameLevel() + 5)
    borders[index] = box
    return box
end

-- A small round "or" mark that sits in the gap between two icons of the same level.
local function badge(index)
    if badges[index] then return badges[index] end
    local mark = CreateFrame("Frame", nil, frame)
    mark:SetSize(BADGE_SIZE, BADGE_SIZE)
    mark:SetFrameLevel(frame:GetFrameLevel() + 8)
    local back = mark:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(unpack(BORDER_COLOR))
    local disc = mark:CreateTexture(nil, "ARTWORK")
    disc:SetPoint("CENTER")
    disc:SetSize(BADGE_SIZE - 4, BADGE_SIZE - 4)
    disc:SetColorTexture(0.12, 0.08, 0, 0.95)
    local text = mark:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetPoint("CENTER", 0, 0)
    text:SetText("or")
    text:SetTextColor(unpack(BORDER_COLOR))
    badges[index] = mark
    return mark
end

-- Draws one border around each run of icons whose rules share a priority level, with an "or" mark between them.
---@param queue table[]
---@param shown integer icons shown
local function drawBorders(queue, shown)
    local runs = addon.Rules.SameLevelRuns(queue, shown)
    for index, run in ipairs(runs) do
        local box = border(index)
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", icons[run.first], "TOPLEFT", -BORDER_INSET, BORDER_INSET)
        box:SetPoint("BOTTOMRIGHT", icons[run.last], "BOTTOMRIGHT", BORDER_INSET, -BORDER_INSET)
        box:Show()
    end
    for index = #runs + 1, #borders do borders[index]:Hide() end
    local used = 0
    for _, run in ipairs(runs) do
        for left = run.first, run.last - 1 do
            used = used + 1
            local mark = badge(used)
            mark:ClearAllPoints()
            mark:SetPoint("CENTER", icons[left + 1], "LEFT", -GAP / 2, 0)
            mark:Show()
        end
    end
    for index = used + 1, #badges do badges[index]:Hide() end
end

local function savePosition()
    local point, _, _, x, y = frame:GetPoint(1)
    local saved = addon.Store.Saved().display
    saved.point, saved.x, saved.y = point, x, y
end

-- Slides an icon in from the right and fades it up.
---@param icon table
local function addSlide(icon)
    local group = icon:CreateAnimationGroup()
    local jump = group:CreateAnimation("Translation")
    jump:SetOffset(SLIDE_PIXELS, 0)
    jump:SetDuration(0)
    jump:SetOrder(1)
    local slide = group:CreateAnimation("Translation")
    slide:SetOffset(-SLIDE_PIXELS, 0)
    slide:SetDuration(SLIDE_SECONDS)
    slide:SetSmoothing("OUT")
    slide:SetOrder(2)
    local fade = group:CreateAnimation("Alpha")
    fade:SetFromAlpha(0.2)
    fade:SetToAlpha(1)
    fade:SetDuration(SLIDE_SECONDS)
    fade:SetOrder(2)
    icon.slide = group
end

local function createIcon(size, previous)
    local icon = addon.Widgets.Icon(frame, size)
    icon:EnableMouse(false)
    if previous then icon:SetPoint("BOTTOMLEFT", previous, "BOTTOMRIGHT", GAP, 0) else icon:SetPoint("LEFT") end
    addSlide(icon)
    return icon
end

function Display.Init()
    local saved = addon.Store.Saved().display
    frame = CreateFrame("Frame", addon.Widgets.GlobalName("Display"), UIParent)
    frame:SetPoint(saved.point or "CENTER", UIParent, saved.point or "CENTER", saved.x or 0, saved.y or -180)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) if not addon.Store.Saved().display.locked then self:StartMoving() end end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePosition() end)
    frame.unlockedBackground = frame:CreateTexture(nil, "BACKGROUND")
    frame.unlockedBackground:SetAllPoints()
    frame.unlockedBackground:SetColorTexture(0.2, 0.6, 1, 0.25)

    icons = { createIcon(BIG_SIZE) }
    for index = 2, addon.Store.MAX_NEXT_COUNT + 1 do icons[index] = createIcon(SMALL_SIZE, icons[index - 1]) end
    icons[1].name = icons[1]:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    icons[1].name:SetPoint("TOPLEFT", icons[1], "BOTTOMLEFT", 0, -1)
    icons[1].name:SetJustifyH("LEFT")
    resize()

    Display.SetLocked(saved.locked)
    if saved.shown == false then frame:Hide() end
end

---@return boolean
function Display.IsShown() return frame ~= nil and frame:IsShown() end

---@param shown boolean
function Display.SetShown(shown)
    if not frame then return end
    addon.Store.Saved().display.shown = shown
    frame:SetShown(shown)
end

---@param locked boolean|nil
function Display.SetLocked(locked)
    addon.Store.Saved().display.locked = locked and true or false
    if not frame then return end
    frame:EnableMouse(not locked)
    frame.unlockedBackground:SetShown(not locked)
end

-- Shows `count` small icons after the big one (0 to Store.MAX_NEXT_COUNT).
---@param count number
---@return integer count stored
function Display.SetNextCount(count)
    local stored = addon.Store.SetNextCount(count)
    if frame then
        resize()
        for index = stored + 2, #icons do icons[index]:Hide() end
        drawBorders({}, 0)
    end
    return stored
end

---@return boolean
function Display.IsLocked() return addon.Store.Saved().display.locked == true end

---@param evaluation table Rules.Evaluate result
---@param facts table
function Display.Update(evaluation, facts)
    if not frame or not frame:IsShown() then return end
    local queue = evaluation.queue
    local changed = (queue[1] and queue[1].spell) ~= lastSpells[1]
    local shown = addon.Store.NextCount() + 1
    for index, icon in ipairs(icons) do
        local entry = index <= shown and queue[index] or nil
        if entry then
            icon.texture:SetTexture(addon.Api.SpellTexture(entry.spell))
            icon.texture:SetDesaturated(false)
            icon:SetAlpha(1)
            icon.key:SetText(addon.State.KeyText(entry.spell))
            icon:Show()
            if changed or entry.spell ~= lastSpells[index] then icon.slide:Stop(); icon.slide:Play() end
        elseif index == 1 then
            icon.texture:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
            icon.texture:SetDesaturated(true)
            icon:SetAlpha(0.5)
            icon.key:SetText("")
            icon:Show()
        else
            icon:Hide()
        end
        lastSpells[index] = entry and entry.spell
    end
    drawBorders(queue, shown)
    local top = queue[1]
    icons[1].name:SetText(top and (facts.names[top.spell] or "") or "no rule passes")
end
