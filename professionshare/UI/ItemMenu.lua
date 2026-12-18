local addonName, addon = ...

-- The one right-click menu of every item row in the addon's windows (entries from Core/View/ItemInfoView.lua):
-- "More info" opens the item info panel; with a recipe, "Create order" and, with Auctionator, the buy list entries.
-- Without MenuUtil (older clients) a right-click does nothing new.
---@class ItemMenuModule
local ItemMenu = {}
addon.ItemMenu = ItemMenu

local Text, Format = addon.Text, addon.Locale.Format

---@return boolean
function ItemMenu.Available() return MenuUtil ~= nil and MenuUtil.CreateContextMenu ~= nil end

-- Opens the menu at `owner`. `alwaysRecipeActions`: the recipe entries stay (greyed out) without a recipe.
---@param owner table
---@param target ItemMenuTarget|nil
---@param alwaysRecipeActions? boolean
---@return boolean shown
function ItemMenu.Show(owner, target, alwaysRecipeActions)
    if not ItemMenu.Available() or type(target) ~= "table" then return false end
    local UI = addon.UI
    local withAuctionator = addon.AuctionatorBridge ~= nil and addon.AuctionatorBridge.IsAvailable() or false
    local menu = addon.ItemInfoView.Menu(target, withAuctionator, alwaysRecipeActions)
    local labels = {
        info = Text["More info"],
        order = Format(Text["Create order ({qty}x)"], { qty = menu.quantity }),
        buyItem = Format(Text["Add to buy list: crafted item ({qty}x)"], { qty = menu.quantity }),
        buyMats = Format(Text["Add to buy list: reagents ({qty}x)"], { qty = menu.quantity }),
    }
    local actions = {
        info = function() addon.ItemInfoWindow.Show(target.itemID) end,
        order = function() if UI then UI.CreateOrder(menu.recipeID, menu.quantity, "") end end,
        buyItem = function() if UI then UI.ShowRecipeBuyDialog(menu.recipeID, "item", menu.quantity) end end,
        buyMats = function() if UI then UI.ShowRecipeBuyDialog(menu.recipeID, "mats", menu.quantity) end end,
    }
    local title = target.name or (target.itemID and addon.Api.ItemName(target.itemID))
        or (target.recipeID and addon.Names.Recipe(target.recipeID, addon.Store.GetRecipe(target.recipeID))) or nil
    MenuUtil.CreateContextMenu(owner, function(_, rootDescription)
        if title then rootDescription:CreateTitle(title) end
        for _, entry in ipairs(menu.entries) do
            if entry.key == "buyItem" and rootDescription.CreateDivider then rootDescription:CreateDivider() end
            local button = rootDescription:CreateButton(labels[entry.key], actions[entry.key])
            if not entry.enabled and button and button.SetEnabled then button:SetEnabled(false) end
        end
        if alwaysRecipeActions and not menu.recipeID then rootDescription:CreateTitle(Text["No known recipe makes this item."]) end
    end)
    return true
end

-- A row's right-click: the menu for its click target (ClickTarget of the row). True when the click was taken.
---@param owner table
---@param clickTarget ClickTarget|nil
---@param mouseButton string|nil
---@return boolean handled
function ItemMenu.RowClick(owner, clickTarget, mouseButton)
    if mouseButton ~= "RightButton" then return false end
    local target = addon.ItemInfoView.MenuTarget(clickTarget)
    if not target then return false end
    return ItemMenu.Show(owner, target)
end
