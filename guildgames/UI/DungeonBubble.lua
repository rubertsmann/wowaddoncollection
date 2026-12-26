local addonName, addon = ...

-- The dungeon bubble: inside a dungeon with shipped bosses a round, softly glowing button in the lower middle of the
-- screen. It can be dragged (the spot is saved for the account, kept on the screen) and hides in combat. A click
-- shows the dungeon's bosses: the boss ring when the addon has one, else one chat line. It follows the zone events
-- (and a reload inside), it never polls.
---@class DungeonBubbleModule
local DungeonBubble = {}
addon.DungeonBubble = DungeonBubble
local Model, Text = addon.Model, addon.Text

DungeonBubble.ICON = "Interface\\Icons\\INV_Misc_Head_Dragon_01"
local TEXTURES = "Interface\\AddOns\\" .. addonName .. "\\UI\\Textures\\"
local GOLD = { 1, 0.82, 0.2 }
local RECHECK_SECONDS = 1   -- after a loading screen the instance facts can lag: one more look

---@type { frame?: table, glows?: table[], key?: string, dismissed?: string }
local widgets = {}
DungeonBubble.widgets = widgets

local function saved()
    local ui = addon.UIHelpers.Settings()
    return Model.DungeonBubbleSettings(ui.dungeonBubble)
end

local function screenSize()
    return tonumber(UIParent and UIParent:GetWidth()) or 1920, tonumber(UIParent and UIParent:GetHeight()) or 1080
end

-- Puts the bubble at its saved spot (or the lower middle), kept on the screen.
local function place()
    local frame, size = widgets.frame, Model.DUNGEON_BUBBLE_SIZE
    local width, height = screenSize()
    local left, top = Model.DungeonBubbleSpot(saved(), size, width, height)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end

local function savePosition()
    local frame = widgets.frame
    local left, top = tonumber(frame:GetLeft()), tonumber(frame:GetTop())
    if not (left and top) then return end
    local ui = addon.db and addon.db.ui
    if type(ui) ~= "table" then return end
    local width, height = screenSize()
    left, top = Model.KeepOnScreen(left, top, Model.DUNGEON_BUBBLE_SIZE, Model.DUNGEON_BUBBLE_SIZE, width, height)
    ui.dungeonBubble = { left = left, top = top }
    place()
end

local function showTooltip(frame)
    if not (GameTooltip and widgets.key) then return end
    local title, lines = Model.DungeonBubbleLines(widgets.key, addon.CreatureLibrary.clientLocale)
    GameTooltip:SetOwner(frame, "ANCHOR_TOP")
    GameTooltip:SetText(title, GOLD[1], GOLD[2], GOLD[3])
    for _, line in ipairs(lines) do
        local color = line.color or { 1, 1, 1 }
        GameTooltip:AddLine(line.text, color[1], color[2], color[3], true)
    end
    GameTooltip:Show()
end

-- Shows the bosses of `key`: the boss ring when there is one, else the list in chat.
---@param key string
function DungeonBubble.Open(key)
    local ring = addon.DungeonRing
    if type(ring) == "table" and type(ring.Toggle) == "function" then ring.Toggle(key) return end
    addon.Print(Model.DungeonBossListText(key, addon.CreatureLibrary.clientLocale))
end

local function build()
    if widgets.frame then return widgets.frame end
    local size = Model.DUNGEON_BUBBLE_SIZE
    local frame = CreateFrame("Button", addon.FRAME_PREFIX .. "DungeonBubble", UIParent)
    frame:SetSize(size, size)
    frame:SetFrameStrata("MEDIUM")
    frame:EnableMouse(true); frame:SetMovable(true); pcall(frame.SetClampedToScreen, frame, true)
    frame:RegisterForDrag("LeftButton")
    pcall(frame.RegisterForClicks, frame, "LeftButtonUp")
    -- the glow: two soft gold rings around the bubble (outside the disc, so they show), added light
    local glows = {}
    for index, extra in ipairs({ 10, 22 }) do
        local glow = addon.PetView.Shape(frame, TEXTURES .. "Ring", size + extra, GOLD, "BACKGROUND", -1)
        glow:SetBlendMode("ADD"); glow:SetAlpha(0)
        glows[index] = glow
    end
    addon.PetView.Shape(frame, TEXTURES .. "Disc", size, { 0.04, 0.04, 0.06, 0.9 }, "BACKGROUND")
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(size - 8, size - 8); icon:SetPoint("CENTER"); icon:SetTexture(DungeonBubble.ICON)
    addon.UIHelpers.MakeRound(icon, frame)
    addon.PetView.Shape(frame, TEXTURES .. "RingThin", size + 4, { GOLD[1], GOLD[2], GOLD[3], 0.95 }, "OVERLAY")
    widgets.frame, widgets.glows = frame, glows

    local time = 0
    frame:SetScript("OnUpdate", function(self, elapsedSeconds)
        time = time + (elapsedSeconds or 0)
        local strength = (self.hovered and 0.75 or 0.45) + 0.25 * math.sin(time * 2.2)
        glows[1]:SetAlpha(strength)
        glows[2]:SetAlpha(strength * 0.45)
    end)
    frame:SetScript("OnEnter", function(self)
        self.hovered = true
        addon.Log.Protected("dungeon.bubble", "the dungeon bubble tooltip failed", showTooltip, self)
    end)
    frame:SetScript("OnLeave", function(self) self.hovered = false; if GameTooltip then GameTooltip:Hide() end end)
    frame:SetScript("OnDragStart", function(self)
        if GameTooltip then GameTooltip:Hide() end
        self.dragging = true; self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self.dragging = false; self:StopMovingOrSizing()
        addon.Log.Protected("dungeon.bubble", "saving the dungeon bubble's spot failed", savePosition)
    end)
    frame:SetScript("OnClick", function(self)
        if not widgets.key then return end
        if IsControlKeyDown and IsControlKeyDown() then
            DungeonBubble.Dismiss()
            return
        end
        addon.Animate.Pulse(self, 1.12, 0.2)
        addon.Log.Protected("dungeon.bubble", "opening the dungeon's bosses failed", DungeonBubble.Open, widgets.key)
    end)
    frame:Hide()
    return frame
end

-- Ctrl-click: hides the bubble until I enter a dungeon again (leaving the dungeon forgets it).
function DungeonBubble.Dismiss()
    if not widgets.key then return end
    widgets.dismissed = widgets.key
    addon.Log.Information("dungeon.bubble", "the dungeon bubble was hidden", { key = widgets.key })
    if GameTooltip and widgets.frame and GameTooltip:IsOwned(widgets.frame) then GameTooltip:Hide() end
    if widgets.frame then widgets.frame:Hide() end
end

-- The dungeon the bubble shows now, or nil.
---@return string|nil
function DungeonBubble.Key() return widgets.frame and widgets.frame:IsShown() and widgets.key or nil end

-- Shows the bubble inside a dungeon with data and out of combat, hides it elsewhere. `inCombat` comes from the combat
-- events (the lockdown flag can still be off when PLAYER_REGEN_DISABLED runs); nil: ask the client.
---@param inCombat? boolean
function DungeonBubble.Refresh(inCombat)
    local key = addon.Dungeons.BubbleDungeon(addon.Api.DungeonFacts())
    if inCombat == nil then inCombat = addon.Api.InCombat() end
    if key ~= widgets.dismissed then widgets.dismissed = nil end
    if not key or inCombat or widgets.dismissed then
        if widgets.frame and widgets.frame:IsShown() then
            if widgets.frame.dragging then widgets.frame.dragging = false; widgets.frame:StopMovingOrSizing(); savePosition() end
            widgets.frame:Hide()
            if GameTooltip and GameTooltip:IsOwned(widgets.frame) then GameTooltip:Hide() end
        end
        if not key and widgets.key then
            addon.Log.Information("dungeon.bubble", "left the dungeon", { key = widgets.key })
            widgets.key = nil
        end
        return
    end
    local frame = build()
    if widgets.key ~= key then
        addon.Log.Information("dungeon.bubble", "the dungeon bubble shows", { key = key, bosses = #addon.Dungeons.Bosses(key) })
    end
    widgets.key = key
    if not frame:IsShown() then
        place()
        frame:Show()
        addon.Animate.FadeIn(frame, 0.3)
    end
end

local listener = CreateFrame("Frame")
for _, gameEvent in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
    pcall(listener.RegisterEvent, listener, gameEvent)
end
listener:SetScript("OnEvent", function(_, gameEvent)
    local inCombat = (gameEvent == "PLAYER_REGEN_DISABLED" and true) or (gameEvent == "PLAYER_REGEN_ENABLED" and false) or nil
    addon.Log.Protected("dungeon.bubble", "the dungeon bubble refresh failed", DungeonBubble.Refresh, inCombat)
    if gameEvent == "PLAYER_ENTERING_WORLD" and C_Timer and C_Timer.After then
        C_Timer.After(RECHECK_SECONDS, function()
            addon.Log.Protected("dungeon.bubble", "the dungeon bubble refresh failed", DungeonBubble.Refresh)
        end)
    end
end)
