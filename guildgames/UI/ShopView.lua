local addonName, addon = ...

-- The AzeCaught Shop (in the Shop window, UI/ShopWindow.lua) and the Inventory tab of the AzeCaught panel. Shop: every
-- catalog item by group, with price, owned count and a Buy button. Inventory: the owned items by group with a Use button (a trap is used on the
-- current target, a charm is equipped in the one charm slot, a game item is used in its game). Refusals and results
-- show in the view's status line. Logic: Core/Minigames/Items.lua. The Shop has two sections, switched at its top:
-- Items (the catalog list) and Spellbooks (today's 8 books, UI/BookShopView.lua); the Shop's parts are placed from
-- ShopView.Layout (docs/ui-rules.md).
---@class ShopViewModule
local ShopView = {}
addon.ShopView = ShopView

local Items = addon.Items
local Text, Format = addon.Text, addon.Locale.Format
local money = addon.Model.MoneyText

local ROW_HEIGHT, HEADER_HEIGHT, ICON_SIZE = 44, 18, 32
local LIST_TOP, LIST_HEIGHT = -42, 268
local widgets = { shop = {}, inventory = {} }
ShopView.widgets = widgets
ShopView.section = "items"   -- the Shop's section: "items" or "books"
ShopView.WIDTH, ShopView.HEIGHT = 300, 356
ShopView.ICON = "Interface\\Icons\\INV_Misc_Coin_02"

---@class ShopLayoutOptions
---@field section? "items"|"books"
---@field offers? integer today's offers (books)
---@field sold? table<integer, boolean> sold offer slots (books)

-- Every part of the Shop window for a state, in pixels from its top left: the 36 px header (icon, title, my AzeCoin,
-- close), the section switch, the item list or the book offers (layer row: the parts of an offer row), the status line.
---@param options? ShopLayoutOptions
---@return { width: number, height: number, rects: table[], byName: table<string, table> }
function ShopView.Layout(options)
    options = options or {}
    local rects, byName = {}, {}
    local function add(name, layer, left, top, right, bottom)
        local rect = { name = name, layer = layer, left = left, top = top, right = right, bottom = bottom }
        rects[#rects + 1] = rect
        byName[name] = rect
    end
    add("icon", "view", 6, 6, 30, 30)
    add("title", "view", 36, 10, 130, 26)
    add("gold", "view", 134, 10, 262, 26)
    add("close", "view", 270, 6, 294, 30)
    add("itemsTab", "view", 8, 42, 148, 60)
    add("booksTab", "view", 152, 42, 292, 60)
    add("booksStar", "badge", 276, 45, 288, 57)
    add("status", "view", 8, 336, 292, 350)
    if options.section ~= "books" then
        add("list", "view", 4, 64, 294, 332)
        return { width = ShopView.WIDTH, height = ShopView.HEIGHT, rects = rects, byName = byName }
    end
    add("clock", "view", 8, 66, 22, 80)
    add("countdown", "view", 26, 66, 292, 80)
    -- one line per offer: the book icon in its rarity border, element, name (in the rarity colour), the "nobody can
    -- learn it" warning, price, Buy or the Sold mark
    local slots = #addon.BookShop.SLOTS
    for slot = 1, math.min(options.offers or slots, slots) do
        local l, t = 8, 84 + (slot - 1) * 25
        local prefix = "offer" .. slot
        add(prefix, "view", l, t, l + 278, t + 23)
        add(prefix .. "Icon", "row", l + 3, t + 1, l + 24, t + 22)
        add(prefix .. "Element", "row", l + 28, t + 5, l + 42, t + 19)
        add(prefix .. "Name", "row", l + 46, t + 5, l + 147, t + 19)
        add(prefix .. "Fit", "row", l + 151, t + 5, l + 165, t + 19)
        add(prefix .. "Price", "row", l + 169, t + 5, l + 219, t + 19)
        if options.sold and options.sold[slot] then
            add(prefix .. "Sold", "row", l + 239, t + 1, l + 260, t + 22)
        else
            add(prefix .. "Buy", "row", l + 223, t + 1, l + 275, t + 22)
        end
    end
    return { width = ShopView.WIDTH, height = ShopView.HEIGHT, rects = rects, byName = byName }
end

-- Places `region` at layout rect `name` of `panel` (hidden without one). Returns whether it is shown.
---@param rects table<string, table>
---@param panel table
---@return fun(region: table|nil, name: string): boolean
function ShopView.Placer(rects, panel)
    return function(region, name)
        if not region then return false end
        local rect = rects[name]
        region:ClearAllPoints()
        if not rect then region:Hide() return false end
        region:SetPoint("TOPLEFT", panel, "TOPLEFT", rect.left, -rect.top)
        region:SetSize(rect.right - rect.left, rect.bottom - rect.top)
        region:Show()
        return true
    end
end

-- Switches the Shop's section.
---@param section "items"|"books"
function ShopView.SelectSection(section)
    ShopView.section = section == "books" and "books" or "items"
    ShopView.ShowStatus("shop", "")
    ShopView.Refresh("shop")
end

---@param reason string|nil
---@return string
local function buyRefusalText(reason)
    if reason == "funds" then return Text["Not enough AzeCoin."] end
    if reason == "stack" then return Text["You cannot carry more of it."] end
    if reason == "daily" then return Text["You bought the most for today. More tomorrow."] end
    if reason == "readonly" then return Text["Saved data is read-only in this session."] end
    return Text["This item is not sold."]
end
ShopView.BuyRefusalText = buyRefusalText

-- Why an item of the inventory could not be used (the care, arena and game items; catch items explain themselves).
---@param reason string|nil
---@return string
local function useRefusalText(reason)
    if reason == "none" then return Text["You have no companion."] end
    if reason == "asleep" then return Text["Your companion is asleep."] end
    if reason == "full" then return Text["Your companion needs nothing of it now."] end
    if reason == "running" then return Text["It is still running."] end
    if reason == "maximum" then return Text["Your companion cannot get more hearts."] end
    if reason == "busy" then return Text["Not during a duel."] end
    if reason == "rested" then return Text["Your companions are all rested."] end
    if reason == "stack" then return Text["You cannot carry more of it."] end
    if reason == "readonly" then return Text["Saved data is read-only in this session."] end
    return Text["This item cannot be used here."]
end
ShopView.UseRefusalText = useRefusalText

-- Where an item is used when not from the inventory (nil: the inventory's button uses it).
---@param item ItemDefinition
---@return string|nil
local function usedElsewhere(item)
    if item.kind == "runner" then return Text["Choose it beside the start icon of Companion Dash."] end
    if item.kind == "survivor" then return Text["Use it during a Companion Survivor run."] end
    if item.kind == "trap" then return Text["Use it with your target selected."] end
    if item.kind == "battle" then return Text["Use it from the Items menu of a companion duel."] end
    if item.kind == "spellbook" then return Text["Teach it in the Abilities view: click one of a companion's moves."] end
    return nil
end
---@param view "shop"|"inventory"
---@param text string
function ShopView.ShowStatus(view, text)
    if widgets[view].status then widgets[view].status:SetText(text) end
end

------------------------------------------------------------------ rows

---@param parent table
---@param view "shop"|"inventory"
---@return table row
local function createRow(parent, view)
    local Widgets = addon.UI.Widgets
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(286, ROW_HEIGHT)
    row:EnableMouse(true)
    local hover = row:CreateTexture(nil, "BACKGROUND"); hover:SetAllPoints(); hover:SetColorTexture(1, 1, 1, 0.05)
    row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(ICON_SIZE, ICON_SIZE); row.icon:SetPoint("LEFT", 4, 0)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.name = Widgets.CreateFontString(row, "GameFontNormal", "LEFT")
    row.name:SetPoint("TOPLEFT", 42, -4); row.name:SetWidth(196)
    row.effect = Widgets.CreateFontString(row, "GameFontHighlightSmall", "LEFT")
    row.effect:SetPoint("TOPLEFT", 42, -19); row.effect:SetWidth(176); row.effect:SetHeight(22)
    pcall(row.effect.SetJustifyV, row.effect, "TOP")
    row.detail = Widgets.CreateFontString(row, "GameFontHighlightSmall", "RIGHT")
    row.detail:SetPoint("TOPRIGHT", -4, -6); row.detail:SetWidth(60)
    row.action = Widgets.CreateButton(row, view == "shop" and Text["Buy"] or Text["Use"], 62, 18, function()
        if view == "shop" then ShopView.Buy(row.itemID) else ShopView.Use(row.itemID) end
    end)
    row.action:SetPoint("BOTTOMRIGHT", -4, 4)
    row:SetScript("OnEnter", function(self)
        if self.trophy and GameTooltip then   -- a boss trophy: the boss, when it was won
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(Format(Text["Trophy: {name}"], { name = addon.Utility.Escape(self.trophy.name) }), 1, 0.82, 0)
            GameTooltip:AddLine(Text["Won in a companion duel against this world boss. Not usable, not tradable."], 1, 1, 1, true)
            if self.trophy.at then
                GameTooltip:AddLine(Format(Text["Trophy won {ago}"], { ago = addon.UI.Widgets.TimeAgo(self.trophy.at) }), 0.7, 0.7, 0.7)
            end
            GameTooltip:Show()
            return
        end
        local item = Items.Get(self.itemID)
        if not GameTooltip or not item then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local ability = item.ability and addon.DuelAbilities.Get(item.ability)
        if ability then
            local color = addon.DuelAbilities.RARITIES[ability.rarity].color
            GameTooltip:SetText(item.name, color[1], color[2], color[3])
            GameTooltip:AddLine(addon.Model.DuelMoveStats(ability), 1, 0.82, 0)
            local learners = addon.Model.DuelLearnersText(ability)
            if learners then GameTooltip:AddLine(learners, 1, 0.5, 0.5, true) end
            if ability.retired then GameTooltip:AddLine(Text["No longer teachable."], 0.6, 0.6, 0.6) end
            local flavor = addon.DuelAbilities.Flavor(ability, addon.CreatureLibrary.clientLocale)
            if flavor then GameTooltip:AddLine(flavor, 0.85, 0.72, 0.45, true) end
        else
            GameTooltip:SetText(item.name)
        end
        GameTooltip:AddLine(Items.EffectText(item), 1, 1, 1, true)
        if not item.unlisted then
            GameTooltip:AddLine(Format(Text["Price: {gold}"], { gold = addon.Model.MoneyWords(item.price) }), 1, 0.82, 0)
        end
        local where = usedElsewhere(item)
        if where then GameTooltip:AddLine(where, 0.7, 0.7, 0.7, true) end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    return row
end

---@param parent table
---@return table header
local function createHeader(parent)
    local header = addon.UI.Widgets.CreateFontString(parent, "GameFontNormalSmall", "LEFT")
    header:SetWidth(280); header:SetHeight(HEADER_HEIGHT)
    return header
end

------------------------------------------------------------------ build

-- One view: the gold line, a scrolling list of group headers and item rows, the empty hint and the status line.
---@param panel table
---@param view "shop"|"inventory"
local function buildView(panel, view)
    local Widgets = addon.UI.Widgets
    local parts = widgets[view]
    parts.panel = panel
    parts.gold = Widgets.CreateFontString(panel, "GameFontHighlightSmall", view == "shop" and "RIGHT" or "LEFT")
    parts.gold:SetPoint("TOPLEFT", 8, -26); parts.gold:SetWidth(284)
    if view == "shop" then
        parts.itemsTab = Widgets.CreateButton(panel, Text["Items"], 92, 18, function() ShopView.SelectSection("items") end)
        parts.booksTab = Widgets.CreateButton(panel, Text["Spellbooks"], 92, 18, function() ShopView.SelectSection("books") end)
        parts.booksStar = panel:CreateTexture(nil, "OVERLAY")
        addon.UIHelpers.SetTextureOr(parts.booksStar, addon.BookShopView.STAR_ICON, { 1, 0.82, 0.2 })
    end
    local scroll = CreateFrame("ScrollFrame", nil, panel)
    scroll:SetPoint("TOPLEFT", 4, LIST_TOP); scroll:SetSize(290, LIST_HEIGHT)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(290, LIST_HEIGHT)
    scroll:SetScrollChild(content)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local maximum = math.max(0, (parts.contentHeight or 0) - LIST_HEIGHT)
        local offset = addon.Utility.Clamp((tonumber(self:GetVerticalScroll()) or 0) - delta * ROW_HEIGHT, 0, maximum)
        self:SetVerticalScroll(offset)
    end)
    parts.scroll, parts.content, parts.rows, parts.headers = scroll, content, {}, {}
    parts.empty = Widgets.CreateFontString(panel, "GameFontDisableSmall", "CENTER")
    parts.empty:SetPoint("TOP", 0, -120); parts.empty:SetWidth(260)
    parts.empty:SetText(view == "shop" and "" or Text["Nothing here yet. Buy items at an innkeeper."])
    parts.empty:Hide()
    parts.status = Widgets.CreateFontString(panel, "GameFontHighlightSmall", "CENTER")
    parts.status:SetPoint("TOP", 0, -318); parts.status:SetWidth(290)
    if view == "shop" then addon.BookShopView.Build(panel) end
end

function ShopView.BuildShop(panel) buildView(panel, "shop") end
function ShopView.BuildInventory(panel) buildView(panel, "inventory") end

------------------------------------------------------------------ refresh

-- The entries of a view by group: { header = group } and { item, count } in catalog order.
---@param view "shop"|"inventory"
---@return table[]
function ShopView.Entries(view)
    local entries = {}
    for _, group in ipairs(Items.GROUPS) do
        local list = {}
        if view == "shop" then
            for _, item in ipairs(Items.CATALOG) do
                if item.group == group.id and not item.unlisted then list[#list + 1] = { item = item, count = Items.Count(item.id) } end
            end
        else
            list = Items.Owned(group.id)
        end
        if #list > 0 then
            entries[#entries + 1] = { header = group }
            for _, entry in ipairs(list) do entries[#entries + 1] = entry end
        end
    end
    if view == "inventory" then   -- boss trophies: one per world boss beaten in a companion duel, newest first
        local first = true
        for _, row in ipairs(addon.NpcDuels.Shelf(addon.CreatureLibrary.clientLocale)) do
            if row.at then
                if first then entries[#entries + 1], first = { header = { id = "trophies", name = Text["Boss trophies"] } }, false end
                entries[#entries + 1] = { trophy = row }
            end
        end
    end
    return entries
end

---@param view "shop"|"inventory"
function ShopView.Refresh(view)
    local parts = widgets[view]
    if not parts.panel then return end
    local myName = addon.Utility.Me()
    if view == "shop" then
        addon.UI.Widgets.FitText(parts.gold, money(addon.Wallet.Balance(myName)), 0.8)
        local books = ShopView.section == "books"
        local layout = ShopView.Layout(addon.BookShopView.LayoutOptions(books))
        local place = ShopView.Placer(layout.byName, parts.panel)
        for _, key in ipairs({ "itemsTab", "booksTab", "gold", "status" }) do place(parts[key], key) end
        parts.itemsTab:SetSelected(not books); parts.booksTab:SetSelected(books)
        place(parts.booksStar, "booksStar")
        parts.booksStar:SetShown(addon.BookShop.IsLegendaryDay(addon.BookShop.Today(addon.Utility.Now())))
        if place(parts.scroll, "list") then parts.content:SetWidth(layout.byName.list.right - layout.byName.list.left) end
        addon.BookShopView.Refresh(layout, place)
        if books then parts.empty:Hide() return end
    else
        parts.gold:SetText(Format(Text["Your pool: {gold}"], { gold = money(addon.Wallet.Balance(myName)) }))
    end
    local entries = ShopView.Entries(view)
    local y, rowIndex, headerIndex = 0, 0, 0
    for _, entry in ipairs(entries) do
        if entry.header then
            headerIndex = headerIndex + 1
            local header = parts.headers[headerIndex] or createHeader(parts.content)
            parts.headers[headerIndex] = header
            header:ClearAllPoints(); header:SetPoint("TOPLEFT", 4, -y)
            local title = entry.header.name
            if view == "inventory" and entry.header.id == "charms" then
                -- the charm group is the one charm slot: what is equipped
                local equipped = Items.Equipped()
                title = title .. "  |cffb0b0b0" .. (equipped and Format(Text["Equipped: {item}"], { item = equipped.name })
                    or Text["Nothing equipped (one slot)"]) .. "|r"
            elseif view == "inventory" and entry.header.id == "trinkets" then
                -- the trinket group is the one trinket slot: what is worn
                local worn = Items.Worn()
                title = title .. "  |cffb0b0b0" .. (worn and Format(Text["Worn: {item}"], { item = worn.name })
                    or Text["Nothing worn (one slot)"]) .. "|r"
            end
            header:SetText(title); header:Show()
            y = y + HEADER_HEIGHT
        else
            rowIndex = rowIndex + 1
            local row = parts.rows[rowIndex] or createRow(parts.content, view)
            parts.rows[rowIndex] = row
            row:ClearAllPoints(); row:SetPoint("TOPLEFT", 0, -y)
            row.trophy = entry.trophy
            if entry.trophy then
                row.itemID = nil
                addon.UIHelpers.SetTextureOr(row.icon, addon.NpcDuels.TROPHY_ICON, { 1, 0.82, 0.2 })
                row.name:SetText(addon.Utility.Escape(entry.trophy.name)); row.name:SetTextColor(1, 0.5, 0)
                row.effect:SetText(Text["Boss trophy"])
                row.detail:SetText("")
                row.action:Hide()
            end
            local item = entry.item
            if item then
                row.itemID = item.id
                addon.UIHelpers.SetTextureOr(row.icon, item.icon, { 0.8, 0.6, 0.3 })
                row.effect:SetText(Items.EffectText(item))
                local dailyLeft = view == "shop" and Items.DailyLeft(item.id)
                if dailyLeft then
                    row.effect:SetText(Items.EffectText(item) .. " |cffb0b0b0" .. Format(Text["Left today: {n} of {max}"],
                        { n = dailyLeft, max = item.daily }) .. "|r")
                end
                if view == "shop" then
                    -- the owned count after the name: the right side holds the price and the Buy button
                    row.name:SetText(item.name .. (entry.count > 0 and (" |cffb0b0b0" .. Format(Text["Owned: {n}"], { n = entry.count }) .. "|r") or ""))
                    row.detail:SetText(money(item.price))
                    row.action:SetEnabled(Items.BuyRefusal(item.id, myName) == nil)
                else
                    local suffix = ""
                    if item.kind == "charm" and Items.Equipped() == item then
                        suffix = " |cff66ff66" .. Text["(equipped)"] .. "|r"
                    elseif item.kind == "trinket" and Items.Worn() == item then
                        suffix = " |cff66ff66" .. Text["(worn)"] .. "|r"
                    elseif item.kind == "arenaBuff" and (Items.ArenaBuffs()[item.id] or 0) > 0 then
                        suffix = " |cff66ff66" .. Format(Text["({n} fights left)"], { n = Items.ArenaBuffs()[item.id] }) .. "|r"
                    end
                    row.name:SetText(item.name .. suffix)
                    row.detail:SetText("x" .. entry.count)
                    if item.kind == "charm" then
                        row.action:SetLabel(Items.Equipped() == item and Text["Take off"] or Text["Equip"])
                    elseif item.kind == "trinket" then
                        row.action:SetLabel(Items.Worn() == item and Text["Take off"] or Text["Put on"])
                    else
                        row.action:SetLabel(Text["Use"])
                    end
                    row.action:SetEnabled(item.kind ~= "runner" and item.kind ~= "survivor" and item.kind ~= "battle")
                    row.action:SetShown(item.kind ~= "spellbook")
                    if item.ability then
                        local ability = addon.DuelAbilities.Get(item.ability)
                        local color = ability.retired and { 0.5, 0.5, 0.5 } or addon.DuelAbilities.RARITIES[ability.rarity].color
                        row.name:SetTextColor(color[1], color[2], color[3])
                    else
                        row.name:SetTextColor(1, 0.82, 0)   -- GameFontNormal
                    end
                end
            end
            row:Show()
            y = y + ROW_HEIGHT + 2
        end
    end
    for index = rowIndex + 1, #parts.rows do parts.rows[index]:Hide() end
    for index = headerIndex + 1, #parts.headers do parts.headers[index]:Hide() end
    parts.contentHeight = y
    parts.content:SetHeight(math.max(LIST_HEIGHT, y))
    parts.empty:SetShown(rowIndex == 0)
end

------------------------------------------------------------------ actions

-- Buys one item; the result or the refusal goes to the Shop's status line.
---@param itemID string
---@return boolean bought
function ShopView.Buy(itemID)
    local item = Items.Get(itemID)
    local count, reason = Items.Buy(itemID, addon.Utility.Me(), addon.Utility.Now())
    if count then
        ShopView.ShowStatus("shop", "|cff66ff66" .. Format(Text["Bought {item} for {gold}. You have {n}."],
            { item = item.name, gold = addon.Model.MoneyWords(item.price), n = count }) .. "|r")
        addon.Api.PlaySound(addon.Api.SoundKitFor({ "LOOTWINDOWCOINSOUND", "IG_MAINMENU_OPTION_CHECKBOX_ON" }))
        addon.Events.Fire("ITEMS_CHANGED")
    else
        ShopView.ShowStatus("shop", "|cffff4040" .. buyRefusalText(reason) .. "|r")
    end
    ShopView.Refresh("shop")
    return count ~= nil
end

-- Uses one item from the Inventory (a trap on the current target).
---@param itemID string
---@return boolean used
function ShopView.Use(itemID)
    local item = Items.Get(itemID)
    if not item then return false end
    if item.group == "catch" then
        local used = addon.CatchItems.UseItem(itemID)
        ShopView.ShowStatus("inventory", used and ("|cff66ff66" .. Format(Text["Used {item}."], { item = item.name }) .. "|r") or "")
        ShopView.Refresh("inventory")
        return used
    end
    local where = usedElsewhere(item)
    if where then
        ShopView.ShowStatus("inventory", where)
        return false
    end
    local ok, result = Items.Use(itemID, { myName = addon.Utility.Me(), now = addon.Utility.Now(), busy = addon.Duels.Busy() })
    if ok then
        local text = Format(Text["Used {item}."], { item = item.name })
        if item.kind == "charm" then
            text = result.equipped and Format(Text["Equipped: {item}"], { item = item.name }) or Format(Text["Took off {item}."], { item = item.name })
        elseif item.kind == "trinket" then
            text = result.worn and Format(Text["Worn: {item}"], { item = item.name }) or Format(Text["Took off {item}."], { item = item.name })
        elseif item.kind == "rest" then
            text = Format(Text["Your companions are rested ({count})."], { count = #result.rested })
            addon.Print(text)
            addon.Api.PlaySoundNamed(addon.InnkeeperTab.HEAL_SOUND)
        elseif item.kind == "bookBox" then
            local ability = addon.DuelAbilities.Get(result.book.ability)
            local color = addon.DuelAbilities.RARITIES[ability.rarity].color
            local name = ("|cff%02x%02x%02x%s|r"):format(color[1] * 255, color[2] * 255, color[3] * 255, result.book.name)
            text = Format(Text["The tome became {book}."], { book = name })
            addon.Print(text)
        end
        ShopView.ShowStatus("inventory", "|cff66ff66" .. text .. "|r")
        addon.Api.PlaySound(addon.Api.SoundKitFor({ "IG_ABILITY_ICON_DROP", "IG_MAINMENU_OPTION_CHECKBOX_ON" }))
        addon.Events.Fire("ITEMS_CHANGED")
        if item.kind == "care" or item.boost == "care" or item.kind == "rest" then addon.Events.Fire("CAUGHT_CHANGED") end
        if item.kind == "heart" then
            addon.Events.Fire("CAUGHT_CHANGED")
            addon.Catcher.PublishSoon(false)
        end
    else
        ShopView.ShowStatus("inventory", "|cffff4040" .. useRefusalText(result) .. "|r")
    end
    ShopView.Refresh("inventory")
    return ok and true or false
end

addon.Events.On("ITEMS_CHANGED", function()
    for _, view in ipairs({ "shop", "inventory" }) do
        local panel = widgets[view].panel
        if panel and panel:IsVisible() then ShopView.Refresh(view) end
    end
end)
