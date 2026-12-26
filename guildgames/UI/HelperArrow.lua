local addonName, addon = ...

-- The bobbing red helper arrow with a few words next to it: the first steps tour, the way to the first arena fight and
-- the rope icon's first throw all use it.
---@class HelperArrowModule
local HelperArrow = {}
addon.HelperArrow = HelperArrow

HelperArrow.TEXTURE = "Interface\\Buttons\\UI-MicroStream-Red"   -- points down
HelperArrow.FALLBACK = { 1, 0.15, 0.1, 1 }
HelperArrow.SIZE, HelperArrow.GLOW_SIZE = 26, 42
HelperArrow.LABEL_WIDTH = 150   -- the most a label's text takes before it wraps

-- the side of the target the arrow sits on -> how far it is turned to point at it
local TURN = { above = 0, below = math.pi, left = math.pi / 2, right = -math.pi / 2 }

-- A hidden arrow; the caller places it and moves it along with HelperArrow.Wave.
---@param parent table
---@return table arrow
function HelperArrow.Create(parent)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(HelperArrow.SIZE, HelperArrow.SIZE); holder:Hide()
    holder.glow = holder:CreateTexture(nil, "OVERLAY", nil, 1)
    holder.glow:SetPoint("CENTER"); holder.glow:SetSize(HelperArrow.GLOW_SIZE, HelperArrow.GLOW_SIZE)
    addon.UIHelpers.SetTextureOr(holder.glow, HelperArrow.TEXTURE, HelperArrow.FALLBACK)
    pcall(holder.glow.SetBlendMode, holder.glow, "ADD")
    holder.glow:SetVertexColor(1, 0.2, 0.1, 0.6)
    holder.arrow = holder:CreateTexture(nil, "OVERLAY", nil, 2)
    holder.arrow:SetAllPoints()
    addon.UIHelpers.SetTextureOr(holder.arrow, HelperArrow.TEXTURE, HelperArrow.FALLBACK)
    holder.time = 0
    return holder
end

-- Turns the arrow to point at a target it sits `side` of.
---@param holder table
---@param side "above"|"below"|"left"|"right"
function HelperArrow.Turn(holder, side)
    for _, texture in ipairs({ holder.arrow, holder.glow }) do
        if texture.SetRotation then pcall(texture.SetRotation, texture, TURN[side]) end
    end
end

-- Moves the bobbing on: the glow breathes, and the share of the swing the arrow is away from its target comes back.
---@param holder table
---@param elapsedSeconds number
---@return number wave 0..1
function HelperArrow.Wave(holder, elapsedSeconds)
    holder.time = holder.time + (tonumber(elapsedSeconds) or 0)
    local wave = 0.5 + 0.5 * math.sin(holder.time * 6)
    holder.glow:SetAlpha(0.3 + 0.6 * wave)
    return wave
end

-- A few words on a dark plate, as wide as the text (it wraps at LABEL_WIDTH). It never takes the mouse.
---@param parent table
---@return table label with label:SetLabel(text)
function HelperArrow.CreateLabel(parent)
    local label = CreateFrame("Frame", nil, parent)
    local plate = label:CreateTexture(nil, "BACKGROUND")
    plate:SetAllPoints(); plate:SetColorTexture(0.05, 0.05, 0.07, 0.92)
    label.text = label:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label.text:SetPoint("CENTER"); label.text:SetJustifyH("CENTER")
    label:SetSize(HelperArrow.LABEL_WIDTH + 12, 20)
    function label:SetLabel(text)
        if self.shownText == text then return end
        self.shownText = text
        self.text:SetWidth(0); self.text:SetText(text)
        local width = self.text:GetStringWidth()
        width = math.min(HelperArrow.LABEL_WIDTH, math.ceil(type(width) == "number" and width > 0 and width or HelperArrow.LABEL_WIDTH) + 2)
        self.text:SetWidth(width)
        local height = self.text:GetStringHeight()
        self:SetSize(width + 12, math.ceil(type(height) == "number" and height > 0 and height or 12) + 8)
    end
    return label
end
