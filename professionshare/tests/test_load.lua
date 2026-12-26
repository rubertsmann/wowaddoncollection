-- Load-time smoke test: every file in the TOC compiles and runs its top level against stubbed WoW globals, in TOC order.
-- Catches wrong load order, missing files, and nil globals at load. It does NOT replace testing in the game.
local function slurp(path)
    local f = assert(io.open(path, "rb"), path)
    local s = f:read("*a"); f:close()
    return s
end

-- Universal widget stub: every method returns the stub itself, except the few that must return plain values.
local PLAIN = { GetStringWidth = 40, GetWidth = 100, GetHeight = 20, GetText = "", IsShown = true, GetEffectiveScale = 1,
    GetCenter = 0, GetNumPoints = 0, GetFontString = false, GetFrameLevel = 1, NumLines = 0 }
local function stub()
    local s = {}
    return setmetatable(s, {
        __index = function(_, k)
            return function(self, ...)
                local v = PLAIN[k]
                if v == nil then return s end
                if v == false then return s end
                return v
            end
        end,
        __call = function() return s end,
    })
end

local function tocFiles(path)
    local out = {}
    for line in slurp(path):gmatch("[^\r\n]+") do
        if not line:match("^%s*#") and line:match("%.lua%s*$") then out[#out + 1] = (line:gsub("^%s+", ""):gsub("%s+$", ""):gsub("\\", "/")) end
    end
    return out
end

-- the standard minimap-button libraries (LibDBIcon and what it needs) run against the stubs too; the other Libs are
-- loaded by tests/run.lua
local function isMinimapLibrary(file)
    return file:match("^Libs/CallbackHandler%-1%.0/") or file:match("^Libs/LibDataBroker%-1%.1/") or file:match("^Libs/LibDBIcon%-1%.0/")
end

local function listDir(pattern)
    local out = {}
    local top = pattern:match("^([%w_]+)/")
    local p = io.popen('dir /b /s ' .. pattern:gsub("/", "\\") .. ' 2>nul || find ' .. top .. ' -name "*.lua"')
    for line in p:lines() do
        -- repo-relative path from the top folder on, at any depth (Core/Net/Communication.lua)
        local rel = ("/" .. line:gsub("\\", "/")):match(".*/(" .. top .. "/[%w_/]+%.lua)$")
        if rel then out[#out + 1] = rel end
    end
    p:close()
    return out
end

return {
    ["load: the TOC lists every addon file and every listed file exists"] = function(harness)
        local listed = {}
        for _, f in ipairs(tocFiles("ProfessionShare.toc")) do listed[f] = true; assert(io.open(f, "rb"), "TOC lists missing file " .. f):close() end
        for _, dir in ipairs({ "Core/*.lua", "UI/*.lua", "Locales/*.lua" }) do
            for _, f in ipairs(listDir(dir)) do harness.truthy(listed[f], f .. " exists but is not in ProfessionShare.toc") end
        end
    end,

    ["load: all TOC files run in order for both identities without errors"] = function(harness)
        local saved = {}
        local globals = { CreateFrame = stub, UIParent = stub(), Minimap = stub(), GameTooltip = stub(), C_Timer = stub(),
            C_ChatInfo = stub(), UISpecialFrames = {}, SlashCmdList = {}, RAID_CLASS_COLORS = {}, print = function() end }
        for k, v in pairs(globals) do saved[k] = _G[k]; _G[k] = (k == "CreateFrame") and function() return stub() end or v end
        local ok, err = pcall(function()
            for _, addonFolderName in ipairs({ "ProfessionShare", "ProfessionShare-Dev" }) do
                local addon = {}
                for _, file in ipairs(tocFiles("ProfessionShare.toc")) do
                    if not file:match("^Libs/") or isMinimapLibrary(file) then
                        local chunk = assert(loadfile(file), file)
                        chunk(addonFolderName, addon)
                    end
                end
                addon.BoxJobs.RESET_BEFORE = 0   -- the fake clock lies before the lockbox reset
                harness.truthy(addon.UI and addon.Communication and addon.Scanner and addon.Names and addon.Locale and addon.Text and addon.Model, "namespace incomplete")
                harness.truthy(addon.SlashCommands.i18n and addon.SlashCommands.locale and addon.SlashCommands.scan and addon.SlashCommands.version and addon.SlashCommands.clean, "slash commands missing")
                -- addon code must never try to open professions itself (blocked on Forever): the API must not exist
                harness.equal(addon.Api.OpenProfession, nil, "Api.OpenProfession would be blocked by the client")
                harness.equal(addon.AutoScan, nil)

                -- build the window against stubbed widgets and refresh it with some data: catches runtime errors in the
                -- UI code (typos, nil globals, wrong argument types). It cannot judge layout or secure-button behaviour.
                addon.Store.Init({})
                addon.Store.db.me = "A-R"
                addon.orders = addon.Orders.New(addon.Utility.Now, addon.db.orders)
                addon.Events = addon.Events or { On = function() end, Fire = function() end }
                addon.Store.PutCharacter({ name = "A-R", class = "MAGE", level = 30, rev = 1, professions = {
                    Kochkunst = { name = "Kochkunst", id = 185, loc = "deDE", rank = 10, max = 75, recipes = { [1] = true } } } })
                addon.Store.PutCatalog({ [1] = { name = "Gebratener Eber", loc = "deDE", reagents = { { itemID = 5, count = 2 } } } })
                addon.orders:Create("A-R", 1, 1, "Notiz")
                local okT, errT = pcall(addon.UI.Toggle); harness.truthy(okT, "building the window failed: " .. tostring(errT))
                harness.truthy(pcall(addon.UI.Refresh), "refreshing the window failed")
                -- the Recipes tab's reagent tree: + opens a reagent made by a catalog recipe, prices fill the cost line
                addon.Store.PutCatalog({ [97] = { name = "Teil", loc = "deDE", produces = 5, reagents = { { itemID = 6, count = 3 } } } })
                Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, itemID) return itemID * 100 end } } }
                local okR, errR = pcall(addon.UI.SelectRecipe, 1); harness.truthy(okR, "showing a recipe failed: " .. tostring(errR))
                harness.equal(table.concat(addon.UI.ReagentTreeShown().keys, " "), "5")
                local okE, errE = pcall(addon.UI.ToggleReagentLine, 1, "5"); harness.truthy(okE, "opening a reagent failed: " .. tostring(errE))
                local shownTree = addon.UI.ReagentTreeShown()
                harness.equal(table.concat(shownTree.keys, " "), "5 5>6")
                harness.equal(table.concat(shownTree.rows, " "), "buy reagents", "the cost rows with Auctionator (the recipe makes no item: no item value)")
                addon.UI.ToggleReagentLine(1, "5")
                harness.equal(table.concat(addon.UI.ReagentTreeShown().keys, " "), "5", "- folds it again")
                Auctionator = nil
                addon.UI.SelectRecipe(1)
                harness.equal(#addon.UI.ReagentTreeShown().rows, 0, "no cost rows without Auctionator")
                local okO, errO = pcall(addon.UI.SelectTab, "orders"); harness.truthy(okO, "switching to the orders tab failed: " .. tostring(errO))
                -- with Auctionator loaded the order rows get the buy-list action; adding orders collects them and rebuilds
                -- the Auctionator list from all of them; the collection starts fresh after the auction house visit
                local createdLists = {}
                Auctionator = { API = { v1 = { CreateShoppingList = function(_, name, strings) createdLists[#createdLists + 1] = strings end } } }
                harness.truthy(addon.AuctionatorBridge.IsAvailable())
                local okA, errA = pcall(addon.UI.Refresh); harness.truthy(okA, "refreshing the orders tab with Auctionator failed: " .. tostring(errA))
                addon.Store.PutCatalog({ [2] = { name = "Test Thing", reagents = { { itemID = 6, count = 3, name = "Test Reagent" } } } })
                local buyOrderA = addon.orders:Create("B-R", 2, 1, "")
                local buyOrderB = addon.orders:Create("C-R", 2, 2, "")
                local okBuy, errBuy = pcall(addon.UI.AddToBuyList, buyOrderA.id)
                harness.truthy(okBuy, "adding to the buy list failed: " .. tostring(errBuy))
                addon.UI.AddToBuyList(buyOrderB.id)
                addon.UI.AddToBuyList(buyOrderB.id)
                harness.equal(#addon.db.ui.buyListOrders[addon.Utility.Me()], 2, "each order collected once")
                harness.truthy(createdLists[#createdLists] and createdLists[#createdLists][1]:find(";9$"),
                    "the list holds both orders: 3 x (1 + 2) reagents")
                addon.UI.ClearBuyCollection()
                harness.equal(#addon.db.ui.buyListOrders[addon.Utility.Me()], 0)
                Auctionator = nil
                addon.AuctionatorBridge.SetPendingSearch(nil)
                -- the order window: every tab, a chat message sent from it, a peer's message counts as unread
                addon.orders:Claim(buyOrderA.id, addon.Utility.Me())
                for _, tabKey in ipairs({ "overview", "history", "chat" }) do
                    local okWindow, errWindow = pcall(addon.OrderWindow.Open, buyOrderA.id, tabKey)
                    harness.truthy(okWindow, "the order window failed on " .. tabKey .. ": " .. tostring(errWindow))
                end
                addon.orders:MergeMessage(buyOrderA.id, { b = "B-R", t = addon.Utility.Now() + 5, x = "when | can you?" })
                harness.truthy(pcall(addon.UI.Refresh), "the orders tab with an unread chat failed")
                local unreadRows = addon.Model.BuildOrderRows(addon.Store, addon.orders, "all", false, addon.Utility.Me(), addon.db.ui.chatSeen)
                local unreadFound = false
                for _, orderRow in ipairs(unreadRows) do if orderRow.id == buyOrderA.id then unreadFound = orderRow.unreadChat == 1 end end
                harness.truthy(unreadFound, "the peer's message is unread on the row")
                harness.truthy(pcall(addon.OrderWindow.Open, buyOrderA.id, "chat"))
                harness.equal(addon.Notify.ChatUnread(addon.orders:Get(buyOrderA.id), addon.Utility.Me(), addon.db.ui.chatSeen), 0,
                    "showing the chat marks it read")
                -- before the sharing question is answered the client only reads: order actions are refused
                harness.equal(addon.Privacy.Asked(addon.db.ui), false, "a fresh install has not chosen yet")
                harness.truthy(pcall(addon.OrderWindow.Open, buyOrderA.id, "overview"))
                harness.truthy(pcall(addon.OrderWindow.RunAction, "withdraw"))
                harness.equal(addon.orders:Get(buyOrderA.id).claims[addon.Utility.Me()].state, "claimed", "only read: withdraw refused")
                harness.truthy(pcall(addon.Alerts.SetSharing, true))
                harness.equal(addon.Privacy.Sharing(addon.db.ui), true, "the choice is stored")
                -- the order window's action row: withdraw and claim again, whisper; the crafter list renders
                harness.truthy(pcall(addon.OrderWindow.Open, buyOrderA.id, "overview"))
                local okW, errW = pcall(addon.OrderWindow.RunAction, "withdraw")
                harness.truthy(okW, "withdraw from the order window failed: " .. tostring(errW))
                harness.equal(addon.orders:Get(buyOrderA.id).claims[addon.Utility.Me()].state, "withdrawn", "withdrawn from the window")
                harness.truthy(pcall(addon.OrderWindow.RunAction, "claim"))
                harness.equal(addon.orders:Get(buyOrderA.id).claims[addon.Utility.Me()].state, "claimed", "claimed again from the window")
                local okWh, errWh = pcall(addon.OrderWindow.RunAction, "whisper")
                harness.truthy(okWh, "whisper from the order window failed: " .. tostring(errWh))
                -- the minimap toggle with news on the board must not fail (the stub frames always count as shown)
                addon.UI.SetNotice(2, true, false)
                harness.truthy(pcall(addon.UI.Toggle)); harness.truthy(pcall(addon.UI.Toggle))
                addon.UI.SetNotice(0, false, false)
                -- mails on the order: the history shows them, a mail to me is news until the order window shows it,
                -- marking the item as mailed by hand makes the order "Mailed"
                addon.orders:RecordMail(buyOrderA.id, { m = "mats", b = "B-R", r = addon.Utility.Me(), i = { 6, 3 } })
                harness.equal(#addon.Notify.UnseenMail(addon.orders, addon.Utility.Me(), addon.db.ui.mailSeen), 1, "a mail to me is news")
                local okHistory, errHistory = pcall(addon.OrderWindow.Open, buyOrderA.id, "history")
                harness.truthy(okHistory, "the history with a mail failed: " .. tostring(errHistory))
                harness.equal(#addon.Notify.UnseenMail(addon.orders, addon.Utility.Me(), addon.db.ui.mailSeen), 0, "the order window marks it seen")
                harness.truthy(pcall(addon.OrderWindow.Open, buyOrderA.id, "overview"))
                local okMark, errMark = pcall(addon.OrderWindow.MarkMailed, "item")
                harness.truthy(okMark, "marking the item as mailed failed: " .. tostring(errMark))
                harness.equal(addon.orders:Status(addon.orders:Get(buyOrderA.id)), "mailed")
                harness.truthy(pcall(addon.UI.Refresh), "the orders tab with a mailed order failed")
                local mailedRows = addon.Model.BuildOrderRows(addon.Store, addon.orders, "mailed", false, addon.Utility.Me(), addon.db.ui.chatSeen)
                harness.equal(#mailedRows, 1, "the Mailed filter shows it")
                harness.truthy(mailedRows[1].canDone, "a mailed order can still be finished")
                harness.equal(addon.UI.MailOrder, nil, "the order rows have no mail action: the mailbox panel plans mails")
                -- the Mail tab and the mailbox panel with one queued job (MailFrame is a stub that reports "shown")
                local mailOrder = addon.orders:Create("A-R", 1, 2, "")
                local mailJob = addon.MailQueue.JobForOrder(addon.Store, mailOrder, "mats", "B-R", "A-R")
                harness.truthy(mailJob and addon.MailSender.Queue():Add(mailJob), "a mail job could not be queued")
                local okMail, errMail = pcall(addon.UI.SelectTab, "mail"); harness.truthy(okMail, "the mail tab failed: " .. tostring(errMail))
                MailFrame = stub()
                addon.Model.SetMailViewOn(addon.db.ui, "orders", false)
                local okOff, errOff = pcall(addon.MailPanel.Refresh); harness.truthy(okOff, "the switched-off order mails failed: " .. tostring(errOff))
                harness.equal(addon.MailPanel.Frame(), nil, "switched-off order mails are not even built")
                addon.Model.SetMailViewOn(addon.db.ui, "orders", true)
                local okPanel, errPanel = pcall(addon.MailPanel.Refresh); harness.truthy(okPanel, "the mailbox panel failed: " .. tostring(errPanel))
                harness.truthy(addon.MailPanel.Frame(), "the order mails are on by default")
                -- the lockbox panel and job window with one job of mine (as the sender, with an unlocked box)
                addon.boxJobs = addon.BoxJobs.New(addon.Utility.Now, addon.db.boxJobs)
                local boxJob = addon.boxJobs:Create("A-R", "B-R", { [4634] = 2 })
                addon.boxJobs:AddEvent(boxJob.id, "taken", "B-R")
                addon.boxJobs:RecordUnlock(boxJob.id, "B-R", 4634)
                harness.equal(addon.MailTabs.View(), "orders", "the order mails are the first view")
                harness.truthy(pcall(addon.MailTabs.SetView, "boxes"))
                harness.equal(addon.MailTabs.View(), "orders", "the lockboxes are off by default: the order mails stay")
                addon.Model.SetMailViewOn(addon.db.ui, "boxes", true)
                harness.equal(addon.MailTabs.View(), "boxes", "the chosen tab once the lockboxes are on")
                addon.Model.SetMailViewOn(addon.db.ui, "orders", false)
                harness.equal(addon.MailTabs.View(), "boxes", "the only view switched on")
                addon.Model.SetMailViewOn(addon.db.ui, "orders", true)
                local okTab, errTab = pcall(addon.MailTabs.SetView, "boxes"); harness.truthy(okTab, "switching to the lockbox tab failed: " .. tostring(errTab))
                harness.equal(addon.MailTabs.View(), "boxes")
                local okBoxes, errBoxes = pcall(addon.LockboxPanel.Refresh); harness.truthy(okBoxes, "the lockbox panel failed: " .. tostring(errBoxes))
                local okUnlock, errUnlock = pcall(addon.LockboxPanel.ShowSubTab, "unlocking"); harness.truthy(okUnlock, "the unlocking sub-tab failed: " .. tostring(errUnlock))
                local okCheck, errCheck = pcall(addon.BoxUnlocker.Check); harness.truthy(okCheck, "the unlock check failed: " .. tostring(errCheck))
                local okFill, errFill = pcall(addon.BoxUnlocker.FillReturnMail); harness.truthy(okFill, "filling the return mail failed: " .. tostring(errFill))
                local realFillJob, fillCalls = addon.MailSender.FillJob, 0
                addon.MailSender.FillJob = function() fillCalls = fillCalls + 1; return false, "test" end
                addon.Model.SetMailViewOn(addon.db.ui, "boxes", false)
                harness.truthy(pcall(addon.BoxUnlocker.FillReturnMail))
                harness.equal(fillCalls, 0, "switched-off lockboxes fill no return mail")
                harness.truthy(pcall(addon.LockboxPanel.Refresh))
                addon.Model.SetMailViewOn(addon.db.ui, "boxes", true)
                addon.MailSender.FillJob = realFillJob
                harness.truthy(pcall(addon.LockboxPanel.ShowSubTab, "sending"))
                local okWindow, errWindow = pcall(addon.BoxWindow.Show, boxJob.id); harness.truthy(okWindow, "the lockbox window failed: " .. tostring(errWindow))
                -- the quest line window with a quest done by hand (tick box, map icons)
                local firstLine = addon.QuestLines.Lines()[1]
                harness.truthy(firstLine, "the shipped quest lines load")
                if firstLine then
                    local okLine, errLine = pcall(addon.QuestLineWindow.Toggle, firstLine.key, nil)
                    harness.truthy(okLine, "the quest line window failed: " .. tostring(errLine))
                    local firstQuest = addon.QuestLines.Steps(firstLine.key, nil, nil)[1]
                    if firstQuest then addon.QuestProgress.Set(firstQuest.quests[1], true, "open", addon.Utility.Me(), 1) end
                    local okRefresh, errRefresh = pcall(addon.QuestLineWindow.Refresh)
                    harness.truthy(okRefresh, "the quest line window with a tick by hand failed: " .. tostring(errRefresh))
                    harness.equal(addon.Api.MapForArea(1537), nil, "no world map in the tests: no map")
                    harness.truthy(pcall(addon.Api.ShowOnMap, 1455, 0.4, 0.5), "showing a pin without a world map")
                end
                local okList, errList = pcall(addon.SlashCommands.boxes, ""); harness.truthy(okList, "/ps boxes failed: " .. tostring(errList))
                harness.truthy(pcall(addon.MailTabs.SetView, "orders"), "switching back to the order mails failed")
                MailFrame = nil
                harness.truthy(pcall(addon.UI.SelectTab, "orders"))
                addon.Offers.Put({ name = "B-R", rev = 5, items = { [6661] = { bag = 1 } }, dibs = {} })
                harness.truthy(pcall(addon.UI.SelectTab, "available"), "switching to the available tab failed")
                harness.truthy(pcall(addon.UI.Refresh), "refreshing the available tab failed")
                -- the Misc Items modes: keys and attunements with a peer's record, then back to recipe items
                addon.Access.Put({ name = "B-R", rev = 5, keys = { [7146] = { keyring = true } }, att = { mc = true, bwl = false } })
                addon.Reputation.Put({ name = "B-R", rev = 5, f = { [59] = { s = 6, v = 4200, m = 12000 } } })
                addon.Store.PutCharacter({ name = "B-R", class = "MAGE", level = 60, rev = 2, professions = {
                    Alchemy = { name = "Alchemy", id = 171, rank = 300, max = 300, recipes = { [17187] = true } } } })
                addon.CraftCooldowns.Put({ name = "B-R", rev = 5, c = { transmute = addon.Utility.Now() + 3600 }, e = {} })
                addon.CraftCooldowns.Put({ name = "A-R", rev = 5, c = { mooncloth = 0 }, e = {} })
                for _, mode in ipairs({ "keys", "attunements", "reputation", "cooldowns", "offers" }) do
                    addon.MiscTables.SetMode(addon.db.ui, mode)
                    local okM, errM = pcall(addon.UI.Refresh)
                    harness.truthy(okM, "refreshing the " .. mode .. " mode failed: " .. tostring(errM))
                end
                -- the tracking switch: off on a fresh install, the drops table and the quests tab draw in both states
                harness.equal(addon.Privacy.Tracking(addon.db.ui), false, "tracking is off until switched on")
                for _, value in ipairs({ true, false }) do
                    local okT, errT = pcall(addon.Alerts.SetTracking, value)
                    harness.truthy(okT, "switching the tracking failed: " .. tostring(errT))
                    harness.equal(addon.Privacy.Tracking(addon.db.ui), value)
                    addon.MiscTables.SetMode(addon.db.ui, "drops")
                    for _, tab in ipairs({ "quests", "available" }) do
                        local okD, errD = pcall(addon.UI.SelectTab, tab)
                        harness.truthy(okD, "the " .. tab .. " tab failed: " .. tostring(errD))
                    end
                    for _, command in ipairs({ "lootp", "qitems" }) do
                        local okP, errP = pcall(addon.SlashCommands[command], "scan")
                        harness.truthy(okP, "/ps " .. command .. " failed: " .. tostring(errP))
                    end
                    addon.MiscTables.SetMode(addon.db.ui, "offers")
                end
                harness.truthy(addon.SlashCommands.access, "/ps access missing")
                harness.truthy(pcall(addon.SlashCommands.access, ""), "/ps access failed")
                addon.MiscTables.SetMode(addon.db.ui, "cooldowns")
                addon.db.ui.cooldownExpanded = true
                local okE, errE = pcall(addon.UI.Refresh)
                harness.truthy(okE, "refreshing the cooldown grid, one tile per crafter, failed: " .. tostring(errE))
                addon.db.ui.cooldownExpanded = nil
                addon.MiscTables.SetMode(addon.db.ui, "offers")
                local okBag, errBag = pcall(addon.Drops.AnnounceBags)
                harness.truthy(okBag, "the bag scan of recipe drops failed: " .. tostring(errBag))
                harness.truthy(pcall(addon.SlashCommands.drops, "scan"), "/ps drops scan failed")
                harness.truthy(addon.SlashCommands.cd, "/ps cd missing")
                local okC, errC = pcall(addon.SlashCommands.cd, "scan")
                harness.truthy(okC, "/ps cd failed: " .. tostring(errC))
                for _, action in ipairs({ "", "send", "clear" }) do
                    local okBooks, booksError = pcall(addon.SlashCommands.books, action)
                    harness.truthy(okBooks, "/ps books " .. action .. " failed: " .. tostring(booksError))
                end
                harness.truthy(addon.SlashCommands.rep, "/ps rep missing")
                local okR, errR = pcall(addon.SlashCommands.rep, "")
                harness.truthy(okR, "/ps rep failed: " .. tostring(errR))
                -- the games moved to the GuildGames addon; no tab, no dev commands, no game module
                harness.equal(addon.Games, nil); harness.equal(addon.GamesTab, nil)
                harness.truthy(not slurp("UI/Window.lua"):find('key = "games"', 1, true), "the window still defines a games tab")
                harness.equal(addon.SlashCommands.anim, nil); harness.equal(addon.SlashCommands.game, nil)
                addon.Trace.Add({ dir = "in", ch = "GUILD", peer = "B-R", mt = "HELLO", st = "ok", why = "char: up to date" })
                -- Feedback tab: the form for everyone, the developer list on a reader's client (the dev build is one)
                -- live build: hidden while the developer is not in my guild roster (a made-up developer name here)
                addon.Model.BUILD_VIEWER_HASHES = { [addon.Model.NameHash("test developer")] = true }
                addon.Communication.roster = { ["A-R"] = true, ["B-R"] = true }
                harness.truthy(pcall(addon.UI.SelectTab, "feedback"), "switching to the feedback tab failed")
                harness.equal(addon.UI.CurrentTab(), addon.IS_DEVELOPMENT_BUILD and "feedback" or "recipes",
                    "the live build hides the Feedback tab when the developer is not in the guild")
                addon.Communication.roster = { ["A-R"] = true, ["B-R"] = true, ["Test Developer-R"] = true }
                addon.UI.SelectTab("feedback")
                harness.equal(addon.UI.CurrentTab(), "feedback", "shown once the developer is in the roster")
                addon.Communication.roster = { ["A-R"] = true }
                addon.UI.Refresh()
                harness.equal(addon.UI.CurrentTab(), addon.IS_DEVELOPMENT_BUILD and "feedback" or "recipes",
                    "the developer left the guild: the open Feedback tab closes")
                addon.Communication.roster = { ["A-R"] = true, ["Test Developer-R"] = true }
                addon.UI.SelectTab("feedback")
                local okS, errS = pcall(addon.UI.SendFeedback)   -- the stub box holds "": refused, nothing stored
                harness.truthy(okS, "sending feedback failed: " .. tostring(errS))
                harness.equal(addon.Feedback.MyCount("A-R"), 0)
                addon.Feedback.Put({ name = "B-R", rev = 5, items = { { t = 1, k = "bug", text = "x |cffff0000red", log = "v1" } } }, "A-R")
                harness.truthy(pcall(addon.UI.Refresh), "refreshing the feedback tab failed")
                -- the Debug tab: live build only after /ps debug, the dev build always
                addon.UI.SelectTab("debug")
                harness.equal(addon.UI.CurrentTab(), addon.IS_DEVELOPMENT_BUILD and "debug" or "recipes", "the live build hides the Debug tab")
                local okD, errD = pcall(addon.SlashCommands.debug, "3")
                harness.truthy(okD, "/ps debug failed: " .. tostring(errD))
                harness.equal(addon.UI.CurrentTab(), "debug", "/ps debug shows the Debug tab")
                local okN, errN = pcall(addon.Diagnostics.IdentityRows, { identity = {}, me = "A-R", roster = {} })
                harness.truthy(okN, "name check rows failed: " .. tostring(errN))
                local okE, errE = pcall(addon.UI.ShowExport, addon.Diagnostics.Report({ communication = addon.Communication }))
                harness.truthy(okE, "the export window failed: " .. tostring(errE))
                harness.truthy(addon.SlashCommands.offers, "/ps offers missing")
                -- dev fake enchanter: works when the client knows no realm (no "name not known yet")
                do
                    local savedRealm = GetNormalizedRealmName
                    GetNormalizedRealmName = function() return nil end
                    addon.Store.db.me = "First Surname"
                    local okF, errF = pcall(addon.DevProbe.AddFakeEnchanter)
                    harness.truthy(okF, "fake enchanter failed: " .. tostring(errF))
                    harness.truthy(addon.Store.db.chars["Fake Enchanter"], "the realm-free fake enchanter was added")
                    harness.truthy(addon.Store.keptNames["Fake Enchanter"], "and kept from the prune")
                    -- dev fake key holder: keys, then Naxxramas on the same local-only record
                    -- dev fake chat answer: lands on an order as a message from someone else
                    local chatOrder = addon.orders:Create(addon.Utility.Me(), 1, 1, "")
                    local okChat, chatResult = pcall(addon.DevProbe.AddFakeChatMessage, {})
                    harness.truthy(okChat and chatResult and chatResult.ok, "fake chat failed: " .. tostring(chatResult and (chatResult.why or chatResult)))
                    harness.truthy(#(addon.orders:Get(chatResult.orderID).msgs or {}) >= 1)
                    harness.truthy(chatResult.author ~= addon.Utility.Me(), "the fake answer is not from me")
                    local okFakeMail, mailResult = pcall(addon.DevProbe.AddFakeMail, {})
                    harness.truthy(okFakeMail and mailResult and mailResult.ok, "fake mail failed: " .. tostring(mailResult and (mailResult.why or mailResult)))
                    harness.equal(addon.orders:Status(addon.orders:Get(mailResult.orderID)), "mailed", "on my own order: the item, so Mailed")
                    local okPickup, pickupResult = pcall(addon.DevProbe.AddFakePickup)
                    harness.truthy(okPickup and pickupResult and pickupResult.ok, "fake pickup failed: " .. tostring(pickupResult and (pickupResult.why or pickupResult)))
                    harness.equal(#addon.Notify.UnseenMail(addon.orders, addon.Utility.Me(), {}) > 0, true, "a pickup of my mail is news")
                    harness.truthy(pcall(addon.OrderWindow.Open, pickupResult.orderID, "history"), "the history with a pickup failed")
                    -- dev open order from someone else, for a recipe I know: open, not mine, nobody claims it
                    addon.Store.PutCatalog({ [4242] = { name = "Known Thing", produces = 4243, reagents = { { itemID = 6, count = 1 } } } })
                    local myName = addon.Utility.Me()
                    addon.Store.db.chars[myName] = addon.Store.db.chars[myName] or { name = myName, rev = 1, professions = {} }
                    addon.Store.db.chars[myName].professions = addon.Store.db.chars[myName].professions or {}
                    addon.Store.db.chars[myName].professions.test = { name = "Test", rank = 1, max = 300, recipes = { [4242] = true } }
                    local okRequest, requestResult = pcall(addon.DevProbe.AddFakeRequest, { 4242, 2 })
                    harness.truthy(okRequest, "fake open order failed: " .. tostring(requestResult))
                    harness.truthy(requestResult.ok, "fake open order: " .. tostring(requestResult.why))
                    local requestedOrder = addon.orders:Get(requestResult.orderID)
                    harness.truthy(requestedOrder.requester ~= addon.Utility.Me()); harness.equal(addon.orders:Status(requestedOrder), "open")
                    harness.equal(requestedOrder.qty, 2); harness.equal(requestedOrder.recipeID, 4242)
                    addon.orders.db[chatOrder.id] = nil
                    local okK, errK = pcall(addon.DevProbe.AddFakeKeys)
                    harness.truthy(okK, "fake keys failed: " .. tostring(errK))
                    local okX, errX = pcall(addon.DevProbe.AddFakeNaxxramas)
                    harness.truthy(okX, "fake Naxxramas failed: " .. tostring(errX))
                    local fakeKeyholder = addon.Access.Get("Fake Keyholder")
                    harness.truthy(fakeKeyholder and fakeKeyholder.keys[7146], "fake keys stored")
                    harness.equal(fakeKeyholder.att.naxx, true); harness.equal(fakeKeyholder.att.mc, true, "the keys are kept")
                    harness.truthy(addon.Store.keptNames["Fake Keyholder"], "kept from the prune")
                    harness.truthy(addon.Access.Sanitize(fakeKeyholder), "the fake record is a valid record")
                    harness.equal(addon.SlashCommands.fakekeys ~= nil, addon.IS_DEVELOPMENT_BUILD and true or false,
                        "/ps fakekeys exists only in the dev build")
                    harness.equal(addon.SlashCommands.fakenaxx ~= nil, addon.IS_DEVELOPMENT_BUILD and true or false,
                        "/ps fakenaxx exists only in the dev build")
                    harness.equal(addon.SlashCommands.fakefeedback ~= nil, addon.IS_DEVELOPMENT_BUILD and true or false,
                        "/ps fakefeedback exists only in the dev build")
                    -- dev fake cooldowns: every state, one peer with a clock 2 h ahead, and a cooldown ending in 20 s
                    local okD, errD = pcall(addon.DevProbe.AddFakeCooldowns)
                    harness.truthy(okD, "fake cooldowns failed: " .. tostring(errD))
                    local fakeTailor = addon.CraftCooldowns.Get("Fake Tailor")
                    harness.truthy(fakeTailor and addon.CraftCooldowns.Sanitize(fakeTailor), "the fake record is a valid record")
                    local tailorLeft = fakeTailor.c.mooncloth - addon.Utility.Now()
                    harness.truthy(tailorLeft > 3 * 3600 and tailorLeft <= 3 * 3600 + 120, "the clock skew is taken out: " .. tailorLeft)
                    harness.equal(addon.CraftCooldowns.Get("Fake Newbie"), nil, "the newbie has no cooldown record")
                    harness.truthy(addon.DevProbe.IsFakeOnline("Fake Alchemist")); harness.truthy(not addon.DevProbe.IsFakeOnline("Fake Sleeper"))
                    local okS, errS = pcall(addon.DevProbe.AddFakeCooldownEnding, "mooncloth")
                    harness.truthy(okS, "fake ending cooldown failed: " .. tostring(errS))
                    harness.truthy(addon.CraftCooldowns.Get("Fake Timer").c.mooncloth > 0)
                    -- dev fake order: from a fake member, claimed by a fake crafter and the remembered mail recipient;
                    -- "remove all fake data" takes it and its mail job away again
                    addon.db.devChecks = addon.db.devChecks or {}
                    addon.db.devChecks.mailRecipient = "Some Alt"
                    local okO2, fakeOrderResult = pcall(addon.DevProbe.AddFakeOrder, {})
                    harness.truthy(okO2 and fakeOrderResult.ok, "fake order failed: " .. tostring(fakeOrderResult and fakeOrderResult.why or fakeOrderResult))
                    local fakeOrder = addon.orders:Get(fakeOrderResult.orderID)
                    harness.equal(fakeOrder.requester, "Fake Requester")
                    harness.equal(#addon.orders:Claimers(fakeOrder), 2)
                    local fakeJob = addon.MailQueue.JobForOrder(addon.Store, fakeOrder, "mats", "Some Alt", "First Surname")
                    harness.truthy(fakeJob and addon.MailSender.Queue():Add(fakeJob), "a mail job for the fake order")
                    local okL, linenResult = pcall(addon.DevProbe.AddFakeLinenOrder, {})
                    harness.truthy(okL and linenResult.ok, "fake linen order failed: " .. tostring(linenResult and linenResult.why or linenResult))
                    local linenJob = addon.MailQueue.JobForOrder(addon.Store, addon.orders:Get(linenResult.orderID), "mats", "Some Alt", "First Surname")
                    harness.equal(linenJob.items[2589], 6, "3 bolts need 6 Linen Cloth")
                    addon.DevProbe.RemoveFakeOrders({})
                    harness.equal(addon.orders:Get(linenResult.orderID), nil, "the fake linen order was removed")
                    harness.equal(addon.orders:Get(fakeOrderResult.orderID), nil, "the fake order was removed")
                    harness.equal(addon.MailSender.Queue():Get(fakeJob.id), nil, "and its mail job")
                    addon.db.devChecks.mailRecipient = nil
                    addon.MiscTables.SetMode(addon.db.ui, "cooldowns")
                    local okG, errG = pcall(addon.UI.Refresh)
                    harness.truthy(okG, "the grid with fake cooldowns failed: " .. tostring(errG))
                    addon.MiscTables.SetMode(addon.db.ui, "offers")
                    if addon.IS_DEVELOPMENT_BUILD then
                        local okB, fakeRecord = pcall(addon.DevProbe.AddFakeFeedback)
                        harness.truthy(okB and fakeRecord, "fake feedback failed: " .. tostring(fakeRecord))
                        harness.truthy(addon.Feedback.Sanitize(fakeRecord), "the fake record is a valid record")
                    end
                    -- dev fake request: the realm-named request is answered, under my own key
                    addon.Utility.NoteMyFullName("First Surname")
                    addon.Store.PutCharacter({ name = "First Surname", class = "MAGE", level = 30, rev = 5, professions = {
                        Kochkunst = { name = "Kochkunst", id = 185, loc = "deDE", rank = 10, max = 75, recipes = { [1] = true } } } })
                    addon.Offers.Put({ name = "First Surname", rev = 6, items = { [777] = { bag = 1 } }, dibs = {} })
                    local sentBefore = #(addon.Communication.queue or {})
                    local okR, results = pcall(addon.DevProbe.SimulateRealmRequest)
                    GetNormalizedRealmName = savedRealm
                    harness.truthy(okR, "fake request failed: " .. tostring(results))
                    harness.equal(#results, 2)
                    for _, result in ipairs(results) do
                        harness.truthy(result.answer, result.type .. " not answered: " .. result.status .. " " .. result.reason)
                        harness.equal(result.answerName, "First Surname")
                    end
                    harness.equal(#(addon.Communication.queue or {}), sentBefore, "the simulation must not send anything")
                    if addon.IS_DEVELOPMENT_BUILD then
                        local DevProbe = addon.DevProbe
                        -- the Dev tools menu: unique keys, every entry in a known section, /psd fake runs and lists them
                        local keys, sections = {}, {}
                        for _, section in ipairs(DevProbe.SECTIONS) do sections[section] = true end
                        for _, entry in ipairs(DevProbe.ENTRIES) do
                            harness.equal(keys[entry.key], nil, "duplicate dev entry " .. entry.key); keys[entry.key] = true
                            harness.truthy(sections[entry.section], entry.key .. " has an unknown section")
                        end
                        harness.equal(DevProbe.RunEntry("nope"), false)
                        -- recipe discovery: a recipe read by id goes into the index; the trainer reader records what the
                        -- trainer teaches (its recipes are the tooltip spells), once per npc, with every filter switched on
                        -- for the read and set back after it
                        local savedTradeSkill, savedTooltipInfo, savedGlobals = C_TradeSkillUI, C_TooltipInfo, {}
                        local filterState, filterCalls = { available = true, unavailable = false, used = false }, {}
                        local fakeGlobals = {
                            GetNumTrainerServices = function() return 2 end,
                            GetTrainerServiceSkillReq = function() return "Leatherworking", 100, true end,
                            GetTrainerServiceTypeFilter = function(name) return filterState[name] end,
                            SetTrainerServiceTypeFilter = function(name, on)
                                -- the client takes only true / false here
                                if type(on) ~= "boolean" then error("Missing on/off parameter in SetTrainerServiceTypeFilter") end
                                filterCalls[#filterCalls + 1] = name .. "=" .. tostring(on)
                            end,
                            UnitGUID = function() return "Creature-0-1-2-3-3365-0000" end,
                        }
                        for name, value in pairs(fakeGlobals) do savedGlobals[name] = _G[name]; _G[name] = value end
                        C_TradeSkillUI = {
                            GetRecipeInfo = function(recipeID) return { name = "R" .. recipeID } end,
                            GetTradeSkillLineForRecipe = function(recipeID) return recipeID == 12 and 165 or nil end,
                            GetRecipeSchematic = function(recipeID) return recipeID == 12 and { outputItemID = 500,
                                reagentSlotSchematics = { { quantityRequired = 2, reagents = { { itemID = 600 } } } } } or nil end,
                        }
                        C_TooltipInfo = { GetTrainerService = function(index) return { id = index == 1 and 12 or 99 } end }
                        local okRead, readEntry = pcall(addon.Api.ReadRecipeByID, 12)
                        local notRecipe = addon.Api.ReadRecipeByID(99)
                        addon.RecipeIndex.Begin("test", addon.Locale.clientCode, addon.Utility.Now())
                        if okRead then addon.RecipeIndex.Put(12, readEntry) end
                        addon.DiscoveryReaders.seenNpcs = {}
                        local okReader, readerError = pcall(addon.DiscoveryReaders.ReadTrainer)
                        local okAgain = pcall(addon.DiscoveryReaders.ReadTrainer)
                        C_TradeSkillUI, C_TooltipInfo = savedTradeSkill, savedTooltipInfo
                        for name in pairs(fakeGlobals) do _G[name] = savedGlobals[name] end
                        harness.truthy(okRead, tostring(readEntry))
                        harness.equal(readEntry.o, 500); harness.equal(readEntry.g[1], 600); harness.equal(readEntry.s, 165)
                        harness.equal(notRecipe, nil, "no skill line: no recipe")
                        harness.truthy(okReader and okAgain, tostring(readerError))
                        harness.equal(table.concat(filterCalls, " "), "unavailable=true used=true unavailable=false used=false",
                            "read once (the second visit is skipped), filters set back")
                        local foundRecord = addon.Discovery.Get(addon.Store.db.me)
                        harness.truthy(foundRecord and foundRecord.f["12:t:3365"], "the trainer reader recorded recipe 12 at npc 3365")
                        harness.equal(foundRecord.f["12:t:3365"].l, 100)
                        harness.equal(foundRecord.f["99:t:3365"], nil, "not a profession recipe")
                        local okReport, report = pcall(DevProbe.DiscoveryReport)
                        harness.truthy(okReport, tostring(report))
                        harness.equal(report.rows[#report.rows].found, 1); harness.equal(report.readers.npcs, 1)
                        -- the loot reader: a recipe item from a creature (named while it is the target), one from a
                        -- container without a source (nothing), each drop once
                        local lootGlobals, savedLoot = {
                            GetNumLootItems = function() return 3 end,
                            GetLootSlotLink = function(slot)
                                return slot == 3 and "|Hitem:2589::|h[Linen]|h" or "|cff1eff00|Hitem:14468::|h[Pattern]|h|r"
                            end,
                            GetLootSourceInfo = function(slot) if slot == 1 then return "Creature-0-1-2-3-1234-0000AB", 1 end end,
                            GetItemInfoInstant = function(itemID) if itemID == 14468 then return itemID, "", "", "", 1, addon.Offers.RECIPE_CLASS, 2 end end,
                            UnitGUID = function(unit) if unit == "target" then return "Creature-0-1-2-3-1234-0000AB" end end,
                            UnitName = function(unit) if unit == "target" then return "Katoom" end end,
                            IsFishingLoot = function() return false end,
                        }, {}
                        for name, value in pairs(lootGlobals) do savedLoot[name] = _G[name]; _G[name] = value end
                        addon.DiscoveryReaders.itemRecipes[14468] = 12
                        local okLoot, lootError = pcall(addon.DiscoveryReaders.ReadLoot)
                        local okLootAgain = pcall(addon.DiscoveryReaders.ReadLoot)
                        local looted = addon.Api.LootRecipeItems()
                        for name in pairs(lootGlobals) do _G[name] = savedLoot[name] end
                        harness.truthy(okLoot and okLootAgain, tostring(lootError))
                        harness.equal(#looted, 1, "the container slot without a source and the non-recipe are left out")
                        local drop = addon.Discovery.Get(addon.Store.db.me).d["12:14468:c:1234"]
                        harness.truthy(drop, "the drop of recipe 12 from creature 1234 is recorded")
                        harness.equal(drop and drop.n, "Katoom")
                        local dropRecipeID = addon.Utility.Count(addon.Discovery.Get(addon.Store.db.me).d)
                        harness.equal(dropRecipeID, 1, "looting again adds nothing")
                        addon.MiscTables.SetMode(addon.db.ui, "found")
                        local okFound, foundError = pcall(addon.UI.Refresh)
                        harness.truthy(okFound, "the Found recipes mode failed: " .. tostring(foundError))
                        addon.MiscTables.SetMode(addon.db.ui, "offers")
                        -- a spell without text whose load the client answers inside the request (the answer redraws the
                        -- panel, which asks again): one request, no endless recursion
                        local savedSpell, requests, depth = C_Spell, 0, 0
                        C_Spell = {
                            GetSpellDescription = function() return "" end,
                            RequestLoadSpellData = function(spellID)
                                requests = requests + 1; depth = depth + 1
                                if depth < 50 then addon.Api.SpellDescription(spellID) end
                            end,
                        }
                        local okSpell, spellError = pcall(addon.Api.SpellDescription, 424242)
                        addon.Api.SpellDescription(424242)
                        C_Spell = savedSpell
                        harness.truthy(okSpell, tostring(spellError))
                        harness.equal(requests, 1, "the load of a spell is requested once per session")
                        harness.truthy(pcall(addon.SlashCommands.fake, ""), "/psd fake without a key lists the entries")
                        -- setups: several entries in one command; every step names a known entry or setup; sync states
                        -- are switched on (twice stays on), unknown words are reported, numbers go to the step before
                        for _, setup in ipairs(DevProbe.SETUPS) do
                            harness.truthy(keys[setup.key], setup.key .. " is in the Dev tools menu")
                            for _, step in ipairs(setup.steps) do
                                local known = keys[step.key] or step.key == "stuck!" or step.key == "backlog!"
                                harness.truthy(known, setup.key .. " runs an unknown step " .. step.key)
                            end
                        end
                        harness.truthy(pcall(addon.SlashCommands.setup, ""), "/psd setup without a name lists the setups")
                        local ran, unknown = DevProbe.RunSetup("syncstates syncstates nope 5")
                        harness.equal(#ran, 2); harness.equal(unknown[1], "nope")
                        harness.truthy(DevProbe.fakeSyncState.stuck and DevProbe.fakeSyncState.backlog, "both sync states on")
                        DevProbe.SetFakeSyncState("stuck", false); DevProbe.SetFakeSyncState("backlog", false)
                        harness.equal(addon.SyncStatus.devOverride, nil, "both off: no override left")
                        local okG = pcall(addon.SlashCommands.setup, "guild")
                        harness.truthy(okG, "/psd setup guild")
                        harness.truthy(addon.db.devFake["Fake Enchanter"] and addon.db.devFake["Fake Tester"], "the guild setup made its members")
                        -- every fake member is remembered (survives /reload) and the checks are written for the WTF file
                        harness.equal(addon.db.devFake["Fake Enchanter"], "Enchanter")
                        harness.equal(addon.db.devFake["Fake Keyholder"], "Keyholder")
                        harness.equal(addon.db.devChecks.keys.ok, true)
                        addon.Store.keptNames["Fake Enchanter"] = nil
                        DevProbe.RestoreFakeMembers()
                        harness.truthy(addon.Store.keptNames["Fake Enchanter"], "restored after a reload")
                        -- loot lines: mine and another player's, told apart by the client's own formats; the player name is not kept
                        local savedGlobals = { LOOT_ITEM_SELF = LOOT_ITEM_SELF, LOOT_ITEM = LOOT_ITEM, GetItemInfoInstant = GetItemInfoInstant }
                        LOOT_ITEM_SELF, LOOT_ITEM = "You receive loot: %s.", "%s receives loot: %s."
                        GetItemInfoInstant = function(itemID) if itemID == 14468 then return itemID, "", "", "", 1, addon.Offers.RECIPE_CLASS, 2 end end
                        local okL, mine = pcall(DevProbe.RecordLootLine, "You receive loot: |cff1eff00|Hitem:14468::|h[Pattern]|h|r.", false)
                        harness.truthy(okL and mine and mine.kind == "self", "own loot line not recorded: " .. tostring(mine))
                        harness.equal(DevProbe.RecordLootLine("You receive loot: |cff1eff00|Hitem:2589::|h[Linen]|h|r.", false), nil,
                            "not a recipe: ignored")
                        local okO, other = pcall(DevProbe.SimulateRecipeLoot, "other", 14468)
                        harness.truthy(okO and other and other.kind == "other", "other loot line: " .. tostring(other))
                        harness.equal(other.message:find("Fake Looter", 1, true), nil, "another player's name is not stored")
                        harness.equal(addon.db.devChecks.lootOther.ok, true)
                        harness.equal(#addon.db.devChecks.lootLines, 2)
                        for _, name in ipairs({ "LOOT_ITEM_SELF", "LOOT_ITEM", "GetItemInfoInstant" }) do _G[name] = savedGlobals[name] end   -- pairs would skip nils
                        harness.truthy(pcall(DevProbe.RecipeProbe, {}), "the recipe probe runs without recipe items")
                        harness.truthy(addon.db.devChecks.recipes, "recipe probe result written")
                        local savedTimer = C_Timer; C_Timer = nil   -- items are not loaded here: read at once
                        local okK = pcall(DevProbe.KeyProbe, { 277507 })
                        local savedInstant = GetItemInfoInstant
                        GetItemInfoInstant = function(itemID)
                            if itemID == 7 or itemID == 33 or itemID == 11078 then return itemID, "", "", "", 1, 13, 0 end
                            return itemID, "", "", "", 1, 15, 0
                        end
                        local okS, keyScan = pcall(DevProbe.KeyScan, 40, 15)
                        GetItemInfoInstant = savedInstant
                        harness.truthy(okS and keyScan, "the key scan runs: " .. tostring(keyScan))
                        harness.equal(#keyScan.keys, 2, "class Key items in 1-40")
                        harness.equal(keyScan.keys[2].itemID, 33); harness.equal(keyScan.unlisted, 2)
                        harness.truthy(addon.db.devChecks.keyScan, "key scan result written")
                        local savedInfo = GetItemInfo
                        GetItemInfo = function(itemID) return "Key " .. itemID, "link", 1, 1, 0, "Key", "Key", 1, "", 1, 0, 13, 0, 1, 0 end
                        local okP, probe = pcall(DevProbe.KeyProbe, { 277507 })
                        GetItemInfo = savedInfo
                        harness.truthy(okP and probe and probe.keys[1].info and probe.keys[1].info.classID == 13,
                            "the key probe stores the item information: " .. tostring(probe))
                        C_Timer = savedTimer
                        harness.truthy(okK, "the key probe runs")
                        local keyProbe = addon.db.devChecks.keyProbe
                        harness.truthy(keyProbe, "key probe result written")
                        if keyProbe then
                            local listed, extra = 0, nil
                            for _, keyResult in ipairs(keyProbe.keys) do
                                if keyResult.instance then listed = listed + 1 end
                                if keyResult.itemID == 277507 then extra = keyResult end
                            end
                            harness.equal(listed, addon.Utility.Count(addon.Access.KEYS), "every listed key is probed")
                            harness.truthy(extra and extra.sources[1] == "argument", "an extra id is probed")
                            harness.truthy(keyProbe.attunements.mc, "attunement quests are probed")
                        end
                        -- recipe drops: my loot is announced once in the bags; a member's drop is decided from my own tooltip
                        do
                            local names = { "LOOT_ITEM_SELF", "GetItemInfoInstant", "GetItemInfo", "GetItemCount", "C_TooltipInfo",
                                "ITEM_MIN_SKILL", "ITEM_BIND_ON_PICKUP", "C_Item" }
                            local savedDrop = {}
                            for _, name in ipairs(names) do savedDrop[name] = _G[name] end
                            C_Item = nil
                            LOOT_ITEM_SELF, ITEM_MIN_SKILL, ITEM_BIND_ON_PICKUP = "You receive loot: %s.", "Requires %s (%d)", "Binds when picked up"
                            GetItemInfoInstant = function(itemID) return itemID, "", "", "", 1, addon.Offers.RECIPE_CLASS, 2 end
                            GetItemInfo = function(itemID) return "Pattern " .. itemID end
                            GetItemCount = function() return 1 end
                            local bound = {}
                            C_TooltipInfo = { GetItemByID = function(itemID)
                                local lines = { { leftText = "Pattern " .. itemID }, { leftText = "Requires Kochkunst (100)", leftColor = { r = 1, g = 1, b = 1 } } }
                                if bound[itemID] then table.insert(lines, 2, { leftText = "Binds when picked up" }) end
                                return { lines = lines }
                            end }
                            addon.Store.PutCharacter({ name = "First Surname", class = "MAGE", level = 30, rev = 50, professions = {
                                Kochkunst = { name = "Kochkunst", id = 185, loc = "deDE", rank = 150, max = 150, recipes = { [1] = true } } } })
                            addon.Store.db.me = "First Surname"
                            local savedBroadcast, broadcasts = addon.Communication.BroadcastDrop, {}
                            addon.Communication.BroadcastDrop = function(itemID) broadcasts[#broadcasts + 1] = itemID; return true end
                            local outcomes = {}
                            harness.truthy(addon.Drops.OnLootLine("You receive loot: |cff1eff00|Hitem:5001::|h[P]|h|r.", function(outcome) outcomes[#outcomes + 1] = outcome end))
                            bound[5002] = true
                            addon.Drops.OnLootLine("You receive loot: |cff1eff00|Hitem:5002::|h[P]|h|r.", function(outcome) outcomes[#outcomes + 1] = outcome end)
                            harness.equal(table.concat(outcomes, ","), "announced,bound")
                            harness.equal(#broadcasts, 1); harness.equal(broadcasts[1], 5001, "bind on pickup is not announced")
                            addon.RecipeDrops.Set(addon.db.ui, "share", false)
                            harness.equal(addon.Drops.OnLootLine("You receive loot: |cff1eff00|Hitem:5003::|h[P]|h|r."), nil, "share off: nothing (RF5)")
                            local offResult
                            addon.Drops.OnDrop("Anna", 5004, { done = function(result) offResult = result end })
                            harness.equal(offResult.status, "off", "share off: no answer (RF5)")
                            addon.RecipeDrops.Set(addon.db.ui, "share", true)
                            -- a member's drop: learnable -> green answer (captured) and an alert
                            local answered, result
                            addon.Drops.OnDrop("Anna", 5004, { answer = function(...) answered = { ... } end, done = function(r) result = r end })
                            harness.equal(result.status, "learnable"); harness.equal(answered[3], "g"); harness.equal(answered[4], 150)
                            harness.equal(addon.RecipeDrops.alerts[1].from, "Anna")
                            -- not a recipe (crafted gear with a profession requirement): no answer, no alert
                            local gearResult, gearAnswered
                            local savedInstant = GetItemInfoInstant
                            GetItemInfoInstant = function(itemID) return itemID, "", "", "", 1, 4, 1 end
                            addon.Drops.OnDrop("Anna", 5099, { answer = function() gearAnswered = true end, done = function(r) gearResult = r end })
                            GetItemInfoInstant = savedInstant
                            harness.equal(gearResult.status, "notRecipe"); harness.equal(gearAnswered, nil)
                            addon.Events.Fire("WINDOW_OPENED")
                            harness.equal(#addon.RecipeDrops.alerts, 1, "opening the window keeps the alerts")
                            addon.UI.Show(); addon.UI.Refresh()
                            harness.truthy(addon.UI.DropsButtonShown(), "the window shows the recipe drops button")
                            addon.Drops.ClearAlerts()
                            harness.equal(#addon.RecipeDrops.alerts, 0, "Clear empties the alerts")
                            harness.equal(addon.UI.DropsButtonShown(), false, "and hides the button")
                            -- the tooltip of my drop lists the answers
                            addon.RecipeDrops.AddAnswer("Bob", { item = 5001, s = "r", r = 80 }, addon.Utility.Now())
                            local tooltipLines = {}
                            addon.Drops.AddTooltipLines({ AddLine = function(_, text) tooltipLines[#tooltipLines + 1] = text end }, 5001)
                            harness.equal(#tooltipLines, 2); harness.truthy(tooltipLines[2]:find("Bob", 1, true) and tooltipLines[2]:find("80", 1, true))
                            local otherLines = {}
                            addon.Drops.AddTooltipLines({ AddLine = function(_, text) otherLines[#otherLines + 1] = text end }, 9999)
                            harness.equal(#otherLines, 0, "not my drop: no lines")
                            harness.truthy(pcall(addon.SlashCommands.drops, "chat off")); harness.equal(addon.RecipeDrops.Get(addon.db.ui, "chat"), false)
                            harness.truthy(pcall(addon.SlashCommands.drops, "nonsense"))
                            addon.RecipeDrops.Set(addon.db.ui, "chat", true)
                            -- dev triggers: incoming drop (answer captured, never sent) and fake answers to my drop
                            DevProbe.RunEntry("dropin", { 5005 })
                            harness.equal(addon.db.devChecks.dropIn.status, "learnable"); harness.equal(addon.db.devChecks.dropIn.answer.s, "g")
                            DevProbe.RunEntry("dropmine", { 5006 })
                            harness.equal(addon.db.devChecks.dropMine.ok, true)
                            harness.equal(addon.db.devChecks.dropMine.rows[1].name, "Fake Cook")
                            addon.Communication.BroadcastDrop = savedBroadcast
                            for _, name in ipairs(names) do _G[name] = savedDrop[name] end
                        end
                        -- remove all fake data: only the fake members, not a real member whose name starts with "Fake"
                        addon.Store.PutCharacter({ name = "Fake Person", class = "MAGE", level = 10, rev = 1, professions = {} })
                        local okX, removal = pcall(DevProbe.RemoveFakeData)
                        harness.truthy(okX, "remove failed: " .. tostring(removal))
                        harness.equal(addon.Store.db.chars["Fake Enchanter"], nil)
                        harness.equal(addon.Access.Get("Fake Keyholder"), nil)
                        harness.equal(addon.Feedback.Get("Fake Tester"), nil)
                        harness.truthy(addon.Store.db.chars["Fake Person"], "a real member is kept")
                        harness.truthy(addon.Store.db.chars["First Surname"], "my own record is kept")
                        harness.equal(next(addon.db.devFake), nil)
                        harness.equal(addon.RecipeDrops.MyDrop(5006).answers["Fake Cook"], nil, "fake drop answers removed")
                        harness.equal(addon.Store.keptNames["Fake Enchanter"], nil)
                    end
                    addon.Store.db.me = "A-R"
                end
                -- item data arriving (every addon's item loads fire it) never rebuilds the Misc Items table on the spot:
                -- the tab redraws once from its OnUpdate, and only for items it is missing
                do
                    addon.UI.Show()
                    addon.MiscTables.SetMode(addon.db.ui, "found")
                    addon.UI.SelectTab("available")
                    local builds, savedBuild = 0, addon.Model.FoundRecipeRows
                    addon.Model.FoundRecipeRows = function(...) builds = builds + 1; return savedBuild(...) end
                    for itemID = 1, 50 do addon.Events.Fire("ITEM_INFO", itemID) end
                    addon.Events.Fire("ITEM_INFO")
                    addon.Model.FoundRecipeRows = savedBuild
                    harness.equal(builds, 0, "item data arriving rebuilt the Misc Items table on the spot")
                    addon.MiscTables.SetMode(addon.db.ui, addon.MiscTables.DEFAULT_MODE)
                    addon.UI.SelectTab("recipes")
                end
                -- the grouped settings page builds with every section and opens without an error
                do
                    -- with Auctionator loaded, so its section is built too
                    Auctionator = { API = { v1 = { CreateShoppingList = function() end } } }
                    local okP, errP = pcall(addon.Alerts.OpenOptions)
                    Auctionator = nil
                    harness.truthy(okP, "the settings page failed: " .. tostring(errP))
                    harness.truthy(pcall(addon.SlashCommands.options), "/ps options failed")
                    addon.UI.SetMinimapButtonShown(false)
                    harness.equal(addon.UI.MinimapButtonShown(), false); harness.equal(addon.db.ui.minimapIcon.hide, true)
                    addon.UI.SetMinimapButtonShown(true)
                    harness.equal(addon.UI.MinimapButtonShown(), true)
                end
                harness.truthy(addon.Events.ScanItems, "item scan hook missing")
                -- my own changes are announced coalesced, never with an immediate forced HELLO each
                do
                    local hellos = {}
                    local savedSoon, savedNow = addon.Communication.RequestHelloSoon, addon.Communication.RequestHello
                    addon.Communication.RequestHelloSoon = function() hellos[#hellos + 1] = "soon" end
                    addon.Communication.RequestHello = function() hellos[#hellos + 1] = "now" end
                    for _, eventName in ipairs({ "LOCAL_CHANGED", "OFFERS_CHANGED", "ACCESS_CHANGED", "FEEDBACK_CHANGED" }) do addon.Events.Fire(eventName) end
                    addon.Communication.RequestHelloSoon, addon.Communication.RequestHello = savedSoon, savedNow
                    harness.equal(table.concat(hellos, ","), "soon,soon,soon,soon")
                end
                harness.truthy(addon.Names.environment.spellName, "Api did not wire Names.env.spellName")
            end
        end)
        for k in pairs(globals) do _G[k] = saved[k] end
        if not ok then error(err, 0) end
    end,

    -- ProfessionShare-Dev.toc is GENERATED by tools/pipeline/deploy.py from ProfessionShare.toc and is not versioned. It goes stale as soon
    -- as the live TOC gains a file, and the dev client then dies with "attempt to index local 'Guard' (a nil value)".
    ["load: the generated ProfessionShare-Dev.toc (when present) lists the same files, in the same order, as ProfessionShare.toc"] = function(harness)
        local f = io.open("ProfessionShare-Dev.toc", "rb")
        if not f then return end   -- not generated on this machine (CI): nothing to compare
        f:close()
        local live, dev = tocFiles("ProfessionShare.toc"), tocFiles("ProfessionShare-Dev.toc")
        local inDev, inLive, missing, extra = {}, {}, {}, {}
        for _, x in ipairs(dev) do inDev[x] = true end
        for _, x in ipairs(live) do inLive[x] = true; if not inDev[x] then missing[#missing + 1] = x end end
        for _, x in ipairs(dev) do if not inLive[x] then extra[#extra + 1] = x end end
        local why = "ProfessionShare-Dev.toc is stale (missing: " .. table.concat(missing, ", ") .. "; extra: " .. table.concat(extra, ", ") ..
            "). Regenerate it: python tools/pipeline/deploy.py professionshare, then restart the game"
        harness.equal(#missing + #extra, 0, why)
        harness.equal(table.concat(dev, "\n"), table.concat(live, "\n"), "ProfessionShare-Dev.toc loads the files in a different order")
        local liveVersion = slurp("ProfessionShare.toc"):match("## Version:%s*(%S+)")
        harness.equal(slurp("ProfessionShare-Dev.toc"):match("## Version:%s*(%S+)"), liveVersion .. "-dev", "dev TOC version is stale: run python tools/pipeline/deploy.py professionshare")
    end,

    -- a TOC that misses a file must produce ONE plain message instead of a chain of nil-index errors
    ["load: Events names the missing modules and the fix when a TOC lacks a file"] = function(harness)
        local saved, said = {}, {}
        local globals = { CreateFrame = function() return stub() end, UIParent = stub(), Minimap = stub(), GameTooltip = stub(),
            C_Timer = stub(), C_ChatInfo = stub(), UISpecialFrames = {}, SlashCmdList = {}, RAID_CLASS_COLORS = {},
            print = function(...) said[#said + 1] = table.concat({ ... }, " ") end }
        for k, v in pairs(globals) do saved[k] = _G[k]; _G[k] = v end
        local addon = {}
        for _, file in ipairs(tocFiles("ProfessionShare.toc")) do
            if not file:match("^Libs/") and file ~= "Core/Net/Guard.lua" then   -- the stale dev TOC
                local chunk = assert(loadfile(file), file)
                pcall(chunk, "ProfessionShare-Dev", addon)                          -- Communication.lua fails here, later files must still load
            end
        end
        for k in pairs(globals) do _G[k] = saved[k] end
        local text = table.concat(said, "\n")
        harness.truthy(text:find("Guard", 1, true), "no message naming the missing module: " .. text)
        harness.truthy(text:find("deploy.py", 1, true), "no message naming the fix: " .. text)
    end,

    -- A helper removed from a file but still called in it compiles fine and only fails in the game ("attempt to call a nil
    -- value": Window.lua's setButtonLabel). The stubbed load test cannot see it (stub widgets answer every
    -- method), so read the bytecode instead: every lowercase global a file reads must be a known Lua/WoW function.
    ["load: no file reads an unknown lowercase global (a removed local helper)"] = function(harness)
        local known = {}
        for name in ([[type pairs ipairs tostring tonumber select pcall xpcall error assert setmetatable getmetatable unpack print
            next rawget rawset math string table os debug date time tinsert wipe debugstack geterrorhandler loadstring strtrim
            debugprofilestop hooksecurefunc]]):gmatch("%S+") do known[name] = true end
        local unknown = {}
        for _, file in ipairs(tocFiles("ProfessionShare.toc")) do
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
}
