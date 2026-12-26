-- wow-ui-sim scenario (tools/wow-sim.ps1 -Lua): the ten new weekly tasks and the new run in this week's Challenges panel.
-- The panel shows five tasks: HALF 1 and 2 are the first and the last five. GERMAN = true shows the German texts.
local GERMAN, HALF = false, 1
local addon
for index = 1, 60 do
    local name, value = debug.getupvalue(SlashCmdList["GUILDGAMES"], index)
    if not name then break end
    if name == "addon" then addon = value end
end
assert(addon, "no addon upvalue")
local Challenges, now = addon.Challenges, addon.Utility.Now()
local week = Challenges.Week(addon.Games.PeriodKey(now))
week.tasks, week.progress = {}, {}
local position = 0
for _, entry in ipairs(Challenges.WEEKLY) do
    if entry.from == Challenges.SECOND_START then position = position + 1 end
    if entry.from == Challenges.SECOND_START and math.ceil(position / 5) == HALF then
        week.tasks[#week.tasks + 1] = entry.id
        week.progress[entry.id] = math.max(1, math.floor((entry.target or 40) * 0.9))
    end
end
week.active = "rush_hop"
if GERMAN then
    addon.Locale.SetInterfaceLanguage("deDE")
    for _, pool in ipairs({ Challenges.WEEKLY, Challenges.ACTIVE }) do
        for _, entry in ipairs(pool) do entry.name, entry.description = addon.Text[entry.name], addon.Text[entry.description] end
    end
end
addon.Animate.Tween = function(_, _, _, done) if done then done() end end   -- no fades: the shot is at full alpha
addon.UI.SetMode("full")
local parts = addon.UI.parts
parts.window:SetScript("OnUpdate", nil)
parts.backdrop:SetAlpha(1); parts.header:SetAlpha(1)
addon.GamesTab.SelectGame("challenges")
