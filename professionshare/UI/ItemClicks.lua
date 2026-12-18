local addonName, addon = ...

-- Modified clicks on the recipes, items and player names the addon's windows show, the way the client's own windows
-- answer them (ClickAction decides, this file carries it out): Shift links into the open chat box or fills the
-- Auction House search box, Ctrl previews an equippable item in the Dressing Room, Shift on a player name puts the name
-- into chat or runs /who. A handler calls ItemClicks.Item / ItemClicks.Player first and skips its plain action when
-- they return true. Links come from this client by id and names from this client or escaped, never raw peer text.
---@class ItemClicksModule
local ItemClicks = {}
addon.ItemClicks = ItemClicks

local Text = addon.Text

---@class ClickTarget
---@field recipeID integer|nil a recipe: its link, its name, its crafted item for the preview
---@field itemID integer|nil an item
---@field link string|nil overrides the link (a cooldown group's craft link)
---@field name string|nil overrides the name

---@param target ClickTarget
---@return string|nil link, string|nil name, integer|nil previewItemID
local function resolve(target)
    local link, name, previewItemID
    if type(target.recipeID) == "number" then
        local catalogEntry = addon.Store.GetRecipe(target.recipeID)
        previewItemID = catalogEntry and catalogEntry.produces
        link = addon.Api.RecipeLink(target.recipeID, previewItemID)
        name = addon.Names.Recipe(target.recipeID, catalogEntry)
    elseif type(target.itemID) == "number" then
        previewItemID = target.itemID
        link = addon.Api.ItemLink(target.itemID)
        name = addon.Api.ItemName(target.itemID)
    end
    if type(target.link) == "string" and target.link ~= "" then link = target.link end
    if type(target.name) == "string" and target.name ~= "" then name = target.name end
    if type(target.previewItemID) == "number" then previewItemID = target.previewItemID end
    return link, name, previewItemID
end

-- Runs the modified-click action for a recipe or item. True when the click was a modified one (the caller then
-- skips its plain action), false for a plain click.
---@param target ClickTarget|fun(): ClickTarget|nil
---@param button string|nil
---@return boolean handled
function ItemClicks.Item(target, button)
    if type(target) == "function" then target = target() end
    if type(target) ~= "table" then return false end
    local Api = addon.Api
    local chatLink, dressUp = Api.ClickModifiers()
    if not chatLink and not dressUp then return false end
    local link, name, previewItemID = resolve(target)
    local action = addon.ClickAction.Decide({ kind = "item", button = button, chatLink = chatLink, dressUp = dressUp,
        chatActive = Api.ActiveChatBox() ~= nil, auctionSearchShown = Api.AuctionSearchShown(),
        equippable = Api.IsEquippable(previewItemID) })
    if not action then return false end
    local done = true
    if action == "chat" then
        done = Api.InsertIntoChat(addon.Model.ChatText(link, name))
    elseif action == "auctionSearch" then
        done = Api.FillAuctionSearch(addon.ClickAction.SearchText(name) or addon.ClickAction.SearchText(link) or "")
    elseif action == "dressUp" then
        done = Api.DressUp(previewItemID)
    end
    addon.Log.Debug("ui.modifiedClick", "a modified click on a recipe or item", { action = action, done = done,
        recipeID = target.recipeID, itemID = target.itemID, hasLink = link ~= nil })
    return true
end

-- Runs the modified-click action for a player name (Shift: the name into the open chat box, else /who). True when
-- the click was a modified one.
---@param playerName string|nil
---@param button string|nil
---@return boolean handled
function ItemClicks.Player(playerName, button)
    if type(playerName) ~= "string" or playerName == "" then return false end
    local Api = addon.Api
    local chatLink, dressUp = Api.ClickModifiers()
    if not chatLink then return false end
    local action = addon.ClickAction.Decide({ kind = "player", button = button, chatLink = chatLink, dressUp = dressUp,
        chatActive = Api.ActiveChatBox() ~= nil })
    if not action then return false end
    local shortName = addon.Utility.ShortName(playerName)
    local done = false
    if action == "chatName" then
        if not shortName:find("|", 1, true) then done = Api.InsertIntoChat(shortName) end
    elseif action == "who" then
        done = Api.SendWho(addon.ClickAction.WhoQuery(shortName))
    end
    addon.Log.Debug("ui.modifiedClick", "a modified click on a player name", { action = action, done = done })
    return true
end

-- The one hint line under a recipe or item tooltip: what Shift (and, for things one can wear, Ctrl) does.
---@param tooltip table
---@param target ClickTarget
function ItemClicks.AddTooltipHint(tooltip, target)
    if type(tooltip) ~= "table" or type(target) ~= "table" then return end
    local _, _, previewItemID = resolve(target)
    local hint = addon.Api.IsEquippable(previewItemID) and Text["Shift-click: link  Ctrl-click: preview"] or Text["Shift-click: link"]
    tooltip:AddLine(hint, 0.5, 0.5, 0.5)
    if addon.ItemMenu and addon.ItemMenu.Available() then tooltip:AddLine(Text["Right-click: more info"], 0.5, 0.5, 0.5) end
end
