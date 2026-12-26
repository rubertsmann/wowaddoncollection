local addonName, addon = ...

-- The Abilities view of the AzeCaught panel: one companion at a time (arrows through the roster, the active one first)
-- with its portrait, creature type, weakness and resistance, its 4 moves as cards and, under two tabs, my spellbooks or
-- the items used on one companion (care, hearts, healing; a click uses one on the companion shown). A click on a card
-- opens the teach dialog over the panel: choose an owned book, compare the old and the new move, learn (the old move
-- and the book are gone). Nothing changes before Learn. Every part is placed from AbilitiesView.Layout
-- (docs/ui-rules.md); a 3D model only through ModelView (PetView.Portrait).
---@class AbilitiesViewModule
local AbilitiesView = {}
addon.AbilitiesView = AbilitiesView
local Text, Format = addon.Text, addon.Locale.Format

AbilitiesView.WIDTH, AbilitiesView.HEIGHT = 300, 376
AbilitiesView.BOOK_ROWS = 5         -- spellbook rows of the view (the mouse wheel scrolls)
AbilitiesView.CHOICE_ROWS = 12      -- book rows of the teach dialog's first step
AbilitiesView.TYPE_SLOTS = 3        -- creature type icons on a card of a type-bound ability
AbilitiesView.FLIP_SECONDS = 0.4
AbilitiesView.TABS = { "books", "items" }   -- the bottom list's tabs, left to right
AbilitiesView.ITEM_COLUMNS = 6     -- item tiles per row of the Items tab
AbilitiesView.ITEM_TILE, AbilitiesView.ITEM_STEP = 40, 46
AbilitiesView.HEAL_SOUND = { "LEVELUP", "UI_EPICLOOT_TOAST" }
AbilitiesView.HEAL_BURST_COLOR = { 0.4, 1, 0.5 }

local ICON = "Interface\\Icons\\"
AbilitiesView.ICONS = {
    view = ICON .. "INV_Misc_Book_11",
    previous = "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up", next = "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up",
    power = ICON .. "INV_Sword_04", accuracy = ICON .. "Ability_Marksmanship", cooldown = ICON .. "INV_Misc_PocketWatch_01",
    better = "Interface\\Buttons\\Arrow-Up-Up", worse = "Interface\\Buttons\\Arrow-Down-Up",
    known = "Interface\\RaidFrame\\ReadyCheck-Ready", refused = "Interface\\RaidFrame\\ReadyCheck-NotReady",
    warning = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew", swap = "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up",
    close = "Interface\\RaidFrame\\ReadyCheck-NotReady",
    books = ICON .. "INV_Misc_Book_11", items = ICON .. "INV_Misc_Bag_08",
}

------------------------------------------------------------------ layout

---@class AbilitiesLayoutOptions
---@field noCompanion? boolean
---@field books? integer owned spellbook kinds (rows shown: at most BOOK_ROWS)
---@field tab? "books"|"items" the bottom list (default books)
---@field items? integer the Items page's tiles (default: the companion items of the catalog)
---@field modal? "choose"|"compare"
---@field choices? integer the dialog's book rows (0: the hint)
---@field noAttack? boolean the compare step's second warning

---@class AbilitiesRect
---@field name string
---@field layer string chrome, view, card (inside a card), tab (inside a list tab), row (inside a book row), itemTile (inside
-- an item tile), modal, modalPart, choiceRow, modalCard
---@field left number
---@field top number
---@field right number
---@field bottom number

-- Every part of the view and the teach dialog for a state, in panel pixels from the top left.
---@param options? AbilitiesLayoutOptions
---@return { width: number, height: number, rects: AbilitiesRect[], byName: table<string, AbilitiesRect> }
function AbilitiesView.Layout(options)
    options = options or {}
    local rects, byName = {}, {}
    local function add(name, layer, left, top, right, bottom)
        local rect = { name = name, layer = layer, left = left, top = top, right = right, bottom = bottom }
        rects[#rects + 1] = rect
        byName[name] = rect
    end
    add("tabs", "chrome", 4, 4, 296, 22)
    add("status", "view", 8, 340, 292, 356)
    if options.noCompanion then
        add("empty", "view", 20, 90, 280, 106)
    else
        add("previous", "view", 6, 30, 24, 48)
        add("portrait", "view", 28, 26, 84, 82)
        add("name", "view", 90, 28, 272, 44)
        add("next", "view", 276, 30, 294, 48)
        add("typeIcon", "view", 90, 50, 106, 66)
        add("weakIcon", "view", 112, 50, 128, 66)
        add("weakText", "view", 130, 50, 160, 66)
        add("resistIcon", "view", 164, 50, 180, 66)
        add("resistText", "view", 182, 50, 214, 66)
        add("level", "view", 218, 50, 272, 66)
        add("health", "view", 90, 70, 272, 76)   -- hidden at full health
        for card = 1, addon.DuelMoves.SLOTS do
            local l = 6 + ((card - 1) % 2) * 146
            local t = 88 + math.floor((card - 1) / 2) * 64
            local prefix = "card" .. card
            add(prefix, "view", l, t, l + 142, t + 60)
            add(prefix .. "Icon", "card", l + 4, t + 4, l + 36, t + 36)
            add(prefix .. "Name", "card", l + 40, t + 4, l + 138, t + 18)
            add(prefix .. "PowerIcon", "card", l + 40, t + 22, l + 52, t + 34)
            add(prefix .. "PowerText", "card", l + 54, t + 22, l + 80, t + 34)
            add(prefix .. "AccuracyIcon", "card", l + 84, t + 22, l + 96, t + 34)
            add(prefix .. "AccuracyText", "card", l + 98, t + 22, l + 138, t + 34)
            add(prefix .. "Element", "card", l + 4, t + 40, l + 18, t + 54)
            add(prefix .. "Cooldown", "card", l + 22, t + 40, l + 36, t + 54)
            for slot = 1, AbilitiesView.TYPE_SLOTS do
                local x = l + 40 + (slot - 1) * 16
                add(prefix .. "Type" .. slot, "card", x, t + 40, x + 14, t + 54)
            end
        end
        for index, tab in ipairs(AbilitiesView.TABS) do
            local l = 8 + (index - 1) * 80
            local prefix = tab .. "Tab"
            add(prefix, "view", l, 216, l + 76, 234)
            add(prefix .. "Icon", "tab", l + 3, 218, l + 17, 232)
            add(prefix .. "Text", "tab", l + 20, 219, l + 73, 231)
        end
        local itemsTab = options.tab == "items"
        local books = itemsTab and 0 or math.min(options.books or 0, AbilitiesView.BOOK_ROWS)
        if not itemsTab and books == 0 then add("booksEmpty", "view", 8, 238, 292, 254) end
        local tiles = itemsTab and (options.items or #addon.Items.CompanionItems()) or 0
        local size, step, columns = AbilitiesView.ITEM_TILE, AbilitiesView.ITEM_STEP, AbilitiesView.ITEM_COLUMNS
        for index = 1, tiles do
            local l = 8 + ((index - 1) % columns) * step
            local t = 238 + math.floor((index - 1) / columns) * step
            local prefix = "item" .. index
            add(prefix, "view", l, t, l + size, t + size)
            add(prefix .. "Count", "itemTile", l + 2, t + size - 13, l + size - 2, t + size - 1)
            add(prefix .. "Mark", "itemTile", l + size - 15, t + 1, l + size - 1, t + 15)
        end
        local hintTop = 238 + math.ceil(tiles / columns) * step
        if itemsTab and hintTop + 16 <= 338 then add("itemHint", "view", 8, hintTop, 292, hintTop + 16) end
        for row = 1, books do
            local t = 238 + (row - 1) * 20
            local prefix = "book" .. row
            add(prefix, "view", 8, t, 292, t + 18)
            add(prefix .. "Icon", "row", 10, t + 1, 26, t + 17)
            add(prefix .. "Name", "row", 30, t + 2, 208, t + 16)
            add(prefix .. "Element", "row", 212, t + 2, 226, t + 16)
            add(prefix .. "Count", "row", 230, t + 2, 266, t + 16)
            add(prefix .. "Mark", "row", 272, t + 2, 286, t + 16)
        end
    end
    if options.modal then
        add("dialog", "modal", 4, 4, 296, 372)
        add("dialogTitle", "modalPart", 12, 10, 266, 26)
        add("dialogClose", "modalPart", 272, 8, 290, 26)
        if options.modal == "choose" then
            add("choosePrompt", "modalPart", 12, 32, 288, 46)
            local choices = math.min(options.choices or 0, AbilitiesView.CHOICE_ROWS)
            if choices == 0 then
                add("chooseEmptyIcon", "modalPart", 136, 70, 164, 98)
                add("chooseEmpty", "modalPart", 12, 104, 288, 120)
                add("chooseHint", "modalPart", 12, 124, 288, 140)
            end
            for row = 1, choices do
                local t = 50 + (row - 1) * 24
                local prefix = "choice" .. row
                add(prefix, "modalPart", 12, t, 288, t + 22)
                add(prefix .. "Icon", "choiceRow", 14, t + 2, 32, t + 20)
                add(prefix .. "Name", "choiceRow", 36, t + 4, 190, t + 18)
                add(prefix .. "Element", "choiceRow", 194, t + 4, 208, t + 18)
                add(prefix .. "Stats", "choiceRow", 212, t + 4, 266, t + 18)
                add(prefix .. "Mark", "choiceRow", 270, t + 4, 284, t + 18)
            end
            add("cancel", "modalPart", 196, 344, 288, 366)
        else
            add("forgetLabel", "modalPart", 12, 32, 142, 46)
            add("learnLabel", "modalPart", 158, 32, 288, 46)
            add("swapArrow", "modalPart", 144, 100, 156, 116)
            for _, side in ipairs({ "old", "new" }) do
                local l, t = side == "old" and 12 or 158, 50
                local prefix = side .. "Card"
                add(prefix, "modalPart", l, t, l + 130, t + 120)
                add(prefix .. "Icon", "modalCard", l + 4, t + 4, l + 36, t + 36)
                add(prefix .. "Name", "modalCard", l + 40, t + 4, l + 126, t + 18)
                add(prefix .. "Element", "modalCard", l + 40, t + 22, l + 54, t + 36)
                add(prefix .. "Rarity", "modalCard", l + 58, t + 22, l + 126, t + 36)
                for index, stat in ipairs({ "Power", "Accuracy", "Cooldown" }) do
                    local y = t + 42 + (index - 1) * 18
                    add(prefix .. stat .. "Icon", "modalCard", l + 4, y, l + 18, y + 14)
                    add(prefix .. stat .. "Text", "modalCard", l + 22, y, l + 100, y + 14)
                    add(prefix .. stat .. "Mark", "modalCard", l + 108, y, l + 122, y + 14)
                end
                add(prefix .. "Effect", "modalCard", l + 4, t + 98, l + 126, t + 114)
            end
            add("warningIcon", "modalPart", 12, 178, 26, 192)
            add("warning", "modalPart", 30, 178, 288, 192)
            if options.noAttack then
                add("noAttackIcon", "modalPart", 12, 196, 26, 210)
                add("noAttack", "modalPart", 30, 196, 288, 210)
            end
            add("back", "modalPart", 12, 344, 104, 366)
            add("learn", "modalPart", 150, 344, 288, 366)
        end
    end
    return { width = AbilitiesView.WIDTH, height = AbilitiesView.HEIGHT, rects = rects, byName = byName }
end

------------------------------------------------------------------ state

---@class AbilitiesViewState
---@field uid string|nil the companion shown
---@field offset integer first book row shown
---@field tab "books"|"items" the bottom list shown (kept for the session)
---@field modal { step: "choose"|"compare", uid: string, slot: integer, bookID: string|nil, offset: integer }|nil
---@field flip { slot: integer, uid: string }|nil the card that turns over after learning
AbilitiesView.state = { offset = 0, tab = "books" }
local state = AbilitiesView.state
local widgets = {}
AbilitiesView.widgets = widgets

-- The companion shown: the remembered one if still in the party, else the first.
---@return table|nil companion
---@return table[] roster the party
function AbilitiesView.Shown()
    local roster = addon.AzeCaught.Party()
    for _, companion in ipairs(roster) do
        if companion.uid == state.uid then return companion, roster end
    end
    state.uid = roster[1] and roster[1].uid or nil
    return roster[1], roster
end

-- Shows the previous (-1) or next (1) companion of the roster.
---@param step integer
function AbilitiesView.Step(step)
    local shown, roster = AbilitiesView.Shown()
    if not shown or #roster < 2 then return end
    for index, companion in ipairs(roster) do
        if companion == shown then
            state.uid = roster[(index - 1 + step) % #roster + 1].uid
            break
        end
    end
    AbilitiesView.Refresh()
end

-- My spellbooks as rows, catalog order: { item, ability, count, known (the shown companion knows it), refusal }.
---@param companion table|nil
---@return table[]
function AbilitiesView.BookRows(companion)
    local rows = {}
    for _, owned in ipairs(addon.Items.Owned("spellbooks")) do
        local ability = addon.DuelAbilities.Get(owned.item.ability)
        if ability then
            local refusal = companion and addon.DuelAbilities.TeachRefusal(companion, 1, ability.id) or nil
            rows[#rows + 1] = { item = owned.item, ability = ability, count = owned.count, refusal = refusal,
                known = refusal == "known" }
        end
    end
    return rows
end

-- The companion items as tiles, catalog order: { item, count, refusal (Items.CompanionRefusal for `companion`) }.
---@param companion table|nil
---@return table[]
function AbilitiesView.ItemRows(companion)
    local rows, busy = {}, AbilitiesView.Busy()
    for _, item in ipairs(addon.Items.CompanionItems()) do
        rows[#rows + 1] = { item = item, count = addon.Items.Count(item.id),
            refusal = addon.Items.CompanionRefusal(item.id, companion, busy) }
    end
    return rows
end

-- Why `item` cannot be used on the companion called `nick` (greyed tiles and the result line).
---@param reason string|nil
---@param nick string escaped
---@param item? ItemDefinition
---@return string
function AbilitiesView.ItemRefusalText(reason, nick, item)
    if reason == "busy" then return Text["Not during a duel."] end
    if reason == "none" then return Text["You have none. An innkeeper sells it."] end
    if reason == "full" and not (item and item.wound) then
        return Format(Text["{nick} needs nothing of it now."], { nick = nick })
    end
    if reason == "full" then return Format(Text["{nick} is at full health."], { nick = nick }) end
    if reason == "asleep" then return Format(Text["{nick} is asleep."], { nick = nick }) end
    if reason == "maximum" then return Format(Text["{nick} cannot get more hearts."], { nick = nick }) end
    if reason == "fainted" then return Format(Text["{nick} has fainted: Smelling Salts revive it."], { nick = nick }) end
    if reason == "notfainted" then return Text["Only for a fainted companion."] end
    if reason == "readonly" then return Text["Saved data is read-only in this session."] end
    return Text["This cannot be used now."]
end

-- Shows the bottom list `tab` ("books" or "items").
---@param tab string
function AbilitiesView.SelectTab(tab)
    if tab ~= "books" and tab ~= "items" then return end
    state.tab = tab
    AbilitiesView.Refresh()
end

-- Uses companion item `id` on the companion shown: sparks on the portrait, a sound and the result line (a healing
-- item: the new health). Returns whether it was used.
---@param id string
---@return boolean
function AbilitiesView.UseItem(id)
    local companion = AbilitiesView.Shown()
    local item = addon.Items.Get(id)
    if not (companion and item) then return false end
    local nick = addon.Utility.Escape(addon.AzeCaught.ShownName(companion))
    local ok, result = addon.Items.UseOnCompanion(id, companion, AbilitiesView.Busy())
    if not ok then
        AbilitiesView.ShowStatus("|cffff6060" .. AbilitiesView.ItemRefusalText(result, nick, item) .. "|r")
        AbilitiesView.Refresh()
        return false
    end
    local line
    if item.wound then
        local pct = math.floor(result.after + 0.5)
        line = Format(result.revived and Text["{nick} is back on its feet ({pct}%)."] or Text["{nick} is healed to {pct}%."],
            { nick = nick, pct = pct })
    else
        line = Format(Text["Used {item} on {nick}."], { item = item.name, nick = nick })
    end
    AbilitiesView.ShowStatus("|cff66ff66" .. line .. "|r")
    addon.Api.PlaySoundNamed(AbilitiesView.HEAL_SOUND)
    addon.Events.Fire("ITEMS_CHANGED")
    addon.Events.Fire("CAUGHT_CHANGED")
    if item.kind == "heart" then addon.Catcher.PublishSoon(false) end
    AbilitiesView.Refresh()
    if widgets.portrait then
        addon.Animate.Burst("abilities:heal", widgets.flipLayer, widgets.portrait.frame, 0, 0,
            { count = 16, color = AbilitiesView.HEAL_BURST_COLOR, speed = 70, gravity = -40, duration = 0.8, size = 10 })
    end
    return true
end

-- Whether teaching is closed now (a companion duel or its team pick runs).
---@return boolean
function AbilitiesView.Busy() return addon.Duels.Busy() end

-- Why a book cannot be taught (the dialog's greyed rows and the result line).
---@param reason string|nil
---@return string
function AbilitiesView.RefusalText(reason)
    if reason == "busy" then return Text["Not during a duel."] end
    if reason == "known" then return Text["It knows this move already."] end
    if reason == "type" then return Text["Its creature type cannot learn this."] end
    if reason == "retired" then return Text["No longer teachable."] end
    if reason == "readonly" then return Text["Saved data is read-only in this session."] end
    return Text["This cannot be learned now."]
end

------------------------------------------------------------------ widgets

-- `lines` returns title, line, extra, warning, the title's colour (default gold) and a flavor line (where a boss move
-- came from); no title: no tooltip.
---@param owner table
---@param lines function
local function tooltip(owner, lines)
    owner:EnableMouse(true)
    owner:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        local title, line, extra, warning, color, flavor = lines()
        if not title then return end
        color = color or { 1, 0.82, 0 }
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(title, color[1], color[2], color[3])
        if line then GameTooltip:AddLine(line, 1, 1, 1, true) end
        if extra then GameTooltip:AddLine(extra, 0.7, 0.7, 0.7, true) end
        if warning then GameTooltip:AddLine(warning, 1, 0.35, 0.3, true) end
        if flavor then GameTooltip:AddLine(flavor, 0.85, 0.72, 0.45, true) end
        GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

-- The tooltip lines of a move: name, description, stats, a warning (default: the types that may learn it), the
-- rarity colour.
---@param entry table|nil
---@param extraWarning? string
local function moveLines(entry, extraWarning)
    if not entry then return nil end
    local Model = addon.Model
    local rarity = entry.rarity and addon.DuelAbilities.RARITIES[entry.rarity]
    local learners = Model.DuelLearnersText(entry)
    local warning = extraWarning or learners
    return entry.name, entry.description, Model.DuelMoveStats(entry), warning, rarity and rarity.color or { 1, 0.82, 0 },
        addon.DuelAbilities.Flavor(entry, addon.CreatureLibrary.clientLocale)
end

-- A texture with a 1 px border whose colour can change (the rarity border of a card).
---@param frame table
local function border(frame)
    frame.back = frame:CreateTexture(nil, "BACKGROUND"); frame.back:SetAllPoints(); frame.back:SetColorTexture(0, 0, 0, 0.55)
    frame.edges = {}
    for _, edge in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
        { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
        local line = frame:CreateTexture(nil, "BORDER")
        line:SetPoint(edge[1]); line:SetPoint(edge[2])
        if edge[3] then line:SetHeight(1) else line:SetWidth(1) end
        frame.edges[#frame.edges + 1] = line
    end
    function frame.SetBorderColor(_, red, green, blue, alpha)
        for _, line in ipairs(frame.edges) do line:SetColorTexture(red, green, blue, alpha or 1) end
    end
end

---@param parent table
---@param layer? string
---@return table texture
local function icon(parent, layer)
    local texture = parent:CreateTexture(nil, layer or "ARTWORK")
    pcall(texture.SetTexCoord, texture, 0.08, 0.92, 0.08, 0.92)
    return texture
end

---@param parent table
---@param font? string
---@param justify? string
---@return table
local function label(parent, font, justify)
    local text = addon.UI.Widgets.CreateFontString(parent, font or "GameFontHighlightSmall", justify or "LEFT")
    if text.SetWordWrap then text:SetWordWrap(false) end
    return text
end

-- A frame of icons with a tooltip (the cooldown clock, a type icon).
---@param parent table
---@return table
local function iconFrame(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame.icon = icon(frame); frame.icon:SetAllPoints()
    frame.value = addon.UI.Widgets.CreateFontString(frame, "NumberFontNormalSmall", "RIGHT")
    frame.value:SetPoint("BOTTOMRIGHT", 2, -2)
    return frame
end

---@param index integer
---@return table card
local function buildCard(parent, index)
    local card = CreateFrame("Button", nil, parent)
    border(card)
    card.icon = icon(card)
    card.name = label(card, "GameFontNormalSmall")
    card.powerIcon = icon(card); card.powerText = label(card, "GameFontHighlightSmall")
    card.accuracyIcon = icon(card); card.accuracyText = label(card, "GameFontHighlightSmall")
    addon.UIHelpers.SetTextureOr(card.powerIcon, AbilitiesView.ICONS.power, { 0.9, 0.5, 0.3 })
    addon.UIHelpers.SetTextureOr(card.accuracyIcon, AbilitiesView.ICONS.accuracy, { 0.5, 0.8, 1 })
    card.element = icon(card)
    card.cooldown = iconFrame(card)
    addon.UIHelpers.SetTextureOr(card.cooldown.icon, AbilitiesView.ICONS.cooldown, { 0.4, 0.7, 1 })
    tooltip(card.cooldown, function()
        local entry = card.moveID and addon.DuelMoves.MOVES[card.moveID]
        if not entry or (entry.cooldown or 0) == 0 then return nil end
        return Format(Text["Cooldown {n}"], { n = entry.cooldown }), Text["Own turns before it can be used again."]
    end)
    card.types = {}
    for slot = 1, AbilitiesView.TYPE_SLOTS do
        local typeIcon = iconFrame(card)
        tooltip(typeIcon, function()
            local entry = card.moveID and addon.DuelMoves.MOVES[card.moveID]
            return entry and addon.Model.DuelLearnersText(entry) or nil
        end)
        card.types[slot] = typeIcon
    end
    card:SetScript("OnClick", function()
        addon.Log.Protected("caught.ui", "an ability card click failed", AbilitiesView.OpenTeach, index)
    end)
    tooltip(card, function()
        local entry = card.moveID and addon.DuelMoves.MOVES[card.moveID]
        local busy = AbilitiesView.Busy() and AbilitiesView.RefusalText("busy") or nil
        local title, line, extra, warning, color = moveLines(entry, busy)
        if not title then return nil end
        return title, line, (extra or "") .. "\n" .. Text["Click to replace it with a spellbook."], warning, color
    end)
    return card
end

---@param parent table
---@return table row
local function buildBookRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row.back = row:CreateTexture(nil, "BACKGROUND"); row.back:SetAllPoints(); row.back:SetColorTexture(1, 1, 1, 0.04)
    row.icon = icon(row)
    row.name = label(row)
    row.element = icon(row)
    row.count = label(row, "GameFontHighlightSmall", "RIGHT")
    row.mark = row:CreateTexture(nil, "ARTWORK")
    tooltip(row, function()
        local data = row.data
        if not data then return nil end
        local title, line, extra, _, color = moveLines(data.ability)
        local warning = data.refusal and AbilitiesView.RefusalText(data.refusal) or addon.Model.DuelLearnersText(data.ability)
        return data.item.name, line, extra, warning, color
    end)
    row:EnableMouseWheel(true)
    row:SetScript("OnMouseWheel", function(_, delta) AbilitiesView.Scroll(-delta) end)
    return row
end

-- A tab over the bottom list: icon, name, a gold underline while selected; its tooltip text, if set, shows on hover.
---@param parent table
---@param tab string
---@return table
local function buildTab(parent, tab)
    local button = CreateFrame("Button", nil, parent)
    button.back = button:CreateTexture(nil, "BACKGROUND"); button.back:SetAllPoints()
    button.line = button:CreateTexture(nil, "BORDER"); button.line:SetHeight(2)
    button.line:SetPoint("BOTTOMLEFT"); button.line:SetPoint("BOTTOMRIGHT")
    button.icon = icon(button)
    addon.UIHelpers.SetTextureOr(button.icon, AbilitiesView.ICONS[tab], { 0.8, 0.8, 0.8 })
    button.text = label(button, "GameFontNormalSmall")
    function button.Paint(self)
        local selected = state.tab == tab
        self.back:SetColorTexture(1, 1, 1, (selected and 0.12) or (self.hovered and 0.08) or 0.03)
        self.line:SetColorTexture(1, 0.82, 0, selected and 1 or 0)
        self.text:SetTextColor(selected and 1 or 0.75, selected and 0.82 or 0.75, selected and 0 or 0.75)
    end
    button:SetScript("OnClick", function() AbilitiesView.SelectTab(tab) end)
    button:SetScript("OnEnter", function(self)
        self.hovered = true; self:Paint()
        if self.tooltip and GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.tooltip, 1, 1, 1)
            GameTooltip:Show()
        end
    end)
    button:SetScript("OnLeave", function(self)
        self.hovered = false; self:Paint()
        if GameTooltip then GameTooltip:Hide() end
    end)
    return button
end

-- An item tile of the Items tab: the icon, the count in its corner, a red mark while it cannot be used.
---@param parent table
---@return table tile
local function buildItemTile(parent)
    local row = CreateFrame("Button", nil, parent)
    row.icon = icon(row, "BACKGROUND"); row.icon:SetAllPoints()
    row.hover = row:CreateTexture(nil, "BORDER"); row.hover:SetAllPoints(); row.hover:SetColorTexture(0.4, 1, 0.5, 0.2)
    row.hover:Hide()
    row.count = addon.UI.Widgets.CreateFontString(row, "NumberFontNormalSmall", "RIGHT")
    row.mark = row:CreateTexture(nil, "ARTWORK")
    row:SetScript("OnClick", function()
        local data = row.data
        if data and not data.refusal then
            addon.Log.Protected("caught.ui", "a companion item use failed", AbilitiesView.UseItem, data.item.id)
        end
    end)
    tooltip(row, function()
        local data = row.data
        if not data then return nil end
        local companion = AbilitiesView.Shown()
        local nick = companion and addon.Utility.Escape(addon.AzeCaught.ShownName(companion)) or "?"
        local warning = data.refusal and AbilitiesView.ItemRefusalText(data.refusal, nick, data.item) or nil
        local extra = not data.refusal and Format(Text["Click to use it on {nick}."], { nick = nick }) or nil
        return data.item.name, data.item.effect, extra, warning
    end)
    row:HookScript("OnEnter", function() if row.data and not row.data.refusal then row.hover:Show() end end)
    row:HookScript("OnLeave", function() row.hover:Hide() end)
    return row
end

-- Builds the view into `panel` (the AzeCaught panel's Abilities frame) and the teach dialog over it.
---@param panel table
function AbilitiesView.Build(panel)
    local Widgets, SetTextureOr = addon.UI.Widgets, addon.UIHelpers.SetTextureOr
    widgets.panel = panel
    widgets.previous = CreateFrame("Button", nil, panel)
    widgets.previous.icon = widgets.previous:CreateTexture(nil, "ARTWORK"); widgets.previous.icon:SetAllPoints()
    SetTextureOr(widgets.previous.icon, AbilitiesView.ICONS.previous, { 0.8, 0.8, 0.8 })
    widgets.previous:SetScript("OnClick", function() AbilitiesView.Step(-1) end)
    tooltip(widgets.previous, function() return Text["Previous companion"] end)
    widgets.next = CreateFrame("Button", nil, panel)
    widgets.next.icon = widgets.next:CreateTexture(nil, "ARTWORK"); widgets.next.icon:SetAllPoints()
    SetTextureOr(widgets.next.icon, AbilitiesView.ICONS.next, { 0.8, 0.8, 0.8 })
    widgets.next:SetScript("OnClick", function() AbilitiesView.Step(1) end)
    tooltip(widgets.next, function() return Text["Next companion"] end)
    widgets.portrait = addon.PetView.Portrait(panel, 56, { area = "abilities", view = { companion = true } })
    -- hovering the portrait: the shared companion tooltip (with its health)
    local portraitModel = widgets.portrait.view.frame
    portraitModel:EnableMouse(true)
    portraitModel:HookScript("OnEnter", function(self)
        local companion = AbilitiesView.Shown()
        if not (companion and GameTooltip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        addon.AzeCaughtPanel.ShowCompanionTooltip(GameTooltip, companion)
    end)
    portraitModel:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    widgets.health = Widgets.CreateHealthBar(panel, 6)
    widgets.name = label(panel, "GameFontNormal")
    widgets.typeIcon = iconFrame(panel)
    tooltip(widgets.typeIcon, function()
        local companion = AbilitiesView.Shown()
        local name = companion and addon.DuelAbilities.TypeName(addon.DuelAbilities.TypeOf(companion))
        return name and addon.DuelAbilities.TYPE_TEXTS[name] or Text["Unknown creature type"]
    end)
    widgets.weakIcon, widgets.resistIcon = iconFrame(panel), iconFrame(panel)
    widgets.weakText, widgets.resistText = label(panel), label(panel)
    local function matchupLines(kind)
        local companion = AbilitiesView.Shown()
        local matchup = companion and addon.DuelAbilities.Matchup(addon.DuelAbilities.TypeOf(companion))
        local element = matchup and matchup[kind]
        local info = element and addon.DuelAbilities.ELEMENT_INFO[element]
        if not info then return nil end
        local factor = addon.DuelAbilities.MATCHUP_FACTORS[kind]
        local title = kind == "weak" and Format(Text["Weak to {element}"], { element = info.name })
            or Format(Text["Resists {element}"], { element = info.name })
        return title, Format(Text["{element} abilities deal x{factor} damage to it."], { element = info.name, factor = factor })
    end
    tooltip(widgets.weakIcon, function() return matchupLines("weak") end)
    tooltip(widgets.resistIcon, function() return matchupLines("resists") end)
    widgets.level = label(panel, "GameFontHighlightSmall", "RIGHT")
    -- hovering the name or the level: the companion tooltip with its duel level, arena level and TLevel
    for _, key in ipairs({ "name", "level" }) do
        local hover = CreateFrame("Frame", nil, panel)
        hover:SetAllPoints(widgets[key]); hover:EnableMouse(true)
        hover:SetScript("OnEnter", function(self)
            local companion = AbilitiesView.Shown()
            if not companion or not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            addon.AzeCaughtPanel.ShowCompanionTooltip(GameTooltip, companion)
        end)
        hover:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    widgets.cards = {}
    for index = 1, addon.DuelMoves.SLOTS do widgets.cards[index] = buildCard(panel, index) end
    widgets.tabs = {}
    for _, tab in ipairs(AbilitiesView.TABS) do widgets.tabs[tab] = buildTab(panel, tab) end
    widgets.items = {}
    for index = 1, #addon.Items.CompanionItems() do widgets.items[index] = buildItemTile(panel) end
    widgets.itemHint = label(panel, "GameFontDisableSmall")
    widgets.booksEmpty = label(panel, "GameFontDisableSmall")
    widgets.books = {}
    for index = 1, AbilitiesView.BOOK_ROWS do widgets.books[index] = buildBookRow(panel) end
    widgets.status = label(panel, "GameFontHighlightSmall", "CENTER")
    widgets.empty = label(panel, "GameFontDisable", "CENTER")
    widgets.flipLayer = CreateFrame("Frame", nil, panel)
    widgets.flipLayer:SetAllPoints(); widgets.flipLayer:SetFrameLevel(addon.UIHelpers.FrameLevel(panel) + 30)
    AbilitiesView.BuildDialog(panel)
    panel:HookScript("OnHide", function() AbilitiesView.CloseTeach() end)
end

------------------------------------------------------------------ teach dialog

---@param parent table
---@param side "old"|"new"
local function buildCompareCard(parent, side)
    local card = CreateFrame("Frame", nil, parent)
    border(card)
    card.icon = icon(card)
    card.name = label(card, "GameFontNormalSmall")
    card.element = icon(card)
    card.rarity = label(card)
    card.stats = {}
    for _, stat in ipairs({ "power", "accuracy", "cooldown" }) do
        local row = { icon = icon(card), text = label(card), mark = card:CreateTexture(nil, "ARTWORK") }
        addon.UIHelpers.SetTextureOr(row.icon, AbilitiesView.ICONS[stat], { 0.7, 0.7, 0.7 })
        card.stats[stat] = row
    end
    card.effect = label(card, "GameFontDisableSmall")
    tooltip(card, function() return moveLines(card.moveID and addon.DuelMoves.MOVES[card.moveID]) end)
    card.side = side
    return card
end

---@param parent table
---@param index integer
---@return table row
local function buildChoiceRow(parent, index)
    local row = CreateFrame("Button", nil, parent)
    row.back = row:CreateTexture(nil, "BACKGROUND"); row.back:SetAllPoints(); row.back:SetColorTexture(1, 1, 1, 0.05)
    row.hover = row:CreateTexture(nil, "BACKGROUND", nil, 1); row.hover:SetAllPoints(); row.hover:SetColorTexture(1, 0.82, 0.2, 0.15); row.hover:Hide()
    row.icon = icon(row)
    row.name = label(row)
    row.element = icon(row)
    row.stats = label(row, "GameFontHighlightSmall", "RIGHT")
    row.mark = row:CreateTexture(nil, "ARTWORK")
    row:SetScript("OnClick", function()
        addon.Log.Protected("caught.ui", "a spellbook choice failed", AbilitiesView.ChooseBook, row.data and row.data.item.id)
    end)
    tooltip(row, function()
        local data = row.data
        if not data then return nil end
        local _, line, extra, _, color = moveLines(data.ability)
        return data.item.name, line, extra, data.refusal and AbilitiesView.RefusalText(data.refusal) or nil, color
    end)
    row:HookScript("OnEnter", function() if row:IsEnabled() then row.hover:Show() end end)
    row:HookScript("OnLeave", function() row.hover:Hide() end)
    row:EnableMouseWheel(true)
    row:SetScript("OnMouseWheel", function(_, delta) AbilitiesView.ScrollChoices(-delta) end)
    row.index = index
    return row
end

---@param panel table
function AbilitiesView.BuildDialog(panel)
    local Widgets = addon.UI.Widgets
    local dialog = CreateFrame("Frame", nil, panel)
    dialog:SetFrameLevel(addon.UIHelpers.FrameLevel(panel) + 60); dialog:EnableMouse(true); dialog:Hide()
    local back = dialog:CreateTexture(nil, "BACKGROUND"); back:SetAllPoints(); back:SetColorTexture(0.05, 0.04, 0.07, 0.98)
    local line = dialog:CreateTexture(nil, "ARTWORK"); line:SetHeight(2); line:SetPoint("TOPLEFT"); line:SetPoint("TOPRIGHT")
    line:SetColorTexture(0.65, 0.45, 1, 0.9)
    widgets.dialog = dialog
    -- the dialog's parts hang on the panel, above the dialog, so the layout's panel pixels place them
    local parts = CreateFrame("Frame", nil, panel)
    parts:SetAllPoints(); parts:SetFrameLevel(addon.UIHelpers.FrameLevel(dialog) + 2); parts:Hide()
    widgets.dialogParts = parts
    widgets.dialogTitle = label(parts, "GameFontNormal")
    widgets.dialogClose = Widgets.CreateIconButton(parts, "decline", 18, Text["Cancel"], function() AbilitiesView.CloseTeach() end)
    widgets.choosePrompt = label(parts)
    widgets.chooseEmptyIcon = icon(parts)
    addon.UIHelpers.SetTextureOr(widgets.chooseEmptyIcon, AbilitiesView.ICONS.view, { 0.6, 0.5, 0.9 })
    if widgets.chooseEmptyIcon.SetDesaturated then widgets.chooseEmptyIcon:SetDesaturated(true) end
    widgets.chooseEmpty = label(parts, "GameFontNormal", "CENTER")
    widgets.chooseHint = label(parts, "GameFontDisableSmall", "CENTER")
    widgets.choices = {}
    for index = 1, AbilitiesView.CHOICE_ROWS do widgets.choices[index] = buildChoiceRow(parts, index) end
    widgets.cancel = Widgets.CreateButton(parts, Text["Cancel"], 92, 22, function() AbilitiesView.CloseTeach() end)
    widgets.forgetLabel = label(parts, "GameFontNormalSmall", "CENTER")
    widgets.learnLabel = label(parts, "GameFontNormalSmall", "CENTER")
    widgets.swapArrow = parts:CreateTexture(nil, "ARTWORK")
    addon.UIHelpers.SetTextureOr(widgets.swapArrow, AbilitiesView.ICONS.swap, { 1, 0.82, 0.2 })
    widgets.oldCard, widgets.newCard = buildCompareCard(parts, "old"), buildCompareCard(parts, "new")
    widgets.warningIcon, widgets.noAttackIcon = parts:CreateTexture(nil, "ARTWORK"), parts:CreateTexture(nil, "ARTWORK")
    for _, texture in ipairs({ widgets.warningIcon, widgets.noAttackIcon }) do
        addon.UIHelpers.SetTextureOr(texture, AbilitiesView.ICONS.warning, { 1, 0.6, 0.1 })
    end
    widgets.warning = label(parts, "GameFontHighlightSmall")
    widgets.warning:SetTextColor(1, 0.55, 0.35)
    widgets.noAttack = label(parts, "GameFontHighlightSmall")
    widgets.noAttack:SetTextColor(1, 0.55, 0.35)
    widgets.back = Widgets.CreateButton(parts, Text["Back"], 92, 22, function() AbilitiesView.BackToBooks() end)
    widgets.learn = Widgets.CreateButton(parts, Text["Learn"], 138, 22, function()
        addon.Log.Protected("caught.ui", "learning failed", AbilitiesView.Learn)
    end)
    if Widgets.MakePrimary then Widgets.MakePrimary(widgets.learn) end
    -- Escape closes the dialog and keeps everything; every other key goes on to the game (nothing in combat)
    addon.UIHelpers.SetKeyboard(parts, false)
    parts:SetScript("OnKeyDown", function(self, key)
        addon.UIHelpers.PropagateKeys(self, key == "ESCAPE")
        if key == "ESCAPE" then AbilitiesView.CloseTeach() end
    end)
end

-- Opens the teach dialog for card `slot` of the companion shown. Refused (status line) during a duel.
---@param slot integer
function AbilitiesView.OpenTeach(slot)
    local companion = AbilitiesView.Shown()
    if not companion then return end
    if AbilitiesView.Busy() then
        AbilitiesView.ShowStatus("|cffff6060" .. AbilitiesView.RefusalText("busy") .. "|r")
        return
    end
    state.modal = { step = "choose", uid = companion.uid, slot = slot, offset = 0 }
    AbilitiesView.Refresh()
end

-- Closes the dialog; nothing was changed.
function AbilitiesView.CloseTeach()
    if not state.modal then return end
    state.modal = nil
    AbilitiesView.Refresh()
end

-- Step 1 -> 2: the chosen book (a greyed one does nothing; its tooltip says why).
---@param bookID string|nil
function AbilitiesView.ChooseBook(bookID)
    local modal = state.modal
    local item = bookID and addon.Items.Get(bookID)
    if not (modal and item) then return end
    local companion = addon.AzeCaught.Companion(modal.uid)
    if addon.DuelAbilities.TeachRefusal(companion, modal.slot, item.ability, AbilitiesView.Busy()) then return end
    modal.step, modal.bookID = "compare", bookID
    AbilitiesView.Refresh()
end

function AbilitiesView.BackToBooks()
    if not state.modal then return end
    state.modal.step, state.modal.bookID = "choose", nil
    AbilitiesView.Refresh()
end

---@param delta integer
function AbilitiesView.ScrollChoices(delta)
    local modal = state.modal
    if not modal then return end
    local count = #AbilitiesView.BookRows(nil)
    modal.offset = math.max(0, math.min(math.max(0, count - AbilitiesView.CHOICE_ROWS), modal.offset + delta * 3))
    AbilitiesView.Refresh()
end

---@param delta integer
function AbilitiesView.Scroll(delta)
    local count = #AbilitiesView.BookRows(nil)
    state.offset = math.max(0, math.min(math.max(0, count - AbilitiesView.BOOK_ROWS), state.offset + delta))
    AbilitiesView.Refresh()
end

-- Learn: the book teaches the move (Items.Use, kind spellbook), the dialog closes and the card turns over.
function AbilitiesView.Learn()
    local modal = state.modal
    if not (modal and modal.step == "compare" and modal.bookID) then return end
    local companion = addon.AzeCaught.Companion(modal.uid)
    local item = addon.Items.Get(modal.bookID)
    local ok, result = addon.Items.Use(modal.bookID, { teach = { uid = modal.uid, slot = modal.slot }, busy = AbilitiesView.Busy() })
    state.modal = nil
    if not ok then
        AbilitiesView.ShowStatus("|cffff6060" .. AbilitiesView.RefusalText(result) .. "|r")
        AbilitiesView.Refresh()
        return
    end
    local old, new = addon.DuelMoves.MOVES[result.old], addon.DuelMoves.MOVES[result.new]
    AbilitiesView.ShowStatus("|cff66ff66" .. Format(Text["{nick} learned {new}. {old} is forgotten."], {
        nick = addon.Utility.Escape(addon.AzeCaught.ShownName(companion)), new = new and new.name or item.name,
        old = old and old.name or "?" }) .. "|r")
    state.flip = { slot = modal.slot, uid = modal.uid }
    addon.Events.Fire("ITEMS_CHANGED")
    AbilitiesView.Refresh()
    AbilitiesView.PlayFlip(modal.slot, new)
end

-- The learned card turns over (the icon narrows to its middle and opens again) and sparks in the element's colour.
---@param slot integer
---@param entry table|nil
function AbilitiesView.PlayFlip(slot, entry)
    local card = widgets.cards and widgets.cards[slot]
    if not card then return end
    local Animate = addon.Animate
    local seconds = AbilitiesView.FLIP_SECONDS
    Animate.Tween("abilities:flip", seconds, function(elapsed)
        local progress = math.min(1, elapsed / seconds)
        local open = math.abs(1 - 2 * progress)   -- 1 -> 0 -> 1
        local half = 0.42 * open
        pcall(card.icon.SetTexCoord, card.icon, 0.5 - half, 0.5 + half, 0.08, 0.92)
    end, function()
        pcall(card.icon.SetTexCoord, card.icon, 0.08, 0.92, 0.08, 0.92)
        state.flip = nil
    end)
    local info = entry and addon.DuelAbilities.ELEMENT_INFO[entry.element or "physical"]
    Animate.Burst("abilities:learn", widgets.flipLayer, card, 0, 0, { count = 18, duration = 0.9, speed = 90, gravity = 120,
        size = 10, color = info and info.color or { 1, 0.85, 0.3 } })
end

---@param text string
function AbilitiesView.ShowStatus(text)
    widgets.statusText = text
    if widgets.status then addon.UI.Widgets.FitText(widgets.status, text, 0.8) end
end

------------------------------------------------------------------ refresh

-- The layout options of the state now.
---@return AbilitiesLayoutOptions
function AbilitiesView.LayoutOptions()
    local companion = AbilitiesView.Shown()
    local options = { noCompanion = companion == nil, books = #AbilitiesView.BookRows(nil), tab = state.tab }
    local modal = state.modal
    if modal then
        options.modal = modal.step
        if modal.step == "choose" then options.choices = math.max(0, #AbilitiesView.BookRows(nil) - modal.offset) end
        if modal.step == "compare" then options.noAttack = AbilitiesView.LosesDamage(modal) end
    end
    return options
end

-- Whether learning the modal's book would leave the companion without a damaging move.
---@param modal table
---@return boolean
function AbilitiesView.LosesDamage(modal)
    local companion = addon.AzeCaught.Companion(modal.uid)
    local item = modal.bookID and addon.Items.Get(modal.bookID)
    if not (companion and item) then return false end
    local moves = addon.DuelAbilities.MovesOf(companion)
    moves[modal.slot] = item.ability
    return not addon.DuelAbilities.HasDamage(moves)
end

-- Places `region` at layout rect `name` (hidden without one). Returns whether it is shown.
local function placer(rects, panel)
    return function(region, name)
        local rect = rects[name]
        if not region then return false end
        region:ClearAllPoints()
        if not rect then region:Hide() return false end
        region:SetPoint("TOPLEFT", panel, "TOPLEFT", rect.left, -rect.top)
        region:SetSize(rect.right - rect.left, rect.bottom - rect.top)
        region:Show()
        return true
    end
end

---@param card table
---@param prefix string
---@param place function
---@param entry table|nil
local function fillCard(card, prefix, place, entry)
    local SetTextureOr, DuelAbilities = addon.UIHelpers.SetTextureOr, addon.DuelAbilities
    for _, part in ipairs({ { card.icon, "Icon" }, { card.name, "Name" }, { card.powerIcon, "PowerIcon" },
        { card.powerText, "PowerText" }, { card.accuracyIcon, "AccuracyIcon" }, { card.accuracyText, "AccuracyText" },
        { card.element, "Element" }, { card.cooldown, "Cooldown" } }) do
        place(part[1], prefix .. part[2])
    end
    card.moveID = entry and entry.id
    if not entry then
        for _, typeIcon in ipairs(card.types) do typeIcon:Hide() end
        return
    end
    SetTextureOr(card.icon, entry.icon, { 0.6, 0.6, 0.6 })
    addon.UI.Widgets.FitText(card.name, entry.name, 0.8)
    local rarity = entry.rarity and DuelAbilities.RARITIES[entry.rarity]
    local color = rarity and rarity.color or { 0.55, 0.55, 0.55 }
    card.name:SetTextColor(color[1], color[2], color[3])
    card:SetBorderColor(color[1], color[2], color[3], rarity and 0.9 or 0.5)
    card.powerText:SetText((entry.power or 0) > 0 and tostring(entry.power) or "-")
    card.accuracyText:SetText((entry.accuracy or 100) .. "%")
    local info = DuelAbilities.ELEMENT_INFO[entry.element or "physical"]
    SetTextureOr(card.element, info.icon, info.color)
    local cooldown = entry.cooldown or 0
    card.cooldown:SetShown(cooldown > 0)
    card.cooldown.value:SetText(cooldown > 0 and tostring(cooldown) or "")
    for slot, typeIcon in ipairs(card.types) do
        local name = entry.learners and entry.learners[slot]
        if place(typeIcon, prefix .. "Type" .. slot) and name then
            SetTextureOr(typeIcon.icon, addon.ModelView.TYPE_ICONS[DuelAbilities.CREATURE_TYPES[name]] or addon.ModelView.PAW_ICON, { 0.7, 0.7, 0.7 })
        else
            typeIcon:Hide()
        end
    end
end

---@param card table
---@param prefix string
---@param place function
---@param entry table|nil
---@param marks table<string, "better"|"worse"|nil>|nil
local function fillCompareCard(card, prefix, place, entry, marks)
    local SetTextureOr, DuelAbilities = addon.UIHelpers.SetTextureOr, addon.DuelAbilities
    place(card, prefix)
    place(card.icon, prefix .. "Icon"); place(card.name, prefix .. "Name"); place(card.element, prefix .. "Element")
    place(card.rarity, prefix .. "Rarity"); place(card.effect, prefix .. "Effect")
    card.moveID = entry and entry.id
    if not entry then return end
    SetTextureOr(card.icon, entry.icon, { 0.6, 0.6, 0.6 })
    addon.UI.Widgets.FitText(card.name, entry.name, 0.8)
    local rarity = entry.rarity and DuelAbilities.RARITIES[entry.rarity]
    local color = rarity and rarity.color or { 0.55, 0.55, 0.55 }
    card.name:SetTextColor(color[1], color[2], color[3])
    card:SetBorderColor(color[1], color[2], color[3], 0.9)
    local info = DuelAbilities.ELEMENT_INFO[entry.element or "physical"]
    SetTextureOr(card.element, info.icon, info.color)
    addon.UI.Widgets.FitText(card.rarity, rarity and rarity.name or info.name, 0.8)
    addon.UI.Widgets.FitText(card.effect, entry.description or "", 0.8)
    local values = { power = (entry.power or 0) > 0 and tostring(entry.power) or "-", accuracy = (entry.accuracy or 100) .. "%",
        cooldown = tostring(entry.cooldown or 0) }
    for stat, row in pairs(card.stats) do
        local name = prefix .. stat:sub(1, 1):upper() .. stat:sub(2)
        place(row.icon, name .. "Icon"); place(row.text, name .. "Text")
        row.text:SetText(values[stat])
        local mark = marks and marks[stat]
        if place(row.mark, name .. "Mark") and mark then
            SetTextureOr(row.mark, AbilitiesView.ICONS[mark], mark == "better" and { 0.3, 0.9, 0.3 } or { 0.95, 0.3, 0.25 })
            if row.mark.SetVertexColor then
                if mark == "better" then row.mark:SetVertexColor(0.4, 1, 0.4) else row.mark:SetVertexColor(1, 0.4, 0.35) end
            end
        else
            row.mark:Hide()
        end
    end
end

-- A one line stat text of a book row in the dialog: power and cooldown.
---@param ability table
---@return string
local function shortStats(ability)
    local parts = {}
    if (ability.power or 0) > 0 then parts[#parts + 1] = tostring(ability.power) end
    if (ability.cooldown or 0) > 0 then parts[#parts + 1] = "|cff8fc8ff" .. ability.cooldown .. "|r" end
    return table.concat(parts, " / ")
end

function AbilitiesView.Refresh()
    local panel = widgets.panel
    if not panel then return end
    local SetTextureOr, DuelAbilities, Widgets = addon.UIHelpers.SetTextureOr, addon.DuelAbilities, addon.UI.Widgets
    local companion, roster = AbilitiesView.Shown()
    local layout = AbilitiesView.Layout(AbilitiesView.LayoutOptions())
    local place = placer(layout.byName, panel)
    place(widgets.status, "status")
    widgets.status:SetText(widgets.statusText or "")
    if place(widgets.empty, "empty") then
        Widgets.FitText(widgets.empty, Text["No companion yet."], 0.8)
    end
    local busy = AbilitiesView.Busy()
    place(widgets.previous, "previous"); place(widgets.next, "next")
    widgets.previous:SetEnabled(#roster > 1); widgets.next:SetEnabled(#roster > 1)
    if place(widgets.portrait.frame, "portrait") and companion then
        local typeID = DuelAbilities.TypeOf(companion)
        widgets.portrait.view.SetFallbackIcon(addon.ModelView.TYPE_ICONS[typeID] or addon.ModelView.PAW_ICON)
        widgets.portrait.view.Show(companion)
    end
    place(widgets.name, "name"); place(widgets.typeIcon, "typeIcon"); place(widgets.level, "level")
    if place(widgets.health, "health") then widgets.health:SetHealth(companion and addon.Model.HealthView(companion)) end
    for _, key in ipairs({ "weakIcon", "weakText", "resistIcon", "resistText" }) do place(widgets[key], key) end
    if companion then
        Widgets.FitText(widgets.name, addon.Utility.Escape(addon.AzeCaught.ShownName(companion)), 0.75)
        local typeID = DuelAbilities.TypeOf(companion)
        SetTextureOr(widgets.typeIcon.icon, addon.ModelView.TYPE_ICONS[typeID] or addon.ModelView.PAW_ICON, { 0.7, 0.7, 0.7 })
        local fighter = addon.Arena.Fighter(companion)
        widgets.level:SetText(fighter and Format(Text["DLvl {n}"], { n = addon.Arena.DuelLevel(fighter) }) or "")
        local matchup = DuelAbilities.Matchup(typeID)
        for _, kind in ipairs({ "weak", "resists" }) do
            local iconWidget = kind == "weak" and widgets.weakIcon or widgets.resistIcon
            local text = kind == "weak" and widgets.weakText or widgets.resistText
            local info = matchup and DuelAbilities.ELEMENT_INFO[matchup[kind]]
            iconWidget:SetShown(info ~= nil); text:SetShown(info ~= nil)
            if info then
                SetTextureOr(iconWidget.icon, info.icon, info.color)
                local factor = DuelAbilities.MATCHUP_FACTORS[kind]
                text:SetText((kind == "weak" and "|cffff6060" or "|cff60ff60") .. "x" .. factor .. "|r")
            end
        end
    end
    local moves = companion and DuelAbilities.MovesOf(companion) or {}
    for index, card in ipairs(widgets.cards) do
        local entry = addon.DuelMoves.MOVES[moves[index] or ""]
        if place(card, "card" .. index) then
            fillCard(card, "card" .. index, place, entry)
            card:SetAlpha(busy and 0.45 or 1)
        else
            fillCard(card, "card" .. index, place, nil)
        end
    end
    -- my spellbooks
    local rows = AbilitiesView.BookRows(companion)
    state.offset = math.max(0, math.min(state.offset, math.max(0, #rows - AbilitiesView.BOOK_ROWS)))
    local total = 0
    for _, row in ipairs(rows) do total = total + row.count end
    widgets.tabs.books.tooltip = Format(Text["Your spellbooks: {n}"], { n = total })
    if place(widgets.booksEmpty, "booksEmpty") then
        Widgets.FitText(widgets.booksEmpty, Text["No spellbooks yet. Weekly tasks pay them."], 0.8)
    end
    for index, row in ipairs(widgets.books) do
        local data = rows[index + state.offset]
        local prefix = "book" .. index
        local shown = place(row, prefix)
        row.data = shown and data or nil
        place(row.icon, prefix .. "Icon"); place(row.name, prefix .. "Name"); place(row.element, prefix .. "Element")
        place(row.count, prefix .. "Count"); place(row.mark, prefix .. "Mark")
        if shown and data then
            local ability = data.ability
            SetTextureOr(row.icon, ability.icon, { 0.6, 0.6, 0.6 })
            local color = ability.retired and { 0.5, 0.5, 0.5 } or DuelAbilities.RARITIES[ability.rarity].color
            Widgets.FitText(row.name, data.item.name, 0.8)
            row.name:SetTextColor(color[1], color[2], color[3])
            local info = DuelAbilities.ELEMENT_INFO[ability.element]
            SetTextureOr(row.element, info.icon, info.color)
            row.count:SetText("x" .. data.count)
            row:SetAlpha(data.refusal and 0.5 or 1)
            if data.known then
                SetTextureOr(row.mark, AbilitiesView.ICONS.known, { 0.3, 0.9, 0.3 })
            elseif data.refusal then
                SetTextureOr(row.mark, AbilitiesView.ICONS.refused, { 0.95, 0.3, 0.25 })
            else
                row.mark:Hide()
            end
        end
    end
    -- the tabs and the companion items
    for _, tab in ipairs(AbilitiesView.TABS) do
        local button, prefix = widgets.tabs[tab], tab .. "Tab"
        place(button, prefix); place(button.icon, prefix .. "Icon")
        if place(button.text, prefix .. "Text") then
            Widgets.FitText(button.text, tab == "books" and Text["Books"] or Text["Items"], 0.75)
        end
        button:Paint()
    end
    local nick = companion and addon.Utility.Escape(addon.AzeCaught.ShownName(companion)) or "?"
    if place(widgets.itemHint, "itemHint") then
        Widgets.FitText(widgets.itemHint, Format(Text["Click to use it on {nick}."], { nick = nick }), 0.75)
    end
    local tiles = AbilitiesView.ItemRows(companion)
    for index, row in ipairs(widgets.items) do
        local data = tiles[index]
        local prefix = "item" .. index
        local shown = place(row, prefix)
        row.data = shown and data or nil
        place(row.count, prefix .. "Count"); place(row.mark, prefix .. "Mark")
        if shown and data then
            SetTextureOr(row.icon, data.item.icon, { 0.4, 1, 0.5 })
            row.count:SetText(data.count)
            row:SetAlpha(data.refusal and 0.45 or 1)
            if data.refusal then
                SetTextureOr(row.mark, AbilitiesView.ICONS.refused, { 0.95, 0.3, 0.25 })
            else
                row.mark:Hide()
            end
        end
    end
    AbilitiesView.RefreshDialog(layout, place, companion)
end

---@param layout table
---@param place function
---@param companion table|nil
function AbilitiesView.RefreshDialog(layout, place, companion)
    local modal = state.modal
    local SetTextureOr, DuelAbilities, Widgets = addon.UIHelpers.SetTextureOr, addon.DuelAbilities, addon.UI.Widgets
    local shown = place(widgets.dialog, "dialog")
    widgets.dialogParts:SetShown(shown)
    addon.UIHelpers.SetKeyboard(widgets.dialogParts, shown)
    for _, key in ipairs({ "dialogTitle", "dialogClose", "choosePrompt", "chooseEmptyIcon", "chooseEmpty", "chooseHint", "cancel",
        "forgetLabel", "learnLabel", "swapArrow", "warningIcon", "warning", "noAttackIcon", "noAttack", "back", "learn" }) do
        place(widgets[key], key)
    end
    local teachCompanion = modal and addon.AzeCaught.Companion(modal.uid)
    if not (modal and teachCompanion) then
        if modal then state.modal = nil end
        for _, row in ipairs(widgets.choices) do place(row, "none") end
        fillCompareCard(widgets.oldCard, "none", place, nil)
        fillCompareCard(widgets.newCard, "none", place, nil)
        return
    end
    local moves = DuelAbilities.MovesOf(teachCompanion)
    local old = addon.DuelMoves.MOVES[moves[modal.slot]]
    local nick = addon.Utility.Escape(addon.AzeCaught.ShownName(teachCompanion))
    Widgets.FitText(widgets.dialogTitle, Format(Text["Replace {move} on {nick}"], { move = old and old.name or "?", nick = nick }), 0.75)
    -- step 1: the books
    local rows = AbilitiesView.BookRows(teachCompanion)
    local busy = AbilitiesView.Busy()
    if modal.step == "choose" then
        Widgets.FitText(widgets.choosePrompt, Text["Choose a spellbook:"], 0.8)
        if layout.byName.chooseEmpty then
            Widgets.FitText(widgets.chooseEmpty, Text["No spellbooks yet."], 0.8)
            Widgets.FitText(widgets.chooseHint, Text["Weekly tasks pay them."], 0.8)
        end
    end
    for index, row in ipairs(widgets.choices) do
        local prefix = "choice" .. index
        local data = modal.step == "choose" and rows[index + modal.offset] or nil
        local shown = place(row, prefix)
        row.data = shown and data or nil
        place(row.icon, prefix .. "Icon"); place(row.name, prefix .. "Name"); place(row.element, prefix .. "Element")
        place(row.stats, prefix .. "Stats"); place(row.mark, prefix .. "Mark")
        if shown and data then
            local ability = data.ability
            data.refusal = DuelAbilities.TeachRefusal(teachCompanion, modal.slot, ability.id, busy)
            SetTextureOr(row.icon, ability.icon, { 0.6, 0.6, 0.6 })
            Widgets.FitText(row.name, data.item.name, 0.8)
            local color = DuelAbilities.RARITIES[ability.rarity].color
            row.name:SetTextColor(color[1], color[2], color[3])
            local info = DuelAbilities.ELEMENT_INFO[ability.element]
            SetTextureOr(row.element, info.icon, info.color)
            row.stats:SetText(shortStats(ability))
            row:SetEnabled(data.refusal == nil)
            row:SetAlpha(data.refusal and 0.45 or 1)
            if data.refusal then
                SetTextureOr(row.mark, data.refusal == "known" and AbilitiesView.ICONS.known or AbilitiesView.ICONS.refused,
                    data.refusal == "known" and { 0.3, 0.9, 0.3 } or { 0.95, 0.3, 0.25 })
            else
                row.mark:Hide()
            end
        end
    end
    -- step 2: old and new side by side, the warnings, Learn
    local item = modal.step == "compare" and modal.bookID and addon.Items.Get(modal.bookID)
    local new = item and addon.DuelMoves.MOVES[item.ability]
    local marks = new and addon.Model.DuelMoveCompare(old, new)
    fillCompareCard(widgets.oldCard, item and "oldCard" or "none", place, item and old or nil)
    fillCompareCard(widgets.newCard, item and "newCard" or "none", place, new, marks)
    if not item then return end
    Widgets.FitText(widgets.forgetLabel, Text["Forget"], 0.8)
    Widgets.FitText(widgets.learnLabel, Text["Learn"], 0.8)
    Widgets.FitText(widgets.warning, Format(Text["{move} is gone for good. The book is used up."], { move = old and old.name or "?" }), 0.7)
    if layout.byName.noAttack then
        Widgets.FitText(widgets.noAttack, Format(Text["{nick} would have no attack left."], { nick = nick }), 0.7)
    end
    widgets.learn:SetLabel(Text["Learn"])
    widgets.learn:SetEnabled(not busy)
end

addon.Events.On("ITEMS_CHANGED", function()
    if widgets.panel and widgets.panel:IsVisible() then AbilitiesView.Refresh() end
end)
