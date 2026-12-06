-- wow-ui-sim scenario (tools/wow-sim.ps1 -Lua): the Challenges panel with progress (overlay), window pinned at full alpha.
local addon
for index = 1, 60 do
    local name, value = debug.getupvalue(SlashCmdList["GUILDGAMES"], index)
    if not name then break end
    if name == "addon" then addon = value end
end
assert(addon, "no addon upvalue")
local Challenges, now = addon.Challenges, addon.Utility.Now()
local weekKey = addon.Games.PeriodKey(now)
local week = Challenges.Week(weekKey)
week.progress[week.tasks[1]] = 7
week.progress[week.tasks[2]] = 3
Challenges.Publish(addon.Utility.Me(), now, true)
addon.Games.simulated["Kazzara-Sim"] = { name = "Kazzara-Sim", rev = 1, challenges = { [weekKey] = { [week.tasks[1]] = 12, run = { id = week.active, s = 41, f = 1 } } } }
addon.UI.SetMode("full")
local parts = addon.UI.parts
parts.window:SetScript("OnUpdate", nil)
parts.backdrop:SetAlpha(1); parts.header:SetAlpha(1)
addon.GamesTab.SelectGame("challenges")
if "overlay" == "overlay" then addon.ChallengesView.OpenProgress(week.tasks[1]) end
