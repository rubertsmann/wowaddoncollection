-- wow-ui-sim scenario (tools/wow-sim.ps1 -Lua): the full window with seven game icons and the bottom bar, at scale 1.0.
local addon
for index = 1, 60 do
    local name, value = debug.getupvalue(SlashCmdList["GUILDGAMES"], index)
    if not name then break end
    if name == "addon" then addon = value end
end
assert(addon, "no addon upvalue")
addon.UI.SetMode("full")
addon.UI.parts.window:SetScale(1.0)
addon.GamesTab.SelectGame("challenges")
-- geometry of the window's rows, printed for the log (the simulator draws the idle window almost transparent)
local parts, widgets = addon.UI.parts, addon.GamesTab.widgets
local function rect(label, frame)
    if not frame then print("SIMGEO " .. label .. " missing") return end
    print(("SIMGEO %s L=%.1f R=%.1f T=%.1f B=%.1f shown=%s"):format(label, frame:GetLeft() or -1, frame:GetRight() or -1,
        frame:GetTop() or -1, frame:GetBottom() or -1, tostring(frame:IsVisible())))
end
rect("window", parts.window); rect("header", parts.header); rect("stage", parts.stage); rect("bottomBar", parts.bottomBar)
rect("balanceText", widgets.balanceText); rect("sidebarButton", parts.sidebarButton)
for key, button in pairs(widgets.gameButtons) do rect("game:" .. key, button) end
print("SIMGEO balance '" .. tostring(widgets.balanceText:GetText()) .. "'")
