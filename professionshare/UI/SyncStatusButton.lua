local addonName, addon = ...

-- The sync status button: a small round light at the left end of the window's footer, coloured by Core/View/SyncStatus.lua (green in
-- sync, yellow syncing, red stuck, grey off). Hovering shows what is left, refreshed every second while the tooltip is
-- open; the colour is refreshed every few seconds while the window is shown (a hidden frame runs no OnUpdate).
-- Click: the network trace (Debug tab); shift-click: /ps comm in the chat. Hidden with ui.hideSyncButton.

local Text = addon.Text

---@class SyncStatusButtonModule
local SyncStatusButton = {}
addon.SyncStatusButton = SyncStatusButton

SyncStatusButton.SIZE = 16
SyncStatusButton.COLOUR_REFRESH_SECONDS = 2
SyncStatusButton.TOOLTIP_REFRESH_SECONDS = 1

---@type table<SyncState, string>
SyncStatusButton.TEXTURES = {
    ["in sync"] = "Interface\\COMMON\\Indicator-Green",
    syncing = "Interface\\COMMON\\Indicator-Yellow",
    stuck = "Interface\\COMMON\\Indicator-Red",
    off = "Interface\\COMMON\\Indicator-Gray",
}

---@type table|nil
local button

-- Whether the player wants the button (shown unless switched off on the settings page).
---@return boolean
function SyncStatusButton.Shown()
    local interfaceSettings = addon.db and addon.db.ui
    return not (type(interfaceSettings) == "table" and interfaceSettings.hideSyncButton == true)
end

---@param shown boolean
function SyncStatusButton.SetShown(shown)
    if addon.db and type(addon.db.ui) == "table" then addon.db.ui.hideSyncButton = (not shown) or nil end
    if button then button:SetShown(shown and true or false) end
    if addon.UI and addon.UI.LayoutFooter then addon.UI.LayoutFooter() end   -- the profession buttons take its place
end

---@param tooltip table
---@param view SyncStatusView
local function fillTooltip(tooltip, view)
    tooltip:ClearLines()
    local red, green, blue = 0.2, 1, 0.4
    if view.state == "syncing" then red, green, blue = 1, 0.82, 0
    elseif view.state == "stuck" then red, green, blue = 1, 0.3, 0.3
    elseif view.state == "off" then red, green, blue = 0.6, 0.6, 0.6 end
    tooltip:AddLine(view.title, red, green, blue)
    for _, line in ipairs(view.lines) do tooltip:AddLine(line.text, 1, 1, 1, true) end
    tooltip:AddLine(Text["Click: network trace. Shift-click: print the sync state to the chat."], 0.6, 0.8, 1, true)
    tooltip:Show()
end

---@param view SyncStatusView
local function paint(view)
    if button then button.icon:SetTexture(SyncStatusButton.TEXTURES[view.state] or SyncStatusButton.TEXTURES.off) end
end

-- Builds the button on `parent`; the caller places it. Call once.
---@param parent table
---@return table button
function SyncStatusButton.Attach(parent)
    button = CreateFrame("Button", nil, parent)
    button:SetSize(SyncStatusButton.SIZE, SyncStatusButton.SIZE)
    button:SetFrameLevel(parent:GetFrameLevel() + 20)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Round", "ADD")
    button.sinceRefresh = SyncStatusButton.COLOUR_REFRESH_SECONDS
    button:SetScript("OnUpdate", function(self, elapsedSeconds)
        self.sinceRefresh = self.sinceRefresh + elapsedSeconds
        local interval = self.hovered and SyncStatusButton.TOOLTIP_REFRESH_SECONDS or SyncStatusButton.COLOUR_REFRESH_SECONDS
        if self.sinceRefresh < interval then return end
        self.sinceRefresh = 0
        local view = addon.SyncStatus.Current()
        paint(view)
        if self.hovered and GameTooltip:IsOwned(self) then fillTooltip(GameTooltip, view) end
    end)
    button:SetScript("OnEnter", function(self)
        self.hovered = true
        local view = addon.SyncStatus.Current()
        paint(view)
        GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
        fillTooltip(GameTooltip, view)
    end)
    button:SetScript("OnLeave", function(self)
        self.hovered = false
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    button:SetScript("OnClick", function()
        if IsShiftKeyDown and IsShiftKeyDown() then
            local comm = addon.SlashCommands and addon.SlashCommands.comm
            if comm then comm("") end
        elseif addon.UI and addon.UI.ShowDebugTab then
            addon.UI.ShowDebugTab()
        end
    end)
    paint(addon.SyncStatus.Current())
    button:SetShown(SyncStatusButton.Shown())
    return button
end
