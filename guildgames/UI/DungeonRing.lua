local addonName, addon = ...

-- The dungeon boss ring: the dungeon bubble's click shows the dungeon's bosses as round portraits on a ring, flying
-- out of the centre one after another, clockwise from the top in fighting order. A beaten boss has a green ring and a
-- check (a rope instead, glowing and clickable, while its catch waits), the next one glows and opens its dialogue, the
-- others are dimmed behind a lock. Escape, a
-- click outside a portrait, combat or leaving the dungeon closes it. The layout comes from Model.DungeonRingLayout.
---@class DungeonRingModule
local DungeonRing = {}
addon.DungeonRing = DungeonRing
local Model, Text = addon.Model, addon.Text

local TEXTURES = "Interface\\AddOns\\" .. addonName .. "\\UI\\Textures\\"
local CHECK_ICON = "Interface\\RaidFrame\\ReadyCheck-Ready"
local LOCK_ICON = "Interface\\Buttons\\LockButton-Locked-Up"
local TWEEN = "dungeonRing.fly"
local GOLD = { 1, 0.82, 0.2 }
local ROPE_ICON = "Interface\\Icons\\INV_Misc_Rope_01"
local CLICKABLE = { next = true, catch = true }
local HIT_MARGIN = 5   -- pixels around a portrait that still count as a click on it (half the gap between two outlines)
local RING_COLORS = { beaten = { 0.35, 0.9, 0.35, 0.95 }, catch = { 0.35, 0.9, 0.35, 0.95 }, next = { GOLD[1], GOLD[2], GOLD[3], 1 }, locked = { 0.45, 0.45, 0.45, 0.8 } }

---@type { catcher?: table, frame?: table, slots: table[], key?: string, layout?: table, states?: string[], bosses?: table[] }
local widgets = { slots = {} }

-- How far the player is in `key` (DungeonRun.Progress).
---@param key string
---@return { beaten: integer, at: table<integer, number> }
function DungeonRing.Progress(key)
    return addon.DungeonRun.Progress(key)
end

-- Which beaten bosses of `key` wait to be caught, by place.
---@param key string
---@param beaten integer
---@return table<integer, boolean>
function DungeonRing.Pending(key, beaten)
    local pending = {}
    for index = 1, beaten do pending[index] = addon.DungeonRun.PendingCatch(key, index) or nil end
    return pending
end

-- The click on the next boss: its dialogue (which closes the ring).
---@param key string
---@param index integer
function DungeonRing.Challenge(key, index)
    local boss = addon.Dungeons.Bosses(key)[index]
    if not boss then return end
    addon.Log.Information("dungeon.ring", "the next boss was clicked", { key = key, index = index, npc = boss.npc })
    addon.DungeonDialogue.Open(key, index)
end

-- The click on a beaten boss whose catch waits: the catch window (the ring closes).
---@param key string
---@param index integer
function DungeonRing.Catch(key, index)
    addon.Log.Information("dungeon.ring", "a boss to catch was clicked", { key = key, index = index })
    DungeonRing.Close("catch")
    addon.DungeonCatch.Open(key, index)
end

local function showTooltip(slot)
    if not (GameTooltip and widgets.key and slot.index) then return end
    local index, locale = slot.index, addon.CreatureLibrary.clientLocale
    local progress = DungeonRing.Progress(widgets.key)
    local title, lines = Model.DungeonRingBossLines(widgets.bosses[index], widgets.states[index],
        { day = tonumber(progress.at[index]) and date("%Y-%m-%d", progress.at[index]) or nil, previous = widgets.bosses[index - 1], locale = locale })
    GameTooltip:SetOwner(slot.button, "ANCHOR_TOP")
    GameTooltip:SetText(title, GOLD[1], GOLD[2], GOLD[3])
    for _, line in ipairs(lines) do
        local color = line.color or { 1, 1, 1 }
        GameTooltip:AddLine(line.text, color[1], color[2], color[3], true)
    end
    GameTooltip:Show()
end

local function hideTooltip()
    if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
end

-- One portrait slot, made once per position and reused: the round portrait, the glow, a dimming disc, the badges.
local function slotAt(index, size)
    local slot = widgets.slots[index]
    if slot and slot.size == size then return slot end
    if slot then slot.button:Hide() end
    local button = CreateFrame("Button", nil, widgets.frame)
    button:SetSize(size, size)
    pcall(button.RegisterForClicks, button, "LeftButtonUp")
    local glows = {}
    for glowIndex, extra in ipairs({ 10, 22 }) do
        local glow = addon.PetView.Shape(button, TEXTURES .. "Ring", size + extra, GOLD, "BACKGROUND", -1)
        glow:SetBlendMode("ADD"); glow:SetAlpha(0)
        glows[glowIndex] = glow
    end
    -- the model takes no mouse (no turning or zooming here), so the whole portrait and its outline answer the click
    pcall(button.SetHitRectInsets, button, -HIT_MARGIN, -HIT_MARGIN, -HIT_MARGIN, -HIT_MARGIN)
    local portrait = addon.PetView.Portrait(button, size, { area = "dungeonRing",
        view = { turn = false, zoom = false, zoomMemory = false,
            fallback = { icon = addon.ModelView.PAW_ICON, size = math.floor(size * 0.6), y = math.floor(size * 0.2) } } })
    portrait.frame:SetPoint("CENTER")
    pcall(portrait.view.frame.EnableMouse, portrait.view.frame, false)
    -- above the model: the dimming disc, the lock and the check
    local cover = CreateFrame("Frame", nil, button)
    cover:SetAllPoints(button)
    cover:SetFrameLevel((button:GetFrameLevel() or 1) + 5)
    local dim = addon.PetView.Shape(cover, TEXTURES .. "Disc", size, { 0, 0, 0, 0.6 }, "ARTWORK")
    local lock = cover:CreateTexture(nil, "OVERLAY")
    lock:SetSize(math.floor(size * 0.42), math.floor(size * 0.42)); lock:SetPoint("CENTER"); lock:SetTexture(LOCK_ICON)
    local check = cover:CreateTexture(nil, "OVERLAY")
    check:SetSize(22, 22); check:SetPoint("BOTTOMRIGHT", 2, -2); check:SetTexture(CHECK_ICON)
    local rope = cover:CreateTexture(nil, "OVERLAY")
    rope:SetSize(24, 24); rope:SetPoint("BOTTOMRIGHT", 2, -2); rope:SetTexture(ROPE_ICON)
    addon.UIHelpers.MakeRound(rope, cover)
    slot = { button = button, size = size, portrait = portrait, glows = glows, dim = dim, lock = lock, check = check, rope = rope }
    button:SetScript("OnEnter", function() addon.Log.Protected("dungeon.ring", "the boss tooltip failed", showTooltip, slot) end)
    button:SetScript("OnLeave", hideTooltip)
    button:SetScript("OnClick", function(self)
        local state = widgets.key and slot.index and widgets.states[slot.index]
        if not CLICKABLE[state] then return end
        addon.Animate.Pulse(self, 1.12, 0.2)
        addon.Animate.Burst("dungeonRing:click", widgets.frame, self, 0, 0, { count = 12, color = GOLD, speed = 90, gravity = 80, size = 10, duration = 0.6 })
        if state == "catch" then
            addon.Log.Protected("dungeon.ring", "opening the boss catch failed", DungeonRing.Catch, widgets.key, slot.index)
        else
            addon.Log.Protected("dungeon.ring", "challenging the next boss failed", DungeonRing.Challenge, widgets.key, slot.index)
        end
    end)
    widgets.slots[index] = slot
    return slot
end

-- Sets a slot to its boss and state.
local function dress(slot, index, boss, state)
    slot.index = index
    local view = slot.portrait.view
    addon.ModelView.SetFallbackIcon(view, addon.ModelView.TypeIcon(boss))
    addon.ModelView.Show(view, { npc = boss.npc, disp = boss.disp })
    local color = RING_COLORS[state]
    slot.portrait.ring:SetVertexColor(color[1], color[2], color[3], color[4])
    if state == "locked" then slot.dim:Show(); slot.lock:Show() else slot.dim:Hide(); slot.lock:Hide() end
    if state == "beaten" then slot.check:Show() else slot.check:Hide() end
    if state == "catch" then slot.rope:Show() else slot.rope:Hide() end
    for _, glow in ipairs(slot.glows) do glow:SetAlpha(0) end
    slot.button:EnableMouse(true)
end

-- Places every slot `share` (0..1 per slot, eased) of the way from the centre to its place on the ring.
local function fly(elapsed)
    local layout = widgets.layout
    if not layout then return end
    for index = 1, #layout.slots do
        local slot, target = widgets.slots[index], layout.slots[index]
        local share = math.max(0, math.min(1, (elapsed - (index - 1) * Model.DUNGEON_RING_STAGGER) / Model.DUNGEON_RING_FLY))
        local eased = 1 - (1 - share) ^ 3
        local x = layout.cx + (target.x - layout.cx) * eased
        local y = layout.cy + (target.y - layout.cy) * eased
        slot.button:ClearAllPoints()
        slot.button:SetPoint("CENTER", widgets.frame, "TOPLEFT", x, -y)
        slot.button:SetAlpha(share)
    end
end

local function placeRect(region, rect)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", widgets.frame, "TOPLEFT", rect.left, -rect.top)
    region:SetSize(rect.right - rect.left, rect.bottom - rect.top)
end

local function build()
    if widgets.frame then return widgets.frame end
    -- behind the ring: a dimmed screen that closes the ring on a click
    local catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("DIALOG")
    catcher:EnableMouse(true)
    pcall(catcher.RegisterForClicks, catcher, "LeftButtonUp", "RightButtonUp")
    local shade = catcher:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints(catcher); shade:SetColorTexture(0, 0, 0, 0.35)
    catcher:SetScript("OnClick", function() DungeonRing.Close("click") end)
    catcher:Hide()

    local frameName = addon.FRAME_PREFIX .. "DungeonRing"
    local frame = CreateFrame("Frame", frameName, UIParent)
    frame:SetFrameStrata("DIALOG")
    frame:SetFrameLevel((catcher:GetFrameLevel() or 1) + 5)
    frame:SetPoint("CENTER")
    frame.backdrop = addon.PetView.Shape(frame, TEXTURES .. "Disc", 100, { 0.03, 0.03, 0.05, 0.85 }, "BACKGROUND")
    frame.track = addon.PetView.Shape(frame, TEXTURES .. "RingThin", 100, { GOLD[1], GOLD[2], GOLD[3], 0.35 }, "BORDER")
    local emblem = frame:CreateTexture(nil, "ARTWORK")
    emblem:SetTexture(addon.DungeonBubble.ICON)
    addon.UIHelpers.MakeRound(emblem, frame)
    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetJustifyH("CENTER"); title:SetWordWrap(false)
    local progress = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    progress:SetJustifyH("CENTER"); progress:SetWordWrap(false)
    frame.emblem, frame.title, frame.progress = emblem, title, progress
    table.insert(UISpecialFrames, frameName)

    local time = 0
    frame:SetScript("OnUpdate", function(_, elapsedSeconds)
        time = time + (elapsedSeconds or 0)
        local strength = 0.5 + 0.25 * math.sin(time * 2.2)
        for index, state in ipairs(widgets.states or {}) do
            local slot = widgets.slots[index]
            if CLICKABLE[state] and slot then
                local hovered = slot.button.IsMouseOver and slot.button:IsMouseOver()
                slot.glows[1]:SetAlpha(strength + (hovered and 0.25 or 0))
                slot.glows[2]:SetAlpha(strength * 0.45)
            end
        end
    end)
    frame:SetScript("OnHide", function()
        addon.Log.Protected("dungeon.ring", "closing the boss ring failed", DungeonRing.Close, "escape")
    end)
    frame:Hide()
    widgets.catcher, widgets.frame = catcher, frame
    return frame
end

-- Whether the ring is open, and for which dungeon.
---@return string|nil key
function DungeonRing.Key() return widgets.frame and widgets.frame:IsShown() and widgets.key or nil end

-- Opens the ring for `key` (a dungeon with shipped bosses): the portraits fly out of the centre.
---@param key string
function DungeonRing.Open(key)
    local bosses = addon.Dungeons.Bosses(key)
    if #bosses == 0 or addon.Api.InCombat() then return end
    local frame = build()
    local layout = Model.DungeonRingLayout(#bosses)
    local progress = DungeonRing.Progress(key)
    local states = Model.DungeonRingStates(#bosses, progress.beaten, DungeonRing.Pending(key, progress.beaten))
    widgets.key, widgets.layout, widgets.states, widgets.bosses = key, layout, states, bosses

    frame:SetSize(layout.width, layout.height)
    local discSize = 2 * (layout.radius + layout.size / 2 + 10)
    frame.backdrop:SetSize(discSize, discSize)
    frame.track:SetSize(2 * layout.radius, 2 * layout.radius)
    placeRect(frame.emblem, layout.emblem)
    placeRect(frame.title, layout.title)
    placeRect(frame.progress, layout.progress)
    frame.title:SetText(addon.Utility.Escape(addon.Dungeons.Name(key, addon.CreatureLibrary.clientLocale)))
    frame.progress:SetText(math.min(progress.beaten, #bosses) .. " / " .. #bosses)

    for index, boss in ipairs(bosses) do
        local slot = slotAt(index, layout.size)
        dress(slot, index, boss, states[index])
        slot.button:Show()
    end
    for index = #bosses + 1, #widgets.slots do
        local slot = widgets.slots[index]
        slot.index = nil; slot.button:Hide()
    end
    fly(0)
    widgets.catcher:Show()
    frame:Show()
    addon.Animate.Tween(TWEEN, Model.DUNGEON_RING_FLY + Model.DUNGEON_RING_STAGGER * (#bosses - 1), fly)
    addon.Log.Information("dungeon.ring", "the boss ring opened", { key = key, bosses = #bosses, beaten = progress.beaten })
end

-- Closes the ring (nothing when closed). `by` names the cause for the journal.
---@param by? string "click"|"escape"|"combat"|"left"|"toggle"|"catch"
function DungeonRing.Close(by)
    if not widgets.key then return end
    local key = widgets.key
    widgets.key = nil
    addon.Animate.FinishTween(TWEEN)
    hideTooltip()
    if widgets.catcher then widgets.catcher:Hide() end
    if widgets.frame and widgets.frame:IsShown() then widgets.frame:Hide() end
    addon.Log.Information("dungeon.ring", "the boss ring closed", { key = key, by = by or "?" })
end

-- The bubble's click: opens the ring for `key`, or closes it when it already shows that dungeon.
---@param key string
function DungeonRing.Toggle(key)
    if DungeonRing.Key() == key then DungeonRing.Close("toggle") else DungeonRing.Open(key) end
end

local listener = CreateFrame("Frame")
for _, gameEvent in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do
    pcall(listener.RegisterEvent, listener, gameEvent)
end
listener:SetScript("OnEvent", function(_, gameEvent)
    if not widgets.key then return end
    if gameEvent == "PLAYER_REGEN_DISABLED" then DungeonRing.Close("combat") return end
    if addon.Dungeons.Inside(addon.Api.DungeonFacts()) ~= widgets.key then DungeonRing.Close("left") end
end)
