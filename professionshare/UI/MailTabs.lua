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
    local tab = addon.SideTabs.Create({
        parent = MailFrame, size = TAB_SIZE,
        icon = (view.itemIcon and addon.Api.ItemIcon(view.itemIcon)) or view.icon or FALLBACK_ICON,
        title = view.title, body = view.body,
        onClick = function(self)
            MailTabs.SetView(self.view)
            self:SetChecked(MailTabs.View() == self.view)
        end,
    })
    tab:SetFrameStrata("HIGH")
    tab.view = view.key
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
        addon.SideTabs.Place(tab, frame, TAB_TOP + (index - 1) * (TAB_SIZE + TAB_GAP))
        tab:SetChecked(tab.view == current)
        addon.SideTabs.SetBadge(tab, tab.view == "boxes" and addon.LockboxPanel and addon.LockboxPanel.TodoCount() or 0)
        tab:Show()
    end
end
