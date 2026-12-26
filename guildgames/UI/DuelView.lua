local addonName, addon = ...

-- The companion duel battle view: its own movable frame that opens when a duel's fight starts. The opponent's active
-- companion stands top right facing me, mine bottom left seen from behind, each with a plate (name, arena level,
-- health, team dots, an icon row for block, stages and statuses). Below the scene: the turn ring and an icon menu
-- (Fight -> four move cards, Items -> the owned battle items (Smelling Salts -> the team's round portraits, only the
-- fainted ones selectable), Switch -> the team, End fight -> a confirm). Every action's events play in order
-- from the effect plans of Core/View/DuelModel.lua (poses, particles, numbers); input waits until they are over.
-- At the end one big icon and a word show for 5 s, the winner cheers, the frame closes.
-- The view only draws the session and submits for my seat: it never knows whether the other side is a player, a bot
-- or me. Both sides choose in secret, then the round plays; in "both" side A chooses, then side B (side A stays at the
-- bottom); in "watch" it only shows.
-- Every part is placed from DuelView.Layout (docs/ui-rules.md); every model through UI/ModelView.lua.
---@class DuelViewModule
local DuelView = {}
addon.DuelView = DuelView

local Text, Format = addon.Text, addon.Locale.Format
local Model, ModelView, Animate, Duels = addon.Model, addon.ModelView, addon.Animate, addon.Duels

DuelView.WIDTH, DuelView.HEIGHT = 560, 400
DuelView.ITEM_SLOTS = 9   -- battle items the Items menu shows at most
DuelView.INTRO_SECONDS = 2
DuelView.RESULT_SECONDS = 5
DuelView.TICK_SOUNDS = { "UI_BATTLEGROUND_COUNTDOWN_TIMER", "IG_MINIMAP_ZOOM_IN" }

local TEXTURES = "Interface\\AddOns\\" .. addonName .. "\\UI\\Textures\\"
local DISC_TEXTURE = TEXTURES .. "Disc"
local QUESTION_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
DuelView.ICONS = {
    attack = "Interface\\Icons\\INV_Sword_04", items = "Interface\\Icons\\INV_Misc_Bag_08",
    switch = "Interface\\Icons\\Ability_Hunter_BeastCall", forfeit = "Interface\\Icons\\Ability_Rogue_FeignDeath",
    back = "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up", turn = "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up",
    chosen = "Interface\\RaidFrame\\ReadyCheck-Ready",
    block = "Interface\\Icons\\INV_Shield_06", atk = "Interface\\Icons\\Ability_Warrior_BattleShout",
    def = "Interface\\Icons\\Ability_Warrior_DefensiveStance", cooldown = "Interface\\Icons\\INV_Misc_PocketWatch_01",
    refused = "Interface\\RaidFrame\\ReadyCheck-NotReady",
    victory = "Interface\\Icons\\INV_Crown_01", defeat = "Interface\\Icons\\Ability_Warrior_ShieldBreak",
    draw = "Interface\\Icons\\INV_Sword_27", cancelled = "Interface\\RaidFrame\\ReadyCheck-NotReady",
    arrowUp = "Interface\\Buttons\\Arrow-Up-Up", arrowDown = "Interface\\Buttons\\Arrow-Down-Up",
    paused = "Interface\\Icons\\Ability_DualWield",
}
-- the element icons of the move cards (moves without an element are physical)
-- the plate's status icons (statuses of DuelMoves.Status)
DuelView.STATUS_ICONS = {
    burn = "Interface\\Icons\\Spell_Fire_Immolation", poison = "Interface\\Icons\\Ability_PoisonSting",
    bleed = "Interface\\Icons\\Ability_Gouge", decay = "Interface\\Icons\\Spell_Shadow_AbominationExplosion",
    hot = "Interface\\Icons\\Spell_Nature_Rejuvenation", shield = "Interface\\Icons\\Spell_Holy_PowerWordShield",
    guard = "Interface\\Icons\\Spell_Magic_LesserInvisibilty", counter = "Interface\\Icons\\Ability_Parry",
    charge = "Interface\\Icons\\Spell_Nature_Earthquake", stun = "Interface\\Icons\\Spell_Frost_Stun",
    sleep = "Interface\\Icons\\Spell_Nature_Sleep", silence = "Interface\\Icons\\Spell_Frost_IceShock",
    taunt = "Interface\\Icons\\Spell_Nature_Reincarnation",
    -- what waits (DuelWaits), on the duelist and on its side of the field
    weaken = "Interface\\Icons\\Spell_Shadow_CurseOfTounges", panic = "Interface\\Icons\\Spell_Shadow_Possession",
    echo = "Interface\\Icons\\Spell_Shadow_ShadowBolt", smoke = "Interface\\Icons\\Ability_Vanish",
    ambush = "Interface\\Icons\\Ability_Stealth", crystal = "Interface\\Icons\\INV_Misc_Gem_Crystal_01",
    coating = "Interface\\Icons\\Spell_Nature_CorrosiveBreath", bloodthirst = "Interface\\Icons\\Spell_Shadow_BurningSpirit",
    vines = "Interface\\Icons\\Spell_Nature_StrangleVines", jets = "Interface\\Icons\\Spell_Fire_LavaSpawn",
    stew = "Interface\\Icons\\INV_Misc_Food_15", pack = "Interface\\Icons\\Ability_Hunter_Pet_Wolf",
}

DuelView.ELEMENT_ICONS = {}
for element, info in pairs(addon.DuelAbilities.ELEMENT_INFO) do DuelView.ELEMENT_ICONS[element] = info.icon end

local function other(side) return side == "a" and "b" or "a" end

local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, inner in pairs(value) do result[key] = copy(inner) end
    return result
end

------------------------------------------------------------------ layout

---@class DuelViewLayoutOptions
---@field menu? "main"|"moves"|"switch"|"none" default main
---@field moves? integer move cards (0..4), default 4
---@field team? integer switch slots (1..6), default 6
---@field forced? boolean the switch list after a faint (no Back)
---@field items? integer item slots of the Items menu
---@field badge? boolean an A/B badge on the ring (one player plays both sides)
---@field modal? "forfeit"|"result"
---@field paused? boolean a player is in combat: the paused box over the scene (a dialog hides it)

---@class DuelViewRect
---@field name string
---@field layer string chrome, effects, scene, hud, plate, menu, card, modal, modalPart
---@field left number
---@field top number
---@field right number
---@field bottom number

-- Every part's rectangle in a state of the view (pixels from the frame's top left). Layers: chrome (title, close),
-- effects (the scene area particles are clipped to), scene (the two model areas), hud (the plates), plate (their
-- parts), menu (ring, buttons, cards, slots, caption), card (the parts of a card or slot), modal and modalPart.
---@param options? DuelViewLayoutOptions
---@return { width: number, height: number, rects: DuelViewRect[], byName: table<string, DuelViewRect> }
function DuelView.Layout(options)
    options = options or {}
    local rects, byName = {}, {}
    local function add(name, layer, left, top, right, bottom)
        local rect = { name = name, layer = layer, left = left, top = top, right = right, bottom = bottom }
        rects[#rects + 1] = rect
        byName[name] = rect
    end
    local function plate(prefix, left, top)
        add(prefix, "hud", left, top, left + 216, top + 60)
        add(prefix .. "Turn", "plate", left + 4, top + 4, left + 18, top + 18)
        add(prefix .. "Name", "plate", left + 22, top + 4, left + 160, top + 18)
        add(prefix .. "Level", "plate", left + 164, top + 4, left + 212, top + 18)
        add(prefix .. "Health", "plate", left + 4, top + 22, left + 160, top + 36)
        add(prefix .. "Speed", "plate", left + 166, top + 22, left + 180, top + 36)
        add(prefix .. "SpeedValue", "plate", left + 183, top + 22, left + 212, top + 36)
        for dot = 1, addon.Duel.TEAM_LIMIT do
            local x = left + 4 + (dot - 1) * 12
            add(prefix .. "Dot" .. dot, "plate", x, top + 42, x + 10, top + 52)
        end
        for slot = 1, Model.DUEL_ICON_SLOTS do
            local x = left + 80 + (slot - 1) * 16
            add(prefix .. "Icon" .. slot, "plate", x, top + 41, x + 14, top + 55)
        end
    end
    add("title", "chrome", 8, 6, 300, 22)
    add("close", "chrome", 532, 5, 550, 23)
    add("scene", "effects", 6, 28, 554, 302)
    add("field", "hud", 266, 40, 294, 68)   -- the arena field's element (shown while one is up)
    add("modelTop", "scene", 330, 34, 540, 190)
    add("modelBottom", "scene", 24, 124, 264, 298)
    plate("plateTop", 14, 40)
    plate("plateBottom", 330, 228)
    add("ring", "menu", 10, 312, 50, 352)
    if options.badge then add("ringBadge", "menu", 54, 314, 70, 330) end
    local menu = options.menu or "main"
    if menu == "main" then
        for index, name in ipairs({ "attack", "items", "switch", "forfeit" }) do
            local left = 80 + (index - 1) * 44
            add(name, "menu", left, 316, left + 36, 352)
        end
        add("caption", "menu", 260, 326, 548, 344)
    elseif menu == "moves" then
        add("back", "menu", 80, 316, 116, 352)
        for card = 1, math.min(4, options.moves or 4) do
            local left, top = 124 + ((card - 1) % 2) * 212, 312 + math.floor((card - 1) / 2) * 38
            add("move" .. card, "menu", left, top, left + 206, top + 34)
            add("move" .. card .. "Icon", "card", left + 3, top + 3, left + 31, top + 31)
            add("move" .. card .. "Name", "card", left + 36, top + 3, left + 170, top + 16)
            add("move" .. card .. "Element", "card", left + 36, top + 18, left + 50, top + 31)
            add("move" .. card .. "Haste", "card", left + 54, top + 18, left + 67, top + 31)
            add("move" .. card .. "Reason", "card", left + 172, top + 3, left + 186, top + 17)
            add("move" .. card .. "Cooldown", "card", left + 188, top + 3, left + 202, top + 17)
        end
    elseif menu == "items" then
        add("back", "menu", 80, 316, 116, 352)
        for slot = 1, math.min(DuelView.ITEM_SLOTS, options.items or 0) do
            local left = 124 + (slot - 1) * 44
            add("item" .. slot, "menu", left, 316, left + 36, 352)
            add("item" .. slot .. "Count", "card", left + 16, 336, left + 34, 350)
        end
    elseif menu == "target" then
        add("back", "menu", 80, 316, 116, 352)
        for slot = 1, math.min(addon.Duel.TEAM_LIMIT, options.team or addon.Duel.TEAM_LIMIT) do
            local left = 124 + (slot - 1) * 54
            add("target" .. slot, "menu", left, 312, left + 48, 384)
            add("target" .. slot .. "Portrait", "card", left + 2, 314, left + 46, 358)
            add("target" .. slot .. "Bar", "card", left + 2, 364, left + 46, 370)
        end
    elseif menu == "switch" then
        if not options.forced then add("back", "menu", 80, 316, 116, 352) end
        for slot = 1, math.min(addon.Duel.TEAM_LIMIT, options.team or addon.Duel.TEAM_LIMIT) do
            local left = 124 + (slot - 1) * 54
            add("slot" .. slot, "menu", left, 312, left + 48, 384)
            add("slot" .. slot .. "Icon", "card", left + 4, 314, left + 44, 354)
            add("slot" .. slot .. "Bar", "card", left + 2, 358, left + 46, 364)
        end
    end
    if options.modal == "forfeit" then
        add("forfeitBox", "modal", 150, 140, 410, 250)
        add("forfeitText", "modalPart", 162, 152, 398, 196)
        add("forfeitYes", "modalPart", 180, 212, 270, 236)
        add("forfeitNo", "modalPart", 290, 212, 380, 236)
    elseif options.modal == "result" then
        add("resultIcon", "modal", 248, 96, 312, 160)
        add("resultWord", "modal", 130, 166, 430, 192)
        add("resultReason", "modal", 100, 196, 460, 214)
    end
    if options.paused and not options.modal then   -- between the two plates, never over the HUD
        add("pauseBox", "modal", 160, 106, 400, 222)
        add("pauseIcon", "modalPart", 264, 114, 296, 146)
        add("pauseWord", "modalPart", 172, 152, 388, 172)
        add("pauseReason", "modalPart", 172, 178, 388, 196)
    end
    return { width = DuelView.WIDTH, height = DuelView.HEIGHT, rects = rects, byName = byName }
end

------------------------------------------------------------------ state

---@class DuelViewState
---@field session DuelSessionObject|nil
---@field mySides table<string, boolean>
---@field bottom "a"|"b"
---@field top "a"|"b"
---@field players table<string, string> player name per side (nil: a side I play)
---@field shown DuelState the state the view shows (lags behind the session while events play)
---@field items table<string, { session: table, id: string }> per side: the battle item chosen for this round
---@field queue table[] parts of actions waiting to play: { events, state, contexts }
---@field current table|nil the action playing: { item, index, started, plan, step }
---@field menu "main"|"moves"|"items"|"target"|"switch"
---@field itemID string|nil the battle item whose target the "target" menu picks
---@field modal "forfeit"|"result"|nil
---@field result DuelEndRow|nil
---@field resultUntil number|nil
---@field lastSecond integer|nil the ring's last ticked second
---@field particles { untilTime: number, count: integer }[]
DuelView.state = { mySides = {}, players = {}, items = {}, queue = {}, particles = {}, menu = "main", bottom = "a", top = "b" }
local state = DuelView.state
local widgets = {}
DuelView.widgets = widgets
local closing = false

local function clock() return addon.Api.Clock() end

-- True while the frame shows a duel.
---@return boolean
function DuelView.IsOpen() return state.session ~= nil end

-- "Battle effects: reduced" (local setting caught.duelEffects; absent: full).
---@return boolean
function DuelView.Reduced() return addon.AzeCaught.Settings().duelEffects == "reduced" end

------------------------------------------------------------------ build

---@param owner table
---@param lines fun(): string|nil, string|nil, string|nil
local function tooltip(owner, lines)
    owner:EnableMouse(true)
    owner:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        local title, line, extra, warning, flavor = lines()
        if not title then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(title, 1, 0.82, 0)
        if line then GameTooltip:AddLine(line, 1, 1, 1, true) end
        if extra then GameTooltip:AddLine(extra, 0.7, 0.7, 0.7, true) end
        if warning then GameTooltip:AddLine(warning, 1, 0.35, 0.3, true) end
        if flavor then GameTooltip:AddLine(flavor, 0.85, 0.72, 0.45, true) end
        GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

---@param parent table
---@param size number
---@return table frame with .icon and .value
local function iconFrame(parent, size)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(size, size)
    frame.icon = frame:CreateTexture(nil, "ARTWORK"); frame.icon:SetAllPoints()
    frame.value = addon.UI.Widgets.CreateFontString(frame, "NumberFontNormalSmall", "RIGHT")
    frame.value:SetPoint("BOTTOMRIGHT", 2, -2)
    return frame
end

---@param position "top"|"bottom"
local function buildPlate(position)
    local Widgets, SetTextureOr = addon.UI.Widgets, addon.UIHelpers.SetTextureOr
    local frame = widgets.frame
    local plate = CreateFrame("Frame", nil, frame)
    plate:SetFrameLevel(addon.UIHelpers.FrameLevel(frame) + 20)
    addon.UIHelpers.AddBorder(plate, { 0.95, 0.78, 0.3, 0.35 }, 0.62)
    plate.turn = plate:CreateTexture(nil, "OVERLAY")
    SetTextureOr(plate.turn, DuelView.ICONS.turn, { 1, 0.82, 0.25 })
    plate.name = Widgets.CreateFontString(plate, "GameFontNormal", "LEFT")
    plate.nameHover = CreateFrame("Frame", nil, plate)
    tooltip(plate.nameHover, function()
        local row = plate.row
        if not row then return nil end
        local levels = { Format(Text["DLvl {n}"], { n = row.level }),
            Text["DLvl (duel level): strength in a fight, from attack, defense and speed."],
            Format(Text["Arena level {level}"], { level = row.arenaLevel }) }
        if row.tlevel then levels[#levels + 1] = Format(Text["TLevel {level}"], { level = row.tlevel }) end
        return row.fullName, row.species, table.concat(levels, "\n")
    end)
    plate.level = Widgets.CreateFontString(plate, "GameFontHighlightSmall", "RIGHT")
    local bar = CreateFrame("Frame", nil, plate)
    bar.back = bar:CreateTexture(nil, "BACKGROUND"); bar.back:SetAllPoints(); bar.back:SetColorTexture(0.15, 0.02, 0.02, 0.9)
    bar.fill = bar:CreateTexture(nil, "ARTWORK"); bar.fill:SetPoint("TOPLEFT"); bar.fill:SetPoint("BOTTOMLEFT")
    bar.text = Widgets.CreateFontString(bar, "GameFontHighlightSmall", "CENTER"); bar.text:SetAllPoints()
    plate.bar = bar
    plate.speed = iconFrame(plate, 14)
    SetTextureOr(plate.speed.icon, Model.DUEL_SPEED_ICONS.speed, { 0.6, 0.8, 1 })
    plate.speedValue = Widgets.CreateFontString(plate, "GameFontHighlightSmall", "LEFT")
    tooltip(plate.speed, function()
        if not plate.row then return nil end
        return Format(Text["Speed {n}"], { n = plate.row.speed }),
            Text["The faster companion acts first. A switch comes before items, items before moves; quick and slow moves change the speed."]
    end)
    plate.dots = {}
    for dot = 1, addon.Duel.TEAM_LIMIT do
        local texture = plate:CreateTexture(nil, "ARTWORK")
        SetTextureOr(texture, DISC_TEXTURE, { 1, 1, 1 })
        plate.dots[dot] = texture
    end
    plate.icons = {}
    for slot = 1, Model.DUEL_ICON_SLOTS do
        local icon = iconFrame(plate, 14)
        tooltip(icon, function() if icon.entry then return Model.DuelIconText(icon.entry) end end)
        plate.icons[slot] = icon
    end
    widgets.plates[position] = plate
end

---@param position "top"|"bottom"
local function buildActor(position)
    local scene = widgets.scene
    local actor = { position = position }
    actor.container = CreateFrame("Frame", nil, scene)
    actor.container:SetFrameLevel(addon.UIHelpers.FrameLevel(scene) + 2)
    local rect = DuelView.Layout().byName[position == "top" and "modelTop" or "modelBottom"]
    local width, height = rect.right - rect.left, rect.bottom - rect.top
    actor.container:SetSize(width, height)
    local facing = position == "top" and ModelView.FACING.camera or ModelView.FACING.behind
    actor.facing = facing
    actor.view = ModelView.New(actor.container, { preset = "actor", width = width, height = height, area = "duel",
        facing = facing, idle = "ready",
        fallback = { icon = ModelView.PAW_ICON, size = 56, y = 8 } })
    actor.view.frame:SetPoint("CENTER", 0, 0)
    -- the glow behind the creature (block, stages) and the move icon that pops above it
    actor.glow = actor.container:CreateTexture(nil, "BACKGROUND")
    addon.UIHelpers.SetTextureOr(actor.glow, DISC_TEXTURE, { 1, 1, 1 })
    pcall(actor.glow.SetBlendMode, actor.glow, "ADD")
    actor.glow:SetSize(width * 0.8, height * 0.8); actor.glow:SetPoint("CENTER"); actor.glow:SetAlpha(0)
    actor.popup = CreateFrame("Frame", nil, widgets.effects)
    actor.popup:SetSize(32, 32); actor.popup:SetPoint("BOTTOM", actor.container, "TOP", 0, -24)
    actor.popup:SetFrameLevel(addon.UIHelpers.FrameLevel(widgets.effects) + 4)
    actor.popup.icon = actor.popup:CreateTexture(nil, "OVERLAY"); actor.popup.icon:SetAllPoints()
    actor.popup:Hide()
    actor.numbers, actor.nextNumber = {}, 1
    for index = 1, 3 do
        actor.numbers[index] = addon.UI.Widgets.CreateFontString(widgets.effects, index == 1 and "GameFontNormalHuge" or "GameFontNormalLarge", "CENTER")
        actor.numbers[index]:Hide()
    end
    widgets.actors[position] = actor
end

local function buildMenu()
    local Widgets, SetTextureOr = addon.UI.Widgets, addon.UIHelpers.SetTextureOr
    local frame = widgets.frame
    -- the turn ring: an icon, a cooldown sweep, the seconds a layer above, an A/B badge beside it
    local ring = CreateFrame("Frame", nil, frame)
    ring.icon = ring:CreateTexture(nil, "ARTWORK"); ring.icon:SetAllPoints()
    SetTextureOr(ring.icon, addon.DuelInvite.ICON, addon.DuelInvite.FALLBACK)
    local ok, cooldown = pcall(CreateFrame, "Cooldown", nil, ring, "CooldownFrameTemplate")
    if ok and cooldown then
        cooldown:SetAllPoints(); pcall(cooldown.SetHideCountdownNumbers, cooldown, true)
        ring.cooldown = cooldown
    end
    local numbers = CreateFrame("Frame", nil, ring)
    numbers:SetAllPoints(); numbers:SetFrameLevel(addon.UIHelpers.FrameLevel(ring) + 5)
    ring.seconds = Widgets.CreateFontString(numbers, "GameFontNormalLarge", "CENTER"); ring.seconds:SetPoint("CENTER", 0, 0)
    tooltip(ring, function()
        local turn = DuelView.Turn()
        if not turn or not turn.side then return nil end
        return turn.title, Text["Who has not chosen when the time runs out loses the duel. If nobody has, nobody wins."]
    end)
    widgets.ring = ring
    widgets.ringBadge = Widgets.CreateFontString(frame, "GameFontNormal", "CENTER")
    -- the main menu: four icon buttons, names in their tooltips
    local function button(kind, label, onClick)
        local result = CreateFrame("Button", nil, frame)
        result.plate = result:CreateTexture(nil, "BACKGROUND"); result.plate:SetAllPoints(); result.plate:SetColorTexture(0, 0, 0, 0.5)
        result.icon = result:CreateTexture(nil, "ARTWORK"); result.icon:SetPoint("TOPLEFT", 2, -2); result.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        SetTextureOr(result.icon, DuelView.ICONS[kind], { 0.6, 0.6, 0.6 })
        pcall(result.icon.SetTexCoord, result.icon, 0.08, 0.92, 0.08, 0.92)
        result.badge = result:CreateTexture(nil, "OVERLAY"); result.badge:SetSize(14, 14); result.badge:SetPoint("BOTTOMRIGHT", 2, -2)
        SetTextureOr(result.badge, DuelView.ICONS.refused, { 0.9, 0.3, 0.25 }); result.badge:Hide()
        result:SetScript("OnClick", function() addon.Log.Protected("duel.view", "a duel menu click failed", onClick) end)
        tooltip(result, function() return label, result.reason end)
        widgets.buttons[kind] = result
        return result
    end
    button("attack", Text["Fight"], function() DuelView.OpenMenu("moves") end)
    button("items", Text["Items"], function() DuelView.OpenMenu("items") end)
    button("switch", Text["Switch"], function() DuelView.OpenMenu("switch") end)
    button("forfeit", Text["Give up"], function() DuelView.AskForfeit() end)
    button("back", Text["Back"], function() DuelView.OpenMenu(state.menu == "target" and "items" or "main") end)
    widgets.caption = Widgets.CreateFontString(frame, "GameFontHighlight", "RIGHT")
    -- the move cards
    widgets.cards = {}
    for index = 1, 4 do
        local card = CreateFrame("Button", nil, frame)
        card.plate = card:CreateTexture(nil, "BACKGROUND"); card.plate:SetAllPoints(); card.plate:SetColorTexture(0, 0, 0, 0.5)
        card.icon = card:CreateTexture(nil, "ARTWORK")
        card.name = Widgets.CreateFontString(card, "GameFontNormalSmall", "LEFT")
        card.element = card:CreateTexture(nil, "ARTWORK")
        card.haste = card:CreateTexture(nil, "ARTWORK")
        card.reason = card:CreateTexture(nil, "OVERLAY"); SetTextureOr(card.reason, DuelView.ICONS.refused, { 0.9, 0.3, 0.25 })
        card.cooldown = iconFrame(card, 14); SetTextureOr(card.cooldown.icon, DuelView.ICONS.cooldown, { 0.4, 0.7, 1 })
        card:SetScript("OnClick", function() addon.Log.Protected("duel.view", "a move click failed", DuelView.UseMove, card.moveID) end)
        tooltip(card, function()
            local entry = card.moveID and addon.DuelMoves.MOVES[card.moveID]
            if not entry then return nil end
            return entry.name, entry.description, DuelView.MoveStatsText(entry),
                card.refusal and Model.DuelRefusalText(card.refusal) or card.ready and Text["Now is its moment."] or nil,
                addon.DuelAbilities.Flavor(entry, addon.CreatureLibrary.clientLocale)
        end)
        widgets.cards[index] = card
    end
    -- the switch slots: the team's type icons with a health bar
    widgets.slots = {}
    for index = 1, addon.Duel.TEAM_LIMIT do
        local slot = CreateFrame("Button", nil, frame)
        slot.plate = slot:CreateTexture(nil, "BACKGROUND"); slot.plate:SetAllPoints(); slot.plate:SetColorTexture(0, 0, 0, 0.5)
        slot.icon = slot:CreateTexture(nil, "ARTWORK")
        slot.barBack = slot:CreateTexture(nil, "ARTWORK"); slot.barBack:SetColorTexture(0.15, 0.02, 0.02, 0.9)
        slot.bar = slot:CreateTexture(nil, "OVERLAY")
        slot:SetScript("OnClick", function() addon.Log.Protected("duel.view", "a switch click failed", DuelView.UseSlot, index) end)
        tooltip(slot, function()
            local team = state.shown and slot.side and state.shown.sides[slot.side]
            local duelist = team and team.team[index]
            if not duelist then return nil end
            local name, species = Model.DuelNames(duelist.f)
            return name, ("%d / %d"):format(duelist.hp, duelist.mhp), species
        end)
        widgets.slots[index] = slot
    end
end

-- the Items menu: bag-slot style icons with a count badge; the target pick: round portraits with a health bar
local function buildItems()
    local Widgets = addon.UI.Widgets
    local frame = widgets.frame
    widgets.items = {}
    for index = 1, DuelView.ITEM_SLOTS do
        local slot = CreateFrame("Button", nil, frame)
        slot.plate = slot:CreateTexture(nil, "BACKGROUND"); slot.plate:SetAllPoints(); slot.plate:SetColorTexture(0, 0, 0, 0.5)
        slot.icon = slot:CreateTexture(nil, "ARTWORK"); slot.icon:SetPoint("TOPLEFT", 2, -2); slot.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        slot.count = Widgets.CreateFontString(slot, "NumberFontNormal", "RIGHT")
        slot:SetScript("OnClick", function() addon.Log.Protected("duel.view", "an item click failed", DuelView.UseItem, slot.itemID) end)
        tooltip(slot, function()
            local item = slot.itemID and addon.Items.Get(slot.itemID)
            if not item then return nil end
            return item.name, addon.Items.EffectText(item), "x" .. addon.Items.Count(item.id),
                slot.refusal and Model.DuelRefusalText(slot.refusal) or nil
        end)
        widgets.items[index] = slot
    end
    widgets.targets = {}
    for index = 1, addon.Duel.TEAM_LIMIT do
        local target = CreateFrame("Button", nil, frame)
        target.portrait = addon.PetView.Portrait(target, 44, { area = "duel" })
        target.barBack = target:CreateTexture(nil, "ARTWORK"); target.barBack:SetColorTexture(0.15, 0.02, 0.02, 0.9)
        target.bar = target:CreateTexture(nil, "OVERLAY")
        target:SetScript("OnClick", function() addon.Log.Protected("duel.view", "a target click failed", DuelView.UseTarget, index) end)
        tooltip(target, function()
            local turn = DuelView.Turn()
            local team = turn and state.session and state.session.state.sides[turn.side]
            local duelist = team and team.team[index]
            if not duelist then return nil end
            local name, species = Model.DuelNames(duelist.f)
            local refusal = target.refusal == "slot" and Text["Only a fainted companion can be chosen."]
                or target.refusal and Model.DuelRefusalText(target.refusal) or nil
            return name, ("%d / %d"):format(duelist.hp, duelist.mhp), species, refusal
        end)
        widgets.targets[index] = target
    end
end

local function buildModals()
    local Widgets, SetTextureOr = addon.UI.Widgets, addon.UIHelpers.SetTextureOr
    local frame = widgets.frame
    local box = CreateFrame("Frame", nil, frame)
    box:SetFrameLevel(addon.UIHelpers.FrameLevel(frame) + 60); box:EnableMouse(true)
    addon.UIHelpers.AddBorder(box, { 0.9, 0.3, 0.25, 0.9 }, 0.92)
    widgets.forfeitBox = box
    widgets.forfeitText = Widgets.CreateFontString(box, "GameFontHighlight", "CENTER")
    widgets.forfeitYes = Widgets.CreateButton(box, Text["Give up"], 80, 24, function() DuelView.Forfeit() end)
    widgets.forfeitNo = Widgets.CreateButton(box, Text["Cancel"], 80, 24, function() DuelView.CloseModal() end)
    local result = CreateFrame("Frame", nil, frame)
    result:SetFrameLevel(addon.UIHelpers.FrameLevel(frame) + 50); result:SetAllPoints()
    widgets.result = result
    widgets.resultIcon = result:CreateTexture(nil, "OVERLAY")
    widgets.resultWord = Widgets.CreateFontString(result, "GameFontNormalHuge", "CENTER")
    widgets.resultReason = Widgets.CreateFontString(result, "GameFontHighlight", "CENTER")
    SetTextureOr(widgets.resultIcon, DuelView.ICONS.victory, { 1, 0.82, 0.25 })
    -- a player is in combat: the duel waits (the tooltip says until when)
    local pause = CreateFrame("Frame", nil, frame)
    pause:SetFrameLevel(addon.UIHelpers.FrameLevel(frame) + 40); pause:EnableMouse(true)
    addon.UIHelpers.AddBorder(pause, { 0.9, 0.3, 0.25, 0.9 }, 0.85)
    widgets.pauseBox = pause
    widgets.pauseIcon = pause:CreateTexture(nil, "OVERLAY")
    SetTextureOr(widgets.pauseIcon, DuelView.ICONS.paused, { 0.9, 0.3, 0.25 })
    widgets.pauseWord = Widgets.CreateFontString(pause, "GameFontNormalLarge", "CENTER")
    widgets.pauseWord:SetText(Text["Paused"])
    widgets.pauseReason = Widgets.CreateFontString(pause, "GameFontHighlight", "CENTER")
    tooltip(pause, function()
        local lines = DuelView.PauseLines(addon.Utility.Now())
        if not lines then return nil end
        return Text["Paused"], lines.reason, lines.rule
    end)
end

-- Builds the frame once.
function DuelView.Build()
    if widgets.frame then return widgets.frame end
    local Widgets = addon.UI.Widgets
    local frameName = addon.FRAME_PREFIX .. "DuelView"
    local frame = CreateFrame("Frame", frameName, UIParent)
    frame:SetSize(DuelView.WIDTH, DuelView.HEIGHT)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
    frame:SetFrameStrata("DIALOG"); frame:EnableMouse(true); frame:SetMovable(true); pcall(frame.SetClampedToScreen, frame, true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    frame:Hide()
    table.insert(UISpecialFrames, frameName)
    local back = frame:CreateTexture(nil, "BACKGROUND"); back:SetAllPoints(); back:SetColorTexture(0.05, 0.04, 0.07, 0.98)
    local line = frame:CreateTexture(nil, "ARTWORK"); line:SetHeight(2); line:SetPoint("TOPLEFT"); line:SetPoint("TOPRIGHT")
    line:SetColorTexture(0.9, 0.3, 0.25, 0.9)
    local border = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
    border:SetPoint("TOPLEFT", -2, 2); border:SetPoint("BOTTOMRIGHT", 2, -2); border:SetColorTexture(0.9, 0.3, 0.25, 0.6)
    -- Escape or a UI reset hides it: mid-duel that asks to give up instead (never a forfeit by accident)
    frame:SetScript("OnHide", function() addon.Log.Protected("duel.view.hide", "the duel view hide failed", DuelView.OnHidden) end)
    frame:SetScript("OnUpdate", function() addon.Log.Protected("duel.view.update", "the duel view update failed", DuelView.Update, clock()) end)
    widgets.frame = frame
    widgets.title = Widgets.CreateFontString(frame, "GameFontNormal", "LEFT")
    widgets.close = Widgets.CreateIconButton(frame, "decline", 18, Text["Close"], function() DuelView.RequestClose() end)
    -- the scene: model areas and the effects above them, clipped to the scene
    local scene = CreateFrame("Frame", nil, frame)
    pcall(scene.SetClipsChildren, scene, true)
    local sky = scene:CreateTexture(nil, "BACKGROUND"); sky:SetAllPoints(); sky:SetColorTexture(0.09, 0.08, 0.12, 1)
    widgets.scene = scene
    local effects = CreateFrame("Frame", nil, scene)
    effects:SetAllPoints(); effects:SetFrameLevel(addon.UIHelpers.FrameLevel(scene) + 10)
    widgets.effects = effects
    widgets.flash = effects:CreateTexture(nil, "OVERLAY"); widgets.flash:SetAllPoints(); widgets.flash:SetColorTexture(1, 1, 1, 1)
    widgets.field = iconFrame(frame, 28)
    widgets.field:SetFrameLevel(addon.UIHelpers.FrameLevel(scene) + 20)
    tooltip(widgets.field, function()
        local field = state.shown and state.shown.field
        if not field then return nil end
        local info = addon.DuelAbilities.ELEMENT_INFO[field.element]
        return Format(Text["Arena: {element}"], { element = info and info.name or "?" }),
            Format(Text["{element} abilities deal {percent}% more for both sides."], { element = info and info.name or "?", percent = field.bonus }),
            Format(Text["{turns} turns left"], { turns = field.turns })
    end)
    widgets.flash:SetAlpha(0); widgets.flash:Hide()
    widgets.edge = effects:CreateTexture(nil, "OVERLAY")
    widgets.edge:SetAllPoints(); addon.UIHelpers.SetTextureOr(widgets.edge, "Interface\\FullScreenTextures\\LowHealth", { 1, 1, 1 })
    pcall(widgets.edge.SetBlendMode, widgets.edge, "ADD"); widgets.edge:SetAlpha(0); widgets.edge:Hide()
    widgets.projectile = effects:CreateTexture(nil, "OVERLAY")
    addon.UIHelpers.SetTextureOr(widgets.projectile, Animate.SPARKLE_TEXTURE, { 1, 1, 1 })
    pcall(widgets.projectile.SetBlendMode, widgets.projectile, "ADD"); widgets.projectile:Hide()
    widgets.actors, widgets.plates, widgets.buttons = {}, {}, {}
    buildActor("top"); buildActor("bottom")
    buildPlate("top"); buildPlate("bottom")
    buildMenu()
    buildItems()
    buildModals()
    -- the game's UI scale changed: the models were fitted to their old size
    pcall(frame.RegisterEvent, frame, "UI_SCALE_CHANGED")
    pcall(frame.RegisterEvent, frame, "DISPLAY_SIZE_CHANGED")
    frame:SetScript("OnEvent", function() ModelView.RefreshAll() end)
    DuelView.ApplyLayout()
    return frame
end

------------------------------------------------------------------ layout applied

-- The layout options of the view's state now.
---@return DuelViewLayoutOptions
function DuelView.LayoutOptions()
    local options = { menu = state.menu, badge = (state.mySides.a and state.mySides.b) and true or false, modal = state.modal,
        paused = DuelView.IsPaused() }
    local turn = DuelView.Turn()
    local actSide = turn and turn.mine and turn.side or state.bottom
    if state.shown and state.menu == "moves" then options.moves = #addon.Duel.Active(state.shown, actSide).moves end
    if state.menu == "items" then options.items = #DuelView.OwnedItems() end
    if state.shown and state.menu == "target" then options.team = #state.shown.sides[actSide].team end
    if state.shown and state.menu == "switch" then
        options.team = #state.shown.sides[actSide].team
        options.forced = turn and turn.need == "replace" or false
    end
    return options
end

-- Places every part where DuelView.Layout says for the state now and hides the parts it has no rectangle for.
function DuelView.ApplyLayout()
    local frame = widgets.frame
    if not frame then return end
    local rects = DuelView.Layout(DuelView.LayoutOptions()).byName
    local function place(region, name, relative)
        local rect = rects[name]
        region:ClearAllPoints()
        if not rect then region:Hide() return nil end
        region:SetPoint("TOPLEFT", relative or frame, "TOPLEFT", rect.left, -rect.top)
        region:SetSize(rect.right - rect.left, rect.bottom - rect.top)
        region:Show()
        return rect
    end
    place(widgets.title, "title"); place(widgets.close, "close"); place(widgets.scene, "scene")
    place(widgets.field, "field")
    local scene = rects.scene
    for position, actor in pairs(widgets.actors) do
        local rect = rects[position == "top" and "modelTop" or "modelBottom"]
        actor.container:ClearAllPoints()
        actor.container:SetPoint("TOPLEFT", widgets.scene, "TOPLEFT", rect.left - scene.left, -(rect.top - scene.top))
        actor.home = { rect.left - scene.left, -(rect.top - scene.top) }
    end
    for position, plate in pairs(widgets.plates) do
        local prefix = position == "top" and "plateTop" or "plateBottom"
        place(plate, prefix)
        place(plate.turn, prefix .. "Turn"); place(plate.name, prefix .. "Name"); place(plate.nameHover, prefix .. "Name")
        place(plate.level, prefix .. "Level"); place(plate.bar, prefix .. "Health")
        place(plate.speed, prefix .. "Speed"); place(plate.speedValue, prefix .. "SpeedValue")
        for dot, texture in ipairs(plate.dots) do place(texture, prefix .. "Dot" .. dot) end
        for slot, icon in ipairs(plate.icons) do place(icon, prefix .. "Icon" .. slot) end
    end
    place(widgets.ring, "ring"); place(widgets.ringBadge, "ringBadge")
    for kind, button in pairs(widgets.buttons) do place(button, kind) end
    place(widgets.caption, "caption")
    for index, card in ipairs(widgets.cards) do
        if place(card, "move" .. index) then
            place(card.icon, "move" .. index .. "Icon"); place(card.name, "move" .. index .. "Name")
            place(card.element, "move" .. index .. "Element"); place(card.reason, "move" .. index .. "Reason")
            place(card.cooldown, "move" .. index .. "Cooldown"); place(card.haste, "move" .. index .. "Haste")
        end
    end
    for index, slot in ipairs(widgets.items) do
        if place(slot, "item" .. index) then place(slot.count, "item" .. index .. "Count") end
    end
    for index, target in ipairs(widgets.targets) do
        if place(target, "target" .. index) then
            place(target.portrait.frame, "target" .. index .. "Portrait")
            place(target.barBack, "target" .. index .. "Bar"); place(target.bar, "target" .. index .. "Bar")
        end
    end
    for index, slot in ipairs(widgets.slots) do
        if place(slot, "slot" .. index) then
            place(slot.icon, "slot" .. index .. "Icon"); place(slot.barBack, "slot" .. index .. "Bar")
            place(slot.bar, "slot" .. index .. "Bar")
        end
    end
    place(widgets.forfeitBox, "forfeitBox"); place(widgets.forfeitText, "forfeitText")
    place(widgets.forfeitYes, "forfeitYes"); place(widgets.forfeitNo, "forfeitNo")
    place(widgets.resultIcon, "resultIcon"); place(widgets.resultWord, "resultWord"); place(widgets.resultReason, "resultReason")
    widgets.result:SetShown(rects.resultIcon ~= nil)
    place(widgets.pauseBox, "pauseBox"); place(widgets.pauseIcon, "pauseIcon")
    place(widgets.pauseWord, "pauseWord"); place(widgets.pauseReason, "pauseReason")
    if rects.pauseReason then
        local lines = DuelView.PauseLines(addon.Utility.Now())
        addon.UI.Widgets.FitText(widgets.pauseReason, lines and lines.reason or "")
    end
end

-- True while the shown duel waits for a player in combat.
---@return boolean
function DuelView.IsPaused()
    local session = state.session
    return session ~= nil and session.phase ~= "ended" and session.IsPaused ~= nil and session:IsPaused()
end

-- The paused box's lines: who is in combat (`reason`) and the rule with the time the pause may still last (`rule`);
-- nil while the duel runs.
---@param now number
---@return { reason: string, rule: string }|nil
function DuelView.PauseLines(now)
    if not DuelView.IsPaused() then return nil end
    local session = state.session
    local names = {}
    local mine = false
    for _, side in ipairs({ "a", "b" }) do
        if session.paused[side] then
            if state.mySides[side] then mine = true else names[#names + 1] = state.players[side] or "?" end
        end
    end
    local reason
    if (mine and #names > 0) or #names > 1 then reason = Text["Both players are in combat."]
    elseif mine then reason = Text["You are in combat."]
    else reason = Format(Text["{name} is in combat."], { name = names[1] }) end
    local left = math.max(0, addon.DuelSession.PAUSE_LIMIT - session:PausedFor(now))
    return { reason = reason, rule = Format(Text["The duel goes on when both players are out of combat. If the pause lasts {time} more, it ends without a winner."],
        { time = Model.Duration(left) }) }
end

------------------------------------------------------------------ refresh

-- Who still has to answer now (nil while no duel shows).
---@return DuelTurnRow|nil
function DuelView.Turn()
    local session = state.session
    if not session or session.phase ~= "fighting" then return nil end
    return Model.DuelTurn(session:Needs(), state.mySides, state.players)
end

-- True when my input may act now: a side of mine is asked, nothing plays, no dialog is open.
---@return boolean
function DuelView.CanAct()
    local turn = DuelView.Turn()
    return turn ~= nil and turn.mine and state.current == nil and #state.queue == 0 and state.modal == nil
        and not DuelView.IsPaused()
end

---@param side "a"|"b"
local function refreshPlate(side)
    local plate = widgets.plates[side == state.bottom and "bottom" or "top"]
    if not plate or not state.shown then return end
    local SetTextureOr = addon.UIHelpers.SetTextureOr
    local row = Model.DuelSideRow(state.shown, side)
    plate.row = row
    addon.UI.Widgets.FitText(plate.name, row.name)
    plate.level:SetText(Format(Text["DLvl {n}"], { n = row.level }))
    local width = (tonumber(plate.bar:GetWidth()) or 208)
    plate.bar.fill:SetWidth(math.max(1, width * row.share))
    local red, green = row.share < 0.5 and 1 or 2 * (1 - row.share), row.share > 0.25 and 0.8 or 0.25
    plate.bar.fill:SetColorTexture(red, green, 0.15, 1)
    plate.bar.text:SetText(row.healthText)
    plate.speedValue:SetText(tostring(row.speed))
    for dot, texture in ipairs(plate.dots) do
        local member = row.team[dot]
        if not member then texture:Hide()
        else
            texture:Show()
            if member.state == "fainted" then texture:SetVertexColor(0.4, 0.4, 0.4, 0.8)
            elseif member.state == "active" then texture:SetVertexColor(1, 0.82, 0.25, 1)
            else texture:SetVertexColor(0.3, 0.85, 0.35, 1) end
        end
    end
    for slot, icon in ipairs(plate.icons) do
        local entry = row.icons[slot]
        icon.entry = entry
        if not entry then icon:Hide()
        else
            local path = entry.key == "block" and DuelView.ICONS.block or entry.key:find("^atk") and DuelView.ICONS.atk
                or entry.key:find("^def") and DuelView.ICONS.def or DuelView.STATUS_ICONS[entry.key] or QUESTION_ICON
            SetTextureOr(icon.icon, path, { 0.6, 0.6, 0.6 })
            local stage = entry.key:find("^atk") or entry.key:find("^def")
            if entry.value and stage then
                icon.value:SetText(("%+d"):format(entry.value))
                if entry.value > 0 then icon.value:SetTextColor(0.3, 1, 0.3) else icon.value:SetTextColor(1, 0.3, 0.3) end
            elseif entry.value then
                icon.value:SetText(tostring(entry.value)); icon.value:SetTextColor(1, 1, 1)
            else
                icon.value:SetText("")
            end
            icon:Show()
        end
    end
end

-- The arena field badge: the element's icon in its colour with the turns left; hidden without a field.
local function refreshField()
    local badge = widgets.field
    if not badge then return end
    local field = state.shown and state.shown.field
    if not field then badge:Hide() return end
    local info = addon.DuelAbilities.ELEMENT_INFO[field.element]
    addon.UIHelpers.SetTextureOr(badge.icon, info and info.icon or QUESTION_ICON, info and info.color or { 1, 1, 1 })
    badge.value:SetText(tostring(field.turns))
    badge:Show()
end

-- The stat line of a move's tooltip: element, power, accuracy, cooldown (and rarity).
---@param entry DuelMove
---@return string|nil
function DuelView.MoveStatsText(entry) return addon.Model.DuelMoveStats(entry) end

-- The menu button of what my side has chosen for this round, nil before (and while I play both sides).
---@return "attack"|"items"|"switch"|nil
function DuelView.ChosenButton()
    local session, side = state.session, state.bottom
    if not session or session.phase ~= "fighting" or not state.mySides[side] or state.mySides[state.top] then return nil end
    local choice = session:Choice(side)
    return choice and (choice.k == "move" and "attack" or choice.k == "item" and "items" or choice.k == "switch" and "switch") or nil
end

-- The ring, the marks at the plates (an arrow: still choosing, a tick: has chosen) and the menu's enabled state.
local function refreshTurn()
    local turn = DuelView.Turn()
    local canAct = DuelView.CanAct()
    for position, plate in pairs(widgets.plates) do
        local side = position == "bottom" and state.bottom or state.top
        local chosen = turn ~= nil and state.session:HasChosen(side)
        local need = turn ~= nil and state.session:Needs()[side]
        plate.turn.chosen = chosen
        addon.UIHelpers.SetTextureOr(plate.turn, chosen and DuelView.ICONS.chosen or DuelView.ICONS.turn, chosen and { 0.3, 0.9, 0.35 } or { 1, 0.82, 0.25 })
        plate.turn:SetShown((chosen or need ~= nil and need ~= false) and state.current == nil and #state.queue == 0)
    end
    local chosenButton = DuelView.ChosenButton()
    widgets.ringBadge:SetText(turn and turn.badge or "")
    local disabledReason = DuelView.IsPaused() and Text["The duel is paused: a player is in combat."]
        or (turn and not turn.mine) and (chosenButton and Text["You have chosen."] or Text["Nothing to choose now."]) or nil
    for kind, button in pairs(widgets.buttons) do
        local enabled = canAct
        local reason = disabledReason
        local itemsOut = false
        if kind == "items" and canAct then
            local refusal = DuelView.ItemsRefusal(turn)
            if refusal then enabled, reason, itemsOut = false, Model.DuelRefusalText(refusal), true end
        end
        if kind == "switch" and canAct then
            local team = state.shown.sides[turn.side]
            local any = false
            for slot, duelist in ipairs(team.team) do if slot ~= team.active and duelist.hp > 0 then any = true end end
            if not any then enabled, reason = false, Text["No other companion can fight."] end
        end
        if kind == "forfeit" then enabled = state.session ~= nil and state.session.phase == "fighting" and (state.mySides.a or state.mySides.b) and state.modal == nil end
        if kind == "back" then enabled = canAct end
        button:EnableMouse(true)
        button.enabled, button.reason = enabled and true or false, (not enabled) and reason or nil
        local lit = kind == chosenButton
        button.lit = lit
        if lit then button.plate:SetColorTexture(0.55, 0.4, 0.05, 0.75) else button.plate:SetColorTexture(0, 0, 0, 0.5) end
        button.icon:SetAlpha((enabled or lit) and 1 or 0.35)
        pcall(button.icon.SetDesaturated, button.icon, not (enabled or lit))
        button.badge:SetShown(itemsOut)
    end
end

-- The move cards of the side that acts.
local function refreshCards()
    local turn = DuelView.Turn()
    if state.menu ~= "moves" or not turn or not turn.mine then return end
    local SetTextureOr = addon.UIHelpers.SetTextureOr
    local duelist = addon.Duel.Active(state.session.state, turn.side)
    for index, card in ipairs(widgets.cards) do
        local id = duelist.moves[index]
        local entry = id and addon.DuelMoves.MOVES[id]
        card.moveID, card.refusal = id, nil
        if entry then
            SetTextureOr(card.icon, entry.icon, { 0.6, 0.6, 0.6 }); pcall(card.icon.SetTexCoord, card.icon, 0.08, 0.92, 0.08, 0.92)
            addon.UI.Widgets.FitText(card.name, entry.name)
            local rarity = entry.rarity and addon.DuelAbilities.RARITIES[entry.rarity]
            local color = rarity and rarity.color or { 1, 0.82, 0 }
            card.name:SetTextColor(color[1], color[2], color[3])
            local element = entry.element or "physical"
            SetTextureOr(card.element, DuelView.ELEMENT_ICONS[element] or QUESTION_ICON, Model.DUEL_ELEMENT_COLORS[element] or { 1, 1, 1 })
            local haste = Model.DuelMoveHaste(entry)
            if haste then SetTextureOr(card.haste, Model.DUEL_SPEED_ICONS[haste], { 0.6, 0.8, 1 }) end
            card.haste:SetShown(haste ~= nil)
            card.refusal = addon.Duel.Refusal(state.session.state, turn.side, { k = "move", id = id })
            card.reason:SetShown(card.refusal ~= nil)
            local left = duelist.cd and duelist.cd[id]
            card.cooldown:SetShown(left ~= nil and left > 0)
            card.cooldown.value:SetText(left and tostring(left) or "")
            -- a prepared move whose moment is now: a gold card
            card.ready = card.refusal == nil and addon.DuelEffects.Ready(entry, state.session.state, turn.side) == true
            if card.ready then card.plate:SetColorTexture(0.55, 0.4, 0.05, 0.75) else card.plate:SetColorTexture(0, 0, 0, 0.5) end
            card.icon:SetAlpha(card.refusal and 0.35 or 1)
            pcall(card.icon.SetDesaturated, card.icon, card.refusal ~= nil)
        end
    end
end

-- The switch slots of the side that acts.
local function refreshSlots()
    local turn = DuelView.Turn()
    if state.menu ~= "switch" or not turn or not turn.mine then return end
    local SetTextureOr = addon.UIHelpers.SetTextureOr
    local team = state.session.state.sides[turn.side]
    for index, slot in ipairs(widgets.slots) do
        local duelist = team.team[index]
        slot.side = turn.side
        if duelist then
            SetTextureOr(slot.icon, ModelView.TypeIcon(duelist.f), { 0.6, 0.6, 0.6 })
            pcall(slot.icon.SetTexCoord, slot.icon, 0.08, 0.92, 0.08, 0.92)
            local usable = index ~= team.active and duelist.hp > 0
            slot.usable = usable
            slot.icon:SetAlpha(usable and 1 or 0.35)
            pcall(slot.icon.SetDesaturated, slot.icon, duelist.hp <= 0)
            local share = duelist.mhp > 0 and duelist.hp / duelist.mhp or 0
            slot.bar:SetWidth(math.max(1, 44 * share)); slot.bar:SetColorTexture(share < 0.5 and 1 or 0.3, share > 0.25 and 0.8 or 0.25, 0.15, 1)
            slot.plate:SetColorTexture(index == team.active and 0.35 or 0, index == team.active and 0.28 or 0, 0, 0.5)
        end
    end
end

-- The battle items I own, catalog order: { item, count }.
---@return { item: ItemDefinition, count: integer }[]
function DuelView.OwnedItems()
    local owned = {}
    for _, entry in ipairs(addon.Items.Owned("duel")) do
        if entry.item.kind == "battle" and addon.DuelMoves.ITEMS[entry.item.id] then owned[#owned + 1] = entry end
    end
    return owned
end

-- Why the Items menu is closed for the side that acts: "noItems" (none owned) or "items" (the fight's limit), else nil.
---@param turn DuelTurnRow|nil
---@return string|nil
function DuelView.ItemsRefusal(turn)
    if #DuelView.OwnedItems() == 0 then return "noItems" end
    local team = turn and turn.side and state.session and state.session.state.sides[turn.side]
    if team and team.items >= addon.Duel.ITEMS_PER_FIGHT then return "items" end
    return nil
end

-- The action of battle item `id` for the side that acts; an item that targets a fainted slot takes `slot`, else the
-- first fainted one (so the menu can tell whether it is usable at all).
---@param side "a"|"b"
---@param id string
---@param slot? integer
---@return table
local function itemAction(side, id, slot)
    local entry = addon.DuelMoves.ITEMS[id]
    if entry and entry.target == "fainted" and slot == nil then
        slot = addon.DuelMoves.FaintedSlots(state.session.state.sides[side])[1]
    end
    return { k = "item", id = id, slot = slot }
end

-- The item slots of the Items menu.
local function refreshItems()
    local turn = DuelView.Turn()
    if state.menu ~= "items" or not turn or not turn.mine then return end
    local SetTextureOr = addon.UIHelpers.SetTextureOr
    local owned = DuelView.OwnedItems()
    for index, slot in ipairs(widgets.items) do
        local entry = owned[index]
        slot.itemID, slot.refusal = entry and entry.item.id, nil
        if entry then
            SetTextureOr(slot.icon, entry.item.icon, { 0.6, 0.6, 0.6 }); pcall(slot.icon.SetTexCoord, slot.icon, 0.08, 0.92, 0.08, 0.92)
            slot.count:SetText(tostring(entry.count))
            slot.refusal = addon.Duel.Refusal(state.session.state, turn.side, itemAction(turn.side, entry.item.id))
            slot.icon:SetAlpha(slot.refusal and 0.35 or 1)
            pcall(slot.icon.SetDesaturated, slot.icon, slot.refusal ~= nil)
        end
    end
end

-- The round portraits of the target pick: only a fainted companion can be chosen.
local function refreshTargets()
    local turn = DuelView.Turn()
    if state.menu ~= "target" or not turn or not turn.mine or not state.itemID then return end
    local team = state.session.state.sides[turn.side]
    for index, target in ipairs(widgets.targets) do
        local duelist = team.team[index]
        target.refusal = nil
        if duelist then
            target.portrait.view.Show(duelist.f)
            target.refusal = addon.Duel.Refusal(state.session.state, turn.side, itemAction(turn.side, state.itemID, index))
            local fainted = duelist.hp <= 0
            if fainted then target.portrait.view.Die() elseif target.portrait.view.dead then target.portrait.view.Revive() end
            target:SetAlpha(target.refusal and 0.45 or 1)
            local ring = target.portrait.ring
            if target.refusal then ring:SetVertexColor(0.4, 0.4, 0.4, 0.9) else ring:SetVertexColor(1, 0.82, 0.25, 1) end
            local share = duelist.mhp > 0 and duelist.hp / duelist.mhp or 0
            target.bar:SetWidth(math.max(1, 44 * share)); target.bar:SetColorTexture(share < 0.5 and 1 or 0.3, share > 0.25 and 0.8 or 0.25, 0.15, 1)
        end
    end
end

-- Everything again from the shown state.
function DuelView.Refresh()
    if not widgets.frame or not state.session then return end
    local turn = DuelView.Turn()
    -- after a faint of mine the switch list opens by itself (no Back)
    if turn and turn.mine and turn.need == "replace" and DuelView.CanAct() then state.menu = "switch" end
    if not (turn and turn.mine) and state.menu ~= "main" then state.menu = "main" end
    DuelView.ApplyLayout()
    refreshPlate(state.bottom); refreshPlate(state.top); refreshField()
    refreshTurn(); refreshCards(); refreshItems(); refreshTargets(); refreshSlots()
    local opponent = state.players[state.top] or Format(Text["Side {side}"], { side = state.top == "a" and "A" or "B" })
    widgets.title:SetText(Format(Text["Companion duel against {name}"], { name = opponent }))
end

------------------------------------------------------------------ input

---@param side "a"|"b"
---@param action table
---@return boolean
local function submit(side, action)
    local session = state.session
    if not session then return false end
    local ok, reason = session:Submit(side, action, session.seats[side])
    if not ok then addon.Log.Debug("duel.view", "a duel action was refused", { k = action.k, reason = tostring(reason) }) end
    return ok and true or false
end

-- Opens a menu page ("main", "moves", "items", "switch") when I may act.
---@param menu "main"|"moves"|"items"|"switch"
function DuelView.OpenMenu(menu)
    if menu ~= "main" and not DuelView.CanAct() then return end
    local turn = DuelView.Turn()
    if menu == "main" and turn and turn.need == "replace" and turn.mine then return end
    if menu ~= "main" and menu ~= "switch" and turn.need ~= "choose" then return end
    if menu == "items" and DuelView.ItemsRefusal(turn) then return end
    state.menu, state.itemID = menu, nil
    DuelView.Refresh()
end

-- A move card: the move of the side that acts (nothing when it is refused or I may not act).
---@param id string|nil
---@return boolean
function DuelView.UseMove(id)
    local turn = DuelView.Turn()
    if not id or not DuelView.CanAct() or turn.need ~= "choose" then return false end
    if addon.Duel.Refusal(state.session.state, turn.side, { k = "move", id = id }) then return false end
    state.menu = "main"
    return submit(turn.side, { k = "move", id = id })
end

-- A switch slot: a switch as my choice, the replacement after a faint.
---@param slot integer
---@return boolean
function DuelView.UseSlot(slot)
    local turn = DuelView.Turn()
    if not DuelView.CanAct() then return false end
    local action = { k = turn.need == "replace" and "replace" or "switch", slot = slot }
    if addon.Duel.Refusal(state.session.state, turn.side, action) then return false end
    state.menu = "main"
    return submit(turn.side, action)
end

-- Chooses battle item `id` for `side`. It leaves my inventory when the round has used it: a lost item is kept.
---@param side "a"|"b"
---@param action table
---@return boolean
local function submitItem(side, action)
    state.menu, state.itemID = "main", nil
    state.items[side] = { session = state.session, id = action.id }   -- first: the round may run inside the submit
    if submit(side, action) then return true end
    state.items[side] = nil
    DuelView.Refresh()
    return false
end

-- After a round: the items my sides chose leave the inventory when they were used.
---@param session DuelSessionObject
---@param events table[]
local function takeUsedItems(session, events)
    for side, chosen in pairs(state.items) do
        if chosen.session == session then
            local used = false
            for _, event in ipairs(events) do
                if event.k == "item" and event.s == side and event.id == chosen.id then used = true end
                if event.k == "lost" and event.s == side and event.id == chosen.id then used = false end
            end
            if used then
                local ok, reason = addon.Items.Use(chosen.id, { myName = addon.Utility.Me(), now = addon.Utility.Now(), duel = true })
                if not ok then addon.Log.Debug("duel.view", "a used battle item was not taken from the inventory", { item = chosen.id, reason = tostring(reason) }) end
            end
        end
    end
    state.items = {}
end

-- An item slot: the item for the side that acts; an item that names a fainted companion opens the target pick first.
---@param id string|nil
---@return boolean
function DuelView.UseItem(id)
    local turn = DuelView.Turn()
    if not id or not DuelView.CanAct() or turn.need ~= "choose" then return false end
    if addon.Items.Count(id) < 1 or addon.Store.db.readonly or DuelView.ItemsRefusal(turn) then return false end
    local action = itemAction(turn.side, id)
    if addon.Duel.Refusal(state.session.state, turn.side, action) then return false end
    local entry = addon.DuelMoves.ITEMS[id]
    if entry.target == "fainted" then
        state.menu, state.itemID = "target", id
        DuelView.Refresh()
        return true
    end
    return submitItem(turn.side, action)
end

-- A portrait of the target pick: the waiting item on that companion.
---@param slot integer
---@return boolean
function DuelView.UseTarget(slot)
    local turn = DuelView.Turn()
    local id = state.itemID
    if not id or not DuelView.CanAct() or turn.need ~= "choose" or addon.Items.Count(id) < 1 then return false end
    local action = itemAction(turn.side, id, slot)
    if addon.Duel.Refusal(state.session.state, turn.side, action) then return false end
    return submitItem(turn.side, action)
end

-- The side my "give up" is for: the side of mine that acts, else my first side.
---@return "a"|"b"|nil
local function forfeitSide()
    local turn = DuelView.Turn()
    if turn and turn.mine then return turn.side end
    return state.mySides.a and "a" or state.mySides.b and "b" or nil
end

-- End fight or closing mid-duel: the confirm ("Give up the duel? <name> wins.").
function DuelView.AskForfeit()
    if not state.session or state.session.phase ~= "fighting" or not forfeitSide() or state.modal == "result" then return end
    state.modal = "forfeit"
    local side = forfeitSide()
    widgets.forfeitText:SetText(Format(Text["Give up the duel? {name} wins."],
        { name = state.players[other(side)] or Format(Text["Side {side}"], { side = other(side) == "a" and "A" or "B" }) }))
    DuelView.Refresh()
end

function DuelView.CloseModal()
    if state.modal == "forfeit" then state.modal = nil end
    DuelView.Refresh()
end

-- The confirm's "Give up": the duel is lost.
---@return boolean
function DuelView.Forfeit()
    local side = forfeitSide()
    state.modal = nil
    if not side then DuelView.Refresh() return false end
    return submit(side, { k = "forfeit" })
end

-- The close button: mid-duel it asks to give up; when only watching or after the end it closes.
function DuelView.RequestClose()
    if state.session and state.session.phase == "fighting" and forfeitSide() then DuelView.AskForfeit() return end
    DuelView.Close()
end

-- The frame was hidden. By the world map (the client closes special frames): it comes back as it was while the duel
-- runs. By Escape or a UI reset: mid-duel it comes back with the confirm instead; otherwise it closes.
function DuelView.OnHidden()
    if closing or not state.session then return end
    local session = state.session
    addon.UIHelpers.AfterHide({
        name = "duel", reasons = { map = true },
        wanted = function() return state.session == session and session.phase ~= "ended" end,
        reopen = function() if widgets.frame and not widgets.frame:IsShown() then widgets.frame:Show() end end,
        closed = DuelView.AfterHidden,
    })
end

-- After a hide that was not the map: mid-duel the confirm, else the view closes.
function DuelView.AfterHidden()
    if closing or not state.session then return end
    if state.session.phase == "fighting" and forfeitSide() then
        widgets.frame:Show()
        DuelView.AskForfeit()
        return
    end
    DuelView.Close()
end

-- Closes the view (the duel itself is not changed).
function DuelView.Close()
    state.dismissed = state.session
    state.session, state.current, state.queue, state.modal, state.result, state.resultUntil = nil, nil, {}, nil, nil, nil
    state.menu = "main"
    if widgets.frame then
        closing = true
        widgets.frame:Hide()
        closing = false
    end
end

------------------------------------------------------------------ playback

---@param side "a"|"b"
---@return table actor
local function actorOf(side) return widgets.actors[side == state.bottom and "bottom" or "top"] end

-- The particles a new burst may still use (DUEL_PARTICLE_BUDGET live at most; a burst over it is cut).
---@param now number
---@param wanted integer
---@param duration number
---@return integer
function DuelView.TakeParticles(now, wanted, duration)
    local live, kept = 0, {}
    for _, entry in ipairs(state.particles) do
        if entry.untilTime > now then live = live + entry.count; kept[#kept + 1] = entry end
    end
    state.particles = kept
    local granted = math.max(0, math.min(wanted, Model.DUEL_PARTICLE_BUDGET - live))
    if granted > 0 then kept[#kept + 1] = { untilTime = now + duration, count = granted } end
    return granted
end

local burstNumber = 0

---@param actor table
---@param step table
---@param now number
local function burst(actor, step, now)
    local count = DuelView.TakeParticles(now, step.count or 10, 1.1)
    if count <= 0 then return end
    burstNumber = burstNumber % 8 + 1
    local path
    if step.path == "arrow" then path = (step.gravity or 0) < 0 and DuelView.ICONS.arrowUp or DuelView.ICONS.arrowDown end
    Animate.Burst("duel" .. burstNumber, widgets.effects, actor.container, 0, 0, { count = count, color = step.color,
        speed = step.speed, gravity = step.gravity, spread = step.spread, size = path and 16 or nil, duration = 1.1, path = path })
end

-- The centre of `actor` in the effects frame (from the top left).
---@param actor table
---@return number x, number y
local function centreOf(actor)
    local rects = DuelView.Layout().byName
    local rect, scene = rects[actor.position == "top" and "modelTop" or "modelBottom"], rects.scene
    return (rect.left + rect.right) / 2 - scene.left, (rect.top + rect.bottom) / 2 - scene.top
end

---@param actor table
---@param dx number
---@param dy number
local function offsetActor(actor, dx, dy)
    local home = actor.home or { 0, 0 }
    actor.container:ClearAllPoints()
    actor.container:SetPoint("TOPLEFT", widgets.scene, "TOPLEFT", home[1] + dx, home[2] + dy)
end

---@param actor table
---@param text string
---@param color number[]
local function floatNumber(actor, text, color, big)
    local index = big and 1 or (actor.nextNumber % 2) + 2
    actor.nextNumber = actor.nextNumber + 1
    Animate.FloatText("duel" .. actor.position .. index, actor.numbers[index], actor.container, (index - 2) * 14, 20, text, color, 46, 1.2)
end

---@param side "a"|"b"
---@param fields table<string, boolean> duelist fields to copy from `source`
---@param source DuelState
local function copyActive(side, fields, source)
    local shownTeam, sourceTeam = state.shown.sides[side], source.sides[side]
    local shown, from = shownTeam.team[shownTeam.active], sourceTeam.team[shownTeam.active]
    if not (shown and from) then return end
    for field in pairs(fields) do shown[field] = copy(from[field]) end
end

-- Shows the side's active companion on its model (and its type icon until the model is drawn).
---@param side "a"|"b"
local function showActive(side)
    local actor = actorOf(side)
    local team = state.shown.sides[side]
    local duelist = team.team[team.active]
    actor.view.SetFallbackIcon(ModelView.TypeIcon(duelist.f))
    actor.view.Show(duelist.f)
    if duelist.hp <= 0 then actor.view.Die() elseif actor.view.dead then actor.view.Revive() else actor.view.Idle("duel") end
    actor.slot = team.active
end

-- After an action: each side's model shows its active companion, in place and visible (a switch whose slide was cut
-- short, a replacement, a missed step).
local function syncActors()
    for _, side in ipairs({ "a", "b" }) do
        local actor = actorOf(side)
        if actor.slot ~= state.shown.sides[side].active then showActive(side) end
        offsetActor(actor, 0, 0)
        actor.container:SetAlpha(1)
        if not Animate.IsTweening("duelSpin" .. actor.position) then actor.view.Face(actor.facing) end
    end
end

-- Runs one step of an effect plan.
---@param step DuelPlanStep
---@param event table
---@param item table the queued action ({ events, state })
---@param now number
function DuelView.RunStep(step, event, item, now)
    local side
    if step.who == "user" then side = event.s
    elseif step.who == "target" then side = event.t or (event.s and other(event.s)) end
    local kind = step.kind
    if kind == "flash" then
        widgets.flash:SetVertexColor(step.color[1], step.color[2], step.color[3])
        Animate.Flash("duelFlash", widgets.flash, 0.35, 0.4)
        return
    elseif kind == "edge" then
        widgets.edge:SetVertexColor(step.color[1], step.color[2], step.color[3])
        Animate.Flash("duelEdge", widgets.edge, 0.8, 1.2)
        return
    elseif kind == "result" then
        return
    elseif kind == "field" then
        state.shown.field = copy(item.state.field)
        refreshField()
        return
    end
    if side ~= "a" and side ~= "b" then return end
    local team = state.shown.sides[side]
    -- a heal or revive of a companion that waits on the bench (a slide in names the slot that comes in)
    local onBench = step.slot ~= nil and step.slot ~= team.active and kind ~= "slideIn"
    local actor = actorOf(side)
    if kind == "health" then
        local duelist = team.team[step.slot or team.active]
        if duelist and step.hp then duelist.hp = step.hp end
        refreshPlate(side)
    elseif kind == "team" then
        local source = item.state.sides[side]
        for index, duelist in ipairs(team.team) do
            local from = source.team[index]
            if from then duelist.hp, duelist.fainted = from.hp, from.fainted end
        end
        refreshPlate(side)
    elseif kind == "caption" then
        addon.UI.Widgets.FitText(widgets.caption, Model.DuelEventText(event, item.state, state.players))
    elseif kind == "stages" then
        copyActive(side, { stages = true, block = true, status = true, cd = true }, item.state)
        team.waits = copy(item.state.sides[side].waits)
        refreshPlate(side)
    elseif onBench then
        return   -- a heal or revive of a companion that waits: only its numbers change (above)
    elseif kind == "pose" then
        actor.view.Play(step.pose, { restart = true, back = 0.9 })
    elseif kind == "spin" then
        local duration = step.duration or 0.35
        Animate.Tween("duelSpin" .. actor.position, duration, function(elapsed)
            actor.view.Face(actor.facing + 2 * math.pi * math.min(1, elapsed / duration))
        end, function() actor.view.Face(actor.facing) end)
    elseif kind == "icon" then
        addon.UIHelpers.SetTextureOr(actor.popup.icon, step.icon, { 0.6, 0.6, 0.6 })
        pcall(actor.popup.icon.SetTexCoord, actor.popup.icon, 0.08, 0.92, 0.08, 0.92)
        actor.popup:SetAlpha(1); actor.popup:Show()
        Animate.Pulse(actor.popup, 1.35, 0.3)
        Animate.Tween("duelPopup" .. actor.position, 0.9, function(elapsed)
            actor.popup:SetAlpha(elapsed < 0.6 and 1 or math.max(0, 1 - (elapsed - 0.6) / 0.3))
        end, function() actor.popup:Hide() end)
    elseif kind == "burst" then
        burst(actor, step, now)
    elseif kind == "stars" then
        burst(actor, { count = 6, color = step.color, speed = 30, gravity = 0 }, now)
    elseif kind == "ring" then
        Animate.Ring("duel" .. actor.position, widgets.effects, actor.container, step.from or 20, step.to or 90, step.color, 0.5)
    elseif kind == "glow" then
        actor.glow:SetVertexColor(step.color[1], step.color[2], step.color[3])
        Animate.Glow(actor.glow, 1)
    elseif kind == "shake" then
        Animate.Shake(actor.container, step.pixels or 3, 6)
    elseif kind == "clash" then
        Animate.Clash("duel" .. actor.position, actor.container)
    elseif kind == "number" then
        floatNumber(actor, step.text, step.color, step.big)
    elseif kind == "float" then
        floatNumber(actor, step.text, step.color, false)
    elseif kind == "die" then
        actor.view.Die()
    elseif kind == "revive" then
        actor.view.Revive()
    elseif kind == "lunge" then
        local target = actorOf(other(side))
        local fromX, fromY = centreOf(actor)
        local toX, toY = centreOf(target)
        local length = math.max(1, math.sqrt((toX - fromX) ^ 2 + (toY - fromY) ^ 2))
        local dx, dy = (toX - fromX) / length * (step.pixels or 20), -(toY - fromY) / length * (step.pixels or 20)
        Animate.Tween("duelLunge" .. actor.position, step.duration or 0.3, function(elapsed)
            local share = math.sin(math.pi * math.min(1, elapsed / (step.duration or 0.3)))
            offsetActor(actor, dx * share, dy * share)
        end, function() offsetActor(actor, 0, 0) end)
    elseif kind == "projectile" or kind == "trail" then
        local target = actorOf(other(side))
        local fromX, fromY = centreOf(actor)
        local toX, toY = centreOf(target)
        local duration = step.duration or 0.3
        local projectile = widgets.projectile
        if kind == "projectile" then
            projectile:SetVertexColor(step.color[1], step.color[2], step.color[3])
            projectile:SetSize(step.size or 16, step.size or 16)
        end
        local trails, budget = 0, step.count or 0
        Animate.Tween("duel" .. kind, duration, function(elapsed)
            local share = math.min(1, elapsed / duration)
            local x, y = fromX + (toX - fromX) * share, fromY + (toY - fromY) * share
            if kind == "projectile" then
                projectile:ClearAllPoints(); projectile:SetPoint("CENTER", widgets.effects, "TOPLEFT", x, -y); projectile:Show()
            elseif trails < 3 and share >= trails / 3 then
                trails = trails + 1
                local count = DuelView.TakeParticles(clock(), math.ceil(budget / 3), 0.5)
                if count > 0 then
                    burstNumber = burstNumber % 8 + 1
                    local centreX, centreY = centreOf(actor)
                    Animate.Burst("duel" .. burstNumber, widgets.effects, actor.container, x - centreX, -(y - centreY),
                        { count = count, color = step.color, speed = 30, gravity = 0, size = 8, duration = 0.5 })
                end
            end
        end, function() if kind == "projectile" then projectile:Hide() end end)
    elseif kind == "slideOut" or kind == "slideIn" then
        local away = actor.position == "bottom" and -70 or 70
        local duration = step.duration or 0.35
        if kind == "slideIn" then
            local source = item.state.sides[side]
            team.active = step.slot or source.active
            showActive(side)
            refreshPlate(side)
            local line = Model.DuelEventText(event, item.state, state.players)
            widgets.caption:SetText(line)
        end
        Animate.Tween("duelSlide" .. actor.position, duration, function(elapsed)
            local share = math.min(1, elapsed / duration)
            local out = kind == "slideOut" and share or 1 - share
            offsetActor(actor, away * out, 0)
            actor.container:SetAlpha(1 - out)
        end, function()
            offsetActor(actor, kind == "slideOut" and away or 0, 0)
            actor.container:SetAlpha(kind == "slideOut" and 0 or 1)
        end)
    end
end

-- Queues one accepted action's events (the view plays them in order; nothing is dropped). A round is queued in its
-- parts, so each turn plays with the state right after it and not with the end of the round.
---@param events table[]
---@param after DuelState the session's state after the action
---@param parts? { last: integer, state: DuelState }[]
function DuelView.Enqueue(events, after, parts)
    events = events or {}
    local next = 1
    local function queue(last, stateThen)
        local item = { events = {}, state = copy(stateThen) }
        for index = next, last do item.events[#item.events + 1] = events[index] end
        next = last + 1
        item.contexts = Model.DuelPlanContexts(item.events, item.state, DuelView.Reduced())
        state.queue[#state.queue + 1] = item
    end
    for _, part in ipairs(parts or {}) do if part.last >= next then queue(part.last, part.state) end end
    if next <= #events or not parts or #parts == 0 then queue(#events, after)
    else state.queue[#state.queue].state = copy(after) end   -- the last part ends with the whole action
end

---@param item table
---@param index integer
---@param now number
local function beginEvent(item, index, now)
    local event = item.events[index]
    local plan = Model.DuelEffectPlan(event, item.contexts[index])
    state.current = { item = item, index = index, started = now, plan = plan, step = 1 }
    addon.AzeCaught.Journal("INFORMATION", "duel", Model.DuelEventText(event, item.state, state.players), { k = tostring(event.k) })
end

-- Advances the playback, the end and the ring; the frame's OnUpdate calls it with the clock.
---@param now number
function DuelView.Update(now)
    if not state.session then return end
    local changed = false
    for _ = 1, 64 do   -- a few instant events (and empty actions) in one frame
        local current = state.current
        if not current then
            local item = table.remove(state.queue, 1)
            if not item then break end
            changed = true
            if #item.events == 0 then
                state.shown = copy(item.state)
                syncActors()
            else
                beginEvent(item, 1, now)
            end
        else
            local elapsed = now - current.started
            local steps = current.plan.steps
            while current.step <= #steps and steps[current.step].at <= elapsed do
                DuelView.RunStep(steps[current.step], current.item.events[current.index], current.item, now)
                current.step = current.step + 1
            end
            if elapsed < current.plan.duration then break end
            if current.index < #current.item.events then
                beginEvent(current.item, current.index + 1, current.started + current.plan.duration)
            else
                state.shown = copy(current.item.state)
                state.current = nil
                syncActors()
                changed = true
            end
        end
    end
    if changed then DuelView.Refresh() end
    DuelView.UpdateEnd(now)
    DuelView.UpdateRing(now)
end

-- A won duel: a gold shockwave and confetti around the result, and sparkles over my winning creature (within the
-- particle budget). Visual only.
---@param now number
function DuelView.Celebrate(now)
    local count = DuelView.TakeParticles(now, 40, 1.4)
    if count <= 0 then return end
    Animate.Ring("duelWin", widgets.effects, widgets.resultIcon, 24, 220, { 1, 0.82, 0.2 }, 0.8)
    Animate.Burst("duelWin", widgets.effects, widgets.resultIcon, 0, 0,
        { count = math.ceil(count * 0.6), color = { 1, 0.82, 0.2 }, speed = 200, gravity = 220, size = 15, duration = 1.4 })
    local actor = actorOf(state.bottom)
    if actor and actor.container then
        Animate.Burst("duelWinActor", widgets.effects, actor.container, 0, 10,
            { count = math.floor(count * 0.4), color = { 0.45, 1, 0.45 }, speed = 120, gravity = 140, size = 11, duration = 1.1 })
    end
end

-- After the last event of an ended duel: the result for RESULT_SECONDS, the winner cheers, then the frame closes.
---@param now number
function DuelView.UpdateEnd(now)
    local session = state.session
    if not session or session.phase ~= "ended" or state.current or #state.queue > 0 then return end
    if not state.result then
        state.result = Model.DuelEnd(session.winner, session.why, state.bottom)
        state.resultUntil = now + DuelView.RESULT_SECONDS
        state.modal = "result"
        state.menu = "main"
        local result = state.result
        addon.UIHelpers.SetTextureOr(widgets.resultIcon, DuelView.ICONS[result.kind], { 1, 0.82, 0.25 })
        pcall(widgets.resultIcon.SetDesaturated, widgets.resultIcon, result.kind == "cancelled")
        widgets.resultWord:SetText(result.word)
        widgets.resultReason:SetText(result.reason or "")
        if session.winner == "a" or session.winner == "b" then actorOf(session.winner).view.Emote("pet", "win") end
        addon.AzeCaught.Journal("INFORMATION", "duel", result.word .. (result.reason and (" " .. result.reason) or ""),
            { winner = tostring(session.winner), why = tostring(session.why) })
        DuelView.Refresh()
        Animate.Pulse(widgets.resultIcon, 1.3, 0.4)
        if result.kind == "victory" then DuelView.Celebrate(now) end
        return
    end
    if state.resultUntil and now >= state.resultUntil then DuelView.Close() end
end

-- The ring: the seconds of the side that acts, red and ticking in the last 10 s of my choice.
---@param now number
function DuelView.UpdateRing(now)
    local session = state.session
    local ring = widgets.ring
    local turn = DuelView.Turn()
    if not turn or not turn.side or session.phase ~= "fighting" then
        ring.seconds:SetText(""); ring.icon:SetVertexColor(0.5, 0.5, 0.5)
        return
    end
    local left = session:SecondsLeft(turn.side, addon.Utility.Now())
    local seconds = left and math.ceil(left) or nil
    ring.seconds:SetText(seconds and tostring(seconds) or "")
    local low = Model.DuelRingState(left) == "low"
    if low then ring.seconds:SetTextColor(1, 0.25, 0.2); ring.icon:SetVertexColor(1, 0.35, 0.3)
    else ring.seconds:SetTextColor(1, 1, 1); ring.icon:SetVertexColor(1, 1, 1) end
    local paused = DuelView.IsPaused()
    local key = turn.side .. (session.state and session.state.round or 0) .. turn.need .. (paused and ":paused" or "")
    if ring.cooldown and ring.key ~= key then
        ring.key = key
        local total = addon.DuelSession.TIMERS[turn.need] or 60
        if paused then   -- the swirl stands with the timer: shown again with the seconds left when the pause ends
            pcall(ring.cooldown.SetCooldown, ring.cooldown, 0, 0)
        else
            pcall(ring.cooldown.SetCooldown, ring.cooldown, now - (total - (left or total)), total)
        end
    end
    if low and turn.mine and seconds and seconds ~= state.lastSecond then
        state.lastSecond = seconds
        addon.Api.PlaySoundNamed(DuelView.TICK_SOUNDS)
    end
end

------------------------------------------------------------------ open

-- Opens the view on a duel whose fight just started.
---@param session DuelSessionObject
function DuelView.Open(session)
    DuelView.Build()
    state.session, state.dismissed = session, nil
    state.mySides = copy(Duels.mySides)
    state.bottom = Model.DuelBottomSide(state.mySides)
    state.top = other(state.bottom)
    state.players = {}
    for _, side in ipairs({ "a", "b" }) do
        if not state.mySides[side] then state.players[side] = addon.DuelPick.OpponentName(session, other(side)) end
    end
    state.shown = copy(session.state)
    state.queue, state.current, state.modal, state.result, state.resultUntil, state.menu = {}, nil, nil, nil, nil, "main"
    state.particles, state.lastSecond, state.items = {}, nil, {}
    widgets.frame:Show()
    widgets.caption:SetText("")
    for _, side in ipairs({ "a", "b" }) do showActive(side) end
    DuelView.Refresh()
    DuelView.PlayIntro()
    addon.Log.Information("duel.view", "the duel view opened", { id = session.id, bottom = state.bottom })
end

-- Both companions slide in from their side, then the opponent's and my "sends out" lines; input waits meanwhile.
function DuelView.PlayIntro()
    local intro = { events = {}, state = copy(state.shown), contexts = {} }
    intro.events[1] = { k = "enter", s = state.top, slot = state.shown.sides[state.top].active }
    intro.events[2] = { k = "enter", s = state.bottom, slot = state.shown.sides[state.bottom].active }
    intro.contexts = Model.DuelPlanContexts(intro.events, intro.state, DuelView.Reduced())
    for _, actor in pairs(widgets.actors) do actor.container:SetAlpha(0) end
    table.insert(state.queue, 1, intro)
end

addon.Events.On("DUEL_CHANGED", function(session)
    if session ~= Duels.session then return end
    if session.phase == "fighting" and state.session ~= session and state.dismissed ~= session and session.state then
        addon.Log.Protected("duel.view.open", "opening the duel view failed", DuelView.Open, session)
    elseif state.session == session then
        DuelView.Refresh()
    end
end)

addon.Events.On("DUEL_ACTION", function(session, side, action, events)
    if events then takeUsedItems(session, events) end
    if session ~= state.session or not session.state then return end
    if not events then DuelView.Refresh() return end   -- a choice was made: nothing to play yet
    DuelView.Enqueue(events, session.state, session.parts)
end)

-- my seat's fight prompts: the view reads the needs itself
local function onPrompt(session) if session == state.session then DuelView.Refresh() end end
Duels.AddPromptHandler("choose", onPrompt)
Duels.AddPromptHandler("replace", onPrompt)
