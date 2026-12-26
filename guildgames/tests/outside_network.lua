-- Shared by the tests of duels with players outside the guild: several clients, each with its own addon table, running the
-- real second channel (Core/Net/OutsideChannel.lua) and session owner (Core/Game/Duels.lua) on one simulated chat server.

local function fighter(npc)
    return { npc = npc or 100, n = "any text", nk = "Fluffy", cls = "normal", disp = 1, ty = 0, al = 1, ab = "strike",
        atk = 100, def = 100, spd = 100, vit = 100 }
end

-- A chat server: `server.client(name, options)`, `server.advance(seconds)`. `options.guild`, `options.deaf` = the hidden
-- channel passes nothing for this client, `options.noChannel` = it cannot be joined.
-- `server.onSecond(clock)` may add messages of others to `server.sent`.
local function withServer(harness, body)
    local server = { clock = 1700000000, clients = {}, order = {}, sent = {} }
    local current
    local saved = { C_ChatInfo = C_ChatInfo, C_Timer = C_Timer, CreateFrame = CreateFrame, GetServerTime = GetServerTime, LibStub = LibStub.libs["LibGuildSync-1.0"] }
    local function enter(client, run, ...)
        local before = current
        current = client
        local results = { pcall(run, ...) }
        current = before
        if not results[1] then error(results[2], 0) end
        return results[2], results[3]
    end
    function server.client(name, options)
        options = options or {}
        local client = { name = name, options = options, inbox = {}, lines = {}, events = {} }
        local addon = harness.addon()
        client.addon = addon
        addon.Store.Init({}); addon.Store.BindCharacter(name)
        addon.Print = function(text) client.lines[#client.lines + 1] = text end
        addon.Events = { Fire = function(event) client.events[event] = (client.events[event] or 0) + 1 end, On = function() end }
        addon.Communication.roster = options.roster or {}
        addon.Api = {
            Random = function() return 0 end,
            InCombat = function() return false end,
            GroupMemberInCombat = function() return nil end,
            IsOnline = function(other) return (options.roster or {})[other] == true end,
            IsIgnored = function(other) return options.ignored == other end,
            GuildName = function() return options.guild end,
            GuildOfPlayer = function() return nil end,
            RegisterAddonPrefix = function() end,
            FilterSystemLines = function(handler) client.filter = handler end,
            ChannelNumber = function() return client.joined and 5 or nil end,
            JoinChannel = function() if not options.noChannel then client.joined = true end end,
            LeaveChannel = function() client.joined = false end,
            HideChannel = function() end,
            IsPlayerNotFoundLine = function(line, target) return line == "no player " .. target end,
            IsGuilded = function() return options.guild ~= nil end,
        }
        assert(loadfile("Core/Game/Duels.lua"))("GuildGames", addon)
        addon.Duels.localSeatFor = function()
            if options.seat then return options.seat(addon) end
            return addon.DuelBot.Controller({ roster = { fighter(), fighter() }, delay = 0 })
        end
        client.channel = addon.OutsideChannel.channel
        client.library = LibStub.libs["LibGuildSync-1.0"]
        server.clients[name] = client
        server.order[#server.order + 1] = name
        return client
    end
    function server.on(client, run, ...) return enter(client, run, ...) end
    function server.switchOn(client) enter(client, client.addon.OutsideChannel.SetOn, true) end
    local function deliver()
        while #server.sent > 0 do
            local message = table.remove(server.sent, 1)
            for _, name in ipairs(server.order) do
                local client = server.clients[name]
                local hears
                if message.channel == "WHISPER" then
                    hears = name == message.target
                else
                    local from = server.clients[message.from]   -- nil: one of a simulated crowd
                    hears = client.joined and not client.options.deaf and not (from and from.options.deaf)
                end
                if hears then enter(client, client.addon.OutsideChannel.OnAddonMessage, message.prefix, message.text, message.channel, message.from) end
            end
        end
    end
    function server.advance(seconds)
        for _ = 1, seconds do
            server.clock = server.clock + 1
            for _, name in ipairs(server.order) do
                local client = server.clients[name]
                enter(client, client.addon.OutsideChannel.Tick, server.clock)
                local session = client.addon.Duels.session
                if session and session.phase ~= "ended" then enter(client, function() session:Tick(server.clock); client.addon.Duels.endpoint:Tick() end) end
                -- in the game the library's driver sends, for every channel that joined it, from one shared budget
                enter(client, function() client.library.Channel.Refill(1); client.library.Channel.SendAll() end)
            end
            if server.onSecond then server.onSecond(server.clock) end
            deliver()
        end
    end
    -- raw text of another program: a message of `from` to `client`, past every limit of an honest sender
    function server.forge(client, from, message, channel)
        local addon = client.addon
        local ok = enter(client, function()
            addon.OutsideChannel.heardOn = channel or "WHISPER"
            local accepted = addon.OutsideChannel.Accept(from, channel or "WHISPER")
            if not accepted or not addon.OutsideChannel.Admit(from) then return "refused" end
            return addon.OutsideChannel.OnMessage(message, from)
        end)
        return ok
    end
    C_ChatInfo = { RegisterAddonMessagePrefix = function() return true end, SendAddonMessage = function(prefix, text, channel, target)
        server.sent[#server.sent + 1] = { from = current.name, prefix = prefix, text = text, channel = channel, target = target }
        current.count = (current.count or 0) + 1
        return 0
    end }
    C_Timer = { After = function() end, NewTicker = function() return { Cancel = function() end } end }
    CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end
    local ok, errorMessage = pcall(function()
        body(server, function() GetServerTime = function() return server.clock end end)
    end)
    C_ChatInfo, C_Timer, CreateFrame, GetServerTime = saved.C_ChatInfo, saved.C_Timer, saved.CreateFrame, saved.GetServerTime
    if not ok then error(errorMessage, 0) end
end

-- two players of different guilds, both switched on and heard
local function pair(server, useClock, optionsA, optionsB)
    local ann, bob = server.client("Ann-R", optionsA or { guild = "Reds" }), server.client("Bob-R", optionsB or { guild = "Blues" })
    useClock()
    server.switchOn(ann); server.switchOn(bob)
    server.advance(40)
    return ann, bob
end

local function invite(server, client, opponent, guild, seat)
    local addon = client.addon
    return server.on(client, addon.Duels.InviteOutside, opponent, guild,
        seat or addon.DuelBot.Controller({ roster = { fighter(), fighter() }, delay = 0 }))
end

return { withServer = withServer, pair = pair, invite = invite, fighter = fighter }
