local addonName, addon = ...

-- The Shop window: the whole Shop (UI/ShopView.lua: items and spellbooks) in a window of its own, opened from the coin
-- flap at an innkeeper's dialog (UI/InnkeeperTab.lua) and closed with that dialog. Refused in a duel and in combat;
-- both also close it. Every part is placed from ShopView.Layout (docs/ui-rules.md).
---@class ShopWindowModule
local ShopWindow = {}
addon.ShopWindow = ShopWindow

local Text = addon.Text
local GOLD = { 1, 0.82, 0.2 }
local HEADER_LINE = 36

local widgets = {}
ShopWindow.widgets = widgets

---@return boolean
function ShopWindow.IsOpen() return widgets.frame ~= nil and widgets.frame:IsShown() end

local function build()
    if widgets.frame then return widgets.frame end
    local Widgets, ShopView = addon.UI.Widgets, addon.ShopView
    local frameName = addon.FRAME_PREFIX .. "ShopWindow"
    local frame = CreateFrame("Frame", frameName, UIParent)
    widgets.frame = frame
    frame:SetSize(ShopView.WIDTH, ShopView.HEIGHT)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
    frame:SetFrameStrata("DIALOG"); frame:EnableMouse(true); frame:Hide()
    table.insert(UISpecialFrames, frameName)
    local plate = frame:CreateTexture(nil, "BACKGROUND", nil, -2); plate:SetAllPoints(); plate:SetColorTexture(0.04, 0.04, 0.06, 0.96)
    local line = frame:CreateTexture(nil, "BORDER"); line:SetHeight(2)
    line:SetPoint("TOPLEFT", 0, -HEADER_LINE); line:SetPoint("TOPRIGHT", 0, -HEADER_LINE)
    line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.7)
    widgets.icon = frame:CreateTexture(nil, "ARTWORK")
    addon.UIHelpers.SetTextureOr(widgets.icon, ShopView.ICON, GOLD)
    if widgets.icon.SetTexCoord then widgets.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    widgets.title = Widgets.CreateFontString(frame, "GameFontNormal", "LEFT")
    widgets.title:SetWordWrap(false)
    widgets.close = Widgets.CreateIconButton(frame, "decline", 24, Text["Close"], function() ShopWindow.Close("button") end)
    ShopView.BuildShop(frame)
    local place = ShopView.Placer(ShopView.Layout().byName, frame)
    for _, key in ipairs({ "icon", "title", "close" }) do place(widgets[key], key) end
    Widgets.FitText(widgets.title, Text["Shop"])
    -- the time until the next spellbooks, twice a second
    local elapsedTotal = 0
    frame:SetScript("OnUpdate", function(_, elapsedSeconds)
        elapsedTotal = elapsedTotal + elapsedSeconds
        if elapsedTotal < 0.5 then return end
        elapsedTotal = 0
        if ShopView.section == "books" then
            addon.Log.Protected("shop.clock", "the spellbook clock failed", addon.BookShopView.RefreshCountdown)
        end
    end)
    return frame
end

-- Opens the Shop (from the flap; `/ggd shop` in the dev build). Refused in a duel or in combat. True when it opened.
---@return boolean
function ShopWindow.Open()
    local refusal = addon.UIHelpers.WindowRefusal()
    if refusal then addon.Print(addon.UIHelpers.WindowRefusalText(refusal)) return false end
    addon.InnkeeperTab.CloseOthers("shop")
    local frame = build()
    addon.BookShop.MarkSeen(addon.Utility.Now())
    addon.InnkeeperTab.UpdateStar()
    addon.ShopView.ShowStatus("shop", "")
    frame:Show()
    addon.ShopView.Refresh("shop")
    addon.Log.Information("shop.open", "the shop opened", { section = addon.ShopView.section })
    return true
end

-- Closes the Shop (`reason` for the journal: "button", "gossip", "combat", "duel", "other").
---@param reason string
function ShopWindow.Close(reason)
    if not ShopWindow.IsOpen() then return end
    widgets.frame:Hide()
    if GameTooltip then GameTooltip:Hide() end
    addon.Log.Information("shop.close", "the shop closed", { reason = reason })
end

addon.Events.On("DUEL_CHANGED", function(session)
    if addon.UIHelpers.IsDuelStarted(session) then ShopWindow.Close("duel") end
end)

-- AzeCoin or the party changed while it is open: the pool, the Buy buttons and the "can learn it" marks follow
local function refresh()
    if ShopWindow.IsOpen() then addon.Log.Protected("shop.refresh", "the shop refresh failed", addon.ShopView.Refresh, "shop") end
end
addon.Events.On("CAUGHT_CHANGED", refresh)
addon.Events.On("GAMES_CHANGED", refresh)

local events = CreateFrame("Frame")
ShopWindow.events = events
pcall(events.RegisterEvent, events, "PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent", function() ShopWindow.Close("combat") end)
