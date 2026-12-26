local addonName, addon = ...

-- Internal pub/sub + WoW event wiring. Scans are debounced; the guild gets a HELLO when my data changes.
-- Internal events: DATA_CHANGED(kind), LOCAL_CHANGED, OFFERS_CHANGED, ACCESS_CHANGED, REPUTATION_CHANGED, QUEST_ITEMS_CHANGED, COOLDOWNS_CHANGED, FEEDBACK_CHANGED, QUESTS_CHANGED, WINDOW_OPENED, TRADESKILL(isOpen), ITEM_INFO, SPELL_INFO.
-- Every handler runs protected: an error in one handler is logged (Log.Exception, with stack) and the others still run.
---@class EventsModule
local Events = {}
addon.Events = Events

-- Events.lua loads after every module it depends on. If one is missing, the TOC in use is out of date: typically the
-- generated ProfessionShare-Dev.toc after a new file was added to ProfessionShare.toc (tools/pipeline/deploy.py regenerates it). Without
-- this the player only sees a chain of "attempt to index a nil value" errors from the files that needed the module.
do
    local missingModules = {}
    for _, moduleName in ipairs({ "Utility", "Log", "Locale", "Store", "Names", "Api", "Scanner", "Codec", "Guard", "Orders",
        "Offers", "Access", "FactionHints", "Reputation", "CraftCooldowns", "RecipeCheck", "RecipeDrops", "Sync", "Model", "Communication", "Trace", "Diagnostics" }) do
        if not addon[moduleName] then missingModules[#missingModules + 1] = moduleName end
    end
    if #missingModules > 0 then
        addon.Print("not loaded: " .. table.concat(missingModules, ", ") .. ". The TOC is out of date. Dev build: run python tools/pipeline/deploy.py professionshare (it regenerates ProfessionShare-Dev.toc), then restart the game (/reload does not re-read the TOC).")
    end
end

-- the bus itself is a LibGuildSync-1.0 Events instance (LibGuildSync/Events.lua): On(name, handler), Fire(name, ...)
do
    local bus = LibStub("LibGuildSync-1.0").Events.New(addon.Log)
    Events.On, Events.Fire = bus.On, bus.Fire
end

-- /ps clean: deletes everything cached locally (guild characters, recipes, orders, offers, learned names, item texts,
-- the log and the trace).
-- Two steps because it cannot be undone; your own data comes back when your professions are scanned again and
-- online guild members are asked to send theirs.
addon.SlashCommands.clean = function(arguments)
    local confirmationWord = (arguments or ""):match("^%s*(%S*)")
    if not addon.db then return end
    if confirmationWord ~= "confirm" then
        local counts = addon.Store.Counts()
        addon.Print(("clean would delete %d characters (%d recipes), %d catalog entries, %d orders, %d offered items. Type %s clean confirm to do it."):format(
            counts.chars, counts.recipes, counts.catalog, counts.orders, counts.offers, addon.SLASH_COMMANDS[1]))
        return
    end
    local removed = addon.Store.Clean()
    addon.Log.Information("events.clean", "local data was deleted by /ps clean confirm",
        { chars = removed.chars, catalog = removed.catalog, orders = removed.orders, offers = removed.offers })
    addon.Locale.version = addon.Locale.version + 1          -- invalidates the name caches
    Events.Fire("DATA_CHANGED", "chars")
    addon.Communication.RequestHello(true, true)              -- ask online guild members to introduce themselves, then pull their data
    addon.Print(("cleaned: removed %d characters, %d catalog entries, %d orders, %d offered items. Click your profession icons in the window to scan them again."):format(
        removed.chars, removed.catalog, removed.orders, removed.offers))
    Events.ScanItems(1.0)                                     -- my own items are read again right away
end

local professionScanPending = false
---@param delaySeconds? number
local function scheduleProfessionScan(delaySeconds)
    if professionScanPending then return end
    professionScanPending = true
    C_Timer.After(delaySeconds or 1.0, function()
        professionScanPending = false
        local ok, changed = addon.Log.Protected("events.professionScan", "the profession scan failed", addon.Scanner.Refresh,
            addon.Utility.Now())
        if not ok then return end
        addon.Log.Debug("events.professionScan", changed and "my record changed" or "my record is unchanged",
            { scanned = addon.Scanner.lastScanSummary })
        if changed then
            Events.Fire("LOCAL_CHANGED")
        end
        Events.Fire("DATA_CHANGED", "chars")   -- also when unchanged: the profession buttons' counters must stay current
    end)
end

-- Recipe items: bags are read at any time, bank/mail/guild bank/auctions only while their window is open
-- (Api.open); a location that cannot be read keeps its last known state. A changed record is announced with a HELLO.
local itemScanPending = false
---@param delaySeconds? number
local function scheduleItemScan(delaySeconds)
    if itemScanPending then return end
    itemScanPending = true
    C_Timer.After(delaySeconds or 1.5, function()
        itemScanPending = false
        local myName = addon.Utility.Me()
        if not myName then return end
        local ok, scans = addon.Log.Protected("events.itemScan", "the recipe item scan failed", addon.Api.ScanItems)
        if not ok then return end
        local changed = addon.Offers.Update(myName, scans, addon.Utility.Now())
        addon.Log.Debug("events.itemScan", changed and "my offers changed" or "my offers are unchanged",
            { recipeItems = addon.Api.scanStatistics.recipes })
        if changed then Events.Fire("OFFERS_CHANGED") end
        Events.Fire("DATA_CHANGED", "offers-local")
        -- keys and attunements ride on the same debounced scan (the same bag events); a change is rare
        local accessScanned, accessScan = addon.Log.Protected("events.accessScan", "the key and attunement scan failed",
            addon.Api.ScanAccess)
        if accessScanned and addon.Access.Update(myName, accessScan, addon.Utility.Now()) then
            addon.Log.Information("events.accessScan", "my keys or attunements changed", { keys = addon.Api.accessStatistics.keys })
            Events.Fire("ACCESS_CHANGED")
            Events.Fire("DATA_CHANGED", "access-local")
        end
        -- quest line items as well (tracking switch): the record only gets a new rev when a count changed, so looting stays quiet
        if not addon.Privacy.Tracking(addon.db and addon.db.ui) then return end
        local questItemsScanned, questItemScan = addon.Log.Protected("events.questItemScan", "the quest item scan failed",
            addon.Api.ScanQuestItems)
        if questItemsScanned and addon.QuestItems.Update(myName, questItemScan, addon.Utility.Now()) then
            Events.Fire("QUEST_ITEMS_CHANGED")
            Events.Fire("DATA_CHANGED", "qitems-local")
        end
    end)
end
Events.ScanItems = scheduleItemScan

-- Faction standings: read after UPDATE_FACTION (it fires for every reputation gain, so the scan is debounced) and at
-- login. A progress-only change that Reputation.Update holds back is read again when it may be shared.
local reputationScanPending, reputationRetryPending = false, false
---@param delaySeconds? number
local function scheduleReputationScan(delaySeconds)
    if reputationScanPending then return end
    reputationScanPending = true
    C_Timer.After(delaySeconds or 5, function()
        reputationScanPending = false
        local myName = addon.Utility.Me()
        if not myName then return end
        local ok, scan = addon.Log.Protected("events.reputationScan", "the reputation scan failed", addon.Api.ScanReputation)
        if not ok or not scan then return end
        local changed, retryAfter = addon.Reputation.Update(myName, scan, addon.Utility.Now())
        if changed then
            addon.Log.Debug("events.reputationScan", "my faction standings changed", { met = addon.Api.reputationStatistics.met })
            Events.Fire("REPUTATION_CHANGED")
            Events.Fire("DATA_CHANGED", "rep-local")
        elseif retryAfter and not reputationRetryPending then
            reputationRetryPending = true
            C_Timer.After(retryAfter + 1, function()
                reputationRetryPending = false
                scheduleReputationScan(0.1)
            end)
        end
    end)
end
Events.ScanReputation = scheduleReputationScan

-- Craft cooldowns: read from the game whenever it may have changed (login, cooldown updates, the profession window, a cast
-- of a timegated craft). A reading the game does not answer keeps the stored value (CraftCooldowns.Update).
-- castGroupKey: a group whose spell was just cast; when the game reports no cooldown for it, the fallback is used.
local cooldownReadPending, pendingCastGroups = false, {}
---@param delaySeconds? number
---@param castGroupKey? string
local function scheduleCooldownRead(delaySeconds, castGroupKey)
    if castGroupKey then pendingCastGroups[castGroupKey] = true end
    if cooldownReadPending then return end
    cooldownReadPending = true
    C_Timer.After(delaySeconds or 2, function()
        cooldownReadPending = false
        local castGroups = pendingCastGroups
        pendingCastGroups = {}
        local myName = addon.Utility.Me()
        if not myName then return end
        local ok, known, readings = addon.Log.Protected("events.cooldownRead", "the craft cooldown read failed",
            addon.Api.ReadCraftCooldowns)
        if not ok then return end
        for groupKey in pairs(castGroups) do
            local group = addon.CraftCooldowns.Group(groupKey)
            local reading = readings[groupKey]
            if group and not (reading and reading.remaining > 0) then
                known[groupKey] = true
                readings[groupKey] = { remaining = group.fallback, source = "cast" }
                addon.Log.Information("events.cooldownRead", "a timegated craft was cast but the game reports no cooldown; the fallback is used",
                    { group = groupKey, seconds = group.fallback })
            end
        end
        if addon.CraftCooldowns.Update(myName, known, readings, addon.Utility.Now()) then
            addon.Log.Debug("events.cooldownRead", "my craft cooldowns changed")
            Events.Fire("COOLDOWNS_CHANGED")
            Events.Fire("DATA_CHANGED", "cds-local")
        end
    end)
end
Events.ReadCooldowns = scheduleCooldownRead

-- My own changes are announced coalesced (at most one HELLO per Channel.HELLO_INTERVAL_SECONDS): while crafting, every
-- skill-up changes my record, and each announcement makes every online member pull the whole record again.
Events.On("LOCAL_CHANGED", function() addon.Communication.RequestHelloSoon() end)
Events.On("OFFERS_CHANGED", function() addon.Communication.RequestHelloSoon() end)
Events.On("ACCESS_CHANGED", function() addon.Communication.RequestHelloSoon() end)
Events.On("REPUTATION_CHANGED", function() addon.Communication.RequestHelloSoon() end)
Events.On("QUEST_ITEMS_CHANGED", function() addon.Communication.RequestHelloSoon() end)
Events.On("COOLDOWNS_CHANGED", function() addon.Communication.RequestHelloSoon() end)
Events.On("FEEDBACK_CHANGED", function() addon.Communication.RequestHelloSoon() end)
-- a record from a peer arrived: drop MY dibs on items that are gone (the new record may have removed them)
Events.On("DATA_CHANGED", function(kind)
    if kind ~= "offers" or not addon.db or addon.db.readonly then return end
    local myName = addon.Store.db.me
    if myName and addon.Offers.Maintain(myName, addon.Utility.Now()) then
        Events.Fire("OFFERS_CHANGED")
        Events.Fire("DATA_CHANGED", "offers-local")
    end
    addon.Offers.PruneHidden()
end)
Events.On("WINDOW_OPENED", function() addon.Communication.RequestHello(false, false) end)

local eventFrame = CreateFrame("Frame")
-- unknown events on this client must not break loading
---@param gameEvent string
local function registerGameEvent(gameEvent)
    local ok = pcall(eventFrame.RegisterEvent, eventFrame, gameEvent)
    if not ok then addon.Log.Debug("events.register", "this client does not know a game event", { event = gameEvent }) end
end

---@type table<string, function> handlers of game events, by event name
local onGameEvent = {}

function onGameEvent.ADDON_LOADED(loadedAddonName)
    if loadedAddonName ~= addonName then return end
    -- status "newer": Init hands back the ORIGINAL table, so assigning it keeps the newer data on disk untouched while this
    -- session runs on a throwaway database (docs/protocol.md "Stored data")
    local savedVariables, status = addon.Store.Init(_G[addon.SAVED_VARIABLES_NAME])
    _G[addon.SAVED_VARIABLES_NAME] = savedVariables
    addon.dbStatus = status
    addon.Locale.SetInterfaceLanguage(addon.db.ui.locale)   -- /ps locale <code> override for testing translations; nil = game client language
    addon.orders = addon.Orders.New(addon.Utility.Now, addon.db.orders)
    addon.boxJobs = addon.BoxJobs.New(addon.Utility.Now, addon.db.boxJobs)
    if addon.IS_DEVELOPMENT_BUILD and addon.DevProbe then addon.DevProbe.RestoreFakeMembers() end   -- fake members stay through the prune
    addon.Communication.Init()
    addon.Log.Information("events.load", "addon loaded", { version = addon.VERSION, build = addon.BUILD, store = status })
end

function onGameEvent.PLAYER_LOGIN()
    addon.Store.db.me = addon.Api.GetPlayerInformation().name
    addon.Store.CanonicalizeStoredNames()     -- names stored by older builds (or under another realm spelling) get their canonical key
    addon.Communication.canonicalNameVersion = addon.Utility.realmAliasVersion
    -- guild data other members sent is kept across updates; it is dropped only when Store.PEER_DATA_EPOCH changed
    local baseVersion = (addon.BASE_VERSION:gsub("%-dev$", ""))
    if not addon.db.readonly then
        local removed = addon.Store.ApplyPeerDataEpoch(addon.Store.db.me)
        if removed and (removed.chars + removed.offers + removed.catalog) > 0 then
            addon.Log.Information("events.versionReset", "a new version dropped guild data; it is fetched again",
                { fromVersion = addon.db.version, toVersion = baseVersion, chars = removed.chars, offers = removed.offers,
                  catalog = removed.catalog })
            C_Timer.After(5, function()
                addon.Print((addon.Text["version %s: guild data is fetched again (your own recipes and orders are kept)"]):format(baseVersion))
            end)
        end
        if addon.db.version ~= baseVersion then
            addon.db.version = baseVersion
            addon.Locale.version = addon.Locale.version + 1   -- invalidates the name caches
        end
    end
    addon.Communication.ready = true   -- the current character is known now; Communication.Start refuses to run before this
    addon.Communication.Start()
    if addon.dbStatus == "newer" then
        C_Timer.After(5, function()   -- after the chat frame is up
            addon.Print(addon.Text["Saved data was written by a newer ProfessionShare and is left untouched. Nothing is saved this session. Please update the addon."])
        end)
    end
    C_Timer.After(3, function()
        -- the realm part comes from GetNormalizedRealmName, which can be empty very early at login: build the name again
        local myName = addon.Api.GetPlayerInformation().name
        if myName and myName ~= addon.Store.db.me then
            addon.Trace.System("warn", "identity changed after login", tostring(addon.Store.db.me) .. " -> " .. myName)
            addon.Log.Warning("events.login", "my name changed after login (the realm was not known yet)",
                { before = addon.Store.db.me, after = myName })
            addon.Store.db.me = myName
            addon.Communication.canonicalNameVersion = nil
            addon.Communication.CanonicalizeStoredNames()
        end
        local booksReset = addon.Scanner.ResetBooksOnce(addon.Utility.Now())
        local changed = addon.Scanner.Refresh(addon.Utility.Now()) or booksReset
        local unreadBooks = addon.Scanner.UnreadBooks()
        if #unreadBooks > 0 then   -- at every login until each one was opened
            addon.Print((addon.Text["a bug could mix other players' recipes into yours, so your recipe lists were reset once. Please open each of these professions: %s"]):format(
                table.concat(unreadBooks, ", ")))
        end
        if booksReset then
            addon.Log.Information("events.booksReset", "my recipe lists were reset once", { unread = table.concat(unreadBooks, ", ") })
        end
        addon.Communication.Start()
        scheduleItemScan(0.5)
        scheduleReputationScan(1.0)
        scheduleCooldownRead(2.0)
        -- if no cooldown update came by now, "ready" readings are believed anyway (nothing was cooling)
        C_Timer.After(20, function()
            addon.Api.cooldownState.trusted = true
            scheduleCooldownRead(0.1)
        end)
        addon.Communication.RequestHello(true, true)  -- isLogin = true: online peers answer with their own HELLO
        if changed then Events.Fire("DATA_CHANGED", "chars") end
    end)
end

function onGameEvent.CHAT_MSG_ADDON(prefix, text, channel, sender)
    addon.Communication.OnAddonMessage(prefix, text, channel, sender)
end

function onGameEvent.GUILD_ROSTER_UPDATE()
    addon.Communication.Start()
    if addon.Communication.active then addon.Communication.PruneRoster() end
end

function onGameEvent.PLAYER_GUILD_UPDATE() addon.Communication.Start() end
function onGameEvent.PLAYER_LEVEL_UP() scheduleProfessionScan(2) end
-- My last successful cast; a profession window that opens right after it was opened by that spell. The pair is noted in
-- db.windowSpells and sent in the HELLO (ProfessionSpells), so the developer learns the window spells of every
-- profession without asking anyone.
local WINDOW_SPELL_SECONDS = 2   -- a window opening later than this after the cast was not opened by it
local lastPlayerCast = nil

-- Reads which profession window is open (after the window has loaded) and notes the spell that opened it.
---@param spellID integer
local function noteWindowSpell(spellID)
    C_Timer.After(1.5, function()
        local openProfession = addon.Api.GetOpenProfession()
        if not (openProfession and openProfession.id and addon.db) then return end
        if addon.ProfessionSpells.Note(addon.db.windowSpells, openProfession.id, spellID) then
            addon.Log.Information("events.windowSpell", "a spell that opens a profession window was learned",
                { skillLine = openProfession.id, spellID = spellID, profession = openProfession.name })
            addon.Communication.RequestHelloSoon()
        end
    end)
end

function onGameEvent.TRADE_SKILL_SHOW()
    -- a profession window really opened (after a click on a profession button)
    addon.Log.Debug("events.tradeSkill", "a profession window opened")
    if lastPlayerCast and GetTime and GetTime() - lastPlayerCast.at <= WINDOW_SPELL_SECONDS then
        addon.Log.Protected("events.windowSpell", "noting the window spell failed", noteWindowSpell, lastPlayerCast.spellID)
    end
    lastPlayerCast = nil
    addon.Api.open.tradeskill = true
    scheduleProfessionScan(1.5)
    scheduleCooldownRead(1.5)
    Events.Fire("TRADESKILL", true)   -- Orders tab: select a pending recipe, switch the Craft button
end
function onGameEvent.TRADE_SKILL_CLOSE()
    addon.Api.open.tradeskill = false
    Events.Fire("TRADESKILL", false)
end

-- The game's red error text (e.g. "no target", "action blocked") for 6 s after a click on a profession button, so a
-- button that opens nothing can be explained from the log.
function onGameEvent.UI_ERROR_MESSAGE(...)
    if not addon.UI.RecentBarClick() then return end
    local errorText
    for argumentIndex = 1, select("#", ...) do
        local argument = select(argumentIndex, ...)
        if type(argument) == "string" then errorText = argument end
    end
    addon.Log.Warning("events.uiError", "the game showed an error right after a profession button click", { text = errorText })
end
function onGameEvent.TRADE_SKILL_LIST_UPDATE() scheduleProfessionScan(1.0) end
function onGameEvent.TRADE_SKILL_DATA_SOURCE_CHANGED() scheduleProfessionScan(1.0) end
function onGameEvent.SKILL_LINES_CHANGED() scheduleProfessionScan(2.0) end
function onGameEvent.NEW_RECIPE_LEARNED() scheduleProfessionScan(1.5) end   -- keeps the cache current without reopening the window
function onGameEvent.GET_ITEM_INFO_RECEIVED(itemID) Events.Fire("ITEM_INFO", itemID) end
-- quest state and quest names for the Quests tab (QUEST_DATA_LOAD_RESULT: a quest's data arrived on request)
function onGameEvent.QUEST_LOG_UPDATE() Events.Fire("QUESTS_CHANGED") end
-- a quest frame page of a quest line quest: what the game shows is recorded for the check against the data
---@param kind "detail"|"progress"|"complete"
local function recordQuestScreen(kind)
    if not addon.db or addon.db.readonly or not addon.Privacy.Tracking(addon.db.ui) then return end
    local screen = addon.Api.QuestScreen(kind)
    if screen and addon.QuestCheck.Record(screen, addon.Utility.Now()) then
        addon.Log.Debug("events.questScreen", "a quest screen was recorded", { questID = screen.questID, kind = kind })
        Events.Fire("QUESTS_CHANGED")
    end
end
function onGameEvent.QUEST_DETAIL() addon.Log.Protected("events.questScreen", "reading the quest screen failed", recordQuestScreen, "detail") end
function onGameEvent.QUEST_PROGRESS() addon.Log.Protected("events.questScreen", "reading the quest screen failed", recordQuestScreen, "progress") end
function onGameEvent.QUEST_COMPLETE() addon.Log.Protected("events.questScreen", "reading the quest screen failed", recordQuestScreen, "complete") end
function onGameEvent.QUEST_DATA_LOAD_RESULT() Events.Fire("QUESTS_CHANGED") end
-- a spell the client loaded on request (enchant effect texts)
function onGameEvent.SPELL_DATA_LOAD_RESULT(_, success) if success ~= false then Events.Fire("SPELL_INFO") end end
-- the game blocked one of our calls (protected action in combat, taint): recorded so /ps export shows what and where
local function logBlockedAction(kind)
    return function(blockedAddonName, blockedFunction)
        if blockedAddonName ~= addonName then return end
        addon.Log.Warning("events.blocked", "the game blocked an action of this addon",
            { kind = kind, call = tostring(blockedFunction), inCombat = addon.Api.InCombat() })
    end
end
onGameEvent.ADDON_ACTION_BLOCKED = logBlockedAction("blocked")
onGameEvent.ADDON_ACTION_FORBIDDEN = logBlockedAction("forbidden")

-- recipe item locations (events that do not exist on this client are skipped by registerGameEvent)
function onGameEvent.BAG_UPDATE_DELAYED()
    scheduleItemScan(1.5)
    if addon.LockboxPanel and addon.Api.open.mail then addon.LockboxPanel.Refresh() end
end
---@param location "bank"|"mail"|"gbank"|"auction"
---@param isOpen boolean
---@return function
local function windowOpenedOrClosed(location, isOpen)
    return function()
        addon.Api.open[location] = isOpen
        addon.Log.Debug("events.window", isOpen and "a storage window opened" or "a storage window closed", { location = location })
        if isOpen then scheduleItemScan(1.0) end
    end
end
onGameEvent.BANKFRAME_OPENED, onGameEvent.BANKFRAME_CLOSED = windowOpenedOrClosed("bank", true), windowOpenedOrClosed("bank", false)
onGameEvent.MAIL_SHOW, onGameEvent.MAIL_CLOSED = windowOpenedOrClosed("mail", true), windowOpenedOrClosed("mail", false)
onGameEvent.GUILDBANKFRAME_OPENED, onGameEvent.GUILDBANKFRAME_CLOSED = windowOpenedOrClosed("gbank", true), windowOpenedOrClosed("gbank", false)
onGameEvent.AUCTION_HOUSE_SHOW, onGameEvent.AUCTION_HOUSE_CLOSED = windowOpenedOrClosed("auction", true), windowOpenedOrClosed("auction", false)
-- an Auctionator buy list exported away from the auction house is searched as soon as the auction house opens
local auctionWindowOpened = onGameEvent.AUCTION_HOUSE_SHOW
function onGameEvent.AUCTION_HOUSE_SHOW(...)
    auctionWindowOpened(...)
    local Bridge = addon.AuctionatorBridge
    if not Bridge or not Bridge.HasPendingSearch() or not (C_Timer and C_Timer.After) then return end
    Bridge.RunPendingSearch(C_Timer.After, function(ok, errorText, itemCount)
        local Text, Format = addon.Text, addon.Locale.Format
        if ok then
            addon.Print(Format(Text["Searching {n} items of your buy list in Auctionator's Shopping tab."], { n = itemCount }))
        else
            addon.Print(Format(Text["The Auctionator search did not start: {error}"], { error = addon.Utility.Escape(tostring(errorText)) }))
        end
        addon.Log.Information("events.buylist", "the waiting Auctionator search ran", { ok = ok, failure = errorText, items = itemCount })
    end)
end
-- the collected Auctionator buy list starts fresh once the auction house closes after its search ran
local auctionWindowClosed = onGameEvent.AUCTION_HOUSE_CLOSED
function onGameEvent.AUCTION_HOUSE_CLOSED(...)
    auctionWindowClosed(...)
    local Bridge = addon.AuctionatorBridge
    if Bridge and Bridge.TakeSearchedThisVisit() and addon.UI and addon.UI.ClearBuyCollection then addon.UI.ClearBuyCollection() end
end

-- the mail queue (Core/Game/MailSender.lua) fills the Send Mail form while a mailbox is open
local mailboxOpened, mailboxClosed = onGameEvent.MAIL_SHOW, onGameEvent.MAIL_CLOSED
function onGameEvent.MAIL_SHOW(...)
    mailboxOpened(...)
    if addon.MailSender then addon.MailSender.OnMailShow() end
    if addon.MailReceiver then addon.MailReceiver.OnMailShow() end
    if addon.BoxUnlocker then addon.BoxUnlocker.OnMailShow() end
end
function onGameEvent.MAIL_CLOSED(...)
    mailboxClosed(...)
    if addon.MailSender then addon.MailSender.OnMailClosed() end
    if addon.MailReceiver then addon.MailReceiver.OnMailClosed() end
end
if addon.MailReceiver then addon.MailReceiver.Register() end
if addon.MailSender then
    addon.MailSender.Register(function(gameEvent, handler) onGameEvent[gameEvent] = handler end)
end
function onGameEvent.PLAYERBANKSLOTS_CHANGED() scheduleItemScan(1.5) end
function onGameEvent.PLAYERBANKBAGSLOTS_CHANGED() scheduleItemScan(1.5) end
function onGameEvent.PLAYERREAGENTBANKSLOTS_CHANGED() scheduleItemScan(1.5) end
function onGameEvent.MAIL_INBOX_UPDATE()
    scheduleItemScan(1.5)
    if addon.MailReceiver then addon.MailReceiver.Scan() end
end
function onGameEvent.GUILDBANKBAGSLOTS_CHANGED() scheduleItemScan(1.5) end
function onGameEvent.AUCTION_OWNED_LIST_UPDATE() scheduleItemScan(1.5) end
function onGameEvent.OWNED_AUCTIONS_UPDATED() scheduleItemScan(1.5) end
function onGameEvent.UPDATE_FACTION() scheduleReputationScan(5) end
-- the first cooldown update after login means the client's cooldown data has arrived; it also fires when one starts
function onGameEvent.SPELL_UPDATE_COOLDOWN()
    addon.Api.cooldownState.trusted = true
    scheduleCooldownRead(2)
end
function onGameEvent.BAG_UPDATE_COOLDOWN() scheduleCooldownRead(2) end
function onGameEvent.UNIT_SPELLCAST_SUCCEEDED(unit, _, spellID)
    if unit ~= "player" then return end
    if type(spellID) == "number" and GetTime then lastPlayerCast = { spellID = spellID, at = GetTime() } end
    if addon.BoxUnlocker then addon.BoxUnlocker.OnSpellCast(unit, nil, spellID) end
    local group = addon.CraftCooldowns.GroupOfCast(spellID)
    if group then
        addon.Log.Information("events.cooldownCast", "a timegated craft was cast", { group = group.key, spellID = spellID })
        scheduleCooldownRead(1.5, group.key)
    end
end
-- a quest was handed in: the Quests tab redraws, and the attunement scan runs (the completed-quest flag is set a moment
-- later)
function onGameEvent.QUEST_TURNED_IN()
    Events.Fire("QUESTS_CHANGED")
    scheduleItemScan(3)
end

-- /ps spellids: the spells that opened my profession windows, and on the developer's client what guild members reported,
-- compared with the static table (ProfessionSpells.WINDOW). Plain English: a developer report, not localized.
addon.SlashCommands.spellids = function()
    local database = addon.db or {}
    addon.Print("window spells I noted: " .. tostring(addon.ProfessionSpells.Encode(database.windowSpells) or "none yet (open a profession window)"))
    local rows = addon.ProfessionSpells.ReportRows(database.windowSpellReports)
    if #rows == 0 then addon.Print("no reports from guild members yet") return end
    local verdicts = { same = "in the table", other = "|cffff5555the table has another id|r", new = "|cff33ff99not in the table|r" }
    for _, row in ipairs(rows) do
        addon.Print(("  %s (skill line %d): spell %d, %d members, %s"):format(addon.Names.Profession(row.skillLine),
            row.skillLine, row.spellID, row.reporters, verdicts[row.static]))
    end
end

-- /ps books [send|clear]: my own profession books as the guild sees them. send = guild members fetch them again;
-- clear = my recipe lists are emptied for me and the guild, then read again from each profession window I open.
-- Only the current character's record is touched.
addon.SlashCommands.books = function(arguments)
    local command = addon.SLASH_COMMANDS[1] .. " books"
    local action = (arguments or ""):match("^%s*(%S*)"):lower()
    if action == "send" or action == "clear" then
        if not addon.Scanner.RenewMyRecord(addon.Utility.Now(), action == "clear") then
            addon.Print("no professions stored for this character yet")
            return
        end
        addon.Log.Information("events.books", "my profession books were renewed", { action = action })
        Events.Fire("LOCAL_CHANGED")
        Events.Fire("DATA_CHANGED", "chars")
        if action == "clear" then
            addon.Print("your recipe lists are cleared, for the guild too. Now open each of your profession windows once to read them again.")
            scheduleProfessionScan(0.5)   -- a window of mine that is open right now is read at once
        else
            addon.Print("your profession books are sent to the guild again")
        end
        return
    end
    local myRecord = addon.Store.GetCharacter(addon.Store.db.me or "")
    if not myRecord then addon.Print("no professions stored for this character yet") return end
    addon.Print("your profession books as the guild sees them:")
    for _, professionKey in ipairs(addon.Utility.SortedKeys(myRecord.professions)) do
        local profession = myRecord.professions[professionKey]
        addon.Print(("  %s %d/%d, %d recipes"):format(professionKey, profession.rank or 0, profession.max or 0,
            addon.Utility.Count(profession.recipes)))
    end
    addon.Print(("wrong recipes? %s clear empties them, then open each profession once. %s send sends them again."):format(command, command))
end

-- /ps offers [scan]: what the item scan can see on this client and what my offers record holds (also the in-game probe)
addon.SlashCommands.offers = function(arguments)
    local Api = addon.Api
    if (arguments or ""):match("^%s*scan") then
        local ok, scans = addon.Log.Protected("events.offersCommand", "the recipe item scan failed", Api.ScanItems)
        if not ok then addon.Print("scan failed: " .. tostring(scans)) return end
        local changed = addon.Offers.Update(addon.Utility.Me(), scans, addon.Utility.Now())
        if changed then Events.Fire("OFFERS_CHANGED") end
        Events.Fire("DATA_CHANGED", "offers-local")
        addon.Print("scan: " .. (changed and "updated" or "unchanged"))
    end
    local function yesOrNo(value) return value and "yes" or "NO" end
    addon.Print(("APIs: C_Container %s, legacy container %s, item class %s, mail %s, guild bank %s, auction (modern/classic) %s/%s"):format(
        yesOrNo(C_Container and C_Container.GetContainerItemInfo), yesOrNo(GetContainerItemInfo),
        yesOrNo((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant), yesOrNo(GetInboxItem and GetInboxNumItems),
        yesOrNo(GetGuildBankItemLink), yesOrNo(C_AuctionHouse and C_AuctionHouse.GetNumOwnedAuctions), yesOrNo(GetNumAuctionItems)))
    local openWindows = Api.open
    addon.Print(("windows open: bank %s, mail %s, guild bank %s, auction %s"):format(tostring(openWindows.bank),
        tostring(openWindows.mail), tostring(openWindows.gbank), tostring(openWindows.auction)))
    local statistics = Api.scanStatistics
    addon.Print(("last scan: %d items seen, %d recipes (%d bound, not offered), %d with unknown class"):format(statistics.items,
        statistics.recipes, statistics.bound, statistics.unknownClass))
    local myOffers = addon.Offers.Get(addon.Store.db.me or "")
    if not myOffers then addon.Print("no offers record yet (no tradeable recipe item found)") return end
    local itemTextsByLocation = {}
    for itemID, countByLocation in pairs(myOffers.items) do
        for location, itemCount in pairs(countByLocation) do
            itemTextsByLocation[location] = itemTextsByLocation[location] or {}
            table.insert(itemTextsByLocation[location], ("%s x%d"):format(Api.ItemName(itemID) or ("item:" .. itemID), itemCount))
        end
    end
    for _, location in ipairs(addon.Offers.LOCATION_ORDER) do
        if itemTextsByLocation[location] then addon.Print(("%s: %s"):format(location, table.concat(itemTextsByLocation[location], ", "))) end
    end
    local activeDibs = 0
    for _, dib in pairs(myOffers.dibs) do if dib.on then activeDibs = activeDibs + 1 end end
    addon.Print(("record rev %s, %d active dibs; %d offers known from the guild"):format(tostring(myOffers.rev), activeDibs,
        select(2, addon.Offers.Counts())))
end

-- /ps access [scan]: which keys and attunements the scan sees on this client and what my access record holds (also the
-- in-game probe for the key ring, the quest API and the item and quest ids)
addon.SlashCommands.access = function(arguments)
    local Api, Access = addon.Api, addon.Access
    local myName = addon.Utility.Me()
    local ok, accessScan = addon.Log.Protected("events.accessCommand", "the key and attunement scan failed", Api.ScanAccess)
    if not ok then addon.Print("scan failed: " .. tostring(accessScan)) return end
    if (arguments or ""):match("^%s*scan") and myName then
        local changed = Access.Update(myName, accessScan, addon.Utility.Now())
        if changed then Events.Fire("ACCESS_CHANGED") end
        Events.Fire("DATA_CHANGED", "access-local")
        addon.Print("scan: " .. (changed and "updated" or "unchanged"))
    end
    local statistics = Api.accessStatistics
    addon.Print(("APIs: key ring %s (KEYRING_CONTAINER %s), quest API %s; last scan: %d keys, %d items with unknown class"):format(
        statistics.keyring and "yes" or "NO", tostring(KEYRING_CONTAINER), statistics.questApi and "yes" or "NO", statistics.keys,
        statistics.unknownClass))
    for location, heldKeys in pairs(accessScan.keys) do
        local keyTexts = {}
        for itemID in pairs(heldKeys) do keyTexts[#keyTexts + 1] = ("%s (%d)"):format(Api.ItemName(itemID) or "?", itemID) end
        table.sort(keyTexts)
        addon.Print(("%s: %s"):format(location, #keyTexts > 0 and table.concat(keyTexts, ", ") or "-"))
    end
    for _, attunement in ipairs(Access.ATTUNEMENTS) do
        local questTexts = {}
        for _, questID in ipairs(attunement.quests) do questTexts[#questTexts + 1] = questID .. "=" .. tostring(Api.QuestDone(questID)) end
        local itemText = attunement.item and (" item " .. attunement.item .. "=" .. tostring(Api.ItemCount(attunement.item))) or ""
        addon.Print(("%s: %s (quests %s%s)"):format(Access.InstanceName(attunement.instance) or attunement.key,
            tostring(accessScan.att[attunement.key]), table.concat(questTexts, " "), itemText))
    end
    local myRecord = myName and Access.Get(myName)
    local recordCount, keyCount = Access.Counts()
    addon.Print(("record rev %s; %d access records (%d keys) known from the guild"):format(
        tostring(myRecord and myRecord.rev), recordCount, keyCount))
end

-- /ps lootp: what the client tells about the place of a loot (instance id, map, position) and, with a loot window
-- open, each slot's quality and source; then my observed drops record. The in-game probe for those APIs.
addon.SlashCommands.lootp = function()
    local Api, ItemSources = addon.Api, addon.ItemSources
    local place = Api.LootPlace()
    addon.Print(("place: instance %s (%s), map %s at %s, %s -> key %s"):format(tostring(place.instanceID),
        tostring(place.instanceName), tostring(place.mapID), tostring(place.x), tostring(place.y), ItemSources.PlaceKey(place)))
    for _, slot in ipairs(Api.LootSlots()) do
        addon.Print(("loot slot: %s (%d) quality %s, npc %s, container %s"):format(Api.ItemName(slot.itemID) or "?", slot.itemID,
            tostring(slot.quality), tostring(slot.npcID), tostring(slot.container)))
    end
    local myName = addon.Utility.Me()
    local myRecord = myName and ItemSources.Get(myName)
    local recordCount, itemCount = ItemSources.Counts()
    addon.Print(("my record rev %s with %d items; %d records (%d items) held; tracking: %s, sharing: %s"):format(
        tostring(myRecord and myRecord.rev), myRecord and addon.Utility.Count(myRecord.items) or 0, recordCount, itemCount,
        addon.Privacy.Tracking(addon.db and addon.db.ui) and "on" or "off",
        addon.Privacy.Shares(addon.db and addon.db.ui, "lootp") and "on" or "off"))
    for itemID, places in pairs(myRecord and myRecord.items or {}) do
        local placeTexts = {}
        for key, entry in pairs(places) do placeTexts[#placeTexts + 1] = ("%s x%d"):format(key, entry.n) end
        table.sort(placeTexts)
        addon.Print(("  %s (%d): %s"):format(Api.ItemName(itemID) or "?", itemID, table.concat(placeTexts, ", ")))
    end
end

-- /ps qitems [scan]: the quest line items this client counts, my record, and what the client tells about the line's
-- quests (state, quest, zone and giver names); the in-game probe for those APIs
addon.SlashCommands.qitems = function(arguments)
    local Api, QuestItems, QuestLines = addon.Api, addon.QuestItems, addon.QuestLines
    local myName = addon.Utility.Me()
    local ok, scan = addon.Log.Protected("events.questItemsCommand", "the quest item scan failed", Api.ScanQuestItems)
    if not ok then addon.Print("scan failed: " .. tostring(scan)) return end
    local tracking = addon.Privacy.Tracking(addon.db and addon.db.ui)
    if (arguments or ""):match("^%s*scan") and myName and tracking then
        local changed = QuestItems.Update(myName, scan, addon.Utility.Now())
        if changed then Events.Fire("QUEST_ITEMS_CHANGED") end
        Events.Fire("DATA_CHANGED", "qitems-local")
        addon.Print("scan: " .. (changed and "updated" or "unchanged"))
    end
    local statistics = Api.questItemStatistics
    addon.Print(("%d items tracked, %d held in the read places (bank read: %s); tracking: %s, sharing: %s"):format(statistics.tracked,
        statistics.held, statistics.bank and "yes" or "no (open the bank)",
        tracking and "on" or "off",
        addon.Privacy.Shares(addon.db and addon.db.ui, "qitems") and "on" or "off"))
    for _, location in ipairs(QuestItems.LOCATION_ORDER) do
        local itemTexts = {}
        for itemID, count in pairs(scan[location] or {}) do itemTexts[#itemTexts + 1] = ("%s x%d"):format(Api.ItemName(itemID) or ("item:" .. itemID), count) end
        table.sort(itemTexts)
        if scan[location] then addon.Print(("%s: %s"):format(location, #itemTexts > 0 and table.concat(itemTexts, ", ") or "-")) end
    end
    local myRecord = myName and QuestItems.Get(myName)
    local recordCount, itemCount = QuestItems.Counts()
    addon.Print(("record rev %s; %d records (%d items) known from the guild"):format(tostring(myRecord and myRecord.rev), recordCount, itemCount))
    local classToken = Api.PlayerClass()
    local side = QuestLines.SideOf(Api.PlayerFaction())
    for _, line in ipairs(QuestLines.Lines()) do
        local steps = QuestLines.Steps(line.key, classToken, side)
        local first = steps[1] and steps[1].quests[1]
        local firstQuest = first and QuestLines.Quest(first)
        local giver = first and QuestLines.Place(first, "giver")
        addon.Print(("%s: %d steps for %s/%s; first quest %s %s (%s), zone %s, giver %s"):format(line.key, #steps,
            tostring(classToken), tostring(side), tostring(first), tostring(first and Api.QuestName(first)),
            tostring(first and Api.QuestState(first)), tostring(firstQuest and Api.AreaName(firstQuest.zone)),
            tostring(giver and giver.npc and Api.CreatureName(giver.npc))))
    end
end

-- /ps rep [scan]: what the reputation scan sees on this client (also the in-game probe for the API and the faction ids)
addon.SlashCommands.rep = function(arguments)
    local Api, Reputation = addon.Api, addon.Reputation
    local myName = addon.Utility.Me()
    local ok, scan = addon.Log.Protected("events.reputationCommand", "the reputation scan failed", Api.ScanReputation)
    if not ok then addon.Print("scan failed: " .. tostring(scan)) return end
    if (arguments or ""):match("^%s*scan") and myName and scan then
        local changed = Reputation.Update(myName, scan, addon.Utility.Now(), true)
        if changed then Events.Fire("REPUTATION_CHANGED") end
        Events.Fire("DATA_CHANGED", "rep-local")
        addon.Print("scan: " .. (changed and "updated" or "unchanged"))
    end
    local statistics = Api.reputationStatistics
    addon.Print(("APIs: GetFactionInfoByID %s, C_Reputation %s, faction API answers %s; %d factions in the shown list, %d listed factions met"):format(
        GetFactionInfoByID and "yes" or "NO", (C_Reputation and C_Reputation.GetFactionDataByID) and "yes" or "NO",
        statistics.api and "yes" or "NO", statistics.listed, statistics.met))
    for _, faction in ipairs(addon.FactionHints.FACTIONS) do
        local standing = scan and scan[faction.id]
        local clientName = Api.FactionName(faction.id)
        local standingText = standing and ("%s %d/%d"):format(Api.StandingLabel(standing.s) or tostring(standing.s), standing.v, standing.m) or "-"
        addon.Print(("%d %s (%s): %s"):format(faction.id, faction.name, clientName or "?", standingText))
    end
    local myRecord = myName and Reputation.Get(myName)
    local recordCount, standingCount = Reputation.Counts()
    addon.Print(("record rev %s; %d reputation records (%d standings) known from the guild"):format(
        tostring(myRecord and myRecord.rev), recordCount, standingCount))
end

-- /ps cd [scan]: what the craft cooldown read sees on this client: the raw values per group, what was taken, my stored
-- record; with a profession window open also every recipe in it that has a cooldown (the in-game probe for the recipe
-- ids, the APIs and the durations).
addon.SlashCommands.cd = function(arguments)
    local Api, CraftCooldowns = addon.Api, addon.CraftCooldowns
    local myName = addon.Utility.Me()
    local now = addon.Utility.Now()
    local ok, known, readings, probes = addon.Log.Protected("events.cooldownCommand", "the craft cooldown read failed",
        Api.ReadCraftCooldowns)
    if not ok then addon.Print("read failed: " .. tostring(known)) return end
    if (arguments or ""):match("^%s*scan") and myName then
        local changed = CraftCooldowns.Update(myName, known, readings, now)
        if changed then Events.Fire("COOLDOWNS_CHANGED") end
        Events.Fire("DATA_CHANGED", "cds-local")
        addon.Print("scan: " .. (changed and "updated" or "unchanged"))
    end
    local function yesOrNo(value) return value and "yes" or "NO" end
    addon.Print(("APIs: C_Spell.GetSpellCooldown %s, GetSpellCooldown %s, item cooldown %s, C_TradeSkillUI.GetRecipeCooldown %s, IsPlayerSpell %s, overlay glow %s"):format(
        yesOrNo(C_Spell and C_Spell.GetSpellCooldown), yesOrNo(GetSpellCooldown),
        yesOrNo((C_Container and C_Container.GetItemCooldown) or GetItemCooldown),
        yesOrNo(C_TradeSkillUI and C_TradeSkillUI.GetRecipeCooldown), yesOrNo(IsPlayerSpell), yesOrNo(ActionButton_ShowOverlayGlow)))
    addon.Print(("clock: server %s, local %s (difference %ss); cooldown data trusted %s; profession window open %s"):format(
        tostring(now), tostring(time and time()), tostring(time and (time() - now)), yesOrNo(Api.cooldownState.trusted),
        yesOrNo(Api.open.tradeskill)))
    local myRecord = myName and CraftCooldowns.Get(myName)
    local function seconds(value) return value and ("%ds"):format(math.floor(value + 0.5)) or "-" end
    for _, group in ipairs(CraftCooldowns.GROUPS) do
        local probe = probes[group.key]
        local stored = myRecord and myRecord.c[group.key]
        local storedText = stored == nil and "-" or (stored == 0 and "ready")
            or (stored <= now and "ready (passed)") or (addon.Model.FormatCooldownLong(stored - now))
        addon.Print(("%s: known %s (recipes %s, spell %s%s) | spell %s, window %s, item %s -> taken %s | stored %s%s%s"):format(
            group.key, yesOrNo(probe.known), yesOrNo(probe.byRecipes), yesOrNo(probe.bySpell),
            group.item and (", item held " .. tostring(probe.itemCount)) or "",
            seconds(probe.spell), seconds(probe.trade), seconds(probe.item),
            probe.reading and (seconds(probe.reading.remaining) .. " from " .. probe.reading.source) or "nothing",
            storedText, myRecord and myRecord.e[group.key] and " (estimate)" or "",
            group.verified and "" or " [ids unverified]"))
    end
    for _, recipe in ipairs(Api.OpenWindowCooldownRecipes()) do
        local group = CraftCooldowns.GroupOfRecipe(recipe.recipeID)
        addon.Print(("  window recipe %d %s: cooldown %s%s -> %s"):format(recipe.recipeID, tostring(recipe.name),
            seconds(recipe.cooldown), recipe.dayCooldown and " (day cooldown)" or "", group and group.key or "NOT IN ANY GROUP"))
    end
    local recordCount, entryCount = CraftCooldowns.Counts()
    addon.Print(("record rev %s; %d cooldown records (%d entries) known from the guild"):format(
        tostring(myRecord and myRecord.rev), recordCount, entryCount))
end

for gameEvent in pairs(onGameEvent) do registerGameEvent(gameEvent) end
eventFrame:SetScript("OnEvent", function(_, gameEvent, ...)
    local handler = onGameEvent[gameEvent]
    if handler then
        addon.Log.Protected("events.game", "a game event handler failed (" .. tostring(gameEvent) .. ")", handler, ...)
    end
end)
