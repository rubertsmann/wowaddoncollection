-- {{NAME}}: saved settings and the slash command.
local ADDON_NAME, addon = ...

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
    if name ~= ADDON_NAME then return end
    self:UnregisterEvent("ADDON_LOADED")
    _G[addon.DB_NAME] = _G[addon.DB_NAME] or {}
    addon.db = _G[addon.DB_NAME]
end)

local key = ADDON_NAME:upper():gsub("[^%w]", "")   -- {{UPPER}} or {{UPPER}}DEV: one entry per build
_G["SLASH_" .. key .. "1"] = "/" .. addon.SLASH
SlashCmdList[key] = function()
    addon.Print(addon.VERSION .. (addon.IS_DEVELOPMENT_BUILD and " (dev build)" or ""))
end
