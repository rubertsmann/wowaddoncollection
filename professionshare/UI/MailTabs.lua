local addonName, addon = ...

-- The side tabs of the mailbox panel, on its right edge like the spellbook's skill line tabs: Order mails
-- (UI/MailPanel.lua) or Lockboxes (UI/LockboxPanel.lua). Both views sit in the same place next to the mailbox; the
-- chosen one is kept in db.ui.mailPanelView (nil = order mails).
---@class MailTabsModule
local MailTabs = {}
addon.MailTabs = MailTabs

local Text = addon.Text

local TAB_SIZE, TAB_GAP, TAB_TOP = 32, 16, 36
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

---@class MailTabView
---@field key "orders"|"boxes"
---@field icon string|integer|nil a texture path
---@field itemIcon integer|nil the icon of this item when the client knows it
---@field title string
---@field body string

---@return MailTabView[]
local function views()
    return {
        { key = "orders", icon = "Interface\\Icons\\INV_Letter_15", title = Text["Order mails"],
          body = Text["The mails your orders need."] },
        { key = "boxes", itemIcon = 4632, icon = "Interface\\Icons\\INV_Box_01", title = Text["Lockboxes"],
          body = Text["Send lockboxes to a guild rogue to unlock, unlock them, and follow your lockbox jobs."] },
    }
end

---@type table[]|nil
local tabs

-- The view on screen: the chosen one, or the only one switched on in the options.
---@return "orders"|"boxes"
function MailTabs.View()
    local ui = addon.db and addon.db.ui
    local ordersOn, boxesOn = addon.Model.MailViewOn(ui, "orders"), addon.Model.MailViewOn(ui, "boxes")
    if not boxesOn then return "orders" end
    if not ordersOn then return "boxes" end
    if type(ui) == "table" and ui.mailPanelView == "boxes" then return "boxes" end
    return "orders"
end

---@param view "orders"|"boxes"
function MailTabs.SetView(view)
    local db = addon.db
    if type(db) ~= "table" then return end
    if type(db.ui) ~= "table" then db.ui = {} end
    db.ui.mailPanelView = view == "boxes" and "boxes" or nil
    if addon.MailPanel then addon.MailPanel.Refresh() end
    if addon.LockboxPanel then addon.LockboxPanel.Refresh() end
end

---@param view MailTabView
---@return table
local function createTab(view)
    local tab = CreateFrame("CheckButton", nil, MailFrame)
    tab:SetSize(TAB_SIZE, TAB_SIZE)
    tab:SetFrameStrata("HIGH")
    local background = tab:CreateTexture(nil, "BACKGROUND")
    background:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
    background:SetSize(64, 64); background:SetPoint("TOPLEFT", -3, 11)
    local icon = (view.itemIcon and addon.Api.ItemIcon(view.itemIcon)) or view.icon or FALLBACK_ICON
    tab:SetNormalTexture(icon)
    tab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    -- the checked glow is drawn additive (its black middle shows the icon); SetCheckedTexture takes no blend mode
    local checked = tab:CreateTexture(nil, "OVERLAY")
    checked:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    checked:SetBlendMode("ADD")
    checked:SetAllPoints()
    tab:SetCheckedTexture(checked)
    tab.view = view.key
    -- the count of lockbox jobs waiting for me (same look as the minimap button's)
    local badge = CreateFrame("Frame", nil, tab); badge:SetSize(18, 14); badge:SetPoint("TOPRIGHT", 6, 4)
    badge:SetFrameLevel((tonumber(tab:GetFrameLevel()) or 1) + 3)
    local badgeBackground = badge:CreateTexture(nil, "BACKGROUND"); badgeBackground:SetAllPoints(); badgeBackground:SetColorTexture(0.75, 0.05, 0.05, 0.95)
    badge.text = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); badge.text:SetPoint("CENTER", 0, 0)
    badge:Hide()
    tab.badge = badge
    tab:SetScript("OnClick", function(self)
        MailTabs.SetView(self.view)
        self:SetChecked(MailTabs.View() == self.view)
    end)
    tab:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(view.title)
        GameTooltip:AddLine(view.body, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    return tab
end

-- Puts the tabs on the right edge of the view on screen, or hides them when neither is shown (mailbox closed) or only
-- one view is switched on in the options.
function MailTabs.Refresh()
    local frame
    if MailTabs.View() == "boxes" then frame = addon.LockboxPanel and addon.LockboxPanel.Frame()
    else frame = addon.MailPanel and addon.MailPanel.Frame() end
    local ui = addon.db and addon.db.ui
    local bothOn = addon.Model.MailViewOn(ui, "orders") and addon.Model.MailViewOn(ui, "boxes")
    local isShown = bothOn and frame and frame:IsShown() and addon.MailSender and addon.MailSender.MailboxOpen()
    if not isShown then
        for _, tab in ipairs(tabs or {}) do tab:Hide() end
        return
    end
    if not tabs then
        if type(MailFrame) ~= "table" then return end
        tabs = {}
        for _, view in ipairs(views()) do tabs[#tabs + 1] = createTab(view) end
    end
    local current = MailTabs.View()
    for index, tab in ipairs(tabs) do
        tab:ClearAllPoints()
        tab:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, -TAB_TOP - (index - 1) * (TAB_SIZE + TAB_GAP))
        tab:SetFrameLevel((tonumber(frame:GetFrameLevel()) or 1) + 5)
        tab:SetChecked(tab.view == current)
        local count = tab.view == "boxes" and addon.LockboxPanel and addon.LockboxPanel.TodoCount() or 0
        tab.badge:SetShown(count > 0)
        tab.badge.text:SetText(count > 99 and "99+" or tostring(count))
        tab:Show()
    end
end
