-- wow-ui-sim scenario (tools/wow-sim.ps1 -Lua): open the Survivor panel, start a free run, play it through the arena's
-- own frame update (the generated rules plus SurvivorBetting.lua) and print what happened.
-- the simulator's GetServerTime has a fraction (the client's is whole seconds), which the record check refuses
local simulatorServerTime = GetServerTime
GetServerTime = function() return math.floor(simulatorServerTime()) end
local addon
for index = 1, 60 do
    local name, value = debug.getupvalue(SlashCmdList["GUILDGAMES"], index)
    if not name then break end
    if name == "addon" then addon = value end
end
assert(addon, "no addon upvalue")
addon.UI.SetMode("full")
addon.GamesTab.SelectGame("survivor")
local Arena, Survivor = addon.SurvivorArena, addon.Survivor
print("SIMRUN generated rules: " .. tostring(Survivor.NewRun ~= nil) .. ", betting: " .. tostring(Survivor.Begin ~= nil)
    .. ", hook: " .. tostring(Survivor.OnPercent ~= nil))
local run = Arena.Start()
assert(run, "the run did not start")
print("SIMRUN started, stake " .. tostring(run.stake) .. ", first pick open: " .. tostring(run.choices ~= nil))
local picks, events = 0, 0
for frame = 1, 30 * 120 do
    if run.choices then Arena.Choose(1); picks = picks + 1 end
    Arena.Update(1 / 30)
    if run.finished then break end
end
local alive = 0
for _ in pairs(run.enemies or {}) do alive = alive + 1 end
print(("SIMRUN after %.1f s: health %.0f/%.0f, level %d, kills %s, enemies %d, picks %d, finished %s"):format(run.time,
    run.health, Survivor.MaxHealth(run), run.level or 0, tostring(run.kills), alive, picks, tostring(run.finished)))
if not run.finished then Arena.Start() end   -- give up: the run ends through the normal path
print("SIMRUN ended: " .. tostring(run.finished) .. ", state cleared: " .. tostring(Arena.state.run == nil))
