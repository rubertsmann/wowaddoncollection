local addonName, addon = ...

-- The catch of a beaten dungeon boss: after the first win against a boss (once the duel view has closed) a window shows
-- the boss's portrait and a glowing rope. A click stores the catch first, then plays it: the rope flies to the boss,
-- a shockwave and gold sparkles, the boss shrinks into the rope and a celebration burst. Then the boss's book (stored
-- with the catch) grows out of the rope in a holy aura and waits for a click: a flash, a burst, the book shrinks away
-- and a big "You received" with the book's name shows, then the window closes by itself. Without a book (a full stack)
-- the window closes after the celebration. Closing it before the rope click (the close button, Escape, combat) keeps
-- the catch waiting: the boss ring shows the boss with a rope until it is caught. Closing it during the reveal loses
-- nothing: the book is in the bags and the chat line says so. The catch itself is AzeCaught.DungeonCatch.
-- DungeonCatch.Preview plays the same window for a boss without catching it or giving anything (the dev command).
---@class DungeonCatchModule
local DungeonCatch = {}
addon.DungeonCatch = DungeonCatch
local Model, Text, Format = addon.Model, addon.Text, addon.Locale.Format

local TEXTURES = "Interface\\AddOns\\" .. addonName .. "\\UI\\Textures\\"
local ROPE_ICON = "Interface\\Icons\\INV_Misc_Rope_01"
local GOLD = { 1, 0.82, 0.2 }
local HOLY = { 1, 0.93, 0.62 }
local AURA_KEY = "dungeonCatch:aura"
local TWEENS = { "dungeonCatch.fly", "dungeonCatch.shrink", "dungeonCatch.linger", "dungeonCatch.grow", "dungeonCatch.take",
    "dungeonCatch.done" }
DungeonCatch.FLY_SECONDS = 0.45     -- the rope's flight to the boss
DungeonCatch.SHRINK_SECONDS = 0.7   -- the boss shrinking into the rope
DungeonCatch.LINGER_SECONDS = 1.6   -- the caught rope stays, then the window closes (or the book shows)
DungeonCatch.GROW_SECONDS = 0.55    -- the book growing out of the rope
DungeonCatch.TAKE_SECONDS = 0.6     -- the clicked book shrinking away
DungeonCatch.RECEIVED_SECONDS = 2.6 -- the big text stays, then the window closes
DungeonCatch.WAIT_LIMIT = 120       -- seconds OpenWhenFree waits for the duel view to close

-- stage: nil before the rope click, "playing" (the catch animation), "reveal" (the book waits for its click),
-- "received" (the big text). reward: the book of this catch and whether its chat line was printed.
---@type { frame?: table, key?: string, index?: integer, playing?: boolean, stage?: string, preview?: boolean, reward?: { book: string, announced?: boolean }, waiting?: table }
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

-- The book item, its ability's rarity colour and its name in that colour (chat-safe).
---@param bookID string
---@return table|nil item
---@return number[] color
---@return string coloredName
local function bookFacts(bookID)
    local item = addon.Items.Get(bookID)
    local ability = item and item.ability and addon.DuelAbilities.Get(item.ability)
    local rarity = ability and addon.DuelAbilities.RARITIES[ability.rarity]
    local color = rarity and rarity.color or HOLY
    local name = addon.Utility.Escape(item and item.name or bookID)
    return item, color, ("|cff%02x%02x%02x%s|r"):format(math.floor(color[1] * 255), math.floor(color[2] * 255), math.floor(color[3] * 255), name)
end

-- The chat line of the book, once per catch (the reward is never only visual).
local function announce()
    local reward = widgets.reward
    if not reward or reward.announced then return end
    reward.announced = true
    local _, _, coloredName = bookFacts(reward.book)
    addon.Print(Format(Text["You received {book}."], { book = coloredName }) .. (widgets.preview and " (preview)" or ""))
end

local function showBookTooltip(button)
    if not (GameTooltip and widgets.reward) then return end
    local item, color = bookFacts(widgets.reward.book)
    if not item then return end
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetText(item.name, color[1], color[2], color[3])
    GameTooltip:AddLine(addon.Items.EffectText(item), 1, 1, 1, true)
    local flavor = item.ability and addon.DuelAbilities.Flavor(addon.DuelAbilities.Get(item.ability), addon.CreatureLibrary.clientLocale)
    if flavor then GameTooltip:AddLine(flavor, 0.85, 0.72, 0.45, true) end
    if widgets.stage == "reveal" then GameTooltip:AddLine(Text["Click the book to take it."], 0.6, 1, 0.6, true) end
    GameTooltip:Show()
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

    -- the boss's book after the catch: its aura below it, the book (rarity border, icon, a soft holy glow) above
    local base = addon.UIHelpers.FrameLevel(frame)
    local auraLayer = CreateFrame("Frame", nil, frame)
    auraLayer:SetAllPoints(frame); auraLayer:SetFrameLevel(base + 3)
    widgets.auraLayer = auraLayer
    local bookSize = Model.DUNGEON_CATCH_BOOK
    local book = CreateFrame("Button", nil, frame)
    place(book, layout.book); book:SetFrameLevel(base + 6)
    pcall(book.RegisterForClicks, book, "LeftButtonUp")
    pcall(book.SetHitRectInsets, book, -6, -6, -6, -6)
    local bookGlow = auraLayer:CreateTexture(nil, "BACKGROUND")
    bookGlow:SetSize(bookSize + 40, bookSize + 40); bookGlow:SetPoint("CENTER", book, "CENTER", 0, 0)
    addon.UIHelpers.SetTextureOr(bookGlow, TEXTURES .. "Disc", HOLY)
    bookGlow:SetVertexColor(HOLY[1], HOLY[2], HOLY[3]); pcall(bookGlow.SetBlendMode, bookGlow, "ADD"); bookGlow:Hide()
    local bookBorder = book:CreateTexture(nil, "BACKGROUND")
    bookBorder:SetAllPoints()
    local bookIcon = book:CreateTexture(nil, "ARTWORK")
    bookIcon:SetPoint("TOPLEFT", 3, -3); bookIcon:SetPoint("BOTTOMRIGHT", -3, 3)
    pcall(bookIcon.SetTexCoord, bookIcon, 0.08, 0.92, 0.08, 0.92)
    book:SetScript("OnEnter", function(self) addon.Log.Protected("dungeon.catch", "the book tooltip failed", showBookTooltip, self) end)
    book:SetScript("OnLeave", hideTooltip)
    book:SetScript("OnClick", function()
        addon.Log.Protected("dungeon.catch", "taking the book failed", DungeonCatch.Receive)
    end)
    book:Hide()
    widgets.book, widgets.bookBorder, widgets.bookIcon, widgets.bookGlow = book, bookBorder, bookIcon, bookGlow

    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    place(hint, layout.hint); hint:SetJustifyH("CENTER"); pcall(hint.SetWordWrap, hint, false); hint:Hide()
    local receivedTitle = effects:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    place(receivedTitle, layout.receivedTitle); receivedTitle:SetJustifyH("CENTER"); pcall(receivedTitle.SetWordWrap, receivedTitle, false)
    pcall(function()
        local fontPath = receivedTitle:GetFont()
        if fontPath then receivedTitle:SetFont(fontPath, 26, "OUTLINE") end
    end)
    receivedTitle:Hide()
    local receivedName = effects:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    place(receivedName, layout.receivedName); receivedName:SetJustifyH("CENTER"); pcall(receivedName.SetWordWrap, receivedName, false)
    receivedName:Hide()
    local flash = effects:CreateTexture(nil, "ARTWORK")
    flash:SetAllPoints(frame); flash:SetColorTexture(HOLY[1], HOLY[2], HOLY[3], 1); pcall(flash.SetBlendMode, flash, "ADD")
    flash:SetAlpha(0); flash:Hide()
    widgets.hint, widgets.receivedTitle, widgets.receivedName, widgets.flash = hint, receivedTitle, receivedName, flash

    widgets.close = addon.UI.Widgets.CreateIconButton(frame, "decline", Model.DUNGEON_CATCH_CLOSE, Text["Close"], function()
        DungeonCatch.Close("button")
    end)
    place(widgets.close, layout.close)

    local time = 0
    frame:SetScript("OnUpdate", function(_, elapsedSeconds)
        time = time + (elapsedSeconds or 0)
        if widgets.stage == "reveal" then
            local hovered = book.IsMouseOver and book:IsMouseOver()
            bookGlow:SetAlpha(0.45 + 0.25 * math.sin(time * 2.4) + (hovered and 0.25 or 0))
            return
        end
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
        -- a fight closes the window before the click and during the reveal; a catch animation already playing finishes
        if frame:IsShown() and widgets.stage ~= "playing" then DungeonCatch.Close("combat") end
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
    return DungeonCatch.ShowWindow(key, index, npc, false)
end

-- Opens the window for any boss of `key` at `index` as if its catch waited: the rope click plays the whole catch and
-- the book reveal, but stores nothing and gives nothing (for a look at the window). Nothing in combat.
---@param key string
---@param index integer
---@return boolean opened
function DungeonCatch.Preview(key, index)
    local npc = addon.Dungeons.DialogNpc(key, index, addon.CreatureLibrary.clientLocale)
    if not npc or addon.Api.InCombat() then return false end
    if widgets.key then DungeonCatch.Close("dev") end
    return DungeonCatch.ShowWindow(key, index, npc, true)
end

---@param key string
---@param index integer
---@param npc DialogNpc
---@param preview boolean
---@return boolean opened
function DungeonCatch.ShowWindow(key, index, npc, preview)
    local frame = build()
    widgets.key, widgets.index, widgets.playing, widgets.stage, widgets.preview, widgets.reward = key, index, false, nil, preview, nil
    widgets.title:SetText(addon.Utility.Escape(npc.name or "?"))
    local view = widgets.portrait.view
    addon.ModelView.SetFallbackIcon(view, addon.ModelView.TypeIcon(addon.Dungeons.Creature(npc.npc)))
    addon.ModelView.Show(view, { npc = npc.npc, disp = npc.display })
    widgets.holder:SetScale(1); centerHolder(1); widgets.holder:SetAlpha(1); widgets.holder:Show()
    widgets.rope:Show(); widgets.rope:Enable(); widgets.flyer:Hide()
    widgets.book:Hide(); widgets.bookGlow:Hide(); widgets.hint:Hide(); widgets.receivedTitle:Hide(); widgets.receivedName:Hide()
    widgets.close:Show()
    frame:Show()
    addon.Animate.FadeIn(frame, 0.2)
    addon.Animate.Ring("dungeonCatch:open", widgets.effects, widgets.holder, 40, Model.DUNGEON_CATCH_PORTRAIT + 40, GOLD, 0.6)
    addon.Animate.Burst("dungeonCatch:open", widgets.effects, widgets.rope, 0, 0,
        { count = 12, color = GOLD, speed = 70, gravity = 60, size = 10, duration = 0.8 })
    addon.Log.Information("dungeon.catch", "the catch window opened", { key = key, index = index, npc = npc.npc, preview = preview or nil })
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
    if widgets.preview then
        local boss = addon.Dungeons.Bosses(key)[index]
        local move = boss and addon.DuelAbilities.BossSkill(boss.npc)
        widgets.reward = move and { book = addon.Items.BookID(move.id) } or nil
        widgets.playing, widgets.stage = true, "playing"
        widgets.rope:Disable(); widgets.close:Hide(); hideTooltip()
        DungeonCatch.Play()
        return true
    end
    local result, reason = addon.AzeCaught.DungeonCatch(key, index, addon.Utility.Me(), addon.Utility.Now())
    if not result then
        addon.Print(DungeonCatch.RefusalText(reason))
        DungeonCatch.Close("refused")
        return false
    end
    widgets.playing, widgets.stage = true, "playing"
    widgets.reward = result.book and { book = result.book } or nil
    widgets.rope:Disable(); widgets.close:Hide(); hideTooltip()
    local name = addon.Utility.ChatSafe(addon.AzeCaught.State().collection[result.npc].n or "?")
    addon.Print("|cff66ff66" .. Format(Text["You caught {name}! (+{gold})"], { name = name, gold = addon.Model.MoneyText(result.reward) }) .. "|r")
    if result.companion then addon.Print(Format(Text["{name} is now your companion."], { name = name }))
    elseif result.boxed then addon.Print(Format(Text["{name} went into your companion box: your party is full."], { name = name })) end
    if result.bookFull then
        local _, _, coloredName = bookFacts(result.bookFull)
        addon.Print(Format(Text["{book}: not received, your stack is full."], { book = coloredName }))
    end
    if result.book then addon.Events.Fire("ITEMS_CHANGED") end
    addon.Events.Fire("CAUGHT_CHANGED")
    addon.Events.Fire("DUNGEON_CHANGED", key, index, false)
    DungeonCatch.Play()
    return true
end

-- The catch animation: the rope flies from its button to the boss, a shockwave and sparkles, the boss shrinks into
-- the rope, the rope pulses with a celebration burst, then the book reveal (or the window closes). Visual only.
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
            local linger = widgets.reward and DungeonCatch.LINGER_SECONDS / 2 or DungeonCatch.LINGER_SECONDS
            Animate.Tween("dungeonCatch.linger", linger, function() end, function()
                if not widgets.key then return end   -- closed meanwhile
                if widgets.reward then DungeonCatch.Reveal() else DungeonCatch.Close("caught") end
            end)
        end)
    end)
end

-- Closes the window (nothing when closed). `by` names the cause for the journal.
---@param by? string "button"|"escape"|"combat"|"caught"|"received"|"refused"|"dev"
function DungeonCatch.Close(by)
    if not widgets.key then return end
    local key, index, playing, stage = widgets.key, widgets.index, widgets.playing, widgets.stage
    widgets.key, widgets.index = nil, nil
    if playing then
        -- the catch and its book are stored already: the animation jumps to its end
        for _, tween in ipairs(TWEENS) do addon.Animate.FinishTween(tween) end
    end
    addon.Animate.StopOrbit(AURA_KEY)
    announce()
    widgets.playing, widgets.stage, widgets.reward, widgets.preview = false, nil, nil, nil
    if widgets.book then widgets.book:Hide(); widgets.bookGlow:Hide() end
    hideTooltip()
    if widgets.frame and widgets.frame:IsShown() then widgets.frame:Hide() end
    addon.Log.Information("dungeon.catch", "the catch window closed",
        { key = key, index = index, by = by or "?", stage = stage, pending = addon.DungeonRun.PendingCatch(key, index) })
end

-- The book reveal after the catch animation: the book grows out of the rope with a shockwave, a holy aura circles it
-- (a breathing gold ring, circling sparkles, rising motes) and it waits for its click. The close button is back.
function DungeonCatch.Reveal()
    local reward = widgets.reward
    if not (widgets.key and reward) then return end
    local Animate, Api = addon.Animate, addon.Api
    local item, color = bookFacts(reward.book)
    widgets.stage = "reveal"
    widgets.flyer:Hide()
    widgets.bookBorder:SetColorTexture(color[1], color[2], color[3], 1)
    addon.UIHelpers.SetTextureOr(widgets.bookIcon, item and item.icon or "Interface\\Icons\\INV_Misc_Book_09", HOLY)
    local book = widgets.book
    book:SetScale(0.1); book:SetAlpha(0); book:Show(); book:Enable()
    widgets.bookGlow:SetAlpha(0); widgets.bookGlow:Show()
    widgets.hint:SetText(Text["Click the book to take it."]); widgets.hint:Show()
    widgets.close:Show()
    Animate.Ring("dungeonCatch:reveal", widgets.effects, book, 20, Model.DUNGEON_CATCH_BOOK + 2 * Model.DUNGEON_CATCH_AURA, HOLY, 0.6)
    Animate.Burst("dungeonCatch:reveal", widgets.effects, book, 0, 0, { count = 18, color = HOLY, speed = 120, gravity = 40, size = 12, duration = 0.9 })
    Api.PlaySound(Api.SoundKitFor({ "UI_EPICLOOT_TOAST", "IG_QUEST_LIST_COMPLETE" }))
    local layout = Model.DungeonCatchLayout()
    local centerX, centerY = (layout.book.left + layout.book.right) / 2, -(layout.book.top + layout.book.bottom) / 2
    Animate.Tween("dungeonCatch.grow", DungeonCatch.GROW_SECONDS, function(elapsed)
        local share = elapsed / DungeonCatch.GROW_SECONDS
        -- a small overshoot, then it settles at full size
        local scale = math.max(0.1, share < 0.75 and share / 0.75 * 1.12 or 1.12 - 0.12 * (share - 0.75) / 0.25)
        book:SetScale(scale)
        book:ClearAllPoints(); book:SetPoint("CENTER", widgets.frame, "TOPLEFT", centerX / scale, centerY / scale)
        book:SetAlpha(math.min(1, share * 2))
    end)
    Animate.Orbit(AURA_KEY, widgets.auraLayer, book, { radius = 52, count = 10, color = HOLY, period = 3.2, size = 16, motes = 8,
        ring = { path = TEXTURES .. "Ring", size = Model.DUNGEON_CATCH_BOOK + 2 * Model.DUNGEON_CATCH_AURA - 8, color = GOLD } })
end

-- The click on the revealed book: a flash, a gold burst, the book pulses and shrinks away, the big "You received" with
-- the book's name, the chat line; the window closes by itself a little later. A click in the received stage closes it.
function DungeonCatch.Receive()
    if widgets.stage == "received" then DungeonCatch.Close("received") return end
    if widgets.stage ~= "reveal" or not widgets.reward then return end
    local Animate, Api = addon.Animate, addon.Api
    widgets.stage = "received"
    hideTooltip()
    announce()
    local _, color = bookFacts(widgets.reward.book)
    local item = addon.Items.Get(widgets.reward.book)
    local book, effects = widgets.book, widgets.effects
    Animate.StopOrbit(AURA_KEY)
    Animate.FinishTween("dungeonCatch.grow")
    widgets.hint:Hide(); widgets.bookGlow:Hide()
    Animate.Flash("dungeonCatch:take", widgets.flash, 0.55, 0.45)
    Animate.Ring("dungeonCatch:take", effects, book, 30, 260, HOLY, 0.7)
    Animate.Burst("dungeonCatch:take", effects, book, 0, 0, { count = 40, color = GOLD, speed = 230, gravity = 200, size = 15, duration = 1.3 })
    Animate.Burst("dungeonCatch:take2", effects, book, 0, 0, { count = 18, color = { 1, 1, 1 }, speed = 120, gravity = -60, size = 10, duration = 1.2 })
    Api.PlaySound(Api.SoundKitFor({ "UI_EPICLOOT_TOAST", "LOOTWINDOWCOINSOUND", "IG_QUEST_LIST_COMPLETE" }))
    widgets.receivedTitle:SetText(Text["You received"])
    widgets.receivedTitle:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    widgets.receivedTitle:SetAlpha(1); widgets.receivedTitle:Show()
    widgets.receivedName:SetText(addon.Utility.Escape(item and item.name or widgets.reward.book))
    widgets.receivedName:SetTextColor(color[1], color[2], color[3])
    widgets.receivedName:SetAlpha(1); widgets.receivedName:Show()
    Animate.Pulse(widgets.receivedTitle, 1.25, 0.35)
    local layout = Model.DungeonCatchLayout()
    local centerX, centerY = (layout.book.left + layout.book.right) / 2, -(layout.book.top + layout.book.bottom) / 2
    Animate.Tween("dungeonCatch.take", DungeonCatch.TAKE_SECONDS, function(elapsed)
        local share = elapsed / DungeonCatch.TAKE_SECONDS
        local scale = math.max(0.05, share < 0.25 and 1 + share / 0.25 * 0.25 or 1.25 * (1 - (share - 0.25) / 0.75) ^ 2)
        book:SetScale(math.max(0.05, scale))
        book:ClearAllPoints(); book:SetPoint("CENTER", widgets.frame, "TOPLEFT", centerX / math.max(0.05, scale), centerY / math.max(0.05, scale))
        book:SetAlpha(share < 0.25 and 1 or 1 - (share - 0.25) / 0.75)
    end, function()
        book:Hide(); book:SetScale(1)
    end)
    Animate.Tween("dungeonCatch.done", DungeonCatch.RECEIVED_SECONDS, function() end, function()
        DungeonCatch.Close("received")
    end)
end

-- The window's stage, for tests and the dev command: nil, "playing", "reveal" or "received".
---@return string|nil
function DungeonCatch.Stage() return widgets.stage end
