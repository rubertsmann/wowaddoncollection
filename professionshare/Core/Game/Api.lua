local addonName, addon = ...

-- The ONLY file that calls profession / guild / item WoW APIs. Supports the modern C_TradeSkillUI API and the legacy
-- GetTradeSkill* API, whichever the client has (Forever's exact shape is confirmed by dev/ProfessionShareProbe).
-- Client functions differ between game versions, so most calls are made through tryCall: a call that fails (missing or
-- changed API) returns nil and leaves a DEBUG log line naming the call, instead of breaking the caller.
---@class ApiModule
local Api = {}
addon.Api = Api

-- pcall(func, ...) returning func's results, or nil when it is missing or raised an error (logged at DEBUG with
-- `callName`).
---@param callName string the client function, for the log
---@param func function|nil
---@param ... any
---@return any ...
local function tryCall(callName, func, ...)
    if type(func) ~= "function" then return nil end
    local results = { pcall(func, ...) }
    if results[1] then return unpack(results, 2, table.maxn(results)) end
    addon.Log.Debug("api.call", "a client function raised an error", { call = callName, error = tostring(results[2]) })
    return nil
end

------------------------------------------------------------------ guild and identity (LibGuildSync-1.0 Guild)
-- The roster and "my name" calls are shared with every addon that embeds LibGuildSync (LibGuildSync/Guild.lua): my base
-- name ("First Surname" on Forever), the canonical roster set (it teaches Utility my realm spelling), the identity facts.
local Guild = LibStub("LibGuildSync-1.0").Guild

---@return boolean
function Api.IsGuilded() return Guild.IsGuilded() end

---@return string|nil
function Api.MyBaseName() return Guild.MyBaseName() end

---@return PlayerInformation
function Api.GetPlayerInformation() return Guild.GetPlayerInformation() end

function Api.RequestRoster() return Guild.RequestRoster() end

---@return table<string, boolean>
function Api.GetGuildRoster() return Guild.GetGuildRoster() end

-- Whether the last guild roster showed this canonical name online (nil: not in it).
---@param playerName string
---@return boolean|nil
function Api.IsOnline(playerName) return Guild.IsOnline(playerName) end

---@return table
function Api.IdentityInformation() return Guild.IdentityInformation() end

---@return string
function Api.GetLocale()
    return (GetLocale and GetLocale()) or "enUS"
end

-- Localized spell (= recipe) name from the viewer's client, or nil. Confirmed present on Forever: C_Spell.GetSpellInfo.
---@param spellID integer
---@return string|nil
function Api.SpellName(spellID)
    if C_Spell and C_Spell.GetSpellInfo then
        local spellInformation = tryCall("C_Spell.GetSpellInfo", C_Spell.GetSpellInfo, spellID)
        if type(spellInformation) == "table" then return spellInformation.name end
        if type(spellInformation) == "string" then return spellInformation end
    end
    if GetSpellInfo then return (tryCall("GetSpellInfo", GetSpellInfo, spellID)) end
    return nil
end
addon.Names.environment.spellName = Api.SpellName

---@class SpellBookEntry
---@field name string
---@field spellID? integer
---@field passive? boolean

-- One spellbook entry or nil. The index comes from GetProfessionInfo (spellOffset + 1 .. spellOffset + spellCount).
-- Which spellbook API the client has is not known, so every known variant is tried.
---@param spellBookIndex integer
---@return SpellBookEntry|nil
function Api.SpellBookEntry(spellBookIndex)
    local spellBank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
    if C_SpellBook and C_SpellBook.GetSpellBookItemInfo then
        local itemInformation = tryCall("C_SpellBook.GetSpellBookItemInfo", C_SpellBook.GetSpellBookItemInfo, spellBookIndex, spellBank)
        if type(itemInformation) == "table" and type(itemInformation.name) == "string" then
            return { name = itemInformation.name, spellID = itemInformation.spellID, passive = itemInformation.isPassive }
        end
    end
    if C_SpellBook and C_SpellBook.GetSpellBookItemName then
        local spellName, _, spellID = tryCall("C_SpellBook.GetSpellBookItemName", C_SpellBook.GetSpellBookItemName, spellBookIndex, spellBank)
        if type(spellName) == "string" then return { name = spellName, spellID = spellID } end
    end
    if GetSpellBookItemName then
        local spellName, _, spellID = tryCall("GetSpellBookItemName", GetSpellBookItemName, spellBookIndex, "spell")
        if type(spellName) == "string" then return { name = spellName, spellID = spellID } end
    end
    if GetSpellName then
        local spellName = tryCall("GetSpellName", GetSpellName, spellBookIndex, "spell")
        if type(spellName) == "string" then return { name = spellName } end
    end
    return nil
end

-- Spellbook entries of a profession (for the profession buttons), never more than 3.
-- Returns the names (for the macro) and the full entries (for the log).
---@param spellOffset any
---@param spellCount any
---@return string[] names
---@return SpellBookEntry[] entries
local function professionSpells(spellOffset, spellCount)
    local spellNames, spellEntries = {}, {}
    if type(spellOffset) ~= "number" or type(spellCount) ~= "number" then return spellNames, spellEntries end
    for spellBookIndex = spellOffset + 1, spellOffset + math.min(spellCount, 3) do
        local spellBookEntry = Api.SpellBookEntry(spellBookIndex)
        if spellBookEntry then
            spellNames[#spellNames + 1] = spellBookEntry.name
            spellEntries[#spellEntries + 1] = spellBookEntry
        end
    end
    return spellNames, spellEntries
end

---@class PlayerProfession
---@field name string
---@field icon any texture, local only
---@field rank integer
---@field max integer
---@field id integer|nil skill line id
---@field spellCount integer|nil
---@field spellOffset integer|nil
---@field spells string[] spellbook names (Skinning has 2 on Forever, the others 1)
---@field spellEntries SpellBookEntry[]

-- Professions the character has, without needing a window, or nil when unsupported. id = skill line id, the 7th return
-- of GetProfessionInfo (confirmed by the probe: Cooking 185, Skinning 393).
---@return PlayerProfession[]|nil
function Api.GetPlayerProfessions()
    if not (GetProfessions and GetProfessionInfo) then return nil end
    local playerProfessions = {}
    for slotIndex = 1, 5 do
        local professionIndex = select(slotIndex, GetProfessions())
        if professionIndex then
            local professionName, icon, rank, maximumRank, spellCount, spellOffset, skillLineID = GetProfessionInfo(professionIndex)
            if professionName then
                -- icon and spells are only used locally (profession buttons), they are never stored or sent
                local spellNames, spellEntries = professionSpells(spellOffset, spellCount)
                playerProfessions[#playerProfessions + 1] = { name = professionName, icon = icon, rank = rank or 0, max = maximumRank or 0,
                    id = type(skillLineID) == "number" and skillLineID > 0 and skillLineID or nil,
                    spellCount = spellCount, spellOffset = spellOffset, spells = spellNames, spellEntries = spellEntries }
            end
        end
    end
    return playerProfessions
end

-- itemID from an item hyperlink ("|Hitem:12345:...|h"); nil for anything else (including non-strings)
---@param link any
---@return integer|nil
local function itemIDOf(link)
    if type(link) ~= "string" then return nil end
    return tonumber(link:match("item:(%d+)"))
end

---@class OpenRecipe
---@field recipeID integer
---@field name string|nil
---@field icon any
---@field produces integer|nil
---@field reagents ReagentEntry[]
---@field tools? string[] names of the tools or places the recipe needs (Blacksmith Hammer, Anvil), legacy API only

---@class OpenProfession
---@field name string
---@field id integer|nil skill line id
---@field rank integer
---@field max integer
---@field recipes OpenRecipe[]

-- Does the open profession window show someone else's profession: another player's (chat link, guild member), the
-- guild's recipe list, or an NPC's? Its recipes read as "learned" too, but they are not mine.
---@return boolean
function Api.OpenWindowIsForeign()
    local tradeSkill = C_TradeSkillUI or {}
    for _, functionName in ipairs({ "IsTradeSkillLinked", "IsTradeSkillGuild", "IsTradeSkillGuildMember", "IsNPCCrafting" }) do
        if tryCall("C_TradeSkillUI." .. functionName, tradeSkill[functionName]) then return true end
    end
    return (tryCall("IsTradeSkillLinked", IsTradeSkillLinked) or tryCall("IsTradeSkillGuild", IsTradeSkillGuild)) and true or false
end

-- the open profession through C_TradeSkillUI (throws on unexpected API shapes; GetOpenProfession catches and logs)
---@return OpenProfession|nil
local function readOpenProfessionModern()
    local recipeIDs = C_TradeSkillUI.GetAllRecipeIDs()
    if type(recipeIDs) ~= "table" then return nil end
    local lineName, rank, maximumRank, parentName, _
    if C_TradeSkillUI.GetTradeSkillLine then
        _, lineName, rank, maximumRank, _, _, parentName = C_TradeSkillUI.GetTradeSkillLine()
    end
    local professionName = parentName or lineName
    if (not professionName or professionName == "") and C_TradeSkillUI.GetBaseProfessionInfo then
        local baseInformation = C_TradeSkillUI.GetBaseProfessionInfo()
        if type(baseInformation) == "table" then
            professionName = baseInformation.parentProfessionName or baseInformation.professionName
            rank, maximumRank = rank or baseInformation.skillLevel, maximumRank or baseInformation.maxSkillLevel
        end
    end
    if not professionName or professionName == "" then return nil end
    local recipes = {}
    for _, recipeID in ipairs(recipeIDs) do
        local recipeInformation = tryCall("C_TradeSkillUI.GetRecipeInfo", C_TradeSkillUI.GetRecipeInfo, recipeID)
        if recipeInformation and recipeInformation.learned then
            local openRecipe = { recipeID = recipeID, name = recipeInformation.name, icon = recipeInformation.icon, reagents = {} }
            local schematic = C_TradeSkillUI.GetRecipeSchematic
                and tryCall("C_TradeSkillUI.GetRecipeSchematic", C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
            if schematic then
                openRecipe.produces = schematic.outputItemID
                for _, reagentSlot in ipairs(schematic.reagentSlotSchematics or {}) do
                    local firstReagent = reagentSlot.reagents and reagentSlot.reagents[1]
                    if firstReagent and firstReagent.itemID and (reagentSlot.quantityRequired or 0) > 0 then
                        openRecipe.reagents[#openRecipe.reagents + 1] = { itemID = firstReagent.itemID, count = reagentSlot.quantityRequired }
                    end
                end
            end
            recipes[#recipes + 1] = openRecipe
        end
    end
    return { name = professionName, rank = rank or 0, max = maximumRank or 0, recipes = recipes }
end

-- the open profession through the legacy GetTradeSkill* API
---@return OpenProfession|nil
local function readOpenProfessionLegacy()
    local professionName, rank, maximumRank = GetTradeSkillLine()
    if not professionName or professionName == "" or professionName == "UNKNOWN" then return nil end
    local recipes = {}
    for skillIndex = 1, (GetNumTradeSkills() or 0) do
        local recipeName, skillType = GetTradeSkillInfo(skillIndex)
        if recipeName and skillType ~= "header" then
            local recipeLink = GetTradeSkillRecipeLink and GetTradeSkillRecipeLink(skillIndex)
            local recipeID = recipeLink and tonumber(recipeLink:match("|H%a+:(%d+)"))
            if recipeID then
                local openRecipe = { recipeID = recipeID, name = recipeName, reagents = {} }
                openRecipe.icon = GetTradeSkillIcon and GetTradeSkillIcon(skillIndex)
                openRecipe.produces = GetTradeSkillItemLink and itemIDOf(GetTradeSkillItemLink(skillIndex))
                for reagentIndex = 1, (GetTradeSkillNumReagents(skillIndex) or 0) do
                    local reagentName, _, reagentCount = GetTradeSkillReagentInfo(skillIndex, reagentIndex)
                    local reagentItemID = itemIDOf(GetTradeSkillReagentItemLink and GetTradeSkillReagentItemLink(skillIndex, reagentIndex))
                    if reagentItemID then
                        openRecipe.reagents[#openRecipe.reagents + 1] = { itemID = reagentItemID, count = reagentCount or 1, name = reagentName }
                    end
                end
                -- GetTradeSkillTools returns name, has, name, has, ... (the has flags are this player's and are not kept)
                local toolValues = GetTradeSkillTools and { pcall(GetTradeSkillTools, skillIndex) }
                if toolValues and toolValues[1] then
                    for valueIndex = 2, #toolValues, 2 do
                        local toolName = toolValues[valueIndex]
                        if type(toolName) == "string" and toolName ~= "" and #toolName <= 60 and not toolName:find("|", 1, true)
                            and #(openRecipe.tools or {}) < 4 then
                            openRecipe.tools = openRecipe.tools or {}
                            openRecipe.tools[#openRecipe.tools + 1] = toolName
                        end
                    end
                end
                recipes[#recipes + 1] = openRecipe
            end
        end
    end
    return { name = professionName, rank = rank or 0, max = maximumRank or 0, recipes = recipes }
end

-- NOTE: addon code must NOT open professions itself. C_TradeSkillUI.OpenTradeSkill is blocked for addons on Forever
-- (in game it opened nothing and showed "Interface-Aktion auf Grund eines Addons fehlgeschlagen"). Professions are
-- opened by a real click on a secure button (UI/Window.lua profession buttons, same as the macro /cast <profession>).

---@return boolean
function Api.InCombat()
    return (InCombatLockdown and InCombatLockdown()) and true or false
end

-- The window reports the profession's name; it is looked up among my own professions by that name (same client, same
-- language, so the names are identical) for its skill line id. A profession I do not have is not mine: nil.
---@param openProfession OpenProfession|nil
---@return OpenProfession|nil
local function asMyProfession(openProfession)
    local playerProfessions = openProfession and Api.GetPlayerProfessions()
    if not playerProfessions then return openProfession end   -- no window, or the client cannot list my professions
    for _, playerProfession in ipairs(playerProfessions) do
        if playerProfession.name == openProfession.name then
            openProfession.id = openProfession.id or playerProfession.id
            return openProfession
        end
    end
    addon.Log.Debug("api.openProfession", "the open window shows a profession I do not have; ignored", { profession = openProfession.name })
    return nil
end

-- MY profession whose window is open; nil when none is open or the window shows someone else's profession.
---@return OpenProfession|nil
function Api.GetOpenProfession()
    if Api.OpenWindowIsForeign() then
        addon.Log.Debug("api.openProfession", "the open window shows someone else's profession; ignored")
        return nil
    end
    if C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs then
        local ok, openProfession = pcall(readOpenProfessionModern)
        if ok and openProfession then return asMyProfession(openProfession) end
        if not ok then
            addon.Log.Exception("api.openProfession", "reading the open profession window (C_TradeSkillUI) failed", openProfession)
        end
    end
    if GetNumTradeSkills and GetTradeSkillLine then
        local ok, openProfession = pcall(readOpenProfessionLegacy)
        if ok then return asMyProfession(openProfession) end
        addon.Log.Exception("api.openProfession", "reading the open profession window (GetTradeSkill*) failed", openProfession)
    end
    return nil
end

-- /ps i18n: what this client reports, to verify the localization assumptions in game.
addon.SlashCommands.i18n = function()
    -- every line is printed AND written to the log (ProfessionShare*.lua in SavedVariables after /reload)
    local function report(line) addon.Print(line); addon.Log.Information("api.i18n", line) end
    report(("client locale %s, UI locale %s"):format(Api.GetLocale(), tostring(addon.Locale.code)))
    for _, playerProfession in ipairs(Api.GetPlayerProfessions() or {}) do
        local staticNames = addon.Locale.professions[Api.GetLocale()]
        report(("profession %s id=%s | static name: %s"):format(playerProfession.name, tostring(playerProfession.id),
            tostring(staticNames and staticNames[playerProfession.id])))
        -- spellbook entries of this profession and what its button casts
        report(("  spellOffset=%s spellCount=%s spells=[%s] button casts: %s"):format(tostring(playerProfession.spellOffset),
            tostring(playerProfession.spellCount), table.concat(playerProfession.spells or {}, ", "),
            addon.Model.DescribeOpenAction(addon.Model.OpenAction({ id = playerProfession.id, spellName = playerProfession.name }))))
        local firstIndex = (playerProfession.spellOffset or 0) + 1
        for spellBookIndex = firstIndex, firstIndex - 1 + math.min(playerProfession.spellCount or 0, 3) do
            local spellBookEntry = Api.SpellBookEntry(spellBookIndex)
            report(("  book[%d] = %s"):format(spellBookIndex, spellBookEntry
                and ("%s id=%s passive=%s"):format(spellBookEntry.name, tostring(spellBookEntry.spellID), tostring(spellBookEntry.passive))
                or "nil (no spellbook API answered)"))
        end
    end
    report(("spellbook APIs: C_SpellBook.GetSpellBookItemInfo %s, C_SpellBook.GetSpellBookItemName %s, GetSpellBookItemName %s"):format(
        tostring(C_SpellBook and C_SpellBook.GetSpellBookItemInfo ~= nil), tostring(C_SpellBook and C_SpellBook.GetSpellBookItemName ~= nil),
        tostring(GetSpellBookItemName ~= nil)))
    local baseInformation = C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo
        and tryCall("C_TradeSkillUI.GetBaseProfessionInfo", C_TradeSkillUI.GetBaseProfessionInfo)
    if type(baseInformation) == "table" then
        report(("open window: professionID=%s parentProfessionID=%s name=%s"):format(
            tostring(baseInformation.professionID), tostring(baseInformation.parentProfessionID), tostring(baseInformation.professionName)))
    else
        report("open window: no profession window open (open one, then run this again)")
    end
    local openProfession = Api.GetOpenProfession()
    for recipeIndex = 1, math.min(3, openProfession and #openProfession.recipes or 0) do
        local openRecipe = openProfession.recipes[recipeIndex]
        report(("recipe %d: window name '%s' | spell name '%s'"):format(openRecipe.recipeID, tostring(openRecipe.name),
            tostring(Api.SpellName(openRecipe.recipeID))))
    end
end

-- Item helpers used by the UI (all tolerate missing APIs / uncached items).
---@param itemID integer
---@return string|nil
function Api.ItemName(itemID)
    local itemName
    if C_Item and C_Item.GetItemNameByID then itemName = C_Item.GetItemNameByID(itemID) end
    if not itemName and C_Item and C_Item.GetItemInfo then itemName = (C_Item.GetItemInfo(itemID)) end
    if not itemName and GetItemInfo then itemName = (GetItemInfo(itemID)) end
    if not itemName and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
    return itemName
end

-- class id, subclass id, equip slot of an item from the client's item data (no server query needed).
---@param itemID any
---@return integer|nil classID
---@return integer|nil subclassID
---@return string|nil equipLocation
function Api.ItemCategoryInformation(itemID)
    local getItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not getItemInfoInstant or type(itemID) ~= "number" then return nil end
    local _, _, _, equipLocation, _, classID, subclassID = tryCall("GetItemInfoInstant", getItemInfoInstant, itemID)
    if type(classID) == "number" then return classID, subclassID, equipLocation end
    return nil
end

---@param classID integer
---@return string|nil
local function itemClassName(classID)
    local getItemClassInfo = (C_Item and C_Item.GetItemClassInfo) or GetItemClassInfo
    local className = tryCall("GetItemClassInfo", getItemClassInfo, classID)
    return type(className) == "string" and className ~= "" and className or nil
end

-- Display name of a Model.CategoryKey, in the viewer's language (from the client, no locale strings needed).
---@param categoryKey any "none" | "slot:<INVTYPE>" | "class:<class>:<subclass>"
---@return string
function Api.CategoryLabel(categoryKey)
    if categoryKey == "none" then return addon.Text["No item (enchantments and others)"] end
    local equipSlot = type(categoryKey) == "string" and categoryKey:match("^slot:(.+)$")
    if equipSlot then
        local slotLabel = _G[equipSlot]
        return type(slotLabel) == "string" and slotLabel ~= "" and slotLabel or equipSlot
    end
    local classText, subclassText = tostring(categoryKey):match("^class:(%-?%d+):(%-?%d+)$")
    local classID, subclassID = tonumber(classText), tonumber(subclassText)
    if not classID then return tostring(categoryKey) end
    local getItemSubClassInfo = (C_Item and C_Item.GetItemSubClassInfo) or GetItemSubClassInfo
    local subclassName = tryCall("GetItemSubClassInfo", getItemSubClassInfo, classID, subclassID)
    if type(subclassName) == "string" and subclassName ~= "" then return subclassName end
    return itemClassName(classID) or tostring(categoryKey)
end

---@param groupID integer item class id, or -1 for "Other"
---@return string
function Api.CategoryGroupLabel(groupID)
    if groupID == -1 then return addon.Text["Other"] end
    return itemClassName(groupID) or tostring(groupID)
end

-- Tooltip lines of an item (left text, " " right text), or nil while the client has not loaded the item yet (a load is
-- requested; ask again later). Read on THIS client only; the text is never sent to anyone.
---@type table|nil hidden GameTooltip used to read tooltips on clients without C_TooltipInfo
local scanningTooltip
---@param itemID any
---@return string[]|nil
function Api.ItemTooltipLines(itemID)
    if type(itemID) ~= "number" then return nil end
    local getItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not getItemInfo or not getItemInfo(itemID) then
        if C_Item and C_Item.RequestLoadItemDataByID then tryCall("C_Item.RequestLoadItemDataByID", C_Item.RequestLoadItemDataByID, itemID) end
        return nil
    end
    if C_TooltipInfo and C_TooltipInfo.GetItemByID then
        local tooltipData = tryCall("C_TooltipInfo.GetItemByID", C_TooltipInfo.GetItemByID, itemID)
        if type(tooltipData) == "table" and type(tooltipData.lines) == "table" then
            local tooltipLines = {}
            for _, tooltipLine in ipairs(tooltipData.lines) do
                local leftText, rightText = tooltipLine.leftText, tooltipLine.rightText
                tooltipLines[#tooltipLines + 1] = tostring(leftText or "")
                    .. ((type(rightText) == "string" and rightText ~= "") and (" " .. rightText) or "")
            end
            return tooltipLines
        end
    end
    return Api.HyperlinkTooltipLines("item:" .. itemID)
end

-- the hidden tooltip, created on first use; nil when the client cannot create it
---@return table|nil
local function hiddenTooltip()
    if not CreateFrame then return nil end
    if not scanningTooltip then
        scanningTooltip = tryCall("CreateFrame(GameTooltip)", CreateFrame, "GameTooltip", addon.FRAME_PREFIX .. "ScanTip", UIParent,
            "GameTooltipTemplate")
        if not scanningTooltip then
            addon.Log.Warning("api.tooltip", "the hidden tooltip for reading item text could not be created; item text search is limited")
            return nil
        end
    end
    return scanningTooltip
end

-- the lines a hidden tooltip shows for `hyperlink`, with the left text colour; nil when the client has no tooltip for it
---@param hyperlink string
---@return TooltipLine[]|nil
local function scanTooltip(hyperlink)
    if not hiddenTooltip() then return nil end
    local isSecretValue = rawget(_G, "issecretvalue")
    scanningTooltip:SetOwner(UIParent, "ANCHOR_NONE")
    scanningTooltip:ClearLines()
    if not pcall(scanningTooltip.SetHyperlink, scanningTooltip, hyperlink) then return nil end
    local tooltipLines = {}
    for lineIndex = 1, scanningTooltip:NumLines() or 0 do
        local leftFontString = _G[addon.FRAME_PREFIX .. "ScanTipTextLeft" .. lineIndex]
        local red, green, blue
        if leftFontString and leftFontString.GetTextColor then red, green, blue = leftFontString:GetTextColor() end
        local text = leftFontString and leftFontString:GetText() or ""
        -- read in tainted execution (a tooltip post-call), unit lines can be secret: comparing one raises an error
        if isSecretValue and (isSecretValue(text) or isSecretValue(red)) then text, red, green, blue = "", nil, nil, nil end
        tooltipLines[#tooltipLines + 1] = { text = text, r = red, g = green, b = blue }
    end
    scanningTooltip:Hide()
    if #tooltipLines == 0 then return nil end
    return tooltipLines
end

-- the left text of every line a hidden tooltip shows for `hyperlink` ("item:123", "spell:123", "enchant:123");
-- nil when the client has no tooltip for it
---@param hyperlink string
---@return string[]|nil
function Api.HyperlinkTooltipLines(hyperlink)
    local coloredLines = scanTooltip(hyperlink)
    if not coloredLines then return nil end
    local tooltipLines = {}
    for _, tooltipLine in ipairs(coloredLines) do tooltipLines[#tooltipLines + 1] = tooltipLine.text end
    return tooltipLines
end

-- The effect text of a spell, for recipes that make no item (enchants). On Forever the recipe id of an enchant is its
-- classic spell id (13419 = Enchant Cloak - Minor Agility; confirmed in game). nil while the
-- client has not loaded the spell (the load is requested) or when it has no text.
-- The load is requested once per spell per session: the client can answer SPELL_DATA_LOAD_RESULT inside the request,
-- and that event redraws the panel that asked, so a spell without text would otherwise ask again without end.
local spellLoadRequested = {}
---@param spellID integer
---@return string|nil
function Api.SpellDescription(spellID)
    if type(spellID) ~= "number" then return nil end
    local getSpellDescription = (C_Spell and C_Spell.GetSpellDescription) or GetSpellDescription
    local description = tryCall("GetSpellDescription", getSpellDescription, spellID)
    if type(description) == "string" and description:find("%S") then return description end
    if C_Spell and C_Spell.RequestLoadSpellData and not spellLoadRequested[spellID] then
        spellLoadRequested[spellID] = true
        tryCall("C_Spell.RequestLoadSpellData", C_Spell.RequestLoadSpellData, spellID)
    end
    return nil
end

-- quality, item level, required level and vendor price of an item (the Recipes table). nil while the item is not
-- cached: the load is requested and GET_ITEM_INFO_RECEIVED (ITEM_INFO) redraws the table. 0 means "none" and gives nil.
---@param itemID integer
---@return integer|nil quality
---@return integer|nil itemLevel
---@return integer|nil requiredLevel
---@return integer|nil sellPrice copper a vendor pays for one
function Api.ItemDetails(itemID)
    local getItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local itemName, _, quality, itemLevel, requiredLevel, _, _, _, _, _, sellPrice = tryCall("GetItemInfo", getItemInfo, itemID)
    if not itemName then
        if C_Item and C_Item.RequestLoadItemDataByID then tryCall("RequestLoadItemDataByID", C_Item.RequestLoadItemDataByID, itemID) end
        return nil
    end
    local function positive(value) return type(value) == "number" and value > 0 and value or nil end
    return type(quality) == "number" and quality or nil, positive(itemLevel), positive(requiredLevel), positive(sellPrice)
end

-- "rrggbb" of an item quality: the client's colour table when present, else the usual colours (RecipeTable)
---@param quality integer|nil
---@return string|nil
function Api.QualityHex(quality)
    if quality == nil then return nil end
    local qualityColor = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if type(qualityColor) == "table" and type(qualityColor.r) == "number" and type(qualityColor.g) == "number" and type(qualityColor.b) == "number" then
        local function byte(channel) return math.max(0, math.min(255, math.floor(channel * 255 + 0.5))) end
        return ("%02x%02x%02x"):format(byte(qualityColor.r), byte(qualityColor.g), byte(qualityColor.b))
    end
    return addon.RecipeTable.QualityHex(quality)
end

---@param itemID integer
---@return any texture
function Api.ItemIcon(itemID)
    if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(itemID) end
    if GetItemIcon then return GetItemIcon(itemID) end
end

-- The auction price of one item from Auctionator (copper, its last scan), or nil: no Auctionator, no price, or an
-- answer of an unexpected shape.
---@param itemID integer
---@return integer|nil copper
function Api.AuctionPrice(itemID)
    local auctionator = type(Auctionator) == "table" and Auctionator.API
    local api = type(auctionator) == "table" and auctionator.v1
    if type(api) ~= "table" or type(api.GetAuctionPriceByItemID) ~= "function" or type(itemID) ~= "number" then return nil end
    local ok, price = pcall(api.GetAuctionPriceByItemID, addonName, itemID)
    if ok and type(price) == "number" and price > 0 and price < 2 ^ 40 then return math.floor(price) end
    return nil
end

-- What a merchant asks for one item, as Auctionator stored it when a merchant window showed the item; nil when unknown.
---@param itemID integer
---@return integer|nil copper
function Api.VendorPrice(itemID)
    local auctionator = type(Auctionator) == "table" and Auctionator.API
    local api = type(auctionator) == "table" and auctionator.v1
    if type(api) ~= "table" or type(api.GetVendorPriceByItemID) ~= "function" or type(itemID) ~= "number" then return nil end
    local ok, price = pcall(api.GetVendorPriceByItemID, addonName, itemID)
    if ok and type(price) == "number" and price > 0 and price < 2 ^ 40 then return math.floor(price) end
    return nil
end

-- Auctionator's price API is there (the compose view then shows prices).
---@return boolean
function Api.HasAuctionPrices()
    local auctionator = type(Auctionator) == "table" and Auctionator.API
    local api = type(auctionator) == "table" and auctionator.v1
    return type(api) == "table" and type(api.GetAuctionPriceByItemID) == "function"
end

-- how many the player holds (bags and bank)
---@param itemID integer
---@return integer
function Api.ItemCount(itemID)
    if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(itemID, true) or 0 end
    if GetItemCount then return GetItemCount(itemID, true) or 0 end
    return 0
end

-- How many of an item are in my bags (the bank not counted).
---@param itemID integer
---@return integer
function Api.BagCount(itemID)
    local getItemCount = (C_Item and C_Item.GetItemCount) or GetItemCount
    return tonumber(getItemCount and tryCall("GetItemCount", getItemCount, itemID, false)) or 0
end

------------------------------------------------------------------ recipe items (Offers)

-- Which windows are open right now. Set by Events.lua (bank, mail, guild bank and auction house contents are only
-- readable while their window is open); a location that is not open is not scanned and keeps its last known state.
---@type { bank: boolean, mail: boolean, gbank: boolean, auction: boolean, tradeskill: boolean }
Api.open = { bank = false, mail = false, gbank = false, auction = false, tradeskill = false }

-- class id, subclass id, icon of an item WITHOUT loading it (nil when the client does not know the id).
---@param itemID integer
---@return integer|nil classID
---@return integer|nil subclassID
---@return any icon
function Api.ItemClass(itemID)
    local getItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not getItemInfoInstant then return nil end
    local _, _, _, _, icon, classID, subclassID = tryCall("GetItemInfoInstant", getItemInfoInstant, itemID)
    if type(classID) == "number" then return classID, subclassID, icon end
    return nil
end

---@class ScanStatistics
---@field items integer items looked at
---@field recipes integer recipe items among them
---@field bound integer soulbound recipe items (not offered)
---@field unknownClass integer items the client could not classify yet

---@type ScanStatistics of the last ScanItems (for /ps offers)
Api.scanStatistics = { items = 0, recipes = 0, bound = 0, unknownClass = 0 }

-- A recipe item that can be handed to someone: class Recipe, not soulbound. Adds it to `countByItem`.
---@param countByItem table<integer, integer>
---@param itemID integer|nil
---@param itemCount any
---@param isBound any
local function addRecipeItem(countByItem, itemID, itemCount, isBound)
    local statistics = Api.scanStatistics
    if not itemID then return end
    statistics.items = statistics.items + 1
    local classID = Api.ItemClass(itemID)
    if classID == nil then statistics.unknownClass = statistics.unknownClass + 1 end
    if classID ~= addon.Offers.RECIPE_CLASS then return end
    statistics.recipes = statistics.recipes + 1
    if isBound then statistics.bound = statistics.bound + 1 return end
    countByItem[itemID] = (countByItem[itemID] or 0) + math.max(1, tonumber(itemCount) or 1)
end

---@param bagID integer
---@return integer
local function containerSlotCount(bagID)
    local getContainerNumSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    return getContainerNumSlots and (tryCall("GetContainerNumSlots", getContainerNumSlots, bagID) or 0) or 0
end

-- itemID, count, isBound for one container slot (modern C_Container table, or the legacy multi-value API)
---@param bagID integer
---@param slotIndex integer
---@return integer|nil itemID
---@return integer|nil itemCount
---@return boolean|nil isBound
local function containerItem(bagID, slotIndex)
    if C_Container and C_Container.GetContainerItemInfo then
        local slotInformation = tryCall("C_Container.GetContainerItemInfo", C_Container.GetContainerItemInfo, bagID, slotIndex)
        if type(slotInformation) == "table" then
            return slotInformation.itemID or itemIDOf(slotInformation.hyperlink), slotInformation.stackCount, slotInformation.isBound
        end
        return nil
    end
    if GetContainerItemInfo then
        local _, itemCount, _, _, _, _, link, _, _, itemID, isBound = tryCall("GetContainerItemInfo", GetContainerItemInfo, bagID, slotIndex)
        return itemID or itemIDOf(link), itemCount, isBound
    end
end

-- recipe items in these bags, or nil when none of them is readable
---@param bagIDs integer[]
---@return table<integer, integer>|nil
local function scanContainers(bagIDs)
    local countByItem, anyReadable = {}, false
    for _, bagID in ipairs(bagIDs) do
        local slotCount = containerSlotCount(bagID)
        if slotCount > 0 then anyReadable = true end
        for slotIndex = 1, slotCount do
            local itemID, itemCount, isBound = containerItem(bagID, slotIndex)
            addRecipeItem(countByItem, itemID, itemCount, isBound)
        end
    end
    return anyReadable and countByItem or nil
end

---@return table<integer, integer>|nil
local function scanMail()
    if not (GetInboxNumItems and GetInboxItem) then return nil end
    local countByItem = {}
    local mailCount = tryCall("GetInboxNumItems", GetInboxNumItems) or 0
    for mailIndex = 1, mailCount do
        for attachmentIndex = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
            local itemName, itemID, _, itemCount = tryCall("GetInboxItem", GetInboxItem, mailIndex, attachmentIndex)
            if itemName or itemID then
                local link = GetInboxItemLink and tryCall("GetInboxItemLink", GetInboxItemLink, mailIndex, attachmentIndex)
                -- mailed items are tradeable
                addRecipeItem(countByItem, itemIDOf(link) or (type(itemID) == "number" and itemID) or nil, itemCount, false)
            end
        end
    end
    return countByItem
end

---@return table<integer, integer>|nil countByItem
---@return string|nil location "gbank<tab>"
local function scanGuildBank()
    if not (GetCurrentGuildBankTab and GetGuildBankItemLink) then return nil end
    local tabIndex = tryCall("GetCurrentGuildBankTab", GetCurrentGuildBankTab)
    if not addon.Utility.SafeInteger(tabIndex, 1, 8) then return nil end
    local countByItem = {}
    for slotIndex = 1, (MAX_GUILDBANK_SLOTS_PER_TAB or 98) do
        local link = tryCall("GetGuildBankItemLink", GetGuildBankItemLink, tabIndex, slotIndex)
        if link then
            local _, itemCount = tryCall("GetGuildBankItemInfo", GetGuildBankItemInfo, tabIndex, slotIndex)
            addRecipeItem(countByItem, itemIDOf(link), itemCount, false)   -- the guild bank cannot hold soulbound items
        end
    end
    return countByItem, "gbank" .. tabIndex
end

-- own auctions: modern C_AuctionHouse, or the classic "owner" list
---@return table<integer, integer>|nil
local function scanAuctions()
    local countByItem = {}
    if C_AuctionHouse and C_AuctionHouse.GetNumOwnedAuctions then
        local auctionCount = tryCall("C_AuctionHouse.GetNumOwnedAuctions", C_AuctionHouse.GetNumOwnedAuctions) or 0
        for auctionIndex = 1, auctionCount do
            local auctionInformation = tryCall("C_AuctionHouse.GetOwnedAuctionInfo", C_AuctionHouse.GetOwnedAuctionInfo, auctionIndex)
            if type(auctionInformation) == "table" then
                local itemKey = auctionInformation.itemKey
                addRecipeItem(countByItem, (type(itemKey) == "table" and itemKey.itemID) or itemIDOf(auctionInformation.itemLink),
                    auctionInformation.quantity, false)
            end
        end
        return countByItem
    end
    if GetNumAuctionItems and GetAuctionItemLink then
        local auctionCount = tryCall("GetNumAuctionItems", GetNumAuctionItems, "owner") or 0
        for auctionIndex = 1, auctionCount do
            local link = tryCall("GetAuctionItemLink", GetAuctionItemLink, "owner", auctionIndex)
            local _, _, itemCount = tryCall("GetAuctionItemInfo", GetAuctionItemInfo, "owner", auctionIndex)
            addRecipeItem(countByItem, itemIDOf(link), itemCount, false)
        end
        return countByItem
    end
    return nil
end

-- Returns { [location] = { [itemID] = count } } for every location that can be read right now (see Offers.lua for the
-- keys). A location that cannot be read (window closed, API missing) is simply absent, so its old state is kept.
---@return table<string, table<integer, integer>>
function Api.ScanItems()
    local scans = {}
    Api.scanStatistics = { items = 0, recipes = 0, bound = 0, unknownClass = 0 }
    local bagSlotCount = NUM_BAG_SLOTS or 4
    local bagIDs = {}
    for bagID = 0, bagSlotCount do bagIDs[#bagIDs + 1] = bagID end
    scans.bag = scanContainers(bagIDs)
    if Api.open.bank then
        local bankBagIDs = { BANK_CONTAINER or -1 }
        for bagID = bagSlotCount + 1, bagSlotCount + (NUM_BANKBAGSLOTS or 7) do bankBagIDs[#bankBagIDs + 1] = bagID end
        scans.bank = scanContainers(bankBagIDs)
        scans.reagent = scanContainers({ REAGENTBANK_CONTAINER or -3 })
    end
    if Api.open.mail then scans.mail = scanMail() end
    if Api.open.gbank then
        local countByItem, location = scanGuildBank()
        if countByItem then scans[location] = countByItem end
    end
    if Api.open.auction then scans.auction = scanAuctions() end
    return scans
end

------------------------------------------------------------------ recipe items: own tooltip and loot lines (RecipeCheck)

---@class BagRecipeItem
---@field itemID integer
---@field bound boolean
---@field bag integer
---@field slot integer

-- Every recipe item in my bags, soulbound ones included (one entry per slot).
---@return BagRecipeItem[]
function Api.BagRecipeItems()
    local recipeItems = {}
    for bagID = 0, NUM_BAG_SLOTS or 4 do
        for slotIndex = 1, containerSlotCount(bagID) do
            local itemID, _, isBound = containerItem(bagID, slotIndex)
            if itemID and Api.ItemClass(itemID) == addon.Offers.RECIPE_CLASS then
                recipeItems[#recipeItems + 1] = { itemID = itemID, bound = isBound and true or false, bag = bagID, slot = slotIndex }
            end
        end
    end
    return recipeItems
end

-- The client's own format strings RecipeCheck reads tooltips and loot lines with (the MULTIPLE forms first: the
-- single form would also match "...x2." with a wrong link).
---@return RecipeCheckStrings
function Api.RecipeCheckStrings()
    local function present(...)
        local formats = {}
        for argumentIndex = 1, select("#", ...) do   -- not ipairs: a format this client lacks is a nil in the middle
            local formatString = select(argumentIndex, ...)
            if type(formatString) == "string" then formats[#formats + 1] = formatString end
        end
        return formats
    end
    return {
        minSkill = ITEM_MIN_SKILL, known = ITEM_SPELL_KNOWN, bindOnPickup = ITEM_BIND_ON_PICKUP,
        loot = {
            self = present(LOOT_ITEM_SELF_MULTIPLE, LOOT_ITEM_SELF),
            pushed = present(LOOT_ITEM_PUSHED_SELF_MULTIPLE, LOOT_ITEM_PUSHED_SELF),
            other = present(LOOT_ITEM_MULTIPLE, LOOT_ITEM),
        },
    }
end

---@param colorObject any
---@return number|nil, number|nil, number|nil
local function colorValues(colorObject)
    if type(colorObject) ~= "table" then return nil end
    if type(colorObject.GetRGB) == "function" then
        local ok, red, green, blue = pcall(colorObject.GetRGB, colorObject)
        if ok then return red, green, blue end
    end
    return colorObject.r, colorObject.g, colorObject.b
end

-- Tooltip lines of an item for THIS character with the left text colour ({ text, r, g, b }), or nil while the client has
-- not loaded the item (a load is requested; ask again later). Read on this client only; nothing of it is sent.
---@param itemID any
---@return TooltipLine[]|nil
function Api.ItemTooltipLinesWithColor(itemID)
    if type(itemID) ~= "number" then return nil end
    local getItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not getItemInfo or not tryCall("GetItemInfo", getItemInfo, itemID) then
        if C_Item and C_Item.RequestLoadItemDataByID then tryCall("C_Item.RequestLoadItemDataByID", C_Item.RequestLoadItemDataByID, itemID) end
        return nil
    end
    local tooltipLines = {}
    if C_TooltipInfo and C_TooltipInfo.GetItemByID then
        local tooltipData = tryCall("C_TooltipInfo.GetItemByID", C_TooltipInfo.GetItemByID, itemID)
        if type(tooltipData) == "table" and type(tooltipData.lines) == "table" then
            for _, tooltipLine in ipairs(tooltipData.lines) do
                if tooltipLine.leftText == nil and TooltipUtil and TooltipUtil.SurfaceArgs then pcall(TooltipUtil.SurfaceArgs, tooltipLine) end
                local red, green, blue = colorValues(tooltipLine.leftColor)
                tooltipLines[#tooltipLines + 1] = { text = tostring(tooltipLine.leftText or ""), r = red, g = green, b = blue }
            end
            if #tooltipLines > 0 then return tooltipLines end
        end
    end
    return scanTooltip("item:" .. itemID)
end

------------------------------------------------------------------ dungeon keys and raid attunements (Access)

-- Whether a quest is completed: true/false, or nil when the client offers no way to ask.
---@param questID integer
---@return boolean|nil
function Api.QuestDone(questID)
    local isQuestFlaggedCompleted = (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or IsQuestFlaggedCompleted
    if not isQuestFlaggedCompleted then return nil end
    local done = tryCall("IsQuestFlaggedCompleted", isQuestFlaggedCompleted, questID)
    if done == nil then return nil end
    return done and true or false
end

---@class AccessScanStatistics
---@field keyring boolean the client has a key ring container
---@field questApi boolean completed quests can be asked
---@field keys integer keys seen
---@field unknownClass integer items the client could not classify yet

---@type AccessScanStatistics of the last ScanAccess (for /ps access)
Api.accessStatistics = { keyring = false, questApi = false, keys = 0, unknownClass = 0 }

-- keys in these bags, or nil when none of them is readable
---@param bagIDs integer[]
---@return table<integer, true>|nil
local function scanKeyContainers(bagIDs)
    local statistics = Api.accessStatistics
    local heldKeys, anyReadable = {}, false
    for _, bagID in ipairs(bagIDs) do
        local slotCount = containerSlotCount(bagID)
        if slotCount > 0 then anyReadable = true end
        for slotIndex = 1, slotCount do
            local itemID = containerItem(bagID, slotIndex)
            if itemID then
                local classID = Api.ItemClass(itemID)
                if classID == nil then statistics.unknownClass = statistics.unknownClass + 1 end
                if addon.Access.IsKey(itemID, classID) and not heldKeys[itemID] then
                    heldKeys[itemID] = true
                    statistics.keys = statistics.keys + 1
                end
            end
        end
    end
    return anyReadable and heldKeys or nil
end

-- Keys by readable location (bags and key ring always, the bank while it is open) and the attunements that can be
-- judged on this client: held when a quest of it is completed or its item is held (also in a closed bank: the item count
-- includes it), known not held when the quests can be asked and none is done. Unknown attunements are left out.
---@return AccessScan
function Api.ScanAccess()
    Api.accessStatistics = { keyring = false, questApi = false, keys = 0, unknownClass = 0 }
    local keysByLocation = {}
    local bagIDs = {}
    for bagID = 0, NUM_BAG_SLOTS or 4 do bagIDs[#bagIDs + 1] = bagID end
    keysByLocation.bag = scanKeyContainers(bagIDs)
    if KEYRING_CONTAINER then
        keysByLocation.keyring = scanKeyContainers({ KEYRING_CONTAINER })
        Api.accessStatistics.keyring = keysByLocation.keyring ~= nil
    end
    if Api.open.bank then
        local bankBagIDs = { BANK_CONTAINER or -1 }
        local bagSlotCount = NUM_BAG_SLOTS or 4
        for bagID = bagSlotCount + 1, bagSlotCount + (NUM_BANKBAGSLOTS or 7) do bankBagIDs[#bankBagIDs + 1] = bagID end
        keysByLocation.bank = scanKeyContainers(bankBagIDs)
    end
    local attunements = {}
    for _, attunement in ipairs(addon.Access.ATTUNEMENTS) do
        local held, questAnswered = false, false
        for _, questID in ipairs(attunement.quests) do
            local done = Api.QuestDone(questID)
            if done ~= nil then questAnswered = true end
            if done then held = true end
        end
        if attunement.item and Api.ItemCount(attunement.item) > 0 then held = true end
        if held then attunements[attunement.key] = true elseif questAnswered then attunements[attunement.key] = false end
        if questAnswered then Api.accessStatistics.questApi = true end
    end
    return { keys = keysByLocation, att = attunements }
end

------------------------------------------------------------------ quest lines (QuestLines, QuestItems)

---@class QuestItemScanStatistics
---@field tracked integer items the shipped quest lines track
---@field held integer tracked items found in the read places
---@field bank boolean the bank was read

---@type QuestItemScanStatistics of the last ScanQuestItems (for /ps qitems)
Api.questItemStatistics = { tracked = 0, held = 0, bank = false }

-- counts of the tracked items in these bags, or nil when none of them is readable
---@param bagIDs integer[]
---@return table<integer, integer>|nil
local function scanTrackedContainers(bagIDs)
    local countByItem, anyReadable = {}, false
    for _, bagID in ipairs(bagIDs) do
        local slotCount = containerSlotCount(bagID)
        if slotCount > 0 then anyReadable = true end
        for slotIndex = 1, slotCount do
            local itemID, itemCount = containerItem(bagID, slotIndex)
            if itemID and addon.QuestLines.IsTracked(itemID) then
                countByItem[itemID] = (countByItem[itemID] or 0) + (tonumber(itemCount) or 1)
            end
        end
    end
    return anyReadable and countByItem or nil
end

-- Counts of the quest line items by readable place: bags always, the bank only while it is open (a place that cannot be
-- read is left out, so its last known counts stay).
---@return table<string, table<integer, integer>>
function Api.ScanQuestItems()
    local scan = {}
    local bagSlotCount = NUM_BAG_SLOTS or 4
    local bagIDs = {}
    for bagID = 0, bagSlotCount do bagIDs[#bagIDs + 1] = bagID end
    scan.bag = scanTrackedContainers(bagIDs)
    if Api.open.bank then
        local bankBagIDs = { BANK_CONTAINER or -1 }
        for bagID = bagSlotCount + 1, bagSlotCount + (NUM_BANKBAGSLOTS or 7) do bankBagIDs[#bankBagIDs + 1] = bagID end
        scan.bank = scanTrackedContainers(bankBagIDs)
    end
    local held = {}
    for _, counts in pairs(scan) do for itemID in pairs(counts) do held[itemID] = true end end
    Api.questItemStatistics = { tracked = addon.Utility.Count(addon.QuestLines.TrackedItems()), held = addon.Utility.Count(held),
        bank = scan.bank ~= nil }
    return scan
end

-- whether a quest is in my quest log, or nil when the client offers no way to ask
---@param questID integer
---@return boolean|nil
local function questInLog(questID)
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local logIndex = tryCall("C_QuestLog.GetLogIndexForQuestID", C_QuestLog.GetLogIndexForQuestID, questID)
        return type(logIndex) == "number" and logIndex > 0
    end
    if GetQuestLogIndexByID then
        local logIndex = tryCall("GetQuestLogIndexByID", GetQuestLogIndexByID, questID)
        return type(logIndex) == "number" and logIndex > 0
    end
    if GetNumQuestLogEntries and GetQuestLogTitle then
        local entryCount = tonumber(tryCall("GetNumQuestLogEntries", GetNumQuestLogEntries)) or 0
        for logIndex = 1, math.min(entryCount, 100) do
            local loggedID = select(8, tryCall("GetQuestLogTitle", GetQuestLogTitle, logIndex))
            if loggedID == questID then return true end
        end
        return false
    end
    return nil
end

-- "done" (completed), "log" (in my quest log), "open", or nil when the client can tell neither
---@param questID integer
---@return "done"|"log"|"open"|nil
function Api.QuestState(questID)
    local done = Api.QuestDone(questID)
    if done then return "done" end
    local inLog = questInLog(questID)
    if inLog then return "log" end
    if done == nil and inLog == nil then return nil end
    return "open"
end

-- a quest's name in this client's language, or nil while the client does not know it yet
---@param questID integer
---@return string|nil
function Api.QuestName(questID)
    if type(questID) ~= "number" then return nil end
    for _, callName in ipairs({ "GetTitleForQuestID", "GetQuestInfo" }) do
        local getTitle = C_QuestLog and C_QuestLog[callName]
        if getTitle then
            local title = tryCall("C_QuestLog." .. callName, getTitle, questID)
            if type(title) == "string" and title ~= "" then return title end
        end
    end
    local tooltipLines = scanTooltip("quest:" .. questID)
    local title = tooltipLines and tooltipLines[1] and tooltipLines[1].text
    return type(title) == "string" and title ~= "" and title or nil
end

-- my class token ("SHAMAN"), or nil
---@return string|nil
function Api.PlayerClass()
    if not UnitClass then return nil end
    local _, classToken = tryCall("UnitClass", UnitClass, "player")
    return type(classToken) == "string" and classToken or nil
end

-- my faction group ("Alliance", "Horde"), or nil
---@return string|nil
function Api.PlayerFaction()
    if not UnitFactionGroup then return nil end
    local factionGroup = tryCall("UnitFactionGroup", UnitFactionGroup, "player")
    return type(factionGroup) == "string" and factionGroup or nil
end

-- an area's (zone's) name in this client's language, or nil
---@param areaID any
---@return string|nil
function Api.AreaName(areaID)
    if type(areaID) ~= "number" or not (C_Map and C_Map.GetAreaInfo) then return nil end
    local areaName = tryCall("C_Map.GetAreaInfo", C_Map.GetAreaInfo, areaID)
    return type(areaName) == "string" and areaName ~= "" and areaName or nil
end

-- a creature's name in this client's language, or nil while the client has not seen it
---@param npcID any
---@return string|nil
function Api.CreatureName(npcID)
    if type(npcID) ~= "number" then return nil end
    local tooltipLines = scanTooltip(("unit:Creature-0-0-0-0-%d-0000000000"):format(npcID))
    local creatureName = tooltipLines and tooltipLines[1] and tooltipLines[1].text
    return type(creatureName) == "string" and creatureName ~= "" and creatureName or nil
end

------------------------------------------------------------------ faction standings (Reputation)

---@class FactionInformation
---@field name string|nil the faction's name in this client's language
---@field standing integer|nil 1 Hated .. 8 Exalted
---@field progress integer|nil progress inside the standing
---@field size integer|nil size of the standing

-- One faction as this client reports it, or nil when it cannot be asked. Classic GetFactionInfoByID first, the
-- C_Reputation table API of newer clients second.
---@param factionID integer
---@return FactionInformation|nil
local function factionInformation(factionID)
    if GetFactionInfoByID then
        local name, _, standing, barMinimum, barMaximum, barValue = tryCall("GetFactionInfoByID", GetFactionInfoByID, factionID)
        if type(standing) == "number" and type(barMinimum) == "number" and type(barMaximum) == "number" and type(barValue) == "number" then
            return { name = name, standing = standing, progress = barValue - barMinimum, size = barMaximum - barMinimum }
        end
        if type(name) == "string" then return { name = name } end
    end
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local factionData = tryCall("C_Reputation.GetFactionDataByID", C_Reputation.GetFactionDataByID, factionID)
        if type(factionData) == "table" then
            local low, high, current = factionData.currentReactionThreshold, factionData.nextReactionThreshold, factionData.currentStanding
            if type(factionData.reaction) == "number" and type(low) == "number" and type(high) == "number" and type(current) == "number" then
                return { name = factionData.name, standing = factionData.reaction, progress = current - low, size = high - low }
            end
            return { name = factionData.name }
        end
    end
    return nil
end

-- the faction ids in the player's reputation list as it is shown (children of collapsed headers are not listed)
---@return table<integer, true>
local function listedFactionIDs()
    local factionIDs = {}
    local numberOfFactions = (C_Reputation and C_Reputation.GetNumFactions) or GetNumFactions
    local count = tonumber(tryCall("GetNumFactions", numberOfFactions)) or 0
    for factionIndex = 1, math.min(count, 500) do
        local factionID
        if GetFactionInfo then
            factionID = select(14, tryCall("GetFactionInfo", GetFactionInfo, factionIndex))
        elseif C_Reputation and C_Reputation.GetFactionDataByIndex then
            local factionData = tryCall("C_Reputation.GetFactionDataByIndex", C_Reputation.GetFactionDataByIndex, factionIndex)
            factionID = type(factionData) == "table" and factionData.factionID or nil
        end
        if type(factionID) == "number" then factionIDs[factionID] = true end
    end
    return factionIDs
end

---@class ReputationScanStatistics
---@field api boolean the client answers faction questions
---@field listed integer factions in the shown reputation list
---@field met integer listed factions (FactionHints) the character has met

---@type ReputationScanStatistics of the last ScanReputation (for /ps rep)
Api.reputationStatistics = { api = false, listed = 0, met = 0 }

-- My standing with every faction of FactionHints.FACTIONS I have met, or nil when the client cannot be asked (the record
-- then stays as it is). Factions of the other side are skipped. A faction counts as met when it is in my reputation list,
-- or when its standing is not an untouched default (Neutral or Hated with no progress), which also finds factions under a
-- collapsed header.
---@return table<integer, FactionStanding>|nil
function Api.ScanReputation()
    local statistics = { api = false, listed = 0, met = 0 }
    Api.reputationStatistics = statistics
    local listed = listedFactionIDs()
    statistics.listed = addon.Utility.Count(listed)
    local mySide = UnitFactionGroup and tryCall("UnitFactionGroup", UnitFactionGroup, "player")
    local standings = {}
    for _, faction in ipairs(addon.FactionHints.FACTIONS) do
        local otherSide = faction.side ~= nil and type(mySide) == "string" and faction.side ~= mySide
        local information = not otherSide and factionInformation(faction.id)
        if information and information.standing then
            statistics.api = true
            local untouched = (information.standing == 4 or information.standing == 1) and information.progress == 0
            if listed[faction.id] or not untouched then
                standings[faction.id] = { s = information.standing, v = information.progress, m = information.size }
                statistics.met = statistics.met + 1
            end
        end
    end
    if not statistics.api then return nil end
    return standings
end

-- the faction's name in this client's language, or nil
---@param factionID integer
---@return string|nil
function Api.FactionName(factionID)
    local information = factionInformation(factionID)
    local name = information and information.name
    if type(name) == "string" and name ~= "" then return name end
    return nil
end

-- the game's own label of a standing ("Honored", "Wohlwollend"), or nil
---@param standing integer
---@return string|nil
function Api.StandingLabel(standing)
    local label = _G["FACTION_STANDING_LABEL" .. tostring(standing)]
    if type(label) == "string" and label ~= "" then return label end
    return nil
end

------------------------------------------------------------------ craft cooldowns (CraftCooldowns)

-- Right after login the game answers "no cooldown" for every spell until its cooldown data has arrived. A "ready" read
-- from a spell is only believed once Events has seen the first SPELL_UPDATE_COOLDOWN (or enough time has passed);
-- before that, a stored cooling value must not be replaced by a false "ready". Readings that show a cooldown are always
-- believed.
Api.cooldownState = { trusted = false }

-- a cooldown shorter than this is the global cooldown, not the craft's
local GLOBAL_COOLDOWN_SECONDS = 2

-- seconds left from a (start, duration) pair in GetTime() terms; 0 = no cooldown, nil = the values are unusable
---@param start any
---@param duration any
---@return number|nil
local function secondsLeft(start, duration)
    if type(start) ~= "number" or type(duration) ~= "number" or not GetTime then return nil end
    if start <= 0 or duration <= GLOBAL_COOLDOWN_SECONDS then return 0 end
    local remaining = start + duration - GetTime()
    if remaining <= 0 then return 0 end
    return math.min(remaining, duration)   -- a start time after "now" (clock wrap on long uptimes) still ends within duration
end

-- the cooldown of a spell I know: seconds left, or nil when the client gives no usable answer
---@param spellID integer
---@return number|nil
local function spellSecondsLeft(spellID)
    if C_Spell and C_Spell.GetSpellCooldown then
        local information = tryCall("C_Spell.GetSpellCooldown", C_Spell.GetSpellCooldown, spellID)
        if type(information) == "table" then return secondsLeft(information.startTime, information.duration) end
    end
    if GetSpellCooldown then
        local start, duration = tryCall("GetSpellCooldown", GetSpellCooldown, spellID)
        return secondsLeft(start, duration)
    end
    return nil
end

---@param itemID integer
---@return number|nil
local function itemSecondsLeft(itemID)
    local getItemCooldown = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
    if not getItemCooldown then return nil end
    local start, duration = tryCall("GetItemCooldown", getItemCooldown, itemID)
    return secondsLeft(start, duration)
end

-- the open profession window's own cooldown for a recipe (nil: window closed, recipe not in it, or no answer)
---@param recipeID integer
---@return number|nil
local function tradeSkillSecondsLeft(recipeID)
    if not Api.open.tradeskill or Api.OpenWindowIsForeign() then return nil end
    if C_TradeSkillUI and C_TradeSkillUI.GetRecipeCooldown then
        local information = C_TradeSkillUI.GetRecipeInfo and tryCall("C_TradeSkillUI.GetRecipeInfo", C_TradeSkillUI.GetRecipeInfo, recipeID)
        if type(information) ~= "table" or not information.learned then return nil end
        local cooldown = tryCall("C_TradeSkillUI.GetRecipeCooldown", C_TradeSkillUI.GetRecipeCooldown, recipeID)
        if type(cooldown) == "number" then return math.max(cooldown, 0) end
        return 0   -- learned, in the open window, and the window reports no cooldown
    end
    if GetNumTradeSkills and GetTradeSkillCooldown and GetTradeSkillRecipeLink then
        for skillIndex = 1, (tryCall("GetNumTradeSkills", GetNumTradeSkills) or 0) do
            local link = tryCall("GetTradeSkillRecipeLink", GetTradeSkillRecipeLink, skillIndex)
            if type(link) == "string" and tonumber(link:match("|H%a+:(%d+)")) == recipeID then
                local cooldown = tryCall("GetTradeSkillCooldown", GetTradeSkillCooldown, skillIndex)
                return type(cooldown) == "number" and math.max(cooldown, 0) or 0
            end
        end
    end
    return nil
end

---@param spellID integer
---@return boolean
local function knowsSpell(spellID)
    if IsPlayerSpell and tryCall("IsPlayerSpell", IsPlayerSpell, spellID) then return true end
    if IsSpellKnown and tryCall("IsSpellKnown", IsSpellKnown, spellID) then return true end
    return false
end

---@class CraftCooldownProbe
---@field known boolean
---@field byRecipes boolean I know a recipe of the group (my stored recipes)
---@field bySpell boolean the client says I know one of its spells
---@field itemCount? integer
---@field spell? number seconds left from the spell cooldown
---@field trade? number seconds left from the open profession window
---@field item? number seconds left from the item cooldown
---@field reading? CooldownReading what was taken

-- My craft cooldowns as the game reports them right now.
-- Returns known (group key -> true for each group I can do), readings (group key -> CooldownReading for the groups the
-- game gave a believable answer for) and the raw values per group for /ps cd.
---@return table<string, boolean> known
---@return table<string, CooldownReading> readings
---@return table<string, CraftCooldownProbe> probes
function Api.ReadCraftCooldowns()
    local CraftCooldowns = addon.CraftCooldowns
    local myName = addon.Utility.Me()
    local myRecord = myName and addon.Store.db and addon.Store.db.chars[myName]
    local byRecipes = CraftCooldowns.GroupsOfCharacter(myRecord)
    local known, readings, probes = {}, {}, {}
    for _, group in ipairs(CraftCooldowns.GROUPS) do
        local probe = { byRecipes = byRecipes[group.key] == true, bySpell = false }
        probes[group.key] = probe
        for _, recipeID in ipairs(group.recipes) do
            if knowsSpell(recipeID) then probe.bySpell = true end
            local tradeLeft = tradeSkillSecondsLeft(recipeID)
            if tradeLeft then probe.trade = math.max(probe.trade or 0, tradeLeft) end
            if probe.byRecipes or knowsSpell(recipeID) then
                local spellLeft = spellSecondsLeft(recipeID)
                if spellLeft then probe.spell = math.max(probe.spell or 0, spellLeft) end
            end
        end
        if group.item then
            probe.itemCount = Api.ItemCount(group.item)
            if probe.itemCount > 0 then probe.item = itemSecondsLeft(group.item) end
        end
        probe.known = probe.byRecipes or probe.bySpell or (probe.itemCount or 0) > 0 or probe.trade ~= nil
        if probe.known then
            known[group.key] = true
            -- the profession window is the most direct answer; then the spell, then the item
            local remaining, source = probe.trade, "trade"
            if remaining == nil then remaining, source = probe.spell, "spell" end
            if remaining == nil then remaining, source = probe.item, "item" end
            local believable = remaining ~= nil and (remaining > 0 or source == "trade" or Api.cooldownState.trusted)
            if believable then
                probe.reading = { remaining = remaining, source = source }
                readings[group.key] = probe.reading
            end
        end
    end
    return known, readings, probes
end

---@class CooldownRecipeProbe
---@field recipeID integer
---@field name string|nil
---@field cooldown number seconds left (0 = ready)

-- Every learned recipe of the OPEN profession window that has a cooldown (running or not, as far as the client says),
-- so /ps cd can show the real recipe ids on this client. Empty when no window is open or the API is missing.
---@return CooldownRecipeProbe[]
function Api.OpenWindowCooldownRecipes()
    local found = {}
    if not Api.open.tradeskill or Api.OpenWindowIsForeign() then return found end
    if C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeCooldown then
        for _, recipeID in ipairs(tryCall("C_TradeSkillUI.GetAllRecipeIDs", C_TradeSkillUI.GetAllRecipeIDs) or {}) do
            local information = tryCall("C_TradeSkillUI.GetRecipeInfo", C_TradeSkillUI.GetRecipeInfo, recipeID)
            if type(information) == "table" and information.learned then
                local cooldown, isDayCooldown, charges, maximumCharges =
                    tryCall("C_TradeSkillUI.GetRecipeCooldown", C_TradeSkillUI.GetRecipeCooldown, recipeID)
                if type(cooldown) == "number" or isDayCooldown or (type(maximumCharges) == "number" and maximumCharges > 0)
                    or addon.CraftCooldowns.GroupOfRecipe(recipeID) then
                    found[#found + 1] = { recipeID = recipeID, name = information.name, cooldown = tonumber(cooldown) or 0,
                        charges = charges, dayCooldown = isDayCooldown }
                end
            end
        end
    elseif GetNumTradeSkills and GetTradeSkillCooldown then
        for skillIndex = 1, (tryCall("GetNumTradeSkills", GetNumTradeSkills) or 0) do
            local cooldown = tryCall("GetTradeSkillCooldown", GetTradeSkillCooldown, skillIndex)
            local link = GetTradeSkillRecipeLink and tryCall("GetTradeSkillRecipeLink", GetTradeSkillRecipeLink, skillIndex)
            local recipeID = type(link) == "string" and tonumber(link:match("|H%a+:(%d+)"))
            if recipeID and (type(cooldown) == "number" or addon.CraftCooldowns.GroupOfRecipe(recipeID)) then
                found[#found + 1] = { recipeID = recipeID, name = (tryCall("GetTradeSkillInfo", GetTradeSkillInfo, skillIndex)),
                    cooldown = tonumber(cooldown) or 0 }
            end
        end
    end
    return found
end

-- The chat link for a timegated craft, built by THIS client: the recipe's link for a one-recipe group, else (and as the
-- fallback) the crafted item's link; nil when neither is available yet.
---@param group CraftCooldownGroup
---@return string|nil
function Api.CraftLink(group)
    if #group.recipes == 1 then
        local link = Api.RecipeLink(group.recipes[1], group.produces)
        if link then return link end
    end
    return Api.ItemLink(group.produces)
end

------------------------------------------------------------------ craft and whisper from lists

---@param text any
---@return boolean
local function isHyperlink(text)
    return type(text) == "string" and text:find("|H", 1, true) ~= nil and text:find("|h", 1, true) ~= nil
end

-- A chat link for a recipe, built by THIS client: my own recipe link while the client knows it, else the crafted item's
-- link (needs the item cached; a load is requested), else nil (the caller falls back to plain "[Name]").
---@param recipeID integer
---@param producedItemID integer|nil
---@return string|nil
function Api.RecipeLink(recipeID, producedItemID)
    if C_TradeSkillUI and C_TradeSkillUI.GetRecipeLink then
        local link = tryCall("C_TradeSkillUI.GetRecipeLink", C_TradeSkillUI.GetRecipeLink, recipeID)
        if isHyperlink(link) then return link end
    end
    return Api.ItemLink(producedItemID)
end

---@param itemID any
---@return string|nil
function Api.ItemLink(itemID)
    if type(itemID) ~= "number" then return nil end
    local getItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local _, link = tryCall("GetItemInfo", getItemInfo, itemID)
    if isHyperlink(link) then return link end
    if C_Item and C_Item.RequestLoadItemDataByID then tryCall("C_Item.RequestLoadItemDataByID", C_Item.RequestLoadItemDataByID, itemID) end
    return nil
end

------------------------------------------------------------------ modified clicks (chat link, auction search, dressing room, /who)

-- The modifiers of the click being handled: the player's own "chat link" and "dressing room" modifier settings
-- (Shift and Ctrl by default), read through IsModifiedClick like the client's own windows do.
---@return boolean chatLink, boolean dressUp
function Api.ClickModifiers()
    if type(IsModifiedClick) == "function" then
        return tryCall("IsModifiedClick", IsModifiedClick, "CHATLINK") and true or false,
            tryCall("IsModifiedClick", IsModifiedClick, "DRESSUP") and true or false
    end
    return (IsShiftKeyDown and IsShiftKeyDown()) and true or false, (IsControlKeyDown and IsControlKeyDown()) and true or false
end

---@return table|nil editBox the chat edit box that has the focus
function Api.ActiveChatBox()
    return tryCall("ChatEdit_GetActiveWindow", ChatEdit_GetActiveWindow)
end

-- Puts text (a link or a name) into the focused chat box. False when no chat box has the focus.
---@param text string
---@return boolean
function Api.InsertIntoChat(text)
    if type(text) ~= "string" or text == "" then return false end
    local editBox = Api.ActiveChatBox()
    if not editBox then return false end
    if type(ChatEdit_InsertLink) == "function" and tryCall("ChatEdit_InsertLink", ChatEdit_InsertLink, text) then return true end
    if editBox.Insert then return tryCall("EditBox:Insert", editBox.Insert, editBox, text) ~= false end
    return false
end

-- The shown Auction House search box as a setter (nil when the Auction House is closed or on another tab): the
-- classic browse box (BrowseName) or the modern search bar.
---@return fun(text: string)|nil
local function auctionSearchSetter()
    local browseName = _G.BrowseName
    if type(browseName) == "table" and browseName.IsVisible and browseName:IsVisible() and browseName.SetText then
        return function(text)
            browseName:SetText(text)
            if browseName.SetFocus then browseName:SetFocus() end
        end
    end
    local auctionHouse = _G.AuctionHouseFrame
    local searchBar = type(auctionHouse) == "table" and auctionHouse.SearchBar
    if type(searchBar) == "table" and searchBar.IsVisible and searchBar:IsVisible() then
        if searchBar.SetSearchText then return function(text) searchBar:SetSearchText(text) end end
        local searchBox = searchBar.SearchBox
        if type(searchBox) == "table" and searchBox.SetText then return function(text) searchBox:SetText(text) end end
    end
    return nil
end

---@return boolean
function Api.AuctionSearchShown() return auctionSearchSetter() ~= nil end

-- Fills the Auction House search box with a plain name (the player presses Search). False when it is not shown.
---@param text string
---@return boolean
function Api.FillAuctionSearch(text)
    local setter = auctionSearchSetter()
    if not setter or type(text) ~= "string" or text == "" then return false end
    local ok, errorMessage = pcall(setter, text)
    if not ok then addon.Log.Debug("api.call", "filling the auction search box failed", { error = tostring(errorMessage) }) end
    return ok
end

---@param itemID any
---@return boolean
function Api.IsEquippable(itemID)
    if type(itemID) ~= "number" then return false end
    local isEquippable = (C_Item and C_Item.IsEquippableItem) or IsEquippableItem
    if type(isEquippable) == "function" then return tryCall("IsEquippableItem", isEquippable, itemID) and true or false end
    local getItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local _, _, _, equipLocation = tryCall("GetItemInfoInstant", getItemInfoInstant, itemID)
    return type(equipLocation) == "string" and equipLocation ~= "" and equipLocation ~= "INVTYPE_NON_EQUIP_IGNORE"
end

-- Opens the Dressing Room with the item (its link, else "item:<id>").
---@param itemID integer
---@return boolean
function Api.DressUp(itemID)
    if type(itemID) ~= "number" then return false end
    local link = Api.ItemLink(itemID) or ("item:" .. itemID)
    if type(DressUpItemLink) ~= "function" then return false end
    local ok, errorMessage = pcall(DressUpItemLink, link)
    if not ok then addon.Log.Debug("api.call", "a client function raised an error", { call = "DressUpItemLink", error = tostring(errorMessage) }) end
    return ok
end

-- Sends a /who query (the exact-name text from ClickAction.WhoQuery).
---@param query string
---@return boolean
function Api.SendWho(query)
    if type(query) ~= "string" or query == "" then return false end
    if C_FriendList and type(C_FriendList.SendWho) == "function" then
        local origin = Enum and Enum.SocialWhoOrigin and Enum.SocialWhoOrigin.Chat
        local ok = pcall(C_FriendList.SendWho, query, origin)
        if ok then return true end
    end
    if type(SendWho) == "function" then return pcall(SendWho, query) end
    return false
end

-- Name of the profession whose window is open (nil when none). Same client, so it equals the spellbook name.
---@return string|nil
function Api.OpenProfessionName()
    if not Api.open.tradeskill then return nil end
    if C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo then
        local baseInformation = tryCall("C_TradeSkillUI.GetBaseProfessionInfo", C_TradeSkillUI.GetBaseProfessionInfo)
        if type(baseInformation) == "table" and baseInformation.professionName then return baseInformation.professionName end
    end
    if C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillLine then
        local _, lineName = tryCall("C_TradeSkillUI.GetTradeSkillLine", C_TradeSkillUI.GetTradeSkillLine)
        if type(lineName) == "string" then return lineName end
    end
    if GetTradeSkillLine then
        local lineName = tryCall("GetTradeSkillLine", GetTradeSkillLine)
        if type(lineName) == "string" then return lineName end
    end
    return nil
end

-- Select a recipe in the open profession window (so the game's own Create button crafts it). true when the call (or the
-- filter fallback) raised no error; false when it failed or no API was there.
---@param recipeID integer
---@return boolean
function Api.SelectRecipe(recipeID)
    if C_TradeSkillUI and C_TradeSkillUI.OpenRecipe then
        local ok, errorMessage = pcall(C_TradeSkillUI.OpenRecipe, recipeID)
        if not ok then
            addon.Log.Error("api.selectRecipe", "selecting the recipe in the profession window failed",
                { recipeID = recipeID, error = tostring(errorMessage) })
        end
        return ok
    end
    if C_TradeSkillUI and C_TradeSkillUI.SetRecipeItemNameFilter then   -- fallback: filter the list down to it
        local catalogEntry = addon.Store.GetRecipe(recipeID)
        if catalogEntry and catalogEntry.name then
            local ok, errorMessage = pcall(C_TradeSkillUI.SetRecipeItemNameFilter, catalogEntry.name)
            if not ok then
                addon.Log.Error("api.selectRecipe", "filtering the profession window to the recipe failed",
                    { recipeID = recipeID, error = tostring(errorMessage) })
            end
            return ok
        end
    end
    return false
end

-- Craft `quantity` of recipeID in the open profession window (must run from a hardware click). true if the call raised
-- no error; a call the client blocks still "succeeds" here (see docs/api-findings.md), so the UI keeps the recipe selected.
---@param recipeID integer
---@param quantity integer
---@return boolean ok
---@return any errorMessage
function Api.CraftRecipe(recipeID, quantity)
    if not (C_TradeSkillUI and C_TradeSkillUI.CraftRecipe) then return false, "no CraftRecipe" end
    local ok, errorMessage = pcall(C_TradeSkillUI.CraftRecipe, recipeID, quantity)
    if not ok then
        addon.Log.Error("api.craftRecipe", "the craft call raised an error", { recipeID = recipeID, quantity = quantity,
            error = tostring(errorMessage) })
    end
    return ok, errorMessage
end

-- Is a profession window of mine open that lists recipeID? (the window's own recipe list, so no name compare is needed)
-- The open flag comes from TRADE_SKILL_SHOW/CLOSE; the default frames are also checked (window open before a /reload).
---@param recipeID integer
---@return boolean
function Api.OpenWindowHasRecipe(recipeID)
    local windowShown = Api.open.tradeskill
    for _, frameName in ipairs({ "ProfessionsFrame", "TradeSkillFrame" }) do
        local professionFrame = _G[frameName]
        if professionFrame and professionFrame.IsShown and professionFrame:IsShown() then windowShown = true end
    end
    if not windowShown or not (C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs) or Api.OpenWindowIsForeign() then return false end
    local recipeIDs = tryCall("C_TradeSkillUI.GetAllRecipeIDs", C_TradeSkillUI.GetAllRecipeIDs)
    if type(recipeIDs) ~= "table" then return false end
    for _, listedRecipeID in ipairs(recipeIDs) do if listedRecipeID == recipeID then return true end end
    return false
end


------------------------------------------------------------------ recipe discovery (Core/Game/RecipeIndexScan.lua, Discovery.lua)

-- "1.60.1.70938": the client version and build; the recipe index is read again when it changes
---@return string
function Api.ClientBuild()
    if not GetBuildInfo then return "unknown" end
    local version, build = GetBuildInfo()
    return tostring(version) .. "." .. tostring(build)
end

-- One recipe id read from the client without a profession window: nil when the id is no craftable profession recipe
-- (GetRecipeInfo answers for every spell id; a skill line and a crafted item or reagents make it a recipe).
---@param recipeID integer
---@return RecipeIndexEntry|nil
function Api.ReadRecipeByID(recipeID)
    local tradeSkill = C_TradeSkillUI
    local information = tradeSkill.GetRecipeInfo(recipeID)
    if type(information) ~= "table" or type(information.name) ~= "string" or information.name == "" then return nil end
    local skillLineID = tradeSkill.GetTradeSkillLineForRecipe and tradeSkill.GetTradeSkillLineForRecipe(recipeID)
    if type(skillLineID) ~= "number" then return nil end
    local schematic = tradeSkill.GetRecipeSchematic and tradeSkill.GetRecipeSchematic(recipeID, false)
    if type(schematic) ~= "table" then return nil end
    local reagents = {}
    for _, reagentSlot in ipairs(schematic.reagentSlotSchematics or {}) do
        local firstReagent = reagentSlot.reagents and reagentSlot.reagents[1]
        if firstReagent and firstReagent.itemID and (reagentSlot.quantityRequired or 0) > 0 then
            reagents[#reagents + 1] = firstReagent.itemID
            reagents[#reagents + 1] = reagentSlot.quantityRequired
        end
    end
    local craftedItemID = schematic.outputItemID
    if type(craftedItemID) ~= "number" or craftedItemID <= 0 then craftedItemID = nil end
    if not craftedItemID and #reagents == 0 then return nil end
    return { n = information.name, s = skillLineID, o = craftedItemID, g = #reagents > 0 and reagents or nil, i = information.icon }
end

-- Whether the recipe id walk can run on this client.
---@return boolean
function Api.CanReadRecipesByID()
    return type(C_TradeSkillUI) == "table" and type(C_TradeSkillUI.GetRecipeInfo) == "function"
        and type(C_TradeSkillUI.GetTradeSkillLineForRecipe) == "function" and type(C_TradeSkillUI.GetRecipeSchematic) == "function"
end

-- Where the player stands: map id and position in percent (one decimal); nils when the client cannot say.
---@return integer|nil mapID
---@return number|nil x
---@return number|nil y
function Api.PlayerPlace()
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local mapID = tryCall("C_Map.GetBestMapForUnit", C_Map.GetBestMapForUnit, "player")
    if type(mapID) ~= "number" then return nil end
    local position = C_Map.GetPlayerMapPosition and tryCall("C_Map.GetPlayerMapPosition", C_Map.GetPlayerMapPosition, mapID, "player")
    if type(position) ~= "table" then return mapID end
    local x, y = position.x, position.y
    if type(position.GetXY) == "function" then x, y = position:GetXY() end
    if type(x) ~= "number" or type(y) ~= "number" then return mapID end
    return mapID, math.floor(x * 1000 + 0.5) / 10, math.floor(y * 1000 + 0.5) / 10
end

-- inside an instance unit GUIDs and names can be secret: matching, comparing or storing one raises an error
---@param value any
---@return boolean
local function readable(value)
    if type(value) ~= "string" then return false end
    local isSecretValue = rawget(_G, "issecretvalue")
    return not (isSecretValue and isSecretValue(value))
end

---@class LootedRecipeItem
---@field itemID integer
---@field from "c"|"o"|"f" creature, object or fishing
---@field fromID integer creature or object id, 0 for fishing
---@field name string|nil the creature's name when it is the target or under the mouse

-- The recipe items in the open loot window and where each comes from (GetLootSourceInfo's GUID: a creature or an object;
-- fishing loot has none). Loot without such a source (a container from the bags, mail) gives nothing.
---@return LootedRecipeItem[]
function Api.LootRecipeItems()
    local looted = {}
    if type(GetNumLootItems) ~= "function" or type(GetLootSlotLink) ~= "function" then return looted end
    local fishing = type(IsFishingLoot) == "function" and tryCall("IsFishingLoot", IsFishingLoot) == true
    for slot = 1, math.min(tryCall("GetNumLootItems", GetNumLootItems) or 0, 50) do
        local link = tryCall("GetLootSlotLink", GetLootSlotLink, slot)
        local itemID = type(link) == "string" and tonumber(link:match("item:(%d+)"))
        if itemID and Api.ItemClass(itemID) == addon.Offers.RECIPE_CLASS then
            local guid = type(GetLootSourceInfo) == "function" and tryCall("GetLootSourceInfo", GetLootSourceInfo, slot)
            local from, fromID
            if readable(guid) then
                local unitType, idText = guid:match("^(%a+)%-[^-]+%-[^-]+%-[^-]+%-[^-]+%-(%d+)")
                if unitType == "Creature" then from = "c" elseif unitType == "GameObject" then from = "o" end
                fromID = tonumber(idText)
            end
            if not from and fishing then from, fromID = "f", 0 end
            if from and fromID then
                local name
                for _, unit in ipairs({ "target", "mouseover" }) do
                    local unitGuid = from == "c" and UnitGUID and UnitGUID(unit)
                    if readable(unitGuid) and unitGuid == guid then
                        local unitName = UnitName and UnitName(unit)
                        name = readable(unitName) and unitName or nil
                        break
                    end
                end
                looted[#looted + 1] = { itemID = itemID, from = from, fromID = fromID, name = name }
            end
        end
    end
    return looted
end

---@class LootPlaceReading
---@field instanceID? integer the instance map id inside a dungeon or raid
---@field instanceName? string its name as this client shows it
---@field mapID? integer outside: the player's uiMap
---@field x? number outside: position on that map in percent
---@field y? number

-- Where the player stands at a loot: inside an instance its id (GetInstanceInfo, 8th value); outside the uiMap and the
-- position. Values the client does not tell stay nil.
---@return LootPlaceReading
function Api.LootPlace()
    local place = {}
    if type(GetInstanceInfo) == "function" then
        local ok, instanceName, kind, _, _, _, _, _, instanceID = pcall(GetInstanceInfo)
        if ok and type(kind) == "string" and kind ~= "none" and kind ~= "" and type(instanceID) == "number" and instanceID > 0 then
            place.instanceID = instanceID
            place.instanceName = type(instanceName) == "string" and instanceName or nil
            return place
        end
    end
    place.mapID, place.x, place.y = Api.PlayerPlace()
    return place
end

---@class LootSlotReading
---@field itemID integer
---@field quality integer|nil
---@field npcID integer|nil the creature the slot comes from, when the client tells it
---@field container boolean the loot comes from an item opened in the bags (its place is not where it drops)

-- The items in the open loot window with their quality and source (GetLootSourceInfo's GUID).
---@return LootSlotReading[]
function Api.LootSlots()
    local slots = {}
    if type(GetNumLootItems) ~= "function" or type(GetLootSlotLink) ~= "function" then return slots end
    for slot = 1, math.min(tryCall("GetNumLootItems", GetNumLootItems) or 0, 50) do
        local link = tryCall("GetLootSlotLink", GetLootSlotLink, slot)
        local itemID = type(link) == "string" and tonumber(link:match("item:(%d+)"))
        if itemID then
            local quality
            if type(GetLootSlotInfo) == "function" then
                local _, _, _, _, slotQuality = tryCall("GetLootSlotInfo", GetLootSlotInfo, slot)
                if type(slotQuality) == "number" then quality = slotQuality end
            end
            quality = quality or addon.ItemSources.QualityFromLink(link)
            local guid = type(GetLootSourceInfo) == "function" and tryCall("GetLootSourceInfo", GetLootSourceInfo, slot)
            local unitType, idText
            if readable(guid) then unitType, idText = guid:match("^(%a+)%-[^-]+%-[^-]+%-[^-]+%-[^-]+%-(%d+)") end
            if readable(guid) and not unitType then unitType = guid:match("^(%a+)%-") end
            slots[#slots + 1] = { itemID = itemID, quality = quality,
                npcID = unitType == "Creature" and tonumber(idText) or nil, container = unitType == "Item" }
        end
    end
    return slots
end

-- An item's quality (0 poor .. 5 legendary), or nil while the item data is not loaded.
---@param itemID integer
---@return integer|nil
function Api.ItemQuality(itemID)
    if type(itemID) ~= "number" then return nil end
    if C_Item and C_Item.GetItemQualityByID then
        local quality = tryCall("C_Item.GetItemQualityByID", C_Item.GetItemQualityByID, itemID)
        if type(quality) == "number" then return quality end
    end
    local getItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not getItemInfo then return nil end
    local _, _, quality = tryCall("GetItemInfo", getItemInfo, itemID)
    return type(quality) == "number" and quality or nil
end

-- An instance's name by its instance map id (GetRealZoneText takes one on recent clients), or nil.
---@param instanceID integer
---@return string|nil
function Api.InstanceName(instanceID)
    if type(instanceID) ~= "number" or type(GetRealZoneText) ~= "function" then return nil end
    local name = tryCall("GetRealZoneText", GetRealZoneText, instanceID)
    return type(name) == "string" and name ~= "" and name or nil
end

-- The npc the player talks to (trainer, vendor): its id from the unit GUID and its name as this client shows it.
---@return integer|nil npcID
---@return string|nil name
function Api.TalkingNpc()
    local guid = UnitGUID and UnitGUID("npc")
    if not readable(guid) then return nil end
    local npcID = tonumber(guid:match("^Creature%-[^-]+%-[^-]+%-[^-]+%-[^-]+%-(%d+)"))
    local name = UnitName and UnitName("npc")
    return npcID, readable(name) and name or nil
end

-- the item id in an item link, or nil
---@param link any
---@return integer|nil
local function itemIDOfLink(link)
    return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

-- The items of one list of the open quest frame ("required", "reward" or "choice"), or nil when a link is not loaded
-- yet or the count cannot be read: a partial list would look like a difference.
---@param listName "required"|"reward"|"choice"
---@param countFunction function|nil
---@param withCounts boolean
---@return table|nil
local function questFrameItems(listName, countFunction, withCounts)
    if not countFunction or not GetQuestItemLink then return nil end
    local count = tonumber(tryCall(listName, countFunction))
    if not count or count < 0 then return nil end
    local items = {}
    for index = 1, math.min(count, 50) do
        local itemID = itemIDOfLink(tryCall("GetQuestItemLink", GetQuestItemLink, listName, index))
        if not itemID then return nil end
        if withCounts then
            local itemCount = GetQuestItemInfo and select(3, tryCall("GetQuestItemInfo", GetQuestItemInfo, listName, index))
            itemCount = tonumber(itemCount)
            if not itemCount or itemCount < 1 then return nil end
            items[#items + 1] = { itemID, itemCount }
        else
            items[#items + 1] = itemID
        end
    end
    return items
end

-- Who the open quest frame belongs to: { npc = id } or { object = id } from the quest unit's GUID; nil for a quest
-- offered by an item (the unit is the player then, or missing) and for a GUID the client hides.
---@return table|nil
local function questGiverUnit()
    if not UnitGUID then return nil end
    for _, unit in ipairs({ "questnpc", "npc" }) do
        local guid = UnitGUID(unit)
        if readable(guid) then
            local kind, unitID = guid:match("^(%a+)%-[^-]+%-[^-]+%-[^-]+%-[^-]+%-(%d+)")
            if kind == "Creature" or kind == "Vehicle" then return { npc = tonumber(unitID) } end
            if kind == "GameObject" then return { object = tonumber(unitID) } end
            return nil
        end
    end
    return nil
end

-- What the open quest frame shows: kind "detail" (the offer: giver, rewards), "progress" (the items and money it
-- asks for, ender) or "complete" (the rewards, ender), plus where the player stands. nil when no quest id can be read.
---@param kind "detail"|"progress"|"complete"
---@return QuestScreen|nil
function Api.QuestScreen(kind)
    local questID = GetQuestID and tonumber(tryCall("GetQuestID", GetQuestID))
    if not questID or questID < 1 then return nil end
    local mapID, x, y = Api.PlayerPlace()
    local zone
    if mapID and C_Map and C_Map.GetMapInfo then
        local mapInfo = tryCall("C_Map.GetMapInfo", C_Map.GetMapInfo, mapID)
        zone = type(mapInfo) == "table" and type(mapInfo.name) == "string" and mapInfo.name or nil
    end
    local screen = { questID = questID, kind = kind, who = questGiverUnit(), map = mapID, zone = zone, x = x, y = y }
    if kind == "progress" then
        screen.need = questFrameItems("required", GetNumQuestItems, true)
        screen.money = GetQuestMoneyToGet and tonumber(tryCall("GetQuestMoneyToGet", GetQuestMoneyToGet)) or nil
    else
        screen.reward = questFrameItems("reward", GetNumQuestRewards, false)
        screen.choice = questFrameItems("choice", GetNumQuestChoices, false)
    end
    return screen
end

---@class TrainerRecipe
---@field recipeID integer
---@field skill integer|nil skill needed to learn it

-- Every recipe the open trainer teaches. The window's filters (available / unavailable / already learned) are switched on
-- for the read and set back afterwards. A service is a recipe when its tooltip spell is a profession recipe.
---@return TrainerRecipe[]|nil nil when no trainer window can be read
function Api.ReadTrainerRecipes()
    if type(GetNumTrainerServices) ~= "function" or not (C_TooltipInfo and C_TooltipInfo.GetTrainerService) then return nil end
    local tradeSkill = C_TradeSkillUI
    if not (tradeSkill and tradeSkill.GetTradeSkillLineForRecipe) then return nil end
    local filterNames, filterWas = { "available", "unavailable", "used" }, {}
    local canFilter = type(GetTrainerServiceTypeFilter) == "function" and type(SetTrainerServiceTypeFilter) == "function"
    if canFilter then
        for _, filterName in ipairs(filterNames) do
            local state = tryCall("GetTrainerServiceTypeFilter", GetTrainerServiceTypeFilter, filterName)
            filterWas[filterName] = state == true or state == 1
            if not filterWas[filterName] then tryCall("SetTrainerServiceTypeFilter", SetTrainerServiceTypeFilter, filterName, true) end
        end
    end
    local recipes = {}
    for serviceIndex = 1, math.min(tryCall("GetNumTrainerServices", GetNumTrainerServices) or 0, 300) do
        local tooltipData = tryCall("C_TooltipInfo.GetTrainerService", C_TooltipInfo.GetTrainerService, serviceIndex)
        local spellID = type(tooltipData) == "table" and tooltipData.id
        if type(spellID) == "number" and type((tryCall("GetTradeSkillLineForRecipe", tradeSkill.GetTradeSkillLineForRecipe, spellID))) == "number" then
            local _, skill = tryCall("GetTrainerServiceSkillReq", GetTrainerServiceSkillReq, serviceIndex)
            recipes[#recipes + 1] = { recipeID = spellID, skill = type(skill) == "number" and skill or nil }
        end
    end
    if canFilter then
        for _, filterName in ipairs(filterNames) do
            if not filterWas[filterName] then tryCall("SetTrainerServiceTypeFilter", SetTrainerServiceTypeFilter, filterName, false) end
        end
    end
    return recipes
end

-- The recipe items the open vendor sells (item ids, in the vendor's order).
---@return integer[]
function Api.MerchantRecipeItems()
    local itemIDs = {}
    if type(GetMerchantNumItems) ~= "function" or type(GetMerchantItemID) ~= "function" then return itemIDs end
    for merchantIndex = 1, math.min(tryCall("GetMerchantNumItems", GetMerchantNumItems) or 0, 300) do
        local itemID = tryCall("GetMerchantItemID", GetMerchantItemID, merchantIndex)
        if type(itemID) == "number" and Api.ItemClass(itemID) == addon.Offers.RECIPE_CLASS then itemIDs[#itemIDs + 1] = itemID end
    end
    return itemIDs
end

-- What a recipe item's tooltip says it needs: the profession's skill line (nil when the name is not known) and the skill.
-- nil while the item is not loaded.
---@param itemID integer
---@return { professionID: integer|nil, skill: integer|nil }|nil
function Api.RecipeItemRequirement(itemID)
    local tooltipLines = Api.ItemTooltipLinesWithColor(itemID)
    if not tooltipLines then return nil end
    local reading = addon.RecipeCheck.ReadTooltip(tooltipLines, Api.RecipeCheckStrings())
    local professionID = reading and reading.profession and addon.Names.ProfessionKey(reading.profession)
    return { professionID = type(professionID) == "number" and professionID or nil, skill = reading and reading.required }
end

-- a map's name in this client's language, or nil
---@param mapID any
---@return string|nil
function Api.MapName(mapID)
    if type(mapID) ~= "number" or not (C_Map and C_Map.GetMapInfo) then return nil end
    local mapInfo = tryCall("C_Map.GetMapInfo", C_Map.GetMapInfo, mapID)
    return type(mapInfo) == "table" and type(mapInfo.name) == "string" and mapInfo.name or nil
end

------------------------------------------------------------------ the world map (quest places)

local WORLD_MAP_ROOTS = { 946, 947 }     -- the cosmic map and Azeroth: every zone hangs below one of them
local MAP_SCAN_LAST_ID = 3000            -- without a map tree: every map id up to this one is asked once
---@type { mapID: integer, name: string, mapType: integer|nil }[]|nil
local knownMaps

-- every map this client knows, with its name and type (read once per session)
---@return { mapID: integer, name: string, mapType: integer|nil }[]
local function allMaps()
    if knownMaps then return knownMaps end
    knownMaps = {}
    if not (C_Map and C_Map.GetMapInfo) then return knownMaps end
    local seen = {}
    local function add(mapInfo)
        if type(mapInfo) == "table" and type(mapInfo.mapID) == "number" and type(mapInfo.name) == "string"
            and mapInfo.name ~= "" and not seen[mapInfo.mapID] then
            seen[mapInfo.mapID] = true
            knownMaps[#knownMaps + 1] = { mapID = mapInfo.mapID, name = mapInfo.name, mapType = tonumber(mapInfo.mapType) }
        end
    end
    if C_Map.GetMapChildrenInfo then
        for _, rootID in ipairs(WORLD_MAP_ROOTS) do
            local children = tryCall("C_Map.GetMapChildrenInfo", C_Map.GetMapChildrenInfo, rootID, nil, true)
            for _, mapInfo in ipairs(type(children) == "table" and children or {}) do add(mapInfo) end
        end
    end
    if #knownMaps == 0 then
        for mapID = 1, MAP_SCAN_LAST_ID do
            local ok, mapInfo = pcall(C_Map.GetMapInfo, mapID)
            if ok then add(mapInfo) end
        end
    end
    return knownMaps
end

-- The world map that shows an area (a zone of the quest data): the map with the area's name in this client, or nil.
---@param areaID any
---@return integer|nil
function Api.MapForArea(areaID)
    local areaName = Api.AreaName(areaID)
    if not areaName then return nil end
    return addon.QuestLineView.PickMap(areaName, allMaps())
end

-- Opens the world map on `mapID` and puts the game's map pin at (x, y) (fractions), tracked on screen where the client
-- can. Returns whether the pin was set and whether the map opened (each step is tried on its own).
---@param mapID integer
---@param x number
---@param y number
---@return boolean pinned
---@return boolean opened
function Api.ShowOnMap(mapID, x, y)
    local mapApi, point, superTrack = rawget(_G, "C_Map"), rawget(_G, "UiMapPoint"), rawget(_G, "C_SuperTrack")
    local pinned = false
    if mapApi and mapApi.SetUserWaypoint and point and point.CreateFromCoordinates then
        local allowed = true
        if mapApi.CanSetUserWaypointOnMap then
            local okAllowed, answer = pcall(mapApi.CanSetUserWaypointOnMap, mapID)
            allowed = okAllowed and answer and true or false
        end
        if allowed then
            local okPoint, mapPoint = pcall(point.CreateFromCoordinates, mapID, x, y)
            pinned = okPoint and mapPoint ~= nil and pcall(mapApi.SetUserWaypoint, mapPoint) or false
            if pinned and superTrack and superTrack.SetSuperTrackedUserWaypoint then pcall(superTrack.SetSuperTrackedUserWaypoint, true) end
        end
    end
    local opened = false
    local openMap = rawget(_G, "OpenWorldMap")
    if type(openMap) == "function" then opened = pcall(openMap, mapID) end
    if not opened then
        local worldMap = rawget(_G, "WorldMapFrame")
        if type(worldMap) == "table" and worldMap.SetMapID then
            opened = pcall(function()
                if not worldMap:IsShown() and rawget(_G, "ToggleWorldMap") then ToggleWorldMap() end
                worldMap:SetMapID(mapID)
            end)
        end
    end
    return pinned, opened
end

------------------------------------------------------------------ lockboxes (Core/Data/Lockboxes.lua, BoxJobs.lua)

Api.PICK_LOCK_SPELL_ID = 1804

-- the Lockpicking skill line's name in the client languages this addon knows (the skill list gives no ids on classic)
local LOCKPICKING_NAMES = { Lockpicking = true, Schlossknacken = true, Crochetage = true, ["Forzar cerraduras"] = true,
    ["Scassinare"] = true, ["Arrombamento"] = true }

-- My Lockpicking skill from the skill list, or nil when this client shows no such line (not a rogue, or another API).
---@return integer|nil
function Api.LockpickingSkill()
    if type(GetNumSkillLines) ~= "function" or type(GetSkillLineInfo) ~= "function" then return nil end
    for index = 1, math.min(tryCall("GetNumSkillLines", GetNumSkillLines) or 0, 100) do
        local name, isHeader, _, rank = tryCall("GetSkillLineInfo", GetSkillLineInfo, index)
        if not isHeader and type(name) == "string" and LOCKPICKING_NAMES[name] and type(rank) == "number" and rank > 0 then
            return math.floor(rank)
        end
    end
    return nil
end

-- the localized name of Pick Lock (for the secure macro), nil when the client does not know the spell
---@return string|nil
function Api.PickLockName() return Api.SpellName(Api.PICK_LOCK_SPELL_ID) end

-- the left text of every tooltip line of one bag slot; nil when empty or unreadable
---@param bagID integer
---@param slot integer
---@return string[]|nil
function Api.BagSlotTooltipLines(bagID, slot)
    if C_TooltipInfo and C_TooltipInfo.GetBagItem then
        local tooltipData = tryCall("C_TooltipInfo.GetBagItem", C_TooltipInfo.GetBagItem, bagID, slot)
        if type(tooltipData) == "table" and type(tooltipData.lines) == "table" then
            local lines = {}
            for _, line in ipairs(tooltipData.lines) do lines[#lines + 1] = tostring(line.leftText or "") end
            return lines
        end
    end
    if not hiddenTooltip() then return nil end
    scanningTooltip:SetOwner(UIParent, "ANCHOR_NONE")
    scanningTooltip:ClearLines()
    if not pcall(scanningTooltip.SetBagItem, scanningTooltip, bagID, slot) then return nil end
    local lines = {}
    for lineIndex = 1, scanningTooltip:NumLines() or 0 do
        local left = _G[addon.FRAME_PREFIX .. "ScanTipTextLeft" .. lineIndex]
        lines[#lines + 1] = left and left:GetText() or ""
    end
    scanningTooltip:Hide()
    return #lines > 0 and lines or nil
end

-- "Requires Lockpicking (225)" from the client's own ITEM_MIN_SKILL text, as a pattern; nil when unknown
---@return string|nil
local function skillRequirementPattern()
    if type(ITEM_MIN_SKILL) ~= "string" then return nil end
    local escaped = ITEM_MIN_SKILL:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    return "^" .. escaped:gsub("%%%%s", "(.-)"):gsub("%%%%d", "(%%d+)") .. "$"
end

local MISCELLANEOUS_CLASS = 15

---@class BagLockbox
---@field bag integer
---@field slot integer
---@field itemID integer
---@field locked boolean the tooltip shows the "Locked" line
---@field skill integer|nil the Lockpicking skill its tooltip asks for

-- Every lockbox in my bags (Lockboxes.IsLockbox, or a tooltip asking for Lockpicking), in bag order. A skill read from
-- a tooltip is handed to Lockboxes.Learn.
---@return BagLockbox[]
function Api.BagLockboxes()
    local found, pattern = {}, skillRequirementPattern()
    local lockedText = type(LOCKED) == "string" and LOCKED or "Locked"
    for _, bagID in ipairs({ 0, 1, 2, 3, 4 }) do
        for slot = 1, containerSlotCount(bagID) do
            local itemID = containerItem(bagID, slot)
            -- tooltips are read only for known boxes and Miscellaneous items (where an unknown box would be)
            if itemID and (addon.Lockboxes.IsLockbox(itemID) or Api.ItemClass(itemID) == MISCELLANEOUS_CLASS) then
                local lines = Api.BagSlotTooltipLines(bagID, slot) or {}
                local locked, skill = false, nil
                for _, line in ipairs(lines) do
                    if line == lockedText then locked = true end
                    local skillName, value = nil, nil
                    if pattern then skillName, value = line:match(pattern) end
                    if skillName and LOCKPICKING_NAMES[skillName] then skill = tonumber(value) end
                end
                if skill then addon.Lockboxes.Learn(itemID, skill) end
                if addon.Lockboxes.IsLockbox(itemID) then
                    found[#found + 1] = { bag = bagID, slot = slot, itemID = itemID, locked = locked, skill = skill }
                end
            end
        end
    end
    return found
end

-- free slots in my bags
---@return integer
function Api.FreeBagSlots()
    local free = 0
    for _, bagID in ipairs({ 0, 1, 2, 3, 4 }) do
        for slot = 1, containerSlotCount(bagID) do
            if not containerItem(bagID, slot) then free = free + 1 end
        end
    end
    return free
end
