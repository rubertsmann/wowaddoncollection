-- wow-ui-sim scenario (tools/wow-sim.ps1 -Lua): play a free Survivor run to the element menu and stop with the
-- element orbs landed and swinging, one of them hovered.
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
local Arena = addon.SurvivorArena
local run = assert(Arena.Start(), "the run did not start")
for frame = 1, 30 * 600 do
    if run.choices then
        if run.choices[1].pick == "element" then break end
        Arena.Choose(1)
    end
    if run.health then run.health = math.max(run.health, 50) end   -- keep the tower standing until the element menu
    Arena.Update(1 / 30)
end
assert(run.choices and run.choices[1].pick == "element", "no element menu reached")
local widgets = Arena.widgets
local onUpdate = widgets.orbLayer:GetScript("OnUpdate")
print("SIMORB element menu at level " .. run.level .. ", orbs shown: " .. tostring(widgets.orbs[1]:IsShown())
    .. ", cards shown: " .. tostring(widgets.cards[1]:IsShown()) .. ", animating: " .. tostring(onUpdate ~= nil))
for step = 1, 12 do
    onUpdate(widgets.orbLayer, 0.1)
    local x = select(4, widgets.orbs[1].body:GetPoint(1))
    print(("SIMORB t=%.1f orb1 x %.1f size %.1f alpha %.2f"):format(step * 0.1, x or -1, widgets.orbs[1].body:GetWidth(), widgets.orbs[1].body:GetAlpha()))
end
widgets.orbs[2]:GetScript("OnEnter")(widgets.orbs[2])
for _ = 1, 4 do onUpdate(widgets.orbLayer, 0.1) end
print("SIMORB hovered orb2 label alpha " .. widgets.orbs[2].label:GetAlpha() .. ", orb1 label alpha " .. widgets.orbs[1].label:GetAlpha()
    .. ", label '" .. widgets.orbs[2].label:GetText() .. "'")
