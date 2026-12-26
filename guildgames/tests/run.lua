-- Offline test runner:  luajit tests/run.lua   (run from the guildgames folder)
-- Each tests/test_*.lua returns a table { ["test name"] = function(harness) ... end }.
-- `harness.addon()` gives a fresh addon table with the pure modules loaded (and a fresh LibGuildSync, whose shared state
-- would otherwise leak between tests); `harness.equal(actual, expected)` / `harness.truthy(value)` assert.

dofile("Libs/LibStub/LibStub.lua")
dofile("Libs/LibDeflate/LibDeflate.lua")

-- LibGuildSync-1.0 (embedded, Libs/LibGuildSync = a link to ../libguildsync/LibGuildSync in a working copy)
local LIBRARY_FOLDER, LIBRARY_MAJOR = "Libs/LibGuildSync/", "LibGuildSync-1.0"
---@return string[]
local function libraryFiles()
    local handle = assert(io.open(LIBRARY_FOLDER .. "LibGuildSync.xml", "rb"),
        "Libs/LibGuildSync is missing: run python tools/pipeline/deploy.py <addon> --repo-only from the repo root (it links ../libguildsync/LibGuildSync)")
    local xml = handle:read("*a"); handle:close()
    local files = {}
    for fileName in xml:gmatch('<Script%s+file="([^"]+)"') do files[#files + 1] = LIBRARY_FOLDER .. fileName end
    return files
end
local function loadFreshLibrary()
    LibStub.libs[LIBRARY_MAJOR], LibStub.minors[LIBRARY_MAJOR] = nil, nil
    for _, path in ipairs(libraryFiles()) do dofile(path) end
end
loadFreshLibrary()   -- for test files that load addon files themselves (test_load)

---@param addon table
---@param path string
local function loadAddonFile(addon, path)
    local chunk, loadError = loadfile(path)
    assert(chunk, loadError)
    chunk("GuildGames", addon)
end

---@class TestHarness
---@field clock integer the server time GetServerTime returns (tests move it forward)
local Harness = { clock = 1000 }
GetServerTime = function() return Harness.clock end   -- also for a test file that runs alone and loads the addon itself

-- the pure modules, in TOC order
Harness.PURE_FILES = { "Core/Base/Utility.lua", "Core/Base/Sha256.lua", "Core/Base/Log.lua", "Core/Debug/Trace.lua", "Core/Base/Locale.lua",
    "Locales/enUS.lua", "Locales/deDE.lua", "Core/Net/Codec.lua", "Core/Net/Guard.lua", "Core/Data/Store.lua",
    "Core/Data/Games.lua", "Core/Minigames/CoinFlip.lua", "Core/Minigames/Slots.lua", "Core/Minigames/Survivor.lua", "Core/Minigames/SurvivorBetting.lua", "Core/Minigames/Runner.lua",
    "Core/Minigames/LaneRunner.lua", "Core/Data/Wallet.lua", "Core/Data/Boards.lua", "Core/Data/Circle.lua", "Core/Data/Challenges.lua", "Core/Data/ChangeLog.lua", "Core/Minigames/AzeCaught.lua", "Core/Minigames/Wounds.lua", "Core/Minigames/Items.lua", "Core/Minigames/Arena.lua", "Core/Minigames/DuelMoves.lua", "Core/Minigames/DuelEffects.lua", "Core/Minigames/DuelWaits.lua", "Core/Minigames/DuelBossMoves.lua", "Core/Data/BossMoveData.lua", "Core/Data/BossSkillData.lua", "Core/Data/DungeonData.lua", "Core/Data/NpcDialogueData.lua", "Core/Data/ForeverDungeonData.lua", "Core/Minigames/DuelAbilities.lua", "Core/Minigames/BookShop.lua", "Core/Data/CreatureData.lua", "Core/Minigames/CreatureLibrary.lua", "Core/Minigames/CreatureCollect.lua", "Core/Minigames/NpcDuels.lua", "Core/Minigames/DungeonRun.lua", "Core/Minigames/Dungeons.lua", "Core/Minigames/NpcDialogue.lua", "Core/Minigames/Innkeeper.lua", "Core/Minigames/Duel.lua", "Core/Minigames/DuelBot.lua", "Core/Minigames/DuelSession.lua", "Core/Minigames/DuelRemote.lua", "Core/Minigames/OutsideDuels.lua", "Core/View/Model.lua", "Core/View/DuelModel.lua", "Core/View/Tour.lua", "Core/Net/Sync.lua",
    "Core/Net/Communication.lua", "Core/Net/OutsideChannel.lua" }

-- A fresh addon table with every pure module loaded and an empty store.
---@param options? { now?: integer, development?: boolean } development: what only the dev build has is loaded too
---@return table addon
function Harness.addon(options)
    local addon = { PROTOCOL_MAJOR = 2, PROTOCOL_MINOR = 4, PROTOCOL = 2, PREFIX = "GGames", TITLE = "AzeCaught", VERSION = "0.0.0-test",
        SlashCommands = {}, IS_DEVELOPMENT_BUILD = options and options.development or nil,
        Print = function() end }   -- same values as Core/Base/Init.lua (tests/test_load.lua pins them)
    Harness.clock = (options and options.now) or 1000
    GetServerTime = function() return Harness.clock end
    loadFreshLibrary()
    for _, path in ipairs(Harness.PURE_FILES) do loadAddonFile(addon, path) end
    addon.Store.Init({})
    return addon
end

-- Loads `savedVariables` the way a login does: Store.Init (ADDON_LOADED), then the character `name` is bound
-- (PLAYER_LOGIN; default: the saved `me`, else "Me-R"). Returns the character's state (.caught, .runner, .lanes, the
-- pending marks), the load status and the whole saved table.
---@param addon table
---@param savedVariables table|nil
---@param name? string
---@return table character
---@return string status
---@return table savedVariables
function Harness.load(addon, savedVariables, name)
    local me = name or (type(savedVariables) == "table" and savedVariables.me) or "Me-R"
    local loaded, status = addon.Store.Init(savedVariables)
    addon.Store.BindCharacter(me)
    return addon.Store.Character(), status, loaded
end

---@param actual any
---@param expected any
---@param message? string
function Harness.equal(actual, expected, message)
    if actual ~= expected then
        error((message or "values differ") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end

---@param value any
---@param message? string
function Harness.truthy(value, message) if not value then error(message or "expected truthy", 2) end end

local testFiles, seenFiles = {}, {}
local listing = io.popen('dir /b tests\test_*.lua 2>nul || ls tests/test_*.lua')
for line in listing:lines() do
    local fileName = line:match("test_[%w_]+%.lua")
    local only = os.getenv("GG_TEST")   -- run only the test files whose name contains this
    if only and only ~= "" and fileName and not fileName:find(only, 1, true) then fileName = nil end
    if fileName and not seenFiles[fileName] then seenFiles[fileName] = true; testFiles[#testFiles + 1] = "tests/" .. fileName end
end
listing:close()
table.sort(testFiles)

local passedCount, failedCount = 0, 0
for _, testFile in ipairs(testFiles) do
    local suite = dofile(testFile)
    local testNames = {}
    for testName in pairs(suite) do testNames[#testNames + 1] = testName end
    table.sort(testNames)
    for _, testName in ipairs(testNames) do
        local ok, errorMessage = pcall(suite[testName], Harness)
        if ok then passedCount = passedCount + 1
        else failedCount = failedCount + 1; print("FAIL " .. testFile .. " :: " .. testName .. "\n     " .. tostring(errorMessage)) end
    end
end
print(("%d passed, %d failed"):format(passedCount, failedCount))
os.exit(failedCount == 0 and 0 or 1)
