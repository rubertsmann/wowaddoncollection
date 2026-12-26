-- Load-time smoke test: every file in the TOC compiles and runs its top level against stubbed WoW globals, in TOC order,
-- for the live and the dev identity; the window builds and a flip and a spin run. It does NOT replace testing in the game.
local function slurp(path)
    local handle = assert(io.open(path, "rb"), path)
    local text = handle:read("*a"); handle:close()
    return text
end

-- Universal widget stub: every method returns the stub itself, except the few that must return plain values.
local PLAIN = { GetStringWidth = 40, GetWidth = 100, GetHeight = 20, GetText = "", IsShown = false, GetEffectiveScale = 1,
    GetCenter = 0, GetNumPoints = 0, GetAlpha = 1, GetFrameLevel = 1 }
-- Textures and font strings are the frame itself by default; a test that hides one on its own sets this.
local separateRegions = false
local function stub()
    local widget = {}
    local shown, text, scripts = false, "", {}
    return setmetatable(widget, {
        __index = function(_, key)
            if key == "IsShown" then return function() return shown end end
            if key == "SetText" then return function(_, value) text = value == nil and "" or tostring(value) return widget end end
            if key == "GetText" then return function() return text end end
            if key == "SetScript" then return function(_, name, handler) scripts[name] = handler return widget end end
            if key == "GetScript" then return function(_, name) return scripts[name] or widget end end
            if key == "Show" then return function() shown = true end end
            if key == "Hide" then return function() shown = false end end
            if key == "SetShown" then return function(_, value) shown = value and true or false end end
            if key == "GetFontString" then return function() return nil end end
            if separateRegions and (key == "CreateTexture" or key == "CreateFontString") then return function() return stub() end end
            return function()
                local value = PLAIN[key]
                if value == nil then return widget end
                return value
            end
        end,
        __call = function() return widget end,
    })
end

local function tocFiles(path)
    local files = {}
    for line in slurp(path):gmatch("[^\r\n]+") do
        if not line:match("^%s*#") and line:match("%.lua%s*$") then files[#files + 1] = (line:gsub("^%s+", ""):gsub("%s+$", ""):gsub("\\", "/")) end
    end
    return files
end

-- the standard minimap-button libraries (LibDBIcon and what it needs) run against the stubs too; the other Libs are
-- loaded by tests/run.lua
local function isMinimapLibrary(file)
    return file:match("^Libs/CallbackHandler%-1%.0/") or file:match("^Libs/LibDataBroker%-1%.1/") or file:match("^Libs/LibDBIcon%-1%.0/")
end

local function withStubs(body)
    local saved = {}
    local globals = { CreateFrame = function() return stub() end, UIParent = stub(), Minimap = stub(), GameTooltip = stub(), UISpecialFrames = {},
        SlashCmdList = {}, print = function() end, C_ChatInfo = { RegisterAddonMessagePrefix = function() return true end,
            SendAddonMessage = function() return 0 end },
        C_Timer = { After = function() end, NewTicker = function() return stub() end } }
    for key, value in pairs(globals) do saved[key] = _G[key]; _G[key] = value end
    local ok, errorMessage = pcall(body)
    for key in pairs(globals) do _G[key] = saved[key] end
    if not ok then error(errorMessage, 0) end
end

return {
    ["load: the TOC lists every addon file in Core, UI and Locales"] = function(harness)
        local listed = {}
        for _, file in ipairs(tocFiles("GuildGames.toc")) do listed[file] = true; assert(io.open(file, "rb"), "TOC lists missing file " .. file):close() end
        local listing = io.popen('dir /b /s Core\\*.lua UI\\*.lua Locales\\*.lua 2>nul || find Core UI Locales -name "*.lua"')
        for line in listing:lines() do
            local path = "/" .. line:gsub("\\", "/")
            local relative = path:match(".*/(Core/[%w_/]+%.lua)$") or path:match(".*/(UI/[%w_/]+%.lua)$")
                or path:match(".*/(Locales/[%w_/]+%.lua)$")
            if relative then harness.truthy(listed[relative], relative .. " exists but is not in GuildGames.toc") end
        end
        listing:close()
        harness.truthy(slurp("GuildGames.toc"):find("Libs\\LibGuildSync\\LibGuildSync.xml", 1, true), "the TOC must load the library")
    end,

    ["load: all TOC files run in order for both identities; the window builds, a flip and a spin run"] = function(harness)
        withStubs(function()
            for _, folderName in ipairs({ "GuildGames", "GuildGames-Dev" }) do
                local addon = {}
                for _, file in ipairs(tocFiles("GuildGames.toc")) do
                    if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)(folderName, addon) end
                end
                local development = folderName:find("Dev", 1, true) ~= nil
                harness.equal(addon.IS_DEVELOPMENT_BUILD, development)
                harness.equal(addon.PREFIX, development and "GGamesDev" or "GGames")
                harness.equal(addon.SAVED_VARIABLES_NAME, development and "GuildGamesDevDB" or "GuildGamesDB")
                harness.equal(addon.PROTOCOL_MAJOR, 2); harness.equal(addon.PROTOCOL_MINOR, 6); harness.equal(addon.Store.SCHEMA, 4)
                harness.equal(type(addon.SlashCommands.ch), development and "function" or "nil", "the challenge dev commands exist only in the dev build")
                -- the key binding's globals carry this build's names (live + dev installed together)
                local binding = addon.Catcher.BindingNames(development)
                harness.equal(binding.name, development and "AZECAUGHT_THROW_DEV" or "AZECAUGHT_THROW")
                harness.equal(binding.func, development and "GuildGamesDevAzeCaughtThrow" or "GuildGamesAzeCaughtThrow")
                harness.equal(type(rawget(_G, binding.func)), "function", binding.func)
                harness.truthy(rawget(_G, "BINDING_NAME_" .. binding.name) and rawget(_G, "BINDING_HEADER_" .. binding.header), "binding labels")
                harness.truthy(addon.UI and addon.GamesTab and addon.SlotMachine and addon.Communication and addon.Sync, "namespace incomplete")
                addon.Store.Init({})
                addon.Store.db.me = "A-R"
                local okToggle, toggleError = pcall(addon.UI.Toggle)
                harness.truthy(okToggle, "opening the pet view failed: " .. tostring(toggleError))
                harness.truthy(addon.PetView.widgets.frame, "the default start mode builds the pet view")
                harness.truthy(addon.PetView.widgets.trainButton and addon.PetView.widgets.trainMenu, "the pet view has the training button and menu")
                harness.equal(#(function() local list = {} for _, icon in pairs(addon.PetView.widgets.trainIcons) do list[#list + 1] = icon end return list end)(), 4,
                    "four stat icons in the training menu")
                local okFull, fullError = pcall(addon.UI.SetMode, "full")
                harness.truthy(okFull, "building the window failed: " .. tostring(fullError))
                -- the full window comes back after a loading screen, /reload or logout when it was open, not when the
                -- player closed it (the stub frames run no OnHide script: NoteFullHidden stands in for it)
                do
                    local UI, window = addon.UI, addon.UI.parts.window
                    harness.equal(addon.db.ui.windowOpen, true, "opening the full window remembers it as open")
                    UI.OnWorldLeft(); window:Hide(); UI.NoteFullHidden()
                    harness.equal(addon.db.ui.windowOpen, true, "the client closing it while the world is left keeps it open")
                    UI.OnWorldEntered()
                    harness.truthy(window:IsShown(), "open again once the world has loaded")
                    local realShowFull, opened = UI.ShowFull, 0
                    UI.ShowFull = function() opened = opened + 1; realShowFull() end
                    UI.OnWorldEntered()
                    harness.equal(opened, 0, "already open: not opened (faded in) a second time")
                    window:Hide(); UI.NoteFullHidden()
                    harness.equal(addon.db.ui.windowOpen, nil, "closed by the player (Escape): remembered as closed")
                    UI.OnWorldLeft(); UI.OnWorldEntered()
                    harness.truthy(not window:IsShown(), "closed by the player: stays closed after a loading screen")
                    addon.db.ui.windowOpen = true; addon.db.ui.petView.mode = "minimal"
                    UI.OnWorldEntered()
                    harness.equal(opened, 0, "the pet view is the chosen mode: the full window is not opened as well")
                    UI.ShowFull = realShowFull
                    addon.db.ui.petView.mode = "full"; UI.ShowFull()
                end
                -- the world map, the game menu, the flight map and the death close special frames: the window opens again
                -- on the next frame; Escape (no mark in that frame), Escape while dead and a hide during the fade close it
                do
                    local UI, UIHelpers, window = addon.UI, addon.UIHelpers, addon.UI.parts.window
                    local realAfter, realClock, waiting, now = C_Timer.After, addon.Api.Clock, {}, 100
                    C_Timer.After = function(_, callback) waiting[#waiting + 1] = callback end
                    addon.Api.Clock = function() return now end
                    local function nextFrame() now = now + 0.02; local list = waiting; waiting = {}; for _, run in ipairs(list) do run() end end
                    local function clientHide(by, markFirst)
                        if markFirst then UIHelpers.MarkClientClose(by) end
                        window:Hide(); UI.NoteFullHidden()
                        if not markFirst then UIHelpers.MarkClientClose(by) end
                        nextFrame()
                    end
                    harness.truthy(window:IsShown())
                    for _, case in ipairs({ { "map", false }, { "menu", false }, { "taxi", true }, { "death", true } }) do
                        clientHide(case[1], case[2])
                        harness.truthy(window:IsShown(), case[1] .. ": open again")
                        harness.equal(addon.db.ui.windowOpen, true, case[1] .. ": still remembered as open")
                    end
                    UIHelpers.MarkClientClose("death"); nextFrame()
                    window:Hide(); UI.NoteFullHidden(); nextFrame()
                    harness.truthy(not window:IsShown(), "Escape while dead closes it")
                    harness.equal(addon.db.ui.windowOpen, nil)
                    UI.ShowFull(); window:SetAlpha(1)
                    UI.closing = true
                    clientHide("map", false)
                    harness.truthy(not window:IsShown(), "a map during the closing fade keeps it closed")
                    UI.closing = false
                    UI.ShowFull()
                    addon.db.ui.petView.mode = "minimal"
                    clientHide("map", false)
                    harness.truthy(not window:IsShown(), "switched to the pet view: not opened again")
                    addon.db.ui.petView.mode = "full"; UI.ShowFull()
                    harness.equal(#addon.AzeCaught.JournalLines(20, "window.hidden") > 0, true, "every hide is in the journal")
                    UIHelpers.WatchClientPanels()
                    C_Timer.After, addon.Api.Clock = realAfter, realClock
                end
                -- the pet view's "always open": the pet view is no special frame (Escape, map, menu, death leave it
                -- alone); closing the full window by Escape or its x brings the pet view back; the client's closes still
                -- reopen the full window; /gg and a close during the fade hide everything; off, Escape closes all
                do
                    local UI, UIHelpers, PetView, window = addon.UI, addon.UIHelpers, addon.PetView, addon.UI.parts.window
                    local realAfter, realClock, waiting, now = C_Timer.After, addon.Api.Clock, {}, 200
                    C_Timer.After = function(_, callback) waiting[#waiting + 1] = callback end
                    addon.Api.Clock = function() return now end
                    local function nextFrame() now = now + 0.02; local list = waiting; waiting = {}; for _, run in ipairs(list) do run() end end
                    local function escape() window:Hide(); UI.NoteFullHidden(); nextFrame() end
                    for _, name in ipairs(UISpecialFrames) do
                        harness.truthy(name ~= addon.FRAME_PREFIX .. "PetView", "the pet view is not closed by Escape or the client")
                    end
                    harness.equal(PetView.Settings().neverClose, false, "off by default")
                    PetView.Set("neverClose", true)
                    harness.equal(addon.db.ui.petView.neverClose, true)
                    UI.ShowFull(); PetView.Hide(false)
                    harness.truthy(window:IsShown() and not PetView.IsShown())
                    escape()
                    harness.truthy(PetView.IsShown(), "always open: Escape on the full window brings the pet view back")
                    harness.equal(addon.db.ui.petView.mode, "minimal")
                    harness.truthy(not window:IsShown())
                    UI.ShowFull()
                    harness.truthy(not PetView.IsShown(), "the full window takes the pet view's place")
                    UIHelpers.MarkClientClose("map"); window:Hide(); UI.NoteFullHidden(); nextFrame()
                    harness.truthy(window:IsShown() and not PetView.IsShown(), "the map: the full window opens again, not the pet view")
                    UI.CloseFull()
                    harness.truthy(PetView.IsShown() and not window:IsShown(), "the x: back to the pet view")
                    escape()
                    harness.truthy(PetView.IsShown(), "a hide of the already closed window changes nothing")
                    UI.ShowFull()
                    UI.closing = true; escape(); UI.closing = false
                    harness.truthy(not PetView.IsShown(), "a hide during the closing fade (/gg) stays closed")
                    UI.ShowFull(); UI.Toggle()
                    harness.truthy(not UI.IsShown(), "/gg hides both")
                    UI.SetMode("minimal"); UI.Toggle()
                    harness.truthy(not UI.IsShown(), "/gg hides the pet view")
                    UI.OnWorldLeft(); UI.ShowFull(); escape(); UI.leavingWorld = false
                    harness.truthy(not PetView.IsShown(), "a loading screen: the full window is remembered, the pet view not opened")
                    PetView.Set("neverClose", false)
                    UI.ShowFull(); escape()
                    harness.truthy(not PetView.IsShown() and not window:IsShown(), "off: Escape closes the window, nothing comes back")
                    UI.ShowFull(); UI.CloseFull()
                    harness.truthy(not UI.IsShown(), "off: the x closes everything")
                    addon.db.ui.petView.mode = "full"; UI.ShowFull()
                    C_Timer.After, addon.Api.Clock = realAfter, realClock
                end
                harness.truthy(addon.GamesTab.widgets.coinButton, "the coin flip was not built (see Log: window.games)")
                harness.truthy(addon.SlotMachine.widgets.leverKnob, "the slot machine was not built (see Log: games.slots)")
                addon.GamesTab.ReadStake = function() return 10000 end   -- the stub boxes hold no text
                local okFlip, flipError = pcall(addon.GamesTab.Flip)
                harness.truthy(okFlip, "flipping failed: " .. tostring(flipError))
                harness.truthy(addon.Games.Get("A-R"), "the flip was stored")
                addon.GamesTab.state.flipping = false
                addon.GamesTab.SelectGame("slots")
                local okSpin, spinError = pcall(addon.SlotMachine.Spin)
                harness.truthy(okSpin, "spinning failed: " .. tostring(spinError))
                harness.truthy(addon.SurvivorArena.widgets.startButton, "the survivor arena was not built (see Log: games.survivor)")
                addon.SlotMachine.state.spinning = false
                addon.GamesTab.SelectGame("survivor")
                addon.SurvivorArena.widgets.stake.Read = function() return 10000 end
                local okRun, runError = pcall(function()
                    assert(addon.SurvivorArena.Start(), "no run")
                    for _ = 1, 400 do
                        addon.SurvivorArena.Update(0.1)
                        local open = addon.SurvivorArena.state.run
                        if open and open.choices then
                            -- the relation map opens from the menu, moves its dots, and the pick closes it
                            assert(addon.SurvivorArena.widgets.mapButton:IsShown(), "the menu shows no map button")
                            addon.SurvivorMap.Toggle(open)
                            assert(addon.SurvivorMap.IsShown(), "the relation map did not open")
                            addon.SurvivorMap.Update(0.1)
                            addon.SurvivorArena.Choose(1)
                            assert(not addon.SurvivorMap.IsShown(), "a pick left the relation map open")
                        end
                    end
                    if addon.SurvivorArena.state.run then addon.SurvivorArena.Start() end   -- give up
                end)
                harness.truthy(okRun, "the survivor run failed: " .. tostring(runError))
                harness.truthy(addon.Games.Get("A-R").tower, "the run was stored")
                harness.truthy(addon.SurvivorArena.widgets.pet, "the survivor companion model was built")
                -- the runner: locked without a companion; a run without input crashes and is booked
                addon.GamesTab.SelectGame("runner")
                harness.equal(addon.GamesTab.state.game, "runner")
                harness.truthy(addon.RunnerView.widgets.startButton, "the runner was not built (see Log: games.runner)")
                local selectedForDash = false
                local okDash, dashError = pcall(function()
                    local AzeCaught = addon.AzeCaught
                    if not AzeCaught.Active() then
                        selectedForDash = true
                        assert(addon.RunnerView.Start() == nil, "a run started without a companion")
                        local entry = AzeCaught.NoteFound({ npc = 299, name = "Young Wolf", level = 2, classification = "normal" }, addon.Utility.Now())
                        entry.caught = 1
                        assert(AzeCaught.Select(299, 1))
                    end
                    assert(addon.RunnerView.Start(), "no run")
                    assert(addon.GamesTab.IsBusy(), "the switch is locked during a run")
                    for _ = 1, 400 do
                        addon.RunnerView.Update(0.05)
                        if not addon.RunnerView.state.run then break end
                    end
                end)
                harness.truthy(okDash, "the runner run failed: " .. tostring(dashError))
                harness.equal(addon.RunnerView.state.run, nil, "a run without input ends")
                harness.truthy(addon.Games.Get("A-R").runner, "the runner section was stored")
                harness.equal(addon.GamesTab.IsBusy(), false)
                harness.truthy(pcall(addon.GamesTab.Refresh), "the runner board refreshes")
                -- Companion Surfer: a free run without input crashes and is booked; a staked run given up loses the stake
                addon.GamesTab.SelectGame("lanes")
                harness.equal(addon.GamesTab.state.game, "lanes")
                local View = addon.LaneRunnerView
                harness.truthy(View.widgets.startButton, "Companion Surfer was not built (see Log: games.lanes)")
                local okLanes, lanesError = pcall(function()
                    View.state.targetIndex = 0
                    assert(View.Start(), "no free run")
                    assert(addon.GamesTab.IsBusy(), "the switch is locked during a run")
                    for _ = 1, 2000 do
                        View.Update(0.05)
                        if not View.state.run then break end
                    end
                    assert(View.state.run == nil, "a run without input ends")
                    View.state.targetIndex = 1
                    View.widgets.stake.Read = function() return 10000 end   -- the stub boxes hold no text
                    local run = assert(View.Start(), "no staked run")
                    assert(addon.Store.Character().dashPending and addon.Store.Character().dashPending.c == 10000, "the stake is pending")
                    View.Update(0.05)
                    View.Start()   -- give up
                    assert(View.state.run == nil and run.finished, "given up")
                end)
                harness.truthy(okLanes, "the Companion Surfer run failed: " .. tostring(lanesError))
                harness.truthy(addon.Games.Get("A-R").lanes, "the Companion Surfer section was stored")
                harness.equal(addon.Games.Get("A-R").dash.total.losses, 1, "the given-up stake is lost")
                harness.equal(addon.Store.Character().dashPending, nil)
                -- a dev scene (a frozen hand-made run) draws and journals without an error, then the track comes back
                local okScene, sceneError = pcall(function()
                    local sceneRun = addon.LaneRunner.New(1)
                    sceneRun.distance = 200
                    sceneRun.course.obstacles = { { id = 1, kind = "train", lane = 0, z = 210, previousZ = 210, length = 16 },
                        { id = 2, kind = "high", lane = 1, z = 205, previousZ = 205, length = addon.LaneRunner.BARRIER_DEPTH } }
                    sceneRun.course.coins = { { id = 3, lane = 0, z = 215, y = 3.8 } }
                    View.PreloadProps()
                    local lines = {}
                    View.ShowScene(sceneRun, "scene", function(line) lines[#lines + 1] = line end)
                    assert(#lines >= 1, "the scene journals at least the runner line")
                    View.Update(0.05)
                    View.ShowScene(nil)
                    assert(View.state.scene == nil)
                end)
                harness.truthy(okScene, "the Companion Surfer dev scene failed: " .. tostring(sceneError))
                harness.equal(addon.GamesTab.IsBusy(), false)
                harness.truthy(pcall(addon.GamesTab.Refresh), "the Companion Surfer board refreshes")
                if selectedForDash then addon.AzeCaught.ClearActive(); addon.AzeCaught.State().collection[299] = nil end
                harness.truthy(pcall(addon.UI.Refresh), "refreshing failed")
                harness.truthy(addon.UI.parts.sidebar and addon.UI.parts.stage, "the overlay window has a stage and a sidebar")
                harness.truthy(addon.UI.parts.grip and addon.UI.parts.mover, "the scale grip or move handle was not built (see Log: window.grip)")
                harness.truthy(type(addon.GamesTab.widgets.gameButtons.coin.gameIcon) == "table", "the game switch has icons")
                -- the corner follows the cursor: 1.5 times the window's width away is scale 1.5, clamped to the minimum
                -- and the maximum
                harness.equal(addon.UI.ScaleForCorner(100, 800, 100 + 300 * 1.5, 800 - 10), 1.5)
                harness.equal(addon.UI.ScaleForCorner(100, 800, 100 + 300 * 5, 800), addon.UI.MAXIMUM_SCALE)
                harness.equal(addon.UI.ScaleForCorner(100, 800, 90, 810), addon.UI.MINIMUM_SCALE)
                harness.equal(addon.db.ui.sidebarOpen, false, "the leaderboard sidebar starts closed")
                harness.truthy(pcall(addon.UI.ToggleSidebar), "toggling the sidebar failed")
                harness.equal(addon.db.ui.sidebarOpen, true)
                harness.truthy(pcall(addon.UI.ToggleSidebar)); harness.equal(addon.db.ui.sidebarOpen, false)
                -- AzeCaught: the panel builds, every view, care, the commands and the ticker run without an error
                harness.truthy(addon.AzeCaughtPanel.widgets.model, "the AzeCaught panel was not built (see Log: caught.ui)")
                -- every model of the panel, the pet view, the arena and the team dialog is a ModelView view
                do
                    local Panel = addon.AzeCaughtPanel
                    for _, key in ipairs({ "modelView", "previewView", "guildView" }) do
                        local view = Panel.widgets[key]
                        harness.truthy(view and view.frame and view.Show, key .. " is a model view")
                        harness.equal(view.options.preset, "portrait", key .. " uses the portrait preset")
                    end
                    harness.equal(Panel.widgets.modelView.frame, Panel.widgets.model, "the frame is the view's")
                    harness.truthy(Panel.widgets.modelView.options.companion, "the companion view follows the companion")
                    harness.truthy(addon.PetView.widgets.modelView.options.companion, "so does the pet view")
                    harness.equal(addon.PetView.widgets.modelView.options.turn, false, "the pet view keeps its clicks")
                end
                addon.GamesTab.SelectGame("caught")
                harness.equal(addon.GamesTab.state.game, "caught")
                local entry = addon.AzeCaught.NoteFound({ npc = 4711, name = "Wolf", level = 5 }, 1794873600)
                entry.caught = 1
                for _, view in ipairs({ "collection", "guild", "abilities", "companion" }) do addon.AzeCaughtPanel.SelectView(view) end
                -- switching: select a row, the button asks "Stats will be reset", confirming switches
                local Panel = addon.AzeCaughtPanel
                -- without a companion only Companion and Collection open
                for _, view in ipairs({ "arena", "guild", "inventory" }) do
                    harness.equal(Panel.ViewLocked(view), true, view .. " is locked")
                    Panel.SelectView(view)
                    harness.equal(Panel.state.view, "companion", view .. " opens the companion instead")
                end
                harness.equal(Panel.ViewLocked("collection"), false); harness.equal(Panel.ViewLocked("companion"), false)
                Panel.SelectView("collection"); Panel.SelectSection("caught")
                harness.equal(Panel.state.section, "seen", "an unknown (older) section opens Seen")
                Panel.SelectRow(4711)
                harness.equal(Panel.state.previewNpc, 4711, "a click selects the row")
                harness.equal(addon.AzeCaught.Active(), nil, "a click alone does not switch")
                assert(addon.AzeCaught.MoveToParty(addon.AzeCaught.Roster()[1].uid, 1, addon.Utility.Now()))
                harness.truthy(addon.AzeCaught.Active(), "a companion in the party is active")
                harness.equal(Panel.ViewLocked("inventory"), false, "a companion unlocks the tabs")
                Panel.SelectView("inventory"); harness.equal(Panel.state.view, "inventory"); Panel.SelectView("collection")
                -- Abilities: a card opens the teach dialog; nothing changes before Learn; Learn uses the book up
                do
                    local AbilitiesView, Items = addon.AbilitiesView, addon.Items
                    Panel.SelectView("abilities")
                    harness.equal(Panel.state.view, "abilities")
                    harness.truthy(AbilitiesView.widgets.cards[1]:IsShown(), "the 4 cards show")
                    local uid = addon.AzeCaught.Active().uid
                    Items.Give("tomeRake", "test"); Items.Give("tomeEmberSpit", "test")
                    harness.equal(Items.Count("tomeRake"), 1, "a given book")
                    AbilitiesView.Refresh()
                    harness.equal(rawget(AbilitiesView.widgets, "booksHeader"), nil, "no spellbooks text next to the tabs")
                    harness.equal(rawget(AbilitiesView.widgets.tabs.books, "tooltip"), "Your spellbooks: 2", "the count in the Books tab's tooltip")
                    AbilitiesView.OpenTeach(2)
                    harness.equal(AbilitiesView.LayoutOptions().choices, 2, "two book choices")
                    -- (the stub's textures are their parent frame, so shown states are read from the rows' data)
                    harness.truthy(AbilitiesView.widgets.dialog:IsShown(), "the dialog opens over the view")
                    local choices = AbilitiesView.widgets.choices
                    harness.truthy(rawget(choices[1], "data") and rawget(choices[2], "data"), "two book rows")
                    harness.equal(rawget(choices[3], "data"), nil)
                    AbilitiesView.ChooseBook("tomeRake")
                    harness.equal(AbilitiesView.state.modal.step, "compare")
                    harness.equal(rawget(AbilitiesView.widgets.newCard, "moveID"), "rake")
                    harness.equal(rawget(AbilitiesView.widgets.oldCard, "moveID"), "block")
                    AbilitiesView.BackToBooks(); AbilitiesView.ChooseBook("tomeRake"); AbilitiesView.CloseTeach()
                    harness.equal(AbilitiesView.widgets.dialog:IsShown(), false)
                    harness.equal(table.concat(addon.DuelAbilities.MovesOf(addon.AzeCaught.Companion(uid)), ","), "attack,block,guard,focus",
                        "closing keeps everything (RF4)")
                    harness.equal(Items.Count("tomeRake"), 1)
                    AbilitiesView.OpenTeach(2); AbilitiesView.ChooseBook("tomeRake"); AbilitiesView.Learn()
                    harness.equal(table.concat(addon.DuelAbilities.MovesOf(addon.AzeCaught.Companion(uid)), ","), "attack,rake,guard,focus")
                    harness.equal(Items.Count("tomeRake"), 0, "the book is used up")
                    harness.equal(AbilitiesView.state.modal, nil)
                    AbilitiesView.OpenTeach(1); AbilitiesView.ChooseBook("tomeRake")
                    harness.equal(AbilitiesView.state.modal.step, "choose", "a book no longer owned is not chosen")
                    AbilitiesView.CloseTeach()
                    -- the Items tab: every companion item as a tile, why one is greyed, a use on the companion shown
                    local burst, bursts = addon.Animate.Burst, 0
                    addon.Animate.Burst = function() bursts = bursts + 1 end
                    local companion = addon.AzeCaught.Companion(uid)
                    AbilitiesView.SelectTab("items")
                    harness.equal(AbilitiesView.state.tab, "items")
                    local tiles = AbilitiesView.widgets.items
                    local function tileOf(id)
                        for _, tile in ipairs(tiles) do
                            local data = rawget(tile, "data")
                            if data and data.item.id == id then return data end
                        end
                    end
                    harness.equal(rawget(AbilitiesView.widgets.books[1], "data"), nil, "no book rows on the Items tab")
                    local ids = {}
                    for _, tile in ipairs(tiles) do ids[#ids + 1] = rawget(tile, "data") and rawget(tile, "data").item.id or "-" end
                    harness.equal(table.concat(ids, " "), "feast toy energyDrink heartMedallion healingDraught greaterDraught smellingSalts phoenixFeather")
                    harness.equal(tileOf("healingDraught").refusal, "none")
                    Items.Give("healingDraught", "test"); AbilitiesView.Refresh()
                    harness.equal(tileOf("healingDraught").refusal, "full", "greyed at full health")
                    harness.equal(AbilitiesView.UseItem("healingDraught"), false)
                    harness.equal(Items.Count("healingDraught"), 1, "kept")
                    addon.Wounds.Set(companion, 40); AbilitiesView.Refresh()
                    harness.equal(tileOf("healingDraught").refusal, nil)
                    harness.equal(tileOf("smellingSalts").refusal, "none")
                    harness.equal(AbilitiesView.UseItem("healingDraught"), true)
                    harness.equal(addon.Wounds.Pct(companion), 75)
                    harness.equal(Items.Count("healingDraught"), 0, "used up")
                    harness.equal(bursts, 1, "sparks on the portrait")
                    harness.truthy(tostring(AbilitiesView.widgets.statusText):find("75", 1, true), "the result line")
                    Items.Give("smellingSalts", "test"); addon.Wounds.Set(companion, 0); AbilitiesView.Refresh()
                    harness.equal(tileOf("smellingSalts").refusal, nil)
                    harness.equal(AbilitiesView.UseItem("smellingSalts"), true)
                    harness.equal(addon.Wounds.Pct(companion), 25, "revived")
                    harness.equal(bursts, 2)
                    addon.Wounds.Set(companion, 100)
                    -- a Heart Medallion and a care item on the companion shown
                    local hearts = companion.hearts
                    Items.Give("heartMedallion", "test"); AbilitiesView.Refresh()
                    harness.equal(tileOf("heartMedallion").refusal, nil)
                    harness.equal(AbilitiesView.UseItem("heartMedallion"), true)
                    harness.equal(companion.hearts, hearts + 1, "one heart more")
                    harness.equal(Items.Count("heartMedallion"), 0)
                    Items.Give("toy", "test"); companion.affection = 100; AbilitiesView.Refresh()
                    harness.equal(tileOf("toy").refusal, "full", "nothing to fill")
                    harness.equal(AbilitiesView.UseItem("toy"), false)
                    harness.equal(Items.Count("toy"), 1, "kept")
                    companion.affection = 20; AbilitiesView.Refresh()
                    harness.equal(tileOf("toy").refusal, nil)
                    harness.equal(AbilitiesView.UseItem("toy"), true)
                    harness.equal(companion.affection, 100)
                    harness.truthy(tostring(AbilitiesView.widgets.statusText):find("Squeaky Toy", 1, true), "the result line names the item")
                    AbilitiesView.SelectTab("books")
                    harness.truthy(rawget(AbilitiesView.widgets.books[1], "data"), "the books are back")
                    harness.equal(rawget(tiles[1], "data"), nil, "no item tiles on the Books tab")
                    addon.Animate.Burst = burst
                    Panel.SelectView("companion")
                    harness.equal(rawget(Panel.widgets.moveIcons[2], "moveID"), "rake", "the Companion view shows the 4 moves")
                    Panel.SelectView("inventory")
                    Panel.SelectView("collection")
                end
                -- the Collection's Duels section (the NPCs I fought) and back
                do
                    addon.NpcDuels.Finish({ npc = 6740, name = "Gastwirtin", level = 30, map = 1, classification = "normal" }, "b", {},
                        addon.Utility.Me(), addon.Utility.Now())
                    Panel.SelectView("collection")
                    Panel.SelectSection("duels")
                    harness.equal(Panel.state.section, "duels")
                    Panel.SelectRow(6740)
                    harness.equal(Panel.state.previewNpc, 6740)
                    harness.truthy(pcall(Panel.ShowSelectedOnMap), "the map button without a known place")
                    addon.NpcDuels.NoteFound({ npc = 6740, name = "Gastwirtin", level = 30, map = 1453, x = 0.5, y = 0.5 })
                    harness.truthy(pcall(Panel.ShowSelectedOnMap), "the map button with a place")
                    harness.truthy(pcall(Panel.ShowSelectedTeams), "the teams button without kept teams")
                    harness.equal(Panel.widgets.teamsDialog:IsShown(), false)
                    local npcTeam = addon.NpcDuels.Team({ npc = 6740, level = 30, map = 1453 }, "deDE")
                    addon.NpcDuels.NoteTeams({ npc = 6740, name = "Gastwirtin", level = 30, map = 1453 }, "a",
                        { a = { { npc = 3100, n = "Wolf", tl = 22, ty = 1, mv = { "rake" } } }, b = npcTeam }, nil, addon.Utility.Now())
                    Panel.ShowSelectedTeams()
                    harness.equal(Panel.widgets.teamsDialog:IsShown(), true, "the teams dialog opens")
                    -- under the tab bar and the section buttons, and inside the 376 px stage
                    harness.equal(Panel.TEAMS_TOP, -46)
                    harness.truthy(-Panel.TEAMS_TOP + Panel.TEAMS_BOX_HEIGHT <= 376, "the teams box ends inside the panel")
                    harness.equal(Panel.widgets.teamsDialog.theirRows[1]:IsShown(), true)
                    harness.equal(Panel.widgets.teamsDialog.myRows[2]:IsShown(), false, "unused rows stay hidden")
                    -- each section shows only its own actions
                    local buttons = Panel.widgets
                    harness.equal(buttons.mapButton:IsShown(), true, "duels: Show on map")
                    harness.equal(buttons.teamsButton:IsShown(), true, "duels: Duel teams")
                    Panel.SelectSection("seen")
                    harness.equal(buttons.mapButton:IsShown(), false, "seen: no map button")
                    harness.equal(buttons.teamsButton:IsShown(), false, "seen: no teams button")
                    harness.equal(buttons.teamsDialog:IsShown(), false, "leaving Duels closes the teams dialog")
                    -- the row above the list: every part apart from the next, in the panel, the box button first
                    local bar, order = Panel.CollectionBarLayout(), { "party", "seen", "duels", "dungeons" }
                    harness.truthy(bar.party.left >= 4)
                    for index = 2, #order do
                        local before, after = bar[order[index - 1]], bar[order[index]]
                        harness.truthy(before.left + before.width + 2 <= after.left, order[index] .. " touches the one before")
                    end
                    harness.truthy(bar.dungeons.left + bar.dungeons.width <= 292)
                    -- the box button opens the party view and closes it again
                    separateRegions = true   -- the window hides its page number on its own
                    buttons.partyButton:GetScript("OnClick")(buttons.partyButton)
                    separateRegions = false
                    harness.truthy(addon.CompanionBox.IsOpen()); harness.equal(addon.CompanionBox.state.mode, "party")
                    buttons.partyButton:GetScript("OnClick")(buttons.partyButton)
                    harness.truthy(not addon.CompanionBox.IsOpen())
                end
                -- the Shop's Spellbooks section: today's 4 books, buy once, the Abilities tab glows
                do
                    local ShopView, BookShop, BookShopView = addon.ShopView, addon.BookShop, addon.BookShopView
                    harness.equal(ShopView.widgets.shop.panel, nil, "the Shop is not built before it opens")
                    addon.Events.Fire("ITEMS_CHANGED"); ShopView.Refresh("shop")
                    harness.equal(addon.ShopWindow.Open(), true); ShopView.SelectSection("books")
                    harness.equal(ShopView.section, "books")
                    local day = BookShop.Today(addon.Utility.Now())
                    harness.equal(BookShopView.shownDay, day)
                    harness.truthy(rawget(BookShopView.widgets.rows[8], "offer"), "eight offers")
                    local offer = BookShop.Offers(day)[1]
                    addon.Wallet.Earn(addon.Utility.Me(), offer.price, "test", addon.Utility.Now(), "test")   -- spent again below
                    local before = addon.Items.Count(offer.bookID)
                    BookShopView.Buy(1)
                    harness.equal(addon.Items.Count(offer.bookID), before + 1, "bought")
                    harness.equal(BookShop.Sold(day, 1), true)
                    BookShopView.Buy(1)
                    harness.equal(addon.Items.Count(offer.bookID), before + 1, "once a day")
                    BookShopView.RefreshCountdown()
                    ShopView.SelectSection("items")
                    addon.ShopWindow.Close("button")
                    harness.equal(addon.ShopWindow.IsOpen(), false)
                    Panel.SelectView("collection")
                end
                Panel.SelectSection("duels"); Panel.SelectSection("seen")
                addon.AzeCaught.Active().hunger = 40
                addon.AzeCaughtPanel.Care("feed"); addon.AzeCaughtPanel.Care("pet"); addon.AzeCaughtPanel.Care("sleep")
                addon.AzeCaughtPanel.RefreshCompanion()
                -- the need bars are the care buttons: greyed out when unusable, a click cooldown
                do
                    local Panel = addon.AzeCaughtPanel
                    local companion = addon.AzeCaught.Active()
                    companion.asleep = nil; companion.affection = 60; companion.thirst = 100
                    Panel.state.careReadyAt = nil
                    Panel.RefreshCareButtons()
                    harness.equal(Panel.widgets.careButtons, nil, "no care icon buttons any more")
                    harness.equal(Panel.widgets.careBars.feed, Panel.widgets.bars.hunger, "the food bar feeds")
                    harness.equal(Panel.widgets.careBars.water, Panel.widgets.bars.thirst, "the water bar waters")
                    harness.equal(Panel.widgets.careBars.pet, Panel.widgets.bars.affection, "the petting bar pets")
                    harness.equal(Panel.widgets.careBars.sleep, Panel.widgets.bars.energy, "the energy bar sleeps")
                    harness.equal(Panel.careState.water.unusable, "full", "water greyed out when full")
                    harness.equal(Panel.widgets.careBars.water.careEnabled, false, "a full need's bar does not take clicks")
                    harness.equal(Panel.careState.pet.unusable, nil, "petting usable")
                    harness.equal(Panel.widgets.careBars.pet.careEnabled, true, "the petting bar takes clicks")
                    Panel.ClickCare("pet")
                    harness.equal(companion.affection, 100, "the click petted")
                    companion.affection = 60
                    Panel.RefreshCareButtons()
                    harness.equal(Panel.widgets.careBars.pet.careEnabled, false, "greyed out during the cooldown")
                    Panel.ClickCare("pet")
                    harness.equal(companion.affection, 60, "a second click inside the cooldown is ignored")
                    harness.truthy(addon.AzeCaught.JournalLines(1, "ui.cooldown")[1], "the ignored click is journaled")
                    Panel.state.careReadyAt = nil
                end
                -- the hover panel shows the NPC's info beside the model
                local npcID, infoEntry = addon.AzeCaughtPanel.CompanionNpc()
                local tooltipLines = {}
                local fakeTooltip = { SetOwner = function() end, Show = function() end,
                    SetText = function(_, text) tooltipLines[#tooltipLines + 1] = text end,
                    AddLine = function(_, text) tooltipLines[#tooltipLines + 1] = text end,
                    AddDoubleLine = function(_, left, right) tooltipLines[#tooltipLines + 1] = left .. " | " .. right end }
                local okInfo, lineCount = pcall(addon.AzeCaughtPanel.ShowNpcInfo, fakeTooltip, addon.AzeCaughtPanel.widgets.model, npcID, infoEntry)
                harness.truthy(okInfo and lineCount > 5, "the info panel: " .. tostring(lineCount))
                -- a guild member's companion: my entry of that NPC with their level, or (unknown NPC) no history lines
                do
                    local Panel = addon.AzeCaughtPanel
                    local guildNpc, guildEntry = Panel.GuildNpc({ npc = npcID, lvl = 77, cls = "rare", species = "Wolf" })
                    harness.equal(guildNpc, npcID); harness.equal(guildEntry.lvl, 77); harness.equal(guildEntry.cls, "rare")
                    harness.truthy(guildEntry ~= infoEntry and infoEntry.lvl ~= 77, "my collection entry is not changed")
                    local _, strangerEntry = Panel.GuildNpc({ npc = 987654, lvl = 12, cls = "elite", species = "Stranger" })
                    tooltipLines = {}
                    local okStranger, strangerCount = pcall(Panel.ShowNpcInfo, fakeTooltip, {}, 987654, strangerEntry)
                    harness.truthy(okStranger and strangerCount > 5, "the stranger's info panel: " .. tostring(strangerCount))
                    local hasHistory = false
                    for _, text in ipairs(tooltipLines) do if text == addon.Text["History"] then hasHistory = true end end
                    harness.truthy(not hasHistory, "no history for an NPC I never met")
                    harness.equal(select(2, Panel.GuildNpc(nil)), nil)
                    -- the guild panel adds the TLevel and the hearts under the subtitle
                    tooltipLines = {}
                    local okGuild = pcall(Panel.ShowGuildNpcInfo, fakeTooltip, {},
                        { npc = 987654, lvl = 12, cls = "elite", species = "Stranger", level = 27, hearts = 12 })
                    local levelLine, heartsLine
                    for _, text in ipairs(tooltipLines) do
                        if text:find(addon.Text["TLevel"] .. " | 27", 1, true) then levelLine = true end
                        if text:find(addon.Text["Hearts"] .. " | +12", 1, true) then heartsLine = true end
                    end
                    harness.truthy(okGuild and levelLine and heartsLine, table.concat(tooltipLines, " / "))
                    harness.equal(Panel.ShowGuildNpcInfo(fakeTooltip, {}, nil), nil)
                end
                -- the model returns to idle after an action and whenever the panel shows
                do
                    local Panel = addon.AzeCaughtPanel
                    local view = Panel.widgets.modelView
                    local played = {}
                    local frame = view.frame
                    rawset(frame, "HasAnimation", function() return true end)
                    rawset(frame, "SetAnimation", function(_, animationID) played[#played + 1] = animationID end)
                    local realAfter = C_Timer.After
                    local timers = {}
                    C_Timer.After = function(_, callback) timers[#timers + 1] = callback end
                    local companion = addon.AzeCaught.Active()
                    companion.asleep = nil; companion.affection = 80
                    view.Show(companion)
                    Panel.Care("pet")
                    harness.truthy(played[#played] ~= 0, "the action plays its emote")
                    for _, callback in ipairs(timers) do callback() end
                    harness.equal(played[#played], 0, "back to idle after the emote")
                    played = {}
                    view.Reload("shown")
                    harness.equal(played[#played], 0, "idle when the menu shows")
                    companion.asleep = 100; played = {}
                    view.Idle("shown")
                    harness.truthy(played[#played] ~= 0, "a sleeping companion shows its sleep animation, not the stand")
                    companion.asleep = nil
                    -- an older timer does not override a newer action
                    timers = {}
                    companion.affection = 80; Panel.Care("pet")
                    local stale = timers[1]
                    companion.affection = 80; Panel.Care("pet")
                    played = {}
                    stale()
                    harness.equal(#played, 0, "a stale timer is ignored")
                    rawset(frame, "HasAnimation", nil); rawset(frame, "SetAnimation", nil)
                    C_Timer.After = realAfter
                end
                do
                    -- the heart history opens for the companion (its care just booked hearts), toggles shut, and closes for none
                    local companion = addon.AzeCaught.Active()
                    local History = addon.HeartHistory
                    harness.equal(History.Toggle(companion.uid), true, "the heart history opens")
                    harness.truthy(History.widgets.frame:IsShown() and History.widgets.title:GetText():find(tostring(companion.hearts), 1, true),
                        "its title: " .. tostring(History.widgets.title:GetText()))
                    harness.equal(History.Toggle(companion.uid), false, "a second click closes it")
                    harness.equal(History.Open("nope"), false)
                    harness.truthy(Panel.widgets.heartButton, "the panel's hearts take a click")
                end
                addon.Catcher.Start(); addon.Catcher.OnTick(); addon.Catcher.PollThrows(); addon.Catcher.CheckDeath("target"); addon.Catcher.RefreshIcons()
                -- a catch logs the dump taken at the throw
                addon.Catcher.dumps["Creature-0-1-2-3-4711-AB"] = { at = 0, values = { name = "Wolf", creatureType = "Beast" } }
                addon.Catcher.LogCatchDump("Creature-0-1-2-3-4711-AB", { npc = 4711, chance = 0.1, roll = 0.05, reward = 20000 })
                local dumpLine = addon.AzeCaught.JournalLines(1, "catch.dump")[1] or ""
                harness.truthy(dumpLine:find("creatureType=Beast", 1, true) and dumpLine:find("roll=0.0500", 1, true), "catch dump: " .. dumpLine)
                harness.equal(addon.Catcher.dumps["Creature-0-1-2-3-4711-AB"], nil, "a logged dump is released")
                for _, command in ipairs({ "state", "log 5", "log 5 care", "wallet", "chance", "collection", "verbose on", "verbose off",
                    "notify off", "notify on", "export", "probe", "model", "dump", "", "nonsense" }) do
                    local okCommand, commandError = pcall(addon.SlashCommands.caught, command)
                    harness.truthy(okCommand, "/gg caught " .. command .. ": " .. tostring(commandError))
                end
                harness.truthy(pcall(addon.SlashCommands.catch, ""), "/gg catch")
                -- in a dungeon or raid the throw is refused with an overlay and a chat line
                local savedInstance, savedErrors, savedPrint = IsInInstance, UIErrorsFrame, addon.Print
                local overlay, chat = {}, {}
                UIErrorsFrame = { AddMessage = function(_, text) overlay[#overlay + 1] = text end }
                addon.Print = function(text) chat[#chat + 1] = text end
                for _, kind in ipairs({ "party", "raid" }) do
                    IsInInstance = function() return true, kind end
                    overlay, chat = {}, {}
                    harness.equal(addon.Catcher.Throw("target"), false, "no throw in " .. kind)
                    harness.truthy(overlay[1] and overlay[1]:find("dungeons", 1, true), "overlay in " .. kind .. ": " .. tostring(overlay[1]))
                    harness.truthy(chat[1] and chat[1]:find("dungeons", 1, true), "chat line in " .. kind .. ": " .. tostring(chat[1]))
                end
                IsInInstance = function() return false, "none" end
                overlay = {}
                addon.SlashCommands.catch("")
                harness.equal(#overlay, 0, "no dungeon overlay in the open world")
                IsInInstance, UIErrorsFrame, addon.Print = savedInstance, savedErrors, savedPrint
                -- the catch line names the creature even when the dead unit no longer tells its name: the name from
                -- the throw, else the one the collection learned earlier
                do
                    local AzeCaught = addon.AzeCaught
                    local lines = {}
                    addon.Print = function(text) lines[#lines + 1] = text end
                    for index, case in ipairs({ { thrown = "Wolf" }, { known = "Wolf" } }) do
                        local guid = "Creature-0-1-2-3-4711-0000NAME0" .. index
                        if case.known then AzeCaught.NoteFound({ npc = 4711, name = case.known }, addon.Utility.Now()) end
                        AzeCaught.lastThrowAt = nil
                        harness.truthy(AzeCaught.Throw({ guid = guid, health = 0.1, name = case.thrown }, 10, addon.Api.Clock(), addon.Utility.Now()))
                        lines = {}
                        addon.Catcher.OnDeath(guid, nil)
                        local line = lines[1] or ""
                        harness.truthy(line:find("Wolf", 1, true) and not line:find("?", 1, true), "catch line " .. index .. ": " .. line)
                    end
                    addon.Print = savedPrint
                end
                -- the icon options page: built, toggles and steps the settings, the slash command too
                local Options = addon.AzeCaughtOptions
                harness.truthy(Options.widgets.frame, "the options page was built (see Log: caught.options)")
                Options.Change("shown"); harness.equal(addon.AzeCaught.IconSettings().shown, false)
                Options.Change("shown"); harness.equal(addon.AzeCaught.IconSettings().shown, true)
                Options.Change("y", 1); harness.equal(addon.AzeCaught.IconSettings().y, 4)
                Options.Reset(); harness.equal(addon.AzeCaught.IconSettings().y, 2)
                for _, command in ipairs({ "icon", "icon off", "icon on", "icon x -10", "icon size 40", "icon reset" }) do
                    harness.truthy(pcall(addon.SlashCommands.caught, command), "/gg caught " .. command)
                end
                harness.equal(addon.AzeCaught.IconSettings().size, 26, "reset at the end")
                -- the challenge toggles: the guild chat line is opt-in (default off), banner and sound default on
                for _, key in ipairs({ "chat", "banner", "sound" }) do
                    local default = key ~= "chat"
                    harness.equal(addon.Challenges.Settings()[key], default, key .. " default")
                    Options.ToggleChallenge(key); harness.equal(addon.Challenges.Settings()[key], not default, key .. " toggled")
                    Options.ToggleChallenge(key); harness.equal(addon.Challenges.Settings()[key], default, key .. " back")
                end
                harness.truthy(Options.widgets.challengeButtons and Options.widgets.challengeButtons.sound, "the challenge toggles were built")
                -- the minimal view's layout for several companions: two icon toggles, the carousel by default
                harness.truthy(Options.widgets.layoutButtons and Options.widgets.layoutButtons.circles, "the layout toggles were built")
                harness.equal(addon.PetView.Settings().layout, "carousel")
                Options.SetLayout("circles"); harness.equal(addon.PetView.Settings().layout, "circles")
                Options.SetLayout("carousel"); harness.equal(addon.PetView.Settings().layout, "carousel")
                -- the game shows the page without an OnShow when the frame was never hidden: its refresh hook fills it
                local page = Options.widgets.frame
                local savedSize, sizeText = Options.widgets.values.size, ""
                Options.widgets.values.size = { SetText = function(_, value) sizeText = value end }
                harness.truthy(type(rawget(page, "OnRefresh")) == "function", "the options page was built to the end and has an OnRefresh hook")
                if rawget(page, "OnRefresh") then page:OnRefresh() end
                harness.equal(sizeText, "26", "the refresh hook fills the values")
                Options.widgets.values.size = savedSize
                -- The client rules: nameplates are restricted regions. Measuring one ("GetCenter():
                -- Can't measure restricted regions ... Lua Taint") and drawing a line to one ("Line:SetEndPoint(): Not
                -- allowed to depend on NamePlate1") are refused; a plain frame with ONE anchor on it works (the rope icon).
                -- The game also hides where the enemy is (UnitPosition is hidden: "position hidden"), so
                -- a wind-up plays on the player, then the lasso in a pin frame anchored to the target's plate.
                local savedNamePlate, savedCreateFrame = C_NamePlate, CreateFrame
                local plate, lockedPlate, refused, anchoredToPlate = stub(), stub(), {}, {}
                for _, restrictedPlate in ipairs({ plate, lockedPlate }) do
                    for _, method in ipairs({ "GetCenter", "GetLeft", "GetTop", "GetRect", "GetEffectiveScale", "GetSize", "GetWidth", "GetHeight" }) do
                        rawset(restrictedPlate, method, function() refused[#refused + 1] = method; error(method .. "(): Can't measure restricted regions") end)
                    end
                end
                local function restricted(region)
                    for _, method in ipairs({ "SetStartPoint", "SetEndPoint" }) do
                        rawset(region, method, function(self, _, relative)
                            if relative == plate or relative == lockedPlate then refused[#refused + 1] = method; error(method .. "(): Not allowed to depend on NamePlate1") end
                            return self
                        end)
                    end
                    rawset(region, "SetPoint", function(self, _, relative)
                        if relative == lockedPlate then error("SetPoint(): Not allowed to depend on NamePlate2") end
                        if relative == plate then anchoredToPlate[#anchoredToPlate + 1] = self end
                        return self
                    end)
                    return region
                end
                CreateFrame = function()
                    local frame = restricted(stub())
                    rawset(frame, "CreateLine", function() return restricted(stub()) end)
                    rawset(frame, "CreateTexture", function() return restricted(stub()) end)
                    return frame
                end
                local platesByUnit = { target = plate }
                C_NamePlate = { GetNamePlateForUnit = function(unit) return platesByUnit[unit] end }
                addon.Catcher.ResetEffectPins()   -- an earlier catch or slip may have built them with the plain stubs
                addon.Catcher.PlayRopeEffect("target")
                for _ = 1, 60 do addon.Animate._onUpdate(nil, 0.02) end   -- fly, land, burst
                harness.equal(table.concat(refused, ","), "", "the rope effect never measures a nameplate or draws a line to it")
                local played = addon.Catcher.lastEffect
                harness.equal(played.mode, "nameplate", tostring(played.error) .. " " .. tostring(played.why))
                harness.equal(#anchoredToPlate, 1, "exactly one frame (the landing pin) is anchored to the plate")
                -- the fail effects: escape on the target, snap where the icon was; same one-anchor rule
                addon.Catcher.PlayFailEffect("escape", "target")
                for _ = 1, 60 do addon.Animate._onUpdate(nil, 0.02) end
                harness.equal(addon.Catcher.lastFailEffect.mode, "nameplate", tostring(addon.Catcher.lastFailEffect.error))
                addon.Catcher.PlayFailEffect("snap", "target")
                for _ = 1, 60 do addon.Animate._onUpdate(nil, 0.02) end
                harness.equal(addon.Catcher.lastFailEffect.kind, "snap"); harness.equal(addon.Catcher.lastFailEffect.mode, "nameplate")
                harness.equal(#anchoredToPlate, 3, "the throw pin plus one fail pin anchoring twice, nothing else")
                addon.Catcher.OnTooSlow("Creature-0-1-2-3-77-0000000001", "Wolf")
                harness.equal(addon.Catcher.lastFailEffect.kind, "snap"); harness.equal(addon.Catcher.lastFailEffect.mode, "front", "unit unknown")
                harness.equal(table.concat(refused, ","), "", "the fail effects never measure a plate")
                -- no plate (plates off, target out of view): the landing plays in front of the player
                platesByUnit.target = nil
                addon.Catcher.PlayRopeEffect("target")
                for _ = 1, 60 do addon.Animate._onUpdate(nil, 0.02) end
                harness.equal(addon.Catcher.lastEffect.mode, "front"); harness.equal(addon.Catcher.lastEffect.why, "no nameplate")
                -- a client that refuses even the anchor: still a throw, in front, with the reason
                platesByUnit.target = lockedPlate
                addon.Catcher.PlayRopeEffect("target")
                for _ = 1, 60 do addon.Animate._onUpdate(nil, 0.02) end
                harness.equal(addon.Catcher.lastEffect.mode, "front")
                harness.truthy(addon.Catcher.lastEffect.why:find("Not allowed", 1, true), addon.Catcher.lastEffect.why)
                harness.equal(table.concat(refused, ","), "", "still nothing measured")
                C_NamePlate, CreateFrame = savedNamePlate, savedCreateFrame
                addon.Catcher.PlayRopeEffect("target")
                harness.truthy(addon.AzeCaught.JournalLines(1, "throw.effect")[1]:find("was played", 1, true),
                    "the throw effect runs: " .. tostring(addon.AzeCaught.JournalLines(1, "throw.effect")[1]))
                harness.truthy(pcall(_G.GuildGamesAzeCaughtThrow), "the key binding")
                -- kills of enemies that fought me: counted once, only for fought GUIDs
                do
                    local Api, Catcher = addon.Api, addon.Catcher
                    local savedGuid, savedDead = Api.UnitGuid, Api.IsDead
                    local guid = "Creature-0-1-2-3-88-00000000AA"
                    addon.AzeCaught.NoteFound({ npc = 88, name = "Boar" }, 1)
                    Api.UnitGuid = function() return guid end
                    Api.IsDead = function() return true end
                    harness.truthy(not Catcher.CheckKill("nameplate1"), "not fought: no kill")
                    Catcher.fought[guid] = 88
                    local okKill, counted = pcall(Catcher.CheckKill, "nameplate1")
                    local twice = Catcher.CheckKill("nameplate1")
                    Api.UnitGuid, Api.IsDead = savedGuid, savedDead
                    harness.truthy(okKill and counted, tostring(counted)); harness.truthy(not twice, "once")
                    harness.equal(addon.AzeCaught.State().collection[88].kills, 1)
                    local lines = 0
                    local tip = setmetatable({}, { __index = function() return function() lines = lines + 1 end end })
                    harness.truthy(addon.AzeCaughtPanel.ShowNpcInfo(tip, {}, 88, addon.AzeCaught.State().collection[88]) > 5)
                    -- the badges (icon based, animated): a new NPC fades in, a higher value pulses
                    local Panel = addon.AzeCaughtPanel
                    harness.truthy(Panel.widgets.historyBadges and Panel.widgets.historyBadges.kills, "badges built")
                    local boar = addon.AzeCaught.State().collection[88]
                    local okShow, mode = pcall(Panel.ShowHistoryBadges, 88, boar)
                    harness.truthy(okShow, tostring(mode)); harness.equal(mode, "new")
                    local pulsed = {}
                    local savedPulse = addon.Animate.Pulse
                    addon.Animate.Pulse = function(region) pulsed[#pulsed + 1] = region.key end
                    boar.kills = boar.kills + 1
                    local okSame, sameMode = pcall(Panel.ShowHistoryBadges, 88, boar)
                    addon.Animate.Pulse = savedPulse
                    harness.truthy(okSame, tostring(sameMode)); harness.equal(sameMode, "same")
                    harness.equal(#pulsed, 1); harness.equal(pulsed[1], "kills", "only the value that went up pulses")
                    harness.equal(Panel.ShowHistoryBadges(nil, nil), nil)
                    -- the arena view: fighter page, training, a fight from another player, the replay
                    do
                        local Arena, AzeCaught = addon.Arena, addon.AzeCaught
                        boar.caught = 1
                        if not (AzeCaught.Active() and AzeCaught.Active().npc == 88) then assert(AzeCaught.Select(88, 1)) end
                        local me = addon.Utility.Me()
                        local okView, viewError = pcall(Panel.SelectView, "arena")
                        harness.truthy(okView, "arena view: " .. tostring(viewError))
                        -- "guild" above opened the arena's Guild page (the guild list moved into the arena)
                        harness.equal(Panel.state.view, "arena"); harness.equal(addon.ArenaView.state.page, "guild")
                        -- the fighter left the arena: an old saved "fighter" page opens Guild
                        harness.truthy(pcall(addon.ArenaView.SelectPage, "fighter"))
                        harness.equal(addon.ArenaView.state.page, "guild", "no fighter page any more")
                        harness.equal(addon.ArenaView.widgets.pageButtons.fighter, nil)
                        -- the fighter block in the Companion view: four stat icons, a click trains
                        local okRefresh, refreshError = pcall(addon.ArenaView.RefreshFighter)
                        harness.truthy(okRefresh, tostring(refreshError))
                        local atkIcon = addon.ArenaView.widgets.statIcons and addon.ArenaView.widgets.statIcons.atk
                        harness.truthy(atkIcon and atkIcon.label, "the attack icon with its points label")
                        harness.equal(atkIcon.label:GetText(), "0/" .. Arena.MAXIMUM_TRAINING, "points/maximum below the icon")
                        local fighterState = addon.ArenaView.FighterState()
                        harness.truthy(fighterState and fighterState.fighter, "my companion is a fighter")
                        AzeCaught.Active().energy = 100
                        addon.Store.db.pool = addon.Store.db.pool or 0
                        local trained, trainError = pcall(addon.ArenaView.Train, "atk", function() end)
                        harness.truthy(trained, "train click: " .. tostring(trainError))
                        -- a refusal goes to the given line
                        local refusal
                        Arena.State().training = Arena.State().training or { stat = "atk", npc = AzeCaught.Active().npc, done = 1e9 }
                        harness.equal(addon.ArenaView.Train("def", function(text) refusal = text end), false, "busy while training")
                        harness.truthy(refusal and refusal:find(addon.Text["Already training."], 1, true), "the busy text: " .. tostring(refusal))
                        -- while one stat trains: its icon shows the time, the others are greyed out
                        local okFill, fillError = pcall(addon.ArenaView.RefreshFighter)
                        harness.truthy(okFill, tostring(fillError))
                        harness.truthy(addon.ArenaView.widgets.statIcons.atk.time:GetText() ~= "", "the time is on the training icon")
                        harness.equal(addon.ArenaView.widgets.statIcons.def.time:GetText(), "", "no time on the others")
                        -- the compact view's training menu: opens, shows the same, closes
                        local PetView = addon.PetView
                        harness.truthy(pcall(PetView.ToggleTraining))
                        harness.truthy(PetView.widgets.trainMenu:IsShown(), "the training menu opens")
                        harness.truthy(PetView.widgets.trainIcons.atk.time:GetText() ~= "", "the training time on the menu icon")
                        PetView.CloseTraining()
                        harness.equal(PetView.widgets.trainMenu:IsShown(), false, "and closes")
                        Arena.State().training = nil
                        -- several active companions: both carousels, the badge, the circles layout, resting with an open menu
                        do
                            local caught = AzeCaught.State()
                            local boarUid = AzeCaught.Shown().uid
                            for _, npcID in ipairs({ 9001, 9002 }) do
                                caught.collection[npcID] = { n = "Npc" .. npcID, lvl = 10, cls = "normal", disp = 0, seen = 1, caught = 1 }
                            end
                            AzeCaught.Reconcile()
                            local extra = {}
                            for _, companion in ipairs(AzeCaught.Roster()) do
                                if companion.npc == 9001 or companion.npc == 9002 then extra[#extra + 1] = companion end
                            end
                            harness.equal(#extra, 2)
                            for _, companion in ipairs(extra) do assert(AzeCaught.Activate(companion.uid, 1)) end
                            harness.truthy(pcall(Panel.SelectView, "companion"))
                            local carousel = Panel.widgets.carousel
                            -- the stub's CreateTexture returns the button itself: a badge of its own keeps hiding it apart
                            for _, button in pairs(carousel) do button.badge = stub() end
                            Panel.Refresh()
                            harness.truthy(carousel.previous:IsShown() and carousel.next:IsShown(), "the big view's arrows with several active")
                            local dots = 0
                            for _, dot in ipairs(Panel.widgets.carouselDots) do if dot:IsShown() then dots = dots + 1 end end
                            harness.equal(dots, 3, "one dot per active companion")
                            local before = caught.shownID
                            Panel.CycleCompanion(1)
                            harness.truthy(caught.shownID ~= before, "next shows another companion")
                            harness.equal(Panel.widgets.carousel.next.badge:IsShown(), false, "no badge while nobody needs care")
                            local other = AzeCaught.ActiveList()[1] ~= AzeCaught.Shown() and AzeCaught.ActiveList()[1] or AzeCaught.ActiveList()[2]
                            local hunger = other.hunger
                            other.hunger = 1
                            Panel.RefreshCarousel()
                            harness.truthy(carousel.next.badge:IsShown(), "the badge for a companion in need")
                            harness.truthy(pcall(PetView.Show)); PetView.Refresh()
                            harness.truthy(PetView.widgets.next:IsShown() and PetView.widgets.badges.next:IsShown(), "the minimal carousel and its badge")
                            other.hunger = hunger
                            -- the carousel's rectangles: inside the view, apart, above the hearts row
                            for _, count in ipairs({ 1, 2, AzeCaught.MAXIMUM_ACTIVE }) do
                                local layout = Panel.CarouselLayout(count)
                                local rects = { layout.previous, layout.next }
                                for _, dot in ipairs(layout.dots) do rects[#rects + 1] = dot end
                                for index, rect in ipairs(rects) do
                                    harness.truthy(rect.left >= 0 and rect.left + rect.width <= 300, "inside: " .. count .. "/" .. index)
                                    harness.truthy(rect.top + rect.height + 2 <= Panel.HEARTS_TOP, "above the hearts: " .. count .. "/" .. index)
                                    for other = index + 1, #rects do
                                        local b = rects[other]
                                        local apart = rect.left + rect.width + 2 <= b.left or b.left + b.width + 2 <= rect.left
                                            or rect.top + rect.height + 2 <= b.top or b.top + b.height + 2 <= rect.top
                                        harness.truthy(apart, "apart: " .. count .. "/" .. index .. "/" .. other)
                                    end
                                end
                            end
                            -- one circle each: a circle per active companion, no arrows, each spot saved
                            PetView.Set("layout", "circles")
                            PetView.Refresh()
                            local second, third = PetView.circles[2], PetView.circles[3]
                            harness.truthy(second and second.frame:IsShown() and third and third.frame:IsShown(), "a circle per active companion")
                            harness.equal(second.uid, AzeCaught.ActiveList()[2].uid)
                            harness.equal(PetView.widgets.next:IsShown(), false, "no arrows in the circles layout")
                            harness.truthy(PetView.Settings().circles[second.uid], "the new circle's spot is saved")
                            harness.equal(PetView.CareTarget(third).uid, third.uid, "a circle cares for its own companion")
                            -- resting a companion while its circle's training menu is open: the circle hides, the menu closes
                            harness.truthy(pcall(PetView.ToggleTraining, third))
                            harness.truthy(third.trainMenu:IsShown(), "the third circle's training menu opens")
                            assert(addon.AzeCaught.MoveToBox(third.uid, addon.Utility.Now()))
                            addon.Events.Fire("CAUGHT_CHANGED")
                            PetView.Refresh()
                            harness.equal(third.frame:IsShown(), false, "its circle hides")
                            harness.equal(third.trainMenu:IsShown(), false, "and its menu closes")
                            PetView.Set("layout", "carousel")
                            PetView.Refresh()
                            harness.equal(second.frame:IsShown(), false, "the carousel hides the extra circles")
                            -- back to the boar alone
                            assert(AzeCaught.Select(boarUid, 1))
                            for _, companion in ipairs(extra) do AzeCaught.Release(companion.uid) end
                            caught.collection[9001], caught.collection[9002] = nil, nil
                            harness.equal(#AzeCaught.ActiveList(), 1)
                        end
                        -- the Shop and Inventory tabs, the catch items at the target, the target frame mode
                        do
                            local Items, ShopView, CatchItems, Catcher, Api = addon.Items, addon.ShopView, addon.CatchItems, addon.Catcher, addon.Api
                            harness.equal(Panel.RestorableView("fighter"), "companion"); harness.equal(Panel.RestorableView("shop"), "inventory", "the old Shop tab")
                            harness.equal(addon.ShopWindow.Open(), true)
                            harness.equal(ShopView.widgets.shop.rows[1].itemID, "meat", "the shop lists the catalog")
                            harness.equal(ShopView.Buy("trapRare"), false, "too expensive")
                            addon.Wallet.Earn(me, 2000 * 10000, "dev", addon.Utility.Now())
                            harness.equal(ShopView.Buy("meat"), true); harness.equal(ShopView.Buy("trap"), true)
                            harness.equal(Items.Count("meat"), 1)
                            addon.ShopWindow.Close("button")
                            harness.truthy(pcall(Panel.SelectView, "inventory"))
                            harness.equal(ShopView.widgets.inventory.rows[1].itemID, "meat", "the inventory lists what I own")
                            harness.equal(ShopView.widgets.inventory.empty:IsShown(), false)
                            -- a full-health enemy as the target: the bag shows (traps need no fight)
                            local savedSnapshot, savedGuid, savedDungeon, savedPlate = Api.UnitSnapshot, Api.UnitGuid, Api.InDungeon, Api.NamePlateFor
                            local foeTarget = { guid = "Creature-0-1-2-3-4711-AB", npc = 4711, name = "Wolf", level = 10,
                                classification = "rare", health = 1, hostile = true }
                            Api.UnitSnapshot = function(unit) if unit == "target" then return foeTarget end end
                            Api.UnitGuid = function(unit) if unit == "target" then return foeTarget.guid end end
                            Api.InDungeon = function() return false end
                            Api.NamePlateFor = function() return stub() end
                            harness.truthy(pcall(Catcher.RefreshIcons))
                            harness.truthy(CatchItems.widgets.holder:IsShown() and CatchItems.widgets.bag:IsShown(), "the bag at the target")
                            harness.truthy(pcall(CatchItems.Toggle))
                            harness.truthy(CatchItems.widgets.row:IsShown(), "the item row opens")
                            local trapButton = CatchItems.widgets.itemButtons[2]
                            harness.equal(trapButton.itemID, "trap")
                            harness.truthy(trapButton.refusal, "a normal trap is greyed out on a rare enemy")
                            harness.equal(CatchItems.UseItem("trap"), false, "and refused")
                            harness.equal(Items.Count("trap"), 1, "the trap is kept")
                            foeTarget.classification = "normal"
                            local okTrap, trapped = pcall(CatchItems.UseItem, "trap")
                            harness.truthy(okTrap and trapped, "trapped: " .. tostring(trapped))
                            harness.equal(Items.Count("trap"), 0)
                            harness.truthy((addon.AzeCaught.State().collection[4711].caught or 0) >= 1, "caught without a fight")
                            harness.equal(CatchItems.widgets.holder:IsShown(), false, "a trapped enemy has no catch items any more")
                            -- the meat on a new target: the clock with the seconds left
                            foeTarget.guid, foeTarget.npc = "Creature-0-1-2-3-4712-AB", 4712
                            harness.truthy(pcall(Catcher.RefreshIcons))
                            harness.truthy(CatchItems.UseItem("meat"), "the meat is used")
                            harness.truthy(CatchItems.widgets.clock:IsShown(), "the boost clock")
                            harness.equal(CatchItems.widgets.clock.count:GetText(), "20")
                            harness.equal(CatchItems.widgets.bag:IsShown(), false, "no items left: only the clock")
                            -- /gg gift: one Final Trap; on a world boss of my own faction it is greyed out, of the other caught
                            local savedFaction = Api.PlayerFaction
                            Api.PlayerFaction = function() return "Alliance" end
                            harness.truthy(pcall(addon.SlashCommands.gift), "/gg gift")
                            harness.equal(Items.Count("trapFinal"), 1, "the gift")
                            harness.truthy(pcall(addon.SlashCommands.gift), "/gg gift again")
                            harness.equal(Items.Count("trapFinal"), 1, "only once")
                            foeTarget.guid, foeTarget.npc, foeTarget.classification = "Creature-0-1-2-3-4713-AB", 4713, "worldboss"
                            foeTarget.faction, foeTarget.fighting = "Alliance", false
                            harness.truthy(pcall(Catcher.RefreshIcons))
                            harness.truthy(pcall(CatchItems.Toggle))
                            harness.equal(CatchItems.widgets.itemButtons[1].itemID, "trapFinal")
                            harness.truthy(CatchItems.widgets.itemButtons[1].refusal, "greyed out on my own faction")
                            harness.equal(CatchItems.UseItem("trapFinal"), false, "and refused")
                            foeTarget.faction = "Horde"
                            harness.truthy(pcall(Catcher.RefreshIcons))
                            -- a broken rope effect must not swallow the message: the trap is used up
                            local savedEffect, savedPrint, told = Catcher.PlayRopeEffect, addon.Print, {}
                            Catcher.PlayRopeEffect = function() error("no nameplate") end
                            addon.Print = function(text) told[#told + 1] = tostring(text) end
                            local okUse, wasUsed = pcall(CatchItems.UseItem, "trapFinal")
                            Catcher.PlayRopeEffect, addon.Print = savedEffect, savedPrint
                            harness.truthy(okUse and wasUsed, "a world boss of the other faction, not fighting me: " .. tostring(wasUsed))
                            harness.truthy(table.concat(told, "\n"):find("you caught", 1, true), "the catch is told")
                            -- the failure is in the journal; taken out again, the journal has to be clean at the end
                            local journal, noted = addon.Store.db.debug, 0
                            for index = #journal, 1, -1 do
                                if journal[index]:find(" ERROR ", 1, true) and journal[index]:find("catcher.trapEffect", 1, true) then
                                    table.remove(journal, index)
                                    noted = noted + 1
                                end
                            end
                            harness.equal(noted, 1, "the failed effect is logged")
                            harness.equal(Items.Count("trapFinal"), 0)
                            Api.PlayerFaction = savedFaction
                            foeTarget.faction, foeTarget.fighting, foeTarget.classification = nil, nil, "normal"
                            foeTarget.guid, foeTarget.npc = "Creature-0-1-2-3-4712-AB", 4712
                            -- target frame mode: the weak target's icon is at the target frame, nameplate icons are hidden
                            local savedTargetFrame = rawget(_G, "TargetFrame")
                            rawset(_G, "TargetFrame", stub())
                            rawget(_G, "TargetFrame").GetObjectType = function() return "Frame" end
                            addon.AzeCaught.SetIconSetting("atTarget", true)
                            foeTarget.health = 0.2
                            harness.truthy(pcall(Catcher.RefreshIcons))
                            harness.truthy(Catcher.icons.target and Catcher.icons.target:IsShown(), "the rope icon at the target frame")
                            harness.equal(Catcher.IconHiddenReason(addon.AzeCaught.IconSettings(), "nameplate", foeTarget, true), "target frame mode")
                            addon.AzeCaught.SetIconSetting("atTarget", false)
                            harness.truthy(pcall(Catcher.RefreshIcons))
                            harness.equal(Catcher.icons.target:IsShown(), false, "nameplate mode: no icon for the target unit itself")
                            rawset(_G, "TargetFrame", savedTargetFrame)
                            Api.UnitSnapshot, Api.UnitGuid, Api.InDungeon, Api.NamePlateFor = savedSnapshot, savedGuid, savedDungeon, savedPlate
                            Items.Boosts().meat = nil
                            harness.truthy(pcall(Catcher.RefreshIcons))
                        end
                        local foe = { npc = 5, n = "Bear", cls = "elite", disp = 0, ty = 1, al = 3, atk = 30, def = 30, spd = 30, vit = 30, ab = "rend" }
                        local records = { ["Foe-R"] = { name = "Foe-R", caught = { c = { npc = 5 }, weeks = {} },
                            arena = { w = 0, l = 0, ver = addon.VERSION, ch = {}, an = {}, bt = {} } } }
                        -- a team needs three companions
                        AzeCaught.State().collection[AzeCaught.Active().npc].caught = 3
                        AzeCaught.Reconcile()
                        local savedRecords, savedNow = addon.Games.AllRecords, addon.Utility.Now
                        addon.Games.AllRecords = function() return records end
                        local start = savedNow()
                        -- the foe challenges me: an incoming fight with Accept
                        records["Foe-R"].arena.ch["Foe-R#" .. start] = { to = me, at = start, wg = 0, t = { foe, foe, foe } }
                        harness.truthy(pcall(addon.ArenaView.SelectPage, "fights"))
                        harness.truthy(addon.ArenaView.widgets.acceptButton, "accept is in the dialog below the list (next to the counter offer)")
                        harness.equal(addon.ArenaView.state.selected, "Foe-R#" .. start, "the incoming challenge is selected")
                        -- the selected fight in the framed box: the challenger's team as a carousel left, mine unknown yet
                        local fightCards = addon.ArenaView.widgets.fightCards
                        harness.truthy(addon.ArenaView.widgets.fightBox, "the framed fight box")
                        harness.truthy(addon.ArenaView.widgets.answerPanel:IsShown(), "the framed answer panel for an incoming challenge")
                        harness.equal(fightCards.left.fighter.n, "Bear"); harness.equal(addon.ArenaView.state.cardShown.right, nil, "their team: the note")
                        harness.equal(addon.ArenaView.state.cardShown.left, 1)
                        local okAnswer, answerError = pcall(addon.ArenaView.Decide, true)
                        harness.truthy(okAnswer, tostring(answerError))
                        harness.truthy(addon.TeamDialog.IsOpen(), "accepting opens the team dialog")
                        harness.equal(#addon.TeamDialog.state.picks, 3, "three companions picked to start with")
                        -- their team as a carousel: one fighter at a time, the arrows wrap around
                        harness.equal(addon.TeamDialog.state.shown, 1)
                        harness.equal(addon.TeamDialog.ShowTheirs(1), 2)
                        harness.equal(addon.TeamDialog.ShowTheirs(1), 3)
                        harness.equal(addon.TeamDialog.ShowTheirs(1), 1, "wraps to the first")
                        harness.equal(addon.TeamDialog.ShowTheirs(-1), 3, "wraps to the last")
                        harness.truthy(addon.TeamDialog.widgets.card:IsShown(), "the card is shown")
                        -- two carousels side by side: the challenger (the foe) left, mine right, each with its player below
                        local cards = addon.TeamDialog.widgets.cards
                        harness.equal(cards.left.owner, "theirs"); harness.equal(cards.right.owner, "mine")
                        harness.equal(cards.left.fighter.n, "Bear")
                        harness.equal(addon.TeamDialog.ShowMine(1), 2); harness.equal(addon.TeamDialog.ShowMine(-2), 3, "mine wraps too")
                        harness.truthy(cards.right.fighter, "my pick is shown")
                        addon.TeamDialog.ClearSlot(3)
                        harness.equal(addon.TeamDialog.Confirm(), false, "two are not a team")
                        addon.TeamDialog.Toggle(addon.TeamDialog.Rows()[3].uid)
                        local okConfirm, confirmed = pcall(addon.TeamDialog.Confirm)
                        harness.truthy(okConfirm and confirmed, "accepted with the team: " .. tostring(confirmed))
                        harness.truthy(Arena.State().an["Foe-R#" .. start], "accepted")
                        local savedServerTime = rawget(_G, "GetServerTime")
                        rawset(_G, "GetServerTime", function() return start + 400 end)
                        addon.Utility.Now = function() return start + 400 end
                        local okWatch, events = pcall(addon.ArenaView.Watch, "Foe-R#" .. start)
                        harness.truthy(okWatch and events and events > 0, "replay: " .. tostring(events))
                        -- the models act on every step: attack / hurt, the death once
                        local played = {}
                        local savedPlay = addon.ModelView.Play
                        addon.ModelView.Play = function(view, key, options) played[#played + 1] = tostring(key) return savedPlay(view, key, options) end
                        for _ = 1, 5 do harness.truthy(pcall(addon.ArenaView.Step)) end
                        addon.ModelView.Play = savedPlay
                        local acted = false
                        for _, key in ipairs(played) do if key == "attack" or key == "cast" or key == "hurt" or key == "critical" then acted = true end end
                        harness.truthy(acted, "the models act: " .. table.concat(played, ","))
                        local view = addon.ArenaView.widgets.replayLeft.view
                        view.Revive()
                        harness.truthy(view.Die(), "dies")
                        harness.truthy(not view.Die(), "dies once")
                        harness.equal(view.Play("hurt", { back = 0.4 }), nil, "a dead model stays dead")
                        -- the same fight watched again: the fighter stands again
                        harness.truthy(pcall(addon.ArenaView.Watch, "Foe-R#" .. start))
                        harness.equal(view.dead, false, "a re-watched fighter is alive")
                        harness.truthy(pcall(addon.ArenaView.FinishReplay)); harness.truthy(pcall(addon.ArenaView.StopReplay))
                        local okTick, tickError = pcall(addon.Catcher.ArenaTick, true)
                        harness.truthy(okTick, "arena tick: " .. tostring(tickError))
                        harness.equal(Arena.State().w + Arena.State().l, 1, "the fight was settled")
                        addon.Games.AllRecords, addon.Utility.Now = savedRecords, savedNow
                        rawset(_G, "GetServerTime", savedServerTime)
                        -- the fight request on the Fights page: the dummy in the member dropdown, Fight! opens the team
                        -- picker with my wager, Send sends it (the swords clash) and ends the guide
                        local ArenaView = addon.ArenaView
                        addon.Games.simulated[Arena.DUMMY_NAME] = Arena.DummyRecord(Arena.Fighter(AzeCaught.Active()), savedNow())
                        addon.UIHelpers.Settings().arenaGuide = nil
                        harness.equal(Panel.GuideStep(), "arena")
                        harness.truthy(pcall(Panel.SelectView, "guild")); harness.equal(Panel.GuideStep(), "request")
                        harness.truthy(pcall(ArenaView.SelectPage, "fights"))
                        harness.truthy(pcall(Panel.UpdateGuide))
                        harness.truthy(ArenaView.widgets.memberDropdown and ArenaView.widgets.requestButton, "the request row is built")
                        harness.equal(ArenaView.Request(), false, "Fight! needs a member first")
                        harness.truthy(pcall(ArenaView.ToggleMemberMenu))
                        harness.truthy(ArenaView.widgets.memberMenu:IsShown(), "the member list opens")
                        local listed
                        for _, entry in ipairs(ArenaView.Candidates()) do if entry.name == Arena.DUMMY_NAME then listed = entry end end
                        harness.truthy(listed and not listed.reason, "the dummy can be picked")
                        harness.truthy(ArenaView.PickMember(Arena.DUMMY_NAME))
                        harness.truthy(not ArenaView.widgets.memberMenu:IsShown(), "the list closes on a pick")
                        harness.truthy(ArenaView.Request(), "the team picker opens")
                        harness.truthy(addon.TeamDialog.IsOpen(), "the team picker is open")
                        harness.truthy(addon.TeamDialog.widgets.wager:IsShown(), "with my wager")
                        addon.TeamDialog.SetWager("abc"); harness.equal(addon.TeamDialog.Confirm(), false, "a bad wager stays")
                        addon.TeamDialog.SetWager(0); harness.equal(addon.TeamDialog.Confirm(), false, "below 1g stays")
                        addon.TeamDialog.SetWager(1)
                        local okSend, sentOk = pcall(addon.TeamDialog.Confirm)
                        harness.truthy(okSend and sentOk, "sent: " .. tostring(sentOk))
                        harness.truthy(not addon.TeamDialog.IsOpen(), "the picker closes")
                        local sent = 0
                        for _, challenge in pairs(Arena.State().ch) do
                            if challenge.to == Arena.DUMMY_NAME then sent = sent + 1; harness.equal(challenge.wg, 10000) end
                        end
                        harness.equal(sent, 1)
                        harness.equal(Panel.GuideStep(), nil, "the guide is done after the first request")
                        harness.equal(addon.UIHelpers.Settings().arenaGuide, "done")
                        harness.truthy(pcall(addon.Animate.FinishTween, "clash:fightRequest"), "the clash ends")
                        -- greyed members: every reason in the list, a greyed one can't be picked
                        Arena.DevMembers(addon.Games.simulated, savedNow())
                        local reasons = {}
                        for _, entry in ipairs(ArenaView.Candidates()) do if entry.reason then reasons[entry.reason] = entry.name end end
                        harness.truthy(reasons.version and reasons.fewcompanions and reasons.theybusy and reasons.offline,
                            "greyed for every reason")
                        harness.equal(ArenaView.PickMember(reasons.version), false)
                        harness.truthy(ArenaView.PickMember(Arena.DEV_SPARRING), "the sparring member can be picked")
                        ArenaView.state.opponent = nil
                        harness.truthy(ArenaView.CandidateText({ name = reasons.version, reason = "version" }) ~= "", "the hover text")
                        -- an open fight between two others: the framed bet panel, and a bet through it joins the pot
                        local openID
                        for id, fight in pairs(Arena.Fights(addon.Games.AllRecords(), me, savedNow())) do
                            if fight.state == "open" and fight.a ~= me and fight.b ~= me then openID = id end
                        end
                        harness.truthy(openID, "the fake members' fight is open")
                        ArenaView.state.selected = openID
                        harness.truthy(pcall(ArenaView.SelectPage, "fights"))
                        harness.truthy(ArenaView.widgets.betPanel:IsShown(), "the bet panel shows")
                        ArenaView.widgets.betBox:SetText("0")
                        harness.truthy(pcall(ArenaView.Bet, "a"))
                        harness.truthy(ArenaView.state.refusal and ArenaView.state.refusal.id == openID, "a refused bet: one red line in the box")
                        harness.truthy(ArenaView.widgets.betPanel:IsShown(), "the panel stays for another try")
                        ArenaView.widgets.betBox:SetText("2")
                        harness.truthy(pcall(ArenaView.Bet, "a"))
                        harness.equal(Arena.State().bt[openID].c, 20000, "the bet is placed")
                        harness.truthy(not ArenaView.widgets.betPanel:IsShown(), "after the bet the panel goes")
                        harness.truthy(ArenaView.widgets.fightCards.left.gold:IsShown() and ArenaView.widgets.fightCards.right.gold:IsShown(),
                            "both sides show their gold on the name plate")
                        harness.equal(addon.TeamDialog.GoldNumber(10000), "1"); harness.equal(addon.TeamDialog.GoldNumber(25000), "2.5")
                        harness.equal(addon.TeamDialog.GoldNumber(1500), "0.15", "the badge shows plain gold numbers")
                        -- Fights: my waiting challenge has Stop in its row and in the details; it stops
                        local stopID
                        for id, challenge in pairs(Arena.State().ch) do if challenge.to == Arena.DUMMY_NAME then stopID = id end end
                        ArenaView.state.selected = stopID
                        harness.truthy(pcall(ArenaView.SelectPage, "fights"))
                        harness.equal(ArenaView.widgets.stopButton, nil, "Stop is only in the fight row, not in the fight box")
                        local okStop, stopError = pcall(ArenaView.Withdraw, stopID)
                        harness.truthy(okStop, tostring(stopError))
                        harness.truthy(Arena.State().ch[stopID].wd, "stopped")
                        if addon.IS_DEVELOPMENT_BUILD then   -- the dev icon tools on the Fights page, each runs without an error
                            harness.truthy(ArenaView.widgets.dummyButton and ArenaView.widgets.skipButton, "dev icons built")
                            for _, word in ipairs({ "request", "accept", "decline", "skip", "crowd", "latebet", "members", "expire", "reveal", "clear" }) do
                                harness.truthy(ArenaView.widgets.devTools[word], "dev icon " .. word)
                                local okTool, toolError = pcall(addon.Catcher.DevArena, word)
                                harness.truthy(okTool, word .. ": " .. tostring(toolError))
                            end
                            harness.equal(addon.Games.simulated[Arena.DUMMY_NAME], nil, "clear removed the dummy")
                        end
                        harness.truthy(pcall(Panel.SelectView, "guild"))
                        Arena.DevClear(addon.Games.simulated)
                        Panel.state.guildRow = nil
                        harness.truthy(pcall(Panel.Refresh))
                    end
                end
                -- the identity probe: runs on any client, secret or missing functions are named, never raises
                do
                    local savedName, savedSecret = UnitName, rawget(_G, "issecretvalue")
                    local hidden = {}
                    UnitName = function() return hidden end
                    rawset(_G, "issecretvalue", function(value) return value == hidden end)
                    local okProbe, probe = pcall(addon.Api.IdentityProbe, "target")
                    UnitName = savedName; rawset(_G, "issecretvalue", savedSecret)
                    harness.truthy(okProbe, tostring(probe))
                    harness.equal(probe.UnitName, "secret")
                    harness.equal(probe["C_Secrets.ShouldUnitIdentityBeSecret"], "missing")
                    harness.truthy(pcall(addon.SlashCommands.caught, "identity"), "/gg caught identity")
                end
                -- why an icon stays hidden (none in the dungeon): every reason, journaled once per change
                do
                    local Reason, on = addon.Catcher.IconHiddenReason, { shown = true }
                    local npc = { guid = "Creature-0-1-2-3-77-0000000003", npc = 77, health = 0.2 }
                    harness.equal(Reason({ shown = false }, {}, npc, true), "turned off")
                    harness.equal(Reason(on, {}, nil, nil), "unit unreadable (GUID hidden or no unit)")
                    harness.equal(Reason(on, {}, { guid = "Player-1-2" }, true), "not an NPC")
                    harness.equal(Reason(on, {}, { guid = npc.guid, npc = 77, hostile = false }, true), "not hostile")
                    harness.equal(Reason(on, {}, { guid = npc.guid, npc = 77, health = 0.5 }, false), "health above the threshold")
                    harness.equal(Reason(on, {}, { guid = npc.guid, npc = 77 }, nil), "health hidden and not the target")
                    harness.equal(Reason(on, nil, npc, true), "no nameplate frame")
                    harness.equal(Reason(on, {}, { guid = npc.guid, npc = 77, health = 0 }, true), "dead", "health 0 with a hidden dead flag")
                    addon.AzeCaught.thrown[npc.guid] = 1
                    harness.equal(Reason(on, {}, npc, true), "already tried", "a failed throw hides the icon")
                    addon.AzeCaught.throws[npc.guid] = { at = 1, npc = 77 }
                    harness.equal(Reason(on, {}, npc, true), nil, "an armed throw keeps the icon")
                    addon.AzeCaught.thrown[npc.guid], addon.AzeCaught.throws[npc.guid] = nil, nil
                    harness.equal(Reason(on, {}, npc, true), nil)
                    local before = #addon.AzeCaught.State().journal
                    addon.Catcher.NoteIconReason("nameplate9", nil, "unit unreadable (GUID hidden or no unit)")
                    addon.Catcher.NoteIconReason("nameplate9", nil, "unit unreadable (GUID hidden or no unit)")
                    harness.truthy(addon.AzeCaught.JournalLines(1, "icon.state")[1]:find("GUID hidden", 1, true))
                    addon.Catcher.NoteIconReason("nameplate9", npc, "health above the threshold")
                    harness.truthy(#addon.AzeCaught.State().journal - before <= 1, "once per change; the normal case is not written")
                end
                -- the icon style: a plain ring before the throw, the chance's colour (falling) while the rope is out; no
                -- pulse, no ping (the health is hidden: there is no best moment before the throw); arrow until the first throw
                do
                    local shownPaths = {}
                    local picture = stub(); rawset(picture, "SetTexture", function(_, path) shownPaths[#shownPaths + 1] = path return true end)
                    local button = { border = stub(), glow = stub(), arrow = stub(), arrowGlow = stub(), arrowLabel = stub(), iconSize = 26, texture = picture,
                        SetAlpha = function(self, alpha) self.alpha = alpha end }
                    local pings, savedPlay = 0, addon.Api.PlaySoundNamed
                    addon.Api.PlaySoundNamed = function() pings = pings + 1 end
                    local caughtState = addon.AzeCaught.State()
                    local savedHint, savedFirst = caughtState.throwHintDone, caughtState.firstCatchDone
                    caughtState.throwHintDone, caughtState.firstCatchDone = nil, nil
                    local weak = { guid = "Creature-0-1-2-3-77-0000000002", health = 0.05, classification = "elite" }
                    addon.Catcher.StyleIcon(button, weak); addon.Catcher.StyleIcon(button, weak)
                    harness.truthy(not button.pulsing, "no pulse before the throw"); harness.equal(pings, 0, "no ping")
                    harness.truthy(math.abs(button.chance - 0.85) < 1e-9, "elite, best chance: " .. tostring(button.chance))
                    harness.equal(button.quality, nil, "the ring stays plain until the throw (only the tooltip names the chance)")
                    harness.truthy(button.hinting and button.arrow:IsShown(), "the arrow before the first throw")
                    caughtState.throwHintDone = true
                    addon.Catcher.StyleIcon(button, { guid = weak.guid, health = 0.3 })
                    harness.truthy(not button.hinting and not button.arrow:IsShown(), "no arrow after the first throw")
                    harness.truthy(not button.pulsing and not button.glow:IsShown(), "no glow before the throw")
                    addon.Catcher.StyleIcon(button, { guid = weak.guid, health = nil })
                    harness.truthy(math.abs(button.chance - 0.90) < 1e-9, "hidden health: the best chance still shows")
                    -- while the rope is out the ring follows the time: 2 s after the throw the chance is half way down
                    addon.AzeCaught.throws[weak.guid] = { at = addon.Api.Clock() - 2, npc = 77 }
                    addon.Catcher.StyleIcon(button, weak)
                    harness.truthy(math.abs(button.chance - 0.50) < 1e-9, "elite 2 s after the throw: " .. tostring(button.chance))
                    harness.truthy(button.quality ~= nil, "the ring takes the chance's colour while the rope is out")
                    addon.Catcher.ColorRing(button, 3)
                    harness.truthy(math.abs(button.chance - 0.15) < 1e-9, "the window's end: " .. tostring(button.chance))
                    addon.AzeCaught.throws[weak.guid] = nil
                    addon.Catcher.StyleIcon(button, weak)
                    -- catch mode: the net icon while armed, the rope again after; shaking only near the end
                    harness.equal(shownPaths[#shownPaths], addon.Catcher.ROPE_ICON)
                    addon.AzeCaught.throws[weak.guid] = { at = 100, npc = 77 }
                    addon.Catcher.StyleIcon(button, weak)
                    harness.equal(shownPaths[#shownPaths], addon.Catcher.CATCH_ICON, "catch mode shows the net"); harness.equal(button.armedAt, 100)
                    local pathCount = #shownPaths
                    addon.Catcher.StyleIcon(button, weak); harness.equal(#shownPaths, pathCount, "the texture is set once per change")
                    addon.AzeCaught.throws[weak.guid] = nil
                    addon.Catcher.StyleIcon(button, weak)
                    harness.equal(shownPaths[#shownPaths], addon.Catcher.ROPE_ICON); harness.equal(button.armedAt, nil)
                    local Shake = addon.Catcher.ShakeAmplitude
                    harness.equal(Shake(3), 0); harness.equal(Shake(1.0), 0, "still at 1 s left")
                    harness.truthy(Shake(0.5) > 1 and Shake(0.5) < Shake(0.1), "rising toward the end")
                    harness.equal(Shake(0), 5); harness.equal(Shake(-1), 5); harness.equal(Shake(nil), 0)
                    addon.Catcher.ShakeIcon(button, 4); harness.truthy(button.shaken)
                    addon.Catcher.ShakeIcon(button, 0); harness.truthy(not button.shaken, "back in place")
                    caughtState.throwHintDone, caughtState.firstCatchDone = savedHint, savedFirst
                    addon.Api.PlaySoundNamed = savedPlay
                end
                if development then
                    for _, command in ipairs({ "add", "time 30", "give 5", "force", "need hunger 10", "week", "effect", "effect escape", "effect snap target", "hint", "hint", "gender", "gender mouseover", "look", "look 4461", "dungeonprobe", "setup items", "setup boost", "setup" }) do
                        local okCommand, commandError = pcall(addon.SlashCommands.caught, command)
                        harness.truthy(okCommand, "/ggd caught " .. command .. ": " .. tostring(commandError))
                    end
                    -- /ggd caught setup: gold, every item but the boss books, a companion, the boosters with "boost"
                    harness.truthy(addon.AzeCaught.Active(), "setup leaves a companion")
                    harness.truthy(#addon.AzeCaught.Roster() >= addon.Arena.TEAM_SIZE, "setup fills the roster up to one arena team")
                    for _, item in ipairs(addon.Items.CATALOG) do
                        local bossBook = item.ability and addon.DuelAbilities.Get(item.ability).boss
                        harness.truthy(bossBook or addon.Items.Count(item.id) >= 3, "setup gives " .. item.id)
                    end
                    harness.truthy(addon.Items.CatchBoosted(addon.Utility.Now()), "setup boost starts the meat")
                    -- "/ggd reset" did nothing (only /ggd caught reset existed); the dev build takes both
                    addon.AzeCaught.State().firstCatchDone, addon.AzeCaught.State().throwHintDone = true, true
                    addon.SlashCommands.reset("")
                    harness.equal(addon.AzeCaught.State().firstCatchDone, nil, "/ggd reset gives the guaranteed first catch back")
                    harness.equal(addon.AzeCaught.State().throwHintDone, nil, "and the first-throw arrow")
                else
                    harness.equal(addon.SlashCommands.reset, nil, "the live build has no reset")
                end
                harness.truthy(pcall(addon.UI.AddCompanionTooltip, GameTooltip), "the minimap tooltip")
                addon.GamesTab.SelectGame("coin")
                local okMinimap, minimapError = pcall(addon.UI.BuildMinimapButton)
                harness.truthy(okMinimap and addon.UI.minimapButton, "the minimap button was not built: " .. tostring(minimapError))
                if development then
                    harness.truthy(addon.SlashCommands.anim and addon.SlashCommands.game, "dev commands anim/game missing")
                    harness.truthy(pcall(addon.SlashCommands.game, "sim 3"), "game sim failed")
                    harness.equal(addon.Utility.Count(addon.Store.db.games), 1, "simulated players must not be stored")
                else
                    harness.equal(addon.SlashCommands.anim, nil, "dev command in the live build")
                end
                harness.truthy(addon.SlashCommands.version and addon.SlashCommands.comm and addon.SlashCommands.clean, "slash commands missing")
                local errors = {}
                for _, line in ipairs(addon.Store.db.debug) do if line:find(" ERROR ", 1, true) then errors[#errors + 1] = line end end
                harness.equal(#errors, 0, "errors in the log: " .. table.concat(errors, " || "))
                -- a blocked action (caught in Init.lua) lands in the log with the function name
                harness.truthy(type(addon.blockedEarly) == "table", "Init.lua keeps early blocks")
                addon.OnActionBlocked({ kind = "forbidden", ["function"] = "TestFunction()", combat = "false" })
                harness.truthy(addon.Store.db.debug[#addon.Store.db.debug]:find("function=TestFunction()", 1, true), "blocked action logged")
            end
        end)
    end,

    -- live and dev installed together -> "Binding AZECAUGHT_THROW was attempted to be loaded more than
    -- once". Bindings.xml carries the live names once each (tools/pipeline.json dev.replace swaps them for the dev copy) and the code
    -- defines the binding's globals with the names of its own build.
    ["load: the key binding has its own names per build (Bindings.xml, tools/pipeline.json, Catcher.BindingNames)"] = function(harness)
        local handle = assert(io.open("Bindings.xml", "rb")); local xml = handle:read("*a"); handle:close()
        local function count(text, plain) local n, from = 0, 1
            while true do local at = text:find(plain, from, true); if not at then return n end; n, from = n + 1, at + 1 end end
        handle = assert(io.open("tools/pipeline.json", "rb")); local deploy = handle:read("*a"); handle:close()
        local live = { header = "GUILDGAMES", name = "AZECAUGHT_THROW", func = "GuildGamesAzeCaughtThrow" }
        local dev = { header = "GUILDGAMESDEV", name = "AZECAUGHT_THROW_DEV", func = "GuildGamesDevAzeCaughtThrow" }
        harness.equal(count(xml, '"' .. live.name .. '"'), 1); harness.equal(count(xml, '"' .. live.header .. '"'), 1)
        harness.equal(count(xml, "then " .. live.func .. "() end"), 1, "the binding calls the function")
        for _, value in pairs(dev) do harness.truthy(deploy:find(value, 1, true), "tools/pipeline.json dev.replace writes the dev name " .. value) end
        harness.truthy(live.name ~= dev.name and live.header ~= dev.header and live.func ~= dev.func)
    end,

    -- the generated GuildGames-Dev.toc (tools/pipeline/deploy.py) goes stale when the live TOC gains a file
    ["load: the generated GuildGames-Dev.toc (when present) lists the same files as GuildGames.toc"] = function(harness)
        local handle = io.open("GuildGames-Dev.toc", "rb")
        if not handle then return end
        handle:close()
        harness.equal(table.concat(tocFiles("GuildGames-Dev.toc"), "\n"), table.concat(tocFiles("GuildGames.toc"), "\n"),
            "GuildGames-Dev.toc is stale: run python tools/pipeline/deploy.py guildgames, then restart the game")
    end,

    -- RF5: outside a guild (or before the roster) nothing is sent and nothing fails
    ["load: not in a guild -> the channel stays inactive and a play is still stored"] = function(harness)
        local addon = harness.addon({ now = 1794873600 })
        addon.Store.db.me = "Me-R"
        addon.Api = { IsGuilded = function() return false end, GetPlayerInformation = function() return { name = "Me-R" } end }
        addon.Communication.ready = true
        addon.Communication.Start()
        harness.equal(addon.Communication.active, false)
        addon.Communication.RequestHelloSoon()
        harness.equal(#addon.Communication.queue, 0)
        harness.truthy(addon.Games.Flip("Me-R", 10000, "H", 1794873600, function() return 0.1 end))
    end,

    ["load: no file reads an unknown lowercase global (a removed local helper)"] = function(harness)
        local known = {}
        for name in ([[type pairs ipairs tostring tonumber select pcall xpcall error assert setmetatable getmetatable unpack print
            next rawget rawset math string table os debug date time tinsert wipe debugstack geterrorhandler loadstring strtrim
            debugprofilestop hooksecurefunc bit]]):gmatch("%S+") do known[name] = true end
        local unknown = {}
        for _, file in ipairs(tocFiles("GuildGames.toc")) do
            if not file:match("^Libs/") then
                local listing = assert(io.popen('luajit -bl "' .. file .. '"'))
                for name in listing:read("*a"):gmatch('GGET[^\n]-"([a-z][%w_]*)"') do
                    if not known[name] then unknown[#unknown + 1] = file .. ": " .. name end
                end
                listing:close()
            end
        end
        harness.equal(#unknown, 0, "unknown globals (missing local?): " .. table.concat(unknown, ", "))
    end,

    -- Retail-based Forever client (build 70959): registering the combat log is FORBIDDEN for addons (the "reserved for
    -- the Blizzard UI" dialog at load). No file may register it or read it.
    ["load: no file registers or reads the combat log (forbidden on this client)"] = function(harness)
        local offenders = {}
        for _, file in ipairs(tocFiles("GuildGames.toc")) do
            if not file:match("^Libs/") then
                local text = slurp(file)
                for _, forbidden in ipairs({ "COMBAT_LOG_EVENT", "CombatLogGetCurrentEventInfo" }) do
                    if text:find(forbidden, 1, true) then offenders[#offenders + 1] = file .. ": " .. forbidden end
                end
            end
        end
        harness.equal(#offenders, 0, "forbidden combat log use: " .. table.concat(offenders, ", "))
    end,

    -- secret values (in combat, in instances): reading a unit never raises, a secret reads as unknown
    ["load: unit reads survive secret values"] = function(harness)
        local addon = harness.addon({ now = 1794873600 })
        local secret = setmetatable({}, { __index = function() error("indexed a secret") end,
            __lt = function() error("compared a secret") end, __le = function() error("compared a secret") end,
            __div = function() error("arithmetic on a secret") end, __eq = function() error("compared a secret") end })
        local saved = {}
        local globals = { issecretvalue = function(value) return value == secret end, UnitExists = function() return true end,
            UnitGUID = function() return "Creature-0-1-2-3-4711-AB" end, UnitHealth = function() return secret end,
            UnitHealthMax = function() return secret end, UnitLevel = function() return secret end, UnitName = function() return secret end,
            UnitClassification = function() return secret end, UnitCanAttack = function() return secret end,
            UnitIsDead = function() return secret end }
        for key, value in pairs(globals) do saved[key] = _G[key]; _G[key] = value end
        local ok, snapshot = pcall(function()
            assert(loadfile("Core/Game/Api.lua"))("GuildGames", addon)
            return addon.Api.UnitSnapshot("target")
        end)
        for key in pairs(globals) do _G[key] = saved[key] end
        harness.truthy(ok, "UnitSnapshot raised: " .. tostring(snapshot))
        harness.truthy(snapshot, "a unit with secret details is still a unit")
        harness.equal(snapshot.npc, 4711)
        harness.equal(snapshot.health, nil, "a secret health is unknown, not a number")
        harness.equal(snapshot.dead, nil); harness.equal(snapshot.name, nil); harness.equal(snapshot.level, nil)
        harness.equal(snapshot.classification, "normal")
        harness.equal(snapshot.hostile, nil, "a secret attackability is unknown")
    end,

    -- the dungeon probe: every read hidden, missing or raising gives a status, never an error; no range call in combat
    ["load: the dungeon probe survives secret, missing and raising reads"] = function(harness)
        local addon = harness.addon({ now = 1794873600 })
        local secret = setmetatable({}, { __index = function() error("indexed a secret") end,
            __lt = function() error("compared a secret") end, __le = function() error("compared a secret") end,
            __eq = function() error("compared a secret") end, __tostring = function() error("printed a secret") end,
            __concat = function() error("joined a secret") end })
        local interactCalls = 0
        local function secretRead() return secret end
        local globals = { issecretvalue = function(value) return value == secret end, UnitExists = secretRead,
            UnitGUID = function() return "Creature-0-1-2-3-4711-AB" end, UnitName = secretRead, UnitLevel = secretRead,
            UnitClassification = secretRead, UnitCreatureType = function() error("no creature type here") end,
            UnitCanAttack = secretRead, UnitIsTapDenied = secretRead, UnitIsDead = secretRead, UnitFactionGroup = secretRead,
            UnitThreatSituation = secretRead, UnitHealth = secretRead, UnitHealthMax = secretRead,
            CheckInteractDistance = function() interactCalls = interactCalls + 1 return secret end,
            IsInInstance = function() return true, "party" end }
        local saved = {}
        for key, value in pairs(globals) do saved[key] = _G[key]; _G[key] = value end
        local savedPlates = rawget(_G, "C_NamePlate")
        rawset(_G, "C_NamePlate", nil)
        local ok, combatRows, idleRows = pcall(function()
            assert(loadfile("Core/Game/Api.lua"))("GuildGames", addon)
            return addon.Api.ProbeUnit("target", true), addon.Api.ProbeUnit("target", false)
        end)
        for key in pairs(globals) do _G[key] = saved[key] end
        rawset(_G, "C_NamePlate", savedPlates)
        harness.truthy(ok, "ProbeUnit raised: " .. tostring(combatRows))
        local function byCheck(rows)
            local map = {}
            for _, row in ipairs(rows) do map[row.check] = row end
            return map
        end
        local combat, idle = byCheck(combatRows), byCheck(idleRows)
        harness.equal(combat.guid.status, "ok"); harness.equal(combat.guid.value, "Creature")
        harness.equal(combat.npc.value, 4711, "the npc id from a readable GUID")
        harness.equal(combat.name.status, "secret"); harness.equal(combat.name.value, nil, "a secret is never kept")
        harness.equal(combat.classification.status, "secret")
        harness.equal(combat.creatureType.status, "error")
        harness.equal(combat.nameplate.status, "missing")
        harness.equal(combat.interact4.status, "skipped", "no protected range call in combat")
        harness.equal(idle.interact4.status, "secret")
        harness.equal(interactCalls, 2, "the range check runs out of combat only (indexes 3 and 4)")
        harness.equal(idle.sex.status, "missing", "an absent function is missing, not an error")
        harness.truthy(idle.tipLine1 and idle.infoGuid and idle.boss1Npc, "the extra identity reads are listed")
        harness.equal(combat.instance.value, "party")
    end,

    ["load: challenge reads (group, position, movement, npc id, guild chat) survive secrets and missing functions"] = function(harness)
        local addon = harness.addon({ now = 1796601600 })
        local secret = setmetatable({}, { __index = function() error("indexed a secret") end,
            __lt = function() error("compared a secret") end, __eq = function() error("compared a secret") end })
        local state = { group = { [1] = false, [2] = false }, inInstance = false, mounted = false, swimming = false, combat = false, sent = {} }
        local saved = {}
        local globals = { issecretvalue = function(value) return value == secret end,
            LE_PARTY_CATEGORY_HOME = 1, LE_PARTY_CATEGORY_INSTANCE = 2,
            IsInGroup = function(category) return state.group[category] end,
            IsInInstance = function() return state.inInstance, state.inInstance and "party" or "none" end,
            UnitPosition = function() return -2765, 2623.4, 0, 1 end,
            IsMounted = function() return state.mounted end, UnitOnTaxi = function() return false end,
            IsFlying = function() return false end, IsSwimming = function() return state.swimming end,
            IsFishingLoot = function() return state.fishing end,
            UnitHealth = function() return state.health end, UnitHealthMax = function() return state.healthMax end,
            JumpOrAscendStart = function() end,
            hooksecurefunc = function(name, callback) state.hooked = name; state.jumpCallback = callback end,
            UnitIsDeadOrGhost = function() return false end, UnitInVehicle = nil,
            UnitGUID = function(unit) return unit == "npc" and "Creature-0-22111-1-3585812-7737-DB9E490DBA" or "Player-1-0A" end,
            InCombatLockdown = function() return state.combat end,
            SendChatMessage = function(text, channel) state.sent[#state.sent + 1] = channel .. ":" .. text end }
        for key, value in pairs(globals) do saved[key] = rawget(_G, key); rawset(_G, key, value) end
        local ok, result = pcall(function()
            assert(loadfile("Core/Game/Api.lua"))("GuildGames", addon)
            local Api, checks = addon.Api, {}
            checks.solo = Api.IsGrouped()
            state.group[2] = true; checks.instanceGroup = Api.IsGrouped()
            state.group[2] = false; state.group[1] = secret; checks.secretGroup = Api.IsGrouped()
            state.group[1] = false
            checks.x, checks.y, checks.map = Api.PlayerPosition()
            state.inInstance = true; checks.instanceX = Api.PlayerPosition(); state.inInstance = false
            checks.onFoot = Api.MovementState().onFoot
            state.mounted = true; checks.mountedOnFoot = Api.MovementState().onFoot
            state.mounted = secret; checks.secretOnFoot = Api.MovementState().onFoot; state.mounted = false
            state.mounted = nil; checks.nilOnFoot = Api.MovementState().onFoot; state.mounted = false
            checks.walkSwims = Api.MovementState().swimming
            state.swimming = true; checks.swim = Api.MovementState()
            state.mounted = true; checks.mountedSwim = Api.MovementState().swimming; state.mounted = false
            state.swimming = secret; checks.secretSwim = Api.MovementState(); state.swimming = false
            checks.notFishing = Api.IsFishingLoot()
            state.fishing = true; checks.fishing = Api.IsFishingLoot()
            state.fishing = secret; checks.secretFishing = Api.IsFishingLoot()
            local fishingLoot = rawget(_G, "IsFishingLoot"); rawset(_G, "IsFishingLoot", nil)
            checks.missingFishing = Api.IsFishingLoot(); rawset(_G, "IsFishingLoot", fishingLoot)
            state.health, state.healthMax = 50, 200; checks.health = Api.HealthPercent("player")
            state.health = secret; checks.secretHealth = Api.HealthPercent("player")
            state.health, state.healthMax = 50, secret; checks.secretMaximum = Api.HealthPercent("player")
            state.healthMax = 0; checks.zeroMaximum = Api.HealthPercent("player")
            local unitHealth = rawget(_G, "UnitHealth"); rawset(_G, "UnitHealth", nil)
            state.healthMax = 200; checks.missingHealth = Api.HealthPercent("player"); rawset(_G, "UnitHealth", unitHealth)
            checks.jumpHooked = Api.HookJump(function() state.jumps = (state.jumps or 0) + 1 end)
            state.jumpCallback(); state.jumpCallback()
            local jumpFunction = rawget(_G, "JumpOrAscendStart"); rawset(_G, "JumpOrAscendStart", nil)
            checks.missingJump = Api.HookJump(function() end); rawset(_G, "JumpOrAscendStart", jumpFunction)
            local hook = rawget(_G, "hooksecurefunc"); rawset(_G, "hooksecurefunc", function() error("protected") end)
            checks.refusedJump = Api.HookJump(function() end); rawset(_G, "hooksecurefunc", hook)
            checks.npc = Api.NpcID("npc"); checks.player = Api.NpcID("target")
            checks.chat = Api.SendGuildChat("hi")
            state.combat = true; checks.combatChat = Api.SendGuildChat("later"); checks.inCombat = Api.InCombat()
            return checks
        end)
        for key in pairs(globals) do rawset(_G, key, saved[key]) end
        harness.truthy(ok, "a challenge read raised: " .. tostring(result))
        harness.equal(result.solo, false); harness.equal(result.instanceGroup, true)
        harness.equal(result.secretGroup, true, "an unknown group state never counts as solo")
        harness.equal(result.x, 2623.4); harness.equal(result.y, -2765); harness.equal(result.map, 1)
        harness.equal(result.instanceX, nil, "no position inside instances")
        harness.equal(result.onFoot, true, "a missing UnitInVehicle does not block counting")
        harness.equal(result.mountedOnFoot, false); harness.equal(result.secretOnFoot, false)
        harness.equal(result.nilOnFoot, true, "a plain nil is 'no' on this client, only a secret is unknown")
        harness.equal(result.walkSwims, false)
        harness.equal(result.swim.swimming, true); harness.equal(result.swim.onFoot, false, "swimming is not on foot")
        harness.equal(result.mountedSwim, false, "a mount in the water is not swimming")
        harness.equal(result.secretSwim.swimming, false); harness.equal(result.secretSwim.onFoot, false, "unknown: neither")
        harness.equal(result.notFishing, false, "a plain nil is not fishing loot"); harness.equal(result.fishing, true)
        harness.equal(result.secretFishing, false, "secret fishing loot counts nothing")
        harness.equal(result.missingFishing, false, "a missing IsFishingLoot counts nothing")
        harness.equal(result.health, 25); harness.equal(result.secretHealth, nil, "a secret health is unknown")
        harness.equal(result.secretMaximum, nil); harness.equal(result.zeroMaximum, nil, "a maximum of 0 is unknown")
        harness.equal(result.missingHealth, nil, "a missing UnitHealth is unknown")
        harness.equal(result.jumpHooked, true); harness.equal(state.hooked, "JumpOrAscendStart"); harness.equal(state.jumps, 2)
        harness.equal(result.missingJump, false, "no jump function, no hook"); harness.equal(result.refusedJump, false, "a refused hook")
        harness.equal(result.npc, 7737); harness.equal(result.player, nil)
        harness.equal(result.chat, true); harness.equal(result.combatChat, false); harness.equal(result.inCombat, true)
        harness.equal(#state.sent, 1); harness.equal(state.sent[1], "GUILD:hi")
    end,

    ["load: the window layout has no overlapping controls; seven games fit; the bottom bar holds the balance and the change log button"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            local UI = addon.UI
            local order = addon.GamesTab.SwitchOrder()
            harness.equal(#order, 7); harness.equal(order[7], "challenges")
            local layout = UI.Layout(#order)
            harness.equal(layout.width, 300); harness.equal(layout.height, 420)
            harness.equal(layout.stageHeight, 376)
            for _, rowName in ipairs({ "header", "bottom" }) do
                local rects = layout[rowName]
                for index, rect in ipairs(rects) do
                    harness.truthy(rect.left >= 0 and rect.right <= layout.width and rect.left < rect.right, rowName .. " " .. rect.name)
                    for other = index + 1, #rects do
                        local second = rects[other]
                        harness.truthy(rect.right <= second.left or second.right <= rect.left,
                            ("%s: %s (%d-%d) overlaps %s (%d-%d)"):format(rowName, rect.name, rect.left, rect.right, second.name, second.left, second.right))
                    end
                end
            end
            local byName = {}
            for _, rect in ipairs(layout.header) do byName[rect.name] = rect end
            for _, rect in ipairs(layout.bottom) do byName[rect.name] = rect end
            harness.equal(byName["game7"].right, 226); harness.equal(byName.sidebar.left, 241)
            harness.equal(byName.bar.left, 58); harness.equal(byName.bar.right, 260)
            harness.equal(byName.changelog.left, 264); harness.equal(byName.changelog.right, 280)
            harness.equal(UI.LayoutRect(layout.bottom, "creatures").left, 40)
            harness.equal(UI.ScaleForCorner(0, 420, 300, 0), 1)
            harness.equal(UI.ScaleForCorner(0, 420, 150, 210), UI.MINIMUM_SCALE)
        end)
    end,

    -- UnitCanAttack answers 1/nil on this client: nil is "cannot attack", not unknown
    ["load: a unit I cannot attack is not hostile (UnitCanAttack returns nil)"] = function(harness)
        local addon = harness.addon({ now = 1794873600 })
        local answer
        local saved = {}
        local globals = { UnitExists = function() return true end, UnitGUID = function() return "Creature-0-1-2-3-4711-AB" end,
            UnitCanAttack = function() return answer end, UnitFactionGroup = function() return "Horde", "Horde" end }
        for key, value in pairs(globals) do saved[key] = _G[key]; _G[key] = value end
        local results = {}
        local ok, problem = pcall(function()
            assert(loadfile("Core/Game/Api.lua"))("GuildGames", addon)
            for index, value in ipairs({ false, 1, true }) do
                answer = value or nil
                results[index] = addon.Api.UnitSnapshot("target")
            end
        end)
        for key in pairs(globals) do _G[key] = saved[key] end
        harness.truthy(ok, tostring(problem))
        harness.equal(results[1].hostile, false, "nil: cannot attack")
        harness.equal(results[2].hostile, true, "1: can attack")
        harness.equal(results[3].hostile, true)
        harness.equal(results[1].faction, "Horde")
    end,

    -- the catch dump: every readable unit value; secrets, missing functions and errors are named
    ["load: the unit dump names every value, a secret, a missing function and an error"] = function(harness)
        local addon = harness.addon({ now = 1794873600 })
        local secret = {}
        local saved = {}
        local globals = { issecretvalue = function(value) return value == secret end, UnitExists = function() return true end,
            UnitGUID = function() return "Creature-0-1-2-3-4711-AB" end, UnitName = function() return "Wolf" end,
            UnitLevel = function() return 12 end, UnitHealth = function() return secret end, UnitHealthMax = function() return 300 end,
            UnitCreatureType = function() return "Beast" end, UnitCreatureFamily = function() return "Wolf" end,
            UnitPowerType = function() return 0, "MANA" end, UnitSex = function() error("boom") end, UnitRace = nil,
            UnitStat = function() return 5, 5, 0, 0 end }
        for key, value in pairs(globals) do saved[key] = _G[key]; _G[key] = value end
        local ok, dump = pcall(function()
            assert(loadfile("Core/Game/Api.lua"))("GuildGames", addon)
            return addon.Api.UnitDump("target")
        end)
        for key in pairs(globals) do _G[key] = saved[key] end
        harness.truthy(ok, "UnitDump raised: " .. tostring(dump))
        harness.equal(dump.name, "Wolf"); harness.equal(dump.level, "12"); harness.equal(dump.npc, "4711")
        harness.equal(dump.health, "secret"); harness.equal(dump.healthMax, "300")
        harness.equal(dump.creatureType, "Beast"); harness.equal(dump.family, "Wolf"); harness.equal(dump.powerType, "0/MANA")
        harness.equal(dump.sex, "error"); harness.equal(dump.race, "missing")
        harness.equal(dump.strength, "5/5/0/0", "base/effective/buff/debuff"); harness.truthy(dump.unit == "target")
    end,

    -- the dev duel commands (UI/DuelDev.lua) drive a whole duel in chat: both sides by hand, then bot against bot
    ["load: /ggd duel both plays a duel to the end in chat, watch runs bot against bot, loop and loop in agree, nothing is sent"] = function(harness)
        withStubs(function()
            local addon, sent = {}, 0
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames-Dev", addon) end
            end
            addon.Store.Init({}); addon.Store.db.me = "A-R"
            C_ChatInfo.SendAddonMessage = function() sent = sent + 1 return 0 end
            local lines = {}
            addon.Print = function(text) lines[#lines + 1] = tostring(text) end
            local roster = {}
            for index = 1, 3 do
                roster[index] = { npc = 100 + index, n = "Wolf" .. index, cls = "normal", disp = 1, ty = 0, al = 1, ab = "strike",
                    atk = 100, def = 100, spd = 100 + index, vit = 100 }
            end
            addon.Duels.MyFighters = function()
                local copies = {}
                for index, fighter in ipairs(roster) do copies[index] = {} for key, value in pairs(fighter) do copies[index][key] = value end end
                return copies
            end
            local duel = addon.SlashCommands.duel
            duel("outside")
            harness.truthy(table.concat(lines, "\n"):find("other guilds: off (not asked yet), hidden channel not joined", 1, true), table.concat(lines, "\n"))
            harness.equal(sent, 0, "the report sends nothing")
            duel("outside send"); harness.truthy(sent >= 2, "say and yell"); sent = 0
            duel("both")
            harness.truthy(addon.Duels.Busy(), "both started: " .. table.concat(lines, " | "))
            duel("pick 1 2"); duel("pick 3")
            harness.equal(addon.Duels.session.phase, "fighting")
            for _ = 1, 300 do
                if not addon.Duels.Busy() then break end
                local session = addon.Duels.session
                local needs = session:Needs()
                if needs.a == "replace" or needs.b == "replace" then
                    local side = needs.a == "replace" and "a" or "b"
                    for slot, duelist in ipairs(session.state.sides[side].team) do
                        if duelist.hp > 0 then duel("replace " .. slot) break end
                    end
                else
                    duel("attack")
                end
            end
            harness.equal(addon.Duels.session.why, "ko", table.concat(lines, " | "))
            harness.truthy(lines[#lines]:find("over: winner", 1, true), lines[#lines])
            -- watch: the bots answer at once here (no C_Timer delay in the stub world)
            addon.DuelBot.DELAY = 0
            duel("watch")
            harness.equal(addon.Duels.session.phase, "ended", "watch runs to the end")
            duel("both"); duel("stop")
            harness.equal(addon.Duels.session.why, "abort")
            -- loop: the real messages over the in-memory channel, me against the bot endpoint
            local function playLoop()
                local DuelDev = addon.DuelDev
                for _ = 1, 400 do
                    if not DuelDev.loop then break end
                    DuelDev.loop.channel.Flush()
                    local session = addon.Duels.session
                    if session.phase == "ended" then break end
                    local need = session:Needs()[addon.Duels.mySides.a and "a" or "b"]
                    if need == "accept" then duel("accept")
                    elseif need == "pick" then duel("pick")
                    elseif need == "choose" then duel("attack")
                    elseif need == "replace" then
                        local side = addon.Duels.mySides.a and "a" or "b"
                        for slot, duelist in ipairs(session.state.sides[side].team) do
                            if duelist.hp > 0 then duel("replace " .. slot) break end
                        end
                    end
                end
                local mine, bots = addon.Duels.session, DuelDev.loop and DuelDev.loop.holder.session
                return mine, bots
            end
            duel("loop")
            local mine, bots = playLoop()
            harness.equal(mine.why, "ko", "loop: " .. table.concat(lines, " | "))
            harness.equal(bots.winner, mine.winner, "both ends agree")
            harness.equal(addon.Duel.Checksum(bots.state), addon.Duel.Checksum(mine.state))
            harness.truthy(addon.Duels.mySides.a, "I invited: side a")
            duel("loop in")
            mine, bots = playLoop()
            harness.truthy(addon.Duels.mySides.b, "the bot invited: I am side b")
            harness.equal(mine.why, "ko", "loop in: " .. table.concat(lines, " | "))
            harness.equal(bots.winner, mine.winner)
            harness.equal(sent, 0, "local duels and the loop send nothing to the guild")
            -- the combat send probe: one message on its own prefix, the client's answer printed
            local prefixes = {}
            C_ChatInfo.SendAddonMessage = function(prefix) prefixes[#prefixes + 1] = prefix return 0 end
            duel("probe on")
            harness.equal(prefixes[1], "GGamesProbe", "the probe's own prefix")
            harness.truthy(lines[#lines - 1]:find("send probe out of combat", 1, true) and lines[#lines - 1]:find(": sent", 1, true),
                tostring(lines[#lines - 1]))
            duel("probe off")
            harness.equal(#prefixes, 1)
        end)
    end,

    -- docs/ui-rules.md: the duel button and the invite prompt place every part from a layout; nothing overlaps
    ["load: PetView.Portrait builds disc, ring and view; the pet window and the team dialog cards use it"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            local portrait = addon.PetView.Portrait(stub(), 60, { area = "abilities", view = { companion = true, turn = false } })
            harness.truthy(portrait.frame and portrait.disc and portrait.ring and portrait.view, "frame, disc, ring and view")
            local options = portrait.view.options
            harness.equal(options.area, "abilities"); harness.equal(options.width, 54); harness.equal(options.frameType, "DressUpModel")
            harness.equal(options.companion, true); harness.equal(options.turn, false, "the caller's options win over the preset")
            harness.truthy(portrait.view.fallback, "the portrait fallback icon")
        end)
        for _, path in ipairs({ "UI/PetView.lua", "UI/TeamDialog.lua" }) do
            harness.truthy(slurp(path):find("PetView%.Portrait%("), path .. " builds its round portrait with PetView.Portrait")
        end
    end,

    ["load: duel invite button and prompt layouts do not overlap"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            local function check(label, layout, margin)
                for index, rect in ipairs(layout.rects) do
                    harness.truthy(rect.left < rect.right and rect.top < rect.bottom, label .. " " .. rect.name .. " is empty")
                    harness.truthy(rect.left >= margin and rect.top >= margin and rect.right <= layout.width - margin
                        and rect.bottom <= layout.height - margin, ("%s %s is not %d px inside the frame"):format(label, rect.name, margin))
                    for other = index + 1, #layout.rects do
                        local second = layout.rects[other]
                        if second.layer == rect.layer then
                            local apart = rect.right + 2 <= second.left or second.right + 2 <= rect.left
                                or rect.bottom + 2 <= second.top or second.bottom + 2 <= rect.top
                            harness.truthy(apart, ("%s: %s overlaps or touches %s"):format(label, rect.name, second.name))
                        end
                    end
                end
            end
            check("prompt", addon.DuelPrompt.Layout(), 4)
            check("npc dialogue", addon.NpcDialogueView.Layout(), 4)
            local button = addon.DuelInvite.Layout()
            check("button", button, 0)
            harness.truthy(button.gap >= 4, "the button keeps 4 px to the plate or target frame")
            local layers = {}
            for _, rect in ipairs(button.rects) do layers[rect.name] = rect.layer end
            harness.truthy(layers.badge ~= layers.icon, "the badge is one layer above the icon, on purpose")
        end)
    end,

    -- docs/ui-rules.md: the Abilities view and its teach dialog place every part from AbilitiesView.Layout
    ["load: abilities view and teach modal do not overlap (no companion, 0 and many books, both steps, warnings, six tabs, Books and Healing)"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            local AbilitiesView, Panel = addon.AbilitiesView, addon.AzeCaughtPanel
            local OWNER = { card = "^(card%d)", row = "^(book%d)", choiceRow = "^(choice%d+)", modalCard = "^(%a+Card)",
                tab = "^(%a+Tab)", itemTile = "^(item%d+)" }
            local states = { { noCompanion = true }, { noCompanion = true, modal = "choose" } }
            for _, books in ipairs({ 0, 1, 5, 40 }) do
                states[#states + 1] = { books = books }
                for _, choices in ipairs({ 0, 1, 12, 40 }) do states[#states + 1] = { books = books, modal = "choose", choices = choices } end
                states[#states + 1] = { books = books, modal = "compare" }
                states[#states + 1] = { books = books, modal = "compare", noAttack = true }
                states[#states + 1] = { books = books, tab = "items" }
                states[#states + 1] = { books = books, tab = "items", items = 0 }
                states[#states + 1] = { books = books, tab = "items", items = 12 }
                states[#states + 1] = { books = books, tab = "items", modal = "choose", choices = 12 }
            end
            for _, options in ipairs(states) do
                local label = ("books %s %s choices %s%s%s %s"):format(tostring(options.books), tostring(options.modal), tostring(options.choices),
                    options.noAttack and " noAttack" or "", options.noCompanion and " none" or "", tostring(options.tab))
                local layout = AbilitiesView.Layout(options)
                local rects, byName = layout.rects, layout.byName
                for i, rect in ipairs(rects) do
                    harness.truthy(rect.left < rect.right and rect.top < rect.bottom, label .. " " .. rect.name .. " is empty")
                    harness.truthy(rect.left >= 4 and rect.top >= 4 and rect.right <= layout.width - 4 and rect.bottom <= layout.height - 4,
                        label .. ": " .. rect.name .. " is not 4 px inside the panel")
                    for j = i + 1, #rects do
                        local second = rects[j]
                        if second.layer == rect.layer then
                            local apart = rect.right + 2 <= second.left or second.right + 2 <= rect.left
                                or rect.bottom + 2 <= second.top or second.bottom + 2 <= rect.top
                            harness.truthy(apart, ("%s: %s overlaps or touches %s"):format(label, rect.name, second.name))
                        end
                    end
                    local pattern = OWNER[rect.layer]
                    if pattern then
                        local owner = byName[rect.name:match(pattern) or ""]
                        harness.truthy(owner and owner.left <= rect.left and owner.right >= rect.right and owner.top <= rect.top
                            and owner.bottom >= rect.bottom, label .. ": " .. rect.name .. " inside its owner")
                    end
                    if rect.layer == "modalPart" or rect.layer == "choiceRow" or rect.layer == "modalCard" then
                        local dialog = byName.dialog
                        harness.truthy(rect.left >= dialog.left and rect.right <= dialog.right and rect.top >= dialog.top
                            and rect.bottom <= dialog.bottom, label .. ": " .. rect.name .. " inside the dialog")
                    end
                    if rect.layer == "view" then harness.truthy(rect.top >= byName.tabs.bottom + 2, label .. ": " .. rect.name .. " below the tabs") end
                end
                harness.truthy(not byName["book" .. (AbilitiesView.BOOK_ROWS + 1)], label .. ": at most BOOK_ROWS rows")
                harness.truthy(not byName["choice" .. (AbilitiesView.CHOICE_ROWS + 1)], label .. ": at most CHOICE_ROWS rows")
                harness.equal(byName.noAttack ~= nil, options.noAttack == true and options.modal == "compare", label .. ": the second warning")
                local healing = options.tab == "items" and not options.noCompanion
                harness.equal(byName.item1 ~= nil, healing and options.items ~= 0, label .. ": the item tiles only on their tab")
                harness.truthy(healing or not byName.itemHint, label .. ": the hint only on the Items tab")
                harness.equal(byName.book1 ~= nil, not healing and not options.noCompanion and (options.books or 0) > 0, label .. ": the books only on theirs")
                harness.equal(byName.booksTab ~= nil and byName.itemsTab ~= nil, not options.noCompanion, label .. ": both tabs")
                harness.equal(byName.booksHeader, nil, label .. ": no spellbooks text next to the tabs")
            end
            -- the five tab buttons fit the 300 px panel with 2 px between them; the Companion view's move row fits too
            local last = 4 + (#Panel.VIEWS - 1) * Panel.TAB_STEP + Panel.TAB_WIDTH
            harness.equal(#Panel.VIEWS, 5)
            harness.equal(Panel.VIEWS[2], "abilities", "Abilities right of Companion")
            harness.truthy(last <= 296 and Panel.TAB_STEP - Panel.TAB_WIDTH >= 2, "the tabs fit: " .. last)
            local right = Panel.MoveIconLeft(addon.DuelMoves.SLOTS) + Panel.MOVE_ICON
            harness.truthy(Panel.MoveIconLeft(1) >= 4 and right <= 296 and Panel.MOVE_ICON_TOP + Panel.MOVE_ICON <= 372, "the move row fits")
        end)
    end,

    -- the NPC duel icon's tooltip shows the team, the reward and why not; the icon can be turned off
    ["load: NPC duel tooltip lists the NPC's team and reward; the NPC icon setting"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            addon.Store.Init({})
            harness.equal(addon.Duels.Settings().npcIcon, true, "on by default")
            addon.AzeCaughtOptions.SetNpcDuelIcon(false)
            harness.equal(addon.Duels.Settings().npcIcon, false, "kept off")
            addon.SlashCommands.caught("duelicon on")
            harness.equal(addon.Duels.Settings().npcIcon, true, "/gg caught duelicon on")
            addon.SlashCommands.caught("duelicon")
            harness.equal(addon.Duels.Settings().npcIcon, false, "no word toggles")
            local npc = { npc = 6740, name = "Gastwirtin", level = 30, map = 1453, classification = "normal" }
            local lines = addon.NpcDuelButton.TooltipLines(npc, "companion")
            harness.truthy(lines[1].text:find("3", 1, true), "the team line: " .. lines[1].text)
            harness.equal(#lines, 1 + 3 + 1 + 1 + 1, "team, 3 creatures, record, reward, refusal")
            for _, reason in ipairs({ "npc", "companion", "combat", "busy", "team", "range" }) do
                harness.truthy(addon.NpcDuelButton.RefusalText(reason) ~= "", reason)
            end
        end)
    end,

    -- a boss NPC: the tooltip names the tier, the boss in its team and the trophy; the trophy shelf grid and its button do not overlap
    ["load: boss duel tooltip, trophy shelf layout and the inventory's trophies"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            addon.Store.Init({})
            addon.Store.db.me = "Me-R"
            local Text = addon.Text
            local boss = addon.NpcDuels.Clean({ npc = 4949, name = "Thrall", level = 30, hidden = true, map = 1, classification = "worldboss",
                display = 4527, stats = { type = 7, classBase = "SHAMAN" } })
            local lines = addon.NpcDuelButton.TooltipLines(boss, nil)
            harness.truthy(lines[1].text:find("+4", 1, true), "the tier line: " .. lines[1].text)
            harness.equal(lines[2].text, Text["Fights last in its own team."])
            harness.truthy(lines[3].text:find("6", 1, true), "six creatures: " .. lines[3].text)
            local texts = {}
            for _, line in ipairs(lines) do texts[#texts + 1] = line.text end
            local all = table.concat(texts, "\n")
            -- a boss pays double the coins of its fight level (at least BOSS_LEVEL; higher when the library knows a higher one)
            local fightLevel = addon.NpcDuels.FightLevel(boss)
            harness.truthy(fightLevel >= addon.NpcDuels.BOSS_LEVEL, "a boss fights at least at BOSS_LEVEL")
            harness.truthy(all:find(addon.Model.MoneyText(addon.NpcDuels.Coins(fightLevel) * 2), 1, true), "double coins of level " .. fightLevel)
            addon.NpcDuels.Finish(boss, "a", {}, "Me-R", 1794873600)
            lines = addon.NpcDuelButton.TooltipLines(boss, nil)
            harness.equal(lines[#lines].text, Text["Trophy won."])
            -- the inventory lists the trophy in its own group
            local entries = addon.ShopView.Entries("inventory")
            harness.equal(entries[#entries - 1].header.id, "trophies"); harness.equal(entries[#entries].trophy.npc, 4949)
            -- the shelf: inside its box, nothing overlaps (pages from 21 on), below the collection list and above the status
            local Panel = addon.AzeCaughtPanel
            for _, count in ipairs({ 0, 1, 5, 20, 21, 45 }) do
                for _, page in ipairs({ 1, 2, 3 }) do
                    local layout = Panel.ShelfLayout(count, page)
                    harness.truthy(layout.width <= 300 and layout.height <= 376 + Panel.TEAMS_TOP, "the box fits the stage: " .. layout.height)
                    for index, rect in ipairs(layout.rects) do
                        harness.truthy(rect.left >= 4 and rect.top >= 4 and rect.right <= layout.width - 4 and rect.bottom <= layout.height - 2,
                            ("%d/%d %s inside the box"):format(count, page, rect.name))
                        for other = index + 1, #layout.rects do
                            local second = layout.rects[other]
                            local apart = rect.right + 4 <= second.left or second.right + 4 <= rect.left
                                or rect.bottom + 4 <= second.top or second.bottom + 4 <= rect.top
                            harness.truthy(apart, ("%d/%d: %s overlaps %s"):format(count, page, rect.name, second.name))
                        end
                    end
                    harness.equal(layout.byName.next ~= nil, count > Panel.SHELF_PER_PAGE, "page buttons only with more than one page")
                end
            end
            local shelf = Panel.SHELF_BUTTON
            harness.truthy(shelf.top >= 46 + addon.UI.Widgets.ROW_HEIGHT * 11 + 4, "the shelf button is below the list")
            harness.truthy(shelf.top + shelf.size <= 328 - 4, "and above the status line")
            harness.truthy(shelf.left + shelf.size <= 300 - 104 - 2 - 4, "left of the button column")
        end)
    end,

    -- the NPC duel dialogue on the stub client: the dev preview of a data entry, leave, Escape, combat, the chat line after a duel
    ["load: NPC dialogue window opens from /ggd npcdialog, leaves by reply, Escape and combat; the line after a duel"] = function(harness)
        withStubs(function()
            local plainFrame = _G.CreateFrame
            _G.CreateFrame = function()
                local frame = plainFrame()
                rawset(frame, "scripts", {})
                rawset(frame, "SetScript", function(self, name, handler) self.scripts[name] = handler end)
                return frame
            end
            local ok, failure = pcall(function()
                local addon = {}
                for _, file in ipairs(tocFiles("GuildGames.toc")) do
                    if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames-Dev", addon) end
                end
                addon.Store.Init({})
                addon.Store.db.me = "A-R"
                local printed = {}
                addon.Print = function(text) printed[#printed + 1] = tostring(text) end
                addon.Api.NpcInfo = function() return nil end
                local View = addon.NpcDialogueView
                -- no target, no id: the ids with own lines
                addon.SlashCommands.npcdialog("")
                harness.truthy(printed[#printed]:find("10181 Lady Sylvanas Windrunner", 1, true) and printed[#printed]:find("17968 Archimonde", 1, true),
                    printed[#printed])
                harness.equal(View.current, nil)
                addon.SlashCommands.npcdialog("17968")
                harness.truthy(View.widgets.frame:IsShown() and View.current.built.special, "Archimonde's own lines")
                harness.equal(View.current.npc.classification, "worldboss")
                harness.equal(View.current.npc.name, "Archimonde")
                harness.equal(View.current.built.fight, addon.NpcDialogueData.NPCS[17968].fight)
                harness.truthy(View.widgets.next:IsShown() and not View.widgets.fight:IsShown(), "page 1 of several")
                harness.equal(View.Reply("leave"), false, "leave starts nothing")
                harness.truthy(not View.widgets.frame:IsShown() and View.current == nil and addon.Duels.session == nil)
                addon.SlashCommands.npcdialog("10181")
                harness.truthy(View.current and View.current.npc.name == "Lady Sylvanas Windrunner")
                View.widgets.frame:Hide(); View.widgets.frame.scripts.OnHide(View.widgets.frame)   -- Escape (the stub fires no OnHide)
                harness.equal(View.current, nil, "Escape leaves")
                addon.SlashCommands.npcdialog("6740")
                harness.truthy(View.current and not View.current.built.special, "an id without own lines: the generic dialogue")
                View.widgets.frame.scripts.OnEvent(View.widgets.frame, "PLAYER_REGEN_DISABLED")
                harness.truthy(not View.widgets.frame:IsShown() and View.current == nil, "combat closes it")
                -- after a duel: the NPC with own lines says one line, the others nothing
                local said = addon.NpcDuelButton.SayAfter({ npc = 10181, name = "Lady Sylvanas Windrunner", level = 63, map = 0 }, true)
                harness.truthy(said and said:find("Lady Sylvanas Windrunner says: ", 1, true), tostring(said))
                harness.equal(printed[#printed], said)
                harness.equal(addon.NpcDuelButton.SayAfter({ npc = 6740, name = "Innkeeper", level = 30, map = 0 }, false), nil)
            end)
            _G.CreateFrame = plainFrame
            assert(ok, failure)
        end)
    end,

    -- the boss duel UI runs on the stub client: the Duel button and its tooltip, a boss duel's start and end, the trophy
    -- in the inventory and the Duels list, the trophy shelf (open, hover, close)
    ["load: boss duel UI runs: duel button, boss duel start and end, inventory trophy, Duels row, trophy shelf"] = function(harness)
        withStubs(function()
            -- frames that keep their scripts, a tooltip that keeps its lines, chat lines kept
            local plainFrame = _G.CreateFrame
            _G.CreateFrame = function()
                local frame = plainFrame()
                rawset(frame, "scripts", {})
                rawset(frame, "SetScript", function(self, name, handler) self.scripts[name] = handler end)
                rawset(frame, "GetScript", function(self, name) return self.scripts[name] end)
                return frame
            end
            local tip = { lines = {} }
            function tip.SetOwner(_, owner) tip.owner, tip.lines = owner, {} end
            function tip.SetText(_, text) tip.lines = { tostring(text) } end
            function tip.AddLine(_, text) tip.lines[#tip.lines + 1] = tostring(text) end
            function tip.AddDoubleLine(_, left, right) tip.lines[#tip.lines + 1] = tostring(left) .. " | " .. tostring(right) end
            function tip.Show() end
            function tip.Hide() end
            function tip.GetOwner() return tip.owner end
            local savedTip, savedDate, savedGossip = _G.GameTooltip, _G.date, _G.GossipFrame
            _G.GameTooltip, _G.date = tip, os.date
            local ok, failure = pcall(function()
                local addon = {}
                for _, file in ipairs(tocFiles("GuildGames.toc")) do
                    if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames-Dev", addon) end
                end
                addon.Store.Init({})
                addon.Store.db.me = "A-R"
                local printed = {}
                addon.Print = function(text) printed[#printed + 1] = tostring(text) end
                harness.truthy(pcall(addon.UI.SetMode, "full"))
                local Text, NpcDuels, Panel = addon.Text, addon.NpcDuels, addon.AzeCaughtPanel
                local joined = function(lines) return table.concat(lines, "\n") end
                -- a companion, so every view opens
                local entry = addon.AzeCaught.NoteFound({ npc = 5300, name = "Hippogryph", level = 60, classification = "normal",
                    display = 3210, stats = { type = 1 } }, 1794873600)
                entry.caught = 2
                assert(addon.AzeCaught.Select(5300, 1794873600))
                local thrall = NpcDuels.Clean({ npc = 4949, name = "Thrall", level = 30, hidden = true, map = 1454, classification = "worldboss",
                    display = 4527, stats = { type = 7, classBase = "SHAMAN", sex = 2 } })
                -- the duel icon at the targeted boss: out of range greyed (not found yet), in range shown and found once
                local target = { npc = 4949, hostile = false, dead = false, inCombat = false, inRange = false }
                local infoReads = 0
                addon.Api.TargetNpcFacts = function() return target end
                addon.Api.NpcInfo = function() infoReads = infoReads + 1 return thrall end
                addon.Api.InCombat = function() return false end
                addon.Api.InInstance = function() return "none" end
                addon.Api.NamePlateFor = function() return plainFrame() end
                local DuelInvite = addon.DuelInvite
                DuelInvite.Refresh()
                local button = DuelInvite.widgets.button
                harness.truthy(button:IsShown() and button.state == "grey" and button.reason == "range", "greyed out of range")
                harness.equal(NpcDuels.Record(4949).f, 0, "not found from afar")
                target.inRange = true
                DuelInvite.Refresh(); DuelInvite.Refresh()
                harness.equal(button.state, "ready")
                harness.equal(NpcDuels.Record(4949).f, 1, "targeting the boss in range counts it found once")
                harness.equal(infoReads, 1, "the NPC is read once while it stays targeted")
                harness.equal(addon.CreatureLibrary.Learned()[4949].hl, 1, "its ?? level learned as a bound")
                button.scripts.OnEnter(button)
                harness.truthy(joined(tip.lines):find("Thrall", 1, true) and joined(tip.lines):find(Text["Fights last in its own team."], 1, true),
                    "the NPC tooltip: " .. joined(tip.lines))
                -- attackable, or turned off: hidden
                target.hostile = true; DuelInvite.Refresh()
                harness.truthy(not button:IsShown(), "no icon on an attackable NPC")
                target.hostile = nil; DuelInvite.Refresh()
                harness.truthy(not button:IsShown(), "no icon when the client does not say")
                target.hostile = false
                addon.AzeCaughtOptions.SetNpcDuelIcon(false)
                harness.truthy(not button:IsShown(), "no icon when turned off")
                addon.AzeCaughtOptions.SetNpcDuelIcon(true)
                harness.truthy(button:IsShown(), "back when turned on")
                -- no NPC targeted, then the boss again: a new meeting
                addon.Api.TargetNpcFacts = function() return {} end
                DuelInvite.Refresh()
                addon.Api.TargetNpcFacts = function() return target end
                DuelInvite.Refresh()
                harness.equal(NpcDuels.Record(4949).f, 2, "targeting it again counts a new meeting")
                local refusal = NpcDuels.Refusal(thrall, { fighters = #addon.Duels.MyFighters(), busy = false, combat = false })
                harness.equal(refusal, nil, "a boss duel can start: " .. tostring(refusal))
                local lines = {}
                for _, line in ipairs(addon.NpcDuelButton.TooltipLines(thrall, refusal)) do lines[#lines + 1] = line.text end
                harness.truthy(joined(lines):find(Text["Fights last in its own team."], 1, true), joined(lines))
                -- the duel: a click on the icon opens the dialogue (its pages, then the replies); fight starts it, the icon
                -- hides while it is open; the boss fields itself last
                button.scripts.OnClick(button)
                local Dialogue = addon.NpcDialogueView
                harness.equal(addon.Duels.session, nil, "the click alone starts no duel")
                harness.truthy(Dialogue.widgets.frame:IsShown() and Dialogue.current.npc.npc == 4949, "the click opens the dialogue")
                harness.equal(Dialogue.current.page, 1)
                local pageCount = #Dialogue.current.built.pages
                harness.truthy(pageCount >= 2, "a boss's generic dialogue has pages")
                harness.truthy(Dialogue.widgets.next:IsShown() and not Dialogue.widgets.fight:IsShown(), "the arrow before the last page")
                for _ = 2, pageCount + 1 do Dialogue.Next() end
                harness.equal(Dialogue.current.page, pageCount, "Next stops at the last page")
                harness.truthy(not Dialogue.widgets.next:IsShown() and Dialogue.widgets.fight:IsShown() and Dialogue.widgets.leave:IsShown(),
                    "the replies on the last page")
                harness.truthy(not joined(Dialogue.current.built.pages):find("[{}]"), "every placeholder is filled in")
                harness.equal(Dialogue.Reply("fight"), true, "fight starts the duel")
                harness.truthy(not Dialogue.widgets.frame:IsShown() and Dialogue.current == nil, "and closes the dialogue")
                local session = addon.Duels.session
                harness.truthy(session and session.npc and session.npc.npc == 4949, "the click starts the boss duel")
                harness.truthy(not button:IsShown(), "no icon while the duel is open")
                local team = NpcDuels.Team(thrall, addon.CreatureLibrary.clientLocale)
                harness.equal(#team, 6); harness.equal(team[6].npc, 4949); harness.equal(team[6].disp, 4527)
                -- its end: a win gives the trophy and double coins, the chat says so
                session.phase, session.winner, session.myUids = "ended", "a", { a = {} }
                addon.Events.Fire("DUEL_CHANGED", session)
                harness.equal(NpcDuels.HasTrophy(4949) ~= nil, true, "the trophy is kept")
                harness.truthy(joined(printed):find("Thrall", 1, true) and joined(printed):find(Text["You won the trophy of {name}."]:gsub("{name}.*", ""), 1, true),
                    "the trophy chat line: " .. joined(printed))
                addon.Duels.session = nil
                -- a second boss, found but not beaten
                NpcDuels.NoteFound(NpcDuels.Clean({ npc = 4960, name = "Azuregos", level = 30, hidden = true, classification = "worldboss", display = 5 }))
                -- the inventory: a trophy row with its tooltip, no Use button
                Panel.SelectView("inventory")
                local trophyRow
                for _, row in ipairs(addon.ShopView.widgets.inventory.rows) do if row.trophy then trophyRow = row end end
                harness.truthy(trophyRow, "the inventory has a trophy row")
                trophyRow.scripts.OnEnter(trophyRow)
                harness.truthy(tip.lines[1]:find("Thrall", 1, true), "the trophy tooltip: " .. joined(tip.lines))
                -- the Collection's Duels row tooltip names the trophy
                Panel.SelectView("collection"); Panel.SelectSection("duels"); Panel.Refresh()
                local duelRow
                for _, row in ipairs(NpcDuels.Fought("enUS")) do if row.npc == 4949 then duelRow = row end end
                harness.truthy(duelRow and duelRow.trophy, "the Duels row knows the trophy")
                Panel.ShowDuelRowTooltip(plainFrame(), duelRow)
                harness.truthy(joined(tip.lines):find(Text["Trophy won {ago}"]:gsub(" {ago}", ""), 1, true), joined(tip.lines))
                -- the shelf: the button opens it, the won boss first, the found one greyed, hover, close
                local shelfButton = Panel.widgets.shelfButton
                harness.truthy(shelfButton and shelfButton.scripts.OnClick, "the shelf button")
                shelfButton.scripts.OnClick(shelfButton)
                local dialog = Panel.widgets.shelfDialog
                harness.truthy(dialog:IsShown(), "the shelf opens")
                harness.equal(dialog.portraits[1].row.npc, 4949); harness.equal(dialog.portraits[2].row.npc, 4960)
                harness.equal(dialog.portraits[2].row.at, nil, "found, not beaten")
                harness.truthy(dialog.portraits[1].frame:IsShown() and not dialog.portraits[3].frame:IsShown(), "two portraits shown")
                harness.truthy(dialog.summary:GetText():find("1", 1, true), dialog.summary:GetText())
                dialog.portraits[1].frame.scripts.OnEnter(dialog.portraits[1].frame)
                harness.truthy(joined(tip.lines):find("Thrall", 1, true), joined(tip.lines))
                dialog.portraits[2].frame.scripts.OnEnter(dialog.portraits[2].frame)
                harness.truthy(joined(tip.lines):find(Text["Found, not beaten yet: win a companion duel against it for its trophy."], 1, true))
                shelfButton.scripts.OnClick(shelfButton)
                harness.truthy(not dialog:IsShown(), "the button closes it again")
                -- many bosses: pages
                for index = 1, 30 do
                    NpcDuels.NoteFound(NpcDuels.Clean({ npc = 6000 + index, name = "Boss " .. index, level = 60, classification = "worldboss", display = 7 }))
                end
                Panel.ToggleShelf()
                harness.truthy(dialog.next:IsShown(), "page buttons with 32 bosses")
                dialog.next.scripts.OnClick(dialog.next)
                harness.equal(dialog.page, 2); harness.truthy(dialog.portraits[12].frame:IsShown() and not dialog.portraits[13].frame:IsShown(), "12 on page 2")
                -- the dev command
                addon.SlashCommands.npcduel("4949 30 0 worldboss")
                harness.truthy(joined(printed):find("tier boss", 1, true), joined(printed))
            end)
            _G.CreateFrame, _G.GameTooltip, _G.date, _G.GossipFrame = plainFrame, savedTip, savedDate, savedGossip
            if not ok then error(failure, 0) end
        end)
    end,

    -- docs/ui-rules.md: the Shop view places its section switch, list and spellbook offers from ShopView.Layout
    ["load: spellbook shop does not overlap (items, books 0-10 offers, sold and unsold)"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            local states = { { section = "items" } }
            for offers = 0, 10 do
                states[#states + 1] = { section = "books", offers = offers }
                states[#states + 1] = { section = "books", offers = offers, sold = { true, true, true, true, true, true, true, true, true, true } }
                states[#states + 1] = { section = "books", offers = offers, sold = { true, false, true, false, false, true, false, true, false, true } }
            end
            for _, options in ipairs(states) do
                local label = ("%s %s%s"):format(options.section, tostring(options.offers), options.sold and (" sold " .. tostring(options.sold[2])) or "")
                local layout = addon.ShopView.Layout(options)
                local rects, byName = layout.rects, layout.byName
                for i, rect in ipairs(rects) do
                    harness.truthy(rect.left < rect.right and rect.top < rect.bottom, label .. " " .. rect.name .. " is empty")
                    harness.truthy(rect.left >= 4 and rect.top >= 4 and rect.right <= layout.width - 4 and rect.bottom <= layout.height - 4,
                        label .. ": " .. rect.name .. " is not 4 px inside the panel")
                    for j = i + 1, #rects do
                        local second = rects[j]
                        if second.layer == rect.layer then
                            local apart = rect.right + 2 <= second.left or second.right + 2 <= rect.left
                                or rect.bottom + 2 <= second.top or second.bottom + 2 <= rect.top
                            harness.truthy(apart, ("%s: %s overlaps or touches %s"):format(label, rect.name, second.name))
                        end
                    end
                    if rect.layer == "row" then
                        local owner = byName[rect.name:match("^(offer%d+)")]
                        harness.truthy(owner and owner.left <= rect.left and owner.right >= rect.right and owner.top <= rect.top
                            and owner.bottom >= rect.bottom, label .. ": " .. rect.name .. " inside its row")
                    end
                    local isHeader = rect.name == "icon" or rect.name == "title" or rect.name == "gold" or rect.name == "close"
                    harness.truthy(isHeader and rect.bottom <= 36 or not isHeader and rect.top >= 40, label .. ": " .. rect.name .. " on its side of the header line")
                end
                if options.sold then
                    for slot = 1, options.offers do
                        harness.equal(byName["offer" .. slot .. "Sold"] ~= nil, options.sold[slot], label .. ": Sold mark")
                        harness.equal(byName["offer" .. slot .. "Buy"] ~= nil, not options.sold[slot], label .. ": Buy")
                    end
                end
                local star, tab = byName.booksStar, byName.booksTab
                harness.truthy(star.left >= tab.left and star.right <= tab.right and star.top >= tab.top and star.bottom <= tab.bottom,
                    label .. ": the star sits on the Spellbooks switch")
            end
        end)
    end,

    -- docs/ui-rules.md: the Arena's Guild page places its list, row columns, preview and badges from Panel.GuildLayout
    ["load: guild companions page does not overlap (list row columns, preview name, model, badges)"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            local layout = addon.AzeCaughtPanel.GuildLayout()
            local rects, byName = layout.rects, layout.byName
            local function inside(rect, owner)
                return owner and owner.left <= rect.left and owner.right >= rect.right and owner.top <= rect.top and owner.bottom >= rect.bottom
            end
            for i, rect in ipairs(rects) do
                harness.truthy(rect.left < rect.right and rect.top < rect.bottom, rect.name .. " is empty")
                harness.truthy(rect.left >= 4 and rect.top >= 4 and rect.right <= layout.width - 4 and rect.bottom <= layout.height - 4,
                    rect.name .. " is not 4 px inside the page")
                for j = i + 1, #rects do
                    local second = rects[j]
                    if second.layer == rect.layer then
                        local apart = rect.right + 2 <= second.left or second.right + 2 <= rect.left
                            or rect.bottom + 2 <= second.top or second.bottom + 2 <= rect.top
                        harness.truthy(apart, ("%s overlaps or touches %s"):format(rect.name, second.name))
                    end
                end
                if rect.layer == "list" then harness.truthy(inside(rect, byName.list), rect.name .. " inside the list") end
                if rect.layer == "row" then harness.truthy(inside(rect, byName.row), rect.name .. " inside the row") end
                if rect.layer == "view" then harness.truthy(rect.top >= byName.pageSwitch.bottom + 2, rect.name .. " below the page switch") end
            end
            local list, row, slider = byName.list, byName.row, byName.listSlider
            harness.equal(row.right - row.left, list.right - list.left - 16, "a list row is the list width minus the slider column")
            harness.equal(row.bottom - row.top, 20, "Widgets.ROW_HEIGHT")
            harness.truthy(row.right + 2 <= slider.left, "the row ends before the slider")
            harness.equal(byName.model.right - byName.model.left, 104); harness.equal(byName.model.bottom - byName.model.top, 116)
            for index = 1, #addon.AzeCaughtPanel.GUILD_STATS do
                local badge = byName["badge" .. index]
                harness.truthy(badge and badge.top >= byName.model.bottom + 2, "badge " .. index .. " below the model")
            end
            harness.truthy(byName.previewName.bottom + 2 <= byName.model.top, "the preview name above the model")
            harness.truthy(list.right + 2 <= byName.model.left and list.right + 2 <= byName.previewName.left, "list and preview apart")
        end)
    end,

    -- docs/ui-rules.md: the team dialog places every part from TeamDialog.Layout, in the arena (3) and the duel mode (6)
    ["load: team dialog layouts do not overlap (arena 3, duel 6 and 1, with and without the A/B badge)"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            local TeamDialog = addon.TeamDialog
            local function check(label, layout)
                local names = {}
                for index, rect in ipairs(layout.rects) do
                    names[rect.name] = rect
                    harness.truthy(rect.left < rect.right and rect.top < rect.bottom, label .. " " .. rect.name .. " is empty")
                    harness.truthy(rect.left >= 4 and rect.top >= 4 and rect.right <= layout.width - 4 and rect.bottom <= layout.height - 4,
                        ("%s %s is not 4 px inside the dialog"):format(label, rect.name))
                    for other = index + 1, #layout.rects do
                        local second = layout.rects[other]
                        if second.layer == rect.layer then
                            local apart = rect.right + 2 <= second.left or second.right + 2 <= rect.left
                                or rect.bottom + 2 <= second.top or second.bottom + 2 <= rect.top
                            harness.truthy(apart, ("%s: %s overlaps or touches %s"):format(label, rect.name, second.name))
                        end
                    end
                end
                return names
            end
            local arena = TeamDialog.Layout({ wager = 10000 })
            local parts = check("arena", arena)
            harness.truthy(parts.cardLeft and parts.cardRight and parts.wager and parts.chance, "the arena parts")
            -- VS sits on the gap between the two cards' arrows, a layer above the card frames
            harness.truthy(parts.versus.left >= arena.versusGap[1] + 2 and parts.versus.right <= arena.versusGap[2] - 2, "VS clear of the arrows")
            harness.truthy(parts.versus.bottom <= parts.cardLeft.top + 2 + 58, "VS beside the portraits, not over the names")
            for _, request in ipairs({ { mode = "duel", slots = 6, minimum = 1 }, { mode = "duel", slots = 6, minimum = 1, sideBadge = "A" },
                { mode = "duel", slots = 1, minimum = 1 } }) do
                local label = ("duel %d%s"):format(request.slots, request.sideBadge and " A" or "")
                local duel = check(label, TeamDialog.Layout(request))
                harness.truthy(not duel.wager and not duel.chance and not duel.cardLeft, label .. ": no wager, chance or carousel")
                harness.equal(duel.side ~= nil, request.sideBadge ~= nil, label .. ": the badge only when one player plays both")
                harness.truthy(duel.dot6 and duel.status and duel.ring, label .. ": six dots, the status and the ring")
                harness.equal(duel["slot" .. request.slots] ~= nil and duel["slot" .. (request.slots + 1)] == nil, true, label .. ": its slots")
                harness.truthy(duel.list.top - (request.slots > 3 and duel.slot4 or duel.slot1).bottom >= 2, label .. ": the roster below the slots")
            end
        end)
    end,

    ["load: my pick prompt sends the party at once (count, then team, party order), no window; an empty party aborts; both sides still pick A then B"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            addon.Store.Init({}); addon.Store.BindCharacter("Bob-R")
            local now = addon.Utility.Now()
            local AzeCaught = addon.AzeCaught
            local entry = AzeCaught.NoteFound({ npc = 100, name = "Npc100", level = 20, classification = "normal", stats = { type = 1 } }, now)
            entry.caught = 7
            assert(AzeCaught.Select(100, now))
            local boxed = AzeCaught.Boxed()
            assert(AzeCaught.MoveToParty(boxed[1].uid, 2, now)); assert(AzeCaught.MoveToParty(boxed[2].uid, 3, now))
            assert(AzeCaught.ReorderParty(boxed[2].uid, 1))
            local party = {}
            for index, companion in ipairs(AzeCaught.Party()) do party[index] = companion.uid end
            local Duels, DuelPick, TeamDialog, DuelSession = addon.Duels, addon.DuelPick, addon.TeamDialog, addon.DuelSession
            local actions = {}
            addon.Events.On("DUEL_ACTION", function(_, side, action) if side == "a" then actions[#actions + 1] = action.k end end)
            local opponent = DuelSession.Scripted({})
            local session = assert(Duels.Start({ id = "Bob-R#1", seats = { a = Duels.LocalSeat(), b = opponent }, mySides = { a = true }, phase = "picking" }))
            harness.truthy(not TeamDialog.IsOpen() and DuelPick.current == nil, "no pick window")
            harness.equal(table.concat(actions, ","), "count,team", "my count, then my team")
            harness.equal(session.counts.a, 3); harness.equal(#session.teams.a, 3)
            harness.equal(table.concat(session.myUids.a, ","), table.concat(party, ","), "the party in party order")
            session:Submit("b", { k = "team", f = { addon.Duel.Team({ party[1] })[1] } }, opponent)
            harness.equal(session.phase, "fighting")
            Duels.End("abort")
            -- an empty party: the duel ends without a winner
            for _, uid in ipairs(party) do assert(AzeCaught.MoveToBox(uid, now)) end
            session = assert(Duels.Start({ id = "Bob-R#2", seats = { a = Duels.LocalSeat(), b = DuelSession.Scripted({}) }, mySides = { a = true }, phase = "picking" }))
            harness.equal(session.phase, "ended"); harness.equal(session.why, "abort"); harness.equal(session.winner, nil)
            harness.truthy(not TeamDialog.IsOpen())
            for slot, uid in ipairs(party) do assert(AzeCaught.MoveToParty(uid, slot, now)) end
            -- both sides mine (the dev build): A first, then B in the same window
            session = assert(Duels.Start({ id = "Bob-R#5", seats = { a = Duels.LocalSeat(), b = Duels.LocalSeat() }, mySides = { a = true, b = true }, phase = "picking" }))
            harness.equal(DuelPick.current.side, "a"); harness.equal(TeamDialog.state.request.sideBadge, "A")
            harness.equal(TeamDialog.state.request.mode, "duel")
            harness.equal(TeamDialog.Open({ onConfirm = function() return true end }), false, "an arena request does not push the duel pick aside")
            harness.truthy(TeamDialog.Confirm())
            harness.equal(DuelPick.current.side, "b", "then side B"); harness.equal(TeamDialog.state.request.sideBadge, "B")
            harness.truthy(not TeamDialog.state.locked)
            harness.truthy(TeamDialog.Confirm())
            harness.equal(session.phase, "fighting"); harness.truthy(not TeamDialog.IsOpen())
            Duels.End("abort")
            -- Cancel in the both-sides pick ends the duel without a winner
            session = assert(Duels.Start({ id = "Bob-R#6", seats = { a = Duels.LocalSeat(), b = Duels.LocalSeat() }, mySides = { a = true, b = true }, phase = "picking" }))
            TeamDialog.Cancel()
            harness.equal(session.why, "abort"); harness.truthy(not TeamDialog.IsOpen())
        end)
    end,

    ["load: the companion box opens at the innkeeper, refuses in a duel, drops swap/store/order, release asks first, closes with the dialog"] = function(harness)
        separateRegions = true
        local ok, failure = pcall(withStubs, function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            addon.Store.Init({}); addon.Store.BindCharacter("Bob-R")
            local lines = {}
            addon.Print = function(text) lines[#lines + 1] = tostring(text) end
            local now = addon.Utility.Now()
            local AzeCaught, Box = addon.AzeCaught, addon.CompanionBox
            local entry = AzeCaught.NoteFound({ npc = 100, name = "Npc100", level = 20, classification = "normal", stats = { type = 1 } }, now)
            entry.caught = 5
            assert(AzeCaught.Select(100, now))
            -- refused in a duel
            addon.Duels.session = { phase = "fighting" }
            harness.equal(Box.Open(), false); harness.equal(lines[#lines], addon.Text["Finish the duel first."])
            addon.Duels.session = nil
            harness.truthy(Box.Open(), "it opens")
            harness.truthy(Box.IsOpen())
            harness.equal(Box.widgets.partyCount:GetText(), "1/" .. AzeCaught.MAXIMUM_ACTIVE)
            harness.equal(Box.widgets.centre.count:GetText(), "4")
            harness.truthy(Box.widgets.slots[4].uid and not Box.widgets.slots[5].uid, "four box portraits on the ring")
            harness.truthy(Box.widgets.sockets[1].uid and not Box.widgets.sockets[2].uid, "one socket filled")
            -- drops: a box companion onto a free socket joins, onto a party member swaps; a party member into the box
            local first, boxed = AzeCaught.Party()[1], AzeCaught.Boxed(Box.Sort())
            harness.equal(Box.Drop(boxed[1].uid, "box", { kind = "party", slot = 5 }), "join")
            harness.equal(Box.Drop(boxed[2].uid, "box", { kind = "party", slot = 1 }), "swap")
            harness.truthy(AzeCaught.IsBoxed(first.uid), "the swapped one went into the box")
            harness.equal(Box.Drop(boxed[1].uid, "party", { kind = "party", slot = 1 }), "order")
            harness.equal(AzeCaught.Party()[1].uid, boxed[1].uid)
            harness.equal(Box.Drop(boxed[1].uid, "party", { kind = "box" }), "store")
            harness.equal(Box.Drop(boxed[3].uid, "box", nil), nil, "no target: nothing")
            -- a drag without a cursor ends without a drop
            Box.StartDrag(boxed[3].uid, "box")
            harness.truthy(Box.state.drag ~= nil)
            harness.equal(Box.EndDrag(), nil); harness.equal(Box.state.drag, nil)
            -- the sort cycles and is kept
            Box.NextSort(); harness.equal(Box.Sort(), "level"); harness.equal(addon.Store.db.ui.box.sort, "level")
            -- the menu and the release: asks first, Keep keeps, Release lets go
            Box.OpenMenu(boxed[3].uid, Box.widgets.slots[1].button)
            harness.truthy(Box.widgets.menu:IsShown())
            Box.AskRelease(boxed[3].uid)
            harness.truthy(Box.widgets.confirm:IsShown() and not Box.widgets.menu:IsShown(), "the confirm replaces the menu")
            Box.CancelRelease()
            harness.truthy(AzeCaught.Companion(boxed[3].uid), "Keep: still there")
            Box.AskRelease(boxed[3].uid)
            harness.truthy(Box.ConfirmRelease())
            harness.equal(AzeCaught.Companion(boxed[3].uid), nil, "released")
            -- the innkeeper's dialog closes: the box closes
            addon.InnkeeperTab.Update("GOSSIP_CLOSED")
            harness.truthy(not Box.IsOpen(), "closing the dialog closes the box")
            -- the one-time hint
            harness.truthy(Box.Introduce():find(tostring(#AzeCaught.Boxed()), 1, true))
            harness.equal(Box.Introduce(), nil, "only once")
        end)
        separateRegions = false
        if not ok then error(failure, 0) end
    end,

    ["load: the party view from the library orders only; the box below it is to look at; the innkeeper opens the full box"] = function(harness)
        separateRegions = true
        local ok, failure = pcall(withStubs, function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            addon.Store.Init({}); addon.Store.BindCharacter("Bob-R")
            local lines = {}
            addon.Print = function(text) lines[#lines + 1] = tostring(text) end
            local now, Text = addon.Utility.Now(), addon.Text
            local AzeCaught, Box = addon.AzeCaught, addon.CompanionBox
            local widgets, state = Box.widgets, Box.state
            -- empty: it opens with empty sockets
            Box.ToggleParty(); harness.truthy(Box.IsOpen()); harness.truthy(not widgets.sockets[1].uid)
            Box.ToggleParty(); harness.truthy(not Box.IsOpen(), "a second click closes it")
            local entry = AzeCaught.NoteFound({ npc = 100, name = "Npc100", level = 20, classification = "normal", stats = { type = 1 } }, now)
            entry.caught = 6
            assert(AzeCaught.Select(100, now))
            for slot = 2, 3 do assert(AzeCaught.MoveToParty(AzeCaught.Boxed()[1].uid, slot, now)) end
            local function order()
                local out = {}
                for index, companion in ipairs(AzeCaught.Party()) do out[index] = companion.uid end
                return table.concat(out, ",")
            end
            local a, b, c = AzeCaught.Party()[1].uid, AzeCaught.Party()[2].uid, AzeCaught.Party()[3].uid
            local boxed = AzeCaught.Boxed()[1].uid
            local shown = AzeCaught.Shown()
            local function partyOnly(label)
                harness.equal(state.mode, "party", label)
                harness.equal(widgets.title:GetText(), Text["Your party"], label)
                for _, name in ipairs({ "ring", "centre", "sort", "previous", "next", "page" }) do
                    harness.truthy(not widgets[name]:IsShown(), label .. ": no " .. name)
                end
                for _, slot in ipairs(widgets.slots) do harness.truthy(not slot.uid and not slot.button:IsShown(), label .. ": no box portrait") end
                harness.truthy(widgets.fold:IsShown() and widgets.sockets[3].uid, label)
            end
            local function refusesBoxMoves(label)
                local before = order()
                harness.equal(Box.Drop(a, "party", { kind = "box" }), nil, label)
                harness.equal(Box.Drop(a, "party", { kind = "release" }), nil, label)
                harness.equal(Box.Drop(boxed, "box", { kind = "party", slot = 1 }), nil, label)
                harness.equal(Box.Drop(boxed, "box", { kind = "party", slot = 5 }), nil, label)
                Box.Toggle(a); Box.Toggle(boxed); Box.AskRelease(a)
                harness.truthy(not widgets.confirm:IsShown(), label .. ": no release question")
                harness.equal(Box.ConfirmRelease(), false, label)
                harness.equal(order(), before, label); harness.equal(#AzeCaught.Boxed(), 3, label)
                Box.OpenMenu(a, widgets.sockets[1].button)
                harness.truthy(widgets.menu.rename:IsShown() and widgets.menu.details:IsShown(), label)
                harness.truthy(not widgets.menu.move:IsShown() and not widgets.menu.release:IsShown(), label .. ": rename and details only")
                Box.CloseMenu()
            end
            Box.ToggleParty(); partyOnly("opened from the library")
            harness.equal(Box.Drop(c, "party", { kind = "party", slot = 1 }), "order")
            harness.equal(order(), table.concat({ c, b, a }, ","), "the two swapped")
            harness.truthy(AzeCaught.Shown() ~= shown and AzeCaught.Shown().uid == c, "the new first one is the main companion and shown")
            harness.truthy(widgets.sockets[1].dot:IsShown() and not widgets.sockets[3].dot:IsShown(), "the dot marks the main companion")
            refusesBoxMoves("party view")
            -- an NPC's dialog closing leaves it open
            addon.InnkeeperTab.Update("GOSSIP_CLOSED"); harness.truthy(Box.IsOpen())
            -- the box to look at: portraits, sort and pages, but no way in or out
            Box.ToggleFold()
            harness.equal(state.mode, "look"); harness.truthy(widgets.ring:IsShown() and widgets.sort:IsShown() and widgets.slots[3].uid)
            harness.equal(widgets.centre.count:GetText(), "3")
            refusesBoxMoves("looking into the box")
            Box.StartDrag(boxed, "box")
            harness.equal(state.drag, nil, "a boxed one cannot be picked up"); harness.equal(lines[#lines], Text["Go to an innkeeper to put it into your party."])
            Box.ToggleFold(); partyOnly("folded again")
            -- the innkeeper: the full box, and back
            harness.truthy(Box.Open()); harness.equal(state.mode, "box"); harness.equal(widgets.title:GetText(), Text["Companion box"])
            harness.truthy(widgets.ring:IsShown() and not widgets.fold:IsShown())
            Box.ToggleFold(); harness.equal(state.mode, "box", "nothing to fold at the innkeeper")
            Box.OpenMenu(a, widgets.sockets[1].button)
            harness.truthy(widgets.menu.move:IsShown() and widgets.menu.release:IsShown())
            Box.AskRelease(a); harness.truthy(widgets.confirm:IsShown())
            Box.Open("party"); partyOnly("after the full box")
            harness.truthy(not widgets.confirm:IsShown() and not state.confirmUid, "the release question is gone")
            -- combat during a drag: closed, nothing moved; refused while it lasts
            local before = order()
            Box.StartDrag(a, "party"); harness.truthy(state.drag)
            Box.events:GetScript("OnEvent")(Box.events, "PLAYER_REGEN_DISABLED")
            harness.truthy(not Box.IsOpen() and not state.drag and not widgets.ghost.frame:IsShown()); harness.equal(order(), before)
            addon.Api.InCombat = function() return true end
            Box.ToggleParty(); harness.truthy(not Box.IsOpen()); harness.equal(lines[#lines], Text["Not in combat."])
        end)
        separateRegions = false
        if not ok then error(failure, 0) end
    end,

    ["load: every game with a companion plays with the first of the party, whichever one the carousel shows"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            addon.Store.Init({}); addon.Store.BindCharacter("Bob-R")
            local now, AzeCaught = addon.Utility.Now(), addon.AzeCaught
            local entry = AzeCaught.NoteFound({ npc = 100, name = "Npc100", level = 20, classification = "normal", stats = { type = 1 } }, now)
            entry.caught = 3
            assert(AzeCaught.Select(100, now))
            for slot = 2, 3 do assert(AzeCaught.MoveToParty(AzeCaught.Boxed()[1].uid, slot, now)) end
            addon.UI.ShowFull()
            local views = {
                runner = { addon.RunnerView, "runnerView", addon.RunnerView.Refresh },
                lanes = { addon.LaneRunnerView, "runnerView", addon.LaneRunnerView.Refresh },
                survivor = { addon.SurvivorArena, "petView", addon.SurvivorArena.RefreshPet },
            }
            for game, view in pairs(views) do
                addon.GamesTab.SelectGame(game)
                local model, shown = assert(view[1].widgets[view[2]], game), nil
                local show = model.Show
                model.Show = function(companion) shown = companion; return show(companion) end
                assert(AzeCaught.SetShown(AzeCaught.Party()[2].uid))
                view[3]()
                harness.truthy(shown == AzeCaught.Party()[1], game .. ": the main companion, not the shown one")
                local last = AzeCaught.Party()[3]
                assert(AzeCaught.ReorderParty(last.uid, 1))
                addon.Events.Fire("CAUGHT_CHANGED")
                harness.truthy(shown == last, game .. ": the new first one at once")
                model.Show = show
            end
        end)
    end,

    -- docs/ui-rules.md: the battle view places every part from DuelView.Layout; every state of it is checked
    ["load: duel view does not overlap (menus, 0-4 moves, 1-6 slots, forced switch, 0-9 items, 1-6 targets, badge, both dialogs, paused)"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            local DuelView = addon.DuelView
            local function inside(inner, outer)
                return inner.left >= outer.left and inner.right <= outer.right and inner.top >= outer.top and inner.bottom <= outer.bottom
            end
            local function intersects(first, second)
                return first.left < second.right and second.left < first.right and first.top < second.bottom and second.top < first.bottom
            end
            local OWNER = { plate = "^(plate%u%l+)", card = "^(%a+%d)", modalPart = "^(forfeitBox)$" }
            local states = {}
            for _, menu in ipairs({ "main", "none" }) do states[#states + 1] = { menu = menu } end
            for moves = 0, 4 do states[#states + 1] = { menu = "moves", moves = moves } end
            for team = 1, 6 do states[#states + 1] = { menu = "switch", team = team }; states[#states + 1] = { menu = "switch", team = team, forced = true } end
            for items = 0, DuelView.ITEM_SLOTS do states[#states + 1] = { menu = "items", items = items } end
            for team = 1, 6 do states[#states + 1] = { menu = "target", team = team } end
            local count = #states
            for index = 1, count do
                local base = states[index]
                for _, extra in ipairs({ { badge = true }, { modal = "forfeit" }, { modal = "result", badge = true }, { paused = true },
                    { paused = true, modal = "forfeit" } }) do
                    local options = {}
                    for key, value in pairs(base) do options[key] = value end
                    for key, value in pairs(extra) do options[key] = value end
                    states[#states + 1] = options
                end
            end
            for _, options in ipairs(states) do
                local label = ("%s m%s t%s%s%s%s%s"):format(options.menu, tostring(options.moves), tostring(options.team),
                    options.forced and " forced" or "", options.badge and " badge" or "", options.modal and (" " .. options.modal) or "",
                    options.paused and " paused" or "")
                local layout = DuelView.Layout(options)
                local rects, byName = layout.rects, layout.byName
                for i, rect in ipairs(rects) do
                    harness.truthy(rect.left < rect.right and rect.top < rect.bottom, label .. " " .. rect.name .. " is empty")
                    harness.truthy(rect.left >= 4 and rect.top >= 4 and rect.right <= layout.width - 4 and rect.bottom <= layout.height - 4,
                        label .. ": " .. rect.name .. " is not 4 px inside the frame")
                    for j = i + 1, #rects do
                        local second = rects[j]
                        if second.layer == rect.layer then
                            local apart = rect.right + 2 <= second.left or second.right + 2 <= rect.left
                                or rect.bottom + 2 <= second.top or second.bottom + 2 <= rect.top
                            harness.truthy(apart, ("%s: %s overlaps or touches %s"):format(label, rect.name, second.name))
                        end
                    end
                    -- the parts lie inside their plate, card or box
                    local pattern = OWNER[rect.layer]
                    if pattern then
                        local owner = byName[rect.name:match(pattern) or ""]
                            or (rect.layer == "modalPart" and (rect.name:match("^pause") and byName.pauseBox or byName.forfeitBox))
                        harness.truthy(owner and inside(rect, owner), label .. ": " .. rect.name .. " inside its owner")
                    end
                    -- the HUD never covers a model; the menu and the chrome stay off the scene
                    if rect.layer == "hud" or rect.layer == "plate" then
                        harness.truthy(not intersects(rect, byName.modelTop) and not intersects(rect, byName.modelBottom),
                            label .. ": " .. rect.name .. " covers a model")
                        harness.truthy(inside(rect, byName.scene), label .. ": the plate stays in the scene")
                    end
                    if rect.layer == "menu" or rect.layer == "card" or rect.layer == "chrome" then
                        harness.truthy(not intersects(rect, byName.scene), label .. ": " .. rect.name .. " is on the scene")
                    end
                    if rect.layer == "scene" then harness.truthy(inside(rect, byName.scene), label .. ": the model area in the scene") end
                end
                harness.equal(byName.back ~= nil, (options.menu == "moves") or options.menu == "items" or options.menu == "target"
                    or (options.menu == "switch" and not options.forced),
                    label .. ": Back except after a faint")
                harness.equal(byName.ringBadge ~= nil, options.badge == true, label .. ": the badge only in both")
                -- the paused box: only without a dialog, over the scene, never over the HUD
                harness.equal(byName.pauseBox ~= nil, options.paused == true and options.modal == nil, label .. ": the paused box")
                if byName.pauseBox then
                    harness.truthy(inside(byName.pauseBox, byName.scene), label .. ": the paused box in the scene")
                    for _, rect in ipairs(rects) do
                        if rect.layer == "hud" or rect.layer == "plate" then
                            harness.truthy(not intersects(byName.pauseBox, rect), label .. ": the paused box covers " .. rect.name)
                        end
                    end
                end
                if options.menu == "switch" then
                    harness.truthy(byName["slot" .. options.team] and not byName["slot" .. (options.team + 1)], label .. ": one slot per companion")
                end
                if options.menu == "target" then
                    harness.truthy(byName["target" .. options.team] and not byName["target" .. (options.team + 1)], label .. ": one portrait per companion")
                end
                if options.menu == "items" then
                    harness.truthy((options.items == 0 or byName["item" .. options.items]) and not byName["item" .. (options.items + 1)], label .. ": one slot per item")
                end
            end
        end)
    end,

    ["load: the duel view opens at the fight, plays queued events in order, locks input meanwhile, switches, replaces, asks before giving up, shows the end and closes"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            addon.Store.Init({}); addon.Store.BindCharacter("Bob-R")
            local now = addon.Utility.Now()
            local entry = addon.AzeCaught.NoteFound({ npc = 100, name = "Npc100", level = 20, classification = "normal", stats = { type = 1 } }, now)
            entry.caught = 3
            assert(addon.AzeCaught.Select(100, now))
            local Duels, DuelView, TeamDialog, DuelSession, Duel = addon.Duels, addon.DuelView, addon.TeamDialog, addon.DuelSession, addon.Duel
            local clock = 1000
            local function run(seconds)
                for _ = 1, math.ceil(seconds / 0.1) do clock = clock + 0.1; DuelView.Update(clock) end
            end
            local roster = TeamDialog.Rows()
            local function theirTeam(count)
                local uids = {}
                for index = 1, count do uids[index] = roster[index].uid end
                return assert(Duel.Team(uids))
            end
            -- me against a scripted seat: the view opens when both teams are in
            local opponent = DuelSession.Scripted({})
            assert(addon.AzeCaught.MoveToParty(addon.AzeCaught.Boxed()[1].uid, 2, now))
            local session = assert(Duels.Start({ id = "Bob-R#10", seats = { a = Duels.LocalSeat(), b = opponent }, mySides = { a = true }, phase = "picking" }))
            harness.equal(#session.teams.a, 2, "the party of two went out")
            harness.truthy(not DuelView.IsOpen(), "not before the fight")
            session:Submit("b", { k = "team", f = theirTeam(2) }, opponent)
            harness.equal(session.phase, "fighting")
            harness.truthy(DuelView.IsOpen(), "the fight opens the view")
            harness.equal(DuelView.state.bottom, "a"); harness.equal(DuelView.state.players.b, addon.Text["Bot"])
            harness.equal(session:Needs().a, "choose"); harness.equal(session:Needs().b, "choose", "both choose at the same time")
            harness.truthy(not DuelView.CanAct(), "the intro plays first")
            run(DuelView.INTRO_SECONDS + 0.5)
            harness.truthy(DuelView.CanAct(), "after the intro my turn")
            -- a move: the cards, the submit, input locked while it plays
            DuelView.OpenMenu("moves")
            harness.equal(DuelView.state.menu, "moves")
            harness.equal(DuelView.UseMove("nonsense"), false)
            harness.truthy(DuelView.UseMove("attack"))
            harness.equal(session.state.round, 1, "nothing plays before both have chosen")
            harness.equal(DuelView.state.menu, "main")
            harness.equal(#DuelView.state.queue, 0); harness.truthy(not DuelView.CanAct(), "a choice is final")
            harness.equal(DuelView.ChosenButton(), "attack")
            harness.truthy(DuelView.widgets.buttons.attack.lit and not DuelView.widgets.buttons.switch.lit, "the chosen button stays lit")
            harness.equal(DuelView.widgets.buttons.attack.reason, addon.Text["You have chosen."])
            harness.truthy(DuelView.widgets.plates.bottom.turn.chosen and DuelView.widgets.plates.bottom.turn:IsShown(), "a tick at my plate")
            harness.truthy(not DuelView.widgets.plates.top.turn.chosen, "none at theirs")
            -- their choice plays the round: one queued part per step, each with the state right after it
            session:Submit("b", { k = "move", id = "focus" }, opponent)
            harness.equal(session.state.round, 2)
            harness.truthy(#DuelView.state.queue + (DuelView.state.current and 1 or 0) >= 3, "the order and both turns wait")
            harness.equal(Duel.Checksum(DuelView.state.queue[#DuelView.state.queue].state), Duel.Checksum(session.state), "the last part ends with the round")
            harness.truthy(not DuelView.CanAct(), "locked while the events play")
            local before = #addon.AzeCaught.JournalLines(200, "duel")
            run(4)
            harness.truthy(#addon.AzeCaught.JournalLines(200, "duel") >= before + 5, "order, move, hit, move, boost journaled")
            harness.equal(Duel.Checksum(DuelView.state.shown), Duel.Checksum(session.state), "the shown state caught up")
            harness.truthy(DuelView.CanAct())
            -- a switch comes first in the round
            harness.truthy(DuelView.UseSlot(2))
            session:Submit("b", { k = "move", id = "focus" }, opponent)
            harness.equal(session.state.sides.a.active, 2)
            local bottomActor = DuelView.widgets.actors.bottom
            run(1.4)
            harness.equal(bottomActor.slot, 2, "the slide in shows the companion that came in")
            run(4)
            harness.equal(bottomActor.slot, 2); harness.equal(DuelView.state.shown.sides.a.active, 2)
            harness.equal(DuelView.widgets.plates.bottom.row.hp, session.state.sides.a.team[2].hp, "the plate shows the new one")
            -- my companion faints: the switch list opens by itself, without Back; the replacement is free
            session.state.sides.a.team[2].hp = 1
            harness.truthy(DuelView.UseMove("focus"))
            session:Submit("b", { k = "move", id = "attack" }, opponent)
            run(5)
            harness.equal(session:Needs().a, "replace")
            harness.equal(DuelView.state.menu, "switch")
            harness.truthy(DuelView.LayoutOptions().forced, "no Back after a faint")
            DuelView.OpenMenu("main")
            harness.equal(DuelView.state.menu, "switch", "it stays until I choose")
            harness.truthy(DuelView.UseSlot(1))
            run(3)
            harness.equal(bottomActor.slot, 1, "the replacement shows")
            -- the world map mid-duel hides the view: it comes back as it was, without the give-up confirm; once the
            -- duel has ended in that frame it stays closed
            do
                local realAfter, realClock, waiting = C_Timer.After, addon.Api.Clock, {}
                C_Timer.After = function(_, callback) waiting[#waiting + 1] = callback end
                addon.Api.Clock = function() return 500 end
                DuelView.widgets.frame:Hide(); DuelView.OnHidden(); addon.UIHelpers.MarkClientClose("map")
                harness.equal(#waiting, 1); waiting[1]()
                harness.truthy(DuelView.IsOpen() and DuelView.widgets.frame:IsShown(), "the map keeps the battle view")
                harness.equal(DuelView.state.modal, nil, "no give-up confirm after the map")
                addon.UIHelpers.clientClose.at, addon.UIHelpers.clientClose.by = nil, nil
                C_Timer.After, addon.Api.Clock = realAfter, realClock
            end
            -- closing mid-duel asks first; Escape too; "Cancel" keeps the duel
            DuelView.RequestClose()
            harness.equal(DuelView.state.modal, "forfeit"); harness.truthy(DuelView.IsOpen())
            DuelView.CloseModal()
            harness.equal(DuelView.state.modal, nil)
            do   -- the decision waits one frame (a world map may show after the hide)
                local realAfter, waiting = C_Timer.After, {}
                C_Timer.After = function(_, callback) waiting[#waiting + 1] = callback end
                DuelView.OnHidden()
                C_Timer.After = realAfter
                harness.equal(#waiting, 1, "decided on the next frame")
                waiting[1]()
            end
            harness.equal(DuelView.state.modal, "forfeit", "Escape asks too")
            harness.truthy(not DuelView.CanAct(), "no input under the dialog")
            harness.truthy(DuelView.Forfeit())
            harness.equal(session.phase, "ended"); harness.equal(session.winner, "b")
            run(1)
            harness.equal(DuelView.state.modal, "result"); harness.equal(DuelView.state.result.kind, "defeat")
            harness.truthy(DuelView.IsOpen(), "the result shows")
            run(DuelView.RESULT_SECONDS + 0.5)
            harness.truthy(not DuelView.IsOpen(), "then the frame closes")
            -- both sides mine: side A at the bottom, the side that has to choose acts, a badge on the ring
            session = assert(Duels.Start({ id = "Bob-R#11", seats = { a = Duels.LocalSeat(), b = Duels.LocalSeat() }, mySides = { a = true, b = true }, phase = "picking" }))
            harness.truthy(TeamDialog.Confirm()); harness.truthy(TeamDialog.Confirm())
            harness.truthy(DuelView.IsOpen()); harness.equal(DuelView.state.bottom, "a")
            run(DuelView.INTRO_SECONDS + 0.5)
            harness.equal(DuelView.Turn().badge, "A")
            harness.truthy(DuelView.UseMove("guard"))
            harness.equal(DuelView.Turn().side, "b"); harness.equal(DuelView.Turn().badge, "B"); harness.truthy(DuelView.CanAct())
            harness.truthy(DuelView.UseMove("guard"))
            Duels.End("abort")
            run(6)
            harness.equal(DuelView.state.result.kind, "cancelled", "the round plays, then the end")
            run(DuelView.RESULT_SECONDS + 0.5)
            harness.truthy(not DuelView.IsOpen())
            -- watching (no side mine): it shows, never acts, closes without asking
            local seatA, seatB = DuelSession.Scripted({}), DuelSession.Scripted({})
            session = assert(Duels.Start({ id = "Bob-R#12", seats = { a = seatA, b = seatB }, mySides = {}, phase = "picking" }))
            session:Submit("a", { k = "team", f = theirTeam(1) }, seatA); session:Submit("b", { k = "team", f = theirTeam(1) }, seatB)
            harness.truthy(DuelView.IsOpen())
            run(DuelView.INTRO_SECONDS + 0.5)
            harness.truthy(not DuelView.CanAct(), "watching never acts")
            DuelView.RequestClose()
            harness.truthy(not DuelView.IsOpen(), "closing while watching does not ask"); harness.equal(session.phase, "fighting")
            Duels.End("abort")
        end)
    end,

    ["load: combat pauses the duel: paused box, no input, the ring stands; out of combat it goes on; the end option; the invite's pause icon"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            addon.Store.Init({}); addon.Store.BindCharacter("Bob-R")
            local now = addon.Utility.Now()
            local entry = addon.AzeCaught.NoteFound({ npc = 100, name = "Npc100", level = 20, classification = "normal", stats = { type = 1 } }, now)
            entry.caught = 3
            assert(addon.AzeCaught.Select(100, now))
            local Duels, DuelView, TeamDialog, DuelSession, Duel, Text = addon.Duels, addon.DuelView, addon.TeamDialog, addon.DuelSession, addon.Duel, addon.Text
            local clock = 1000
            local function run(seconds)
                for _ = 1, math.ceil(seconds / 0.1) do clock = clock + 0.1; DuelView.Update(clock) end
            end
            local roster = TeamDialog.Rows()
            local theirs = assert(Duel.Team({ roster[1].uid }))
            harness.equal(Duels.Settings().combat, "pause", "pause by default")
            local opponent = DuelSession.Scripted({})
            local session = assert(Duels.Start({ id = "Bob-R#20", seats = { a = Duels.LocalSeat(), b = opponent }, mySides = { a = true }, phase = "picking" }))
            harness.truthy(session.pause, "my option counts against a bot")
            session:Submit("b", { k = "team", f = theirs }, opponent)
            harness.equal(session.phase, "fighting")
            run(DuelView.INTRO_SECONDS + 0.5)
            harness.truthy(DuelView.CanAct(), "my turn")
            harness.truthy(not DuelView.widgets.pauseBox:IsShown(), "no paused box while the duel runs")
            Duels.OnCombat(true)
            harness.truthy(session:IsPaused() and session.paused.a, "my side paused")
            harness.truthy(not DuelView.CanAct(), "no input while paused")
            harness.truthy(DuelView.widgets.pauseBox:IsShown(), "the paused box shows")
            harness.equal(DuelView.PauseLines(addon.Utility.Now()).reason, Text["You are in combat."])
            harness.equal(DuelView.UseMove("attack"), false)
            harness.equal(DuelView.widgets.buttons.attack.reason, Text["The duel is paused: a player is in combat."])
            local left = session:SecondsLeft("a", addon.Utility.Now())
            harness.equal(session:SecondsLeft("a", addon.Utility.Now() + 500), left, "the timer stands")
            session.paused.b = true
            harness.equal(DuelView.PauseLines(addon.Utility.Now()).reason, Text["Both players are in combat."])
            session.paused.b = nil
            Duels.OnCombat(false)
            harness.truthy(not session:IsPaused(), "out of combat")
            harness.truthy(not DuelView.widgets.pauseBox:IsShown())
            harness.truthy(DuelView.CanAct(), "my turn again")
            harness.truthy(DuelView.UseMove("attack"))
            -- the forfeit dialog hides the paused box; giving up works while paused
            Duels.OnCombat(true)
            DuelView.AskForfeit()
            harness.truthy(not DuelView.widgets.pauseBox:IsShown(), "the dialog hides the paused box")
            harness.truthy(DuelView.Forfeit(), "giving up never waits")
            harness.equal(session.winner, "b")
            Duels.OnCombat(false)
            DuelView.Close()
            -- the option "end": combat ends the duel as before
            local Options = addon.AzeCaughtOptions
            Options.ToggleDuelCombat()
            harness.equal(Duels.Settings().combat, "end")
            session = assert(Duels.Start({ id = "Bob-R#21", seats = { a = Duels.LocalSeat(), b = DuelSession.Scripted({}) }, mySides = { a = true }, phase = "picking" }))
            harness.truthy(not session.pause)
            Duels.OnCombat(true)
            harness.equal(session.why, "combat"); harness.equal(session.winner, nil)
            Options.ToggleDuelCombat()
            harness.equal(Duels.Settings().combat, "pause")
            -- the invite prompt: the pause icon follows the invite's rule
            local function invited(id, pause)
                local remote = { kind = "remote", remote = true, opponent = "Ann-R", side = "a" }
                return Duels.Start({ id = id, seats = { a = remote, b = Duels.localSeatFor("b", "Ann-R") }, mySides = { b = true }, pause = pause })
            end
            local invite = assert(invited("Ann-R#1", true))
            harness.truthy(addon.DuelPrompt.widgets.pause:IsShown(), "pause icon on a pausing invite")
            invite:Submit("a", { k = "end", why = "abort" })
            invite = assert(invited("Ann-R#2", false))
            harness.truthy(not addon.DuelPrompt.widgets.pause:IsShown(), "no pause icon when combat ends the duel")
            harness.truthy(not invite.pause)
            invite:Submit("a", { k = "end", why = "abort" })
        end)
    end,

    ["load: the duel Items menu lists owned battle items, uses the turn, takes an item only when the duel applied it; Smelling Salts pick a fainted portrait"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            addon.Store.Init({}); addon.Store.BindCharacter("Bob-R")
            local now = addon.Utility.Now()
            local entry = addon.AzeCaught.NoteFound({ npc = 100, name = "Npc100", level = 20, classification = "normal", stats = { type = 1 } }, now)
            entry.caught = 3
            assert(addon.AzeCaught.Select(100, now))
            local Duels, DuelView, TeamDialog, DuelSession, Duel, Items = addon.Duels, addon.DuelView, addon.TeamDialog, addon.DuelSession, addon.Duel, addon.Items
            local clock = 1000
            local function run(seconds)
                for _ = 1, math.ceil(seconds / 0.1) do clock = clock + 0.1; DuelView.Update(clock) end
            end
            local roster = TeamDialog.Rows()
            local opponent = DuelSession.Scripted({})
            assert(addon.AzeCaught.MoveToParty(addon.AzeCaught.Boxed()[1].uid, 2, now))
            local session = assert(Duels.Start({ id = "Bob-R#20", seats = { a = Duels.LocalSeat(), b = opponent }, mySides = { a = true }, phase = "picking" }))
            harness.equal(#session.teams.a, 2, "the party of two went out")
            session:Submit("b", { k = "team", f = assert(Duel.Team({ roster[1].uid, roster[2].uid })) }, opponent)
            run(DuelView.INTRO_SECONDS + 0.5)
            harness.truthy(DuelView.CanAct())
            local itemsButton = DuelView.widgets.buttons.items
            -- none owned: the bag is greyed with its reason; the menu stays closed
            harness.equal(itemsButton.enabled, false); harness.equal(itemsButton.reason, addon.Text["No battle items"])
            DuelView.OpenMenu("items")
            harness.equal(DuelView.state.menu, "main")
            Items.Inventory().healingDraught, Items.Inventory().smellingSalts, Items.Inventory().meat = 2, 1, 4
            DuelView.Refresh()
            harness.equal(itemsButton.enabled, true)
            DuelView.OpenMenu("items")
            harness.equal(DuelView.state.menu, "items")
            harness.equal(DuelView.LayoutOptions().items, 2, "only the battle items, with counts")
            harness.equal(DuelView.widgets.items[1].itemID, "healingDraught"); harness.equal(DuelView.widgets.items[1].count:GetText(), "2")
            -- a refused action keeps the item and the turn
            harness.equal(DuelView.UseItem("healingDraught"), false, "full health")
            harness.equal(Items.Count("healingDraught"), 2); harness.equal(session:Needs().a, "choose")
            harness.equal(DuelView.UseItem("meat"), false, "not a battle item")
            -- chosen: the item stays until the round has used it
            session.state.sides.a.team[1].hp = 10
            harness.truthy(DuelView.UseItem("healingDraught"))
            harness.equal(Items.Count("healingDraught"), 2, "not used before the round plays")
            harness.equal(DuelView.ChosenButton(), "items")
            session:Submit("b", { k = "move", id = "block" }, opponent)
            harness.equal(Items.Count("healingDraught"), 1); harness.equal(session.state.round, 2); harness.equal(session.state.sides.a.items, 1)
            harness.truthy(session.state.sides.a.team[1].hp > 10)
            harness.equal(DuelView.state.menu, "main")
            run(5)
            harness.truthy(DuelView.CanAct())
            -- Smelling Salts: the target pick first; only a fainted portrait takes it; Back returns to the items
            DuelView.OpenMenu("items")
            local salts = DuelView.widgets.items[2]
            harness.equal(salts.itemID, "smellingSalts"); harness.equal(salts.refusal, "fainted", "none fainted: greyed")
            harness.equal(DuelView.UseItem("smellingSalts"), false)
            session.state.sides.a.team[2].hp, session.state.sides.a.team[2].fainted = 0, true
            DuelView.Refresh()
            harness.equal(rawget(salts, "refusal"), nil, "usable now")
            harness.truthy(DuelView.UseItem("smellingSalts"))
            harness.equal(DuelView.state.menu, "target"); harness.equal(Items.Count("smellingSalts"), 1, "not used yet")
            harness.equal(DuelView.LayoutOptions().team, 2)
            harness.equal(DuelView.widgets.targets[1].refusal, "slot"); harness.equal(rawget(DuelView.widgets.targets[2], "refusal"), nil)
            harness.equal(DuelView.UseTarget(1), false, "a standing companion")
            harness.equal(session:Needs().a, "choose")
            harness.truthy(DuelView.UseTarget(2))
            session:Submit("b", { k = "move", id = "guard" }, opponent)
            harness.equal(Items.Count("smellingSalts"), 0); harness.equal(session.state.round, 3)
            harness.truthy(session.state.sides.a.team[2].hp > 0); harness.equal(session.state.sides.a.active, 1, "it waits on the bench")
            run(5)
            harness.equal(DuelView.widgets.actors.bottom.slot, 1, "the bench revive does not change the model")
            -- the fight's limit closes the menu
            session.state.sides.a.items = Duel.ITEMS_PER_FIGHT
            DuelView.Refresh()
            harness.equal(itemsButton.enabled, false); harness.equal(itemsButton.reason, addon.Text["No battle items left this fight."])
            Duels.End("abort")
        end)
    end,

    ["load: the tour leads a new player through every step and back, waits when it must, then gives the tips once"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            addon.Store.Init({}); addon.Store.BindCharacter("Bob-R")
            local TourArrow, Tour, UI, PetView, GamesTab, Panel = addon.TourArrow, addon.Tour, addon.UI, addon.PetView, addon.GamesTab, addon.AzeCaughtPanel
            local Api = addon.Api
            Api.InCombat = function() return false end
            Api.InInstance = function() return "none" end
            local widgets = TourArrow.widgets
            -- the stubs know no places: a frame is on the screen while `shows` says so
            local function put(frame, shows)
                harness.truthy(frame, "a frame the tour points at is gone")
                frame.IsVisible = shows
                for method, value in pairs({ GetLeft = 400, GetRight = 420, GetBottom = 300, GetTop = 320 }) do frame[method] = function() return value end end
            end
            UIParent.GetWidth, UIParent.GetHeight = function() return 1366 end, function() return 768 end
            UI.SetMode("full"); UI.SetMode("minimal")
            local isFull = function() return UI.parts.window:IsShown() end
            local isPet = function() return PetView.IsShown() end
            for _, name in ipairs({ "header", "sidebarButton", "changeLogButton", "grip", "switchButton" }) do put(UI.parts[name], isFull) end
            put(GamesTab.widgets.balanceHover, isFull)
            for _, button in pairs(GamesTab.widgets.gameButtons) do put(button, isFull) end
            for _, button in pairs(Panel.widgets.viewButtons) do put(button, function() return isFull() and GamesTab.state.game == "caught" end) end
            put(Panel.widgets.dungeonsButton, function() return isFull() and Panel.state.view == "collection" end)
            put(PetView.widgets.pet, isPet); put(PetView.widgets.switch, isPet)
            local never = function() return false end
            for _, key in ipairs({ "trainButton", "next" }) do put(PetView.widgets[key], never) end
            put(PetView.widgets.gauges.feed, never)

            -- the note's text as the client measures it: a set height cuts what does not fit, and is all it reports then
            local createFontString = UI.Widgets.CreateFontString
            UI.Widgets.CreateFontString = function(...)
                local fontString, width, height = stub(), 0, 0
                fontString.SetWidth = function(_, value) width = value end
                fontString.SetHeight = function(_, value) height = value end
                fontString.SetSize = function(_, newWidth, newHeight) width, height = newWidth, newHeight end
                fontString.Needed = function() return 12 * math.max(1, math.ceil(#fontString:GetText() * 6 / math.max(width, 1))) end
                fontString.GetStringHeight = function() return height > 0 and math.min(fontString.Needed(), height) or fontString.Needed() end
                fontString.IsTruncated = function() return height > 0 and fontString.Needed() > height end
                return fontString
            end

            harness.truthy(not TourArrow.HasPlayed(), "a new account")
            TourArrow.Look()
            harness.equal(TourArrow.state.pointer.key, "pet"); harness.truthy(widgets.frame:IsShown() and widgets.arrow:IsShown())
            harness.truthy(TourArrow.IsTouring())
            UI.Widgets.CreateFontString = createFontString
            -- waits in combat, in a dungeon and while a game runs
            Api.InCombat = function() return true end
            TourArrow.Look(); harness.truthy(not widgets.frame:IsShown() and not widgets.arrow:IsShown(), "hidden in combat")
            Api.InCombat = function() return false end
            Api.InInstance = function() return "party" end
            TourArrow.Look(); harness.equal(TourArrow.state.pointer, nil, "hidden in a dungeon")
            Api.InInstance = function() return "none" end
            GamesTab.state.flipping = true
            TourArrow.Look(); harness.equal(TourArrow.state.pointer, nil, "hidden while the coin flies")
            GamesTab.state.flipping = false
            -- every step has a target after Next, and opens its own place
            TourArrow.Look()
            for index, step in ipairs(Tour.STEPS) do
                local pointer = TourArrow.state.pointer
                harness.truthy(pointer, "nothing to point at for " .. step.key)
                harness.equal(pointer.key, step.key); harness.truthy(not pointer.isReturn, step.key .. " points at itself")
                harness.equal(widgets.counter:GetText() ~= nil, true)
                harness.truthy(not widgets.text:IsTruncated(), "the note cuts the text of " .. step.key)
                if step.place == "full" then harness.truthy(isFull(), step.key .. " opens the window") end
                if step.game then harness.equal(GamesTab.state.game, step.game) end
                if step.view and not Panel.ViewLocked(step.view) then harness.equal(Panel.state.view, step.view) end
                if index == 9 then
                    -- the player looks elsewhere: the arrow shows the way back, Next goes there
                    harness.truthy(pointer.text:find("Catch a companion first", 1, true), "the inventory is locked without a companion")
                    GamesTab.SelectGame("coin"); TourArrow.Look()
                    harness.truthy(TourArrow.state.pointer.isReturn); harness.equal(TourArrow.state.pointer.target, GamesTab.widgets.gameButtons.caught)
                    UI.SetMode("minimal"); TourArrow.Look()
                    harness.truthy(TourArrow.state.pointer.isReturn); harness.equal(TourArrow.state.pointer.target, PetView.widgets.switch)
                    TourArrow.Go(1)
                    harness.equal(TourArrow.state.pointer.key, "inventory"); harness.truthy(not TourArrow.state.pointer.isReturn)
                    -- back opens the step before
                    TourArrow.Go(-1); harness.equal(TourArrow.state.pointer.key, "arena"); TourArrow.Go(1)
                end
                TourArrow.Go(1)
            end
            harness.equal(addon.db.ui.tour.step, "done"); harness.equal(TourArrow.state.pointer, nil); harness.truthy(not widgets.frame:IsShown())
            -- a tip: seen after some seconds once its target is gone, the next one by its tick, the rest by the cross
            local gaugeShows, trainShows = true, false
            put(PetView.widgets.gauges.feed, function() return gaugeShows end); put(PetView.widgets.trainButton, function() return trainShows end)
            TourArrow.Look(); harness.equal(TourArrow.state.pointer.key, "care"); harness.truthy(not TourArrow.IsTouring())
            harness.truthy(not widgets.back:IsShown(), "a tip has only its tick and the cross")
            gaugeShows = false
            TourArrow.Look(); harness.truthy(not Tour.IsTipSeen(addon.db.ui, "care"), "too short to be read")
            gaugeShows = true
            TourArrow.Look()
            for _ = 1, 45 do TourArrow.Tick(0.2) end
            gaugeShows, trainShows = false, true
            TourArrow.Look(); harness.truthy(Tour.IsTipSeen(addon.db.ui, "care")); harness.equal(TourArrow.state.pointer.key, "train")
            Api.InCombat = function() return true end
            TourArrow.Look(); harness.equal(TourArrow.state.pointer, nil, "no tip about the pet view in combat")
            Api.InCombat = function() return false end
            TourArrow.Look(); TourArrow.Go(1); harness.truthy(Tour.IsTipSeen(addon.db.ui, "train"))
            gaugeShows = true; addon.db.ui.tour.tips.care = nil
            TourArrow.Look(); TourArrow.Close(); harness.truthy(not Tour.HasTips(addon.db.ui), "no more tips")
            -- a client that hides a frame's place or its visibility: nothing is shown, nothing fails
            addon.SlashCommands.tour(""); harness.equal(TourArrow.state.pointer.key, "pet"); harness.truthy(Tour.HasTips(addon.db.ui))
            PetView.widgets.pet.GetLeft = function() error("hidden") end
            TourArrow.Look(); harness.truthy(not widgets.frame:IsShown())
            PetView.widgets.pet.IsVisible = function() error("hidden") end
            TourArrow.Look(); harness.equal(TourArrow.state.pointer, nil)
            addon.SlashCommands.tour("off"); harness.equal(addon.db.ui.tour.step, "done"); harness.truthy(not Tour.HasTips(addon.db.ui))
            -- who already played is left alone
            addon.db.ui.tour = nil
            addon.AzeCaught.State().roster = { ["1"] = { uid = "1", npc = 100 } }
            harness.truthy(TourArrow.HasPlayed()); TourArrow.Look()
            harness.equal(addon.db.ui.tour.step, "done"); harness.truthy(not Tour.HasTips(addon.db.ui))
        end)
    end,

    -- the dev self tests (UI/SelfTest.lua): one word each, an invented player invites over the real receiving path
    ["load: /ggd testinvite, testall and testclean run with an invented player, nothing is sent to it"] = function(harness)
        separateRegions = true
        local names, savedNames = LibStub("LibGuildSync-1.0").Utility, {}
        for _, key in ipairs({ "MyRealm", "RealmFree", "IsMyRealm" }) do savedNames[key] = names[key] end
        local ok, problem = pcall(withStubs, function()
            local addon, sent, timers, now = {}, {}, {}, 1700000000
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames-Dev", addon) end
            end
            -- names as on a client without realms: a first name and a surname, any "-Realm" is cut off
            names.MyRealm, names.RealmFree, names.IsMyRealm = function() return "" end, function() return true end, function() return true end
            addon.Store.Init({}); addon.Store.BindCharacter("Bob Builder")
            local lines = {}
            addon.Print = function(text) lines[#lines + 1] = tostring(text) end
            C_ChatInfo.SendAddonMessage = function(prefix, _, chatType, target) sent[#sent + 1] = tostring(prefix) .. " " .. tostring(chatType) .. " " .. tostring(target) return 0 end
            C_Timer.After = function(_, callback) timers[#timers + 1] = callback end
            addon.Duels.outsideEndpoint.environment.now = function() return now end
            addon.Utility.Now = function() return now end
            addon.Utility.Me = function() return "Bob Builder" end
            addon.Api.InCombat = function() return false end
            addon.Api.InInstance = function() return "none" end
            local commands, SelfTest, OutsideDuels, Duels, DuelPrompt = addon.SlashCommands, addon.SelfTest, addon.OutsideDuels, addon.Duels, addon.DuelPrompt
            Duels.Occupied = function() return Duels.Busy() end
            Duels.MyFighters = function()
                return { { npc = 101, n = "Wolf", cls = "normal", disp = 1, ty = 0, al = 1, ab = "strike", atk = 100, def = 100, spd = 101, vit = 100 } }
            end
            local function all() return table.concat(lines, "\n") end
            commands.testinvite("")
            harness.truthy(all():find("SKIP", 1, true) and not Duels.Busy(), "off: no invite. " .. all())
            OutsideDuels.SetOn(true)
            commands.testinvite("")
            harness.equal(Duels.OutsideOpponent(), SelfTest.RIVAL, all())
            harness.truthy(DuelPrompt.widgets.frame:IsShown())
            Duels.chatPick = true   -- this test's player has no party
            DuelPrompt.Answer(true)
            for _ = 1, 5 do now = now + 1; SelfTest.Flush() end
            harness.equal(Duels.session.phase, "picking", "accepted on both sides")
            harness.equal(SelfTest.rival.session.phase, "picking")
            commands.testclean(""); harness.truthy(not Duels.Busy() and not SelfTest.rival)
            -- everything at once: the timers run by hand
            lines = {}
            commands.testall("")
            for _ = 1, 300 do
                local callback = table.remove(timers, 1)
                if not callback then break end
                now = now + 2
                callback()
                SelfTest.Flush()
            end
            harness.truthy(SelfTest.last, "testall ended: " .. all())
            for _, text in ipairs({ "invite: the window of the invented player opened", "invite: it shows the guild", "decline: the window closed",
                "decline: the next invite is not shown for a while", "block: the player is on the block list",
                "block: a blocked player's invite is not shown" }) do
                harness.truthy(all():find("PASS|r " .. text, 1, true), text .. " is missing in " .. all())
            end
            harness.truthy(all():find("tour: step " .. #addon.Tour.STEPS, 1, true), "every tour step is looked at: " .. all())
            harness.truthy(not OutsideDuels.IsBlocked(SelfTest.RIVAL), "the invented player does not stay blocked")
            for _, entry in ipairs(sent) do harness.truthy(not entry:find("Testrival", 1, true), "sent to the invented player: " .. entry) end
        end)
        separateRegions = false
        for key, value in pairs(savedNames) do names[key] = value end
        if not ok then error(problem, 0) end
    end,

    ["load: a player of another guild: the button asks, invites and pays; the prompt shows the guild and blocks; the question answers once"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            addon.Store.Init({}); addon.Store.BindCharacter("Bob-R")
            addon.AzeCaught.State().roster = { ["1"] = { uid = "1", npc = 100 } }
            local Duels, OutsideDuels, DuelInvite, DuelPrompt, Question =
                addon.Duels, addon.OutsideDuels, addon.DuelInvite, addon.DuelPrompt, addon.OutsideDuelsPrompt
            -- the layouts: nothing touches, everything inside
            for _, layout in ipairs({ DuelPrompt.Layout(true), Question.Layout(10), Question.Layout(140) }) do
                for index, rect in ipairs(layout.rects) do
                    harness.truthy(rect.left >= 4 and rect.top >= 4 and rect.right <= layout.width - 4 and rect.bottom <= layout.height - 4, rect.name .. " inside")
                    for other = index + 1, #layout.rects do
                        local second = layout.rects[other]
                        harness.truthy(rect.right + 2 <= second.left or second.right + 2 <= rect.left or rect.bottom + 2 <= second.top
                            or second.bottom + 2 <= rect.top, rect.name .. " touches " .. second.name)
                    end
                end
            end
            -- the question: shown once in a quiet moment, hiding the interface is no answer, closing is No
            local switched = {}
            local setOn = addon.OutsideChannel.SetOn
            addon.OutsideChannel.SetOn = function(isOn) switched[#switched + 1] = isOn; OutsideDuels.SetOn(isOn) end
            local isQuiet = Question.IsQuiet
            Question.IsQuiet = function() return false end
            Question.Look(); harness.equal(Question.widgets.frame, nil, "not while busy")
            Question.IsQuiet = function() return true end
            Question.Look(); harness.truthy(Question.widgets.frame:IsShown())
            Question.Answer(true); Question.Answer(false)
            harness.equal(#switched, 1, "one answer"); harness.equal(switched[1], true)
            harness.truthy(not Question.widgets.frame:IsShown()); harness.truthy(not OutsideDuels.IsUnasked())
            Question.Look(); harness.truthy(not Question.widgets.frame:IsShown(), "never asked again")
            Question.IsQuiet, addon.OutsideChannel.SetOn = isQuiet, setOn
            -- who is an outsider
            local savedGuild = addon.Api.GuildName
            addon.Api.GuildName = function() return "Mine" end
            harness.truthy(DuelInvite.IsOutsider({ exactName = "Cid-S", name = "Cid-S", guild = "Theirs" }))
            harness.truthy(DuelInvite.IsOutsider({ exactName = "Cid-S", name = "Cid-S", guild = "", inMyGuild = false }), "no guild")
            harness.truthy(not DuelInvite.IsOutsider({ exactName = "Cid-S", name = "Cid-S", guild = "" }), "not known yet")
            harness.truthy(not DuelInvite.IsOutsider({ exactName = "Cid-S", name = "Cid-S", guild = "Mine" }))
            harness.truthy(not DuelInvite.IsOutsider({ exactName = "Cid-S", name = "Cid-S", guild = "Theirs", inMyGuild = true }))
            -- the button: unknown = hidden and asked once, known = ready, blocked = hidden
            local asked, invited = {}, nil
            local Api = addon.Api
            local savedApi = { PlayerFacts = Api.PlayerFacts, InCombat = Api.InCombat, InInstance = Api.InInstance, NamePlateFor = Api.NamePlateFor,
                IsIgnored = Api.IsIgnored }
            local savedAsk, savedInvite, savedNpc = addon.OutsideChannel.Ask, Duels.InviteOutside, addon.NpcDuelButton.Facts
            Api.PlayerFacts = function() return { isPlayer = true, name = "Cid-S", exactName = "Cid-S", guild = "Theirs", friendly = true, inCombat = false,
                connected = true, inRange = true, isMe = false } end
            Api.InCombat = function() return false end
            Api.InInstance = function() return "none" end
            Api.IsIgnored = function() return false end
            Api.NamePlateFor = function() return CreateFrame("Frame") end
            addon.OutsideChannel.Ask = function(name) asked[#asked + 1] = name end
            addon.NpcDuelButton.Facts = function() return {} end
            Duels.InviteOutside = function(name, guild) invited = name .. "/" .. guild return { id = "Bob-R#9", phase = "invite" } end
            DuelInvite.Refresh()
            harness.truthy(not DuelInvite.widgets.button:IsShown()); harness.equal(asked[1], "Cid-S")
            OutsideDuels.NoteSeen("Cid-S", addon.VERSION, 1, addon.Utility.Now())
            DuelInvite.Refresh()
            harness.truthy(DuelInvite.widgets.button:IsShown()); harness.equal(DuelInvite.widgets.button.state, "ready")
            DuelInvite.widgets.button.npc = false   -- a stub frame answers every unset field with a function
            DuelInvite.Click(DuelInvite.widgets.button)
            harness.equal(invited, "Cid-S/Theirs")
            DuelInvite.pending = nil
            OutsideDuels.NoteSeen("Cid-S", "0.0.1", 1, addon.Utility.Now())
            DuelInvite.Refresh(); harness.equal(DuelInvite.widgets.button.reason, "version")
            OutsideDuels.Block("Cid-S", addon.Utility.Now())
            DuelInvite.Refresh(); harness.truthy(not DuelInvite.widgets.button:IsShown(), "blocked: no button")
            OutsideDuels.Unblock("Cid-S")
            for key, value in pairs(savedApi) do Api[key] = value end
            addon.OutsideChannel.Ask, Duels.InviteOutside, addon.NpcDuelButton.Facts = savedAsk, savedInvite, savedNpc
            Api.GuildName = savedGuild
            -- the prompt: guild line and Block; blocking declines and is listed in the options
            local remote = { kind = "remote", remote = true, opponent = "Dan-S", side = "a", endpoint = { SendState = function() end } }
            local session = Duels.Start({ id = "Dan-S#1", outside = { name = "Dan-S", guild = "Theirs" },
                seats = { a = remote, b = Duels.localSeatFor("b", "Dan-S") }, mySides = { b = true } })
            harness.truthy(DuelPrompt.widgets.frame:IsShown()); harness.truthy(DuelPrompt.widgets.block:IsShown())
            DuelPrompt.Block()
            harness.equal(session.phase, "ended"); harness.truthy(OutsideDuels.IsBlocked("Dan-S"))
            harness.truthy(not DuelPrompt.widgets.frame:IsShown())
            harness.equal(OutsideDuels.Blocks()[1], "Dan-S")
            -- the duel list shows the player
            OutsideDuels.NoteDuel("Dan-S", "Theirs", true, { mine = { { npc = 100, n = "Wolf" } }, theirs = { { npc = 100, n = "Wolf", nk = "Rex" } } }, {}, addon.Utility.Now())
            local found
            for _, row in ipairs(addon.AzeCaughtPanel.DuelRows()) do if row.player and row.npc == "player:Dan-S" then found = row end end
            harness.truthy(found, "the opponent is in the duel list")
            local last = addon.AzeCaughtPanel.LastTeamsOf(found)
            harness.truthy(last and last.a[1] and last.b[1], "both teams of the last duel")
        end)
    end,

    ["load: the duel prompt accepts, Escape declines, it closes when the invite ends; a refusal leaves a badge and a line"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            addon.Store.Init({}); addon.Store.db.me = "Bob-R"
            local lines = {}
            addon.Print = function(text) lines[#lines + 1] = tostring(text) end
            local Duels, DuelSession, DuelPrompt = addon.Duels, addon.DuelSession, addon.DuelPrompt
            local function invited()
                local remote = { kind = "remote", remote = true, opponent = "Ann|cff-R", side = "a" }
                local session = Duels.Start({ id = "Ann-R#1", seats = { a = remote, b = Duels.localSeatFor("b", "Ann-R") }, mySides = { b = true } })
                return session
            end
            harness.truthy(Duels.Settings().allow, "invites are on by default")
            local session = invited()
            harness.truthy(DuelPrompt.widgets.frame:IsShown(), "the prompt shows")
            harness.equal(DuelPrompt.current.name, "Ann||cff-R", "the inviter's name is escaped")
            DuelPrompt.Answer(true)
            harness.equal(session.why, "abort", "accepted; without a party my side cannot field a team")
            harness.equal(lines[#lines], addon.Text["Your party is empty: take companions out of the box at an innkeeper."])
            harness.truthy(not DuelPrompt.widgets.frame:IsShown())
            Duels.End("abort")
            -- Escape: the frame hides without an answer -> declined
            session = invited()
            DuelPrompt.widgets.frame:Hide(); DuelPrompt.Answer(false)
            harness.equal(session.why, "declined")
            -- the invite ends another way: the prompt closes, nothing is answered
            session = invited()
            session:Submit("a", { k = "end", why = "left" })
            harness.truthy(DuelPrompt.current.answered and not DuelPrompt.widgets.frame:IsShown())
            harness.equal(session.why, "left")
            -- invites off: no seat, the endpoint declines
            Duels.Settings().allow = false
            harness.equal(Duels.localSeatFor("b", "Ann-R"), nil)
            Duels.Settings().allow = true
            -- my own invite refused: one chat line and a badge
            local DuelInvite = addon.DuelInvite
            local mine = DuelSession.New({ id = "Bob-R#2", seats = { a = Duels.LocalSeat(), b = { kind = "remote", remote = true } },
                environment = { now = function() return 1 end } })
            DuelInvite.pending = { id = mine.id, name = "Cid-R" }
            mine:Submit("b", { k = "decline", why = "busy" })
            DuelInvite.OnDuelChanged(mine)
            harness.equal(lines[#lines], "Cid-R is busy.")
            harness.equal(DuelInvite.result.reason, "busy"); harness.equal(DuelInvite.pending, nil)
        end)
    end,

    ["load: the duel button shows ready, greys with a badge, hides for strangers, reads no range in combat"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            addon.Store.Init({}); addon.Store.BindCharacter("Bob-R")
            addon.AzeCaught.State().roster = { ["1"] = { uid = "1", npc = 100 } }
            addon.Communication.roster = { ["Ann-R"] = true, ["Bob-R"] = true }
            addon.Games.simulated["Ann-R"] = { name = "Ann-R", arena = { ver = addon.VERSION }, caught = { rc = 2 } }
            local unit = { player = true, name = "Ann", inCombat = false, inRange = true, meInCombat = false, instance = "none" }
            local rangeReads = 0
            local globals = {
                UnitIsPlayer = function() return unit.player end, UnitName = function() return unit.name, "R" end,
                UnitIsUnit = function(first, second) return first == second end,
                UnitIsFriend = function() return true end, UnitAffectingCombat = function() return unit.inCombat end,
                UnitIsConnected = function() return true end,
                CheckInteractDistance = function() rangeReads = rangeReads + 1 return unit.inRange end,
                InCombatLockdown = function() return unit.meInCombat end,
                IsInInstance = function() return unit.instance ~= "none", unit.instance end,
                GetNumGroupMembers = function() return 2 end, IsInRaid = function() return false end,
                C_NamePlate = { GetNamePlateForUnit = function() return CreateFrame("Frame") end },
            }
            local saved = {}
            for key, value in pairs(globals) do saved[key] = rawget(_G, key); rawset(_G, key, value) end
            local ok, problem = pcall(function()
                local DuelInvite = addon.DuelInvite
                local function state()
                    DuelInvite.Refresh()
                    local button = DuelInvite.widgets.button
                    if not button:IsShown() then return "hidden" end
                    return button.state, button.reason, DuelInvite.widgets.badge:IsShown()
                end
                harness.equal(state(), "ready")
                harness.equal(DuelInvite.widgets.button.targetName, "Ann-R")
                unit.inRange = false
                local current, reason, badge = state()
                harness.equal(current, "grey"); harness.equal(reason, "range"); harness.truthy(badge, "a greyed button has a badge")
                unit.inRange = true
                unit.meInCombat = true
                local before = rangeReads
                current, reason = state()
                harness.equal(reason, "combat"); harness.equal(rangeReads, before, "no range read in combat")
                unit.meInCombat = false
                addon.Games.simulated["Ann-R"].arena.ver = "0.0.1"
                harness.equal(select(2, state()), "version")
                addon.Games.simulated["Ann-R"].arena.ver = addon.VERSION
                unit.name = "Stranger"
                harness.equal(state(), "hidden", "not a guild member: no button")
                unit.name, unit.player = "Ann", false
                harness.equal(state(), "hidden", "not a player: no button")
                unit.player = true
                -- a 5-player dungeon: no range rule; every other instance hides the button
                unit.instance, unit.inRange = "party", false
                harness.equal(state(), "ready", "in a dungeon at any distance")
                unit.instance = "raid"
                harness.equal(state(), "hidden", "a raid hides the button")
                unit.instance = "none"
                harness.equal(select(2, state()), "range", "the open world keeps the range")
                unit.inRange = true
                -- the opponent's combat read from the group, and duel messages held through a lockdown
                harness.equal(addon.Api.GroupMemberInCombat("Ann-R"), false)
                unit.inCombat = true
                harness.equal(addon.Api.GroupMemberInCombat("Ann-R"), true)
                harness.equal(addon.Api.GroupMemberInCombat("Cid-R"), nil, "not in my group")
                unit.inCombat = false
                harness.equal(addon.Communication.options.maximumWaitSeconds.DUEL, 300)
            end)
            for key in pairs(globals) do rawset(_G, key, saved[key]) end
            harness.truthy(ok, tostring(problem))
        end)
    end,
    -- docs/ui-rules.md: the Companion view's rows (model, hearts, four need bars and the health bar, stats, status, moves) stack without overlap
    ["load: companion view rows do not overlap with the health bar"] = function(harness)
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames", addon) end
            end
            local rows = addon.AzeCaughtPanel.CompanionRows()
            harness.equal(#rows, 10, "model, hearts, 5 bars, stats, status, moves")
            for index = 2, #rows do
                harness.truthy(rows[index - 1].bottom + 2 <= rows[index].top,
                    ("%s (to %d) touches %s (from %d)"):format(rows[index - 1].name, rows[index - 1].bottom, rows[index].name, rows[index].top))
            end
        end)
    end,

    ["load: wounds show in every view; fainted greys the NPC duel icon and the pick; /ggd wounds"] = function(harness)
        withStubs(function()
            local plainFrame = _G.CreateFrame
            _G.CreateFrame = function()
                local frame = plainFrame()
                rawset(frame, "scripts", {})
                rawset(frame, "SetScript", function(self, name, handler) self.scripts[name] = handler end)
                rawset(frame, "GetScript", function(self, name) return self.scripts[name] end)
                return frame
            end
            local tip = { lines = {} }
            function tip.SetOwner(_, owner) tip.owner, tip.lines = owner, {} end
            function tip.SetText(_, text) tip.lines = { tostring(text) } end
            function tip.AddLine(_, text) tip.lines[#tip.lines + 1] = tostring(text) end
            function tip.AddDoubleLine(_, left, right) tip.lines[#tip.lines + 1] = tostring(left) .. " | " .. tostring(right) end
            function tip.Show() end
            function tip.Hide() end
            function tip.GetOwner() return tip.owner end
            local savedTip, savedDate = _G.GameTooltip, _G.date
            _G.GameTooltip, _G.date = tip, os.date
            local ok, failure = pcall(function()
                local addon = {}
                for _, file in ipairs(tocFiles("GuildGames.toc")) do
                    if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames-Dev", addon) end
                end
                addon.Store.Init({})
                addon.Store.db.me = "A-R"
                local printed = {}
                addon.Print = function(text) printed[#printed + 1] = tostring(text) end
                harness.truthy(pcall(addon.UI.SetMode, "full"))
                local Text, Panel, Wounds = addon.Text, addon.AzeCaughtPanel, addon.Wounds
                local joined = function(lines) return table.concat(lines, "\n") end
                local entry = addon.AzeCaught.NoteFound({ npc = 5300, name = "Hippogryph", level = 60, classification = "normal",
                    display = 3210, stats = { type = 1 } }, 1794873600)
                entry.caught = 2
                assert(addon.AzeCaught.Select(5300, 1794873600))
                local roster = addon.AzeCaught.Roster()
                local active = roster[1]
                -- full health: no bar anywhere
                Panel.SelectView("companion"); Panel.Refresh()
                harness.truthy(not Panel.widgets.healthBar:IsShown(), "no health bar at full health")
                -- the dev command wounds the first one
                addon.SlashCommands.wounds("set 1 64")
                harness.truthy(joined(printed):find("Health 64%", 1, true), joined(printed))
                Panel.Refresh()
                harness.truthy(Panel.widgets.healthBar:IsShown(), "the Companion view's Health bar")
                harness.equal(Panel.widgets.healthBar.value:GetText(), "64%")
                harness.equal(Panel.widgets.healthBar.tooltipText, "+25%/h")
                Panel.ShowCompanionTooltip(tip, active)
                harness.truthy(joined(tip.lines):find("Health 64% · +25%/h", 1, true), "the shared tooltip: " .. joined(tip.lines))
                -- every companion hover is the full info: DLvl, TLevel, arena level under each other, the abilities, the
                -- needs in one row of icons with their minutes, no history and no DLvl explanation
                do
                    local Format = addon.Locale.Format
                    local function index(text)
                        for position, line in ipairs(tip.lines) do if line:find(text, 1, true) then return position end end
                    end
                    local fighter = addon.Arena.Fighter(active)
                    local dl = index(Format(Text["DLvl {n}"], { n = addon.Arena.DuelLevel(fighter) }))
                    local tl = index(Format(Text["TLevel {level}"], { level = fighter.tl }))
                    local al = index(Format(Text["Arena level {level}"], { level = fighter.al or 1 }))
                    harness.truthy(dl and tl == dl + 1 and al == tl + 1, joined(tip.lines))
                    harness.truthy(not index(Text["DLvl (duel level): strength in a fight, from attack and defense."]), "no DLvl explanation")
                    harness.truthy(not index(Text["History"]), "no history")
                    local abilities = index(Text["Abilities"])
                    local first = addon.DuelMoves.MOVES[addon.DuelAbilities.MovesOf(active)[1]].name
                    harness.truthy(abilities and tip.lines[abilities + 1]:find(first, 1, true), joined(tip.lines))
                    local needs = index(Text["Needs"])
                    local _, icons = tip.lines[needs + 1]:gsub("|T", "")
                    harness.equal(icons, 4, "the four needs in one row: " .. tip.lines[needs + 1])
                    Panel.ShowCompanionTooltip(tip, active, "hint")
                    harness.equal(tip.lines[#tip.lines], "hint", "the hint closes it")
                    Panel.ShowCompanionTooltip(tip, active)
                end
                -- the round pet view's ring
                addon.PetView.Show(); addon.PetView.Refresh()
                harness.truthy(addon.PetView.widgets.healthRing:IsShown(), "the pet view's health ring")
                -- the Abilities view's bar under the type row, its portrait tooltip
                Panel.SelectView("abilities"); addon.AbilitiesView.Refresh()
                harness.truthy(addon.AbilitiesView.widgets.health:IsShown(), "the Abilities view's health bar")
                -- every companion fainted: the NPC duel icon greys, the start refuses, the pick leaves them out
                addon.SlashCommands.wounds("set 2 0"); addon.SlashCommands.wounds("set 1 0")
                Panel.ShowCompanionTooltip(tip, active)
                harness.truthy(joined(tip.lines):find(Text["Fainted: heal it at an innkeeper"], 1, true), joined(tip.lines))
                local target = { npc = 6740, hostile = false, dead = false, inCombat = false, inRange = true }
                addon.Api.TargetNpcFacts = function() return target end
                addon.Api.NpcInfo = function() return { npc = 6740, name = "Innkeeper", level = 30, map = 1, classification = "normal" } end
                addon.Api.InCombat = function() return false end
                addon.Api.InInstance = function() return "none" end
                addon.Api.NamePlateFor = function() return plainFrame() end
                addon.DuelInvite.Refresh()
                local button = addon.DuelInvite.widgets.button
                harness.truthy(button.state == "grey" and button.reason == "fainted", "greyed: " .. tostring(button.state) .. " " .. tostring(button.reason))
                local session, reason = addon.Duels.StartNpc({ npc = 6740, name = "Innkeeper", level = 30, map = 1 })
                harness.equal(session, nil); harness.equal(reason, "fainted")
                harness.equal(addon.NpcDuelButton.RefusalText("fainted"), Text["Your companions need rest at an innkeeper."])
                harness.equal(#addon.TeamDialog.DefaultPicks(6, true), 0, "no fainted companion in the start pick")
                harness.equal(#addon.TeamDialog.DefaultPicks(6), 2, "other fights pick as before")
                -- healed: an NPC duel starts again; its pick shows the bars, the start health goes in
                addon.SlashCommands.wounds("set 1 50")
                for _, companion in ipairs(addon.AzeCaught.Boxed()) do assert(addon.AzeCaught.MoveToParty(companion.uid, 6, addon.Utility.Now())) end
                addon.SlashCommands.wounds("set 2 0")
                session = assert(addon.Duels.StartNpc({ npc = 6740, name = "Innkeeper", level = 30, map = 1 }))
                harness.truthy(not addon.TeamDialog.IsOpen(), "no pick window: the party fights")
                harness.equal(#session.myUids.a, 1, "the fainted party member sits out")
                harness.equal(session.startHealth.a[1], 50, "the wounded fighter's start share")
                -- its end without a winner keeps nothing; with a winner the remaining health is kept
                session.phase, session.winner = "ended", nil
                addon.Events.Fire("DUEL_CHANGED", session)
                harness.equal(Wounds.Pct(active), 50, "no winner: unchanged")
                addon.Duels.session = nil
                addon.SlashCommands.wounds("heal")
                harness.equal(Wounds.Summary(addon.AzeCaught.Roster()).wounded, 0)
                Panel.SelectView("companion"); Panel.Refresh()
                harness.truthy(not Panel.widgets.healthBar:IsShown(), "healed: the bar goes away")
            end)
            _G.CreateFrame, _G.GameTooltip, _G.date = plainFrame, savedTip, savedDate
            if not ok then error(failure, 0) end
        end)
    end,

    -- the innkeeper's rest tab: shown at an innkeeper's dialog only, its conversation, healing and the parade
    ["load: innkeeper tab at the dialog, its conversation, healing, the parade and its skip; /ggd innheal"] = function(harness)
        -- the tab sits outside the dialog's right edge, touching it, clear of the close button, inside its height
        local Layout = nil
        withStubs(function()
            local plainFrame = _G.CreateFrame
            _G.CreateFrame = function()
                local frame = plainFrame()
                rawset(frame, "scripts", {})
                rawset(frame, "SetScript", function(self, name, handler) self.scripts[name] = handler end)
                rawset(frame, "GetScript", function(self, name) return self.scripts[name] end)
                return frame
            end
            local timers = {}
            _G.C_Timer.After = function(seconds, callback) timers[#timers + 1] = { seconds = seconds, callback = callback } end
            local dialog = plainFrame()
            rawset(dialog, "GetWidth", function() return 338 end)
            rawset(dialog, "GetHeight", function() return 495 end)
            local options = { { icon = 132053, gossipOptionID = 96511 }, { icon = 132052, gossipOptionID = 96513 } }
            local savedGossip, savedInfo, savedFrame = _G.C_GossipInfo, _G.GossipFrame, rawget(_G, "GossipFrame")
            _G.GossipFrame = dialog
            _G.C_GossipInfo = { GetOptions = function() return options end }
            local ok, failure = pcall(function()
                local addon = {}
                for _, file in ipairs(tocFiles("GuildGames.toc")) do
                    if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames-Dev", addon) end
                end
                addon.Store.Init({})
                addon.Store.db.me = "A-R"
                local printed = {}
                addon.Print = function(text) printed[#printed + 1] = tostring(text) end
                local Text, Wounds, Tab, View = addon.Text, addon.Wounds, addon.InnkeeperTab, addon.NpcDialogueView
                Layout = Tab.Layout
                addon.Api.NpcInfo = function(unit)
                    if unit == "npc" then return { npc = 6741, name = "Innkeeper Norman", level = 30, map = 1 } end
                    return nil
                end
                -- no companions: no tab
                harness.equal(Tab.Update("GOSSIP_SHOW"), false, "no tab without companions")
                local entry = addon.AzeCaught.NoteFound({ npc = 5300, name = "Hippogryph", level = 60, classification = "normal",
                    display = 3210, stats = { type = 1 } }, 1794873600)
                entry.caught = 3
                assert(addon.AzeCaught.Select(5300, 1794873600))
                assert(addon.AzeCaught.MoveToParty(addon.AzeCaught.Boxed()[1].uid, 2, 1794873600))
                local boxed = addon.AzeCaught.Boxed()[1]
                boxed.hunger = 20
                -- an innkeeper's dialog: the tab; a vendor's: none; closing hides it
                harness.equal(Tab.events.scripts.OnEvent(Tab.events, "GOSSIP_SHOW"), nil)
                harness.truthy(Tab.widgets.tab and Tab.widgets.tab:IsShown(), "the tab at the innkeeper's dialog")
                harness.truthy(Tab.widgets.box and Tab.widgets.box:IsShown(), "the box tab under it")
                harness.truthy(Tab.widgets.shop and Tab.widgets.shop:IsShown(), "the shop tab under that")
                harness.equal(Tab.npc.npc, 6741)
                Tab.Update("GOSSIP_CLOSED")
                harness.truthy(not Tab.widgets.tab:IsShown() and not Tab.widgets.box:IsShown() and not Tab.widgets.shop:IsShown() and Tab.npc == nil,
                    "closing the dialog hides all three")
                options = { { icon = 132060, gossipOptionID = 142300 } }
                harness.equal(Tab.Update("GOSSIP_SHOW"), false, "a vendor's dialog: no tab")
                _G.C_GossipInfo = { GetOptions = function() error("secret") end }
                harness.equal(Tab.Update("GOSSIP_SHOW"), false, "an API error: no tab, no error")
                options = { { icon = 132052, gossipOptionID = 96314 } }
                _G.C_GossipInfo = { GetOptions = function() return options end }
                harness.equal(Tab.Update("GOSSIP_SHOW"), true)
                -- the tooltip counts the hurt ones
                harness.equal(Tab.TooltipText(Wounds.Summary(addon.AzeCaught.Party())), Text["Rest your companions"] .. "\n" .. Text["All companions are well."])
                addon.SlashCommands.wounds("set 1 40"); addon.SlashCommands.wounds("set 2 0")
                Tab.widgets.tab.scripts.OnEnter(Tab.widgets.tab)
                harness.truthy(Tab.widgets.tab.tooltip:find("2", 1, true) and Tab.widgets.tab.tooltip:find("1", 1, true), Tab.widgets.tab.tooltip)
                -- a click: the innkeeper talks about the fainted one; the pages, then heal or leave
                Tab.widgets.tab.scripts.OnClick(Tab.widgets.tab)
                local current = View.current
                harness.truthy(View.widgets.frame:IsShown() and current and current.npc.npc == 6741, "the click opens the dialogue")
                for _ = 1, #current.conversation.pages do View.Next() end
                harness.truthy(View.widgets.fight:IsShown() and View.widgets.leave:IsShown(), "two replies on the last page")
                harness.equal(View.widgets.fight.label:GetText(), "> " .. addon.NpcDialogueData.INNKEEPER.REPLIES.heal)
                harness.equal(View.widgets.fight.reply, "heal")
                -- leave: nothing healed
                View.widgets.leave.scripts.OnClick(View.widgets.leave)
                harness.truthy(not View.widgets.frame:IsShown() and View.current == nil)
                harness.equal(Wounds.Summary(addon.AzeCaught.Party()).wounded, 2, "leave heals nothing")
                -- refused during a duel
                addon.Duels.session = { phase = "pick" }
                harness.equal(Tab.Heal(Tab.npc), false)
                harness.equal(printed[#printed], Text["Finish the duel first."])
                addon.Duels.session = nil
                -- heal: everyone whole, the chat line, the parade in the window
                Tab.widgets.tab.scripts.OnClick(Tab.widgets.tab)
                timers = {}
                harness.equal(View.Reply("heal"), true, "heal heals")
                harness.equal(Wounds.Summary(addon.AzeCaught.Party()).wounded, 0, "every party companion at full health")
                for _, companion in ipairs(addon.AzeCaught.Party()) do
                    harness.truthy(companion.hunger == 100 and companion.thirst == 100 and companion.affection == 100 and companion.energy == 100,
                        "the rest fills every need of the party")
                end
                harness.equal(boxed.hunger, 20, "the box is not touched")
                harness.truthy(printed[#printed]:find("Innkeeper Norman", 1, true) and printed[#printed]:find("(2)", 1, true), printed[#printed])
                current = View.current
                harness.truthy(View.widgets.frame:IsShown() and current and current.parade, "the parade plays in the window")
                harness.equal(#current.parade.steps, 2); harness.equal(current.step, 1)
                harness.truthy(not View.widgets.fight:IsShown() and not View.widgets.next:IsShown(), "no replies during the parade")
                -- the timers: get up after RISE_SECONDS, the next step after PARADE_SECONDS, then the window closes
                harness.equal(#timers, 2)
                harness.equal(timers[1].seconds, addon.Innkeeper.RISE_SECONDS)
                harness.equal(timers[2].seconds, addon.Innkeeper.PARADE_SECONDS)
                local bursts = 0
                addon.Animate.Burst = function() bursts = bursts + 1 end   -- stub textures are the frame itself
                timers[1].callback()
                harness.equal(bursts, 1, "sparkles when it gets up")
                local step = timers[2].callback; timers = {}
                step()
                harness.equal(View.current.step, 2, "the second companion")
                local last = timers[2].callback; timers = {}
                last()
                harness.truthy(not View.widgets.frame:IsShown() and View.current == nil, "after the last one the window closes")
                -- a skipped parade: a click on the window closes it; its old timers do nothing
                addon.SlashCommands.innheal("wound")
                harness.truthy(View.current and View.current.npc.npc == 6741, "/ggd innheal opens the conversation")
                timers = {}
                View.Reply("heal")
                harness.truthy(View.current and View.current.parade)
                View.widgets.frame.scripts.OnMouseDown(View.widgets.frame)
                harness.truthy(not View.widgets.frame:IsShown() and View.current == nil, "a click skips the parade")
                for _, timer in ipairs(timers) do timer.callback() end
                harness.equal(View.current, nil, "old timers touch nothing")
                -- nobody hurt: the "well" conversation with one leave reply
                addon.SlashCommands.innheal("")
                for _ = 1, #View.current.conversation.pages do View.Next() end
                harness.truthy(View.widgets.fight:IsShown() and not View.widgets.leave:IsShown(), "one reply")
                harness.equal(View.widgets.fight.reply, "leave")
                harness.equal(View.Reply("leave"), false)
                -- the Shop: one of the talk, the box and the Shop is open at a time
                local Shop, Box, Api, Duels = addon.ShopWindow, addon.CompanionBox, addon.Api, addon.Duels
                local click = function(flap) Tab.widgets[flap].scripts.OnClick(Tab.widgets[flap]) end
                local function isOnly(name)
                    harness.equal(Shop.IsOpen(), name == "shop", "shop, expected " .. name)
                    harness.equal(Box.IsOpen(), name == "box", "box, expected " .. name)
                    harness.equal(View.current ~= nil, name == "talk", "talk, expected " .. name)
                end
                separateRegions = true   -- the windows hide single texts, which must not hide the whole window
                Tab.Update("GOSSIP_SHOW")
                for _, name in ipairs({ "shop", "box", "talk", "shop", "talk", "box", "shop" }) do
                    click(name == "talk" and "tab" or name); isOnly(name)
                end
                Tab.widgets.shop.scripts.OnEnter(Tab.widgets.shop)
                harness.truthy(Tab.widgets.shop.tooltip:find(Text["Shop"], 1, true))
                -- the dialog closes (or another NPC's opens): the Shop closes too
                Tab.Update("GOSSIP_CLOSED"); isOnly("none")
                harness.equal(Shop.Open(), true)
                options = { { icon = 132060, gossipOptionID = 142300 } }
                Tab.Update("GOSSIP_SHOW"); isOnly("none")
                options = { { icon = 132052, gossipOptionID = 96314 } }
                -- combat and a duel refuse and close it; a stranger's invite alone does not close it
                local inCombat, busy = Api.InCombat, Duels.Busy
                harness.equal(Shop.Open(), true)
                Shop.events.scripts.OnEvent(Shop.events, "PLAYER_REGEN_DISABLED"); isOnly("none")
                Api.InCombat = function() return true end
                harness.equal(Shop.Open(), false); harness.equal(printed[#printed], Text["Not in combat."])
                Api.InCombat = inCombat
                harness.equal(Shop.Open(), true)
                Duels.Busy = function() return true end
                local mySides = Duels.mySides
                Duels.mySides = { b = true }
                addon.Events.Fire("DUEL_CHANGED", { outside = true, phase = "invite" }); isOnly("shop")
                addon.Events.Fire("DUEL_CHANGED", { outside = true, phase = "pick" }); isOnly("none")
                harness.equal(Shop.Open(), false); harness.equal(printed[#printed], Text["Finish the duel first."])
                Duels.Busy, Duels.mySides = busy, mySides
                -- a legendary day: the star until the Shop was opened; a new day while it is open: new offers
                local BookShop, BookView = addon.BookShop, addon.BookShopView
                local today, savedOffset = math.floor(addon.Utility.Now() / 86400), BookShop.devOffset
                for offset = 1, 400 do if BookShop.IsLegendaryDay(today + offset) then BookShop.devOffset = offset break end end
                local star = {}
                Tab.widgets.star = { ClearAllPoints = function() end, SetPoint = function() end, SetSize = function() end,
                    SetShown = function(_, shown) star.shown = shown end }
                Tab.Update("GOSSIP_SHOW"); harness.equal(star.shown, true)
                addon.SlashCommands.shop("books"); harness.equal(star.shown, false, "seen")
                local shownDay = BookView.shownDay
                harness.equal(shownDay, BookShop.Today(addon.Utility.Now()))
                BookShop.devOffset = BookShop.devOffset + 1
                Shop.widgets.frame.scripts.OnUpdate(Shop.widgets.frame, 0.6)
                harness.equal(BookView.shownDay, shownDay + 1, "a new day redraws the offers")
                harness.equal(select(2, BookShop.Buy(shownDay, 1, addon.Utility.Me(), addon.Utility.Now())), "changed")
                BookShop.devOffset = savedOffset
                -- an empty party with companions in the box: the Shop opens, the books only warn
                Tab.Update("GOSSIP_CLOSED")
                local party = addon.AzeCaught.Party
                addon.AzeCaught.Party = function() return {} end
                harness.equal(Tab.Update("GOSSIP_SHOW"), true); click("shop"); isOnly("shop")
                addon.ShopView.SelectSection("books"); addon.ShopView.SelectSection("items")
                addon.AzeCaught.Party = party
                Shop.widgets.close.scripts.OnClick(Shop.widgets.close); isOnly("none")
                separateRegions = false
                -- the NPC duel dialogue still works through the conversation
                addon.SlashCommands.npcdialog("17968")
                harness.truthy(View.current.built.special and View.widgets.next:IsShown())
                harness.equal(View.current.conversation.replies[1].id, "fight")
                View.Reply("leave")
            end)
            separateRegions = false
            _G.C_GossipInfo, _G.GossipFrame = savedGossip, savedFrame
            _G.CreateFrame = plainFrame
            if not ok then error(failure, 0) end
        end)
        local layout = Layout(338, 495)
        local tab, close = layout.tab, layout.close
        harness.equal(tab.left, 338, "the tab touches the dialog's right edge")
        harness.truthy(tab.right > tab.left and tab.bottom > tab.top)
        harness.truthy(close.bottom + 2 <= tab.top, "below the close button with a gap")
        local previous = tab
        for _, name in ipairs({ "box", "shop" }) do
            local flap = layout[name]
            harness.equal(flap.left, tab.left); harness.equal(flap.right, tab.right)
            harness.truthy(flap.top >= previous.bottom + 2, name .. " below the one above, with a gap")
            previous = flap
        end
        harness.truthy(previous.bottom <= 420, "within the dialog's height, also of the shorter classic dialog")
        harness.truthy(layout.star.left >= previous.left and layout.star.right <= previous.right and layout.star.top >= previous.top
            and layout.star.bottom <= previous.bottom, "the star sits on the shop tab")
    end,

    -- the dev build's check commands (UI/TestList.lua, UI/TestChecks.lua)
    ["load: every open in-game check has a test command, and the list is up to date"] = function(harness)
        local addon = { IS_DEVELOPMENT_BUILD = true }
        assert(loadfile("UI/TestChecks.lua"))("GuildGames-Dev", addon)
        local blocks = {}
        for _, block in ipairs(addon.TestChecks) do
            harness.truthy(not blocks[block.feature], block.feature .. " is there twice")
            harness.truthy(#block.checks > 0, block.feature .. " has no check")
            blocks[block.feature] = {}
            for _, check in ipairs(block.checks) do
                harness.truthy(check.text ~= "", block.word .. " " .. check.id .. " says nothing")
                blocks[block.feature][check.id] = true
            end
        end
        local features = 0
        for line in slurp("features/INDEX.md"):gmatch("[^\r\n]+") do
            local id, status, folder = line:match("^| (%d%d%d) |[^|]*| *([%a%-]+)[^|]*|.-%]%(([^%)/]+)")
            if status == "verifying" or status == "in-progress" then
                features = features + 1
                harness.truthy(blocks[id], "feature " .. id .. " has no test commands")
                local number = 0
                for row in slurp("features/" .. folder .. "/verify.md"):gmatch("[^\r\n]+") do
                    local box = row:match("^%s*%- %[([ xX])%] ")
                    if box then
                        number = number + 1
                        if box == " " then harness.truthy(blocks[id][tostring(number)], ("feature %s: checkbox %d has no test command"):format(id, number)) end
                    end
                end
            end
        end
        harness.truthy(features > 50, "the index was not read: " .. features)
        local pipe = io.popen("python tools/test_commands.py --check 2>&1")
        local output = pipe and pipe:read("*a") or ""
        if pipe then pipe:close() end
        harness.truthy(output:find(" 0 problems", 1, true), output)
    end,

    ["load: every setup of every test command runs, and /ggd ok, fail, next and tests keep the results"] = function(harness)
        separateRegions = false
        local savedGetTime = GetTime
        GetTime = function() return 1000 end
        local ok, problem = pcall(withStubs, function()
            local wordsSeen, dump = {}, os.getenv("GG_DUMP") and io.open(os.getenv("GG_DUMP"), "w")
            local function fresh()
                local addon, lines, timers = {}, {}, { list = {} }
                for _, file in ipairs(tocFiles("GuildGames.toc")) do
                    if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames-Dev", addon) end
                end
                addon.Store.Init({}); addon.Store.BindCharacter("Bob Builder")
                addon.Print = function(text) lines[#lines + 1] = tostring(text) end
                print = function(text) lines[#lines + 1] = tostring(text) end
                C_Timer.After = function(_, callback) timers.list[#timers.list + 1] = callback end
                addon.Utility.Now = function() return 1700000000 end
                addon.Utility.Me = function() return "Bob Builder" end
                addon.Api.InCombat = function() return false end
                addon.Api.InInstance = function() return "none" end
                addon.Log.Exception = function(area, message, problem) error(area .. ": " .. message .. ": " .. tostring(problem), 0) end
                addon.Log.Protected = function(area, message, action, ...)
                    local ok, problem = pcall(action, ...)
                    if not ok then lines[#lines + 1] = ("BROKEN %s: %s: %s"):format(area, message, tostring(problem)) end
                    return ok
                end
                return addon, lines, timers
            end
            local count = #fresh().TestChecks
            for index = 1, count do
                local addon, lines, timers = fresh()
                local block = addon.TestChecks[index]
                harness.truthy(not wordsSeen[block.word], block.word); wordsSeen[block.word] = true
                for _, check in ipairs(block.checks) do
                    for variant = 1, math.max(1, #check.setup) do
                        for _, step in ipairs(check.setup[variant] or {}) do
                            local code = step:match("^locale (%S+)$")
                            if code then addon.Locale.code = code end
                        end
                        local from = #lines + 1
                        addon.SlashCommands[block.word](check.id)
                        for _ = 1, 3 do   -- the steps after a "wait"
                            local due = timers.list; timers.list = {}
                            for _, callback in ipairs(due) do callback() end
                        end
                        local text = table.concat(lines, "\n", from)
                        if dump then dump:write("## ", block.word, " ", check.id, " v", variant, "\n", text, "\n") end
                        for _, refusal in ipairs({ "BROKEN", "unknown step", "not started: busy", "pick the teams first", "select an open fight first",
                            "Finish the duel first", "no humanoid" }) do
                            harness.truthy(not text:find(refusal, 1, true), block.word .. " " .. check.id .. ": " .. text)
                        end
                    end
                end
                addon.SlashCommands[block.word]("")
                addon.SlashCommands.test(block.feature .. " " .. block.checks[1].id)
                harness.equal(addon.TestList.Saved().last, block.feature .. "." .. block.checks[1].id)
            end
            if dump then dump:close() end
            -- the results
            local addon, lines = fresh()
            local commands, saved = addon.SlashCommands, addon.TestList.Saved()
            commands.ok(""); harness.truthy(lines[#lines]:find("run a check first", 1, true))
            commands.next(""); local first = saved.last
            harness.equal(first, addon.TestChecks[1].feature .. "." .. addon.TestChecks[1].checks[1].id)
            commands.ok(""); harness.equal(saved.results[first].result, "ok")
            commands.next(""); harness.truthy(saved.last ~= first)
            commands.fail(""); harness.equal(saved.results[saved.last], nil)
            commands.fail(" the |cffff0000icon|r is cut off "); harness.equal(saved.results[saved.last].note, "the |cffff0000icon|r is cut off")
            commands.tests(""); harness.truthy(lines[#lines]:find("1 of %d+ ok, 1 failed"), lines[#lines])
            -- a German check waits for /reload before it prepares anything
            addon.Locale.code = "enUS"; addon.TestChecks[1].checks[1].setup = { { "locale deDE", "survivor bolt" } }
            commands[addon.TestChecks[1].word]("1")
            harness.equal(addon.db.ui.locale, "deDE"); harness.equal(addon.SurvivorArena.state.run, nil)
        end)
        GetTime = savedGetTime
        if not ok then error(problem, 0) end
    end,

    ["load: /ggd survivor prepares a free run with the wanted abilities, paths, elements and menu"] = function(harness)
        separateRegions = false
        withStubs(function()
            local addon = {}
            for _, file in ipairs(tocFiles("GuildGames.toc")) do
                if not file:match("^Libs/") or isMinimapLibrary(file) then assert(loadfile(file), file)("GuildGames-Dev", addon) end
            end
            addon.Store.Init({}); addon.Store.BindCharacter("Bob Builder")
            addon.Utility.Me = function() return "Bob Builder" end
            addon.Utility.Now = function() return 1700000000 end
            local function make(words)
                local run, problem = addon.TestList.SurvivorRun(words)
                return harness.truthy(run, words .. ": " .. tostring(problem)) or run
            end
            for _, block in ipairs(addon.TestChecks) do
                for _, check in ipairs(block.checks) do
                    for _, variant in ipairs(check.setup) do
                        for _, step in ipairs(variant) do
                            local words = step:match("^survivor (.+)$")
                            if words then
                                local run = make(words)
                                harness.equal(run.practice, true); harness.equal(run.stake, 0)
                                for word in words:gmatch("%S+") do
                                    local key, value, element = word:match("^(%a+)=?(%d*)%+?(%a*)$")
                                    local path = addon.Survivor.PATH_BY_KEY[key]
                                    local ability = path and path.of or key
                                    if addon.Survivor.ITEM_BY_KEY[ability] then
                                        harness.equal(run.items[ability], math.min(tonumber(value) or 1, addon.Survivor.ITEM_BY_KEY[ability].maximum), words .. ": " .. key)
                                        if path then harness.equal(run.paths[ability], key) end
                                        if element ~= "" then harness.equal(run.elements[ability], element) end
                                    end
                                end
                                local wantsMenu = words:find("menu") or words:find("levelup")
                                harness.equal(run.choices ~= nil, wantsMenu ~= nil, words)
                                if words:find("elementmenu") then harness.truthy(run.elementPrompt, words) end
                                if words:find("pathmenu") then harness.truthy(run.pathPrompt or run.pathDue == 1, words) end
                                while run.choices do addon.Survivor.Choose(run, 1) end
                                for _ = 1, 100 do
                                    addon.Survivor.Advance(run, 0.05)
                                    while run.choices do addon.Survivor.Choose(run, 1) end
                                end
                                harness.equal(select(1, addon.Survivor.Settle(run, 1700000000)), 0)
                            end
                        end
                    end
                end
            end
            harness.equal(addon.TestList.SurvivorRun("nonsense"), nil)
            harness.equal(addon.TestList.SurvivorRun("bolt+nonsense"), nil)
        end)
    end,
}
