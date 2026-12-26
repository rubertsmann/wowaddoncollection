local addonName, addon = ...

-- Standalone window: "Recipes" tab (filter, search, reagents, crafters, request), "Orders" tab (shared board),
-- "Misc Items" tab (recipe items with dibs, dungeon keys, raid attunements of guild members), "Quests" tab (quest
-- lines, each opened in UI/QuestLineWindow.lua), "Feedback" tab (messages
-- for the developer) and "Debug" tab (network trace, diagnostic export; in the live build only after /ps debug). The
-- tabs are one ordered list (tabDefinitions).
-- Plain frames only, except the secure profession and Craft buttons. Those live in UI/SecureDock.lua's holder while in
-- combat (a window with secure children is protected and could not be shown or hidden in combat), so the window can be
-- opened, closed and switched in a fight. All text goes through Text (Locales/); game names are resolved for this client by Model/Names.
-- tests/test_locale_files.lua fails on a hardcoded label.
---@class UIModule
local UI = {}
addon.UI = UI

local Text, Format, Plural = addon.Text, addon.Locale.Format, addon.Locale.Plural

-- widget helpers shared with other addons: LibGuildSync-1.0 Widgets (LibGuildSync/Widgets.lua)
local Widgets = LibStub("LibGuildSync-1.0").Widgets
local ROW_HEIGHT = Widgets.ROW_HEIGHT
local createFontString, createButton, setButtonLabel = Widgets.CreateFontString, Widgets.CreateButton, Widgets.SetButtonLabel
local createSelectableRow = Widgets.CreateSelectableRow
-- lists that follow the (resizable) window, the Recipes table
local Table, RecipeTable = addon.Table, addon.RecipeTable
local createScrollList = Table.CreateResizableList
-- the tab content starts below the title (the tabs are flaps on the right edge, UI/SideTabs.lua)
local TAB_CONTENT_TOP = 36
---@return table|nil the SavedVariables ui table (column, sort and window size settings)
local function interfaceSettings() return addon.db and addon.db.ui end
-- the four templates Widgets.TimeAgo reads from Text: Text["just now"], Text["{n}m ago"], Text["{n}h ago"], Text["{n}d ago"]
---@param timestamp integer|nil
---@return string
local function timeAgo(timestamp) return Widgets.TimeAgo(timestamp, Text) end
---@param frameName string
---@return table
local function createDialogFrame(frameName) return Widgets.CreateDialogFrame(frameName, addon.Log) end
local QUESTION_MARK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
-- profession icons by skill line id (the Professions mode of Misc Items; other members' icons are not readable)
local PROFESSION_ICONS = {
    [171] = "Interface\\Icons\\Trade_Alchemy", [164] = "Interface\\Icons\\Trade_BlackSmithing",
    [333] = "Interface\\Icons\\Trade_Engraving", [202] = "Interface\\Icons\\Trade_Engineering",
    [182] = "Interface\\Icons\\Trade_Herbalism", [165] = "Interface\\Icons\\Trade_LeatherWorking",
    [186] = "Interface\\Icons\\Trade_Mining", [393] = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
    [197] = "Interface\\Icons\\Trade_Tailoring", [185] = "Interface\\Icons\\INV_Misc_Food_15",
    [129] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice", [356] = "Interface\\Icons\\Trade_Fishing",
}
---@type { count: integer, showIcon: boolean, hideNumber: boolean } unseen orders shown by UI.SetNotice
local noticeState = { count = 0, showIcon = false, hideNumber = false, drops = 0 }

---@class WindowState
local windowState = {
    tab = "recipes",
    professions = {},              -- ticked canonical profession keys (Recipes tab profession menu); empty = all
    text = "",
    mineOnly = false,
    notLearned = false,            -- also the recipes nobody in scope knows (proven on Forever by the discovery data)
    categories = {},               -- checked category keys (Model.CategoryKey); empty = all
    players = {},                  -- checked character keys (Recipes tab Players menu); empty = everybody
    selectedRecipe = nil,
    reagentsOpened = {},           -- recipe id -> { [reagent tree line key] = true }: the broken-down reagent lines (session only)
    orderFilterIndex = 1,
    showClosed = false,
    selectedOrder = nil,
    selectedMailJob = nil,         -- job id selected on the Mail tab
    offerText = "",
    offerMyProfessionsOnly = false,
    selectedOffer = nil,
    selectedKey = nil,             -- Misc Items, Keys mode: item id
    selectedAttunement = nil,      -- Misc Items, Attunements mode: attunement key
    selectedReputation = nil,      -- Misc Items, Reputation mode: row key (owner#factionID)
    selectedFound = nil,           -- Misc Items, Found recipes mode: row key (finder#fact key)
    selectedProfessionLevel = nil, -- Misc Items, Professions mode: row key (owner#profession key)
    professionLevelPlayers = {},   -- Misc Items, Professions mode: checked player keys (none = everybody)
    professionLevelProfessions = {}, -- Misc Items, Professions mode: checked profession keys (none = every profession)
    selectedTrainer = nil,         -- Misc Items, Trainers mode: row key (npcID#profession key)
    trainerProfessions = {},       -- Misc Items, Trainers mode: checked profession keys (none = every profession)
    reputationFaction = nil,       -- Misc Items, Reputation mode: faction filter (nil = all)
    debugFilterIndex = 1,
    debugView = "trace",           -- "trace" (message log) | "names" (name check table)
}

---@return { [1]: OrderFilterKey, [2]: string }[]
local function orderFilters()
    return { { "all", Text["All"] }, { "open", Text["Open"] }, { "mine", Text["My requests"] }, { "crafting", Text["I'm crafting"] },
        { "can", Text["I can craft"] }, { "mailed", Text["Mailed"] } }
end
---@type table<OrderStatus, string>
local STATUS_COLOR = { open = "ffd100", claimed = "33ff99", mailed = "66ccff", done = "888888", cancelled = "ff5555" }
local MAILED_ICON = "|TInterface\\Icons\\INV_Letter_15:12|t "
---@param status OrderStatus
---@return string
local function statusLabel(status)
    local labels = { open = Text["Open"], claimed = Text["Claimed"], mailed = Text["Mailed"], done = Text["Done"],
        cancelled = Text["Cancelled"] }
    return labels[status] or status
end

---@return string|nil
local function me() return addon.Utility.Me() end
-- display form of a character name (realm hidden on my own realm)
---@param playerName string|nil
---@return string|nil
local function shortName(playerName) return addon.Utility.ShortName(playerName) end

---@param className string|nil
---@param label string
---@return string
local function inClassColor(className, label)
    local classColor = className and RAID_CLASS_COLORS and RAID_CLASS_COLORS[className]
    if classColor then return ("|cff%02x%02x%02x%s|r"):format(classColor.r * 255, classColor.g * 255, classColor.b * 255, label) end
    return label
end







------------------------------------------------------------------ frame

---@type table|nil the main window
local mainFrame
local recipeList, orderList, miscList
local refreshDebug   -- Debug tab (defined with the tab below)
local refreshFeedback   -- Feedback tab (defined with the tab below)
local refreshQuests   -- Quests tab (defined with the tab below)
-- the live build shows the Debug tab only after /ps debug (this session); the development build always
local debugTabUnlocked = false
---@return boolean
local function debugTabAvailable() return addon.IS_DEVELOPMENT_BUILD and true or debugTabUnlocked end
---@type table[] rows of the Misc Items table (OfferViewRow, KeyViewRow or AttunementViewRow, by currentMiscMode)
local currentMiscRows = {}
---@type MiscMode the mode currentMiscRows were built for
local currentMiscMode = "offers"
---@type TableCell[] the Misc Items table's current column positions
local miscCells = {}
---@type table<integer, boolean> items whose name the last Misc Items redraw could not read yet
local miscItemsMissing = {}
---@type boolean one of miscItemsMissing arrived since the last Misc Items redraw (redrawn debounced by the tab's OnUpdate)
local miscItemArrived = false
-- Api.ItemName for the Misc Items tab: remembers the items it could not name yet, so only their arrival redraws the tab
---@param itemID integer
---@return string|nil
local function miscItemName(itemID)
    local itemName = addon.Api.ItemName(itemID)
    if not itemName and type(itemID) == "number" then miscItemsMissing[itemID] = true end
    return itemName
end
---@type table recipe detail panel widgets
local detailPanel = {}

---@return ProfessionChoice[]
local function professionChoices() return addon.Model.Professions(addon.Store) end

-- client item data for categories and the free-text search (looked up when called; Api loads before UI)
---@type fun(recipeID: integer): string|nil effect text of a recipe without an item, defined with the recipe tooltip below
local recipeEffectText
---@type RecipeLookups
local itemLookups = {
    class = function(itemID) return addon.Api.ItemCategoryInformation(itemID) end,
    label = function(categoryKey) return addon.Api.CategoryLabel(categoryKey) end,
    groupLabel = function(groupID) return addon.Api.CategoryGroupLabel(groupID) end,
    text = function(itemID) return addon.ItemText.Get(itemID) end,
    itemDetails = function(itemID) return addon.Api.ItemDetails(itemID) end,   -- quality, item level, required level, vendor price
    auctionPrice = function(itemID) return addon.Api.AuctionPrice(itemID) end, -- nil without Auctionator
    effect = function(recipeID) return recipeEffectText(recipeID) end,          -- enchant effect text (search)
}
-- the same with craft costs (only while the craft price option is on and Auctionator is loaded)
---@type RecipeLookups
local craftPriceLookups = setmetatable({
    matPrice = function(itemID) return addon.Api.AuctionPrice(itemID), addon.Api.VendorPrice(itemID) end,
}, { __index = itemLookups })
---@type RecipeCell[] the Recipes table's current column positions
local recipeCells = {}
---@type boolean item data arrived since the last Recipes redraw (redrawn debounced by the tab's OnUpdate)
local itemInfoArrived = false

-- Modern menu dropdowns (Blizzard_Menu: WowStyle1DropdownTemplate, checkbox menus; present on Forever, see
-- docs/api-findings.md). nil when the client lacks them; callers then fall back to plain cycle buttons.
---@param parent table
---@param template string
---@param width number
---@return table|nil
local function createMenuDropdown(parent, template, width)
    local ok, dropdown = pcall(CreateFrame, "DropdownButton", nil, parent, template)
    if not ok or type(dropdown) ~= "table" or not dropdown.SetupMenu then
        addon.Log.Debug("window.dropdown", "the client has no menu dropdown; a cycle button is used", { template = template })
        return nil
    end
    dropdown:SetWidth(width)
    return dropdown
end

---@param dropdown table
---@param label string
local function setDropdownText(dropdown, label)
    if dropdown.SetLabel then dropdown:SetLabel(label)                 -- fallback button
    elseif dropdown.OverrideText then dropdown:OverrideText(label)
    elseif dropdown.SetText then dropdown:SetText(label)
    elseif dropdown.Text and dropdown.Text.SetText then dropdown.Text:SetText(label) end
end

------------------------------------------------------------------ profession scan buttons
-- The game only exposes a profession's recipes while its window is open, and addon code may not open it (blocked,
-- "Interface-Aktion auf Grund eines Addons fehlgeschlagen"). A REAL click on a secure button may: each button is the
-- macro "/cast <profession>". Opening the window triggers the normal scan, so one click per profession reads it.
---@class ProfessionBar
---@field buttons table[]
---@field rows OwnProfessionRow[]
---@field needsUpdateAfterCombat boolean
---@field clickedAt number|nil GetTime() of the last click
---@field loggedSpellbookSummary string|nil
local professionBar = { buttons = {}, rows = {}, needsUpdateAfterCombat = false }
local MAXIMUM_PROFESSION_BUTTONS = 5

---@param professionButton table
local function showProfessionButtonTooltip(professionButton)
    local professionRow = professionButton.professionRow
    if not professionRow then return end
    GameTooltip:SetOwner(professionButton, "ANCHOR_LEFT")
    GameTooltip:SetText(professionRow.name)
    GameTooltip:AddLine(("%d/%d"):format(professionRow.rank or 0, professionRow.max or 0), 1, 1, 1)
    if professionRow.count > 0 then
        GameTooltip:AddLine(Plural(professionRow.count, Text["{n} recipe"], Text["{n} recipes"]), 0.2, 1, 0.6)
    else
        GameTooltip:AddLine(Text["not scanned yet"], 1, 0.4, 0.4)
    end
    GameTooltip:AddLine(Text["Click to open this profession and read its recipes."], 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
end

-- Puts a Model.OpenAction on a secure button (out of combat only; the caller checks).
---@param secureButton table
---@param openAction { type: string, spell: integer|nil, macrotext: string|nil }
local function applyOpenAction(secureButton, openAction)
    secureButton:SetAttribute("type", openAction.type)
    secureButton:SetAttribute("spell", openAction.spell)
    secureButton:SetAttribute("macrotext", openAction.macrotext)
end

---@param parent table
---@param buttonIndex integer
---@return table|nil
local function createProfessionButton(parent, buttonIndex)
    -- created in the dock's holder; SecureDock.Register below moves it into the window (out of combat only)
    local ok, professionButton = pcall(CreateFrame, "Button", nil, addon.SecureDock.Holder(), "SecureActionButtonTemplate")
    if not ok or not professionButton then
        addon.Log.Error("window.professionBar", "a secure profession button could not be created", { error = tostring(professionButton) })
        return nil
    end
    professionButton:SetSize(RecipeTable.PROFESSION_ICONS.size, RecipeTable.PROFESSION_ICONS.size)
    professionButton:RegisterForClicks("AnyDown")   -- one cast per click (a second cast toggles the window closed); on Forever a secure action runs on the press, an "AnyUp"-only button casts nothing
    professionButton.icon = professionButton:CreateTexture(nil, "ARTWORK"); professionButton.icon:SetAllPoints()
    professionButton.recipeCountText = createFontString(professionButton, "GameFontNormalSmall", "RIGHT")
    professionButton.recipeCountText:SetPoint("BOTTOMRIGHT", 0, 1)
    professionButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    professionButton:SetScript("OnEnter", showProfessionButtonTooltip)
    professionButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- log every click (PostClick runs after the secure action; it does not touch it)
    professionButton:HookScript("PostClick", function(self)
        professionBar.clickedAt = GetTime and GetTime() or 0
        local professionRow = self.professionRow
        addon.Log.Debug("window.professionBar", "a profession button was clicked", {
            profession = professionRow and professionRow.name,
            casts = professionRow and addon.Model.DescribeOpenAction(addon.Model.OpenAction(professionRow)) })
    end)
    professionButton:Hide()
    local previousButton = professionBar.buttons[buttonIndex - 1]
    -- in the footer, left to right from the slot UI.LayoutFooter places (a plain frame: moving it needs no secure call)
    addon.SecureDock.Register(professionButton, parent, function(button)
        if buttonIndex == 1 or not previousButton then button:SetPoint("LEFT", mainFrame.professionSlot, "LEFT", 0, 0)
        else button:SetPoint("LEFT", previousButton, "RIGHT", RecipeTable.PROFESSION_ICONS.gap, 0) end
    end)
    return professionButton
end

-- true for 6 seconds after a click on a profession button (used to attribute the game's error messages)
---@return boolean
function UI.RecentBarClick()
    return professionBar.clickedAt ~= nil and GetTime and (GetTime() - professionBar.clickedAt) < 6 or false
end

-- once per profession set and session: what the spellbook says about each profession (names, ids, passive flag), so a
-- button that opens nothing (Skinning) can be diagnosed from SavedVariables without typing commands
---@param liveProfessions PlayerProfession[]
local function logSpellbookProfessions(liveProfessions)
    local professionSummaries = {}
    for _, liveProfession in ipairs(liveProfessions) do
        local spellSummaries = {}
        for _, spellBookEntry in ipairs(liveProfession.spellEntries or {}) do
            spellSummaries[#spellSummaries + 1] = ("%s#%s%s"):format(spellBookEntry.name, tostring(spellBookEntry.spellID),
                spellBookEntry.passive and "(passive)" or "")
        end
        professionSummaries[#professionSummaries + 1] = ("%s#%s offset=%s count=%s spells=[%s]"):format(liveProfession.name,
            tostring(liveProfession.id), tostring(liveProfession.spellOffset), tostring(liveProfession.spellCount),
            table.concat(spellSummaries, ","))
    end
    local summary = table.concat(professionSummaries, " ; ")
    if summary ~= professionBar.loggedSpellbookSummary then
        professionBar.loggedSpellbookSummary = summary
        addon.Log.Debug("window.professionBar", "own professions as the spellbook reports them", { professions = summary })
    end
end

-- Places the profession buttons' slot in the footer: right of the sync light, or at the footer's left end while the
-- light is switched off.
function UI.LayoutFooter()
    if not (mainFrame and mainFrame.professionSlot) then return end
    local slotLeft = 0
    for _, rect in ipairs(RecipeTable.FooterLayout(1, addon.SyncStatusButton.Shown())) do
        if rect.key == "icon1" then slotLeft = rect.left end
    end
    mainFrame.professionSlot:ClearAllPoints()
    mainFrame.professionSlot:SetPoint("LEFT", mainFrame.footer, "LEFT", slotLeft, 0)
end

-- Attributes and visibility of secure frames may not change in combat: then only the counters are updated and the
-- rest is applied when combat ends (PLAYER_REGEN_ENABLED).
local function refreshProfessionBar()
    if not mainFrame then return end
    local liveProfessions = addon.Api.GetPlayerProfessions() or {}
    logSpellbookProfessions(liveProfessions)
    professionBar.rows = addon.Model.OwnProfessions(addon.Store, me(), liveProfessions)
    local inCombat = addon.Api.InCombat()
    if inCombat then professionBar.needsUpdateAfterCombat = true end
    for buttonIndex = 1, MAXIMUM_PROFESSION_BUTTONS do
        local professionButton, professionRow = professionBar.buttons[buttonIndex], professionBar.rows[buttonIndex]
        if professionButton then
            if professionRow then
                professionButton.professionRow = professionRow
                professionButton.icon:SetTexture(professionRow.icon)
                professionButton.recipeCountText:SetText(professionRow.count)
                if professionRow.count > 0 then
                    professionButton.recipeCountText:SetTextColor(0.2, 1, 0.6); professionButton.icon:SetVertexColor(1, 1, 1)
                else
                    professionButton.recipeCountText:SetTextColor(1, 0.3, 0.3); professionButton.icon:SetVertexColor(1, 0.55, 0.55)
                end
                if not inCombat then
                    applyOpenAction(professionButton, addon.Model.OpenAction(professionRow))
                    professionButton:Show()
                end
            elseif not inCombat then
                professionButton.professionRow = nil
                professionButton:Hide()
            end
        end
    end
    if not inCombat then professionBar.needsUpdateAfterCombat = false end
    -- pulsing "<- CLICK HERE" to the right of the rightmost button while every profession is still at 0
    local rightmostButton = professionBar.buttons[math.min(#professionBar.rows, MAXIMUM_PROFESSION_BUTTONS)]
    if mainFrame.scanHint then
        if rightmostButton and addon.Model.NeedsScanHint(professionBar.rows) then
            mainFrame.scanHintText:ClearAllPoints()
            mainFrame.scanHintText:SetPoint("LEFT", rightmostButton, "RIGHT", RecipeTable.FOOTER.hintGap, 0)
            mainFrame.scanHint:Show()
        else
            mainFrame.scanHint:Hide()
        end
    end
    if mainFrame.recipesEmptyText then
        mainFrame.recipesEmptyText:SetShown(#professionChoices() == 0)
    end
end

-- the current Recipes tab filter; also used to build the category menu. Ticks of professions nobody holds any more
-- are dropped here.
---@return RecipeFilterState filter
---@return ProfessionChoice[] choices
local function currentRecipeFilter()
    local choices = professionChoices()
    windowState.professions = addon.Model.LiveProfessions(windowState.professions, choices) or {}
    return { professions = windowState.professions, text = windowState.text, mineOnly = windowState.mineOnly,
        notLearned = windowState.notLearned, me = me(), categories = windowState.categories, players = windowState.players },
        choices
end

local function refreshRecipes()
    if not mainFrame or windowState.tab ~= "recipes" then return end
    local filter, choices = currentRecipeFilter()
    setDropdownText(mainFrame.professionButton, addon.Model.ProfessionFilterLabel(windowState.professions, choices))
    local selectedCategoryCount = addon.Utility.Count(windowState.categories)
    setDropdownText(mainFrame.categoryButton, selectedCategoryCount > 0
        and Format(Text["Category ({n})"], { n = selectedCategoryCount }) or Text["Category"])
    local selectedPlayerCount = addon.Utility.Count(windowState.players)
    setDropdownText(mainFrame.playerButton, selectedPlayerCount > 0
        and Format(Text["Players ({n})"], { n = selectedPlayerCount }) or Text["Players"])
    local shownOptionCount = (windowState.mineOnly and 1 or 0) + (windowState.notLearned and 1 or 0)
    setDropdownText(mainFrame.showButton, shownOptionCount > 0
        and Format(Text["Show ({n})"], { n = shownOptionCount }) or Text["Show"])
    local lookups = addon.RecipeTable.CraftPricesOn(interfaceSettings()) and craftPriceLookups or itemLookups
    local recipeRows = addon.Model.BuildRecipeRows(addon.Store, filter, addon.Api.ItemName, lookups)
    RecipeTable.Sort(recipeRows, RecipeTable.GetSort(interfaceSettings()))
    itemInfoArrived = false
    RecipeTable.shownCount = #recipeRows   -- shown in the Name header
    recipeList:UpdateLayout()   -- the column choice may have changed in the options (and with it the table width)
    recipeList:SetData(recipeRows)
    -- nothing cached anywhere yet: say how to fill it (recipes are only readable while a profession window is open)
    mainFrame.recipesEmptyText:SetShown(#choices == 0)
end

------------------------------------------------------------------ reagent cost tree (Recipes tab detail panel)
local refreshReagentTree, createReagentLine   -- defined below / at build time
local REAGENT_LINE_HEIGHT, REAGENT_INDENT, REAGENT_TOGGLE_SIZE = 18, 12, 14
local COST_ROW_HEIGHT = 15
local COST_ROW_ORDER = { "buy", "reagents", "item", "difference" }
local COST_ICONS = { buy = "Interface\\Icons\\INV_Misc_Coin_02", reagents = "Interface\\Icons\\INV_Misc_Bag_08",
    gain = "Interface\\Icons\\Spell_ChargePositive", loss = "Interface\\Icons\\Spell_ChargeNegative" }

---@return integer the quantity in the Request box (1 when empty or 0)
local function requestQuantity()
    local quantity = detailPanel.quantityBox and tonumber(detailPanel.quantityBox:GetText())
    return (quantity and quantity >= 1) and math.floor(quantity) or 1
end

---@param recipeID integer|nil
---@return ReagentTree|nil
local function currentReagentTree(recipeID)
    if not recipeID then return nil end
    local opened = windowState.reagentsOpened[recipeID] or {}
    windowState.reagentsOpened[recipeID] = opened
    return addon.Model.ReagentTree(addon.Store, recipeID, requestQuantity(), opened, { heldCount = addon.Api.ItemCount,
        itemName = addon.Api.ItemName, priceOf = addon.Api.HasAuctionPrices() and addon.Api.AuctionPrice or nil, me = me() })
end

---@param recipeID integer|nil
refreshReagentTree = function(recipeID)
    local area = detailPanel.reagentArea
    if not area then return end
    local tree = currentReagentTree(recipeID)
    local lines = tree and tree.lines or {}
    for lineIndex, treeLine in ipairs(lines) do
        local line = detailPanel.reagentLines[lineIndex] or createReagentLine(area.content)
        detailPanel.reagentLines[lineIndex] = line
        line.treeLine, line.recipeID = treeLine, recipeID
        line:ClearAllPoints(); line:SetPoint("TOPLEFT", 0, -(lineIndex - 1) * REAGENT_LINE_HEIGHT)
        local indent = treeLine.depth * REAGENT_INDENT
        line.toggle:ClearAllPoints(); line.toggle:SetPoint("LEFT", indent, 0)
        line.toggle.text:SetText(treeLine.expanded and "-" or "+")
        line.toggle:SetShown(treeLine.expandable)
        line.icon:ClearAllPoints(); line.icon:SetPoint("LEFT", indent + REAGENT_TOGGLE_SIZE + 2, 0)
        line.icon:SetTexture(addon.Api.ItemIcon(treeLine.itemID) or QUESTION_MARK_ICON)
        line.icon:SetDesaturated(treeLine.have == 0)
        local nameColor = treeLine.covered and "808080" or treeLine.expanded and "aaaaaa" or "ffffff"
        line.label:SetText(("|cff%s%s|r  %s"):format(nameColor, treeLine.name, addon.Model.ComposeCountText(treeLine.have, treeLine.need)))
        local priceText = ""
        if treeLine.value and treeLine.value > 0 then
            priceText = (treeLine.covered and "|cff808080" or treeLine.expanded and "|cff99ccff" or "") .. addon.Model.MoneyText(treeLine.value)
        end
        line.price:SetText(priceText)
        line:Show()
    end
    for lineIndex = #lines + 1, #detailPanel.reagentLines do detailPanel.reagentLines[lineIndex]:Hide() end
    area:SetContentHeight(#lines * REAGENT_LINE_HEIGHT)
    -- the cost stack: one icon row per value, the explanation in its tooltip; rows without a value are left out
    local shownRows = {}
    if tree and tree.known and tree.priced then
        local unpricedMark = tree.unpriced > 0 and ("  |cff999999+%d|r|T%s:12|t"):format(tree.unpriced, QUESTION_MARK_ICON) or ""
        shownRows.buy = addon.Model.MoneyText(tree.toBuy) .. unpricedMark
        if tree.reagentValue then shownRows.reagents = addon.Model.MoneyText(tree.reagentValue) end
        if tree.itemValue then shownRows.item = addon.Model.MoneyText(tree.itemValue) end
        if tree.reagentValue and tree.itemValue then
            local difference = tree.itemValue - tree.reagentValue
            shownRows.difference = addon.Model.SignedMoneyText(difference)
            detailPanel.costRows.difference.icon:SetTexture(difference >= 0 and COST_ICONS.gain or COST_ICONS.loss)
        end
        detailPanel.costRows.buy.unpriced = tree.unpriced
        detailPanel.costRows.item.icon:SetTexture((tree.produces and addon.Api.ItemIcon(tree.produces)) or QUESTION_MARK_ICON)
    end
    local drawnRows, previous = {}, nil
    for _, rowKey in ipairs(COST_ROW_ORDER) do
        local row = detailPanel.costRows[rowKey]
        row:ClearAllPoints()
        if shownRows[rowKey] then
            row:SetPoint("TOPLEFT", previous or detailPanel.reagentArea, "BOTTOMLEFT", 0, previous and -1 or -4)
            row.value:SetText(shownRows[rowKey])
            row:Show()
            previous = row
            drawnRows[#drawnRows + 1] = rowKey
        else
            row:Hide()
        end
    end
    detailPanel.drawnTree = { lines = lines, rows = drawnRows }
end

-- + / - on a reagent line of the recipe: opens it, or folds it and every line under it.
---@param recipeID integer
---@param key string
function UI.ToggleReagentLine(recipeID, key)
    local opened = windowState.reagentsOpened[recipeID] or {}
    windowState.reagentsOpened[recipeID] = opened
    if opened[key] then
        for openedKey in pairs(opened) do
            if openedKey == key or openedKey:sub(1, #key + 1) == key .. ">" then opened[openedKey] = nil end
        end
    else
        opened[key] = true
    end
    if windowState.selectedRecipe == recipeID then refreshReagentTree(recipeID) end
end

-- What the reagent list of the detail panel shows: the shown line keys and the cost rows.
---@return { keys: string[], rows: string[] } rows: the cost rows shown ("buy", "reagents", "item", "difference")
function UI.ReagentTreeShown()
    local drawn = detailPanel.drawnTree or { lines = {}, rows = {} }
    local shown = { keys = {}, rows = drawn.rows }
    for _, treeLine in ipairs(drawn.lines) do shown.keys[#shown.keys + 1] = treeLine.key end
    return shown
end

local function refreshDetail()
    if not mainFrame or windowState.tab ~= "recipes" then return end
    local recipeID = windowState.selectedRecipe
    local recipeDetail = recipeID and addon.Model.RecipeDetail(addon.Store, recipeID, addon.Api.ItemCount, addon.Api.ItemName)
    detailPanel.title:SetText(recipeDetail and recipeDetail.name or Text["Select a recipe"])
    detailPanel.icon:SetTexture(recipeDetail and recipeDetail.icon or nil)
    -- the effect of a recipe without an item (enchant), one line under the title; full text in the tooltip
    local catalogEntry = recipeID and addon.Model.RecipeDetails(addon.Store, recipeID)
    local effectText = recipeID and not (catalogEntry and catalogEntry.produces) and recipeEffectText(recipeID)
    detailPanel.effectText:SetText(effectText and addon.Utility.Escape(effectText) or "")
    detailPanel.reagentsLabel:SetShown(recipeDetail ~= nil)
    refreshReagentTree(recipeID)
    detailPanel.noReagentsText:SetShown(recipeDetail ~= nil and #recipeDetail.reagents == 0)
    detailPanel.craftersLabel:SetShown(recipeDetail ~= nil)
    for lineIndex, crafterLine in ipairs(detailPanel.crafterLines) do
        local crafterRow = recipeDetail and recipeDetail.crafters[lineIndex]
        if crafterRow then
            crafterLine.crafterName = crafterRow.name
            crafterLine.label:SetText(("%s  |cffaaaaaa%s %d/%d, %s|r"):format(inClassColor(crafterRow.class, shortName(crafterRow.name)),
                crafterRow.professionName or crafterRow.profession, crafterRow.rank or 0, crafterRow.max or 0, timeAgo(crafterRow.rev)))
            crafterLine:Show()
        else
            crafterLine:Hide()
        end
    end
    local nobodyKnows = recipeDetail ~= nil and #recipeDetail.crafters == 0
    local moreText = recipeDetail and #recipeDetail.crafters > #detailPanel.crafterLines
        and Format(Text["+{n} more"], { n = #recipeDetail.crafters - #detailPanel.crafterLines }) or ""
    if nobodyKnows then moreText = Text["Nobody in the guild knows this recipe."] end
    -- the sections stack under the crafter lines that are shown
    local nextTop = -222 - 19 - math.min(recipeDetail and #recipeDetail.crafters or 0, #detailPanel.crafterLines) * 19
    detailPanel.moreCraftersText:SetText(moreText)
    detailPanel.moreCraftersText:ClearAllPoints()
    detailPanel.moreCraftersText:SetPoint("TOPLEFT", 0, nextTop)
    if moreText ~= "" then nextTop = nextTop - 16 end
    -- where to learn it: as many lines as fit above the request controls, the rest in the tooltip
    local sourceLines = recipeDetail and addon.Model.RecipeSourceLines(addon.Store, recipeID, addon.Api.ItemName, addon.Api.MapName) or {}
    local sourcesBox = detailPanel.sourcesBox
    sourcesBox.lines = sourceLines
    local shownLines = {}
    if #sourceLines > 0 then
        local roomForLines = math.floor((detailPanel.frame:GetHeight() + nextTop - 6 - 18 - 36) / 13)
        shownLines = addon.Model.FitLines(sourceLines, roomForLines, function(hiddenCount)
            return Format(Text["+{n} more sources"], { n = hiddenCount })
        end)
    end
    sourcesBox.text:SetText(table.concat(shownLines, "\n"))
    sourcesBox:ClearAllPoints()
    sourcesBox:SetPoint("TOPLEFT", 0, nextTop - 6)
    sourcesBox:SetHeight(18 + #shownLines * 13)
    sourcesBox:SetShown(#shownLines > 0)
    for _, requestWidget in ipairs({ detailPanel.quantityBox, detailPanel.noteBox, detailPanel.requestButton }) do
        requestWidget:SetShown(recipeDetail ~= nil)
    end
    if recipeDetail then
        local requestButton = detailPanel.requestButton
        requestButton.reason = nobodyKnows and Text["Nobody in the guild knows this recipe."] or nil
        requestButton:SetEnabled(not nobodyKnows)
        if requestButton.icon.SetDesaturated then requestButton.icon:SetDesaturated(nobodyKnows) end
        requestButton.icon:SetAlpha(nobodyKnows and 0.4 or 1)
    end
    local withBuyButtons = recipeDetail ~= nil and addon.AuctionatorBridge.IsAvailable()
    local rowLayout = addon.Model.RequestRowLayout(withBuyButtons)
    detailPanel.noteBox:SetWidth(rowLayout.note.width)
    detailPanel.requestButton:ClearAllPoints()
    detailPanel.requestButton:SetPoint("BOTTOMLEFT", detailPanel.frame, "BOTTOMLEFT", rowLayout.request.x, 7)
    local craftedItemID = catalogEntry and catalogEntry.produces
    local reasons = {
        buyItem = not craftedItemID and Text["This recipe makes no item that can be bought."] or nil,
        buyMats = recipeDetail and #recipeDetail.reagents == 0 and Text["No reagent data for this recipe yet."] or nil,
    }
    for key, buyButton in pairs(detailPanel.buyButtons) do
        buyButton:SetShown(withBuyButtons)
        if withBuyButtons then
            buyButton:ClearAllPoints()
            buyButton:SetPoint("BOTTOMLEFT", detailPanel.frame, "BOTTOMLEFT", rowLayout[key].x, 7)
            buyButton.reason = reasons[key]
            buyButton:SetEnabled(reasons[key] == nil)
            if buyButton.icon.SetDesaturated then buyButton.icon:SetDesaturated(reasons[key] ~= nil) end
            buyButton.icon:SetAlpha(reasons[key] and 0.4 or 1)
        end
    end
end

------------------------------------------------------------------ Craft button
-- Crafting needs the profession window open, and only a real click on a secure button may open it. So the
-- button has two modes, set out of combat: "open" = macro "/cast <profession>" (the window opens, then the ordered recipe
-- is selected), "craft" = no secure action, PostClick calls C_TradeSkillUI.CraftRecipe for the order's quantity.
local refreshOrders   -- defined below; the craft helpers call it
---@class CraftState
---@field mode "open"|"craft"|nil
---@field recipeID integer|nil
---@field quantity integer
---@field pendingSelection { recipeID: integer, clickedAt: number }|nil recipe to select once the window opens
---@field needsUpdateAfterCombat boolean
---@field lastClickAt number
---@field loggedRecipeID integer|nil
local craftState = { mode = nil, recipeID = nil, quantity = 1, pendingSelection = nil, needsUpdateAfterCombat = false, lastClickAt = 0 }

---@param selectedOrderRow OrderRow|nil
local function refreshCraftButton(selectedOrderRow)
    local craftButton = mainFrame and mainFrame.craftButton
    if not craftButton then return end
    -- secure frame: no attribute or state changes in combat
    if addon.Api.InCombat() then craftState.needsUpdateAfterCombat = true return end
    craftState.needsUpdateAfterCombat = false
    local craftTarget = selectedOrderRow and selectedOrderRow.canCraft
        and addon.Model.CraftTarget(addon.Store, me(), selectedOrderRow.recipeID, addon.Api.GetPlayerProfessions() or {})
    if not craftTarget then
        craftState.mode, craftState.recipeID = nil, nil
        craftButton:SetAttribute("type", nil)
        craftButton:SetLabel(Text["Craft"])
        craftButton:Disable()
        return
    end
    craftState.recipeID, craftState.quantity = selectedOrderRow.recipeID, selectedOrderRow.qty
    -- "craft" when the open profession window lists this recipe. A name compare failed in game (the button stayed on
    -- "/cast", and casting the open profession CLOSES its window: "Open profession works only sometimes").
    local openWindowHasRecipe = addon.Api.OpenWindowHasRecipe(selectedOrderRow.recipeID)
    local mode = openWindowHasRecipe and "craft" or "open"
    if mode ~= craftState.mode or selectedOrderRow.recipeID ~= craftState.loggedRecipeID then
        craftState.loggedRecipeID = selectedOrderRow.recipeID
        addon.Log.Debug("window.craft", "the Craft button changed mode", { mode = mode, recipeID = selectedOrderRow.recipeID,
            openProfession = addon.Api.OpenProfessionName(), target = craftTarget.spellName,
            tradeSkillOpen = addon.Api.open.tradeskill })
    end
    if openWindowHasRecipe then
        craftState.mode = "craft"
        craftButton:SetAttribute("type", nil)
        craftButton:SetLabel(Format(Text["Craft {qty}x"], { qty = selectedOrderRow.qty }))
    else
        craftState.mode = "open"
        applyOpenAction(craftButton, addon.Model.OpenAction(craftTarget))
        craftButton:SetLabel(Text["Open profession"])
    end
    craftButton:Enable()
end

local function onCraftButtonPostClick()
    local now = GetTime and GetTime() or 0
    if now - craftState.lastClickAt < 0.4 then return end   -- clicks are registered on down AND up: act once
    craftState.lastClickAt = now
    local recipeDisplayName = addon.Model.RecipeName(addon.Store, craftState.recipeID or 0)
    if craftState.mode == "open" then
        craftState.pendingSelection = { recipeID = craftState.recipeID, clickedAt = now }
        addon.Log.Information("window.craft", "the Craft button opens the profession for an order", { recipeID = craftState.recipeID })
    elseif craftState.mode == "craft" then
        local ok, errorMessage = addon.Api.CraftRecipe(craftState.recipeID, craftState.quantity)
        if ok then
            addon.Log.Information("window.craft", "crafting started from an order",
                { recipeID = craftState.recipeID, quantity = craftState.quantity })
            addon.Print(Format(Text["Crafting {qty}x {name}"], { qty = craftState.quantity, name = recipeDisplayName }))
        else
            addon.Log.Error("window.craft", "crafting from an order could not start",
                { recipeID = craftState.recipeID, quantity = craftState.quantity, error = tostring(errorMessage) })
            addon.Print(Text["Could not start crafting. The recipe is selected in the profession window: press its Create button."])
        end
    end
end

-- profession window opened or closed: select the pending recipe, then switch the button's mode
---@param isOpen boolean
local function onTradeSkillWindow(isOpen)
    local pendingSelection = craftState.pendingSelection
    if isOpen and pendingSelection and ((GetTime and GetTime() or 0) - pendingSelection.clickedAt) < 20 then
        local recipeID = pendingSelection.recipeID
        craftState.pendingSelection = nil
        C_Timer.After(0.5, function()
            local selected = addon.Api.SelectRecipe(recipeID)
            addon.Log.Debug("window.craft", "selecting the ordered recipe in the opened profession window",
                { recipeID = recipeID, selected = selected })
            if mainFrame and mainFrame:IsShown() then refreshOrders() end
        end)
    end
    if mainFrame and mainFrame:IsShown() then refreshOrders() end
end

refreshOrders = function()
    if not mainFrame or windowState.tab ~= "orders" then return end
    addon.Alerts.Seen()   -- looking at the board clears the badge
    local orderFilter = orderFilters()[windowState.orderFilterIndex]
    local filterLabel = Format(Text["Show: {filter}"], { filter = orderFilter[2] })
    if windowState.showClosed then filterLabel = filterLabel .. " " .. Text["+ finished"] end
    setDropdownText(mainFrame.orderFilterButton, filterLabel)
    local orderRows = addon.Model.BuildOrderRows(addon.Store, addon.orders, orderFilter[1], windowState.showClosed, me(),
        interfaceSettings() and interfaceSettings().chatSeen)
    orderList:SetData(orderRows)
    local selectedOrderRow
    for _, orderRow in ipairs(orderRows) do if orderRow.id == windowState.selectedOrder then selectedOrderRow = orderRow end end
    refreshCraftButton(selectedOrderRow)
    mainFrame.ordersEmptyText:SetShown(#orderRows == 0)
end

---@param mode MiscMode
---@return any the selected row key of that mode
local function selectedMiscKey(mode)
    if mode == "keys" then return windowState.selectedKey end
    if mode == "drops" then return windowState.selectedDrop end
    if mode == "attunements" then return windowState.selectedAttunement end
    if mode == "reputation" then return windowState.selectedReputation end
    if mode == "found" then return windowState.selectedFound end
    if mode == "professions" then return windowState.selectedProfessionLevel end
    if mode == "trainers" then return windowState.selectedTrainer end
    return windowState.selectedOffer
end

---@param mode MiscMode
---@param rowKey any
local function selectMiscRow(mode, rowKey)
    if mode == "keys" then windowState.selectedKey = rowKey
    elseif mode == "drops" then windowState.selectedDrop = rowKey
    elseif mode == "attunements" then windowState.selectedAttunement = rowKey
    elseif mode == "reputation" then windowState.selectedReputation = rowKey
    elseif mode == "found" then windowState.selectedFound = rowKey
    elseif mode == "professions" then windowState.selectedProfessionLevel = rowKey
    elseif mode == "trainers" then windowState.selectedTrainer = rowKey
    else windowState.selectedOffer = rowKey end
end

---@return table|nil the selected row of the shown mode
local function selectedMiscRow()
    local selectedKey = selectedMiscKey(currentMiscMode)
    for _, miscRow in ipairs(currentMiscRows) do if miscRow.key == selectedKey then return miscRow end end
end

---@return OfferViewRow|nil
local function selectedOfferRow()
    if currentMiscMode ~= "offers" then return nil end
    return selectedMiscRow()
end

---@param location string
---@return string
local function keyLocationLabel(location)
    if location == "keyring" then return Text["Key ring"] end
    if location == "bank" then return Text["Bank"] end
    return Text["Bags"]
end

-- faction names and standing labels from this client (Model falls back to the addon's own texts)
---@return ReputationLookups
local function reputationLookups()
    return { factionName = addon.Api.FactionName, standingLabel = addon.Api.StandingLabel }
end

-- layout only, no text: an empty tooltip line, and the indent of an item under a hint
local TOOLTIP_SPACER, TOOLTIP_INDENT = " ", "   "

---@type table<integer, string> colour of each standing (1 Hated .. 8 Exalted)
local STANDING_COLOR = { "cc2222", "ff3333", "ee6622", "ffff00", "33ff33", "33ff99", "33ffcc", "33ccff" }

---@param standing integer
---@param text string
---@return string
local function standingText(standing, text) return "|cff" .. (STANDING_COLOR[standing] or "ffffff") .. text .. "|r" end

-- the text under the list: dibs of an offer, holders of a key, who is attuned to a raid, what a standing unlocks next
---@param mode MiscMode
---@param selectedRow table|nil
---@return string
local function miscDetailText(mode, selectedRow)
    if mode == "trainers" then
        if not selectedRow then return Text["Select a trainer to see what it teaches."] end
        local recipeTexts = {}
        for index, recipeLine in ipairs(addon.Model.TrainerRecipes(addon.Store, selectedRow)) do
            recipeTexts[index] = recipeLine.l and ("%s |cffaaaaaa(%d)|r"):format(recipeLine.name, recipeLine.l) or recipeLine.name
        end
        return Format(Text["{name}: {list}"], { name = selectedRow.name, list = table.concat(recipeTexts, ", ") })
    end
    if mode == "professions" then
        if not selectedRow then return Text["Click a column header to sort. The two menus filter players and professions."] end
        return Format(Text["{player}: {profession} {rank}/{max}, {recipes}"], { player = selectedRow.playerName,
            profession = selectedRow.profession, rank = selectedRow.rank, max = selectedRow.max,
            recipes = Plural(selectedRow.recipeCount, Text["{n} recipe"], Text["{n} recipes"]) })
    end
    if mode == "found" then
        if not selectedRow then return Text["Select a row to see every known way to learn the recipe."] end
        local sourceLines = addon.Model.RecipeSourceLines(addon.Store, selectedRow.recipeID, miscItemName, addon.Api.MapName)
        return Format(Text["{name}: {list}"], { name = selectedRow.name, list = table.concat(sourceLines, "; ") })
    end
    if mode == "drops" then
        if not selectedRow and not addon.Privacy.Tracking(addon.db and addon.db.ui) then
            return Text["Loot and quest tracking is off (Options): nothing new is collected."]
        end
        if not selectedRow then return Text["Select an item to see every place where the guild looted it."] end
        local placeTexts = {}
        for index, placeRow in ipairs(selectedRow.places) do
            placeTexts[index] = ("%s |cffaaaaaa(%d)|r"):format(addon.ItemSources.PlaceRowText(placeRow, addon.Drops.placeLookups),
                placeRow.count)
        end
        return Format(Text["{name}: {list}"], { name = selectedRow.name, list = table.concat(placeTexts, "   ") })
    end
    if mode == "keys" then
        if not selectedRow then return Text["Select a key to see who holds it and where."] end
        local holderTexts = {}
        for index, holder in ipairs(selectedRow.holders) do
            local locationLabels = {}
            for position, location in ipairs(holder.locations) do locationLabels[position] = keyLocationLabel(location) end
            local holderName = holder.mine and ("|cff33ff99" .. holder.whoName .. "|r") or holder.whoName
            holderTexts[index] = ("%s |cffaaaaaa(%s)|r"):format(holderName, table.concat(locationLabels, ", "))
        end
        return Format(Text["{name}: {list}"], { name = selectedRow.name, list = table.concat(holderTexts, "   ") })
    end
    if mode == "reputation" then
        if not selectedRow then return Text["Select a row to see what the next standing unlocks."] end
        local nextHint = addon.FactionHints.NextHint(selectedRow.factionID, selectedRow.standing)
        local nextText = nextHint and Format(Text["Next: {standing}: {hint}"], {
            standing = addon.Model.StandingLabel(nextHint.standing, reputationLookups()),
            hint = addon.FactionHints.HintText(nextHint, addon.Locale.code) }) or Text["Nothing more to unlock."]
        return Format(Text["{player}: {faction}, {standing} ({progress}). {next}"], { player = selectedRow.playerName,
            faction = selectedRow.name, standing = standingText(selectedRow.standing, selectedRow.standingLabel),
            progress = selectedRow.progressText, next = nextText })
    end
    if mode == "attunements" then
        if not selectedRow then return Text["Select a raid to see who is attuned."] end
        local myState = selectedRow.mine == true and Text["you are attuned"]
            or selectedRow.mine == false and Text["you are not attuned yet"] or Text["your attunement is not known yet"]
        return Format(Text["{name} ({state}). Attuned: {yes}. Not attuned yet: {no}."], { name = selectedRow.name, state = myState,
            yes = selectedRow.attuned ~= "" and selectedRow.attuned or "-", no = selectedRow.missing ~= "" and selectedRow.missing or "-" })
    end
    if not selectedRow then return Text["Select an offer to see who called dibs."] end
    if #selectedRow.dibs == 0 then return Text["No dibs yet."] end
    local dibTexts = {}
    for position, dibRow in ipairs(selectedRow.dibs) do
        local holderName = dibRow.mine and ("|cff33ff99" .. shortName(dibRow.who) .. "|r") or shortName(dibRow.who)
        dibTexts[position] = ("%d. %s |cffaaaaaa%s|r"):format(position, holderName, timeAgo(dibRow.t))
    end
    return Format(Text["Dibs: {list}"], { list = table.concat(dibTexts, "   ") })
end

---@param mode MiscMode
---@return string
local function miscEmptyText(mode)
    if mode == "keys" then
        return Text["No dungeon keys known yet. They are listed automatically from the bags, key ring and bank of every guild member."]
    end
    if mode == "attunements" then return Text["Nothing to show."] end
    if mode == "drops" then
        return Text["No rare drops known yet. Items of rare quality or better are listed automatically when a guild member loots them."]
    end
    if mode == "found" then
        return Text["No recipe sources found yet. Trainers, vendors and recipe items are read automatically when a guild member meets them."]
    end
    if mode == "trainers" then
        return Text["No trainers found yet. A trainer is recorded when a guild member opens its training window."]
    end
    if mode == "professions" then
        return Text["No professions known yet. Guild members with the addon share them automatically."]
    end
    if mode == "reputation" then
        return Text["No reputation known yet. Guild members on version 1.4.0 or newer share their standings automatically."]
    end
    return Text["No recipe items on offer yet. They are listed automatically from the bags, bank, mail, guild bank and auctions of every guild member."]
end

-- Cooldowns mode: the grid instead of the table (UI/CooldownGrid.lua); the table-only controls are hidden.
---@param isGrid boolean
local function showMiscGrid(isGrid)
    miscList:SetShown(not isGrid)
    mainFrame.miscHeader:SetShown(not isGrid)
    if mainFrame.miscColumnsButton then mainFrame.miscColumnsButton:SetShown(not isGrid) end
    mainFrame.offerDetailText:SetShown(not isGrid)
    if mainFrame.cooldownGrid then mainFrame.cooldownGrid.frame:SetShown(isGrid) end
    mainFrame.cooldownExpandButton:SetShown(isGrid)
    mainFrame.cooldownLegendText:SetShown(isGrid)
end

---@return CooldownLookups
local function cooldownLookups()
    local function isOnline(playerName)
        if addon.Api.IsOnline(playerName) then return true end
        -- dev build: the fake crafters of the Dev tools menu count as online
        return addon.IS_DEVELOPMENT_BUILD and addon.DevProbe ~= nil and addon.DevProbe.IsFakeOnline(playerName) or false
    end
    return { isOnline = isOnline, spellName = addon.Api.SpellName, itemName = miscItemName, itemIcon = addon.Api.ItemIcon }
end

local function refreshCooldowns()
    local settings = interfaceSettings()
    local tiles = addon.Model.BuildCooldownTiles({ text = windowState.offerText, me = me(), now = addon.Utility.Now() },
        cooldownLookups())
    local expanded = settings and settings.cooldownExpanded == true
    local readyCrafts, crafterCount = 0, 0
    for _, tile in ipairs(tiles) do
        if tile.best and tile.best.state == "ready" then readyCrafts = readyCrafts + 1 end
        crafterCount = crafterCount + #tile.crafters
    end
    local shownTiles = expanded and addon.Model.ExpandCooldownTiles(tiles) or tiles
    local emptyText = (expanded and crafterCount == 0) and Text["Nobody in the guild is known to craft a timegated recipe yet."]
        or (#tiles == 0 and Text["Nothing to show."]) or nil
    if mainFrame.cooldownGrid then mainFrame.cooldownGrid:SetTiles(shownTiles, expanded, emptyText) end
    mainFrame.cooldownExpandButton:SetLabel(expanded and Text["One tile per craft"] or Text["One tile per crafter"])
    mainFrame.offerCountText:SetText(Format(Text["{n} ready to ask"], { n = readyCrafts }))
    mainFrame.offersEmptyText:SetShown(false)
end

local function refreshOffers()
    if not mainFrame or windowState.tab ~= "available" then return end
    local settings = interfaceSettings()
    local mode = addon.MiscTables.GetMode(settings)
    local isGrid = addon.MiscTables.IsGrid(mode)
    showMiscGrid(isGrid)
    miscItemsMissing, miscItemArrived = {}, false
    if isGrid then
        currentMiscMode = mode
        setDropdownText(mainFrame.miscModeButton, addon.MiscTables.ModeLabel(mode))
        mainFrame.myProfessionsOnlyButton:SetShown(false)
        if mainFrame.reputationFactionButton then mainFrame.reputationFactionButton:SetShown(false) end
        mainFrame.professionLevelPlayerButton:SetShown(false)
        mainFrame.professionLevelProfessionButton:SetShown(false)
        mainFrame.trainerProfessionButton:SetShown(false)
        for _, offerButton in ipairs({ mainFrame.dibsButton, mainFrame.hideOfferButton, mainFrame.whisperOwnerButton,
            mainFrame.whisperHolderButton }) do
            offerButton:SetShown(false)
        end
        mainFrame.offerSearchHint:SetText(Text["search craft or member"])
        refreshCooldowns()
        return
    end
    local columnTable = addon.MiscTables.Table(mode)
    local filterState = { text = windowState.offerText, myProfessionsOnly = windowState.offerMyProfessionsOnly, me = me() }
    local miscRows
    if mode == "keys" then miscRows = addon.Model.BuildKeyRows(filterState, addon.Api.ItemClass, miscItemName)
    elseif mode == "drops" then
        miscRows = addon.ItemSources.DropRows({ text = windowState.offerText, me = me() }, miscItemName, addon.Drops.placeLookups)
        for _, dropRow in ipairs(miscRows) do dropRow.icon = addon.Api.ItemIcon(dropRow.itemID) end
    elseif mode == "attunements" then miscRows = addon.Model.BuildAttunementRows(filterState, addon.Api.ItemClass)
    elseif mode == "found" then
        miscRows = addon.Model.FoundRecipeRows(addon.Store, windowState.offerText, miscItemName, addon.Api.MapName, timeAgo)
    elseif mode == "trainers" then
        miscRows = addon.Model.BuildTrainerRows(addon.Store, { text = windowState.offerText, me = me(),
            professions = windowState.trainerProfessions }, addon.Api.MapName)
        for _, trainerRow in ipairs(miscRows) do trainerRow.icon = PROFESSION_ICONS[trainerRow.professionKey] end
    elseif mode == "professions" then
        miscRows = addon.Model.BuildProfessionLevelRows(addon.Store, { text = windowState.offerText, me = me(),
            players = windowState.professionLevelPlayers, professions = windowState.professionLevelProfessions })
        for _, levelRow in ipairs(miscRows) do levelRow.icon = PROFESSION_ICONS[levelRow.professionKey] end
    elseif mode == "reputation" then
        miscRows = addon.Model.BuildReputationRows({ text = windowState.offerText, me = me(), faction = windowState.reputationFaction },
            reputationLookups())
    else miscRows = addon.Model.BuildOfferRows(addon.Store, filterState, addon.Api.ItemClass, miscItemName) end
    columnTable.Sort(miscRows, columnTable.GetSort(settings))
    -- each row knows its mode: the relayout below may still redraw the previous mode's rows once
    for _, miscRow in ipairs(miscRows) do miscRow.miscMode = mode end
    currentMiscMode, currentMiscRows = mode, miscRows
    setDropdownText(mainFrame.miscModeButton, addon.MiscTables.ModeLabel(mode))
    local isOffers = mode == "offers"
    mainFrame.myProfessionsOnlyButton:SetShown(isOffers)
    if mainFrame.reputationFactionButton then
        mainFrame.reputationFactionButton:SetShown(mode == "reputation")
        local selectedFaction = windowState.reputationFaction
        setDropdownText(mainFrame.reputationFactionButton, selectedFaction
            and addon.Model.FactionName(selectedFaction, reputationLookups()) or Text["All factions"])
    end
    local isProfessions = mode == "professions"
    mainFrame.professionLevelPlayerButton:SetShown(isProfessions)
    mainFrame.professionLevelProfessionButton:SetShown(isProfessions)
    if isProfessions then
        local function filterLabel(label, checked)
            local checkedCount = addon.Utility.Count(checked)
            return checkedCount > 0 and ("%s (%d)"):format(label, checkedCount) or label
        end
        setDropdownText(mainFrame.professionLevelPlayerButton, filterLabel(Text["Players"], windowState.professionLevelPlayers))
        setDropdownText(mainFrame.professionLevelProfessionButton,
            filterLabel(Text["Professions"], windowState.professionLevelProfessions))
    end
    mainFrame.trainerProfessionButton:SetShown(mode == "trainers")
    if mode == "trainers" then
        local checkedCount = addon.Utility.Count(windowState.trainerProfessions)
        setDropdownText(mainFrame.trainerProfessionButton,
            checkedCount > 0 and ("%s (%d)"):format(Text["Professions"], checkedCount) or Text["Professions"])
    end
    mainFrame.offerSearchHint:SetText(isOffers and Text["search item, owner or profession"]
        or mode == "keys" and Text["search key, dungeon or member"]
        or mode == "drops" and Text["search item, place or member"]
        or mode == "reputation" and Text["search faction, member or standing"]
        or mode == "professions" and Text["search member or profession"]
        or mode == "trainers" and Text["search trainer, profession or place"]
        or mode == "found" and Text["search recipe, source or member"] or Text["search raid or member"])
    miscList:UpdateLayout()   -- another mode has other columns
    miscList:SetData(miscRows)
    if mode == "keys" then mainFrame.offerCountText:SetText(Plural(#miscRows, Text["{n} key"], Text["{n} keys"]))
    elseif mode == "drops" then mainFrame.offerCountText:SetText(Plural(#miscRows, Text["{n} item"], Text["{n} items"]))
    elseif mode == "attunements" then mainFrame.offerCountText:SetText("")
    elseif mode == "found" then mainFrame.offerCountText:SetText(Plural(#miscRows, Text["{n} source"], Text["{n} sources"]))
    elseif mode == "reputation" then mainFrame.offerCountText:SetText(Plural(#miscRows, Text["{n} standing"], Text["{n} standings"]))
    elseif mode == "trainers" then mainFrame.offerCountText:SetText(Plural(#miscRows, Text["{n} trainer"], Text["{n} trainers"]))
    elseif mode == "professions" then
        mainFrame.offerCountText:SetText(Plural(#miscRows, Text["{n} profession"], Text["{n} professions"]))
    else mainFrame.offerCountText:SetText(Plural(#miscRows, Text["{n} offer"], Text["{n} offers"])) end
    local selectedRow = selectedMiscRow()
    for _, offerButton in ipairs({ mainFrame.dibsButton, mainFrame.hideOfferButton, mainFrame.whisperOwnerButton }) do
        offerButton:SetShown(isOffers)
    end
    mainFrame.whisperHolderButton:SetShown(mode == "keys")
    if isOffers then
        mainFrame.dibsButton:SetLabel(selectedRow and selectedRow.mine and Text["Remove dibs"] or Text["Dibs"])
        mainFrame.dibsButton:SetEnabled(selectedRow ~= nil and selectedRow.canDib)
        mainFrame.hideOfferButton:SetEnabled(selectedRow ~= nil)
        mainFrame.whisperOwnerButton:SetEnabled(selectedRow ~= nil and selectedRow.canDib)
    end
    mainFrame.whisperHolderButton:SetEnabled(mode == "keys" and selectedRow ~= nil and addon.Model.KeyContact(selectedRow, me()) ~= nil)
    mainFrame.offerDetailText:SetText(miscDetailText(mode, selectedRow))
    mainFrame.offersEmptyText:SetText(miscEmptyText(mode))
    mainFrame.offersEmptyText:SetShown(#miscRows == 0)
end

---@alias TabName "recipes"|"orders"|"available"|"quests"|"feedback"|"debug"

---@class TabDefinition
---@field key TabName
---@field label string display text (the flap's tooltip title)
---@field body string the flap's tooltip line
---@field icon string the flap's icon

-- The window's tabs, in button order. A function, so the labels are read in the language active when the window is
-- built.
---@return TabDefinition[]
---@type table|nil the Mail tab's list
local mailList

-- the status line of the Mail tab and the mailbox panel
---@return string
function UI.MailStatusText()
    local MailSender = addon.MailSender
    local mailQueue = MailSender.Queue()
    local jobCount = mailQueue and #mailQueue:Open() or 0
    if jobCount == 0 then
        return Text["No mail waits. Mails are planned from your requests a crafter claimed and from your claims."]
    end
    if MailSender.state == "closed" then return Text["Mailbox closed: at a mailbox, click Create mail on a row."] end
    if MailSender.state == "filling" then return Text["Filling the mail..."] end
    if MailSender.state == "ready" then return Text["Ready: check the mail and click Send."] end
    if MailSender.waitingForItems then return Text["Nothing in your bags for the queued mails."] end
    return Text["Mailbox open: click Create mail on a row."]
end

local function refreshMail()
    if not mainFrame or windowState.tab ~= "mail" or not mailList then return end
    local MailSender = addon.MailSender
    local mailQueue = MailSender.Planned()
    local jobs = mailQueue and mailQueue:List() or {}
    local rows = addon.Model.BuildMailRows(jobs, MailSender.MailableCounts(), addon.Api.ItemName,
        MailSender.current and MailSender.current.jobID, addon.Store)
    local selectedRow
    for position, row in ipairs(rows) do
        row.position = position   -- the row's "move up" icon is off for the first mail
        if row.id == windowState.selectedMailJob then selectedRow = row end
    end
    if not selectedRow then windowState.selectedMailJob = nil end
    mailList:SetData(rows)
    mainFrame.mailStatusText:SetText(UI.MailStatusText())
    mainFrame.mailEmptyText:SetShown(#rows == 0)
end

local function tabDefinitions()
    return {
        { key = "recipes", label = Text["Recipes"], icon = "Interface\\Icons\\INV_Scroll_03",
          body = Text["Every recipe the guild knows: filter, search, see crafters and reagents, request a craft."] },
        { key = "orders", label = Text["Orders"], icon = "Interface\\Icons\\INV_Crate_01",
          body = Text["The guild's order board: requests, claims and their state."] },
        { key = "mail", label = Text["Mail"], icon = "Interface\\Icons\\INV_Letter_18",
          body = Text["The mails your orders need: reagents and crafted items to send."] },
        { key = "available", label = Text["Misc Items"], icon = "Interface\\Icons\\INV_Misc_Bag_10",
          body = Text["Recipe items, keys, attunements, reputations, profession levels and trainers of the guild."] },
        { key = "quests", label = Text["Quests"], icon = "Interface\\Icons\\INV_Misc_Map_01",
          body = Text["Quest lines such as the dungeon set 2 quests: each quest, where it starts, and who has or crafts its items."] },
        { key = "feedback", label = Text["Feedback"], icon = "Interface\\Icons\\INV_Misc_Note_01",
          body = Text["Send feedback, a feature request or a bug to the developer."] },
        { key = "debug", label = Text["Debug"], icon = "Interface\\Icons\\Trade_Engineering",
          body = Text["Network trace and diagnostic export."] },
    }
end
UI.TabDefinitions = tabDefinitions

-- The Feedback tab is shown only where a message can arrive: the developer's character is in my guild roster (or I am
-- the developer, or this is a development build). The roster table is replaced on every roster update, so the answer
-- is cached per roster table.
local feedbackRosterCache = { roster = nil, readerInRoster = false }
---@return boolean
local function feedbackTabAvailable()
    if addon.IS_DEVELOPMENT_BUILD or addon.Feedback.IsReader(me()) then return true end
    local roster = addon.Communication and addon.Communication.roster
    if roster ~= feedbackRosterCache.roster then
        feedbackRosterCache.roster, feedbackRosterCache.readerInRoster = roster, addon.Feedback.ReaderInRoster(roster)
    end
    return feedbackRosterCache.readerInRoster
end

---@param tabKey TabName
---@return boolean
local function tabAvailable(tabKey)
    if tabKey == "debug" then return debugTabAvailable() end
    if tabKey == "feedback" then return feedbackTabAvailable() end
    return true
end

-- The window's actions below its tab flaps, top to bottom.
local SIDE_ACTIONS = { "options", "changelog" }

-- shows the available tab flaps on the window's right edge, in tabDefinitions order (a hidden one leaves no gap), and
-- the action flaps below them (RecipeTable.SideTabLayout)
local function layoutTabButtons()
    local shownTabs = {}
    for _, tab in ipairs(tabDefinitions()) do
        if tabAvailable(tab.key) then shownTabs[#shownTabs + 1] = tab.key else mainFrame.tabButtons[tab.key]:Hide() end
    end
    for _, flap in ipairs(RecipeTable.SideTabLayout(shownTabs, SIDE_ACTIONS)) do
        local flapButton = flap.kind == "tab" and mainFrame.tabButtons[flap.key] or mainFrame.actionButtons[flap.key]
        addon.SideTabs.Place(flapButton, mainFrame, flap.top)
        flapButton:Show()
    end
end

local selectTab
local refreshDropsButton   -- the recipe drops button in the top bar (defined with it below)

function UI.Refresh()
    if not mainFrame or not mainFrame:IsShown() then return end
    layoutTabButtons()
    refreshDropsButton()
    if not tabAvailable(windowState.tab) then selectTab("recipes") return end   -- selectTab refreshes again
    refreshRecipes(); refreshDetail(); refreshOrders(); refreshMail(); refreshOffers(); refreshQuests(); refreshFeedback(); refreshDebug(); refreshProfessionBar()
end

---@param tabName TabName
selectTab = function(tabName)
    if not tabAvailable(tabName) then tabName = "recipes" end
    windowState.tab = tabName
    for key, tabFrame in pairs(mainFrame.tabs) do tabFrame:SetShown(key == tabName) end
    for tabKey, tabButton in pairs(mainFrame.tabButtons) do tabButton:SetChecked(tabName == tabKey) end
    UI.Refresh()
end
---@param tabName TabName
UI.SelectTab = function(tabName) if mainFrame then selectTab(tabName) end end
-- Shows a recipe in the Recipes tab's detail panel (the tab must be the current one).
---@param recipeID integer
function UI.SelectRecipe(recipeID)
    windowState.selectedRecipe = recipeID
    refreshDetail()
end
---@return TabName|nil the shown tab, nil while the window is closed or not built
function UI.CurrentTab() return (mainFrame and mainFrame:IsShown()) and windowState.tab or nil end
---@return boolean
function UI.OrdersVisible() return (mainFrame and mainFrame:IsShown() and windowState.tab == "orders") and true or false end

-- insertText (optional): a function returning the text to put into the whisper's edit box (Model.ChatText: local links
-- only). The whisper opens first; building or inserting the text can never stop it. Every step is logged, and an error
-- is printed to chat (players usually run without script errors shown, so a failing click looked like "nothing happens").
---@param playerName string|nil
---@param insertText? string|fun(): string|nil
local function whisper(playerName, insertText)
    if addon.ItemClicks.Player(playerName) then return end   -- Shift: the name into the open chat box, else /who
    if not playerName or playerName == me() then   -- you cannot whisper yourself: the game answers "no player named ... online"
        addon.Log.Debug("window.whisper", "nobody to whisper (no other player for this row)", { player = playerName })
        return
    end
    -- same-realm players by character name only (the "Name-Realm" form is not found)
    local whisperTarget = addon.Utility.ShortName(playerName)
    local ok, errorMessage = pcall(function()
        if ChatFrame_SendTell then ChatFrame_SendTell(whisperTarget)
        elseif ChatFrame_OpenChat then ChatFrame_OpenChat("/w " .. whisperTarget .. " ") end
    end)
    local whisperText, editBox
    if ok and insertText then
        ok, errorMessage = pcall(function()
            whisperText = type(insertText) == "function" and insertText() or insertText
            editBox = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
            if editBox and editBox.Insert and type(whisperText) == "string" and whisperText ~= "" then editBox:Insert(whisperText) end
        end)
    end
    local details = { player = playerName, target = whisperTarget, textLength = whisperText and #whisperText,
        editBoxFound = editBox ~= nil }
    if ok then
        addon.Log.Debug("window.whisper", "a whisper was opened", details)
    else
        details.error = tostring(errorMessage)
        addon.Log.Error("window.whisper", "opening a whisper failed", details)
        addon.Print("whisper failed: " .. addon.Utility.Escape(tostring(errorMessage)))
    end
end

-- whisper text for a recipe: link built by this client, else "[Name]" (Model.ChatText strips escape codes)
---@param recipeID integer
---@param quantity? integer
---@return string
local function recipeChatText(recipeID, quantity)
    local catalogEntry = addon.Store.GetRecipe(recipeID)
    return addon.Model.ChatText(addon.Api.RecipeLink(recipeID, catalogEntry and catalogEntry.produces),
        addon.Names.Recipe(recipeID, catalogEntry), quantity)
end

-- The effect text of a recipe that makes no item (enchants), read on this client by its recipe id as a
-- spell id: the spell DESCRIPTION only. It is empty until the client has loaded the spell (Api.SpellDescription requests
-- the load; SPELL_INFO redraws). The "spell:"/"enchant:" tooltips are not used: before the load they hold only the name,
-- tools and reagents. Found texts are cached for the session, misses are not.
-- One log line per recipe when its text is first found (/ps debug, /ps export).
---@type table<integer, string>
local effectTextCache = {}

---@param recipeID integer
---@return string|nil effect text (client text, not peer text)
recipeEffectText = function(recipeID)
    if effectTextCache[recipeID] then return effectTextCache[recipeID] end
    local description = addon.Api.SpellDescription(recipeID)
    if not description then return nil end
    effectTextCache[recipeID] = description
    addon.Log.Debug("window.effectText", "the effect text of a recipe without an item was found", { recipeID = recipeID,
        description = description })
    return description
end

-- hover on a recipe icon: the crafted item's own tooltip when known, else the name; then reagents and what a click does
---@param owner table
---@param recipeID integer
---@param clickHint string|nil
local function showRecipeTooltip(owner, recipeID, clickHint)
    local catalogEntry = addon.Model.RecipeDetails(addon.Store, recipeID)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if catalogEntry and catalogEntry.produces then
        GameTooltip:SetHyperlink("item:" .. catalogEntry.produces)
        GameTooltip:AddLine(addon.Model.RecipeName(addon.Store, recipeID), 1, 0.82, 0)
    else
        GameTooltip:SetText(addon.Model.RecipeName(addon.Store, recipeID), 1, 0.82, 0)
        local effectText = recipeEffectText(recipeID)   -- enchants
        if effectText then GameTooltip:AddLine(addon.Utility.Escape(effectText), 0.2, 1, 0.2, true) end
    end
    local recipeDetail = addon.Model.RecipeDetail(addon.Store, recipeID, addon.Api.ItemCount, addon.Api.ItemName)
    if #recipeDetail.reagents > 0 then
        GameTooltip:AddLine(Text["Reagents"], 1, 1, 1)
        for _, reagentRow in ipairs(recipeDetail.reagents) do
            GameTooltip:AddLine(("%s x%d  (%s)"):format(reagentRow.name, reagentRow.count, Format(Text["have {n}"], { n = reagentRow.have })),
                reagentRow.enough and 0.2 or 1, reagentRow.enough and 1 or 0.4, reagentRow.enough and 0.6 or 0.4)
        end
    end
    if clickHint then GameTooltip:AddLine(clickHint, 0.6, 0.8, 1, true) end
    addon.ItemClicks.AddTooltipHint(GameTooltip, { recipeID = recipeID })
    GameTooltip:Show()
end

-- Orders, order chat, mails for orders and dibs need sharing: in "only read" they are refused with a chat line.
---@return boolean sharing
function UI.RequireSharing()
    if addon.Privacy.Sharing(addon.db and addon.db.ui) then return true end
    addon.Print(Text["Only read: turn on sharing in the settings (Privacy) to place, claim or chat on orders and to set dibs."])
    return false
end

---@param order Order|nil the changed order (nil when nothing changed)
local function afterOrderChange(order)
    if order then addon.Communication.BroadcastOrder(order) end
    UI.Refresh()
end

-- Posts an order for `quantity` crafts of a recipe to the guild (the Recipes tab's request icon, the quest line
-- window's item menu). Nil when sharing is off or the order did not pass validation.
---@param recipeID integer
---@param quantity integer
---@param note string|nil
---@return table|nil order
function UI.CreateOrder(recipeID, quantity, note)
    if not UI.RequireSharing() then return nil end
    quantity = math.min(99, math.max(1, math.floor(tonumber(quantity) or 1)))
    local catalogEntry = addon.Store.GetRecipe(recipeID)
    local order = addon.orders:Create(me(), recipeID, quantity, note or "",
        catalogEntry and catalogEntry.name, catalogEntry and catalogEntry.loc)
    if not order then return nil end
    addon.Log.Information("window.request", "an order was created", { orderID = order.id, recipeID = recipeID, quantity = quantity })
    afterOrderChange(order)
    addon.Print(Format(Text["Requested {qty}x {name}"], { qty = quantity, name = addon.Model.RecipeName(addon.Store, recipeID) }))
    return order
end

------------------------------------------------------------------ Debug tab: network trace + export

---@type string[]
local DEBUG_FILTERS = { "all", "in", "out", "sys", "problems" }
---@param filterKey string
---@return string
local function debugFilterLabel(filterKey)
    local labels = { all = Text["All"], ["in"] = Text["Incoming"], out = Text["Outgoing"], sys = Text["System"], problems = Text["Problems"] }
    return labels[filterKey] or filterKey
end
---@type table<string, string>
local TRACE_STATUS_COLOR = { ok = "33ff99", sent = "33ff99", info = "aaaaaa", queued = "ffd100", ignored = "bbbbbb",
    failed = "ff5555", dropped = "ff5555", rejected = "ff5555", error = "ff5555", warn = "ff8800" }
---@type table<string, string>
local DIRECTION_TEXT = { ["in"] = "|cff66ccff<-|r", out = "|cffffd100->|r", sys = "|cffaaaaaa**|r" }

-- one coloured trace line; every field is escaped (peer text)
---@param traceEntry TraceEntry
---@return string
local function traceLine(traceEntry)
    local Escape = addon.Utility.Escape
    local parts = { "|cff888888" .. addon.Trace.Clock(traceEntry.t) .. "|r", DIRECTION_TEXT[traceEntry.dir] or "?" }
    if traceEntry.ch then parts[#parts + 1] = "|cff888888" .. Escape(traceEntry.ch) .. "|r" end
    if traceEntry.peer then parts[#parts + 1] = Escape(shortName(traceEntry.peer)) end
    if traceEntry.mt then parts[#parts + 1] = "|cffffffff" .. Escape(traceEntry.mt) .. "|r" end
    parts[#parts + 1] = "|cff" .. (TRACE_STATUS_COLOR[traceEntry.st] or "ffffff") .. Escape(traceEntry.st) .. "|r"
    if traceEntry.why then parts[#parts + 1] = "|cffcccccc" .. Escape(traceEntry.why) .. "|r"
    elseif traceEntry.info and traceEntry.info ~= "" then parts[#parts + 1] = "|cff999999" .. Escape(traceEntry.info) .. "|r" end
    return table.concat(parts, " ")
end

-- name check table: column widths (716 in all, inside the 720 wide header); Location and the full behaviour are in the tooltip
---@type { key: string, width: number }[]
local NAME_CHECK_COLUMNS = { { key = "status", width = 82 }, { key = "method", width = 196 }, { key = "value", width = 168 },
    { key = "expected", width = 150 }, { key = "behaviour", width = 120 } }
---@type table<IdentityStatus, string>
local NAME_STATUS_COLOR = { ok = "33ff99", fixed = "ffd100", bad = "ff5555", info = "aaaaaa", unknown = "aaaaaa" }

---@param identityRow IdentityRow
---@param columnKey string
---@return string
local function nameCheckCell(identityRow, columnKey)
    local Escape = addon.Utility.Escape
    if columnKey == "status" then
        return "|cff" .. (NAME_STATUS_COLOR[identityRow.status] or "ffffff") .. Escape(addon.Diagnostics.StatusLabel(identityRow.status)) .. "|r"
    end
    if columnKey == "method" then return "|cffffffff" .. Escape(identityRow.method) .. "|r" end
    if columnKey == "behaviour" then return "|cff999999" .. Escape(identityRow.behaviour) .. "|r" end
    return Escape(tostring(identityRow[columnKey]))
end

---@param parent table
---@param fontObject string
---@return table[] fontStrings, one per column
local function createColumns(parent, fontObject)
    local columnTexts, left = {}, 2
    for columnIndex, column in ipairs(NAME_CHECK_COLUMNS) do
        local columnText = createFontString(parent, fontObject)
        columnText:SetPoint("LEFT", left, 0); columnText:SetWidth(column.width - 6); columnText:SetWordWrap(false)
        columnTexts[columnIndex] = columnText
        left = left + column.width
    end
    return columnTexts
end

---@param list table
---@return table row
local function createDebugRow(list)
    local row = CreateFrame("Button", nil, list)
    local hoverHighlight = row:CreateTexture(nil, "HIGHLIGHT"); hoverHighlight:SetAllPoints(); hoverHighlight:SetColorTexture(1, 1, 1, 0.1)
    row.label = createFontString(row, "GameFontHighlightSmall"); row.label:SetPoint("LEFT", 2, 0); row.label:SetPoint("RIGHT", -2, 0)
    row.label:SetWordWrap(false)
    row.columnTexts = createColumns(row, "GameFontHighlightSmall")
    row:SetScript("OnEnter", function(self)
        local entry = self.entry
        if not entry then return end
        local Escape = addon.Utility.Escape
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        if entry.method then
            GameTooltip:SetText(Escape(entry.method), 1, 1, 1)
            GameTooltip:AddLine(Text["Status"] .. ": " .. nameCheckCell(entry, "status"), 1, 1, 1)
            GameTooltip:AddLine(Text["Location"] .. ": " .. Escape(entry.where), 0.8, 0.8, 0.8, true)
            GameTooltip:AddLine(Text["Value"] .. ": " .. Escape(entry.value), 1, 1, 1, true)
            GameTooltip:AddLine(Text["Expected"] .. ": " .. Escape(tostring(entry.expected)), 1, 1, 1, true)
            GameTooltip:AddLine(Text["Behaviour"] .. ": " .. Escape(entry.behaviour), 0.8, 0.8, 0.8, true)
        else
            GameTooltip:SetText(Escape(addon.Trace.Format(entry)), 1, 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return row
end

---@param row table
---@param entry TraceEntry|IdentityRow
local function fillDebugRow(row, entry)
    local isNameCheckRow = entry.method ~= nil
    row.label:SetShown(not isNameCheckRow)
    for columnIndex, columnText in ipairs(row.columnTexts) do
        columnText:SetShown(isNameCheckRow)
        if isNameCheckRow then columnText:SetText(nameCheckCell(entry, NAME_CHECK_COLUMNS[columnIndex].key)) end
    end
    if not isNameCheckRow then row.label:SetText(traceLine(entry)) end
end

local debugList
---@type integer seq of the newest entry shown, to keep a scrolled-down view still while new entries arrive
local newestShownSequence = 0

local function refreshNameCheck()
    local identityRows = addon.Diagnostics.IdentityRows(addon.Diagnostics.IdentityContext())
    debugList.offset = math.min(debugList.offset, math.max(0, #identityRows - 1))
    debugList:SetData(identityRows)
    local countByStatus = { ok = 0, fixed = 0, bad = 0 }
    for _, identityRow in ipairs(identityRows) do
        if countByStatus[identityRow.status] then countByStatus[identityRow.status] = countByStatus[identityRow.status] + 1 end
    end
    mainFrame.debugStatusText:SetText(Format(Text["Name check: {ok} OK, {fixed} normalized, {bad} problems. Hover a row for location and behaviour."],
        { ok = countByStatus.ok, fixed = countByStatus.fixed, bad = countByStatus.bad }))
    mainFrame.debugEmptyText:Hide()
end

refreshDebug = function()
    if not mainFrame or windowState.tab ~= "debug" then return end
    local showingNameCheck = windowState.debugView == "names"
    mainFrame.nameCheckButton:SetLabel(showingNameCheck and Text["Message log"] or Text["Name check"])
    mainFrame.debugFilterButton:SetEnabled(not showingNameCheck)
    mainFrame.nameCheckHeader:SetShown(showingNameCheck)
    if showingNameCheck then refreshNameCheck() return end
    local filterKey = DEBUG_FILTERS[windowState.debugFilterIndex] or "all"
    mainFrame.debugFilterButton:SetLabel(Format(Text["Show: {filter}"], { filter = debugFilterLabel(filterKey) }))
    local traceEntries = addon.Trace.List(filterKey)
    if debugList.offset > 0 then
        local addedCount = 0
        for _, traceEntry in ipairs(traceEntries) do
            if (traceEntry.seq or 0) > newestShownSequence then addedCount = addedCount + 1 else break end
        end
        debugList.offset = debugList.offset + addedCount
    end
    newestShownSequence = traceEntries[1] and traceEntries[1].seq or newestShownSequence
    debugList:SetData(traceEntries)
    local Communication = addon.Communication
    local myName = addon.Store.db.me
    local rosterSize = addon.Utility.Count(Communication.roster)
    mainFrame.debugStatusText:SetText(Format(Text["Queue {q} chunks | incomplete {f} | roster {r} | me in roster: {m} | send failures {s}"], {
        q = #Communication.queue, f = #Communication.InFlight(), r = rosterSize,
        m = (rosterSize == 0 and "?") or (myName and Communication.roster[myName] and Text["yes"] or ("|cffff5555" .. Text["NO"] .. "|r")),
        s = Communication.sendFailures }))
    mainFrame.debugEmptyText:SetShown(#traceEntries == 0)
end


---@type table|nil
local exportFrame
-- A read-only copy box; title and hint default to the diagnostic report texts.
---@param reportText string
---@param title? string
---@param hint? string
function UI.ShowCopyDialog(reportText, title, hint)
    if not exportFrame then
        local frameName = addon.FRAME_PREFIX .. "ExportFrame"
        local dialogFrame = createDialogFrame(frameName)
        dialogFrame:SetSize(720, 500); dialogFrame:SetPoint("CENTER")
        dialogFrame:SetFrameStrata("DIALOG")
        dialogFrame:SetMovable(true); dialogFrame:EnableMouse(true); dialogFrame:RegisterForDrag("LeftButton")
        dialogFrame:SetScript("OnDragStart", dialogFrame.StartMoving); dialogFrame:SetScript("OnDragStop", dialogFrame.StopMovingOrSizing)
        table.insert(UISpecialFrames, frameName)
        dialogFrame.titleText = createFontString(dialogFrame, "GameFontNormalLarge"); dialogFrame.titleText:SetPoint("TOP", 0, -6)
        -- the hint may be several lines (an error message plus how to import); the copy box starts below it
        local hintText = createFontString(dialogFrame, "GameFontHighlightSmall"); hintText:SetPoint("TOPLEFT", 14, -32); hintText:SetPoint("RIGHT", -14, 0)
        hintText:SetJustifyH("LEFT"); hintText:SetJustifyV("TOP"); hintText:SetHeight(48)
        if hintText.SetWordWrap then hintText:SetWordWrap(true) end
        dialogFrame.hintText = hintText
        local scrollFrame = CreateFrame("ScrollFrame", nil, dialogFrame, "UIPanelScrollFrameTemplate")
        scrollFrame:SetPoint("TOPLEFT", 12, -84); scrollFrame:SetPoint("BOTTOMRIGHT", -32, 12)
        local reportBox = CreateFrame("EditBox", nil, scrollFrame)
        reportBox:SetMultiLine(true); reportBox:SetAutoFocus(false); reportBox:SetMaxLetters(0)
        reportBox:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
        reportBox:SetWidth(660)
        reportBox:SetScript("OnEscapePressed", function() dialogFrame:Hide() end)
        -- read-only: typing restores the report
        reportBox:SetScript("OnTextChanged", function(self, typedByUser)
            if typedByUser and dialogFrame.reportText then self:SetText(dialogFrame.reportText) end
        end)
        scrollFrame:SetScrollChild(reportBox)
        dialogFrame.reportBox = reportBox
        exportFrame = dialogFrame
    end
    exportFrame.titleText:SetText(title or Text["Diagnostic report"])
    exportFrame.hintText:SetText(hint or Text["Press Ctrl+A, then Ctrl+C to copy. Paste it into Discord, a whisper or a text file for the addon author."])
    exportFrame.reportText = addon.Utility.Escape(reportText)
    exportFrame.reportBox:SetText(exportFrame.reportText)
    exportFrame:Show()
    exportFrame.reportBox:SetFocus()
    exportFrame.reportBox:HighlightText()
end

---@param reportText string
function UI.ShowExport(reportText) UI.ShowCopyDialog(reportText) end

local function buildDebugTab()
    local debugTab = CreateFrame("Frame", nil, mainFrame); debugTab:SetPoint("TOPLEFT", 12, -TAB_CONTENT_TOP); debugTab:SetPoint("BOTTOMRIGHT", -12, RecipeTable.TabBottomInset())
    mainFrame.tabs.debug = debugTab
    mainFrame.debugFilterButton = createButton(debugTab, Format(Text["Show: {filter}"], { filter = Text["All"] }), 150, 22, function()
        windowState.debugFilterIndex = windowState.debugFilterIndex % #DEBUG_FILTERS + 1
        debugList.offset = 0
        refreshDebug()
    end)
    mainFrame.debugFilterButton:SetPoint("TOPLEFT", 0, 0)
    local helloButton = createButton(debugTab, Text["Send HELLO"], 100, 22, function()
        addon.Communication.RequestHello(false, true); refreshDebug()
    end)
    helloButton:SetPoint("LEFT", mainFrame.debugFilterButton, "RIGHT", 8, 0)
    local clearButton = createButton(debugTab, Text["Clear"], 70, 22, function() addon.Trace.Clear(); debugList.offset = 0; refreshDebug() end)
    clearButton:SetPoint("LEFT", helloButton, "RIGHT", 8, 0)
    mainFrame.nameCheckButton = createButton(debugTab, Text["Name check"], 110, 22, function()
        windowState.debugView = windowState.debugView == "names" and "trace" or "names"
        debugList.offset = 0
        refreshDebug()
    end)
    mainFrame.nameCheckButton:SetPoint("LEFT", clearButton, "RIGHT", 8, 0)
    local exportButton = createButton(debugTab, Text["Export report"], 120, 22, function() addon.SlashCommands.export() end)
    exportButton:SetPoint("TOPRIGHT", 0, 0)
    if addon.IS_DEVELOPMENT_BUILD and addon.DevProbe then   -- dev build only: fake data, fake triggers and probes in one menu
        local DevProbe = addon.DevProbe
        local devToolsButton = createMenuDropdown(debugTab, "WowStyle1DropdownTemplate", 120)
        if devToolsButton then
            devToolsButton:SetupMenu(function(_, rootMenu)
                for sectionIndex, section in ipairs(DevProbe.SECTIONS) do
                    if sectionIndex > 1 and rootMenu.CreateDivider then rootMenu:CreateDivider() end
                    if rootMenu.CreateTitle then rootMenu:CreateTitle(section) end
                    for _, entry in ipairs(DevProbe.ENTRIES) do
                        if entry.section == section then
                            rootMenu:CreateButton(entry.label, function() DevProbe.RunEntry(entry.key); refreshDebug() end)
                        end
                    end
                end
            end)
            setDropdownText(devToolsButton, Text["Dev tools"])
        else   -- no menus: list the entries in the chat (/psd fake <key> runs one)
            devToolsButton = createButton(debugTab, Text["Dev tools"], 120, 22, function() DevProbe.PrintEntries() end)
        end
        devToolsButton:SetPoint("RIGHT", exportButton, "LEFT", -8, 0)
        mainFrame.devToolsButton = devToolsButton
    end
    mainFrame.debugStatusText = createFontString(debugTab, "GameFontHighlightSmall")
    mainFrame.debugStatusText:SetPoint("TOPLEFT", 0, -28)
    mainFrame.debugStatusText:SetPoint("RIGHT", 0, 0)
    -- column headings of the name check (shown only in that view)
    local nameCheckHeader = CreateFrame("Frame", nil, debugTab); nameCheckHeader:SetSize(720, 16); nameCheckHeader:SetPoint("TOPLEFT", 0, -44)
    local headingTexts = createColumns(nameCheckHeader, "GameFontNormalSmall")
    local headings = { Text["Status"], Text["Method"], Text["Value"], Text["Expected"], Text["Behaviour"] }
    for columnIndex, headingText in ipairs(headingTexts) do headingText:SetText(headings[columnIndex]) end
    nameCheckHeader:Hide()
    mainFrame.nameCheckHeader = nameCheckHeader
    debugList = createScrollList(debugTab, createDebugRow, fillDebugRow)
    debugList:SetPoint("TOPLEFT", 0, -62); debugList:SetPoint("BOTTOMRIGHT", 0, 4)
    mainFrame.debugEmptyText = createFontString(debugTab, "GameFontDisable", "CENTER")
    mainFrame.debugEmptyText:SetPoint("CENTER", debugList, "CENTER", 0, 0)
    mainFrame.debugEmptyText:SetText(Text["No network messages recorded yet."])
    -- live view: entries change status after they were added (queued -> sent), so redraw once a second while visible
    local secondsSinceRedraw = 0
    debugTab:SetScript("OnUpdate", function(_, elapsedSeconds)
        secondsSinceRedraw = secondsSinceRedraw + elapsedSeconds
        if secondsSinceRedraw >= 1 then secondsSinceRedraw = 0; refreshDebug() end
    end)
end

---@param recipesTab table
local function buildRecipesTab(recipesTab)
    local function barControl(key) return RecipeTable.FilterBarControl(key) end
    -- free-text search: words in any order over name, profession, reagents, category and the effect text (Model.BuildRecipeRows).
    -- What it searches is its placeholder text and its tooltip.
    local searchTemplateOk, searchBox = pcall(CreateFrame, "EditBox", nil, recipesTab, "SearchBoxTemplate")
    if not searchTemplateOk or type(searchBox) ~= "table" then searchBox = CreateFrame("EditBox", nil, recipesTab, "InputBoxTemplate") end
    searchBox:SetSize(barControl("search").width, 20); searchBox:SetPoint("TOPLEFT", 4, -1)
    searchBox:SetAutoFocus(false)
    if type(searchBox.Instructions) == "table" and searchBox.Instructions.SetText then
        searchBox.Instructions:SetText(Text["fulltext search"])
    end
    searchBox:SetScript("OnTextChanged", function(self)
        if SearchBoxTemplate_OnTextChanged and self.clearButton then pcall(SearchBoxTemplate_OnTextChanged, self) end
        windowState.text = self:GetText()
        refreshRecipes()
    end)
    searchBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    searchBox:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(Text["search name, reagent, slot or effect"], 1, 1, 1)
        GameTooltip:Show()
    end)
    searchBox:SetScript("OnLeave", function() GameTooltip:Hide() end)
    mainFrame.searchBox = searchBox

    -- profession: checkbox menu, any number ticked, none = all; old cycle button (all, then each one) if the client has no menus
    local function pruneCategories()   -- a ticked category no ticked profession has any more is dropped
        local present = {}
        for _, categoryGroup in ipairs(addon.Model.RecipeCategories(addon.Store, (currentRecipeFilter()), itemLookups)) do
            for _, categoryChoice in ipairs(categoryGroup.categories) do present[categoryChoice.key] = true end
        end
        for categoryKey in pairs(windowState.categories) do
            if not present[categoryKey] then windowState.categories[categoryKey] = nil end
        end
    end
    local function setProfessions(professions)
        windowState.professions = professions
        pruneCategories()
        refreshRecipes()
    end
    local function toggleProfession(professionKey)
        windowState.professions[professionKey] = (not windowState.professions[professionKey]) or nil
        setProfessions(windowState.professions)
    end
    local professionDropdown = createMenuDropdown(recipesTab, "WowStyle1FilterDropdownTemplate", barControl("profession").width)
    if professionDropdown then
        mainFrame.professionButton = professionDropdown
        mainFrame.professionButton:SetupMenu(function(_, rootMenu)
            if rootMenu.SetScrollMode then rootMenu:SetScrollMode(420) end
            local choices = professionChoices()
            if #choices == 0 then rootMenu:CreateTitle(Text["No recipes"]); return end
            rootMenu:CreateButton(Text["Show all"], function() setProfessions({}) end)
            local function isSelectedProfession(professionKey) return windowState.professions[professionKey] == true end
            for _, choice in ipairs(choices) do
                rootMenu:CreateCheckbox(choice.name, isSelectedProfession, toggleProfession, choice.key)
            end
        end)
    else
        mainFrame.professionButton = createButton(recipesTab, Text["All professions"], barControl("profession").width, 22, function() end)
        mainFrame.professionButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        mainFrame.professionButton:SetScript("OnClick", function(_, mouseButton)
            local choices = professionChoices()
            local currentKey, currentPosition = next(windowState.professions), 0
            for position, choice in ipairs(choices) do if choice.key == currentKey then currentPosition = position end end
            local nextPosition = (currentPosition + (mouseButton == "RightButton" and -1 or 1)) % (#choices + 1)
            setProfessions(choices[nextPosition] and { [choices[nextPosition].key] = true } or {})
        end)
    end
    mainFrame.professionButton:SetPoint("LEFT", searchBox, "RIGHT", barControl("profession").gap, 0)

    -- category: checkbox menu built from the items the recipes of this profession make
    local function toggleCategory(categoryKey)
        windowState.categories[categoryKey] = (not windowState.categories[categoryKey]) or nil
        refreshRecipes()
    end
    local categoryDropdown = createMenuDropdown(recipesTab, "WowStyle1FilterDropdownTemplate", barControl("category").width)
    if categoryDropdown then
        mainFrame.categoryButton = categoryDropdown
        mainFrame.categoryButton:SetupMenu(function(_, rootMenu)
            if rootMenu.SetScrollMode then rootMenu:SetScrollMode(420) end
            local categoryGroups = addon.Model.RecipeCategories(addon.Store, (currentRecipeFilter()), itemLookups)
            if #categoryGroups == 0 then rootMenu:CreateTitle(Text["No recipes"]); return end
            rootMenu:CreateButton(Text["Show all"], function()
                windowState.categories = {}
                refreshRecipes()
            end)
            local function isSelectedCategory(categoryKey) return windowState.categories[categoryKey] == true end
            for _, categoryGroup in ipairs(categoryGroups) do
                rootMenu:CreateTitle(categoryGroup.label)
                for _, categoryChoice in ipairs(categoryGroup.categories) do
                    rootMenu:CreateCheckbox(("%s (%d)"):format(categoryChoice.label, categoryChoice.count), isSelectedCategory,
                        toggleCategory, categoryChoice.key)
                end
            end
        end)
    else   -- no menus: cycle through the categories one at a time
        mainFrame.categoryButton = createButton(recipesTab, Text["Category"], barControl("category").width, 22, function()
            local categoryKeys = {}
            for _, categoryGroup in ipairs(addon.Model.RecipeCategories(addon.Store, (currentRecipeFilter()), itemLookups)) do
                for _, categoryChoice in ipairs(categoryGroup.categories) do categoryKeys[#categoryKeys + 1] = categoryChoice.key end
            end
            local currentKey = next(windowState.categories)
            local currentPosition = 0
            for position, categoryKey in ipairs(categoryKeys) do if categoryKey == currentKey then currentPosition = position end end
            windowState.categories = {}
            if categoryKeys[currentPosition + 1] then windowState.categories[categoryKeys[currentPosition + 1]] = true end
            refreshRecipes()
        end)
    end
    mainFrame.categoryButton:SetPoint("LEFT", mainFrame.professionButton, "RIGHT", barControl("category").gap, 0)

    -- players: checkbox menu of the members who know a recipe in the current profession / Mine only scope; a row is shown
    -- when a checked player knows it (Model.BuildRecipeRows)
    local function recipePlayerChoices() return addon.Model.RecipePlayerChoices(addon.Store, (currentRecipeFilter())) end
    local function togglePlayer(playerKey)
        windowState.players[playerKey] = (not windowState.players[playerKey]) or nil
        refreshRecipes()
    end
    local playerDropdown = createMenuDropdown(recipesTab, "WowStyle1FilterDropdownTemplate", barControl("players").width)
    if playerDropdown then
        mainFrame.playerButton = playerDropdown
        mainFrame.playerButton:SetupMenu(function(_, rootMenu)
            if rootMenu.SetScrollMode then rootMenu:SetScrollMode(420) end
            local playerChoices = recipePlayerChoices()
            if #playerChoices == 0 then rootMenu:CreateTitle(Text["No recipes"]); return end
            rootMenu:CreateButton(Text["Show all"], function()
                windowState.players = {}
                refreshRecipes()
            end)
            local function isSelectedPlayer(playerKey) return windowState.players[playerKey] == true end
            for _, playerChoice in ipairs(playerChoices) do
                rootMenu:CreateCheckbox(("%s (%d)"):format(playerChoice.name, playerChoice.count), isSelectedPlayer,
                    togglePlayer, playerChoice.key)
            end
        end)
    else   -- no menus: one player at a time, then everybody again
        mainFrame.playerButton = createButton(recipesTab, Text["Players"], barControl("players").width, 22, function()
            local playerChoices = recipePlayerChoices()
            local currentKey = next(windowState.players)
            local nextPosition = 1
            for position, playerChoice in ipairs(playerChoices) do
                if playerChoice.key == currentKey then nextPosition = position + 1 end
            end
            windowState.players = {}
            if playerChoices[nextPosition] then windowState.players[playerChoices[nextPosition].key] = true end
            refreshRecipes()
        end)
    end
    mainFrame.playerButton:SetPoint("LEFT", mainFrame.categoryButton, "RIGHT", barControl("players").gap, 0)


    -- effect texts are read 8 at a time every 0.2 s while this tab is open, so the first search does not freeze the game
    local secondsSinceRead, secondsSincePrefetch, secondsSinceRefresh, newTextArrived = 0, 3, 0, false
    recipesTab:SetScript("OnUpdate", function(_, elapsedSeconds)
        secondsSinceRead = secondsSinceRead + elapsedSeconds
        secondsSincePrefetch = secondsSincePrefetch + elapsedSeconds
        secondsSinceRefresh = secondsSinceRefresh + elapsedSeconds
        if secondsSincePrefetch >= 3 then secondsSincePrefetch = 0; addon.ItemText.Prefetch(addon.Store) end
        if secondsSinceRead >= 0.2 then
            secondsSinceRead = 0
            if addon.ItemText.Pump(8) > 0 then newTextArrived = true end
        end
        if newTextArrived and secondsSinceRefresh >= 1 then
            secondsSinceRefresh, newTextArrived = 0, false
            if tostring(windowState.text):find("%S") then refreshRecipes() end
        end
        -- item data arrived (quality, levels): one redraw per second at most, however many items load
        if itemInfoArrived and secondsSinceRefresh >= 1 then
            secondsSinceRefresh = 0
            refreshRecipes()
        end
    end)
    -- show: "Mine only" and "Not learned" as checkboxes of one menu, each switched on and off on its own
    local showOptions = { "mineOnly", "notLearned" }
    local showLabels = { mineOnly = Text["Mine only"], notLearned = Text["Not learned"] }
    local function toggleShowOption(optionKey)
        windowState[optionKey] = not windowState[optionKey]
        refreshRecipes()
    end
    local showDropdown = createMenuDropdown(recipesTab, "WowStyle1FilterDropdownTemplate", barControl("show").width)
    if showDropdown then
        mainFrame.showButton = showDropdown
        mainFrame.showButton:SetupMenu(function(_, rootMenu)
            local function isOn(optionKey) return windowState[optionKey] == true end
            for _, optionKey in ipairs(showOptions) do
                rootMenu:CreateCheckbox(showLabels[optionKey], isOn, toggleShowOption, optionKey)
            end
        end)
    else   -- no menus: cycle through off, Mine only, Not learned, both
        mainFrame.showButton = createButton(recipesTab, Text["Show"], barControl("show").width, 22, function()
            local step = (windowState.mineOnly and 1 or 0) + (windowState.notLearned and 2 or 0)
            step = (step + 1) % 4
            windowState.mineOnly, windowState.notLearned = step % 2 == 1, step >= 2
            refreshRecipes()
        end)
    end
    mainFrame.showButton:SetPoint("LEFT", mainFrame.playerButton, "RIGHT", barControl("show").gap, 0)

    -- a table (header + columns from the options, name in item-quality colour); it fills the space left of
    -- the detail panel, which keeps a fixed width at the right
    local detailFrame = CreateFrame("Frame", nil, recipesTab)
    detailFrame:SetPoint("TOPRIGHT", recipesTab, "TOPRIGHT", 0, -34); detailFrame:SetPoint("BOTTOMRIGHT", recipesTab, "BOTTOMRIGHT", 0, 0)
    detailFrame:SetWidth(addon.Model.REQUEST_ROW_PANEL_WIDTH)
    local recipeHeader = Table.CreateHeader(recipesTab, function(columnKey)
        RecipeTable.ClickHeader(interfaceSettings(), columnKey)
        refreshRecipes()
    end)
    mainFrame.recipeHeader = recipeHeader
    local function numberText(value) return value and tostring(value) or "" end
    local function flipText(copper) return copper and addon.Model.SignedMoneyText(copper) or "" end
    recipeList = createScrollList(recipesTab, Table.CreateTableRow, function(row, recipeRow)
        Table.LayoutRow(row, recipeCells)
        row.icon:SetTexture(recipeRow.icon or QUESTION_MARK_ICON)
        -- recipeRow.name is escaped (Model): the colour code wraps it, a peer's own codes stay plain text
        if recipeRow.learned == false then
            row.label:SetText("|cff808080" .. recipeRow.name .. "|r")   -- nobody in scope knows it
        else
            row.label:SetText(RecipeTable.Coloured(recipeRow.name, addon.Api.QualityHex(recipeRow.quality)))
        end
        Table.SetCell(row, "itemLevel", numberText(recipeRow.itemLevel))
        Table.SetCell(row, "requiredLevel", numberText(recipeRow.requiredLevel))
        Table.SetCell(row, "profession", "|cffaaaaaa" .. recipeRow.profession .. "|r")
        Table.SetCell(row, "skill", numberText(recipeRow.skill))
        Table.SetCell(row, "category", "|cffaaaaaa" .. addon.Utility.Escape(recipeRow.categoryLabel or "") .. "|r")
        Table.SetCell(row, "auctionPrice", recipeRow.auctionPrice and addon.Model.MoneyText(recipeRow.auctionPrice) or "")
        Table.SetCell(row, "vendorPrice", recipeRow.vendorPrice and addon.Model.MoneyText(recipeRow.vendorPrice) or "")
        Table.SetCell(row, "craftCost", recipeRow.craftCost and addon.Model.MoneyText(recipeRow.craftCost) or "")
        Table.SetCell(row, "bestCost", recipeRow.bestCost and addon.Model.MoneyText(recipeRow.bestCost) or "")
        Table.SetCell(row, "flip", flipText(recipeRow.flip))
        Table.SetCell(row, "bestFlip", flipText(recipeRow.bestFlip))
        row.selectionHighlight:SetShown(recipeRow.recipeID == windowState.selectedRecipe)
        row.clickTarget = { recipeID = recipeRow.recipeID }
        row:SetScript("OnClick", function(self, mouseButton)
            if Table.ModifiedRowClick(self, mouseButton) or Table.ItemMenuClick(self, mouseButton) then return end
            windowState.selectedRecipe = recipeRow.recipeID
            recipeList:Refresh(); refreshDetail()
        end)
        -- crafters are looked up on hover/click only (not for every row on every refresh)
        local function contactName() return addon.Model.RecipeContact(addon.Store.Crafters(recipeRow.recipeID), me()) end
        row.onIconEnter = function(iconButton)
            local crafterName = contactName()
            showRecipeTooltip(iconButton, recipeRow.recipeID,
                crafterName and Format(Text["Click: whisper {name} with this recipe"], { name = shortName(crafterName) }))
        end
        row.onIconClick = function()
            whisper(contactName(), function() return recipeChatText(recipeRow.recipeID) end)
        end
    end)
    recipeList:SetPoint("TOPLEFT", recipesTab, "TOPLEFT", 0, -54)
    recipeList:SetPoint("BOTTOMRIGHT", detailFrame, "BOTTOMLEFT", -12, 0)
    recipeHeader:SetPoint("TOPLEFT", recipesTab, "TOPLEFT", 0, -34)
    recipeHeader:SetPoint("RIGHT", recipeList, "RIGHT", -Table.SLIDER_SPACE, 0)
    recipeList.onLayout = function(list)
        local settings = interfaceSettings()
        recipeCells = RecipeTable.Layout(RecipeTable.VisibleColumns(settings), list:ContentWidth())
        recipeHeader:SetColumns(recipeCells, RecipeTable.GetSort(settings))
        -- a narrow window: the table keeps its minimum width and scrolls sideways instead of running under the detail panel
        return RecipeTable.TableWidth(recipeCells)
    end
    recipeList.onHorizontalScroll = function(offset) recipeHeader:SetHorizontalOffset(offset) end
    mainFrame.recipesEmptyText = createFontString(recipesTab, "GameFontDisable", "CENTER")
    mainFrame.recipesEmptyText:SetPoint("CENTER", recipeList, "CENTER", 0, 0); mainFrame.recipesEmptyText:SetWidth(380)
    mainFrame.recipesEmptyText:SetText(Text["No recipes known yet. Click your profession icons at the bottom left once."])
    -- one secure button per own profession (see "profession scan buttons" above)
    for buttonIndex = 1, MAXIMUM_PROFESSION_BUTTONS do professionBar.buttons[buttonIndex] = createProfessionButton(recipesTab, buttonIndex) end
    -- attention label next to the buttons (positioned and shown by refreshProfessionBar)
    local scanHint = CreateFrame("Frame", nil, recipesTab)
    scanHint:SetSize(1, 1); scanHint:SetPoint("BOTTOMLEFT", mainFrame.footer, "BOTTOMLEFT", 0, 0)
    local scanHintText = createFontString(scanHint, "GameFontNormalLarge", "LEFT")
    scanHintText:SetText(Text["<- CLICK HERE"]); scanHintText:SetTextColor(1, 0.82, 0)
    scanHint:SetScript("OnUpdate", function()
        scanHintText:SetAlpha(0.55 + 0.45 * math.abs(math.sin((GetTime and GetTime() or 0) * 3)))
    end)
    scanHint:Hide()
    mainFrame.scanHint, mainFrame.scanHintText = scanHint, scanHintText

    -- detail panel (detailFrame is created above, the table is anchored to it)
    detailPanel.icon = detailFrame:CreateTexture(nil, "ARTWORK"); detailPanel.icon:SetSize(32, 32); detailPanel.icon:SetPoint("TOPLEFT", 0, 0)
    detailPanel.title = createFontString(detailFrame, "GameFontNormalLarge")
    detailPanel.title:SetPoint("LEFT", detailPanel.icon, "RIGHT", 8, 0); detailPanel.title:SetPoint("RIGHT", 0, 0)
    -- the recipe's icon and title: hover shows the recipe, Shift/Ctrl click links or previews it
    local titleButton = CreateFrame("Button", nil, detailFrame)
    titleButton:SetPoint("TOPLEFT", detailPanel.icon, "TOPLEFT", 0, 0); titleButton:SetPoint("BOTTOM", detailPanel.icon, "BOTTOM", 0, 0)
    titleButton:SetPoint("RIGHT", detailPanel.title, "RIGHT", 0, 0)
    titleButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    titleButton:SetScript("OnEnter", function(self)
        if windowState.selectedRecipe then showRecipeTooltip(self, windowState.selectedRecipe) end
    end)
    titleButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    titleButton:SetScript("OnClick", function(self, mouseButton)
        if not windowState.selectedRecipe then return end
        local target = { recipeID = windowState.selectedRecipe }
        if not addon.ItemClicks.Item(target, mouseButton) then addon.ItemMenu.RowClick(self, target, mouseButton) end
    end)
    detailPanel.titleButton = titleButton
    detailPanel.effectText = createFontString(detailFrame, "GameFontGreenSmall")
    detailPanel.effectText:SetPoint("TOPLEFT", detailPanel.icon, "BOTTOMLEFT", 0, -2); detailPanel.effectText:SetPoint("RIGHT", 0, 0)
    detailPanel.effectText:SetWordWrap(false)
    detailPanel.reagentsLabel = createFontString(detailFrame, "GameFontNormal")
    detailPanel.reagentsLabel:SetPoint("TOPLEFT", 0, -44); detailPanel.reagentsLabel:SetText(Text["Reagents"])
    -- the reagent tree: one scrolling list of lines with +/- (break a reagent down into its own reagents), have/need and
    -- what the line costs at the auction house; the cost of the whole choice under it
    detailPanel.reagentLines = {}
    detailPanel.reagentArea = addon.MailPanel.CreateScrollArea(detailFrame, 278, 5 * REAGENT_LINE_HEIGHT)
    detailPanel.reagentArea:SetPoint("TOPLEFT", 0, -62)
    createReagentLine = function(parent)
        local line = CreateFrame("Frame", nil, parent)
        line:SetSize(278, REAGENT_LINE_HEIGHT)
        line:EnableMouse(true)
        local hover = line:CreateTexture(nil, "HIGHLIGHT"); hover:SetAllPoints(); hover:SetColorTexture(1, 1, 1, 0.08)
        line.toggle = CreateFrame("Button", nil, line)
        line.toggle:SetSize(REAGENT_TOGGLE_SIZE, REAGENT_TOGGLE_SIZE)
        line.toggle.text = createFontString(line.toggle, "GameFontNormal"); line.toggle.text:SetPoint("CENTER", 0, 0)
        line.toggle:SetScript("OnClick", function(self)
            local owner = self:GetParent()
            if owner.recipeID and owner.treeLine then UI.ToggleReagentLine(owner.recipeID, owner.treeLine.key) end
        end)
        line.toggle:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self:GetParent().treeLine and self:GetParent().treeLine.expanded and Text["Hide the reagents of this item."]
                or Text["Show the reagents this item is made from."], 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        line.toggle:SetScript("OnLeave", function() GameTooltip:Hide() end)
        line.icon = line:CreateTexture(nil, "ARTWORK"); line.icon:SetSize(16, 16)
        line.price = createFontString(line, "GameFontHighlightSmall"); line.price:SetPoint("RIGHT", -2, 0); line.price:SetJustifyH("RIGHT")
        line.label = createFontString(line, "GameFontHighlightSmall")
        line.label:SetPoint("LEFT", line.icon, "RIGHT", 4, 0); line.label:SetPoint("RIGHT", line.price, "LEFT", -6, 0)
        line.label:SetJustifyH("LEFT")
        if line.label.SetWordWrap then line.label:SetWordWrap(false) end
        line:SetScript("OnEnter", function(self)
            local treeLine = self.treeLine
            if not treeLine then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink("item:" .. treeLine.itemID)
            if treeLine.buyValue and treeLine.missing > 0 then
                GameTooltip:AddLine(Format(Text["Buy: {value}"], { value = addon.Model.MoneyText(treeLine.buyValue) }), 1, 1, 1)
            end
            if treeLine.expanded then
                GameTooltip:AddLine(treeLine.craftValue and Format(Text["From its reagents: {value}"], { value = addon.Model.MoneyText(treeLine.craftValue) })
                    or Text["From its reagents: no price for every part"], 0.6, 0.8, 1)
            end
            if treeLine.covered then GameTooltip:AddLine(Text["You hold the item above in full: not counted in To buy."], 0.6, 0.6, 0.6, true) end
            addon.ItemClicks.AddTooltipHint(GameTooltip, { itemID = treeLine.itemID })
            GameTooltip:Show()
        end)
        line:SetScript("OnLeave", function() GameTooltip:Hide() end)
        line:SetScript("OnMouseUp", function(self, mouseButton)
            if not (self.treeLine and self:IsMouseOver()) then return end
            local target = { itemID = self.treeLine.itemID }
            if not addon.ItemClicks.Item(target, mouseButton) then addon.ItemMenu.RowClick(self, target, mouseButton) end
        end)
        return line
    end
    -- the cost rows under the list, stacked (refreshReagentTree places the shown ones); hover explains each
    local costTooltips = {
        buy = { Text["To buy"], Text["What the missing reagents cost as chosen with + and -. Grey ? = lines without a price."] },
        reagents = { Text["Reagent value"], Text["The recipe's reagents at the auction house, as if bought."] },
        item = { Text["Item value"], Text["The crafted item at the auction house."] },
        difference = { Text["Difference"], Text["Item value minus reagent value."] },
    }
    detailPanel.costRows = {}
    for _, rowKey in ipairs(COST_ROW_ORDER) do
        local row = CreateFrame("Frame", nil, detailFrame)
        row:SetSize(200, COST_ROW_HEIGHT)
        row:EnableMouse(true)
        row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(COST_ROW_HEIGHT - 1, COST_ROW_HEIGHT - 1); row.icon:SetPoint("LEFT", 0, 0)
        row.icon:SetTexture(COST_ICONS[rowKey] or COST_ICONS.gain)
        row.value = createFontString(row, "GameFontHighlightSmall"); row.value:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(costTooltips[rowKey][1], 1, 1, 1)
            GameTooltip:AddLine(costTooltips[rowKey][2], 1, 0.82, 0, true)
            if rowKey == "buy" and (self.unpriced or 0) > 0 then
                GameTooltip:AddLine(Format(Text["({n} without price)"], { n = self.unpriced }), 0.6, 0.6, 0.6)
            end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:Hide()
        detailPanel.costRows[rowKey] = row
    end
    detailPanel.noReagentsText = createFontString(detailFrame, "GameFontDisableSmall")
    detailPanel.noReagentsText:SetPoint("TOPLEFT", 0, -64); detailPanel.noReagentsText:SetText(Text["reagents unknown (not scanned yet)"])
    detailPanel.craftersLabel = createFontString(detailFrame, "GameFontNormal")
    detailPanel.craftersLabel:SetPoint("TOPLEFT", 0, -222); detailPanel.craftersLabel:SetText(Text["Who can craft it (click to whisper)"])
    detailPanel.crafterLines = {}
    for lineIndex = 1, 7 do
        local crafterLine = CreateFrame("Button", nil, detailFrame)
        crafterLine:SetSize(300, 18); crafterLine:SetPoint("TOPLEFT", 0, -222 - lineIndex * 19)
        local hoverHighlight = crafterLine:CreateTexture(nil, "HIGHLIGHT"); hoverHighlight:SetAllPoints(); hoverHighlight:SetColorTexture(1, 1, 1, 0.1)
        crafterLine.label = createFontString(crafterLine, "GameFontHighlightSmall"); crafterLine.label:SetPoint("LEFT", 2, 0)
        crafterLine:SetScript("OnClick", function(self)
            local recipeID = windowState.selectedRecipe
            if self.crafterName then whisper(self.crafterName, recipeID and function() return recipeChatText(recipeID) end) end
        end)
        detailPanel.crafterLines[lineIndex] = crafterLine
    end
    detailPanel.moreCraftersText = createFontString(detailFrame, "GameFontDisableSmall")
    detailPanel.moreCraftersText:SetPoint("TOPLEFT", 0, -222 - 8 * 19)
    detailPanel.moreCraftersText:SetWidth(296); detailPanel.moreCraftersText:SetJustifyH("LEFT")
    detailPanel.frame = detailFrame
    -- "Learn it from": the recipe's sources (trainer, vendor, recipe item, drop); hover lists all of them
    local sourcesBox = CreateFrame("Frame", nil, detailFrame)
    sourcesBox:SetWidth(300); sourcesBox:EnableMouse(true); sourcesBox:Hide()
    sourcesBox.label = createFontString(sourcesBox, "GameFontNormal")
    sourcesBox.label:SetPoint("TOPLEFT", 0, 0); sourcesBox.label:SetText(Text["Learn it from:"])
    sourcesBox.text = createFontString(sourcesBox, "GameFontHighlightSmall")
    sourcesBox.text:SetPoint("TOPLEFT", 2, -18); sourcesBox.text:SetWidth(296); sourcesBox.text:SetJustifyH("LEFT")
    if sourcesBox.text.SetWordWrap then sourcesBox.text:SetWordWrap(false) end
    if sourcesBox.text.SetSpacing then sourcesBox.text:SetSpacing(2) end
    sourcesBox:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(Text["Learn it from:"], 1, 1, 1)
        for _, sourceLine in ipairs(self.lines or {}) do GameTooltip:AddLine(sourceLine, 1, 0.82, 0, true) end
        GameTooltip:Show()
    end)
    sourcesBox:SetScript("OnLeave", function() GameTooltip:Hide() end)
    detailPanel.sourcesBox = sourcesBox
    detailPanel.quantityBox = CreateFrame("EditBox", nil, detailFrame, "InputBoxTemplate")
    detailPanel.quantityBox:SetSize(30, 20); detailPanel.quantityBox:SetPoint("BOTTOMLEFT", 6, 8); detailPanel.quantityBox:SetAutoFocus(false)
    detailPanel.quantityBox:SetNumeric(true); detailPanel.quantityBox:SetText("1"); detailPanel.quantityBox:SetMaxLetters(2)
    detailPanel.quantityBox:SetScript("OnTextChanged", function() refreshReagentTree(windowState.selectedRecipe) end)
    detailPanel.noteBox = CreateFrame("EditBox", nil, detailFrame, "InputBoxTemplate")
    detailPanel.noteBox:SetSize(130, 20); detailPanel.noteBox:SetPoint("LEFT", detailPanel.quantityBox, "RIGHT", 12, 0)
    detailPanel.noteBox:SetAutoFocus(false)
    detailPanel.noteBox:SetMaxLetters(80)
    -- the order note limit is 80 BYTES (Orders.lua); multi-byte characters (umlauts, Cyrillic, CJK) count 2-4 bytes each
    if detailPanel.noteBox.SetMaxBytes then detailPanel.noteBox:SetMaxBytes(80) end
    -- the request icon, placed by refreshDetail from Model.RequestRowLayout like the buy icons
    local requestButton = CreateFrame("Button", nil, detailFrame)
    requestButton:SetSize(22, 22)
    requestButton.icon = requestButton:CreateTexture(nil, "ARTWORK"); requestButton.icon:SetAllPoints()
    requestButton.icon:SetTexture("Interface\\Icons\\INV_Crate_01")
    requestButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    if requestButton.SetMotionScriptsWhileDisabled then requestButton:SetMotionScriptsWhileDisabled(true) end
    requestButton:SetScript("OnEnter", function(self)
        local quantity = math.max(1, tonumber(detailPanel.quantityBox:GetText()) or 1)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(Text["Request"], 1, 1, 1)
        GameTooltip:AddLine(Format(Text["Post an order for {qty}x this recipe to the guild"], { qty = quantity }), nil, nil, nil, true)
        if self.reason then GameTooltip:AddLine(self.reason, 1, 0.3, 0.3, true) end
        GameTooltip:Show()
    end)
    requestButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    detailPanel.requestButton = requestButton
    requestButton:SetScript("OnClick", function()
        local recipeID = windowState.selectedRecipe
        if not recipeID then return end
        local order = UI.CreateOrder(recipeID, tonumber(detailPanel.quantityBox:GetText()) or 1, detailPanel.noteBox:GetText() or "")
        if order then
            detailPanel.noteBox:SetText(""); detailPanel.quantityBox:SetText("1")
            selectTab("orders")
        end
    end)
    requestButton:SetPoint("BOTTOMLEFT", detailFrame, "BOTTOMLEFT", addon.Model.RequestRowLayout(false).request.x, 7)
    -- with Auctionator: buy the crafted item, or the reagents, for the quantity in the box (placed by refreshDetail)
    detailPanel.buyButtons = {}
    for _, buyAction in ipairs({
        { key = "buyItem", mode = "item", icon = "Interface\\Icons\\INV_Misc_Coin_01", tooltip = Text["Buy the crafted item with Auctionator"] },
        { key = "buyMats", mode = "mats", icon = "Interface\\Icons\\INV_Fabric_Linen_01", tooltip = Text["Buy the reagents with Auctionator"] },
    }) do
        local buyButton = CreateFrame("Button", nil, detailFrame)
        buyButton:SetSize(22, 22)
        buyButton.icon = buyButton:CreateTexture(nil, "ARTWORK"); buyButton.icon:SetAllPoints(); buyButton.icon:SetTexture(buyAction.icon)
        buyButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        if buyButton.SetMotionScriptsWhileDisabled then buyButton:SetMotionScriptsWhileDisabled(true) end
        buyButton:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(buyAction.tooltip, 1, 1, 1)
            if self.reason then GameTooltip:AddLine(self.reason, 1, 0.3, 0.3, true) end
            GameTooltip:Show()
        end)
        buyButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
        buyButton:SetScript("OnClick", function()
            local recipeID = windowState.selectedRecipe
            if not recipeID then return end
            local quantity = math.max(1, tonumber(detailPanel.quantityBox:GetText()) or 1)
            UI.ShowRecipeBuyDialog(recipeID, buyAction.mode, quantity)
        end)
        detailPanel.buyButtons[buyAction.key] = buyButton
    end
end

------------------------------------------------------------------ Auctionator buy list (collected orders and recipes)

-- `settings[key][character]`, created on first use (saved per character)
---@param key string
---@return table|nil
local function perCharacterList(key)
    local settings, myName = interfaceSettings(), me()
    if not settings or not myName then return nil end
    if type(settings[key]) ~= "table" then settings[key] = {} end
    if type(settings[key][myName]) ~= "table" then settings[key][myName] = {} end
    return settings[key][myName]
end

-- the orders collected for the next auction house visit
---@return string[]|nil
local function buyCollection() return perCharacterList("buyListOrders") end

-- the recipes (crafted item or reagents) collected for the next auction house visit
---@return BuyListRecipeEntry[]|nil
local function buyRecipeCollection() return perCharacterList("buyListRecipes") end

-- the collection starts fresh (Core/Game/Events.lua, when the auction house closes after its search ran)
function UI.ClearBuyCollection()
    local collection, recipeCollection = buyCollection(), buyRecipeCollection()
    if collection then addon.Utility.Wipe(collection) end
    if recipeCollection then addon.Utility.Wipe(recipeCollection) end
    addon.Log.Information("window.buylist", "the collected buy list was cleared after the auction house visit", {})
end

-- Rebuilds the Auctionator list from every collected order and recipe: searched at once at the auction house, else the
-- next time it opens. On failure a copy box with the import text.
---@param reason string what was added, for the log
local function rebuildBuyList(reason)
    local collection, recipeCollection = buyCollection(), buyRecipeCollection()
    if not collection or not recipeCollection then return end
    addon.BuyList.CollectionPrune(collection, addon.orders)
    addon.BuyList.RecipeEntryPrune(recipeCollection, addon.Store)
    local settings = interfaceSettings()
    local subtract = settings and settings.buyListSubtract or false
    local buyList = addon.BuyList.Build(addon.Store, addon.orders, collection,
        { subtract = subtract, owned = addon.Api.ItemCount, itemName = addon.Api.ItemName }, recipeCollection)
    local listName, Bridge = Text["ProfessionShare buy list"], addon.AuctionatorBridge
    local created, failure, searchState = false, nil, "none"
    local withData = (buyList.orderCount - #buyList.missingRecipes) + (buyList.recipeCount - #buyList.missingRecipeEntries)
    if #buyList.items == 0 then
        if withData > 0 and #buyList.unnamed == 0 then
            addon.Print(subtract and Text["Nothing to buy: you already have everything on the collected buy list."]
                or Text["Nothing to buy for the collected buy list."])
        end
    else
        local ok, errorText, importText = Bridge.Export(listName, buyList.items)
        created, failure = ok, errorText
        if ok and Bridge.IsAuctionHouseOpen() then
            local searched, searchError = Bridge.Search(buyList.items)
            searchState = searched and "now" or "failed"
            if searched then
                addon.Print(Format(Text["Auctionator shopping list {name} created; searching {n} items in the Shopping tab."],
                    { name = listName, n = #buyList.items }))
            else
                addon.Print(Format(Text["Auctionator shopping list {name} created with {n} items. The search did not start: {error}"],
                    { name = listName, n = #buyList.items, error = addon.Utility.Escape(tostring(searchError)) }))
            end
        elseif ok and not (settings and settings.buyListSearchOnOpen == false) then
            Bridge.SetPendingSearch(buyList.items)
            searchState = "pending"
            addon.Print(Format(Text["Buy list: {orders} orders, {recipes} recipes, {n} items. The search starts when you open the auction house."],
                { orders = #collection, recipes = #recipeCollection, n = #buyList.items }))
        elseif ok then
            addon.Print(Format(Text["Auctionator shopping list {name} created with {n} items. Open the auction house, Shopping tab."],
                { name = listName, n = #buyList.items }))
        else
            UI.ShowCopyDialog(importText, Text["Auctionator buy list failed"],
                Format(Text["Auctionator could not create the list: {error}"], { error = addon.Utility.Escape(tostring(errorText)) })
                    .. "\n" .. Text["Copy the text below (Ctrl+A, Ctrl+C) and paste it in Auctionator: Shopping, Import."])
        end
    end
    if #buyList.missingRecipes > 0 then
        addon.Print(Format(Text["No reagent data for {n} collected orders: nobody who knows the recipe has shared it yet."],
            { n = #buyList.missingRecipes }))
    end
    if #buyList.missingRecipeEntries > 0 then
        addon.Print(Format(Text["{n} collected recipes were left out: their item or reagent data is missing."],
            { n = #buyList.missingRecipeEntries }))
    end
    if #buyList.unnamed > 0 then
        addon.Print(Format(Text["{n} reagents were left out: their item names are not loaded yet. Try again in a moment."],
            { n = #buyList.unnamed }))
    end
    addon.Log.Information("window.buylist", reason, { orders = #collection, recipes = #recipeCollection,
        items = #buyList.items, subtract = subtract, created = created, failure = failure, search = searchState })
end

-- Adds an order to the collected buy list and rebuilds the Auctionator list.
---@param orderID string
local function addToBuyCollection(orderID)
    local collection = buyCollection()
    if not collection then return end
    addon.BuyList.CollectionAdd(collection, orderID)
    rebuildBuyList("an order was added to the Auctionator buy list")
end

UI.AddToBuyList = addToBuyCollection

-- Adds a recipe (its crafted item, or its reagents) to the collected buy list and rebuilds the Auctionator list.
---@param recipeID integer
---@param mode "item"|"mats"
---@param quantity integer
local function addRecipeToBuyCollection(recipeID, mode, quantity)
    local recipeCollection = buyRecipeCollection()
    if not recipeCollection then return end
    if not addon.BuyList.RecipeEntryAdd(recipeCollection, recipeID, mode, quantity) then return end
    rebuildBuyList("a recipe was added to the Auctionator buy list")
end

---@type table|nil
local buyDialog

---@return table
local function ensureBuyDialog()
    if buyDialog then return buyDialog end
    local frameName = addon.FRAME_PREFIX .. "BuyListDialog"
    buyDialog = createDialogFrame(frameName)
    buyDialog:SetSize(380, 210); buyDialog:SetPoint("CENTER"); buyDialog:SetFrameStrata("DIALOG")
    buyDialog:SetMovable(true); buyDialog:EnableMouse(true); buyDialog:RegisterForDrag("LeftButton")
    buyDialog:SetScript("OnDragStart", buyDialog.StartMoving); buyDialog:SetScript("OnDragStop", buyDialog.StopMovingOrSizing)
    table.insert(UISpecialFrames, frameName)
    buyDialog.title = createFontString(buyDialog, "GameFontNormalLarge"); buyDialog.title:SetPoint("TOP", 0, -6)
    buyDialog.orderText = createFontString(buyDialog, "GameFontHighlight")
    buyDialog.orderText:SetPoint("TOPLEFT", 14, -34); buyDialog.orderText:SetPoint("RIGHT", -14, 0); buyDialog.orderText:SetJustifyH("LEFT")
    buyDialog.reagentsText = createFontString(buyDialog, "GameFontHighlightSmall")
    buyDialog.reagentsText:SetPoint("TOPLEFT", buyDialog.orderText, "BOTTOMLEFT", 0, -6); buyDialog.reagentsText:SetPoint("RIGHT", -14, 0)
    buyDialog.reagentsText:SetJustifyH("LEFT")
    local subtractCheck = CreateFrame("CheckButton", nil, buyDialog, "UICheckButtonTemplate")
    subtractCheck:SetSize(24, 24); subtractCheck:SetPoint("TOPLEFT", buyDialog.reagentsText, "BOTTOMLEFT", -4, -8)
    local subtractLabel = createFontString(subtractCheck, "GameFontHighlightSmall")
    subtractLabel:SetPoint("LEFT", subtractCheck, "RIGHT", 2, 0); subtractLabel:SetText(Text["Subtract what I have"])
    subtractCheck:SetScript("OnClick", function(self)
        local settings = interfaceSettings()
        if settings then settings.buyListSubtract = self:GetChecked() and true or nil end
    end)
    buyDialog.subtractCheck = subtractCheck
    buyDialog.hintText = createFontString(buyDialog, "GameFontDisableSmall")
    buyDialog.hintText:SetPoint("TOPLEFT", subtractCheck, "BOTTOMLEFT", 4, -6); buyDialog.hintText:SetPoint("RIGHT", -14, 0)
    buyDialog.hintText:SetJustifyH("LEFT"); if buyDialog.hintText.SetWordWrap then buyDialog.hintText:SetWordWrap(true) end
    buyDialog.addButton = createButton(buyDialog, Text["Add"], 90, 22, function()
        buyDialog:Hide()
        if buyDialog.onAdd then buyDialog.onAdd() end
    end)
    buyDialog.addButton:SetPoint("BOTTOMRIGHT", -12, 10)
    local cancelButton = createButton(buyDialog, Text["Cancel"], 90, 22, function() buyDialog:Hide() end)
    cancelButton:SetPoint("RIGHT", buyDialog.addButton, "LEFT", -6, 0)
    return buyDialog
end

-- Fills and shows the buy dialog: title, the subject line, what is added (itemCounts by item id), the subtract option,
-- when the list is searched, and what Add does.
---@param title string
---@param subjectText string
---@param itemCounts table<integer, integer>
---@param emptyText string shown (and Add disabled) when itemCounts is empty
---@param onAdd function
local function openBuyDialog(title, subjectText, itemCounts, emptyText, onAdd)
    local dialog = ensureBuyDialog()
    dialog.title:SetText(title)
    dialog.onAdd = onAdd
    dialog.orderText:SetText(subjectText)
    dialog.reagentsText:SetText(next(itemCounts) and addon.Model.ItemListText(itemCounts, addon.Api.ItemName) or emptyText)
    local settings = interfaceSettings()
    dialog.subtractCheck:SetChecked(settings and settings.buyListSubtract or false)
    local hint
    if addon.AuctionatorBridge.IsAuctionHouseOpen() then hint = Text["The auction house is open: the search starts at once."]
    elseif settings and settings.buyListSearchOnOpen == false then hint = Text["The list waits in Auctionator's Shopping tab."]
    else hint = Text["The buy list is searched the next time you open the auction house."] end
    dialog.hintText:SetText(hint .. " " .. Format(Text["Collected so far: {orders} orders, {recipes} recipes."],
        { orders = #(buyCollection() or {}), recipes = #(buyRecipeCollection() or {}) }))
    dialog.addButton:SetEnabled(next(itemCounts) ~= nil)
    dialog:Show()
end

-- The dialog of the row's Auctionator action: the order, its reagents, "Subtract what I have", when the list is searched.
---@param orderID string
local function showBuyDialog(orderID)
    local order = addon.orders:Get(orderID)
    if not order then return end
    local catalogEntry = addon.Store.GetRecipe(order.recipeID)
    local reagents = {}
    for _, reagent in ipairs(catalogEntry and catalogEntry.reagents or {}) do
        reagents[reagent.itemID] = (reagents[reagent.itemID] or 0) + reagent.count * order.qty
    end
    openBuyDialog(Text["Add to the Auctionator buy list"], ("%dx %s"):format(order.qty, addon.Model.OrderRecipeName(addon.Store, order)),
        reagents, Text["No reagent data for this recipe yet."], function() addToBuyCollection(orderID) end)
end

-- The dialog of the detail panel's buy icons: the crafted item ("item") or the reagents ("mats") of `quantity` crafts.
---@param recipeID integer
---@param mode "item"|"mats"
---@param quantity integer
function UI.ShowRecipeBuyDialog(recipeID, mode, quantity)
    quantity = math.min(addon.BuyList.MAXIMUM_RECIPE_QUANTITY, math.max(1, math.floor(tonumber(quantity) or 1)))
    local catalogEntry = addon.Store.GetRecipe(recipeID)
    local itemCounts, title, emptyText = {}, nil, nil
    if mode == "item" then
        title, emptyText = Text["Buy the crafted item with Auctionator"], Text["This recipe makes no item that can be bought."]
        local craftedItemID = catalogEntry and catalogEntry.produces
        if craftedItemID then itemCounts[craftedItemID] = quantity end
    else
        title, emptyText = Text["Buy the reagents with Auctionator"], Text["No reagent data for this recipe yet."]
        for _, reagent in ipairs(catalogEntry and catalogEntry.reagents or {}) do
            itemCounts[reagent.itemID] = (itemCounts[reagent.itemID] or 0) + reagent.count * quantity
        end
    end
    openBuyDialog(title, ("%dx %s"):format(quantity, addon.Model.RecipeName(addon.Store, recipeID)), itemCounts, emptyText,
        function() addRecipeToBuyCollection(recipeID, mode, quantity) end)
end

------------------------------------------------------------------ order actions (right-click menu)

---@param actionName string
---@param orderID string
local function runOrderAction(actionName, orderID)
    if not UI.RequireSharing() then return end
    local changedOrder
    if actionName == "claim" then changedOrder = addon.orders:Claim(orderID, me())
    elseif actionName == "withdraw" then changedOrder = addon.orders:Withdraw(orderID, me())
    elseif actionName == "done" then changedOrder = addon.orders:Close(orderID, me(), "done")
    elseif actionName == "cancel" then changedOrder = addon.orders:Close(orderID, me(), "cancelled") end
    addon.Log.Information("window.order", "an order action was used", { action = actionName, orderID = orderID, changed = changedOrder ~= nil })
    afterOrderChange(changedOrder)
end

-- for the order window: the same order actions, whispers and mail queueing as the order rows
UI.RunOrderAction = runOrderAction
UI.Whisper = whisper
UI.RecipeChatText = recipeChatText

-- the right-click menu of an order row: every order action, the impossible ones greyed out
---@param owner table
---@param orderRow OrderRow
local function showOrderMenu(owner, orderRow)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    local contactName = addon.Model.OrderContact(orderRow, me())
    MenuUtil.CreateContextMenu(owner, function(_, rootDescription)
        rootDescription:CreateTitle(("%dx %s"):format(orderRow.qty, orderRow.recipeName))
        local function entry(label, enabled, action)
            local button = rootDescription:CreateButton(label, action)
            if not enabled and button and button.SetEnabled then button:SetEnabled(false) end
        end
        local infoTarget = addon.ItemInfoView.MenuTarget({ recipeID = orderRow.recipeID })
        entry(Text["More info"], infoTarget ~= nil and infoTarget.itemID ~= nil, function()
            if infoTarget and infoTarget.itemID then addon.ItemInfoWindow.Show(infoTarget.itemID) end
        end)
        if rootDescription.CreateDivider then rootDescription:CreateDivider() end
        entry(Text["I'll craft it"], orderRow.canClaim, function() runOrderAction("claim", orderRow.id) end)
        entry(Text["Withdraw"], orderRow.canWithdraw, function() runOrderAction("withdraw", orderRow.id) end)
        entry(Text["Mark done"], orderRow.canDone, function() runOrderAction("done", orderRow.id) end)
        entry(Text["Cancel order"], orderRow.canCancel, function() runOrderAction("cancel", orderRow.id) end)
        entry(contactName and Format(Text["Whisper {name}"], { name = shortName(contactName) }) or Text["Whisper"], contactName ~= nil,
            function() whisper(contactName, function() return recipeChatText(orderRow.recipeID, orderRow.qty) end) end)
        if addon.AuctionatorBridge.IsAvailable() then
            if rootDescription.CreateDivider then rootDescription:CreateDivider() end
            entry(Text["Add to the Auctionator buy list"], orderRow.hasReagents, function() showBuyDialog(orderRow.id) end)
        end
    end)
end

------------------------------------------------------------------ Orders tab

local ACTION_ICON_SIZE = ROW_HEIGHT - 4
local ACTION_STEP = ACTION_ICON_SIZE + 3   -- icon plus gap
local ACTION_SLOTS = 8

---@class RowAction
---@field key string
---@field icon string texture path
---@field tooltip string

-- `count` icon buttons for a list row's action column (placed by layoutRowActions)
---@param row table
---@param count integer
local function addRowActionButtons(row, count)
    row.actionButtons = {}
    for slot = 1, count do
        local actionButton = CreateFrame("Button", nil, row)
        actionButton:SetSize(ACTION_ICON_SIZE, ACTION_ICON_SIZE)
        actionButton.icon = actionButton:CreateTexture(nil, "ARTWORK"); actionButton.icon:SetAllPoints()
        actionButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        actionButton.countText = actionButton:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        actionButton.countText:SetPoint("BOTTOMRIGHT", 2, -2)
        actionButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.actionButtons[slot] = actionButton
    end
end

-- Shows `actions` in the row's action column, packed against the right text (rightWidth px from the row's edge):
-- tooltip per icon, greyed out and unclickable when enabledByKey[key] is not true; a click calls onAction(key, button).
-- countByKey (optional) puts a number on an icon (nothing for 0). The row label ends left of the icons.
---@param row table
---@param actions RowAction[]
---@param enabledByKey table<string, any>
---@param onAction fun(key: string, button: table)
---@param rightWidth number
---@param countByKey? table<string, integer>
local function layoutRowActions(row, actions, enabledByKey, onAction, rightWidth, countByKey)
    row.label:SetPoint("RIGHT", -(rightWidth + 4) - #actions * ACTION_STEP, 0)
    for slot, actionButton in ipairs(row.actionButtons) do
        local action = actions[slot]
        actionButton:SetShown(action ~= nil)
        if action then
            local enabled = enabledByKey[action.key] and true or false
            actionButton:ClearAllPoints()
            actionButton:SetPoint("RIGHT", row, "RIGHT", -rightWidth - (#actions - slot) * ACTION_STEP, 0)
            actionButton.icon:SetTexture(action.icon)
            if actionButton.icon.SetDesaturated then actionButton.icon:SetDesaturated(not enabled) end
            actionButton.icon:SetAlpha(enabled and 1 or 0.4)
            actionButton:SetEnabled(enabled)
            local count = countByKey and countByKey[action.key] or 0
            actionButton.countText:SetText(count > 0 and tostring(count) or "")
            actionButton:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText(action.tooltip, 1, 1, 1)
                if count > 0 then GameTooltip:AddLine(Format(Text["{n} unread messages"], { n = count }), 0.4, 1, 0.6) end
                GameTooltip:Show()
            end)
            actionButton:SetScript("OnClick", function(self) onAction(action.key, self) end)
        end
    end
end

-- the action column of a Mail tab row
---@return RowAction[]
local function mailRowActions()
    return {
        { key = "up", icon = "Interface\\Buttons\\UI-ScrollBar-ScrollUpButton-Up", tooltip = Text["Move up"] },
        { key = "fill", icon = "Interface\\Icons\\INV_Letter_15", tooltip = Text["Fill this mail (mailbox open)"] },
        { key = "done", icon = "Interface\\RaidFrame\\ReadyCheck-Ready", tooltip = Text["Done: take what is attached off this mail"] },
        { key = "delete", icon = "Interface\\RaidFrame\\ReadyCheck-NotReady", tooltip = Text["Delete"] },
    }
end

-- The action column of an order row, left to right: the order window (with the unread chat count), the order actions,
-- then the buy list (only with Auctionator). Mails are not here: the mailbox panel plans them from the orders. Craft is not here: it casts, which needs the secure button in the top bar.
---@return { key: string, icon: string, tooltip: string }[]
local function rowActions()
    local actions = {
        { key = "details", icon = "Interface\\GossipFrame\\GossipGossipIcon", tooltip = Text["Order details, chat and history"] },
        { key = "claim", icon = "Interface\\Icons\\Trade_BlackSmithing", tooltip = Text["I'll craft it"] },
        { key = "withdraw", icon = "Interface\\Buttons\\UI-GroupLoot-Pass-Up", tooltip = Text["Withdraw"] },
        { key = "done", icon = "Interface\\RaidFrame\\ReadyCheck-Ready", tooltip = Text["Mark done"] },
        { key = "cancel", icon = "Interface\\RaidFrame\\ReadyCheck-NotReady", tooltip = Text["Cancel order"] },
    }
    if addon.AuctionatorBridge.IsAvailable() then
        actions[#actions + 1] = { key = "buy", icon = "Interface\\Icons\\INV_Misc_Coin_01", tooltip = Text["Add to the Auctionator buy list"] }
    end
    return actions
end

---@param ordersTab table
local function buildOrdersTab(ordersTab)
    -- one filter dropdown: which orders (radio) and whether finished ones are shown (checkbox)
    local function chooseFilter(filterIndex) windowState.orderFilterIndex = filterIndex; refreshOrders() end
    local filterDropdown = createMenuDropdown(ordersTab, "WowStyle1FilterDropdownTemplate", 170)
    if filterDropdown then
        filterDropdown:SetupMenu(function(_, rootMenu)
            rootMenu:CreateTitle(Text["Show"])
            local function isSelectedFilter(filterIndex) return windowState.orderFilterIndex == filterIndex end
            for filterIndex, orderFilter in ipairs(orderFilters()) do rootMenu:CreateRadio(orderFilter[2], isSelectedFilter, chooseFilter, filterIndex) end
            rootMenu:CreateTitle(Text["Status"])
            rootMenu:CreateCheckbox(Text["Show finished"], function() return windowState.showClosed end, function()
                windowState.showClosed = not windowState.showClosed
                refreshOrders()
            end)
        end)
    else   -- no menus: left click cycles the filter, right click shows or hides finished orders
        filterDropdown = createButton(ordersTab, Format(Text["Show: {filter}"], { filter = Text["All"] }), 170, 22, function() end)
        filterDropdown:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        filterDropdown:SetScript("OnClick", function(_, mouseButton)
            if mouseButton == "RightButton" then windowState.showClosed = not windowState.showClosed
            else windowState.orderFilterIndex = windowState.orderFilterIndex % #orderFilters() + 1 end
            refreshOrders()
        end)
    end
    mainFrame.orderFilterButton = filterDropdown
    filterDropdown:SetPoint("TOPLEFT", 0, 0)
    local helpText = createFontString(ordersTab, "GameFontDisableSmall", "RIGHT"); helpText:SetPoint("TOPRIGHT", 0, -6)
    helpText:SetPoint("LEFT", filterDropdown, "RIGHT", 140, 0)
    if helpText.SetWordWrap then helpText:SetWordWrap(false) end
    helpText:SetText(Text["Right-click an order for its actions. Request recipes on the Recipes tab."])
    mainFrame.ordersHelpText = helpText

    -- an order row: selectable, right-click menu, and an action column of icon buttons before the status text
    local function createOrderRow(list)
        local row = createSelectableRow(list)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        Table.EnableModifiedClicks(row)
        addRowActionButtons(row, ACTION_SLOTS)
        return row
    end
    orderList = createScrollList(ordersTab, createOrderRow, function(row, orderRow)
        row.icon:SetTexture((addon.Store.GetRecipe(orderRow.recipeID) or {}).icon or QUESTION_MARK_ICON)
        local claimerNames = {}
        for index, crafter in ipairs(orderRow.claimers) do claimerNames[index] = shortName(crafter) end
        local claimersText = #claimerNames > 0 and ("  -> |cff33ff99" .. table.concat(claimerNames, ", ") .. "|r") or ""
        local noteText = orderRow.note ~= "" and ("  |cff999999\"" .. orderRow.note .. "\"|r") or ""
        row.label:SetText(("%dx %s  |cffaaaaaa%s|r%s%s"):format(orderRow.qty, orderRow.recipeName,
            Format(Text["for {name}"], { name = shortName(orderRow.requester) }), claimersText, noteText))
        row.rightText:SetText((orderRow.status == "mailed" and MAILED_ICON or "") .. "|cff" .. (STATUS_COLOR[orderRow.status] or "ffffff")
            .. statusLabel(orderRow.status) .. "|r  " .. timeAgo(orderRow.createdAt))
        row.selectionHighlight:SetShown(orderRow.id == windowState.selectedOrder)
        row.clickTarget = { recipeID = orderRow.recipeID }
        row.onIconRightClick = function(self) showOrderMenu(self, orderRow) end
        row:SetScript("OnClick", function(self, mouseButton)
            if Table.ModifiedRowClick(self, mouseButton) then return end
            windowState.selectedOrder = orderRow.id
            refreshOrders()
            if mouseButton == "RightButton" then showOrderMenu(self, orderRow) end
        end)
        -- the action column, packed against the status text
        layoutRowActions(row, rowActions(), { details = true, claim = orderRow.canClaim, withdraw = orderRow.canWithdraw,
            done = orderRow.canDone, cancel = orderRow.canCancel, buy = orderRow.hasReagents },
            function(key, button)
                if key == "details" then addon.OrderWindow.Open(orderRow.id)
                elseif key == "buy" then showBuyDialog(orderRow.id)
                else runOrderAction(key, orderRow.id) end
            end, 126, { details = orderRow.unreadChat })
        local contactName = addon.Model.OrderContact(orderRow, me())
        row.onIconEnter = function(iconButton)
            showRecipeTooltip(iconButton, orderRow.recipeID,
                contactName and Format(Text["Click: whisper {name} with this recipe"], { name = shortName(contactName) }))
        end
        row.onIconClick = function()
            whisper(contactName, function() return recipeChatText(orderRow.recipeID, orderRow.qty) end)
        end
    end)
    orderList:SetPoint("TOPLEFT", 0, -30); orderList:SetPoint("BOTTOMRIGHT", 0, 0)
    mainFrame.ordersEmptyText = createFontString(ordersTab, "GameFontDisable")
    mainFrame.ordersEmptyText:SetPoint("CENTER", 0, 0); mainFrame.ordersEmptyText:SetText(Text["No orders yet."])
    -- secure Craft button (see "Craft button" above), in the top bar: a menu entry cannot cast, so it stays a button
    local craftTemplateOk, craftButton = pcall(CreateFrame, "Button", nil, addon.SecureDock.Holder(),
        "SecureActionButtonTemplate,UIPanelButtonTemplate")
    if craftTemplateOk and craftButton then
        craftButton:SetSize(120, 22)
        craftButton.minimumWidth, craftButton.SetLabel = 120, setButtonLabel
        craftButton:RegisterForClicks("AnyDown")   -- one cast per click, see the profession buttons
        craftButton:HookScript("PostClick", onCraftButtonPostClick)
        craftButton:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(Text["Craft"], 1, 1, 1)
            GameTooltip:AddLine(Text["For the selected order. First click opens the profession and selects the ordered recipe, the next click crafts the ordered quantity. Only for recipes you know."], 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
        craftButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
        craftButton:SetLabel(Text["Craft"]); craftButton:Disable()
        addon.SecureDock.Register(craftButton, ordersTab, function(button)
            button:SetPoint("LEFT", mainFrame.orderFilterButton, "RIGHT", 10, 0)
        end)
        mainFrame.craftButton = craftButton
    else
        addon.Log.Error("window.craft", "the secure Craft button could not be created; crafting from orders is unavailable",
            { error = tostring(craftButton) })
    end
end

-- The Misc Items tab: a mode dropdown (Recipe items, Keys, Attunements, Reputation) over one table whose columns, sort and column
-- choice belong to the shown mode (MiscTables). The search box serves every mode; the buttons under the list depend on it.
---@param availableTab table
local function buildAvailableTab(availableTab)
    local MiscTables = addon.MiscTables
    -- names of items the tab was missing: one redraw per second at most, however many items load
    local secondsSinceRedraw = 0
    availableTab:SetScript("OnUpdate", function(_, elapsedSeconds)
        secondsSinceRedraw = secondsSinceRedraw + elapsedSeconds
        if miscItemArrived and secondsSinceRedraw >= 1 then
            secondsSinceRedraw = 0
            refreshOffers()
        end
    end)
    local function chooseMode(mode)
        MiscTables.SetMode(interfaceSettings(), mode)
        refreshOffers()
    end
    local modeDropdown = createMenuDropdown(availableTab, "WowStyle1DropdownTemplate", 150)
    if modeDropdown then
        modeDropdown:SetupMenu(function(_, rootMenu)
            local function isSelectedMode(mode) return MiscTables.GetMode(interfaceSettings()) == mode end
            for _, mode in ipairs(MiscTables.MODES) do rootMenu:CreateRadio(MiscTables.ModeLabel(mode), isSelectedMode, chooseMode, mode) end
        end)
    else   -- no menus: cycle through the modes
        modeDropdown = createButton(availableTab, MiscTables.ModeLabel(MiscTables.DEFAULT_MODE), 150, 22, function()
            local currentMode, nextMode = MiscTables.GetMode(interfaceSettings()), MiscTables.MODES[1]
            for position, mode in ipairs(MiscTables.MODES) do
                if mode == currentMode then nextMode = MiscTables.MODES[position % #MiscTables.MODES + 1] end
            end
            chooseMode(nextMode)
        end)
    end
    mainFrame.miscModeButton = modeDropdown
    modeDropdown:SetPoint("TOPLEFT", 0, -10)

    local offerSearchBox = CreateFrame("EditBox", nil, availableTab, "InputBoxTemplate")
    offerSearchBox:SetSize(200, 20); offerSearchBox:SetPoint("LEFT", modeDropdown, "RIGHT", 14, 0); offerSearchBox:SetAutoFocus(false)
    offerSearchBox:SetScript("OnTextChanged", function(self) windowState.offerText = self:GetText(); refreshOffers() end)
    offerSearchBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    mainFrame.offerSearchHint = createFontString(availableTab, "GameFontDisableSmall")
    mainFrame.offerSearchHint:SetPoint("BOTTOMLEFT", offerSearchBox, "TOPLEFT", 0, 0)
    mainFrame.offerSearchHint:SetText(Text["search item, owner or profession"])
    mainFrame.myProfessionsOnlyButton = createButton(availableTab, Text["Only my professions"], 150, 22, function()
        windowState.offerMyProfessionsOnly = not windowState.offerMyProfessionsOnly
        mainFrame.myProfessionsOnlyButton:SetLabel(windowState.offerMyProfessionsOnly and (Text["Only my professions"] .. " *")
            or Text["Only my professions"])
        refreshOffers()
    end)
    mainFrame.myProfessionsOnlyButton:SetPoint("LEFT", offerSearchBox, "RIGHT", 8, 0)

    -- Reputation mode: the faction filter (All factions, or the factions somebody in the guild has a standing with)
    local function chooseFaction(factionID)
        windowState.reputationFaction = factionID ~= 0 and factionID or nil
        windowState.selectedReputation = nil
        refreshOffers()
    end
    local factionDropdown = createMenuDropdown(availableTab, "WowStyle1DropdownTemplate", 170)
    if factionDropdown then
        factionDropdown:SetupMenu(function(_, rootMenu)
            local function isSelected(factionID) return (windowState.reputationFaction or 0) == factionID end
            rootMenu:CreateRadio(Text["All factions"], isSelected, chooseFaction, 0)
            for _, factionChoice in ipairs(addon.Model.ReputationFactions(reputationLookups())) do
                rootMenu:CreateRadio(factionChoice.name, isSelected, chooseFaction, factionChoice.id)
            end
        end)
    else   -- no menus: cycle through All and the factions
        factionDropdown = createButton(availableTab, Text["All factions"], 170, 22, function()
            local factionChoices = addon.Model.ReputationFactions(reputationLookups())
            local nextFaction = factionChoices[1] and factionChoices[1].id or 0
            for position, factionChoice in ipairs(factionChoices) do
                if factionChoice.id == windowState.reputationFaction then
                    nextFaction = factionChoices[position + 1] and factionChoices[position + 1].id or 0
                end
            end
            chooseFaction(nextFaction)
        end)
    end
    factionDropdown:SetPoint("LEFT", offerSearchBox, "RIGHT", 8, 0)
    factionDropdown:Hide()
    mainFrame.reputationFactionButton = factionDropdown

    -- Checkbox filter menus (Professions mode: players and professions; Trainers mode: professions); nothing checked in
    -- one means no filter there
    ---@param checkedField "professionLevelPlayers"|"professionLevelProfessions"|"trainerProfessions"
    ---@param choicesOf fun(): ProfessionLevelChoice[]
    ---@param label string
    ---@param withCount boolean show how many rows a choice has
    ---@param width number narrow: the Columns menu sits at the right edge of the narrowest window
    local function createCheckboxFilter(checkedField, choicesOf, label, withCount, width)
        local function toggle(choiceKey)
            windowState[checkedField][choiceKey] = (not windowState[checkedField][choiceKey]) or nil
            refreshOffers()
        end
        local filterDropdown = createMenuDropdown(availableTab, "WowStyle1FilterDropdownTemplate", width)
        if filterDropdown then
            filterDropdown:SetupMenu(function(_, rootMenu)
                if rootMenu.SetScrollMode then rootMenu:SetScrollMode(420) end
                local choices = choicesOf()
                if #choices == 0 then rootMenu:CreateTitle(Text["Nothing to show."]); return end
                rootMenu:CreateButton(Text["Show all"], function()
                    windowState[checkedField] = {}
                    refreshOffers()
                end)
                local function isChecked(choiceKey) return windowState[checkedField][choiceKey] == true end
                for _, choice in ipairs(choices) do
                    local choiceLabel = withCount and ("%s (%d)"):format(choice.name, choice.count) or choice.name
                    rootMenu:CreateCheckbox(choiceLabel, isChecked, toggle, choice.key)
                end
            end)
        else   -- no menus: one choice at a time, then everything again
            filterDropdown = createButton(availableTab, label, width, 22, function()
                local choices = choicesOf()
                local currentKey = next(windowState[checkedField])
                local nextPosition = 1
                for position, choice in ipairs(choices) do if choice.key == currentKey then nextPosition = position + 1 end end
                windowState[checkedField] = {}
                if choices[nextPosition] then windowState[checkedField][choices[nextPosition].key] = true end
                refreshOffers()
            end)
        end
        filterDropdown:Hide()
        return filterDropdown
    end
    mainFrame.professionLevelPlayerButton = createCheckboxFilter("professionLevelPlayers",
        function() return addon.Model.ProfessionLevelChoices(addon.Store).players end, Text["Players"], false, 90)
    mainFrame.professionLevelPlayerButton:SetPoint("LEFT", offerSearchBox, "RIGHT", 8, 0)
    mainFrame.professionLevelProfessionButton = createCheckboxFilter("professionLevelProfessions",
        function() return addon.Model.ProfessionLevelChoices(addon.Store).professions end, Text["Professions"], true, 110)
    mainFrame.professionLevelProfessionButton:SetPoint("LEFT", mainFrame.professionLevelPlayerButton, "RIGHT", 4, 0)
    mainFrame.trainerProfessionButton = createCheckboxFilter("trainerProfessions",
        function() return addon.Model.TrainerProfessionChoices(addon.Store) end, Text["Professions"], true, 120)
    mainFrame.trainerProfessionButton:SetPoint("LEFT", offerSearchBox, "RIGHT", 8, 0)

    -- columns of the shown mode: a checkbox menu (the name column is always shown)
    local columnsDropdown = createMenuDropdown(availableTab, "WowStyle1FilterDropdownTemplate", 100)
    if columnsDropdown then
        columnsDropdown:SetupMenu(function(_, rootMenu)
            local columnTable = MiscTables.Table(MiscTables.GetMode(interfaceSettings()))
            local function isShown(columnKey) return columnTable.ColumnShown(interfaceSettings(), columnKey) end
            local function toggle(columnKey)
                columnTable.SetColumn(interfaceSettings(), columnKey, not columnTable.ColumnShown(interfaceSettings(), columnKey))
                refreshOffers()
            end
            for _, columnKey in ipairs(columnTable.OPTIONAL_KEYS) do
                rootMenu:CreateCheckbox(columnTable.ColumnLabel(columnKey), isShown, toggle, columnKey)
            end
        end)
        setDropdownText(columnsDropdown, Text["Columns"])
        columnsDropdown:SetPoint("TOPRIGHT", availableTab, "TOPRIGHT", -80, -10)
    end
    mainFrame.miscColumnsButton = columnsDropdown
    mainFrame.offerCountText = createFontString(availableTab, "GameFontNormalSmall", "RIGHT")
    mainFrame.offerCountText:SetPoint("TOPRIGHT", availableTab, "TOPRIGHT", -4, -14)

    local miscHeader = Table.CreateHeader(availableTab, function(columnKey)
        MiscTables.Table(MiscTables.GetMode(interfaceSettings())).ClickHeader(interfaceSettings(), columnKey)
        refreshOffers()
    end)
    mainFrame.miscHeader = miscHeader
    ---@param row table
    ---@param offerRow OfferViewRow
    local function fillOfferRow(row, offerRow)
        row.label:SetText(offerRow.name)
        Table.SetCell(row, "profession", "|cff888888" .. (offerRow.profession or "") .. "|r")
        Table.SetCell(row, "owner", "|cffaaaaaa" .. (shortName(offerRow.ownerName) or "") .. "|r")
        Table.SetCell(row, "locations", "|cff999999" .. offerRow.locations .. "|r")
        Table.SetCell(row, "total", tostring(offerRow.total))
        Table.SetCell(row, "dibs", (offerRow.mine and "|cff33ff99* |r" or "") .. tostring(offerRow.dibCount))
        local function showItemTooltip(owner)
            GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink("item:" .. offerRow.itemID)
            if offerRow.canDib then
                GameTooltip:AddLine(Format(Text["Click the icon: whisper {name} with this item"], { name = offerRow.ownerName }), 0.6, 0.8, 1, true)
            end
            addon.ItemClicks.AddTooltipHint(GameTooltip, { itemID = offerRow.itemID })
            GameTooltip:Show()
        end
        row.clickTarget = { itemID = offerRow.itemID }
        row:SetScript("OnEnter", showItemTooltip)
        row.onIconEnter = showItemTooltip
        row.onIconClick = function()
            if offerRow.canDib then
                whisper(offerRow.owner, function()
                    return addon.Model.ChatText(addon.Api.ItemLink(offerRow.itemID), addon.Api.ItemName(offerRow.itemID))
                end)
            end
        end
    end
    ---@param row table
    ---@param keyRow KeyViewRow
    local function fillKeyRow(row, keyRow)
        local keyName = keyRow.holderCount == 0 and ("|cff808080" .. keyRow.name .. "|r") or keyRow.name
        row.label:SetText(keyRow.mine and (keyName .. " |cff33ff99*|r") or keyName)
        Table.SetCell(row, "instance", "|cffaaaaaa" .. keyRow.instance .. "|r")
        Table.SetCell(row, "holderCount", tostring(keyRow.holderCount))
        Table.SetCell(row, "holderNames", "|cff999999" .. keyRow.holderNames .. "|r")
        local contactName = addon.Model.KeyContact(keyRow, me())
        local function showKeyTooltip(owner)
            GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink("item:" .. keyRow.itemID)
            if contactName then
                GameTooltip:AddLine(Format(Text["Click the icon: whisper {name} about this key"], { name = shortName(contactName) }),
                    0.6, 0.8, 1, true)
            end
            addon.ItemClicks.AddTooltipHint(GameTooltip, { itemID = keyRow.itemID })
            GameTooltip:Show()
        end
        row.clickTarget = { itemID = keyRow.itemID }
        row:SetScript("OnEnter", showKeyTooltip)
        row.onIconEnter = showKeyTooltip
        row.onIconClick = function()
            whisper(contactName, function()
                return addon.Model.ChatText(addon.Api.ItemLink(keyRow.itemID), addon.Api.ItemName(keyRow.itemID))
            end)
        end
    end
    local MAXIMUM_TOOLTIP_PLACES = 8
    ---@param row table
    ---@param dropRow DropViewRow
    local function fillDropRow(row, dropRow)
        row.label:SetText(dropRow.mine and (dropRow.name .. " |cff33ff99*|r") or dropRow.name)
        Table.SetCell(row, "place", "|cffaaaaaa" .. dropRow.place .. "|r")
        Table.SetCell(row, "seen", tostring(dropRow.seen))
        Table.SetCell(row, "looterCount", tostring(dropRow.looterCount))
        Table.SetCell(row, "looterNames", "|cff999999" .. dropRow.looterNames .. "|r")
        Table.SetCell(row, "last", "|cff999999" .. timeAgo(dropRow.last) .. "|r")
        local function showDropTooltip(owner)
            GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink("item:" .. dropRow.itemID)
            GameTooltip:AddLine(TOOLTIP_SPACER)
            GameTooltip:AddLine(Text["Looted by the guild in:"], 1, 0.82, 0)
            for index, placeRow in ipairs(dropRow.places) do
                if index > MAXIMUM_TOOLTIP_PLACES then
                    GameTooltip:AddLine(Format(Text["+{n} more"], { n = #dropRow.places - MAXIMUM_TOOLTIP_PLACES }), 0.6, 0.6, 0.6)
                    break
                end
                GameTooltip:AddDoubleLine(addon.ItemSources.PlaceRowText(placeRow, addon.Drops.placeLookups), tostring(placeRow.count),
                    1, 1, 1, 0.7, 0.7, 0.7)
            end
            addon.ItemClicks.AddTooltipHint(GameTooltip, { itemID = dropRow.itemID })
            GameTooltip:Show()
        end
        row.clickTarget = { itemID = dropRow.itemID }
        row:SetScript("OnEnter", showDropTooltip)
        row.onIconEnter = showDropTooltip
        row.onIconClick = nil
    end
    ---@param row table
    ---@param attunementRow AttunementViewRow
    local function fillAttunementRow(row, attunementRow)
        local marker = attunementRow.mine == true and " |cff33ff99*|r" or ""
        row.label:SetText(attunementRow.name .. marker)
        Table.SetCell(row, "attunedCount", tostring(attunementRow.attunedCount))
        Table.SetCell(row, "attuned", "|cff33ff99" .. attunementRow.attuned .. "|r")
        Table.SetCell(row, "missingCount", tostring(attunementRow.missingCount))
        Table.SetCell(row, "missing", "|cffaaaaaa" .. attunementRow.missing .. "|r")
        local function showAttunementTooltip(owner)
            GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
            GameTooltip:SetText(attunementRow.name, 1, 0.82, 0)
            GameTooltip:AddLine(Format(Text["Attuned: {list}"], { list = attunementRow.attuned ~= "" and attunementRow.attuned or "-" }),
                0.2, 1, 0.6, true)
            GameTooltip:AddLine(Format(Text["Not attuned yet: {list}"], { list = attunementRow.missing ~= "" and attunementRow.missing or "-" }),
                0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end
        row:SetScript("OnEnter", showAttunementTooltip)
        row.onIconEnter = showAttunementTooltip
        row.onIconClick = nil
    end
    ---@param row table
    ---@param foundRow FoundRecipeRow
    local function fillFoundRow(row, foundRow)
        row.label:SetText(foundRow.name)
        Table.SetCell(row, "profession", "|cffaaaaaa" .. foundRow.profession .. "|r")
        Table.SetCell(row, "source", foundRow.source)
        Table.SetCell(row, "place", "|cffaaaaaa" .. foundRow.place .. "|r")
        Table.SetCell(row, "finder", foundRow.finderRaw == me() and ("|cff33ff99" .. foundRow.finder .. "|r") or foundRow.finder)
        Table.SetCell(row, "at", "|cff999999" .. foundRow.when .. "|r")
        local function showFoundTooltip(owner) showRecipeTooltip(owner, foundRow.recipeID) end
        row.clickTarget = { recipeID = foundRow.recipeID }
        row:SetScript("OnEnter", showFoundTooltip)
        row.onIconEnter = showFoundTooltip
        row.onIconClick = nil
    end
    ---@param row table
    ---@param reputationRow ReputationViewRow
    local function fillReputationRow(row, reputationRow)
        row.label:SetText(reputationRow.mine and (reputationRow.name .. " |cff33ff99*|r") or reputationRow.name)
        Table.SetCell(row, "player", reputationRow.mine and ("|cff33ff99" .. reputationRow.playerName .. "|r") or reputationRow.playerName)
        Table.SetCell(row, "standing", standingText(reputationRow.standing, reputationRow.standingLabel))
        Table.SetCell(row, "progress", "|cffaaaaaa" .. reputationRow.progressText .. "|r")
        Table.SetCell(row, "updated", "|cff999999" .. timeAgo(reputationRow.updated) .. "|r")
        local canWhisper = not reputationRow.mine
        -- what each standing of the faction unlocks; the row player's reached standings green, the next one white
        local function showReputationTooltip(owner)
            GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
            GameTooltip:SetText(reputationRow.name, 1, 0.82, 0)
            GameTooltip:AddLine(Format(Text["{player}: {standing} ({progress})"], { player = reputationRow.playerName,
                standing = standingText(reputationRow.standing, reputationRow.standingLabel), progress = reputationRow.progressText }),
                1, 1, 1, true)
            local hintLines = addon.Model.FactionHintLines(reputationRow.factionID, reputationRow.standing, addon.Locale.code,
                reputationLookups())
            if #hintLines > 0 then
                GameTooltip:AddLine(TOOLTIP_SPACER)
                GameTooltip:AddLine(Text["What each standing unlocks:"], 1, 0.82, 0)
            end
            for _, hintLine in ipairs(hintLines) do
                local red, green, blue = 0.55, 0.55, 0.55
                if hintLine.state == "reached" then red, green, blue = 0.2, 1, 0.6
                elseif hintLine.state == "next" then red, green, blue = 1, 1, 1 end
                local marker = hintLine.state == "next" and "> " or ""
                GameTooltip:AddLine(marker .. hintLine.label .. ": " .. hintLine.text, red, green, blue, true)
                for _, itemID in ipairs(hintLine.items) do
                    GameTooltip:AddLine(TOOLTIP_INDENT .. (addon.Api.ItemName(itemID) or Format(Text["Item #{id}"], { id = itemID })), red, green, blue, true)
                end
            end
            GameTooltip:AddLine(TOOLTIP_SPACER)
            GameTooltip:AddLine(Format(Text["Hints are static notes, last checked {date}."], { date = addon.FactionHints.CHECKED }),
                0.5, 0.5, 0.5, true)
            if canWhisper then
                GameTooltip:AddLine(Format(Text["Click the icon or the name: whisper {name}"], { name = reputationRow.playerName }), 0.6, 0.8, 1, true)
            end
            GameTooltip:Show()
        end
        row:SetScript("OnEnter", showReputationTooltip)
        row.onIconEnter = showReputationTooltip
        row.onIconClick = canWhisper and function() whisper(reputationRow.who) end or nil
        -- the player's name whispers too (my own name selects the row like any other cell)
        Table.SetCellClick(row, "player", canWhisper and function() whisper(reputationRow.who) end or nil)
    end
    ---@param row table
    ---@param levelRow ProfessionLevelViewRow
    local function fillProfessionLevelRow(row, levelRow)
        row.label:SetText(levelRow.mine and ("|cff33ff99" .. levelRow.playerName .. "|r *") or levelRow.playerName)
        Table.SetCell(row, "profession", levelRow.profession)
        local isCapped = levelRow.max > 0 and levelRow.rank >= levelRow.max
        Table.SetCell(row, "rank", isCapped and ("|cff33ff99" .. levelRow.rank .. "|r") or tostring(levelRow.rank))
        Table.SetCell(row, "max", "|cffaaaaaa" .. levelRow.max .. "|r")
        Table.SetCell(row, "recipes", tostring(levelRow.recipeCount))
        Table.SetCell(row, "level", "|cffaaaaaa" .. (levelRow.level and tostring(levelRow.level) or "-") .. "|r")
        local canWhisper = not levelRow.mine
        local function showLevelTooltip(owner)
            GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
            GameTooltip:SetText(levelRow.playerName, 1, 0.82, 0)
            GameTooltip:AddLine(("%s %d/%d"):format(levelRow.profession, levelRow.rank, levelRow.max), 1, 1, 1)
            GameTooltip:AddLine(Plural(levelRow.recipeCount, Text["{n} recipe"], Text["{n} recipes"]), 0.8, 0.8, 0.8)
            if canWhisper then
                GameTooltip:AddLine(Format(Text["Click the icon: whisper {name}"], { name = levelRow.playerName }), 0.6, 0.8, 1, true)
            end
            GameTooltip:Show()
        end
        row:SetScript("OnEnter", showLevelTooltip)
        row.onIconEnter = showLevelTooltip
        row.onIconClick = canWhisper and function() whisper(levelRow.who) end or nil
    end
    local MAXIMUM_TOOLTIP_RECIPES = 20
    ---@param row table
    ---@param trainerRow TrainerViewRow
    local function fillTrainerRow(row, trainerRow)
        row.label:SetText(trainerRow.name)
        Table.SetCell(row, "profession", "|cffaaaaaa" .. trainerRow.profession .. "|r")
        Table.SetCell(row, "place", "|cff999999" .. trainerRow.place .. "|r")
        Table.SetCell(row, "recipes", tostring(trainerRow.recipeCount))
        Table.SetCell(row, "skill", trainerRow.skillText)
        Table.SetCell(row, "finder", trainerRow.mine and ("|cff33ff99" .. trainerRow.finder .. "|r") or trainerRow.finder)
        Table.SetCell(row, "at", "|cff999999" .. (trainerRow.at and timeAgo(trainerRow.at) or "") .. "|r")
        local function showTrainerTooltip(owner)
            GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
            GameTooltip:SetText(trainerRow.name, 1, 0.82, 0)
            GameTooltip:AddLine(trainerRow.profession, 1, 1, 1)
            if trainerRow.place ~= "" then GameTooltip:AddLine(trainerRow.place, 0.8, 0.8, 0.8) end
            GameTooltip:AddLine(TOOLTIP_SPACER)
            local recipeLines = addon.Model.TrainerRecipes(addon.Store, trainerRow)
            for index, recipeLine in ipairs(recipeLines) do
                if index > MAXIMUM_TOOLTIP_RECIPES then
                    GameTooltip:AddLine(Format(Text["+{n} more"], { n = #recipeLines - MAXIMUM_TOOLTIP_RECIPES }), 0.6, 0.6, 0.6)
                    break
                end
                GameTooltip:AddDoubleLine(recipeLine.name, recipeLine.l and tostring(recipeLine.l) or "-", 1, 1, 1, 0.7, 0.7, 0.7)
            end
            GameTooltip:Show()
        end
        row:SetScript("OnEnter", showTrainerTooltip)
        row.onIconEnter = showTrainerTooltip
        row.onIconClick = nil
    end
    miscList = createScrollList(availableTab, Table.CreateTableRow, function(row, miscRow)
        local mode = miscRow.miscMode or currentMiscMode
        Table.LayoutRow(row, miscCells)
        row.icon:SetTexture(miscRow.icon or QUESTION_MARK_ICON)
        row.selectionHighlight:SetShown(miscRow.key == selectedMiscKey(mode))
        row.clickTarget = nil   -- set below by the modes that show a recipe or an item
        row:SetScript("OnClick", function(self, mouseButton)
            if Table.ModifiedRowClick(self, mouseButton) or Table.ItemMenuClick(self, mouseButton) then return end
            selectMiscRow(mode, miscRow.key); refreshOffers()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        if mode == "keys" then fillKeyRow(row, miscRow)
        elseif mode == "drops" then fillDropRow(row, miscRow)
        elseif mode == "attunements" then fillAttunementRow(row, miscRow)
        elseif mode == "reputation" then fillReputationRow(row, miscRow)
        elseif mode == "found" then fillFoundRow(row, miscRow)
        elseif mode == "professions" then fillProfessionLevelRow(row, miscRow)
        elseif mode == "trainers" then fillTrainerRow(row, miscRow)
        else fillOfferRow(row, miscRow) end
    end)
    miscList:SetPoint("TOPLEFT", 0, -58); miscList:SetPoint("BOTTOMRIGHT", 0, 112)
    miscHeader:SetPoint("TOPLEFT", availableTab, "TOPLEFT", 0, -38)
    miscHeader:SetPoint("RIGHT", miscList, "RIGHT", -Table.SLIDER_SPACE, 0)
    miscList.onLayout = function(list)
        local settings = interfaceSettings()
        local columnTable = MiscTables.Table(MiscTables.GetMode(settings))
        miscCells = columnTable.Layout(columnTable.VisibleColumns(settings), list:ContentWidth())
        miscHeader:SetColumns(miscCells, columnTable.GetSort(settings), columnTable.ColumnLabel)
        return columnTable.TableWidth(miscCells)
    end
    miscList.onHorizontalScroll = function(offset) miscHeader:SetHorizontalOffset(offset) end
    mainFrame.offersEmptyText = createFontString(availableTab, "GameFontDisable", "CENTER")
    mainFrame.offersEmptyText:SetPoint("CENTER", miscList, "CENTER", 0, 0); mainFrame.offersEmptyText:SetWidth(520)
    mainFrame.offerDetailText = createFontString(availableTab, "GameFontHighlightSmall")
    mainFrame.offerDetailText:SetPoint("TOPLEFT", miscList, "BOTTOMLEFT", 4, -8); mainFrame.offerDetailText:SetPoint("RIGHT", availableTab, "RIGHT", -8, 0)
    mainFrame.offerDetailText:SetHeight(44)
    mainFrame.offerDetailText:SetJustifyV("TOP"); mainFrame.offerDetailText:SetWordWrap(true)
    mainFrame.dibsButton = createButton(availableTab, Text["Dibs"], 140, 24, function()
        local selectedRow = selectedOfferRow()
        if not selectedRow or not UI.RequireSharing() then return end
        local dibState, refusal = addon.Offers.ToggleDib(me(), selectedRow.owner, selectedRow.itemID, addon.Utility.Now())
        addon.Log.Information("window.dibs", "the Dibs button was used",
            { owner = selectedRow.owner, itemID = selectedRow.itemID, result = dibState, refusal = refusal })
        if dibState == "on" then addon.Print(Format(Text["Dibs set on {name}"], { name = selectedRow.name }))
        elseif dibState == "off" then addon.Print(Format(Text["Dibs removed from {name}"], { name = selectedRow.name }))
        elseif refusal == "limit" then addon.Print(Text["Too many active dibs."])
        else addon.Print(Text["That item is no longer on offer."]) end
        if dibState then addon.Events.Fire("OFFERS_CHANGED") end
        UI.Refresh()
    end)
    mainFrame.hideOfferButton = createButton(availableTab, Text["Remove from my list"], 150, 24, function()
        local selectedRow = selectedOfferRow()
        if selectedRow and addon.Offers.Hide(selectedRow.owner, selectedRow.itemID) then windowState.selectedOffer = nil end
        UI.Refresh()
    end)
    mainFrame.whisperOwnerButton = createButton(availableTab, Text["Whisper owner"], 120, 24, function()
        local selectedRow = selectedOfferRow()
        if selectedRow then whisper(selectedRow.owner) end
    end)
    mainFrame.dibsButton:SetPoint("BOTTOMLEFT", 0, 0)
    mainFrame.hideOfferButton:SetPoint("LEFT", mainFrame.dibsButton, "RIGHT", 6, 0)
    mainFrame.whisperOwnerButton:SetPoint("LEFT", mainFrame.hideOfferButton, "RIGHT", 6, 0)
    -- Keys mode: whisper somebody who holds the selected key
    mainFrame.whisperHolderButton = createButton(availableTab, Text["Whisper a holder"], 140, 24, function()
        local selectedRow = currentMiscMode == "keys" and selectedMiscRow()
        if not selectedRow then return end
        whisper(addon.Model.KeyContact(selectedRow, me()), function()
            return addon.Model.ChatText(addon.Api.ItemLink(selectedRow.itemID), addon.Api.ItemName(selectedRow.itemID))
        end)
    end)
    mainFrame.whisperHolderButton:SetPoint("BOTTOMLEFT", 0, 0)

    -- Cooldowns mode: the tile grid, a switch between one tile per craft and one per crafter, a short legend
    mainFrame.cooldownExpandButton = createButton(availableTab, Text["One tile per crafter"], 170, 22, function()
        local settings = interfaceSettings()
        if settings then settings.cooldownExpanded = not settings.cooldownExpanded end
        refreshOffers()
    end)
    mainFrame.cooldownExpandButton:SetPoint("LEFT", offerSearchBox, "RIGHT", 8, 0)
    mainFrame.cooldownExpandButton:Hide()
    local gridCreated, grid = pcall(addon.CooldownGrid.Create, availableTab, {
        whisper = whisper,
        timeAgo = timeAgo,
        onExpire = function() if mainFrame:IsShown() then refreshOffers() end end,
    })
    if gridCreated then
        mainFrame.cooldownGrid = grid
        grid.frame:SetPoint("TOPLEFT", 0, -40); grid.frame:SetPoint("BOTTOMRIGHT", -26, 36)   -- the scroll bar sits to the right of the frame
        grid.frame:Hide()
    else
        addon.Log.Error("window.cooldownGrid", "the cooldown grid could not be created", { error = tostring(grid) })
    end
    mainFrame.cooldownLegendText = createFontString(availableTab, "GameFontDisableSmall")
    mainFrame.cooldownLegendText:SetPoint("BOTTOMLEFT", 4, 8); mainFrame.cooldownLegendText:SetPoint("RIGHT", availableTab, "RIGHT", -8, 0)
    mainFrame.cooldownLegendText:SetText(Text["Glowing: someone online can craft it now. Badge: crafters ready / all. ?: someone has not shared a cooldown yet. Click to whisper, right-click to choose who."])
    mainFrame.cooldownLegendText:SetWordWrap(true)
    mainFrame.cooldownLegendText:Hide()
end

------------------------------------------------------------------ Feedback tab: messages for the developer
-- Everyone: a type dropdown, a text box (filled with the type's template), "Attach diagnostic info" and Send. Fire and
-- forget: the sender sees no status. The developer's client (Feedback.IsReader) also lists every received message with
-- Whisper, the diagnostic snapshot and three status buttons; the status stays on that client.

local FEEDBACK_TYPE_ICON = { feedback = "Interface\\Icons\\INV_Letter_01", feature = "Interface\\Icons\\INV_Misc_Gear_01",
    bug = "Interface\\Icons\\Spell_Nature_InsectSwarm" }
local FEEDBACK_STATUS_ICON = { declined = "Interface\\RaidFrame\\ReadyCheck-NotReady",
    answered = "Interface\\GossipFrame\\GossipGossipIcon", fixed = "Interface\\RaidFrame\\ReadyCheck-Ready" }
-- the sender's own view: sent / delivered (the developer's client asked for them) / waiting
local FEEDBACK_DELIVERY_ICON = { sent = "Interface\\Icons\\INV_Letter_01", delivered = "Interface\\RaidFrame\\ReadyCheck-Ready",
    waiting = "Interface\\RaidFrame\\ReadyCheck-Waiting" }

---@param feedbackType string
---@return string
local function feedbackTypeLabel(feedbackType)
    local labels = { feedback = Text["Feedback"], feature = Text["Feature request"], bug = Text["Bug"] }
    return labels[feedbackType] or tostring(feedbackType)
end

---@param feedbackType string
---@return string the text put into the box when that type is chosen
local function feedbackTemplate(feedbackType)
    local templates = {
        feedback = Text["What do you like, what bothers you?"],
        feature = Text["I would like to ... so that ..."],
        bug = table.concat({ Text["What I did:"], Text["What happened:"], Text["What I expected:"] }, "\n"),
    }
    return templates[feedbackType] or ""
end

---@param status string
---@return string
local function feedbackStatusLabel(status)
    local labels = { declined = Text["Declined"], answered = Text["Answered"], fixed = Text["Fixed"] }
    return labels[status] or tostring(status)
end

---@class FeedbackFormState
local feedbackState = { type = "feedback", attach = false, selectedKey = nil, sentNotice = nil }
---@type FeedbackRow[]
local currentFeedbackRows = {}
local feedbackList

-- whether the box holds nothing of the player's own: empty or one of the templates unchanged
---@param text string
---@return boolean
local function isUntouchedFeedbackText(text)
    local Feedback = addon.Feedback
    local cleanText = Feedback.CleanText(text)
    if not cleanText then return true end
    for _, feedbackType in ipairs(Feedback.TYPES) do
        if cleanText == Feedback.CleanText(feedbackTemplate(feedbackType)) then return true end
    end
    return false
end

-- the diagnostic snapshot of a bug report: versions, sync state, the newest log lines
---@return string
local function bugSnapshot()
    local Communication, database, Count = addon.Communication, addon.db or {}, addon.Utility.Count
    local identityOk, identity = pcall(function() return addon.Api.IdentityInformation() end)
    local syncLine = ("active=%s queue=%d sendFailures=%d roster=%d chars=%d orders=%d offers=%d access=%d"):format(
        tostring(Communication.active), #(Communication.queue or {}), Communication.sendFailures or 0,
        Count(Communication.roster), Count(database.chars), Count(database.orders), Count(database.offers), Count(database.access))
    return addon.Feedback.Snapshot({
        version = addon.VERSION, protocol = addon.PROTOCOL_MAJOR .. "." .. addon.PROTOCOL_MINOR, schema = addon.Store.SCHEMA,
        locale = addon.Locale.clientCode, client = identityOk and type(identity) == "table" and identity.build or nil,
        sync = syncLine, logLines = database.debug,
    })
end

---@return FeedbackRow|nil
local function selectedFeedbackRow()
    for _, feedbackRow in ipairs(currentFeedbackRows) do
        if feedbackRow.key == feedbackState.selectedKey then return feedbackRow end
    end
    return nil
end

refreshFeedback = function()
    if not mainFrame or windowState.tab ~= "feedback" then return end
    local Feedback = addon.Feedback
    setDropdownText(mainFrame.feedbackTypeButton, feedbackTypeLabel(feedbackState.type))
    local summary = Feedback.MySummary(me())
    setDropdownText(mainFrame.myFeedbackButton, Format(Text["My messages ({n})"], { n = summary.sent }))
    mainFrame.feedbackCounters.sent.count:SetText(tostring(summary.sent))
    mainFrame.feedbackCounters.delivered.count:SetText(tostring(summary.delivered))
    mainFrame.feedbackCounters.waiting.count:SetText(tostring(summary.waiting))
    mainFrame.feedbackNoticeText:SetText(feedbackState.sentNotice or "")
    local isReader = Feedback.IsReader(me())
    mainFrame.feedbackReaderFrame:SetShown(isReader)
    if not isReader then return end
    currentFeedbackRows = Feedback.List()
    feedbackList:SetData(currentFeedbackRows)
    mainFrame.feedbackEmptyText:SetShown(#currentFeedbackRows == 0)
    local selectedRow = selectedFeedbackRow()
    if selectedRow then
        local header = Format(Text["{type} from {name}, {age}"], { type = feedbackTypeLabel(selectedRow.k),
            name = addon.Utility.Escape(shortName(selectedRow.owner) or "?"), age = timeAgo(selectedRow.t) })
        mainFrame.feedbackDetailText:SetText("|cffffd100" .. header .. "|r\n" .. addon.Utility.Escape(selectedRow.text))
    else
        mainFrame.feedbackDetailText:SetText(Text["Select a message."])
    end
    mainFrame.feedbackWhisperButton:SetEnabled(selectedRow ~= nil and selectedRow.owner ~= me())
    mainFrame.feedbackSnapshotButton:SetEnabled(selectedRow ~= nil and selectedRow.log ~= nil)
    for status, statusButton in pairs(mainFrame.feedbackStatusButtons) do
        statusButton:SetEnabled(selectedRow ~= nil)
        statusButton:SetAlpha((selectedRow and selectedRow.status == status) and 1 or 0.4)
    end
end

---@param feedbackType string
local function chooseFeedbackType(feedbackType)
    local feedbackBox = mainFrame.feedbackBox
    if isUntouchedFeedbackText(feedbackBox:GetText() or "") then feedbackBox:SetText(feedbackTemplate(feedbackType)) end
    feedbackState.type = feedbackType
    -- the report snapshot (version, sync state, log lines) is diagnostics: ticked only while those are shared
    feedbackState.attach = feedbackType == "bug" and addon.Privacy.Shares(addon.db and addon.db.ui, "diagnostics")
    mainFrame.feedbackAttachCheck:SetChecked(feedbackState.attach)
    feedbackState.sentNotice = nil
    refreshFeedback()
end

local function sendFeedback()
    local text = mainFrame.feedbackBox:GetText() or ""
    if isUntouchedFeedbackText(text) then
        feedbackState.sentNotice = "|cffff9933" .. Text["Write something first."] .. "|r"
        refreshFeedback()
        return
    end
    local snapshot = feedbackState.attach and bugSnapshot() or nil
    local added, refusal = addon.Feedback.Add(me(), feedbackState.type, text, addon.Utility.Now(), snapshot)
    addon.Log.Information("window.feedback", "a feedback message was sent", { type = feedbackState.type, added = added,
        refusal = refusal, bytes = #text, snapshotBytes = snapshot and #snapshot or 0 })
    if added then
        feedbackState.sentNotice = "|cff33ff99" .. Text["Sent. Thank you!"] .. "|r"
        mainFrame.feedbackBox:SetText(feedbackTemplate(feedbackState.type))
        mainFrame.feedbackBox:ClearFocus()
        addon.Events.Fire("FEEDBACK_CHANGED")
    elseif refusal == "duplicate" then
        feedbackState.sentNotice = "|cffff9933" .. Text["You already sent this message."] .. "|r"
    else
        feedbackState.sentNotice = "|cffff9933" .. Text["Write something first."] .. "|r"
    end
    refreshFeedback()
end
UI.SendFeedback = sendFeedback

-- The Mail tab: the mail queue of this character (Core/Data/MailQueue.lua), filled at the mailbox by MailSender.
---@param mailTab table
local function buildMailTab(mailTab)
    mainFrame.mailStatusText = createFontString(mailTab, "GameFontHighlight")
    mainFrame.mailStatusText:SetPoint("TOPLEFT", 0, -4); mainFrame.mailStatusText:SetPoint("RIGHT", 0, 0)
    mainFrame.mailStatusText:SetJustifyH("LEFT")
    local function createMailRow(list)
        local row = createSelectableRow(list)
        addRowActionButtons(row, #mailRowActions())
        return row
    end
    mailList = createScrollList(mailTab, createMailRow, function(row, mailRow)
        local MailSender = addon.MailSender
        local job = MailSender.Queue() and MailSender.Queue():Get(mailRow.id)
        row.icon:SetTexture((job and (addon.Store.GetRecipe(job.recipeID) or {}).icon) or QUESTION_MARK_ICON)
        local modeText = mailRow.mode == "mats" and Text["Mats"] or Text["Item"]
        local missingText = mailRow.missingText ~= ""
            and ("  |cffff7777" .. Format(Text["missing: {items}"], { items = mailRow.missingText }) .. "|r") or ""
        row.label:SetText(("|cffffd100%s|r %s: %dx %s  |cffaaaaaa%s|r%s"):format(modeText,
            Format(Text["to {name}"], { name = shortName(mailRow.recipient) }), mailRow.qty, mailRow.label, mailRow.itemsText, missingText))
        local closedLabel = mailRow.closed == "sent" and Text["Sent"] or mailRow.closed == "confirmed" and Text["The crafter has all mats"]
            or mailRow.closed and Text["Finished"] or nil
        if closedLabel then row.label:SetAlpha(0.5) else row.label:SetAlpha(1) end
        row.rightText:SetText(closedLabel and ("|cff33ff99" .. closedLabel .. "|r")
            or mailRow.isCurrent and ("|cff33ff99" .. Text["in the mail"] .. "|r") or "")
        row.selectionHighlight:SetShown(mailRow.id == windowState.selectedMailJob)
        row:SetScript("OnClick", function() windowState.selectedMailJob = mailRow.id; refreshMail() end)
        row.onIconEnter = job and function(iconButton) showRecipeTooltip(iconButton, job.recipeID) end or nil
        row.onIconClick = nil
        -- the action column: move up, fill (only at an open mailbox), done, delete
        local open = not mailRow.closed
        layoutRowActions(row, mailRowActions(), { up = open and (mailRow.position or 1) > 1,
            fill = open and MailSender.MailboxOpen() and MailSender.state ~= "filling", done = open, delete = true },
            function(key)
                local mailQueue = MailSender.Queue()
                if not mailQueue then return end
                if key == "up" then mailQueue:MoveUp(mailRow.id) addon.Events.Fire("DATA_CHANGED", "mail")
                elseif key == "fill" then if UI.RequireSharing() then MailSender.FillJob(mailRow.id) end
                elseif key == "done" then if UI.RequireSharing() then MailSender.Done(mailRow.id) end
                elseif key == "delete" then
                    MailSender.Remove(mailRow.id)
                    if windowState.selectedMailJob == mailRow.id then windowState.selectedMailJob = nil end
                end
            end, 76)
    end)
    mailList:SetPoint("TOPLEFT", 0, -24); mailList:SetPoint("BOTTOMRIGHT", 0, 20)
    mainFrame.mailEmptyText = createFontString(mailTab, "GameFontDisable")
    mainFrame.mailEmptyText:SetPoint("CENTER", 0, 0); mainFrame.mailEmptyText:SetText(Text["No mails planned."])
    local helpText = createFontString(mailTab, "GameFontDisableSmall", "LEFT")
    helpText:SetPoint("BOTTOMLEFT", 0, 4); helpText:SetPoint("RIGHT", 0, 0)
    if helpText.SetWordWrap then helpText:SetWordWrap(false) end
    helpText:SetText(Text["At a mailbox the planned mails are listed next to the inbox: Create mail opens a mail to choose the items, create it and send it."])
end

-- Quests tab: a search box and one row per quest line (title, my quests done, items asked for); a click opens the line
-- in its own window (UI/QuestLineWindow.lua).
local questLineList
local questSearchText = ""
refreshQuests = function()
    if not questLineList or windowState.tab ~= "quests" then return end
    local Api = addon.Api
    local viewer = { class = Api.PlayerClass(), side = addon.QuestLines.SideOf(Api.PlayerFaction()), me = me() }
    local rows = addon.QuestLineView.LineRows(viewer, questSearchText, { questState = Api.QuestState })
    questLineList:SetData(rows)
    mainFrame.questsEmptyText:SetShown(#rows == 0)
end

---@param questsTab table
local function buildQuestsTab(questsTab)
    local searchTemplateOk, searchBox = pcall(CreateFrame, "EditBox", nil, questsTab, "SearchBoxTemplate")
    if not searchTemplateOk or type(searchBox) ~= "table" then searchBox = CreateFrame("EditBox", nil, questsTab, "InputBoxTemplate") end
    searchBox:SetSize(RecipeTable.FilterBarControl("search").width, 20); searchBox:SetPoint("TOPLEFT", 4, -1)
    searchBox:SetAutoFocus(false)
    if type(searchBox.Instructions) == "table" and searchBox.Instructions.SetText then searchBox.Instructions:SetText(Text["Search quest lines"]) end
    searchBox:SetScript("OnTextChanged", function(self)
        questSearchText = self:GetText() or ""
        refreshQuests()
    end)
    searchBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    local privacyHint = createFontString(questsTab, "GameFontDisableSmall", "RIGHT")
    privacyHint:SetPoint("LEFT", searchBox, "RIGHT", 12, 0); privacyHint:SetPoint("RIGHT", 0, 0)
    if privacyHint.SetWordWrap then privacyHint:SetWordWrap(false) end
    mainFrame.questsPrivacyHint = privacyHint
    questLineList = createScrollList(questsTab, createSelectableRow, function(row, lineRow)
        row.icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
        row.label:SetText(lineRow.title)
        local doneColor = (lineRow.quests > 0 and lineRow.done == lineRow.quests) and "|cff33ff99" or "|cffffffff"
        row.rightText:SetText(Format(Text["{done}/{total} quests, {items} items"],
            { done = doneColor .. lineRow.done .. "|r", total = lineRow.quests, items = lineRow.items }))
        row.selectionHighlight:SetShown(addon.QuestLineWindow.ShownKey() == lineRow.key)
        local function open()
            addon.QuestLineWindow.Toggle(lineRow.key, mainFrame, function() refreshQuests() end)
            refreshQuests()
        end
        row:SetScript("OnClick", open)
        row.onIconClick = open
        row.onIconEnter = nil
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(lineRow.title)
            GameTooltip:AddLine(Text["Click: open the quest line"], 0.5, 0.5, 0.5)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end)
    questLineList:SetPoint("TOPLEFT", 0, -28); questLineList:SetPoint("BOTTOMRIGHT", 0, 0)
    mainFrame.questsEmptyText = createFontString(questsTab, "GameFontDisable")
    mainFrame.questsEmptyText:SetPoint("CENTER", 0, 0); mainFrame.questsEmptyText:SetText(Text["No quest line matches the search."])
    questsTab:SetScript("OnShow", function()
        if not addon.Privacy.Tracking(addon.db and addon.db.ui) then
            privacyHint:SetText(Text["Loot and quest tracking is off (Options): nothing new is collected."])
            return
        end
        local sharing = addon.Privacy.Shares(addon.db and addon.db.ui, "qitems")
        privacyHint:SetText(sharing and "" or Text["Your item counts are not shared (Options, Privacy)."])
    end)
end

---@param feedbackTab table
local function buildFeedbackTab(feedbackTab)
    local Feedback = addon.Feedback
    local typeDropdown = createMenuDropdown(feedbackTab, "WowStyle1DropdownTemplate", 150)
    if typeDropdown then
        typeDropdown:SetupMenu(function(_, rootMenu)
            local function isSelectedType(feedbackType) return feedbackState.type == feedbackType end
            for _, feedbackType in ipairs(Feedback.TYPES) do
                rootMenu:CreateRadio(feedbackTypeLabel(feedbackType), isSelectedType, chooseFeedbackType, feedbackType)
            end
        end)
    else   -- no menus: cycle through the types
        typeDropdown = createButton(feedbackTab, feedbackTypeLabel(feedbackState.type), 150, 22, function()
            for position, feedbackType in ipairs(Feedback.TYPES) do
                if feedbackType == feedbackState.type then
                    chooseFeedbackType(Feedback.TYPES[position % #Feedback.TYPES + 1])
                    return
                end
            end
        end)
    end
    typeDropdown:SetPoint("TOPLEFT", 0, -4)
    mainFrame.feedbackTypeButton = typeDropdown

    local attachCheck = CreateFrame("CheckButton", nil, feedbackTab, "UICheckButtonTemplate")
    attachCheck:SetSize(22, 22); attachCheck:SetPoint("LEFT", typeDropdown, "RIGHT", 14, 0)
    attachCheck:SetScript("OnClick", function(self) feedbackState.attach = self:GetChecked() and true or false end)
    attachCheck:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(Text["Attach diagnostic info"], 1, 1, 1)
        GameTooltip:AddLine(Text["Adds the addon version, the sync state and the newest log lines (they can name guild members), so the developer can find the cause."],
            0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    attachCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local attachLabel = createFontString(feedbackTab, "GameFontHighlightSmall")
    attachLabel:SetPoint("LEFT", attachCheck, "RIGHT", 2, 0); attachLabel:SetText(Text["Attach diagnostic info"])
    mainFrame.feedbackAttachCheck = attachCheck

    local sendButton = createButton(feedbackTab, Text["Send"], 90, 22, sendFeedback)
    sendButton:SetPoint("TOPRIGHT", 0, -4)
    local hintText = createFontString(feedbackTab, "GameFontDisableSmall", "RIGHT")
    hintText:SetPoint("RIGHT", sendButton, "LEFT", -10, 0); hintText:SetPoint("LEFT", attachLabel, "RIGHT", 12, 0)
    hintText:SetText(Text["Goes to the addon developer only."])

    -- the text box: multi-line, limited to what a message keeps
    local boxFrame = CreateFrame("Button", nil, feedbackTab)
    boxFrame:SetPoint("TOPLEFT", 0, -32); boxFrame:SetPoint("RIGHT", feedbackTab, "RIGHT", 0, 0); boxFrame:SetHeight(64)
    local boxBackground = boxFrame:CreateTexture(nil, "BACKGROUND"); boxBackground:SetAllPoints(); boxBackground:SetColorTexture(0, 0, 0, 0.45)
    local feedbackBox = CreateFrame("EditBox", nil, boxFrame)
    feedbackBox:SetMultiLine(true); feedbackBox:SetAutoFocus(false)
    feedbackBox:SetMaxBytes(Feedback.MAXIMUM_TEXT_BYTES + 1)
    feedbackBox:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
    feedbackBox:SetPoint("TOPLEFT", 6, -4); feedbackBox:SetPoint("BOTTOMRIGHT", -6, 4)
    feedbackBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    feedbackBox:SetText(feedbackTemplate(feedbackState.type))
    boxFrame:SetScript("OnClick", function() feedbackBox:SetFocus() end)
    mainFrame.feedbackBox = feedbackBox

    -- under the box: "My messages" menu (my own messages with their delivery icon), counters, the last send result
    local function myMessagesTooltip(owner)
        GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
        GameTooltip:SetText(Text["Feedback"], 1, 1, 1)
        GameTooltip:AddLine(Text["Ideas, wishes and bug reports help to improve ProfessionShare. You get no answer inside the addon; the developer may whisper you."],
            0.8, 0.8, 0.8, true)
    end
    ---@param myRow MyFeedbackRow
    ---@return string
    local function myMessageLine(myRow)
        local icon = myRow.delivered and FEEDBACK_DELIVERY_ICON.delivered or FEEDBACK_DELIVERY_ICON.waiting
        return ("|T%s:14|t %s: %s"):format(icon, feedbackTypeLabel(myRow.k),
            addon.Utility.Escape(addon.Utility.TruncateUtf8(myRow.text, 60)))
    end
    local myFeedbackButton = createMenuDropdown(feedbackTab, "WowStyle1DropdownTemplate", 150)
    if myFeedbackButton then
        myFeedbackButton:SetupMenu(function(_, rootMenu)
            local summary = Feedback.MySummary(me())
            local function addLine(label)
                if rootMenu.CreateTitle then rootMenu:CreateTitle(label) else rootMenu:CreateButton(label, function() end) end
            end
            if #summary.rows == 0 then addLine(Text["No messages sent yet."]) end
            for _, myRow in ipairs(summary.rows) do addLine(myMessageLine(myRow)) end
        end)
        myFeedbackButton:HookScript("OnEnter", function(self) myMessagesTooltip(self); GameTooltip:Show() end)
        myFeedbackButton:HookScript("OnLeave", function() GameTooltip:Hide() end)
    else   -- no menus: the list is the button's tooltip
        myFeedbackButton = createButton(feedbackTab, Format(Text["My messages ({n})"], { n = 0 }), 150, 22, function() end)
        myFeedbackButton:SetScript("OnEnter", function(self)
            myMessagesTooltip(self)
            local summary = Feedback.MySummary(me())
            if #summary.rows == 0 then GameTooltip:AddLine(Text["No messages sent yet."], 1, 1, 1) end
            for _, myRow in ipairs(summary.rows) do GameTooltip:AddLine(myMessageLine(myRow), 1, 1, 1) end
            GameTooltip:Show()
        end)
        myFeedbackButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    myFeedbackButton:SetPoint("TOPLEFT", boxFrame, "BOTTOMLEFT", 0, -3)
    mainFrame.myFeedbackButton = myFeedbackButton

    -- one icon with a number; the tooltip explains it
    local function createCounter(icon, title, explanation)
        local counter = CreateFrame("Frame", nil, feedbackTab)
        counter:SetSize(44, 20)
        local counterIcon = counter:CreateTexture(nil, "ARTWORK"); counterIcon:SetSize(16, 16); counterIcon:SetPoint("LEFT", 0, 0)
        counterIcon:SetTexture(icon)
        counter.count = createFontString(counter, "GameFontHighlight"); counter.count:SetPoint("LEFT", counterIcon, "RIGHT", 4, 0)
        counter:EnableMouse(true)
        counter:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(title, 1, 1, 1)
            GameTooltip:AddLine(explanation, 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
        counter:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return counter
    end
    mainFrame.feedbackCounters = {
        sent = createCounter(FEEDBACK_DELIVERY_ICON.sent, Text["Sent"],
            Format(Text["Messages you sent that are still kept (the newest {max})."], { max = Feedback.MAXIMUM_ITEMS })),
        delivered = createCounter(FEEDBACK_DELIVERY_ICON.delivered, Text["Delivered"], Text["The developer's client has picked them up."]),
        waiting = createCounter(FEEDBACK_DELIVERY_ICON.waiting, Text["Waiting"],
            Text["Not picked up yet: they go out the next time you and the developer are online at the same time."]),
    }
    mainFrame.feedbackCounters.sent:SetPoint("LEFT", myFeedbackButton, "RIGHT", 14, 0)
    mainFrame.feedbackCounters.delivered:SetPoint("LEFT", mainFrame.feedbackCounters.sent, "RIGHT", 6, 0)
    mainFrame.feedbackCounters.waiting:SetPoint("LEFT", mainFrame.feedbackCounters.delivered, "RIGHT", 6, 0)
    mainFrame.feedbackNoticeText = createFontString(feedbackTab, "GameFontHighlightSmall", "RIGHT")
    mainFrame.feedbackNoticeText:SetPoint("LEFT", mainFrame.feedbackCounters.waiting, "RIGHT", 10, 0)
    mainFrame.feedbackNoticeText:SetPoint("RIGHT", feedbackTab, "RIGHT", 0, 0)

    -- the developer's list (shown only on a reader's client)
    local readerFrame = CreateFrame("Frame", nil, feedbackTab)
    readerFrame:SetPoint("TOPLEFT", boxFrame, "BOTTOMLEFT", 0, -26); readerFrame:SetPoint("BOTTOMRIGHT", feedbackTab, "BOTTOMRIGHT", 0, 0)
    mainFrame.feedbackReaderFrame = readerFrame
    feedbackList = createScrollList(readerFrame, createSelectableRow, function(row, feedbackRow)
        row.icon:SetTexture(FEEDBACK_TYPE_ICON[feedbackRow.k] or QUESTION_MARK_ICON)
        row.label:SetText(("|cffaaaaaa%s:|r %s"):format(addon.Utility.Escape(shortName(feedbackRow.owner) or "?"),
            addon.Utility.Escape(feedbackRow.text)))
        local statusIcon = feedbackRow.status and ("|T" .. FEEDBACK_STATUS_ICON[feedbackRow.status] .. ":14|t ") or ""
        local snapshotMark = feedbackRow.log and "|cff66ccff+|r " or ""
        row.rightText:SetText(snapshotMark .. statusIcon .. timeAgo(feedbackRow.t))
        row.label:SetPoint("RIGHT", -90, 0)
        row.selectionHighlight:SetShown(feedbackRow.key == feedbackState.selectedKey)
        row:SetScript("OnClick", function() feedbackState.selectedKey = feedbackRow.key; refreshFeedback() end)
        local function showFeedbackTooltip(owner)
            GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
            GameTooltip:SetText(feedbackTypeLabel(feedbackRow.k) .. " - " .. addon.Utility.Escape(shortName(feedbackRow.owner) or "?"), 1, 0.82, 0)
            GameTooltip:AddLine(addon.Utility.Escape(feedbackRow.text), 1, 1, 1, true)
            if feedbackRow.status then GameTooltip:AddLine(feedbackStatusLabel(feedbackRow.status), 0.6, 0.8, 1) end
            if feedbackRow.log then GameTooltip:AddLine(Text["With diagnostic info."], 0.4, 0.8, 1) end
            GameTooltip:Show()
        end
        row:SetScript("OnEnter", showFeedbackTooltip)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.onIconEnter = showFeedbackTooltip
        row.onIconClick = nil
    end)
    feedbackList:SetPoint("TOPLEFT", 0, 0); feedbackList:SetPoint("BOTTOMRIGHT", 0, 76)
    mainFrame.feedbackEmptyText = createFontString(readerFrame, "GameFontDisable", "CENTER")
    mainFrame.feedbackEmptyText:SetPoint("CENTER", feedbackList, "CENTER", 0, 0)
    mainFrame.feedbackEmptyText:SetText(Text["No messages received yet."])
    mainFrame.feedbackDetailText = createFontString(readerFrame, "GameFontHighlightSmall")
    mainFrame.feedbackDetailText:SetPoint("TOPLEFT", feedbackList, "BOTTOMLEFT", 4, -6)
    mainFrame.feedbackDetailText:SetPoint("RIGHT", readerFrame, "RIGHT", -4, 0)
    mainFrame.feedbackDetailText:SetHeight(40); mainFrame.feedbackDetailText:SetJustifyV("TOP"); mainFrame.feedbackDetailText:SetWordWrap(true)

    mainFrame.feedbackWhisperButton = createButton(readerFrame, Text["Whisper"], 90, 24, function()
        local selectedRow = selectedFeedbackRow()
        if selectedRow then whisper(selectedRow.owner) end
    end)
    mainFrame.feedbackWhisperButton:SetPoint("BOTTOMLEFT", 0, 0)
    mainFrame.feedbackSnapshotButton = createButton(readerFrame, Text["Diagnostic info"], 120, 24, function()
        local selectedRow = selectedFeedbackRow()
        if selectedRow and selectedRow.log then UI.ShowExport(selectedRow.text .. "\n\n" .. selectedRow.log) end
    end)
    mainFrame.feedbackSnapshotButton:SetPoint("LEFT", mainFrame.feedbackWhisperButton, "RIGHT", 6, 0)
    mainFrame.feedbackStatusButtons = {}
    local previousButton, gap = mainFrame.feedbackSnapshotButton, 14
    for _, status in ipairs(Feedback.STATUSES) do
        local statusButton = CreateFrame("Button", nil, readerFrame)
        statusButton:SetSize(24, 24)
        statusButton:SetPoint("LEFT", previousButton, "RIGHT", gap, 0)
        local statusTexture = statusButton:CreateTexture(nil, "ARTWORK"); statusTexture:SetAllPoints()
        statusTexture:SetTexture(FEEDBACK_STATUS_ICON[status])
        local hoverTexture = statusButton:CreateTexture(nil, "HIGHLIGHT"); hoverTexture:SetAllPoints(); hoverTexture:SetColorTexture(1, 1, 1, 0.2)
        statusButton:SetScript("OnClick", function()
            local selectedRow = selectedFeedbackRow()
            if not selectedRow then return end
            local newStatus = Feedback.SetStatus(selectedRow.key, status)
            addon.Log.Information("window.feedback", "the status of a feedback message changed", { key = selectedRow.key, status = newStatus })
            refreshFeedback()
        end)
        statusButton:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(feedbackStatusLabel(status), 1, 1, 1)
            GameTooltip:AddLine(Text["Only you see this status. Click again to clear it."], 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
        statusButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
        mainFrame.feedbackStatusButtons[status] = statusButton
        previousButton, gap = statusButton, 6
    end
end

---@return table tabFrame
local function createTabFrame()
    local tabFrame = CreateFrame("Frame", nil, mainFrame)
    tabFrame:SetPoint("TOPLEFT", 12, -TAB_CONTENT_TOP); tabFrame:SetPoint("BOTTOMRIGHT", -12, RecipeTable.TabBottomInset())
    return tabFrame
end

-- The window is resizable from a grip at its bottom right, between RecipeTable.MINIMUM_WIDTH x MINIMUM_HEIGHT and the screen.
-- The size is saved in the ui settings and restored when the window is built. Every tab's list follows (anchored).
local function buildResizeGrip()
    local function screenSize()
        return (UIParent and UIParent:GetWidth()) or RecipeTable.MINIMUM_WIDTH, (UIParent and UIParent:GetHeight()) or RecipeTable.MINIMUM_HEIGHT
    end
    local screenWidth, screenHeight = screenSize()
    local savedWidth, savedHeight = RecipeTable.WindowSize(interfaceSettings(), screenWidth, screenHeight)
    if savedWidth then mainFrame:SetSize(savedWidth, savedHeight) end
    mainFrame:SetResizable(true)
    if mainFrame.SetResizeBounds then
        mainFrame:SetResizeBounds(RecipeTable.MINIMUM_WIDTH, RecipeTable.MINIMUM_HEIGHT, math.max(RecipeTable.MINIMUM_WIDTH, screenWidth),
            math.max(RecipeTable.MINIMUM_HEIGHT, screenHeight))
    elseif mainFrame.SetMinResize then
        mainFrame:SetMinResize(RecipeTable.MINIMUM_WIDTH, RecipeTable.MINIMUM_HEIGHT)
    end
    local resizeGrip = CreateFrame("Button", nil, mainFrame)
    resizeGrip:SetSize(16, 16)
    resizeGrip:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", -3, 3)
    resizeGrip:SetFrameLevel(mainFrame:GetFrameLevel() + 20)
    resizeGrip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resizeGrip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    resizeGrip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    resizeGrip:SetScript("OnMouseDown", function(_, mouseButton)
        if mouseButton == "LeftButton" then mainFrame:StartSizing("BOTTOMRIGHT") end
    end)
    resizeGrip:SetScript("OnMouseUp", function()
        mainFrame:StopMovingOrSizing()
        RecipeTable.SetWindowSize(interfaceSettings(), mainFrame:GetWidth(), mainFrame:GetHeight())
        addon.Log.Debug("window.resize", "the window was resized", { width = math.floor(mainFrame:GetWidth()), height = math.floor(mainFrame:GetHeight()) })
    end)
    mainFrame.resizeGrip = resizeGrip
end

-- Footer, right end: a small button for one maintainer character (Model.IsBuildViewer) whose tooltip lists who sent me addon
-- messages and the build each announced in its HELLO.
local MEMBER_BUILDS_TOOLTIP_ROWS = 25
local function buildMemberBuildsButton()
    local buildsButton = CreateFrame("Button", nil, mainFrame)
    buildsButton:SetSize(14, 14)
    local footer = RecipeTable.FOOTER
    buildsButton:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", -footer.right, footer.bottom + (footer.height - 14) / 2)
    buildsButton:SetFrameLevel(mainFrame:GetFrameLevel() + 20)
    buildsButton:SetNormalTexture("Interface\\FriendsFrame\\InformationIcon")
    buildsButton:SetHighlightTexture("Interface\\FriendsFrame\\InformationIcon")
    buildsButton:SetScript("OnEnter", function(self)
        local Channel = LibStub("LibGuildSync-1.0").Channel
        local Communication = addon.Communication
        local rows = addon.Model.MemberBuilds(addon.Trace.List("in"), Communication and Channel.PeerVersions(Communication) or {})
        GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
        GameTooltip:SetText(Text["Member builds"], 1, 1, 1)
        GameTooltip:AddLine(Format(Text["my build: {build}"], { build = Communication and Channel.VersionTag(Communication) or "?" }), 0.7, 0.7, 0.7)
        if #rows == 0 then GameTooltip:AddLine(Text["no messages received yet"], 0.6, 0.6, 0.6) end
        for rowIndex = 1, math.min(#rows, MEMBER_BUILDS_TOOLTIP_ROWS) do
            local row = rows[rowIndex]
            local versionText = row.ver and ("|cff33ff33" .. row.ver .. "|r") or ("|cff999999" .. Text["no build sent (before 1.0.1)"] .. "|r")
            GameTooltip:AddDoubleLine(row.name .. " |cff999999(" .. Format(Text["{n} msg, {ago}"], { n = row.messages, ago = row.t > 0 and timeAgo(row.t) or "?" }) .. ")|r",
                versionText, 1, 1, 1, 1, 1, 1)
        end
        if #rows > MEMBER_BUILDS_TOOLTIP_ROWS then
            GameTooltip:AddLine(Format(Text["+{n} more"], { n = #rows - MEMBER_BUILDS_TOOLTIP_ROWS }), 0.6, 0.6, 0.6)
        end
        GameTooltip:Show()
    end)
    buildsButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    buildsButton:Hide()
    mainFrame.memberBuildsButton = buildsButton
end

-- Top left: "Recipe drops (n)" while recipes that dropped for a member are ones I can learn. Hover lists them; a click
-- opens a menu with a whisper to each looter and Clear (no menus on the client: left click whispers the newest
-- looter, right click clears). The alerts stay until cleared, so opening the window does not lose them.
---@param alert DropAlert
---@return string itemLabel (escaped)
---@return string looterLabel (escaped)
local function dropAlertLabels(alert)
    local Escape = addon.Utility.Escape
    local itemLabel = addon.Api.ItemName(alert.itemID) or Format(Text["Item #{id}"], { id = alert.itemID })
    return Escape(itemLabel), Escape(shortName(alert.from) or alert.from or "?")
end

---@param alert DropAlert
local function whisperLooter(alert)
    whisper(alert.from, function()
        return addon.Model.ChatText(addon.Api.ItemLink(alert.itemID), addon.Api.ItemName(alert.itemID))
    end)
end

local function buildDropsButton()
    local dropsButton = createButton(mainFrame, Text["Recipe drops"], 130, 20, nil)
    dropsButton:SetPoint("TOPLEFT", 12, -5)
    dropsButton:SetFrameLevel(mainFrame:GetFrameLevel() + 20)
    dropsButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    dropsButton:SetScript("OnClick", function(self, mouseButton)
        local alerts = addon.RecipeDrops.alerts
        if #alerts == 0 then return end
        if not (MenuUtil and MenuUtil.CreateContextMenu) then
            if mouseButton == "RightButton" then addon.Drops.ClearAlerts() else whisperLooter(alerts[1]) end
            return
        end
        MenuUtil.CreateContextMenu(self, function(_, rootDescription)
            rootDescription:CreateTitle(Text["Recipe drops"])
            for _, alert in ipairs(alerts) do
                local itemLabel, looterLabel = dropAlertLabels(alert)
                rootDescription:CreateButton(Format(Text["Whisper {name}: {item}"], { name = looterLabel, item = itemLabel }),
                    function() whisperLooter(alert) end)
            end
            if rootDescription.CreateDivider then rootDescription:CreateDivider() end
            rootDescription:CreateButton(Text["Clear"], function() addon.Drops.ClearAlerts() end)
        end)
    end)
    dropsButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:SetText(Text["Recipe drops"], 1, 1, 1)
        for _, alert in ipairs(addon.RecipeDrops.alerts) do
            local itemLabel, looterLabel = dropAlertLabels(alert)
            GameTooltip:AddLine(Format(Text["{item} dropped for {name}: you can learn it"], { item = itemLabel, name = looterLabel })
                .. "  |cff999999" .. timeAgo(alert.at) .. "|r", 0.2, 1, 0.6, true)
        end
        GameTooltip:AddLine(Text["Click: whisper a looter or clear the list."], 0.6, 0.8, 1, true)
        GameTooltip:Show()
    end)
    dropsButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    dropsButton:Hide()
    mainFrame.dropsButton = dropsButton
end

refreshDropsButton = function()
    local dropsButton = mainFrame and mainFrame.dropsButton
    if not dropsButton then return end
    local alertCount = #addon.RecipeDrops.alerts
    dropsButton.wanted = alertCount > 0
    dropsButton:SetShown(dropsButton.wanted)
    if alertCount > 0 then dropsButton:SetLabel(Format(Text["Recipe drops ({n})"], { n = alertCount })) end
end

---@return boolean whether the recipe drops button is meant to be shown (the window may be closed)
function UI.DropsButtonShown() return (mainFrame and mainFrame.dropsButton and mainFrame.dropsButton.wanted) and true or false end

local function buildMainFrame()
    local frameName = addon.FRAME_PREFIX .. "Frame"
    mainFrame = createDialogFrame(frameName)
    mainFrame:SetSize(780, 520)
    -- the development window is offset so both can be open
    mainFrame:SetPoint("CENTER", addon.IS_DEVELOPMENT_BUILD and 40 or 0, addon.IS_DEVELOPMENT_BUILD and -40 or 0)
    mainFrame:SetMovable(true); mainFrame:EnableMouse(true); mainFrame:RegisterForDrag("LeftButton")
    mainFrame:SetScript("OnDragStart", mainFrame.StartMoving)
    mainFrame:SetScript("OnDragStop", mainFrame.StopMovingOrSizing)
    mainFrame:SetFrameStrata("HIGH")
    mainFrame:SetClampedToScreen(true)
    mainFrame:Hide()
    table.insert(UISpecialFrames, frameName)
    buildResizeGrip()
    buildMemberBuildsButton()
    buildDropsButton()
    mainFrame:SetScript("OnShow", function()
        -- my name is only known after login: decide on every open
        mainFrame.memberBuildsButton:SetShown(addon.Model.IsBuildViewer(me()))
        addon.Events.Fire("WINDOW_OPENED"); UI.Refresh()
        if addon.Alerts and addon.Alerts.AskSharingIfNeeded then addon.Alerts.AskSharingIfNeeded() end
    end)

    local titleText = createFontString(mainFrame, "GameFontNormalLarge"); titleText:SetPoint("TOP", 0, -6); titleText:SetText(addon.TITLE)
    -- footer along the bottom edge (RecipeTable.FOOTER): the sync light at its left end on every tab, the Recipes tab's
    -- profession buttons right of it from professionSlot
    local footer = RecipeTable.FOOTER
    local footerFrame = CreateFrame("Frame", nil, mainFrame)
    footerFrame:SetPoint("BOTTOMLEFT", mainFrame, "BOTTOMLEFT", RecipeTable.TAB_INSET, footer.bottom)
    footerFrame:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", -footer.right, footer.bottom)
    footerFrame:SetHeight(footer.height)
    mainFrame.footer = footerFrame
    mainFrame.syncStatusButton = addon.SyncStatusButton.Attach(mainFrame)
    mainFrame.syncStatusButton:SetPoint("LEFT", footerFrame, "LEFT", 0, 0)
    mainFrame.professionSlot = CreateFrame("Frame", nil, footerFrame)
    mainFrame.professionSlot:SetSize(1, footer.height)
    UI.LayoutFooter()

    -- tabs and actions are flaps outside the right edge: the screen clamp includes them
    mainFrame:SetClampRectInsets(0, RecipeTable.SIDE_TABS.outside, 0, 0)
    local flapSize = RecipeTable.SIDE_TABS.size
    mainFrame.tabButtons = {}
    for _, tab in ipairs(tabDefinitions()) do
        local tabKey = tab.key
        mainFrame.tabButtons[tabKey] = addon.SideTabs.Create({ parent = mainFrame, size = flapSize, icon = tab.icon,
            title = tab.label, body = tab.body, onClick = function() selectTab(tabKey) end })
    end
    mainFrame.actionButtons = {
        options = addon.SideTabs.Create({ parent = mainFrame, size = flapSize, icon = "Interface\\Icons\\INV_Misc_Gear_01",
            title = Text["Options"], body = Text["Notifications, columns, sharing and mailbox settings."],
            onClick = function(self) self:SetChecked(false); addon.Alerts.OpenOptions() end }),
        changelog = addon.SideTabs.Create({ parent = mainFrame, size = flapSize, icon = "Interface\\Icons\\INV_Misc_Book_09",
            title = Text["Change log"], body = Format(Text["Version {version}. What changed in every version."], { version = addon.VERSION }),
            onClick = function(self)
                self:SetChecked(addon.ChangeLogWindow.Toggle(mainFrame, function(shown) self:SetChecked(shown) end))
            end }),
    }
    layoutTabButtons()   -- again on every refresh: Debug after /ps debug, Feedback when the roster changes
    mainFrame.tabs = {}
    UI.SetNotice(noticeState.count, noticeState.showIcon, noticeState.hideNumber)

    mainFrame.tabs.recipes = createTabFrame()
    buildRecipesTab(mainFrame.tabs.recipes)
    mainFrame.tabs.orders = createTabFrame()
    buildOrdersTab(mainFrame.tabs.orders)
    mainFrame.tabs.mail = createTabFrame()
    buildMailTab(mainFrame.tabs.mail)
    mainFrame.tabs.available = createTabFrame()
    buildAvailableTab(mainFrame.tabs.available)
    mainFrame.tabs.quests = createTabFrame()
    buildQuestsTab(mainFrame.tabs.quests)
    mainFrame.tabs.feedback = createTabFrame()
    buildFeedbackTab(mainFrame.tabs.feedback)
    buildDebugTab()

    addon.Events.On("DATA_CHANGED", UI.Refresh)
    -- quest log changes and ticks set by hand change the done counts of the Quests tab
    addon.Events.On("QUESTS_CHANGED", function() refreshQuests() end)
    addon.Events.On("TRADESKILL", onTradeSkillWindow)
    addon.Events.On("ITEM_INFO", function(itemID)
        itemInfoArrived = true   -- the Recipes table redraws debounced (its OnUpdate)
        -- every item any addon loads lands here: the Misc Items tab redraws debounced, and only for an item it misses
        if itemID == nil or miscItemsMissing[itemID] then miscItemArrived = true end
        if mainFrame:IsShown() then refreshDetail() end
    end)
    addon.Events.On("SPELL_INFO", function()   -- an enchant's effect text is readable now
        itemInfoArrived = true   -- the search sees it on the debounced redraw
        if mainFrame:IsShown() then refreshDetail() end
    end)
    selectTab("recipes")
    addon.Log.Debug("window.build", "the main window was built")
end

-- Shows the Debug tab for this session (the live build hides it) and opens the window on it.
function UI.ShowDebugTab()
    debugTabUnlocked = true
    UI.Show()
    if mainFrame then
        layoutTabButtons()
        selectTab("debug")
    end
end

-- /ps debug [count]: the library prints the last log lines; ProfessionShare also shows the Debug tab
local printLogLines = addon.SlashCommands.debug
addon.SlashCommands.debug = function(arguments)
    if printLogLines then printLogLines(arguments) end
    UI.ShowDebugTab()
end

-- The minimap button and the bare slash command: news on the order board (the badge count) opens on the Orders tab.
function UI.Toggle()
    if not mainFrame then buildMainFrame() end
    if mainFrame:IsShown() then mainFrame:Hide() return end
    mainFrame:Show()
    if noticeState.count > 0 and windowState.tab ~= "orders" then selectTab("orders") end
end

function UI.Show()
    if not mainFrame then buildMainFrame() end
    mainFrame:Show()
end

------------------------------------------------------------------ minimap button

-- Unseen orders as a number on the minimap button and the Orders tab, a letter icon while count > 0.
local DEFAULT_ICON, NEWS_ICON = "Interface\\Icons\\INV_Hammer_20", "Interface\\Icons\\INV_Letter_15"
---@type table|nil
local minimapButton

-- hideNumber: the badge option is off (the letter icon may still show that something is new)
---@param unseenCount integer|nil
---@param showIcon boolean|nil
---@param hideNumber boolean|nil
function UI.SetNotice(unseenCount, showIcon, hideNumber)
    noticeState.count, noticeState.showIcon, noticeState.hideNumber = unseenCount or 0, showIcon and true or false, hideNumber and true or false
    if mainFrame and mainFrame.tabButtons then
        addon.SideTabs.SetBadge(mainFrame.tabButtons.orders, not noticeState.hideNumber and noticeState.count or 0)
    end
    if not minimapButton then return end
    -- through the LibDataBroker object, so LibDBIcon and data displays (Titan Panel, ...) show the same icon
    local showNews = (noticeState.showIcon and noticeState.count > 0) or noticeState.drops > 0
    minimapButton.dataObject.icon = showNews and NEWS_ICON or DEFAULT_ICON
    minimapButton.badge:SetShown(noticeState.count > 0 and not noticeState.hideNumber)
    minimapButton.badgeText:SetText(noticeState.count > 99 and "99+" or tostring(noticeState.count))
end

-- Whether the minimap button is shown (the player can hide it on the settings page).
---@return boolean
function UI.MinimapButtonShown()
    local iconSettings = addon.db and addon.db.ui and addon.db.ui.minimapIcon
    return not (type(iconSettings) == "table" and iconSettings.hide)
end

-- Shows or hides the minimap button (LibDBIcon keeps the choice in ui.minimapIcon.hide).
---@param shown boolean
function UI.SetMinimapButtonShown(shown)
    if not (addon.db and addon.db.ui) then return end
    addon.db.ui.minimapIcon = type(addon.db.ui.minimapIcon) == "table" and addon.db.ui.minimapIcon or {}
    addon.db.ui.minimapIcon.hide = not shown
    local minimapIcons = LibStub and LibStub:GetLibrary("LibDBIcon-1.0", true)
    if minimapIcons then
        if shown then pcall(minimapIcons.Show, minimapIcons, addon.FRAME_PREFIX) else pcall(minimapIcons.Hide, minimapIcons, addon.FRAME_PREFIX) end
    end
end

-- The minimap button shows the news icon while a recipe that dropped for a member is one I can learn (0 clears it).
---@param alertCount integer
function UI.SetDropNotice(alertCount)
    noticeState.drops = tonumber(alertCount) or 0
    UI.SetNotice(noticeState.count, noticeState.showIcon, noticeState.hideNumber)
    refreshDropsButton()
end

-- LibDBIcon's button (Widgets.CreateMinimapButton, shared with GuildGames); its badge shows the count
local function buildMinimapButton()
    addon.db.ui.minimapIcon = addon.db.ui.minimapIcon or {}
    minimapButton = Widgets.CreateMinimapButton({
        name = addon.FRAME_PREFIX,
        label = addon.TITLE,
        icon = DEFAULT_ICON,
        settings = addon.db.ui.minimapIcon,
        defaultPosition = addon.IS_DEVELOPMENT_BUILD and 245 or 215,   -- away from GuildGames' coin (185, dev 165)
        onClick = function() UI.Toggle() end,
        onTooltip = function(tooltip)
            tooltip:SetText(addon.TITLE)
            if noticeState.count > 0 then tooltip:AddLine(Format(Text["{n} new on the order board"], { n = noticeState.count }), 1, 0.82, 0) end
            if noticeState.drops > 0 then
                for _, alert in ipairs(addon.RecipeDrops.alerts) do
                    tooltip:AddLine(Format(Text["{item} dropped for {name}: you can learn it"], { item = addon.Api.ItemLink(alert.itemID)
                        or addon.Api.ItemName(alert.itemID) or tostring(alert.itemID), name = addon.Utility.Escape(addon.Utility.ShortName(alert.from)
                        or alert.from) }), 0.2, 1, 0.6)
                end
            end
            tooltip:AddLine(addon.SyncStatus.Current().summary, 0.7, 0.7, 0.7)
            tooltip:AddLine(Text["Click: open window. Drag: move."], 1, 1, 1)
        end,
    })
    UI.SetNotice(noticeState.count, noticeState.showIcon, noticeState.hideNumber)
end

local loginFrame = CreateFrame("Frame")
loginFrame:RegisterEvent("PLAYER_LOGIN")
pcall(loginFrame.RegisterEvent, loginFrame, "PLAYER_REGEN_ENABLED")
pcall(loginFrame.RegisterEvent, loginFrame, "PLAYER_REGEN_DISABLED")
loginFrame:SetScript("OnEvent", function(_, gameEvent)
    if gameEvent == "PLAYER_REGEN_DISABLED" then
        -- fired before the lockdown: take the secure buttons out of the window so it stays free to show/hide in combat
        addon.SecureDock.OnCombatStart()
        return
    end
    if gameEvent == "PLAYER_REGEN_ENABLED" then
        addon.SecureDock.OnCombatEnd()   -- the secure buttons back into the window first
        -- secure buttons could not be updated in combat
        if professionBar.needsUpdateAfterCombat and mainFrame and mainFrame:IsShown() then refreshProfessionBar() end
        if craftState.needsUpdateAfterCombat and mainFrame and mainFrame:IsShown() then refreshOrders() end
        return
    end
    addon.Log.Protected("window.minimap", "building the minimap button failed", buildMinimapButton)
    addon.Alerts.Start()
end)
