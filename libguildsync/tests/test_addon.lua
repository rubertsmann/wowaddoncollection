-- Addon: identity, build flag, slash dispatcher and diagnostic commands shared by ProfessionShare and GuildGames.
local MAJOR = "LibGuildSync-1.0"

-- Runs `body(lib)` with the client globals Setup reads replaced: TOC metadata `tableOfContents`, a recording print and
-- SlashCmdList. Returns what was printed.
local function withClient(harness, tableOfContents, body)
    local saved = { C_AddOns = C_AddOns, GetAddOnMetadata = GetAddOnMetadata, print = print, SlashCmdList = SlashCmdList }
    local printed = {}
    C_AddOns = tableOfContents and { GetAddOnMetadata = function(_, field) return tableOfContents[field] end } or nil
    GetAddOnMetadata = nil
    print = function(text) printed[#printed + 1] = text end
    SlashCmdList = {}
    local ok, errorMessage = pcall(body, harness.library())
    for key, value in pairs(saved) do _G[key] = value end
    if not ok then error(errorMessage, 0) end
    return printed
end

local OPTIONS = { name = "ProfessionShare", prefix = "PShare", command = "ps", fallbackVersion = "0.7.3", color = "33ccff" }

return {
    ["addon: live identity from the three words; version from the TOC"] = function(harness)
        withClient(harness, { Version = "1.2.3", SavedVariables = "ProfessionShareDB" }, function(lib)
            local addon = {}
            lib.Addon.Setup(addon, "ProfessionShare", OPTIONS)
            harness.equal(addon.BUILD, "live"); harness.equal(addon.IS_DEVELOPMENT_BUILD, false)
            harness.equal(addon.VERSION, "1.2.3"); harness.equal(addon.BASE_VERSION, "1.2.3")
            harness.equal(addon.TITLE, "ProfessionShare"); harness.equal(addon.PREFIX, "PShare")
            harness.equal(addon.SAVED_VARIABLES_NAME, "ProfessionShareDB"); harness.equal(addon.FRAME_PREFIX, "ProfessionShare")
            harness.equal(addon.SLASH_COMMANDS[1], "/ps"); harness.equal(addon.SLASH_COMMANDS[2], "/professionshare")
            harness.equal(_G.SLASH_PROFESSIONSHARE1, "/ps"); harness.truthy(SlashCmdList.PROFESSIONSHARE)
        end)
    end,

    ["addon: the dev build (folder or TOC flag) is isolated; -dev is appended once"] = function(harness)
        withClient(harness, { Version = "1.2.3-dev", ["X-Build"] = " DEV ", SavedVariables = "GuildGamesDevDB" }, function(lib)
            local addon = {}
            lib.Addon.Setup(addon, "GuildGames", { name = "GuildGames", prefix = "GGames", command = "gg", fallbackVersion = "0.1.0", color = "ffcc33" })
            harness.equal(addon.BUILD, "dev", "the TOC flag alone selects dev")
            harness.equal(addon.VERSION, "1.2.3-dev")
            harness.equal(addon.TITLE, "GuildGames (dev)"); harness.equal(addon.PREFIX, "GGamesDev")
            harness.equal(addon.SAVED_VARIABLES_NAME, "GuildGamesDevDB"); harness.equal(addon.FRAME_PREFIX, "GuildGamesDev")
            harness.equal(addon.SLASH_COMMANDS[1], "/ggd"); harness.equal(addon.SLASH_COMMANDS[2], "/guildgamesdev")
            harness.truthy(SlashCmdList.GUILDGAMESDEV and not SlashCmdList.GUILDGAMES, "only the dev slash key")
        end)
        withClient(harness, nil, function(lib)
            local addon = {}
            lib.Addon.Setup(addon, "ProfessionShare-Dev", OPTIONS)
            harness.equal(addon.BUILD, "dev", "the folder name alone selects dev")
            harness.equal(addon.VERSION, "0.7.3-dev", "fallback version when the client cannot read the TOC")
        end)
    end,

    ["addon: a title changes what players see, never the identity"] = function(harness)
        local options = { name = "GuildGames", title = "AzeCaught", prefix = "GGames", command = "gg", fallbackVersion = "0.1.0", color = "ffcc33" }
        local printed = withClient(harness, { SavedVariables = "GuildGamesDB" }, function(lib)
            local addon = {}
            lib.Addon.Setup(addon, "GuildGames", options)
            harness.equal(addon.TITLE, "AzeCaught")
            harness.equal(addon.SLASH_COMMANDS[1], "/gg"); harness.equal(addon.SLASH_COMMANDS[2], "/azecaught")
            harness.equal(addon.PREFIX, "GGames"); harness.equal(addon.SAVED_VARIABLES_NAME, "GuildGamesDB")
            harness.equal(addon.FRAME_PREFIX, "GuildGames"); harness.truthy(SlashCmdList.GUILDGAMES, "the slash key stays")
            addon.Print("hi")
        end)
        harness.equal(#printed, 1, "the saved global still matches"); harness.equal(printed[1], "|cffffcc33AzeCaught|r: hi")
        withClient(harness, { ["X-Build"] = "dev" }, function(lib)
            local addon = {}
            lib.Addon.Setup(addon, "GuildGames-Dev", options)
            harness.equal(addon.TITLE, "AzeCaught (dev)"); harness.equal(addon.SLASH_COMMANDS[2], "/azecaughtdev")
            harness.equal(addon.SAVED_VARIABLES_NAME, "GuildGamesDevDB"); harness.equal(addon.PREFIX, "GGamesDev")
        end)
        withClient(harness, {}, function(lib)
            local addon = {}
            lib.Addon.Setup(addon, "X", { name = "X", title = "Two Words", prefix = "X", command = "x", fallbackVersion = "1", color = "ffffff" })
            harness.equal(addon.SLASH_COMMANDS[2], "/twowords", "a slash command has no spaces")
        end)
    end,

    ["addon: a TOC that saves another global is reported; Print uses the title"] = function(harness)
        local printed = withClient(harness, { SavedVariables = "ProfessionShareDB" }, function(lib)
            lib.Addon.Setup({}, "ProfessionShare-Dev", OPTIONS)
        end)
        harness.equal(#printed, 1)
        harness.truthy(printed[1]:find("|cff33ccffProfessionShare (dev)|r: the TOC saves ProfessionShareDB", 1, true), printed[1])
    end,

    ["addon: the slash dispatcher toggles, runs a word, or lists the words"] = function(harness)
        local printed = withClient(harness, {}, function(lib)
            local addon, toggled, received = {}, 0, nil
            lib.Addon.Setup(addon, "ProfessionShare", OPTIONS)
            addon.UI = { Toggle = function() toggled = toggled + 1 end }
            addon.SlashCommands.zeta = function(arguments) received = arguments end
            addon.SlashCommands.alpha = function() end
            SlashCmdList.PROFESSIONSHARE("  ")
            harness.equal(toggled, 1)
            SlashCmdList.PROFESSIONSHARE("ZETA  some words ")
            harness.equal(received, "some words")
            SlashCmdList.PROFESSIONSHARE("nope")
        end)
        harness.truthy(printed[#printed]:find("/ps [alpha|zeta]", 1, true), printed[#printed])
    end,

    ["addon: diagnostic commands read the channel, the log and the trace at use time"] = function(harness)
        local printed = withClient(harness, {}, function(lib)
            local addon = {}
            lib.Addon.Setup(addon, "ProfessionShare", OPTIONS)
            lib.Addon.AddDiagnosticCommands(addon)
            local helloCount = 0
            addon.PROTOCOL_MAJOR, addon.PROTOCOL_MINOR = 2, 3
            addon.Communication = { active = false, rejected = 1, queue = { 1 }, chunksSent = 4, chunksReceived = 5, sendFailures = 0,
                roster = { a = true }, hints = { count = 2 }, RequestHello = function() helloCount = helloCount + 1 end }
            local _, trace = harness.logAndTrace(lib)
            addon.Trace = trace
            addon.db = { debug = { "one", "two", "three" } }
            addon.SlashCommands.comm()
            addon.SlashCommands.hello()
            harness.equal(helloCount, 0, "no HELLO while inactive")
            addon.Communication.active = true
            addon.SlashCommands.hello()
            harness.equal(helloCount, 1)
            addon.SlashCommands.debug("2")
            addon.SlashCommands.trace("5")
        end)
        harness.truthy(printed[1]:find("comm: active=false protocol=2.3 sent=0 received=0 dropped=0 rejected=1 queue=1 chunks out/in=4/5 send failures=0 roster=1 incompatible peers=2", 1, true), printed[1])
        harness.truthy(printed[2]:find("comm: my build ?/" .. LibStub(MAJOR).MINOR, 1, true), printed[2])   -- my build
        harness.truthy(printed[3]:find("member builds seen: none yet", 1, true), printed[3])
        harness.truthy(printed[4]:find("not active", 1, true))
        harness.truthy(printed[5]:find("hello sent", 1, true))
        harness.equal(printed[6], "two"); harness.equal(printed[7], "three")
    end,

    ["addon: a MINOR 1 copy without Addon.lua is upgraded by the current copy that brings it"] = function(harness)
        harness.unloadLibrary()
        harness.loadLibrary(function(source, path)
            source = source:gsub('local MAJOR, MINOR = "LibGuildSync%-1%.0", %d+', 'local MAJOR, MINOR = "LibGuildSync-1.0", 1')
            source = source:gsub('lib:Module%("(%w+)", %d+%)', 'lib:Module("%1", 1)')
            if path:find("Addon.lua", 1, true) then return "" end   -- the MINOR 1 copy has no such file
            return source
        end)
        harness.equal(LibStub(MAJOR).Addon, nil)
        harness.loadLibrary()
        local lib = LibStub(MAJOR)
        harness.equal(lib.MINOR, 13)
        harness.equal(type(lib.Addon.Setup), "function")
    end,
}
