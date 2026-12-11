local addonName, addon = ...

-- The Spellbooks section of the AZEcaught Shop: today's books (one line each: the ability icon in a rarity border, the
-- element, the name in the rarity colour, price, Buy or the Sold mark; element and rarity by name in the tooltip) and
-- a clock with the time until the next day's books. A buy
-- makes the Abilities tab glow. Placed from ShopView.Layout; logic in Core/Minigames/BookShop.lua.
---@class BookShopViewModule
local BookShopView = {}
addon.BookShopView = BookShopView
local Text, Format = addon.Text, addon.Locale.Format

BookShopView.STAR_ICON = "Interface\\Icons\\Spell_Holy_Excorcism"   -- a legendary day (Shop tab and section switch)
BookShopView.CLOCK_ICON = "Interface\\Icons\\INV_Misc_PocketWatch_01"
BookShopView.SOLD_ICON = "Interface\\RaidFrame\\ReadyCheck-Ready"
BookShopView.FIT_ICON = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew"

local widgets = {}
BookShopView.widgets = widgets
-- the day the rows were drawn for (a buy names it, so a card from yesterday is refused)
BookShopView.shownDay = nil

local function now() return addon.Utility.Now() end

-- Why a book could not be bought (the Shop's status line).
---@param reason string|nil
---@return string
function BookShopView.RefusalText(reason)
    if reason == "changed" then return Text["The offer changed."] end
    if reason == "sold" then return Text["Sold: you bought it today."] end
    if reason == "funds" then return Text["Not enough AzeCoin."] end
    if reason == "stack" then return Text["You cannot carry more of it."] end
    if reason == "readonly" then return Text["Saved data is read-only in this session."] end
    return Text["This item is not sold."]
end

-- Whether none of my companions may learn `ability` (its row warns, the offer stays).
---@param ability DuelAbility
---@return boolean
function BookShopView.NoneFits(ability)
    for _, companion in ipairs(addon.AzeCaught.Roster()) do
        if addon.DuelAbilities.CanLearn(ability.id, addon.DuelAbilities.TypeOf(companion)) then return false end
    end
    return true
end

-- The Shop layout options of the section now (`books`: the Spellbooks section is shown).
---@param books boolean
---@return ShopLayoutOptions
function BookShopView.LayoutOptions(books)
    if not books then return { section = "items" } end
    local day = addon.BookShop.Today(now())
    local offers, sold = addon.BookShop.Offers(day), {}
    for index, offer in ipairs(offers) do sold[index] = addon.BookShop.Sold(day, offer.slot) end
    return { section = "books", offers = #offers, sold = sold }
end

---@param owner table
---@param lines function returns title, colour, then lines { text, colour? }
local function tooltip(owner, lines)
    owner:EnableMouse(true)
    owner:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        local title, color, rest = lines()
        if not title then return end
        color = color or { 1, 0.82, 0 }
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, color[1], color[2], color[3])
        for _, line in ipairs(rest or {}) do
            local lineColor = line[2] or { 1, 1, 1 }
            GameTooltip:AddLine(line[1], lineColor[1], lineColor[2], lineColor[3], true)
        end
        GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

-- The tooltip of an offer: the book in its rarity colour, the ability's numbers and text, who may learn it.
---@param offer BookOffer|nil
local function offerLines(offer)
    if not offer then return nil end
    local ability = offer.ability
    local item = addon.Items.Get(offer.bookID)
    local info, rarity = addon.DuelAbilities.ELEMENT_INFO[ability.element], addon.DuelAbilities.RARITIES[ability.rarity]
    local lines = { { info.name .. " - " .. rarity.name, rarity.color }, { addon.Model.DuelMoveStats(ability), { 1, 0.82, 0 } },
        { ability.description } }
    local learners = addon.Model.DuelLearnersText(ability)
    if learners then lines[#lines + 1] = { learners, { 1, 0.5, 0.5 } } end
    local flavor = addon.DuelAbilities.Flavor(ability, addon.CreatureLibrary.clientLocale)
    if flavor then lines[#lines + 1] = { flavor, { 0.85, 0.72, 0.45 } } end
    if BookShopView.NoneFits(ability) then lines[#lines + 1] = { Text["None of your companions can learn it yet."], { 1, 0.5, 0.3 } } end
    lines[#lines + 1] = { Text["Teach it in Abilities: click the move to replace."], { 0.6, 0.6, 0.6 } }
    return item and item.name or ability.name, addon.DuelAbilities.RARITIES[ability.rarity].color, lines
end

---@param panel table
---@param slot integer
---@return table row
local function buildRow(panel, slot)
    local Widgets = addon.UI.Widgets
    local row = CreateFrame("Frame", nil, panel)
    row.back = row:CreateTexture(nil, "BACKGROUND"); row.back:SetAllPoints(); row.back:SetColorTexture(1, 1, 1, 0.04)
    local holder = CreateFrame("Frame", nil, panel)   -- the icon with its rarity border
    holder.border = holder:CreateTexture(nil, "BACKGROUND"); holder.border:SetAllPoints()
    holder.icon = holder:CreateTexture(nil, "ARTWORK")
    holder.icon:SetPoint("TOPLEFT", 2, -2); holder.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    pcall(holder.icon.SetTexCoord, holder.icon, 0.08, 0.92, 0.08, 0.92)
    row.holder = holder
    row.element = panel:CreateTexture(nil, "ARTWORK")
    pcall(row.element.SetTexCoord, row.element, 0.08, 0.92, 0.08, 0.92)
    row.name = Widgets.CreateFontString(panel, "GameFontNormal", "LEFT")
    row.fit = CreateFrame("Frame", nil, panel)
    row.fit.icon = row.fit:CreateTexture(nil, "ARTWORK"); row.fit.icon:SetAllPoints()
    addon.UIHelpers.SetTextureOr(row.fit.icon, BookShopView.FIT_ICON, { 1, 0.6, 0.1 })
    tooltip(row.fit, function() return Text["None of your companions can learn it yet."] end)
    row.price = Widgets.CreateFontString(panel, "GameFontHighlightSmall", "RIGHT")
    row.buy = Widgets.CreateButton(panel, Text["Buy"], 68, 22, function()
        addon.Log.Protected("caught.ui", "a spellbook purchase failed", BookShopView.Buy, slot)
    end)
    row.sold = CreateFrame("Frame", nil, panel)
    row.sold.icon = row.sold:CreateTexture(nil, "ARTWORK"); row.sold.icon:SetAllPoints()
    addon.UIHelpers.SetTextureOr(row.sold.icon, BookShopView.SOLD_ICON, { 0.3, 0.9, 0.3 })
    tooltip(row.sold, function() return Text["Sold: you bought it today."] end)
    tooltip(row, function() return offerLines(row.offer) end)
    tooltip(holder, function() return offerLines(row.offer) end)
    row.buy:HookScript("OnEnter", function(self)
        if not (GameTooltip and row.refusal) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(BookShopView.RefusalText(row.refusal), 1, 0.4, 0.3)
        GameTooltip:Show()
    end)
    row.buy:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    -- the row only shows the tooltip: its controls lie above it, so the row never takes their clicks
    local level = addon.UIHelpers.FrameLevel(row) + 5
    for _, control in ipairs({ holder, row.fit, row.buy, row.sold }) do control:SetFrameLevel(level) end
    return row
end

-- Builds the section's parts into the Shop panel (ShopView places and shows them).
---@param panel table
function BookShopView.Build(panel)
    widgets.panel = panel
    widgets.clock = panel:CreateTexture(nil, "ARTWORK")
    addon.UIHelpers.SetTextureOr(widgets.clock, BookShopView.CLOCK_ICON, { 0.4, 0.7, 1 })
    widgets.countdown = addon.UI.Widgets.CreateFontString(panel, "GameFontHighlightSmall", "LEFT")
    local clockTip = CreateFrame("Frame", nil, panel)
    tooltip(clockTip, function() return Text["New spellbooks every day at 00:00 UTC."] end)
    widgets.clockTip = clockTip
    widgets.rows = {}
    for slot = 1, #addon.BookShop.SLOTS do widgets.rows[slot] = buildRow(panel, slot) end
    -- the purchase sparkles: above the rows, never taking a click
    widgets.particles = CreateFrame("Frame", nil, panel)
    widgets.particles:SetAllPoints(panel); widgets.particles:EnableMouse(false)
    widgets.particles:SetFrameLevel(addon.UIHelpers.FrameLevel(panel) + 20)
end

-- The purchase celebration on the bought book's icon: sparkles in its rarity colour, a ring for a legendary.
---@param slot integer
---@param offer BookOffer
local function celebrate(slot, offer)
    local row = widgets.rows and widgets.rows[slot]
    if not (row and widgets.particles) then return end
    local rarity = addon.DuelAbilities.RARITIES[offer.ability.rarity]
    local color = rarity and rarity.color or { 1, 0.85, 0.3 }
    local legendary = offer.ability.rarity == "legendary"
    addon.Animate.Burst("books:buy", widgets.particles, row.holder, 0, 0, { count = legendary and 26 or 16,
        duration = 0.9, speed = legendary and 120 or 90, gravity = 140, size = 12, color = color })
    if legendary then addon.Animate.Ring("books:buy", widgets.particles, row.holder, 20, 90, color, 0.6) end
end

-- Places the section for `layout` (the Shop's, through `place`); without book rects every part is hidden.
---@param layout table
---@param place function
function BookShopView.Refresh(layout, place)
    if not widgets.panel then return end
    local SetTextureOr, DuelAbilities, Widgets = addon.UIHelpers.SetTextureOr, addon.DuelAbilities, addon.UI.Widgets
    local day = addon.BookShop.Today(now())
    local books = layout.byName.clock ~= nil
    BookShopView.shownDay = books and day or nil
    place(widgets.clock, "clock"); place(widgets.countdown, "countdown"); place(widgets.clockTip, "countdown")
    BookShopView.RefreshCountdown()
    local offers = books and addon.BookShop.Offers(day) or {}
    for index, row in ipairs(widgets.rows) do
        local offer = offers[index]
        local prefix = "offer" .. index
        local shown = place(row, prefix)
        row.offer = shown and offer or nil
        place(row.holder, prefix .. "Icon"); place(row.element, prefix .. "Element"); place(row.name, prefix .. "Name")
        place(row.price, prefix .. "Price")
        place(row.buy, prefix .. "Buy"); place(row.sold, prefix .. "Sold")
        local fits = place(row.fit, prefix .. "Fit")
        if shown and offer then
            local ability = offer.ability
            local rarity = DuelAbilities.RARITIES[ability.rarity]
            local color = rarity.color
            row.holder.border:SetColorTexture(color[1], color[2], color[3], 0.95)
            SetTextureOr(row.holder.icon, ability.icon, color)
            local info = DuelAbilities.ELEMENT_INFO[ability.element]
            SetTextureOr(row.element, info.icon, info.color)
            Widgets.FitText(row.name, ability.name, 0.75)
            row.name:SetTextColor(color[1], color[2], color[3])
            row.price:SetText(addon.Model.MoneyText(offer.price))
            if fits then row.fit:SetShown(BookShopView.NoneFits(ability)) end
            -- Buy stays clickable: a refusal (not enough AzeCoin, ...) answers in the status line and its tooltip
            row.refusal = addon.BookShop.BuyRefusal(day, offer.slot, addon.Utility.Me(), now())
            row.buy:SetEnabled(true)
            row.buy:SetAlpha(row.refusal and 0.6 or 1)
        end
    end
end

-- The clock's text ("5h 12m"); a new day redraws the Shop.
function BookShopView.RefreshCountdown()
    if not widgets.countdown then return end
    local time = now()
    if BookShopView.shownDay and BookShopView.shownDay ~= addon.BookShop.Today(time) then
        addon.ShopView.Refresh("shop")
        return
    end
    widgets.countdown:SetText(Format(Text["New books in {time}"], { time = addon.Model.Duration(addon.BookShop.SecondsLeft(time)) }))
end

-- Buys the offer in row `slot` of the day the rows show; the result goes to the status line, the Abilities tab glows.
---@param slot integer
function BookShopView.Buy(slot)
    local day = BookShopView.shownDay or addon.BookShop.Today(now())
    local offer, reason = addon.BookShop.Buy(day, slot, addon.Utility.Me(), now())
    if offer then
        local item = addon.Items.Get(offer.bookID)
        addon.ShopView.ShowStatus("shop", "|cff66ff66" .. Format(Text["Bought {item}."], { item = item.name }) .. "|r")
        addon.Api.PlaySound(addon.Api.SoundKitFor({ "LOOTWINDOWCOINSOUND", "IG_MAINMENU_OPTION_CHECKBOX_ON" }))
        addon.Events.Fire("ITEMS_CHANGED")
        addon.AzeCaughtPanel.GlowView("abilities")
        celebrate(slot, offer)
    else
        addon.ShopView.ShowStatus("shop", "|cffff4040" .. BookShopView.RefusalText(reason) .. "|r")
    end
    addon.ShopView.Refresh("shop")
end
