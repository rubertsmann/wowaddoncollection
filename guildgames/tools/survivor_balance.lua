-- Seeded Survivor balance bots, for tuning the abilities without the game:
--   luajit tools/survivor_balance.lua [seeds] [first seed]      (run from the guildgames folder)
-- Every bot plays the same seeds from the fire bolt like a player and picks a card by its own rule. Printed per bot:
-- median and mean survival time, the longest run, and the mean return per staked coin (the payout percent at the end
-- / 100, 0 before 1:00). The bots and the measure are the same as in tests/test_survivor_balance.lua.
GetServerTime = os.time   -- the client's server clock; Utility.Now() needs it outside the game
dofile("Libs/LibStub/LibStub.lua")
local xmlHandle = assert(io.open("Libs/LibGuildSync/LibGuildSync.xml", "rb"))
for fileName in xmlHandle:read("*a"):gmatch('<Script%s+file="([^"]+)"') do dofile("Libs/LibGuildSync/" .. fileName) end
xmlHandle:close()
local addon = { PROTOCOL_MAJOR = 1, PROTOCOL_MINOR = 0, PROTOCOL = 1, PREFIX = "GGames", SlashCommands = {}, Print = print }
for _, path in ipairs({ "Core/Base/Utility.lua", "Core/Base/Log.lua", "Core/Debug/Trace.lua", "Core/Base/Locale.lua",
    "Core/Data/Store.lua", "Core/Data/Games.lua", "Core/Minigames/Survivor.lua", "Core/Minigames/SurvivorBetting.lua" }) do
    assert(loadfile(path))("GuildGames", addon)
end
local bots = assert(loadfile("tests/survivor_bots.lua"))()
local seedCount = tonumber(arg[1]) or 200
local firstSeed = tonumber(arg[2]) or 1

local function clock(seconds) return ("%d:%02d"):format(math.floor(seconds / 60), math.floor(seconds % 60)) end

for _, name in ipairs(bots.ORDER) do
    local summary = bots.Measure(addon.Survivor, name, seedCount, firstSeed)
    print(("%-14s %d runs: median %s, mean %s, longest %s, return per stake %.3f"):format(name, seedCount,
        clock(summary.median), clock(summary.mean), clock(summary.longest), summary.returnPerStake))
end
