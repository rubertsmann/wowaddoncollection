-- wow-ui-sim scenario (tools/wow-sim.ps1 -Lua): the circle task row with a best value and the live circle display.
local addon
for index = 1, 60 do
    local name, value = debug.getupvalue(SlashCmdList["GUILDGAMES"], index)
    if not name then break end
    if name == "addon" then addon = value end
end
assert(addon, "no addon upvalue")
local Challenges, now = addon.Challenges, addon.Utility.Now()
local week = Challenges.Week(addon.Games.PeriodKey(now))
if not Challenges.InWeek(now, "circle") then week.tasks[#week.tasks] = "circle" end
week.progress.circle = addon.Circle.Encode(0.9937, 6.1)
addon.UI.SetMode("full")
local parts = addon.UI.parts
parts.window:SetScript("OnUpdate", nil)
parts.backdrop:SetAlpha(1); parts.header:SetAlpha(1)
addon.GamesTab.SelectGame("challenges")
local attempt = addon.Circle.New({ x = 0, y = 0, map = 1 }, addon.Api.Clock())
for index = 1, 30 do
    local angle = 2 * math.pi * index / 40
    addon.Circle.Step(attempt, { x = 6 * math.cos(angle), y = 6.2 * math.sin(angle), map = 1, clock = addon.Api.Clock(), onFoot = true })
end
addon.ChallengeTracker.circle = { attempt = attempt }
addon.ChallengeTracker.CircleTick = function() end
addon.ChallengeBanner.RefreshCircle()
