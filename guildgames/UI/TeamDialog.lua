local addonName, addon = ...

-- The team picker of an arena fight, for a request and for an accept: a modal over the arena view. The opponent's team
-- (when known: accepting) is shown at the top as a carousel, one fighter at a time (round portrait with its model, its
-- level, ability, stats and buffs; the arrows go through the three in fighting order), my three slots below it, then my
-- whole roster to pick from (a click puts a companion into the next free slot, a click on a slot empties it), and my
-- wager in gold next to Confirm. With both teams known it shows my win chance for the current pick. Confirm hands the
-- uids in fighting order and the wager in copper to the caller's action.
-- Duel mode (request.mode "duel", a companion duel's pick): up to six slots in two rows of three (pick order = fighting
-- order, a click on a slot empties it), no carousels, no wager, no chance. The opponent's team stays hidden: six dots
-- fill with their pick count, an hourglass while I wait for them, a tick once they confirmed; a ring counts down my
-- pick time. Confirm locks the slots and the dialog stays open until the caller closes it. It can live in another
-- window than the arena view (request.host).
local TeamDialog = {}
addon.TeamDialog = TeamDialog

local Text, Format = addon.Text, addon.Locale.Format
local widgets = {}
TeamDialog.widgets = widgets

---@class TeamDialogRequest
---@field opponent? string the opponent's name (escaped short form)
---@field opponentTeam? Fighter[] their team when it is known
---@field fightID? string the fight's id (the win chance uses its seed)
---@field mySide? "a"|"b" which side of the fight my team is on (default "b")
---@field confirmText? string
---@field wager? integer copper the wager box starts with; nil: no wager box
---@field onConfirm fun(uids: string[], wager: integer|nil): boolean|nil, string|nil the action; a refusal reason keeps the dialog open
---@field hideBehind? table a page hidden while the dialog is open (shown again on close)
---@field mode? "arena"|"duel" default "arena"
---@field slots? integer how many companions at most (default Arena.TEAM_SIZE)
---@field minimum? integer how many at least (default: slots)
---@field host? table the frame the dialog fills (default: the arena view's frame it was built into)
---@field title? string duel mode: the title line
---@field sideBadge? string duel mode: "A" or "B" next to the title (one player playing both sides), nil: none
---@field opponentStatus? fun(): integer, boolean duel mode: their pick count and whether they confirmed
---@field secondsLeft? fun(): number|nil duel mode: my pick time left (nil: not running)
---@field stayOpen? boolean a confirmed team locks the slots instead of closing the dialog
---@field onPicks? fun(picks: string[]) after every change of my picks
---@field onCancel? fun() the cancel icon (before the dialog closes)
---@field refusalText? fun(reason: string): string the line for a refusal (default ArenaView.RefusalText)
---@field wounds? boolean an NPC duel: rows show health, fainted companions cannot be picked

---@class TeamDialogState
---@field request TeamDialogRequest|nil
---@field picks string[] the uids in the slots (fighting order)
---@field locked boolean the team is confirmed and waits (duel mode)
TeamDialog.state = { request = nil, picks = {}, shown = 1, locked = false }

local TEXTURES = "Interface\\AddOns\\" .. addonName .. "\\UI\\Textures\\"
local DISC_TEXTURE = TEXTURES .. "Disc"


---@param list table
---@return table row
local function createRosterRow(list)
    local Widgets = addon.UI.Widgets
    local row = CreateFrame("Button", nil, list)
    row.hover = row:CreateTexture(nil, "BACKGROUND"); row.hover:SetAllPoints(); row.hover:SetColorTexture(1, 1, 1, 0.07); row.hover:Hide()
    row.picked = row:CreateTexture(nil, "BACKGROUND", nil, 1); row.picked:SetAllPoints(); row.picked:SetColorTexture(1, 0.8, 0.2, 0.18); row.picked:Hide()
    row.slot = Widgets.CreateFontString(row, "GameFontNormal", "CENTER"); row.slot:SetPoint("LEFT", 2, 0); row.slot:SetWidth(14)
    row.name = Widgets.CreateFontString(row, "GameFontHighlightSmall", "LEFT"); row.name:SetPoint("LEFT", 18, 0); row.name:SetWidth(120)
    row.info = Widgets.CreateFontString(row, "GameFontHighlightSmall", "RIGHT"); row.info:SetPoint("RIGHT", -2, 0); row.info:SetWidth(130)
    -- the companion's health under its name in an NPC duel's pick (hidden at full health and in other fights)
    row.health = Widgets.CreateHealthBar(row, 2); row.health:SetPoint("BOTTOMLEFT", 18, 1); row.health:SetWidth(120)
    row:SetScript("OnEnter", function(self)
        self.hover:Show()
        local companion = self.entry and addon.AzeCaught.Companion(self.entry.uid)
        if companion and GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            addon.AzeCaughtPanel.ShowCompanionTooltip(GameTooltip, companion)
        end
    end)
    row:SetScript("OnLeave", function(self) self.hover:Hide(); if GameTooltip then GameTooltip:Hide() end end)
    row:SetScript("OnClick", function(self) if self.entry then TeamDialog.Toggle(self.entry.uid) end end)
    return row
end

---@param row table
---@param entry table { uid, fighter }
local function fillRosterRow(row, entry)
    local slot
    for index, uid in ipairs(TeamDialog.state.picks) do if uid == entry.uid then slot = index end end
    row.picked:SetShown(slot ~= nil)
    row.slot:SetText(slot and ("|cffffd100" .. slot .. "|r") or "")
    local fighter = entry.fighter
    local request = TeamDialog.state.request
    local health = request and request.wounds and addon.Model.HealthView(addon.AzeCaught.Companion(entry.uid)) or nil
    row.health:SetHealth(health)
    local fainted = health ~= nil and health.state == "fainted"
    row:SetAlpha(fainted and 0.55 or 1)
    addon.UI.Widgets.FitText(row.name, (fainted and (addon.Model.FAINTED_BADGE .. " |cff999999") or "")
        .. addon.Utility.Escape(addon.AzeCaught.ShownName(fighter)) .. (fainted and "|r" or "") .. (entry.active and " |cff66ff66*|r" or ""), 0.8)
    addon.UI.Widgets.FitText(row.info, ("|cffffd060%s|r %d/%d/%d/%d"):format(Format(Text["DLvl {n}"], { n = addon.Arena.DuelLevel(fighter) }),
        fighter.atk, fighter.def, fighter.spd, fighter.vit), 0.8)
end

-- The tooltip title of a fighter (mine or a peer's): the nickname when it has one, then its species from the NPC id.
---@param tooltip table
---@param fighter Fighter
function TeamDialog.AddFighterName(tooltip, fighter)
    local AzeCaught, Escape = addon.AzeCaught, addon.Utility.Escape
    tooltip:SetText(Escape(AzeCaught.ShownName(fighter)), 1, 0.82, 0)
    if AzeCaught.HasNickname(fighter) then tooltip:AddLine(Escape(AzeCaught.SpeciesName(fighter)), 0.85, 0.85, 0.85) end
end

local CARD_PORTRAIT = 58
local GOLD_ICON = "Interface\\MoneyFrame\\UI-GoldIcon"
local BET_MARK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local CARD_TEXT_HEIGHT = 2 + 3 + 14 + 1 + 24 + 3 + 18   -- under the portrait: name, level line (two lines), name plate

---@class TeamCardOptions
---@field width? number default 140
---@field portrait? number default 58
---@field height? number default: the portrait plus room for the name, the level line and the name plate
---@field onStep? fun(card: table, step: integer) the arrows and the mouse wheel (default: the card's own team)

-- One team's carousel: a round portrait with its model, < > through the three in fighting order (also the mouse
-- wheel), "2/3", the fighter's name and level line, and the player's name on a plate below. Hover: the full stats.
-- Used by the team picker and by the Fights page (the selected fight). The caller anchors it.
---@param parent table
---@param side "left"|"right" left: the challenger (red), right: the challenged player (blue)
---@param options? TeamCardOptions
---@return table card
function TeamDialog.BuildCard(parent, side, options)
    options = options or {}
    local Widgets = addon.UI.Widgets
    local width, size = options.width or 140, options.portrait or 58
    local card = CreateFrame("Frame", nil, parent)
    card:SetSize(width, options.height or (size + CARD_TEXT_HEIGHT))
    card.side = side
    card:Show()
    local function step(delta)
        if options.onStep then options.onStep(card, delta) else TeamDialog.FillCard(card, card.team, (card.shown or 1) + delta, card.note, card.playerName) end
    end
    card:EnableMouse(true); card:EnableMouseWheel(true)
    card:SetScript("OnMouseWheel", function(_, delta) step(delta > 0 and -1 or 1) end)
    card:SetScript("OnEnter", function(self)
        if not GameTooltip or not self.fighter then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        TeamDialog.AddFighterName(GameTooltip, self.fighter)
        addon.UIHelpers.AddLevelLines(GameTooltip, self.fighter)
        GameTooltip:AddLine(TeamDialog.CardText(self.fighter), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    card:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    local round = addon.PetView.Portrait(card, size, { area = "team" })
    local portrait = round.frame
    portrait:SetPoint("TOP", 0, -2)
    card.ring, card.view = round.ring, round.view
    card.model = card.view.frame
    card.previous = Widgets.CreateButton(card, "<", 12, 16, function() step(-1) end)
    card.previous:SetPoint("RIGHT", portrait, "LEFT", -6, 0)
    card.next = Widgets.CreateButton(card, ">", 12, 16, function() step(1) end)
    card.next:SetPoint("LEFT", portrait, "RIGHT", 6, 0)
    card.index = Widgets.CreateFontString(card, "GameFontDisableSmall", side == "left" and "LEFT" or "RIGHT")
    card.index:SetPoint(side == "left" and "TOPLEFT" or "TOPRIGHT", 0, -2); card.index:SetWidth(30)
    card.fighterName = Widgets.CreateFontString(card, "GameFontNormal", "CENTER")
    card.fighterName:SetPoint("TOP", portrait, "BOTTOM", 0, -3); card.fighterName:SetWidth(width); card.fighterName:SetHeight(14)
    card.fighterInfo = Widgets.CreateFontString(card, "GameFontHighlightSmall", "CENTER")
    card.fighterInfo:SetPoint("TOP", card.fighterName, "BOTTOM", 0, -1); card.fighterInfo:SetWidth(width)
    card.fighterInfo:SetHeight(24); card.fighterInfo:SetJustifyV("TOP")
    -- the player's name on a plate in the side's colour, its own frame above the rest
    local plate = CreateFrame("Frame", nil, card)
    plate:SetPoint("TOPLEFT", card.fighterInfo, "BOTTOMLEFT", 0, -3); plate:SetPoint("TOPRIGHT", card.fighterInfo, "BOTTOMRIGHT", 0, -3)
    plate:SetHeight(18)   -- under the level line (never over it)
    plate:SetFrameLevel(card:GetFrameLevel() + 5)
    card.plateColor = plate:CreateTexture(nil, "BACKGROUND"); card.plateColor:SetAllPoints()
    card.player = Widgets.CreateFontString(plate, "GameFontNormal", "CENTER")
    card.player:SetPoint("CENTER", 0, 0); card.player:SetWidth(width - 8)
    card.plate = plate
    -- the gold on this side (Fights page only): a coin and the amount on top of the plate, at its end toward the
    -- middle; a tick when my bet is on this side; hover says what it is (TeamDialog.SetCardGold)
    local gold = CreateFrame("Frame", nil, card)
    gold:SetSize(78, 16)
    gold:SetPoint(side == "left" and "BOTTOMRIGHT" or "BOTTOMLEFT", plate, side == "left" and "TOPRIGHT" or "TOPLEFT", 0, -5)
    gold:SetFrameLevel(plate:GetFrameLevel() + 3)
    gold:EnableMouse(true)
    gold.icon = gold:CreateTexture(nil, "ARTWORK"); gold.icon:SetSize(14, 14)
    gold.icon:SetPoint(side == "left" and "RIGHT" or "LEFT", side == "left" and -2 or 2, 0)
    addon.UIHelpers.SetTextureOr(gold.icon, GOLD_ICON, { 1, 0.82, 0.2 })
    gold.text = Widgets.CreateFontString(gold, "GameFontNormalSmall", side == "left" and "RIGHT" or "LEFT")
    gold.text:SetPoint(side == "left" and "RIGHT" or "LEFT", gold.icon, side == "left" and "LEFT" or "RIGHT", side == "left" and -2 or 2, 0)
    gold.text:SetWidth(46)
    gold.mark = gold:CreateTexture(nil, "OVERLAY"); gold.mark:SetSize(12, 12)
    gold.mark:SetPoint(side == "left" and "LEFT" or "RIGHT", side == "left" and 2 or -2, 0)
    addon.UIHelpers.SetTextureOr(gold.mark, BET_MARK, { 0.3, 0.9, 0.3 })
    gold:SetScript("OnEnter", function(self)
        if not GameTooltip or not self.tip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        for index, line in ipairs(self.tip) do
            if index == 1 then GameTooltip:SetText(line, 1, 0.82, 0) else GameTooltip:AddLine(line, 1, 1, 1, true) end
        end
        GameTooltip:Show()
    end)
    gold:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    gold:Hide()
    card.gold = gold
    return card
end

-- `copper` as a plain gold number for the badge (the coin next to it is the unit): "12", "2.5", "0.15".
---@param copper integer
---@return string
function TeamDialog.GoldNumber(copper)
    local text = ("%.2f"):format(math.floor(copper / 100) / 100)
    return (text:gsub("%.?0+$", ""))
end

-- The gold badge of a card:`amount` copper with the hover lines `tip` (the first is the title), a tick when `mine`
-- (my bet is on this side); nil hides it.
---@param card table
---@param amount integer|nil
---@param tip? string[]
---@param mine? boolean
function TeamDialog.SetCardGold(card, amount, tip, mine)
    local gold = card.gold
    if not amount then gold:Hide() return end
    gold.text:SetText(TeamDialog.GoldNumber(amount))
    gold.mark:SetAlpha(mine and 1 or 0)
    gold.tip = tip
    gold:Show()
end
local buildCard = TeamDialog.BuildCard

-- The side colours, like two corners of a ring: the challenger red (left), the challenged player blue (right); on the
-- plate, the name and the portrait ring. The Fights page uses the same two (ArenaView.SideName).
local SIDE_COLOR = { left = { 0.85, 0.18, 0.15 }, right = { 0.2, 0.45, 0.95 } }
TeamDialog.SIDE_COLOR = SIDE_COLOR

-- Shows fighter `shown` of `team` (wraps; nil or empty: the note) on a card under `player`. Returns the slot shown.
---@param card table
---@param team Fighter[]|nil
---@param shown integer|nil
---@param note string shown instead of a fighter
---@param player string the player's name (escaped)
---@return integer|nil
function TeamDialog.FillCard(card, team, shown, note, player)
    card.team, card.note, card.playerName = team, note, player
    local color = SIDE_COLOR[card.side]
    card.plateColor:SetColorTexture(color[1] * 0.55, color[2] * 0.55, color[3] * 0.55, 0.95)
    card.ring:SetVertexColor(color[1], color[2], color[3], 1)
    card.player:SetText(("|cff%02x%02x%02x%s|r"):format(math.floor(math.min(1, color[1] + 0.35) * 255),
        math.floor(math.min(1, color[2] + 0.35) * 255), math.floor(math.min(1, color[3] + 0.35) * 255), player))
    local count = team and #team or 0
    card.previous:SetShown(count > 1); card.next:SetShown(count > 1)
    if count == 0 then
        card.fighter, card.shown = nil, nil
        card.index:SetText(""); card.fighterName:SetText(""); card.fighterInfo:SetText("|cff999999" .. note .. "|r")
        if card.shownFighter ~= false then
            card.shownFighter = false
            card.view.Show(nil)
        end
        return nil
    end
    shown = ((type(shown) == "number" and shown or 1) - 1) % count + 1
    local fighter = team[shown]
    card.fighter, card.shown = fighter, shown
    card.index:SetText(shown .. "/" .. count)
    addon.UI.Widgets.FitText(card.fighterName, "|cffffd100" .. shown .. ".|r " .. addon.Utility.Escape(addon.AzeCaught.ShownName(fighter)), 0.7)
    local buffs = addon.ArenaView.BuffIcons(fighter.bf)
    card.fighterInfo:SetText(("|cff999999%s · %s|r"):format(Format(Text["DLvl {n}"], { n = addon.Arena.DuelLevel(fighter) }),
        addon.ArenaView.ABILITY_NAME[fighter.ab] or fighter.ab)
        .. (buffs ~= "" and (" " .. buffs) or ""))
    if card.shownFighter ~= fighter then
        card.shownFighter = fighter
        card.view.Show({ npc = fighter.npc, disp = fighter.disp })
        card.view.Face(card.side == "left" and 0.6 or -0.6)   -- the two face each other
    end
    return shown
end

TeamDialog.WIDTH, TeamDialog.HEIGHT = 300, 376
TeamDialog.DUEL_ROWS = 8
TeamDialog.WAIT_ICON = "Interface\\RaidFrame\\ReadyCheck-Waiting"
TeamDialog.READY_ICON = "Interface\\RaidFrame\\ReadyCheck-Ready"

---@param request TeamDialogRequest|nil
---@return boolean
local function isDuel(request) return request ~= nil and request.mode == "duel" end

-- How many companions a request takes at most and at least.
---@param request TeamDialogRequest|nil
---@return integer slots
---@return integer minimum
function TeamDialog.Limits(request)
    local slots = request and request.slots or addon.Arena.TEAM_SIZE
    return slots, request and request.minimum or slots
end

-- Every part of the dialog for `request` (pixels from its top left, y down; docs/ui-rules.md). Arena mode: the two
-- carousels with VS on the gap between their arrows (`versusGap`: the left card's last arrow pixel, the right card's
-- first), the roster, the chance and error lines, the wager, ✓ and ✗. Duel mode: the title (and the A/B badge), the
-- countdown ring, the opponent's name, six dots and the hourglass/tick, my slots in rows of three, the roster, the
-- error line, ✓ and ✗.
---@param request TeamDialogRequest|nil
---@return { width: number, height: number, rects: table[], versusGap?: number[] }
function TeamDialog.Layout(request)
    local rowHeight = addon.UI.Widgets.ROW_HEIGHT or 20
    local rects = {}
    local function add(name, left, top, right, bottom, layer)
        rects[#rects + 1] = { name = name, layer = layer or "panel", left = left, top = top, right = right, bottom = bottom }
    end
    local buttonTop = TeamDialog.HEIGHT - 30
    if not isDuel(request) then
        local cardHeight = CARD_PORTRAIT + CARD_TEXT_HEIGHT
        add("cardLeft", 6, 8, 146, 8 + cardHeight); add("cardRight", 154, 8, 294, 8 + cardHeight)
        local versusTop = 8 + 2 + CARD_PORTRAIT / 2 - 11
        add("versus", 136, versusTop, 164, versusTop + 22, "versus")
        local listTop = 136
        local listBottom = listTop + rowHeight * 9
        add("list", 4, listTop, 296, listBottom)
        add("chance", 5, listBottom + 2, 295, listBottom + 14); add("error", 5, listBottom + 16, 295, listBottom + 28)
        add("wager", 8, buttonTop, 84, buttonTop + 24)
        add("confirm", 236, buttonTop, 260, buttonTop + 24); add("cancel", 268, buttonTop, 292, buttonTop + 24)
        -- each card is 140 wide with its portrait in the middle and a 12 px arrow 6 px beside it: the space from the
        -- card's inner edge to that arrow is free
        local free = (140 - CARD_PORTRAIT) / 2 - 6 - 12
        return { width = TeamDialog.WIDTH, height = TeamDialog.HEIGHT, rects = rects, versusGap = { 146 - free, 154 + free } }
    end
    local slots = math.min(TeamDialog.Limits(request), addon.Duel.TEAM_LIMIT)
    add("title", 8, 8, 232, 24)
    if request.sideBadge then add("side", 236, 8, 252, 24) end
    add("ring", 264, 6, 292, 34)
    add("opponent", 8, 40, 140, 56)
    for dot = 1, addon.Duel.TEAM_LIMIT do add("dot" .. dot, 146 + (dot - 1) * 16, 42, 158 + (dot - 1) * 16, 54) end
    add("status", 244, 40, 260, 56)
    for slot = 1, slots do
        local column, row = (slot - 1) % 3, math.floor((slot - 1) / 3)
        add("slot" .. slot, 8 + column * 97, 62 + row * 40, 98 + column * 97, 98 + row * 40)
    end
    -- two rows of slots always (a smaller team leaves its places empty), then the roster
    local listTop = 62 + 2 * 40 + 4
    local listBottom = listTop + rowHeight * TeamDialog.DUEL_ROWS
    add("list", 4, listTop, 296, listBottom)
    add("error", 5, listBottom + 4, 295, listBottom + 18)
    add("confirm", 236, buttonTop, 260, buttonTop + 24); add("cancel", 268, buttonTop, 292, buttonTop + 24)
    return { width = TeamDialog.WIDTH, height = TeamDialog.HEIGHT, rects = rects }
end

-- One of my six slots (duel mode): its place number, the companion's name and level; a click empties it.
---@param dialog table
---@param slot integer
---@return table
local function buildSlot(dialog, slot)
    local Widgets = addon.UI.Widgets
    local button = CreateFrame("Button", nil, dialog)
    button.back = button:CreateTexture(nil, "BACKGROUND"); button.back:SetAllPoints()
    button.number = Widgets.CreateFontString(button, "GameFontNormal", "CENTER")
    button.number:SetPoint("LEFT", 2, 0); button.number:SetWidth(14); button.number:SetText(tostring(slot))
    button.name = Widgets.CreateFontString(button, "GameFontHighlightSmall", "LEFT")
    button.name:SetPoint("TOPLEFT", 18, -4); button.name:SetPoint("RIGHT", -2, 0); button.name:SetHeight(14)
    button.level = Widgets.CreateFontString(button, "GameFontDisableSmall", "LEFT")
    button.level:SetPoint("BOTTOMLEFT", 18, 4); button.level:SetPoint("RIGHT", -2, 0); button.level:SetHeight(12)
    button:SetScript("OnClick", function() if TeamDialog.state.picks[slot] then TeamDialog.ClearSlot(slot) end end)
    button:SetScript("OnEnter", function(self)
        local uid = TeamDialog.state.picks[slot]
        local companion = uid and addon.AzeCaught.Companion(uid)
        if not companion or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        addon.AzeCaughtPanel.ShowCompanionTooltip(GameTooltip, companion)
        if not TeamDialog.state.locked then GameTooltip:AddLine(Text["Click to take it out of the team."], 0.6, 0.9, 1, true) end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    return button
end

---@param owner table
---@param lines fun(): string, string|nil the title and one more line
local function tooltip(owner, lines)
    owner:EnableMouse(true)
    owner:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        local title, line = lines()
        if not title then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(title, 1, 0.82, 0)
        if line then GameTooltip:AddLine(line, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

-- The parts only the duel mode shows: title, side badge, countdown ring, the opponent's row and my six slots.
---@param dialog table
local function buildDuelParts(dialog)
    local Widgets, SetTextureOr = addon.UI.Widgets, addon.UIHelpers.SetTextureOr
    local duel = {}
    duel.title = Widgets.CreateFontString(dialog, "GameFontNormal", "LEFT")
    duel.side = Widgets.CreateFontString(dialog, "GameFontNormal", "CENTER")
    local ring = CreateFrame("Frame", nil, dialog)
    ring.icon = ring:CreateTexture(nil, "ARTWORK"); ring.icon:SetAllPoints()
    SetTextureOr(ring.icon, addon.DuelInvite.ICON, addon.DuelInvite.FALLBACK)
    local ok, cooldown = pcall(CreateFrame, "Cooldown", nil, ring, "CooldownFrameTemplate")
    if ok and cooldown then
        cooldown:SetAllPoints(); pcall(cooldown.SetHideCountdownNumbers, cooldown, true)
        ring.cooldown = cooldown
    end
    -- the seconds on the ring's icon, a layer above it on purpose
    local numbers = CreateFrame("Frame", nil, ring)
    numbers:SetAllPoints(); numbers:SetFrameLevel(ring:GetFrameLevel() + 5)
    ring.seconds = Widgets.CreateFontString(numbers, "GameFontHighlightSmall", "CENTER")
    ring.seconds:SetPoint("CENTER", 0, 0)
    tooltip(ring, function()
        local request = TeamDialog.state.request
        local left = request and request.secondsLeft and request.secondsLeft()
        if not left then return nil end
        return Format(Text["{seconds} s left to pick your team"], { seconds = math.ceil(left) }), Text["When the time runs out, the duel ends without a winner."]
    end)
    duel.ring = ring
    duel.opponent = Widgets.CreateFontString(dialog, "GameFontHighlightSmall", "LEFT")
    duel.dots = {}
    for dot = 1, addon.Duel.TEAM_LIMIT do
        local texture = dialog:CreateTexture(nil, "ARTWORK")
        SetTextureOr(texture, DISC_TEXTURE, { 1, 1, 1 })
        duel.dots[dot] = texture
    end
    local status = CreateFrame("Frame", nil, dialog)
    status.icon = status:CreateTexture(nil, "ARTWORK"); status.icon:SetAllPoints()
    tooltip(status, function()
        local request = TeamDialog.state.request
        if not request or not request.opponentStatus then return nil end
        local count, ready = request.opponentStatus()
        local name = request.opponent or "?"
        if ready then return Format(Text["{name} is ready."], { name = name }) end
        return Format(Text["Waiting for {name}..."], { name = name }),
            Format(Text["{name} has picked {count} companions so far. You see their team when the fight starts."], { name = name, count = count })
    end)
    duel.status = status
    duel.slots = {}
    for slot = 1, addon.Duel.TEAM_LIMIT do duel.slots[slot] = buildSlot(dialog, slot) end
    widgets.duel = duel
end

-- Puts every part where TeamDialog.Layout says for the open request and shows only that mode's parts.
---@param request TeamDialogRequest
local function applyLayout(request)
    local dialog = widgets.dialog
    local rects = {}
    for _, rect in ipairs(TeamDialog.Layout(request).rects) do rects[rect.name] = rect end
    local function place(region, rect)
        region:ClearAllPoints()
        if not rect then region:Hide() return end
        region:SetPoint("TOPLEFT", dialog, "TOPLEFT", rect.left, -rect.top)
        region:SetSize(rect.right - rect.left, rect.bottom - rect.top)
        region:Show()
    end
    local duel = widgets.duel
    place(widgets.cards.left, rects.cardLeft); place(widgets.cards.right, rects.cardRight)
    place(widgets.versus, rects.versus)
    place(widgets.list, not isDuel(request) and rects.list or nil)
    place(widgets.duelList, isDuel(request) and rects.list or nil)
    place(widgets.chance, rects.chance); place(widgets.error, rects.error)
    place(widgets.wager, request.wager and rects.wager or nil)
    place(widgets.confirm, rects.confirm); place(widgets.cancel, rects.cancel)
    place(duel.title, rects.title); place(duel.side, rects.side); place(duel.ring, rects.ring)
    place(duel.opponent, rects.opponent); place(duel.status, rects.status)
    for dot, texture in ipairs(duel.dots) do place(texture, rects["dot" .. dot]) end
    for slot, button in ipairs(duel.slots) do place(button, rects["slot" .. slot]) end
end

-- Moves the dialog into `host` (it fills it).
---@param host table
local function attach(host)
    local dialog = widgets.dialog
    if dialog:GetParent() == host then return end
    dialog:SetParent(host)
    dialog:ClearAllPoints(); dialog:SetAllPoints(host)
    dialog:SetFrameLevel(host:GetFrameLevel() + 60)
end

-- Builds the dialog into `parent` (the arena view's frame, its home; a duel's pick builds it into its own window
-- first when the arena view was never opened). A second call only makes `parent` its home.
---@param parent table
function TeamDialog.Build(parent)
    widgets.home = parent
    parent:HookScript("OnHide", function() if widgets.dialog:GetParent() == parent and not isDuel(TeamDialog.state.request) then TeamDialog.Close() end end)
    if widgets.dialog then return end
    local Widgets = addon.UI.Widgets
    local dialog = CreateFrame("Frame", nil, parent)
    dialog:SetAllPoints(); dialog:SetFrameLevel(parent:GetFrameLevel() + 60); dialog:EnableMouse(true); dialog:Hide()
    local back = dialog:CreateTexture(nil, "BACKGROUND"); back:SetAllPoints(); back:SetColorTexture(0.05, 0.04, 0.07, 0.98)
    local line = dialog:CreateTexture(nil, "ARTWORK"); line:SetHeight(2); line:SetPoint("TOPLEFT"); line:SetPoint("TOPRIGHT")
    line:SetColorTexture(0.9, 0.3, 0.25, 0.9)
    -- the two teams as carousels side by side: the challenger left, VS, the challenged player right, each with its
    -- player's name below (their team is unknown while I request: a note in its card)
    local function onStep(card, step) TeamDialog.Step(card.owner, step) end
    widgets.cards = { left = buildCard(dialog, "left", { onStep = onStep }), right = buildCard(dialog, "right", { onStep = onStep }) }
    widgets.card = widgets.cards.right
    widgets.versus = Widgets.CreateFontString(dialog, "GameFontNormalLarge", "CENTER")
    widgets.versus:SetText("|cffff5040VS|r")
    -- my roster: a click picks a companion into the next place of my team or takes it out (the number is its place)
    widgets.list = Widgets.CreateScrollList(dialog, 292, Widgets.ROW_HEIGHT * 9, createRosterRow, fillRosterRow)
    widgets.duelList = Widgets.CreateScrollList(dialog, 292, Widgets.ROW_HEIGHT * TeamDialog.DUEL_ROWS, createRosterRow, fillRosterRow)
    widgets.chance = Widgets.CreateFontString(dialog, "GameFontHighlightSmall", "CENTER")
    widgets.error = Widgets.CreateFontString(dialog, "GameFontHighlightSmall", "CENTER")
    -- my wager in gold (sending and accepting a fight) on the left; confirm (tick) and cancel (cross) on the right
    local wager = CreateFrame("Frame", nil, dialog)
    widgets.wagerBox = Widgets.CreateEditBox(wager, 46)
    widgets.wagerBox:SetPoint("LEFT", 0, 0)
    widgets.wagerLabel = Widgets.CreateFontString(wager, "GameFontHighlightSmall", "LEFT")
    widgets.wagerLabel:SetPoint("LEFT", widgets.wagerBox, "RIGHT", 3, 0); widgets.wagerLabel:SetText(addon.Model.COIN_MARKUP)
    widgets.wager = wager
    widgets.cancel = Widgets.CreateIconButton(dialog, "decline", 24, Text["Cancel"], function() TeamDialog.Cancel() end)
    widgets.confirm = Widgets.CreateIconButton(dialog, "accept", 24, Text["Confirm"], function() TeamDialog.Confirm() end)
    widgets.dialog = dialog
    buildDuelParts(dialog)
    -- the ring's seconds (duel mode), a few times a second
    local elapsed = 0
    dialog:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + (delta or 0)
        if elapsed < 0.2 then return end
        elapsed = 0
        TeamDialog.RefreshCountdown()
    end)
    applyLayout({})
end

-- My roster as dialog rows (each with its fighter now).
---@return table[]
function TeamDialog.Rows()
    local rows = {}
    for _, companion in ipairs(addon.AzeCaught.Roster()) do
        local fighter = addon.Arena.Fighter(companion)
        if fighter then rows[#rows + 1] = { uid = companion.uid, fighter = fighter, active = addon.AzeCaught.IsActive(companion.uid) } end
    end
    return rows
end

-- The first `slots` companions of the roster (default TEAM_SIZE): the active ones first in activation order, then the
-- resting ones. The pick the dialog starts with.
-- `skipFainted` (an NPC duel) leaves fainted companions out.
---@param slots? integer
---@param skipFainted? boolean
---@return string[]
function TeamDialog.DefaultPicks(slots, skipFainted)
    local picks = {}
    for _, row in ipairs(TeamDialog.Rows()) do
        local fainted = skipFainted and addon.Wounds.IsFainted(addon.AzeCaught.Companion(row.uid))
        if #picks < (slots or addon.Arena.TEAM_SIZE) and not fainted then picks[#picks + 1] = row.uid end
    end
    return picks
end

-- Tells the request my picks changed.
local function picksChanged()
    local request = TeamDialog.state.request
    if request and request.onPicks then request.onPicks(TeamDialog.state.picks) end
end

-- Opens the dialog. Returns true when it opened (it needs the built frame). A duel's pick is never pushed aside: an
-- arena request waits until it is closed; a duel's pick closes an open arena request.
---@param request TeamDialogRequest
---@param picks? string[] the start pick (default: TeamDialog.DefaultPicks)
---@return boolean
function TeamDialog.Open(request, picks)
    if not widgets.dialog then return false end
    if TeamDialog.IsOpen() then
        if isDuel(TeamDialog.state.request) and not isDuel(request) then return false end
        TeamDialog.Close()
    end
    attach(request.host or widgets.home)
    TeamDialog.state.request = request
    TeamDialog.state.picks = picks or TeamDialog.DefaultPicks(TeamDialog.Limits(request), request.wounds)
    TeamDialog.state.shown, TeamDialog.state.shownMine, TeamDialog.state.locked = 1, 1, false
    if request.hideBehind then request.hideBehind:Hide() end
    applyLayout(request)
    widgets.dialog:Show()
    widgets.error:SetText("")
    if request.wager then widgets.wagerBox:SetText(tostring(math.floor(request.wager / 10000))) end
    local duel = widgets.duel
    duel.title:SetText(request.title or "")
    duel.side:SetText(request.sideBadge and ("|cffffd100" .. request.sideBadge .. "|r") or "")
    local left = request.secondsLeft and request.secondsLeft()
    if duel.ring.cooldown and left then
        local total = addon.DuelSession.TIMERS.pick
        pcall(duel.ring.cooldown.SetCooldown, duel.ring.cooldown, (GetTime and GetTime() or 0) - (total - left), total)
    end
    TeamDialog.Refresh()
    picksChanged()
    return true
end

function TeamDialog.Close()
    if widgets.dialog then widgets.dialog:Hide() end
    local request = TeamDialog.state.request
    TeamDialog.state.request, TeamDialog.state.locked = nil, false
    if request and request.hideBehind then request.hideBehind:Show() end
end

-- The cancel icon: the request hears it first (a duel ends), then the dialog closes.
function TeamDialog.Cancel()
    local request = TeamDialog.state.request
    if request and request.onCancel then request.onCancel() end
    TeamDialog.Close()
end

---@return boolean
function TeamDialog.IsOpen() return widgets.dialog ~= nil and widgets.dialog:IsShown() and TeamDialog.state.request ~= nil end

-- A click on a roster row: in the team, it leaves; otherwise it takes the next free slot.
---@param uid string
function TeamDialog.Toggle(uid)
    if TeamDialog.state.locked then return end
    local picks = TeamDialog.state.picks
    for index, picked in ipairs(picks) do
        if picked == uid then table.remove(picks, index) TeamDialog.Refresh() picksChanged() return end
    end
    if #picks >= TeamDialog.Limits(TeamDialog.state.request) then return end
    local request = TeamDialog.state.request
    if request and request.wounds and addon.Wounds.IsFainted(addon.AzeCaught.Companion(uid)) then
        widgets.error:SetText("|cffff6060" .. (request.refusalText or addon.ArenaView.RefusalText)("fainted") .. "|r")
        return
    end
    picks[#picks + 1] = uid; TeamDialog.state.shownMine = #picks   -- the new pick shows in my carousel
    TeamDialog.Refresh()
    picksChanged()
end

---@param slot integer
function TeamDialog.ClearSlot(slot)
    if TeamDialog.state.locked or not TeamDialog.state.picks[slot] then return end
    table.remove(TeamDialog.state.picks, slot)
    TeamDialog.Refresh()
    picksChanged()
end

-- The card's fighter text: duel level, ability, the four stats with their names and the buffs.
---@param fighter Fighter
---@return string
function TeamDialog.CardText(fighter)
    local ability = addon.ArenaView.ABILITY_NAME[fighter.ab] or fighter.ab
    local buffs = addon.ArenaView.BuffIcons(fighter.bf)
    return ("|cff999999%s · %s|r\n%s |cffff8060%d|r  %s |cff80b0ff%d|r\n%s |cff80ff80%d|r  %s |cffffd060%d|r%s"):format(
        Format(Text["DLvl {n}"], { n = addon.Arena.DuelLevel(fighter) }), ability, Text["Attack"], fighter.atk, Text["Defense"], fighter.def,
        Text["Speed"], fighter.spd, Text["Vitality"], fighter.vit, buffs ~= "" and ("\n" .. buffs) or "")
end

-- The cards of their team and mine (the challenger's is on the left).
---@return table theirs
---@return table mine
local function cardsBySide()
    local request = TeamDialog.state.request
    local mineLeft = request and request.mySide == "a"
    return mineLeft and widgets.cards.right or widgets.cards.left, mineLeft and widgets.cards.left or widgets.cards.right
end

-- My picks as fighters, in fighting order.
---@return Fighter[]
function TeamDialog.MyTeam()
    local team = {}
    for _, uid in ipairs(TeamDialog.state.picks) do
        local fighter = addon.Arena.Fighter(addon.AzeCaught.Companion(uid))
        if fighter then team[#team + 1] = fighter end
    end
    return team
end

-- Moves the carousel of their team by `step` (wraps around; 0 redraws) and shows that fighter. Returns its slot, nil
-- while their team is unknown.
---@param step integer
---@return integer|nil
function TeamDialog.ShowTheirs(step)
    local request = TeamDialog.state.request
    local team = request and request.opponentTeam
    local count = team and #team or 0
    local shown = count > 0 and ((TeamDialog.state.shown or 1) - 1 + (step or 0)) % count + 1 or nil
    TeamDialog.state.shown = shown or 1
    if not widgets.cards or not request then return shown end
    local theirs = cardsBySide()
    theirs.owner = "theirs"
    widgets.card = theirs
    TeamDialog.FillCard(theirs, team, shown, Text["They see your team in full and pick theirs to counter it."], request.opponent or "?")
    return shown
end

-- Moves the carousel of my picks by `step` (wraps; 0 redraws). Returns the slot shown, nil without a pick.
---@param step integer
---@return integer|nil
function TeamDialog.ShowMine(step)
    local team = TeamDialog.MyTeam()
    local count = #team
    local shown = count > 0 and ((TeamDialog.state.shownMine or 1) - 1 + (step or 0)) % count + 1 or nil
    TeamDialog.state.shownMine = shown or 1
    if not widgets.cards or not TeamDialog.state.request then return shown end
    local _, mine = cardsBySide()
    mine.owner = "mine"
    local myName = addon.Utility.Me() or "?"
    TeamDialog.FillCard(mine, team, shown, Text["Pick exactly 3 different companions."], addon.Utility.Escape(myName:match("^([^%-]+)") or myName))
    return shown
end

-- The arrows and the mouse wheel of a card.
---@param owner "theirs"|"mine"
---@param step integer
function TeamDialog.Step(owner, step)
    if owner == "mine" then TeamDialog.ShowMine(step) else TeamDialog.ShowTheirs(step) end
end

-- The countdown ring's seconds (duel mode; hidden once my team is confirmed).
function TeamDialog.RefreshCountdown()
    local request = TeamDialog.state.request
    if not isDuel(request) or not widgets.duel then return end
    local left = not TeamDialog.state.locked and request.secondsLeft and request.secondsLeft()
    widgets.duel.ring:SetAlpha(left and 1 or 0.35)
    widgets.duel.ring.seconds:SetText(left and tostring(math.ceil(left)) or "")
end

-- Duel mode: my slots, their dots and the hourglass or tick, the roster and ✓.
---@param request TeamDialogRequest
local function refreshDuel(request)
    local duel, picks, locked = widgets.duel, TeamDialog.state.picks, TeamDialog.state.locked
    local slots, minimum = TeamDialog.Limits(request)
    for slot, button in ipairs(duel.slots) do
        local companion = picks[slot] and addon.AzeCaught.Companion(picks[slot])
        local fighter = companion and addon.Arena.Fighter(companion)
        button.back:SetColorTexture(1, 0.8, 0.2, fighter and (locked and 0.10 or 0.18) or 0.05)
        button.number:SetText((fighter and "|cffffd100" or "|cff666666") .. slot .. "|r")
        if fighter then
            addon.UI.Widgets.FitText(button.name, addon.Utility.Escape(addon.AzeCaught.ShownName(fighter)), 0.7)
            button.level:SetText(Format(Text["DLvl {n}"], { n = addon.Arena.DuelLevel(fighter) }))
        else
            button.name:SetText(""); button.level:SetText("")
        end
        button:SetEnabled(fighter ~= nil and not locked)
        button:SetShown(slot <= slots)
    end
    local count, ready = 0, false
    if request.opponentStatus then count, ready = request.opponentStatus() end
    for dot, texture in ipairs(duel.dots) do
        if dot <= count then texture:SetVertexColor(1, 0.82, 0.2, 1) else texture:SetVertexColor(0.35, 0.35, 0.4, 0.9) end
    end
    addon.UIHelpers.SetTextureOr(duel.status.icon, ready and TeamDialog.READY_ICON or TeamDialog.WAIT_ICON,
        ready and { 0.3, 0.9, 0.3 } or { 0.9, 0.8, 0.3 })
    addon.UI.Widgets.FitText(duel.opponent, request.opponent or "?", 0.7)
    widgets.duelList:SetData(TeamDialog.Rows())
    widgets.confirm:SetEnabled(not locked and #picks >= minimum and #picks <= slots)
    widgets.cancel:SetEnabled(true)
    TeamDialog.RefreshCountdown()
end

function TeamDialog.Refresh()
    local request = TeamDialog.state.request
    if not request or not widgets.dialog then return end
    if isDuel(request) then refreshDuel(request) return end
    local Arena = addon.Arena
    TeamDialog.ShowTheirs(0)
    TeamDialog.ShowMine(0)
    local picks = TeamDialog.state.picks
    local rows = TeamDialog.Rows()
    widgets.list:SetData(rows)
    local missing = Arena.MissingForTeam()
    if missing > 0 then
        widgets.chance:SetText("|cffff6060" .. Format(Text["You need {n} more companions for a team of 3."], { n = missing }) .. "|r")
    else
        widgets.chance:SetText("")
    end
    widgets.confirm:SetLabel(request.confirmText or Text["Confirm"])
    widgets.confirm:SetEnabled(#picks == Arena.TEAM_SIZE)
end

-- The wager in the box in copper (whole gold, MINIMUM_WAGER..MAXIMUM_WAGER), or nil.
---@return integer|nil
function TeamDialog.ReadWager()
    local gold = tonumber(widgets.wagerBox and widgets.wagerBox:GetText() or "")
    local copper = gold and math.floor(gold * 10000) or -1
    if copper < addon.Arena.MINIMUM_WAGER or copper > addon.Arena.MAXIMUM_WAGER then return nil end
    return copper
end

---@param gold number
function TeamDialog.SetWager(gold) if widgets.wagerBox then widgets.wagerBox:SetText(tostring(gold)) end end

-- Runs the request's action with the picked team (and the wager, when the request asks for one). A refusal stays in
-- the dialog; success closes it.
---@return boolean ok
function TeamDialog.Confirm()
    local request = TeamDialog.state.request
    if not request or TeamDialog.state.locked then return false end
    local picks = TeamDialog.state.picks
    local slots, minimum = TeamDialog.Limits(request)
    local refusalText = request.refusalText or addon.ArenaView.RefusalText
    if #picks < minimum or #picks > slots then
        widgets.error:SetText("|cffff6060" .. refusalText("team") .. "|r")
        return false
    end
    local wager
    if request.wager then
        wager = TeamDialog.ReadWager()
        if not wager then
            widgets.error:SetText("|cffff6060" .. addon.ArenaView.RefusalText("wager") .. "|r")
            return false
        end
    end
    local uids = {}
    for index = 1, #picks do uids[index] = picks[index] end
    local ok, reason = request.onConfirm(uids, wager)
    -- the action may have closed or replaced the dialog (a duel that starts, the other side's pick)
    if TeamDialog.state.request ~= request then return ok == true end
    if not ok then
        widgets.error:SetText("|cffff6060" .. refusalText(reason) .. "|r")
        addon.Animate.Shake(widgets.dialog, 4, 4)
        return false
    end
    if request.stayOpen then
        TeamDialog.state.locked = true
        widgets.error:SetText("")
        TeamDialog.Refresh()
    else
        TeamDialog.Close()
    end
    return true
end

