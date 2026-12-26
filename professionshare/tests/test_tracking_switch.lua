-- The tracking switch (loot places, quest line items, quest screens): off by default; while off nothing is read, stored,
-- sent or asked for, and the recipe drop alerts keep working.
local LOOT_LINE = "You receive loot: |cff0070dd|Hitem:900001::|h[Blade]|h|r."

local function peer(harness, bus, name, settings)
    local addon = harness.addon()
    addon.Store.db.me = name
    local p = { name = name, addon = addon, settings = settings }
    p.sync = addon.Sync.New({
        send = function(message, channel, target)
            bus.queue[#bus.queue + 1] = { from = name, message = message, channel = channel, target = target }
        end,
        now = function() return harness.clock end,
        random = function() return 0.5 end,
        store = addon.Store, orders = addon.Orders.New(function() return harness.clock end, addon.db.orders), me = name,
        onChange = function() end,
        shares = function(kindName) return addon.Privacy.Shares(settings, kindName) end,
        tracks = function(kindName) return addon.Privacy.Tracks(settings, kindName) end,
    })
    bus.peers[name] = p
    return p
end

local function run(harness, bus, seconds)
    for _ = 1, seconds do
        harness.clock = harness.clock + 1
        for _, p in pairs(bus.peers) do p.sync:Tick(harness.clock) end
        local guard = 0
        while #bus.queue > 0 and guard < 5000 do
            guard = guard + 1
            local item = table.remove(bus.queue, 1)
            bus.sent[item.message.t] = (bus.sent[item.message.t] or 0) + 1
            if item.message.t == "HELLO" then bus.hello[item.from] = item.message end
            local wire = bus.peers[item.from].addon.Codec.Encode(item.message)
            for name, p in pairs(bus.peers) do
                if name ~= item.from then p.sync:OnMessage(assert(p.addon.Codec.Decode(wire)), item.from) end
            end
        end
    end
end

-- A (one loot record) and B exchange HELLOs; returns the bus and both peers
local function twoClients(harness, trackingA, trackingB)
    local bus = { peers = {}, queue = {}, sent = {}, hello = {} }
    local function settings(tracking) return { privacy = { share = true, qitems = true }, tracking = tracking } end
    local a, b = peer(harness, bus, "A-R", settings(trackingA)), peer(harness, bus, "B-R", settings(trackingB))
    a.addon.ItemSources.Record("A-R", 900001, 3, { instanceID = 329 }, harness.clock)
    harness.truthy(a.addon.QuestItems.Put({ name = "A-R", rev = 5, items = {} }), "the quest item record is stored")
    a.sync:Hello(false); b.sync:Hello(false)
    run(harness, bus, 30)
    return bus, a, b
end

-- loads the client files Drops.lua and Events.lua on stubs; `fire(event, ...)` reaches every frame that listens
local GLOBALS = { "CreateFrame", "C_Timer", "GetTime", "SlashCmdList", "TooltipDataProcessor", "NUM_CHAT_WINDOWS",
    "GameTooltip", "ItemRefTooltip" }
local function withClient(harness, fn)
    local saved = {}
    for _, key in ipairs(GLOBALS) do saved[key] = _G[key] end
    local ok, err = pcall(function()
        local addon = harness.addon()
        local frames, calls = {}, {}
        CreateFrame = function()
            local frame = { events = {} }
            function frame:RegisterEvent(event) self.events[event] = true end
            function frame:SetScript(_, handler) self.handler = handler end
            frames[#frames + 1] = frame
            return frame
        end
        C_Timer = { After = function(_, step) step() end, NewTicker = function() end }
        GetTime = function() return 100 end
        SlashCmdList, TooltipDataProcessor, NUM_CHAT_WINDOWS, GameTooltip, ItemRefTooltip = {}, nil, 0, nil, nil
        local function count(name, result)
            return function() calls[name] = (calls[name] or 0) + 1; return result end
        end
        addon.Store.db.me = "A-R"
        addon.db = addon.Store.db
        addon.db.ui = addon.db.ui or {}
        addon.db.ui.privacy = { share = true }
        addon.SLASH_COMMANDS = { "/ps" }
        addon.UI = { SetDropNotice = function() end }
        local questID = addon.QuestLines.Steps(addon.QuestLines.Lines()[1].key, nil, nil)[1].quests[1]
        addon.Api = setmetatable({ open = {}, scanStatistics = {}, accessStatistics = {}, reputationStatistics = {},
            RecipeCheckStrings = function() return { loot = { self = { "You receive loot: %s." } } } end,
            LootPlace = count("place", { instanceID = 329, instanceName = "Stratholme" }),
            LootSlots = count("slots", { { itemID = 900001, quality = 3, npcID = 10440 } }),
            ScanItems = count("items", {}), ScanAccess = count("access", { keys = {}, att = {} }),
            ScanQuestItems = count("questItems", { bag = {} }),
            QuestScreen = count("questScreen", { questID = questID, kind = "detail" }),
            ItemQuality = function() return 3 end, ItemClass = function() return 4 end,
            GetPlayerInformation = function() return { name = "A-R" } end,
        }, { __index = function() return function() end end })
        for _, path in ipairs({ "Core/Game/Events.lua", "Core/Game/Drops.lua" }) do
            assert(loadfile(path))("ProfessionShare", addon)
        end
        addon.Utility.Me = function() return "A-R" end
        addon.Communication.RequestHelloSoon = function() end
        addon.Log.Protected = function(_, _, step, ...) return true, step(...) end
        fn(addon, calls, function(event, ...)
            local reached = 0
            for _, frame in ipairs(frames) do
                if frame.events[event] then reached = reached + 1; frame.handler(frame, event, ...) end
            end
            harness.truthy(reached > 0, event .. " has a listener")
        end)
    end)
    for _, key in ipairs(GLOBALS) do _G[key] = saved[key] end
    if not ok then error(err, 0) end
end

local function playSession(fire)
    fire("LOOT_OPENED")
    fire("CHAT_MSG_LOOT", LOOT_LINE)
    fire("BAG_UPDATE_DELAYED")
    fire("QUEST_DETAIL")
end

return {
    ["tracking: off by default, and only the loot and quest item records depend on it"] = function(harness)
        local Privacy = harness.addon().Privacy
        local settings = {}
        Privacy.Set(settings, "share", true); Privacy.Set(settings, "qitems", true)
        harness.equal(Privacy.Tracking(settings), false)
        harness.equal(Privacy.Tracking(nil), false)
        harness.equal(Privacy.Tracking({ tracking = "yes" }), false, "a broken stored value counts as off")
        for _, kindName in ipairs({ "lootp", "qitems" }) do
            harness.equal(Privacy.Shares(settings, kindName), false, kindName .. " is not shared")
            harness.equal(Privacy.Tracks(settings, kindName), false)
        end
        for _, kindName in ipairs({ "char", "offers", "rep", "access", "cds", "found", "diagnostics" }) do
            harness.equal(Privacy.Shares(settings, kindName), true, kindName .. " does not need tracking")
            harness.equal(Privacy.Tracks(settings, kindName), true)
        end
        harness.equal(Privacy.SetTracking(settings, true), true)
        harness.equal(Privacy.Shares(settings, "lootp"), true); harness.equal(Privacy.Shares(settings, "qitems"), true)
        Privacy.Set(settings, "share", false)
        harness.equal(Privacy.Shares(settings, "lootp"), false, "tracking alone shares nothing")
        harness.equal(Privacy.SetTracking(settings, "on"), false, "only booleans")
        Privacy.SetTracking(settings, false)
        harness.equal(Privacy.Tracking(settings), false)
    end,

    ["tracking: both on, the records are exchanged"] = function(harness)
        local bus, _, b = twoClients(harness, true, true)
        harness.truthy(bus.hello["A-R"].lrev and bus.hello["A-R"].qrev, "the HELLO carries both revisions")
        harness.truthy(b.addon.ItemSources.Get("A-R"), "B holds A's loot record")
        harness.truthy(b.addon.QuestItems.Get("A-R"), "B holds A's quest item record")
    end,

    ["tracking: switched off, my records are neither announced nor sent"] = function(harness)
        local bus, a, b = twoClients(harness, nil, true)
        harness.equal(bus.hello["A-R"].lrev, nil); harness.equal(bus.hello["A-R"].qrev, nil)
        b.sync.environment.send({ t = "WANTL", names = { "A-R" } }, "GUILD")
        b.sync.environment.send({ t = "WANTQ", names = { "A-R" } }, "GUILD")
        run(harness, bus, 30)
        harness.equal(bus.sent.LOOTP, nil, "asked directly: no answer"); harness.equal(bus.sent.QITEMS, nil)
        harness.truthy(a.addon.ItemSources.Get("A-R"), "the stored record is kept")
    end,

    ["tracking: switched off, records of others are neither asked for nor stored"] = function(harness)
        local bus, a, b = twoClients(harness, true, nil)
        harness.equal(bus.sent.WANTL, nil); harness.equal(bus.sent.WANTQ, nil)
        a.sync.environment.send({ t = "LOOTP", lootp = a.addon.ItemSources.Get("A-R") }, "GUILD")
        run(harness, bus, 5)
        harness.equal(bus.sent.LOOTP, 1, "a record another member asked for passes by")
        harness.equal(b.addon.ItemSources.Get("A-R"), nil, "and is not stored")
        b.settings.tracking = true
        a.sync:Hello(false)
        run(harness, bus, 90)
        harness.truthy(b.addon.ItemSources.Get("A-R"), "switched on: the next HELLO brings it")
    end,

    ["tracking: switched off while a pull is open, the pull ends"] = function(harness)
        local bus = { peers = {}, queue = {}, sent = {}, hello = {} }
        local b = peer(harness, bus, "B-R", { privacy = { share = true }, tracking = true })
        b.sync:OnMessage({ t = "HELLO", v = b.addon.PROTOCOL, p = b.addon.PROTOCOL, rev = 0, lrev = 5 }, "A-R")
        run(harness, bus, 5)
        harness.truthy((bus.sent.WANTL or 0) > 0, "the record is asked for")
        b.settings.tracking = nil
        local asked = bus.sent.WANTL
        run(harness, bus, 400)
        harness.equal(bus.sent.WANTL, asked, "no retry after switching off")
    end,

    ["tracking: switched off, game events read and store nothing"] = function(harness)
        withClient(harness, function(addon, calls, fire)
            playSession(fire)
            for _, name in ipairs({ "slots", "place", "questItems", "questScreen" }) do
                harness.equal(calls[name], nil, name .. " is not read from the game")
            end
            harness.equal(calls.items, 1, "the recipe item scan still runs"); harness.equal(calls.access, 1)
            harness.equal(#addon.Drops.openedSlots, 0)
            harness.equal(addon.ItemSources.Get("A-R"), nil); harness.equal(next(addon.db.qseen), nil)
        end)
    end,

    ["tracking: switched on, the same events are recorded"] = function(harness)
        withClient(harness, function(addon, calls, fire)
            addon.Privacy.SetTracking(addon.db.ui, true)
            playSession(fire)
            harness.equal(calls.questItems, 1); harness.equal(calls.questScreen, 1)
            local record = addon.ItemSources.Get("A-R")
            harness.equal(record and record.items[900001]["i329:c10440"].n, 1, "the looted item is counted at its place")
        end)
    end,

    ["tracking: switched off, item tooltips get no loot place line; recipe drop lines stay"] = function(harness)
        withClient(harness, function(addon)
            addon.ItemSources.Record("A-R", 900001, 3, { instanceID = 329 }, harness.clock)
            addon.RecipeDrops.NoteMyDrop(5001, harness.clock)
            local lines = {}
            local tooltip = { AddLine = function(_, text) lines[#lines + 1] = text end }
            addon.Drops.AddSourceLine(tooltip, 900001)
            harness.equal(#lines, 0)
            addon.Drops.AddTooltipLines(tooltip, 5001)
            harness.truthy(#lines > 0, "the recipe drop lines do not depend on tracking")
            lines = {}
            addon.Privacy.SetTracking(addon.db.ui, true)
            addon.Drops.AddSourceLine(tooltip, 900001)
            harness.equal(#lines, 1, "switched on: the line is back")
        end)
    end,
}
