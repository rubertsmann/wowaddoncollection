local addonName, addon = ...

-- The catch of a beaten dungeon boss: after the first win against a boss (once the duel view has closed) a window shows
-- the boss's portrait and a glowing rope. A click stores the catch first, then plays it: the rope flies to the boss,
-- a shockwave and gold sparkles, the boss shrinks into the rope, a celebration burst, and the window closes by itself.
-- Closing it before the click (the close button, Escape, combat) keeps the catch waiting: the boss ring shows the boss
-- with a rope until it is caught. The catch itself is AzeCaught.DungeonCatch.
---@class DungeonCatchModule
local DungeonCatch = {}
addon.DungeonCatch = DungeonCatch
local Model, Text, Format = addon.Model, addon.Text, addon.Locale.Format

local TEXTURES = "Interface\\AddOns\\" .. addonName .. "\\UI\\Textures\\"
local ROPE_ICON = "Interface\\Icons\\INV_Misc_Rope_01"
local GOLD = { 1, 0.82, 0.2 }
DungeonCatch.FLY_SECONDS = 0.45     -- the rope's flight to the boss
DungeonCatch.SHRINK_SECONDS = 0.7   -- the boss shrinking into the rope
DungeonCatch.LINGER_SECONDS = 1.6   -- the caught rope stays, then the window closes
DungeonCatch.WAIT_LIMIT = 120       -- seconds OpenWhenFree waits for the duel view to close

---@type { frame?: table, key?: string, index?: integer, playing?: boolean, waiting?: table }
local widgets = {}

local function place(region, rect)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", widgets.frame, "TOPLEFT", rect.left, -rect.top)
    region:SetSize(rect.right - rect.left, rect.bottom - rect.top)
end

-- Pins the portrait holder by its centre at the portrait's middle. A frame's offsets are in its own scaled units,
-- so they are divided by the scale: the holder shrinks in place instead of drifting to the window's corner.
local function centerHolder(scale)
    local rect = Model.DungeonCatchLayout().portrait
    widgets.holder:ClearAllPoints()
    widgets.holder:SetPoint("CENTER", widgets.frame, "TOPLEFT",
        (rect.left + rect.right) / 2 / scale, -(rect.top + rect.bottom) / 2 / scale)
end

-- The text of a refused catch.
---@param reason string|nil
---@return string
function DungeonCatch.RefusalText(reason)
    if reason == "caught" then return Text["This boss is already caught."] end
    if reason == "notbeaten" then return Text["Beat this boss first."] end
    if reason == "readonly" then return Text["Saved data is read-only."] end
    if reason == "rosterfull" then return Text["You have too many companions to catch another."] end
    return Text["This boss cannot be caught."]
end

local function showRopeTooltip(button)
    if not (GameTooltip and widgets.key) then return end
    local npc = addon.Dungeons.DialogNpc(widgets.key, widgets.index, addon.CreatureLibrary.clientLocale)
    GameTooltip:SetOwner(button, "ANCHOR_BOTTOM")
    GameTooltip:SetText(Text["Throw the rope"], GOLD[1], GOLD[2], GOLD[3])
    GameTooltip:AddLine(Format(Text["{boss} joins your companions."], { boss = addon.Utility.Escape(npc and npc.name or "?") }), 1, 1, 1, true)
    GameTooltip:Show()
end

local function hideTooltip()
    if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
end

local function build()
    if widgets.frame then return widgets.frame end
    local layout = Model.DungeonCatchLayout()
    local frameName = addon.FRAME_PREFIX .. "DungeonCatch"
    local frame = CreateFrame("Frame", frameName, UIParent)
    widgets.frame = frame
    frame:SetSize(layout.width, layout.height)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
    frame:SetFrameStrata("DIALOG"); frame:EnableMouse(true); frame:Hide()
    table.insert(UISpecialFrames, frameName)
    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(); background:SetColorTexture(0.05, 0.05, 0.07, 0.92)
    addon.UIHelpers.AddBorder(frame, { 0.55, 0.45, 0.25, 0.9 }, 0)
    -- particles above everything in the window
    local effects = CreateFrame("Frame", nil, frame)
    effects:SetAllPoints(frame); effects:SetFrameLevel(addon.UIHelpers.FrameLevel(frame) + 20)
    widgets.effects = effects

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    place(title, layout.title); title:SetJustifyH("CENTER"); pcall(title.SetWordWrap, title, false)
    widgets.title = title

    -- the portrait sits centred in a holder, so it shrinks towards its own middle
    local size = layout.portrait.right - layout.portrait.left
    local holder = CreateFrame("Frame", nil, frame)
    place(holder, layout.portrait)
    local glow = addon.PetView.Shape(holder, TEXTURES .. "Ring", size + 22, GOLD, "BACKGROUND", -1)
    glow:SetBlendMode("ADD"); glow:SetAlpha(0.35)
    local portrait = addon.PetView.Portrait(holder, size, { area = "dungeonCatch", ringColor = { GOLD[1], GOLD[2], GOLD[3], 0.95 },
        view = { turn = false, zoom = false, zoomMemory = false } })
    portrait.frame:SetPoint("CENTER", holder, "CENTER", 0, 0)
    widgets.holder, widgets.portrait, widgets.glow = holder, portrait, glow

    -- the rope: a round icon in a gold ring with a pulsing glow
    local ropeSize = layout.rope.right - layout.rope.left
    local rope = CreateFrame("Button", nil, frame)
    place(rope, layout.rope)
    pcall(rope.RegisterForClicks, rope, "LeftButtonUp")
    pcall(rope.SetHitRectInsets, rope, -4, -4, -4, -4)
    local ropeGlow = addon.PetView.Shape(rope, TEXTURES .. "Ring", ropeSize + 18, GOLD, "BACKGROUND", -1)
    ropeGlow:SetBlendMode("ADD")
    local icon = rope:CreateTexture(nil, "ARTWORK")
    icon:SetSize(ropeSize - 6, ropeSize - 6); icon:SetPoint("CENTER")
    addon.UIHelpers.SetTextureOr(icon, ROPE_ICON, addon.ModelView.PAW_ICON)
    addon.UIHelpers.MakeRound(icon, rope)
    addon.PetView.Shape(rope, TEXTURES .. "RingThin", ropeSize + 2, GOLD, "OVERLAY")
    rope:SetScript("OnEnter", function(self) addon.Log.Protected("dungeon.catch", "the rope tooltip failed", showRopeTooltip, self) end)
    rope:SetScript("OnLeave", hideTooltip)
    rope:SetScript("OnClick", function()
        addon.Log.Protected("dungeon.catch", "throwing the rope failed", DungeonCatch.Throw)
    end)
    widgets.rope, widgets.ropeGlow = rope, ropeGlow

    -- the rope that flies to the boss
    local flyer = effects:CreateTexture(nil, "OVERLAY")
    flyer:SetSize(ropeSize - 6, ropeSize - 6)
    addon.UIHelpers.SetTextureOr(flyer, ROPE_ICON, addon.ModelView.PAW_ICON)
    flyer:Hide()
    widgets.flyer = flyer

    widgets.close = addon.UI.Widgets.CreateIconButton(frame, "decline", Model.DUNGEON_CATCH_CLOSE, Text["Close"], function()
        DungeonCatch.Close("button")
    end)
    place(widgets.close, layout.close)

    local time = 0
    frame:SetScript("OnUpdate", function(_, elapsedSeconds)
        time = time + (elapsedSeconds or 0)
        if widgets.playing then return end
        local strength = 0.55 + 0.3 * math.sin(time * 3)
        local hovered = rope.IsMouseOver and rope:IsMouseOver()
        ropeGlow:SetAlpha(strength + (hovered and 0.3 or 0))
    end)
    frame:SetScript("OnHide", function()
        addon.Log.Protected("dungeon.catch", "closing the catch window failed", DungeonCatch.Close, "escape")
    end)
    pcall(frame.RegisterEvent, frame, "PLAYER_REGEN_DISABLED")
    frame:SetScript("OnEvent", function()
        -- a fight closes the window before the click; a catch already playing finishes
        if frame:IsShown() and not widgets.playing then DungeonCatch.Close("combat") end
    end)
    return frame
end

-- Whether the window is open, and for which boss.
---@return string|nil key
---@return integer|nil index
function DungeonCatch.Shown()
    if widgets.frame and widgets.frame:IsShown() then return widgets.key, widgets.index end
    return nil, nil
end

-- Opens the window for the boss of `key` at `index` when its catch waits (DungeonRun.PendingCatch). Nothing in combat.
---@param key string
---@param index integer
---@return boolean opened
function DungeonCatch.Open(key, index)
    local npc = addon.Dungeons.DialogNpc(key, index, addon.CreatureLibrary.clientLocale)
    if not npc or addon.Api.InCombat() then return false end
    if not addon.DungeonRun.PendingCatch(key, index) then
        addon.Print(DungeonCatch.RefusalText("caught"))
        return false
    end
    local frame = build()
    widgets.key, widgets.index, widgets.playing = key, index, false
    widgets.title:SetText(addon.Utility.Escape(npc.name or "?"))
    local view = widgets.portrait.view
    addon.ModelView.SetFallbackIcon(view, addon.ModelView.TypeIcon(addon.Dungeons.Creature(npc.npc)))
    addon.ModelView.Show(view, { npc = npc.npc, disp = npc.display })
    widgets.holder:SetScale(1); centerHolder(1); widgets.holder:SetAlpha(1); widgets.holder:Show()
    widgets.rope:Show(); widgets.rope:Enable(); widgets.flyer:Hide()
    widgets.close:Show()
    frame:Show()
    addon.Animate.FadeIn(frame, 0.2)
    addon.Animate.Ring("dungeonCatch:open", widgets.effects, widgets.holder, 40, Model.DUNGEON_CATCH_PORTRAIT + 40, GOLD, 0.6)
    addon.Animate.Burst("dungeonCatch:open", widgets.effects, widgets.rope, 0, 0,
        { count = 12, color = GOLD, speed = 70, gravity = 60, size = 10, duration = 0.8 })
    addon.Log.Information("dungeon.catch", "the catch window opened", { key = key, index = index, npc = npc.npc })
    return true
end

-- Opens the window for `key`/`index` as soon as the duel view has closed (at most WAIT_LIMIT seconds later; the ring
-- keeps the catch reachable after that).
---@param key string
---@param index integer
function DungeonCatch.OpenWhenFree(key, index)
    if not widgets.waiting then
        local waiting = CreateFrame("Frame")
        waiting:Hide()
        waiting:SetScript("OnUpdate", function(self, elapsedSeconds)
            self.waited = (self.waited or 0) + (elapsedSeconds or 0)
            if self.waited > DungeonCatch.WAIT_LIMIT then self:Hide() return end
            if addon.DuelView.IsOpen() or addon.Api.InCombat() then return end
            self:Hide()
            addon.Log.Protected("dungeon.catch", "opening the catch window failed", DungeonCatch.Open, self.key, self.index)
        end)
        widgets.waiting = waiting
    end
    widgets.waiting.key, widgets.waiting.index, widgets.waiting.waited = key, index, 0
    widgets.waiting:Show()
end

-- The click on the rope: the catch is stored at once (a reload during the animation loses nothing), then played.
---@return boolean caught
function DungeonCatch.Throw()
    if widgets.playing or not widgets.key then return false end
    local key, index = widgets.key, widgets.index
    local result, reason = addon.AzeCaught.DungeonCatch(key, index, addon.Utility.Me(), addon.Utility.Now())
    if not result then
        addon.Print(DungeonCatch.RefusalText(reason))
        DungeonCatch.Close("refused")
        return false
    end
    widgets.playing = true
    widgets.rope:Disable(); widgets.close:Hide(); hideTooltip()
    local name = addon.Utility.ChatSafe(addon.AzeCaught.State().collection[result.npc].n or "?")
    addon.Print("|cff66ff66" .. Format(Text["You caught {name}! (+{gold})"], { name = name, gold = addon.Model.MoneyText(result.reward) }) .. "|r")
    if result.companion then addon.Print(Format(Text["{name} is now your companion."], { name = name }))
    elseif result.boxed then addon.Print(Format(Text["{name} went into your companion box: your party is full."], { name = name })) end
    addon.Events.Fire("CAUGHT_CHANGED")
    addon.Events.Fire("DUNGEON_CHANGED", key, index, false)
    DungeonCatch.Play()
    return true
end

-- The catch animation: the rope flies from its button to the boss, a shockwave and sparkles, the boss shrinks into
-- the rope, the rope pulses with a celebration burst, then the window closes. Visual only.
function DungeonCatch.Play()
    local Animate, Api = addon.Animate, addon.Api
    local rope, flyer, holder, effects = widgets.rope, widgets.flyer, widgets.holder, widgets.effects
    local layout = Model.DungeonCatchLayout()
    local fromY = -((layout.rope.top + layout.rope.bottom) / 2 - layout.height / 2)
    local toY = -((layout.portrait.top + layout.portrait.bottom) / 2 - layout.height / 2)
    rope:Hide()
    flyer:Show()
    Animate.Burst("dungeonCatch:cast", effects, widgets.frame, 0, fromY, { count = 14, color = GOLD, speed = 110, size = 11, duration = 0.6 })
    Api.PlaySound(Api.SoundKitFor({ "IG_ABILITY_ICON_DROP", "IG_MAINMENU_OPTION_CHECKBOX_ON" }))
    Animate.Tween("dungeonCatch.fly", DungeonCatch.FLY_SECONDS, function(elapsed)
        local share = elapsed / DungeonCatch.FLY_SECONDS
        local eased = 1 - (1 - share) ^ 2
        local arc = math.sin(share * math.pi) * 26
        flyer:ClearAllPoints()
        flyer:SetPoint("CENTER", widgets.frame, "CENTER", arc, fromY + (toY - fromY) * eased)
        pcall(flyer.SetRotation, flyer, share * 2 * math.pi)
    end, function()
        Animate.Ring("dungeonCatch:hit", effects, holder, 30, Model.DUNGEON_CATCH_PORTRAIT + 30, GOLD, 0.55)
        Animate.Burst("dungeonCatch:hit", effects, holder, 0, 0, { count = 26, color = GOLD, speed = 150, gravity = 140, size = 13, duration = 0.9 })
        Animate.Tween("dungeonCatch.shrink", DungeonCatch.SHRINK_SECONDS, function(elapsed)
            local share = elapsed / DungeonCatch.SHRINK_SECONDS
            local scale = math.max(0.05, 1 - share * share * 0.95)
            holder:SetScale(scale)
            centerHolder(scale)
            holder:SetAlpha(1 - share * share)
        end, function()
            holder:Hide()
            pcall(flyer.SetRotation, flyer, 0)
            Api.PlaySound(Api.SoundKitFor({ "UI_EPICLOOT_TOAST", "LOOTWINDOWCOINSOUND", "IG_QUEST_LIST_COMPLETE" }))
            -- the celebration: a ring, a big burst of gold and a second one of green, the rope pulses
            Animate.Ring("dungeonCatch:caught", effects, flyer, 20, 220, { 0.4, 1, 0.4 }, 0.8)
            Animate.Burst("dungeonCatch:caught", effects, widgets.frame, 0, toY, { count = 36, color = GOLD, speed = 210, gravity = 230, size = 15, duration = 1.3 })
            Animate.Burst("dungeonCatch:caught2", effects, widgets.frame, 0, toY, { count = 20, color = { 0.4, 1, 0.4 }, speed = 160, gravity = 180, size = 11, duration = 1.1 })
            Animate.Pulse(flyer, 1.5, 0.4)
            Animate.Tween("dungeonCatch.linger", DungeonCatch.LINGER_SECONDS, function() end, function()
                DungeonCatch.Close("caught")
            end)
        end)
    end)
end

-- Closes the window (nothing when closed). `by` names the cause for the journal.
---@param by? string "button"|"escape"|"combat"|"caught"|"refused"|"dev"
function DungeonCatch.Close(by)
    if not widgets.key then return end
    local key, index, playing = widgets.key, widgets.index, widgets.playing
    widgets.key, widgets.index = nil, nil
    if playing and by ~= "caught" then
        -- the catch is stored already: the animation jumps to its end
        for _, tween in ipairs({ "dungeonCatch.fly", "dungeonCatch.shrink", "dungeonCatch.linger" }) do addon.Animate.FinishTween(tween) end
    end
    widgets.playing = false
    hideTooltip()
    if widgets.frame and widgets.frame:IsShown() then widgets.frame:Hide() end
    addon.Log.Information("dungeon.catch", "the catch window closed",
        { key = key, index = index, by = by or "?", pending = addon.DungeonRun.PendingCatch(key, index) })
end
