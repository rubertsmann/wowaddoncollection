local addonName, addon = ...

-- Square icon flaps on a frame's right edge, like the spellbook's skill line tabs: the main window's tabs and actions
-- (UI/Window.lua) and the mailbox panel's views (UI/MailTabs.lua). A flap is a CheckButton with the skill line tab
-- frame, an icon, an additive checked glow, a red number badge and a tooltip (title + one line).
---@class SideTabsModule
local SideTabs = {}
addon.SideTabs = SideTabs

local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

---@class SideTabSpec
---@field parent table the frame the flap belongs to (shown and hidden with it)
---@field size number edge length in pixels
---@field icon string|integer|nil a texture path or file id
---@field title string|fun(): string tooltip title
---@field body string|fun(): string|nil tooltip line
---@field onClick fun(tab: table, mouseButton: string)

---@param value string|fun(): string|nil
---@return string|nil
local function textOf(value)
    if type(value) == "function" then return value() end
    return value
end

---@param spec SideTabSpec
---@return table tab
function SideTabs.Create(spec)
    local tab = CreateFrame("CheckButton", nil, spec.parent)
    tab:SetSize(spec.size, spec.size)
    local background = tab:CreateTexture(nil, "BACKGROUND")
    background:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
    background:SetSize(spec.size * 2, spec.size * 2); background:SetPoint("TOPLEFT", -3, 11)
    tab:SetNormalTexture(spec.icon or FALLBACK_ICON)
    tab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    -- the checked glow is drawn additive (its black middle shows the icon); SetCheckedTexture takes no blend mode
    local checked = tab:CreateTexture(nil, "OVERLAY")
    checked:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    checked:SetBlendMode("ADD")
    checked:SetAllPoints()
    tab:SetCheckedTexture(checked)
    -- a count in the top right corner (same look as the minimap button's)
    local badge = CreateFrame("Frame", nil, tab); badge:SetSize(18, 14); badge:SetPoint("TOPRIGHT", 6, 4)
    badge:SetFrameLevel((tonumber(tab:GetFrameLevel()) or 1) + 3)
    local badgeBackground = badge:CreateTexture(nil, "BACKGROUND"); badgeBackground:SetAllPoints(); badgeBackground:SetColorTexture(0.75, 0.05, 0.05, 0.95)
    badge.text = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); badge.text:SetPoint("CENTER", 0, 0)
    badge:Hide()
    tab.badge = badge
    tab:SetScript("OnClick", function(self, mouseButton) spec.onClick(self, mouseButton) end)
    tab:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(textOf(spec.title) or "")
        local body = textOf(spec.body)
        if body and body ~= "" then GameTooltip:AddLine(body, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    return tab
end

-- Shows the count on the flap's badge ("99+" above 99); 0 or nil hides it.
---@param tab table
---@param count integer|nil
function SideTabs.SetBadge(tab, count)
    count = tonumber(count) or 0
    tab.badge:SetShown(count > 0)
    tab.badge.text:SetText(count > 99 and "99+" or tostring(count))
end

-- Puts the flap outside `frame`'s right edge, `top` pixels below its top edge, above the frame's own children.
---@param tab table
---@param frame table
---@param top number
function SideTabs.Place(tab, frame, top)
    tab:ClearAllPoints()
    tab:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, -top)
    tab:SetFrameLevel((tonumber(frame:GetFrameLevel()) or 1) + 5)
end
