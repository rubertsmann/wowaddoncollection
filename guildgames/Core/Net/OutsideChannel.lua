local addonName, addon = ...

-- The transport for duels with players outside my guild (docs/protocol.md "Duels with other guilds"): a second, open
-- LibGuildSync channel with its own prefix and protocol. Off until the player says yes, and then two ways:
--   a hidden chat channel, where everybody who takes duels says so (HI) and answers a question (ASK);
--   addon whispers for the invite and the duel itself.
-- When the chat channel cannot be used (all channel slots taken, a password set by somebody, or a client that does not
-- pass addon messages through it) the question and its answer go by addon whisper to the targeted player instead.
-- Everything in the hidden channel is public: its name is in these files.
-- What may be heard is decided by Core/Minigames/OutsideDuels.lua; the guild channel (Communication.lua) stays separate.
---@class OutsideChannelModule
local OutsideChannel = {}
addon.OutsideChannel = OutsideChannel

OutsideChannel.PREFIX = addon.IS_DEVELOPMENT_BUILD and "GGDuelDev" or "GGDuel"
OutsideChannel.CHAT_CHANNEL = addon.IS_DEVELOPMENT_BUILD and "GGDuelsDev" or "GGDuels"
OutsideChannel.CHAT_PASSWORD = "companions"
OutsideChannel.PROTOCOL_MAJOR, OutsideChannel.PROTOCOL_MINOR = 1, 0
OutsideChannel.JOIN_DELAY = 8              -- seconds after the login, so the player's own channels keep their numbers
OutsideChannel.JOIN_RETRY, OutsideChannel.JOIN_TRIES = 15, 3
OutsideChannel.JOIN_RETRY_LATER = 5 * 60   -- after that many tries
OutsideChannel.HI_EVERY, OutsideChannel.HI_JITTER = 10 * 60, 2 * 60
OutsideChannel.ECHO_WAIT = 60              -- my own HI must come back in this time, else the channel carries nothing
OutsideChannel.TRACED_PER_MINUTE = 2       -- messages of the hidden channel noted in the trace
OutsideChannel.STOP_WAIT = 5               -- the last messages get this long to leave after switching off

local WHISPER, CHANNEL = "WHISPER", "CHANNEL"
-- an invite has its own wire type: it is worthless after seconds, the rest of a duel is not
local INVITE, DUEL = "INVITE", addon.DuelRemote.MESSAGE_TYPE

local Utility, OutsideDuels = addon.Utility, addon.OutsideDuels

---@return string|nil
function OutsideChannel.Me() return Utility.ExactName(Utility.Me()) end

---@param name string
---@return boolean
local function isMyOpponent(name) return addon.Duels.OutsideOpponent() == name end

-- Who is heard at all, asked for every chunk before it is read.
---@param sender string
---@param chatChannel string
---@return boolean accepted
---@return string|nil reason
function OutsideChannel.Accept(sender, chatChannel)
    OutsideChannel.heardOn = chatChannel   -- for OnMessage, which runs in the same call
    if chatChannel ~= WHISPER and chatChannel ~= CHANNEL then return false, "chat channel" end
    if not OutsideDuels.IsOn() then return false, "off" end
    if not Utility.IsSafeName(sender) then return false, "name" end
    if (addon.Communication.roster or {})[sender] then return false, "guild member" end
    if OutsideDuels.IsBlocked(sender) then return false, "blocked" end
    if not isMyOpponent(sender) and OutsideDuels.IsMuted(sender, Utility.Now()) then return false, "muted" end
    if addon.Api.IsIgnored(sender) then return false, "ignored" end
    return true
end

---@param sender string
---@return boolean admitted
---@return string|nil reason
function OutsideChannel.Admit(sender)
    local admitted, refusal = OutsideDuels.Admit(sender, Utility.Now(), isMyOpponent(sender),
        OutsideChannel.heardOn == CHANNEL)
    if refusal == "spam" then
        addon.Log.Information("outside.mute", "a player sent far too many messages and is muted for a while", { sender = sender })
    elseif refusal == "opponent" then
        addon.Log.Information("outside.flood", "the duel opponent sent far too many messages; the duel ends", { sender = sender })
        addon.Duels.End("abort")
    end
    return admitted, refusal
end

-- The addon's trace, but only a few of the messages heard on the hidden channel: many players there would push the
-- guild's messages out of it within minutes.
local tracedAt, tracedCount = 0, 0
local trace = setmetatable({ Add = function(entry)
    if entry.dir == "in" and entry.ch == CHANNEL then
        local now = Utility.Now()
        if now - tracedAt >= 60 then tracedAt, tracedCount = now, 0 end
        tracedCount = tracedCount + 1
        if tracedCount > OutsideChannel.TRACED_PER_MINUTE then return entry end
    end
    return addon.Trace.Add(entry)
end }, { __index = addon.Trace })

local channel = LibStub("LibGuildSync-1.0").Channel.New({
    prefix = function() return OutsideChannel.PREFIX end,
    codec = LibStub("LibGuildSync-1.0").Codec.New({ major = OutsideChannel.PROTOCOL_MAJOR, minor = OutsideChannel.PROTOCOL_MINOR }),
    log = addon.Log,
    trace = trace,
    me = OutsideChannel.Me,
    version = addon.VERSION,
    maximumWaitSeconds = { [DUEL] = 300, [INVITE] = 20, HI = 60, ASK = 20, BYE = 20 },
    guild = function() return addon.Api end,
    open = {
        accept = OutsideChannel.Accept,
        admit = OutsideChannel.Admit,
        channelNumber = function() return addon.Api.ChannelNumber(OutsideChannel.CHAT_CHANNEL) end,
        onSendFailed = function(reason, _, target)
            if reason == "TargetOffline" and target then OutsideChannel.NoteOffline(target) end
        end,
    },
    newSync = function()
        return { statistics = { dropped = 0 }, Tick = function() end,
            OnMessage = function(_, message, sender) return OutsideChannel.OnMessage(message, sender) end }
    end,
})
OutsideChannel.channel = channel

------------------------------------------------------------------ outgoing

-- Whether the hidden channel is joined and passes messages (as far as I can tell).
---@return boolean
function OutsideChannel.HasChatChannel()
    return not OutsideChannel.isDeaf and addon.Api.ChannelNumber(OutsideChannel.CHAT_CHANNEL) ~= nil
end

-- Whether I tell others that I take duels.
---@return boolean
local function isOpen() return OutsideDuels.IsOn() and addon.Duels.Settings().allow end

---@return table
local function hiMessage()
    local hasCompanion = next(addon.AzeCaught.State().roster) ~= nil
    return { t = "HI", ver = addon.VERSION, c = hasCompanion and 1 or 0 }
end

---@param now number
local function sayHi(now)
    OutsideChannel.nextHiAt = now + OutsideChannel.HI_EVERY + math.floor(addon.Api.Random() * OutsideChannel.HI_JITTER)
    if not isOpen() then return end
    OutsideChannel.hiSentAt = OutsideChannel.hiSentAt or now
    channel.Send(hiMessage(), CHANNEL)
end

-- Asks the targeted stranger whether they take duels, unless I know it or asked a moment ago.
---@param name string an exact name
---@return boolean asked
function OutsideChannel.Ask(name)
    local now = Utility.Now()
    if not channel.active or not OutsideDuels.IsOn() or OutsideDuels.IsBlocked(name) then return false end
    if OutsideDuels.Seen(name, now) or not OutsideDuels.TakeAsk(name, now) then return false end
    if OutsideChannel.HasChatChannel() then
        channel.Send({ t = "ASK", to = name }, CHANNEL)
    else
        OutsideChannel.NoteWhispered(name, now)
        channel.Send({ t = "ASK", to = name }, WHISPER, name)
    end
    return true
end

-- Sends a message of the duel endpoint to its opponent.
---@param message table { t = "DUEL", to, id, k, ... }
function OutsideChannel.SendDuel(message)
    if message.k == "inv" then message.t = INVITE end
    OutsideChannel.NoteWhispered(message.to, Utility.Now())
    channel.Send(message, WHISPER, message.to)
end

------------------------------------------------------------------ incoming

---@param message table
---@param sender string
---@return string status
---@return string|nil reason
function OutsideChannel.OnMessage(message, sender)
    local kind, now = message.t, Utility.Now()
    local isWhisper = OutsideChannel.heardOn == WHISPER
    if kind == "HI" then
        if isWhisper and not OutsideDuels.HasAsked(sender, now) then return "dropped", "not asked" end
        if not OutsideDuels.NoteSeen(sender, message.ver, message.c, now) then return "dropped", "ver" end
        addon.Events.Fire("OUTSIDE_SEEN", sender)
        return "ok"
    elseif kind == "ASK" then
        if type(message.to) ~= "string" or Utility.ExactName(message.to) ~= OutsideChannel.Me() then return "ignored", "not for me" end
        if not isOpen() then return "ignored", "closed" end
        if isWhisper then
            if not OutsideDuels.TakeWhisperAnswer(sender, now) then return "ignored", "answered a moment ago" end
            OutsideChannel.NoteWhispered(sender, now)
            channel.Send(hiMessage(), WHISPER, sender)
        else
            if not OutsideDuels.TakeAnswer(now) then return "ignored", "answered a moment ago" end
            channel.Send(hiMessage(), CHANNEL)
        end
        return "ok"
    elseif kind == "BYE" then
        OutsideDuels.Forget(sender)
        addon.Events.Fire("OUTSIDE_SEEN", sender)
        return "ok"
    elseif kind == DUEL or kind == INVITE then
        if not isWhisper then return "dropped", "a duel message on the public channel" end
        if (kind == INVITE) ~= (message.k == "inv") then return "dropped", "kind" end
        return addon.Duels.OnOutsideMessage(message, sender)
    end
    return "dropped", "type"
end

-- CHAT_MSG_ADDON: every prefix comes here, the channel takes its own.
function OutsideChannel.OnAddonMessage(prefix, text, chatChannel, sender)
    if prefix ~= OutsideChannel.PREFIX or not channel.active then return end
    if chatChannel == CHANNEL and type(sender) == "string" and Utility.ExactName(sender) == OutsideChannel.Me() then
        OutsideChannel.hasEcho, OutsideChannel.isDeaf = true, false   -- my own message came back: the channel works
    end
    channel.OnAddonMessage(prefix, text, chatChannel, sender)
end

------------------------------------------------------------------ players who are gone

local WHISPER_LINE_SECONDS = 15

---@param name string
---@param now number
function OutsideChannel.NoteWhispered(name, now)
    for other, at in pairs(OutsideChannel.whispered) do
        if now - at > WHISPER_LINE_SECONDS then OutsideChannel.whispered[other] = nil end
    end
    OutsideChannel.whispered[name] = now
end

-- `name` cannot be reached: no longer known as open to duels, and a duel against them ends at the next tick.
---@param name string
function OutsideChannel.NoteOffline(name)
    OutsideDuels.Forget(name)
    if isMyOpponent(name) then OutsideChannel.lostOpponent = name end
end

-- Whether a system line of the chat is the client's "no such player" answer to one of my addon whispers (then it is
-- hidden: the player whispered nobody).
---@param line string
---@return boolean
function OutsideChannel.IsWhisperError(line)
    local now = Utility.Now()
    for name, at in pairs(OutsideChannel.whispered) do
        if now - at <= WHISPER_LINE_SECONDS and addon.Api.IsPlayerNotFoundLine(line, Utility.WhisperTarget(name) or name) then
            OutsideChannel.NoteOffline(name)
            return true
        end
    end
    return false
end

------------------------------------------------------------------ on and off

local function forgetState()
    OutsideChannel.whispered, OutsideChannel.lostOpponent = {}, nil
    OutsideChannel.joinAt, OutsideChannel.joinTries, OutsideChannel.nextHiAt = nil, 0, nil
    OutsideChannel.hiSentAt, OutsideChannel.hasEcho, OutsideChannel.isDeaf, OutsideChannel.stopAt = nil, false, false, nil
end
forgetState()

-- Starts what the setting asks for (after the login, or when the player switched it on).
---@param now number
function OutsideChannel.Start(now)
    if not OutsideDuels.IsOn() then return end
    if channel.active and not OutsideChannel.stopAt then return end
    forgetState()
    OutsideChannel.joinAt = now + OutsideChannel.JOIN_DELAY
    channel.Init()   -- registers the prefix and joins the library's driver, without which nothing is ever sent
    addon.Api.FilterSystemLines(OutsideChannel.IsWhisperError)
    channel.ready = true
    channel.Enable()
end

local function stopNow()
    channel.Stop()
    addon.Api.LeaveChannel(OutsideChannel.CHAT_CHANNEL)
    addon.Api.FilterSystemLines(nil)
    OutsideDuels.Reset()
    forgetState()
end

-- The player's choice. Switching off ends an outside duel, says goodbye and then leaves the channel.
---@param on boolean
function OutsideChannel.SetOn(on)
    local now = Utility.Now()
    if on then
        OutsideDuels.SetOn(true)
        OutsideChannel.Start(now)
    else
        if addon.Duels.OutsideOpponent() then addon.Duels.End("abort") end
        OutsideDuels.SetOn(false)
        if not channel.active then return end
        if OutsideChannel.HasChatChannel() then channel.Send({ t = "BYE" }, CHANNEL) end
        OutsideChannel.stopAt = now + OutsideChannel.STOP_WAIT
    end
    addon.Events.Fire("OUTSIDE_SEEN")
end

-- The player switched duel invites on or off as a whole: the others hear it at once.
---@param allowed boolean
function OutsideChannel.OnInvitesAllowed(allowed)
    if not channel.active or not OutsideDuels.IsOn() or not OutsideChannel.HasChatChannel() then return end
    if allowed then sayHi(Utility.Now()) else channel.Send({ t = "BYE" }, CHANNEL) end
end

-- Once a second.
---@param now number
function OutsideChannel.Tick(now)
    if not channel.active then return end
    if OutsideChannel.stopAt then
        if #channel.queue == 0 or now >= OutsideChannel.stopAt then stopNow() end
        return
    end
    if OutsideChannel.lostOpponent then
        local isStill = isMyOpponent(OutsideChannel.lostOpponent)
        OutsideChannel.lostOpponent = nil
        if isStill then addon.Duels.OutsideOpponentLeft() end
    end
    if not addon.Api.ChannelNumber(OutsideChannel.CHAT_CHANNEL) then
        if now < (OutsideChannel.joinAt or 0) then return end
        OutsideChannel.joinTries = OutsideChannel.joinTries + 1
        OutsideChannel.joinAt = now + (OutsideChannel.joinTries < OutsideChannel.JOIN_TRIES and OutsideChannel.JOIN_RETRY
            or OutsideChannel.JOIN_RETRY_LATER)
        addon.Api.JoinChannel(OutsideChannel.CHAT_CHANNEL, OutsideChannel.CHAT_PASSWORD)
        return
    end
    OutsideChannel.joinTries = 0
    if now >= (OutsideChannel.nextHiAt or 0) then
        addon.Api.HideChannel(OutsideChannel.CHAT_CHANNEL)
        sayHi(now)
    end
    if not OutsideChannel.hasEcho and not OutsideChannel.isDeaf and OutsideChannel.hiSentAt and #channel.queue == 0
        and now - OutsideChannel.hiSentAt > OutsideChannel.ECHO_WAIT then
        OutsideChannel.isDeaf = true
        addon.Log.Information("outside.channel", "the hidden channel passes no addon messages here; asking goes directly to players", {})
    end
end
