-- LibGuildSync: transport for one addon prefix (Channel.New). Chunks encoded messages to <= 255 bytes, paces sends,
-- reassembles received chunks, gates inbound traffic to the guild, learns my realm spelling from my own echoes, coalesces
-- HELLOs and wires a Sync engine to the guild. Not in a guild -> inactive (no sends, no errors).
-- SHARED by every channel (every addon that embeds the library): ONE send token bucket and ONE driver frame, because the
-- server throttles addon messages per player, not per addon.
-- Every message in and out is recorded in the addon's trace: one entry per message, whose status is updated as it moves
-- (out: queued -> sent | failed | dropped; in: the decision Sync took, or why it never got there). Failures are also logged.
-- The channel's functions are called with a dot (channel.Send(message, "GUILD")), and its state is plain fields
-- (channel.queue, channel.roster, channel.sync, ...), so an addon can expose the channel as its own module.
local lib = LibStub("LibGuildSync-1.0")
local Channel = lib:Module("Channel", 13)
if not Channel then return end

---@class QueuedChunk
---@field channel string "GUILD"|"WHISPER"
---@field target? string canonical whisper target (resolved to the client's form when sent)
---@field text string header + payload, one addon message
---@field queuedAt? integer server time the chunk was queued
---@field login? boolean a HELLO chunk of a login HELLO (a newer HELLO that replaces it keeps the flag)
---@field traceEntry TraceEntry the message's trace entry (status updated as chunks leave)

---@class ReceiveBuffer
---@field partCount integer
---@field parts table<integer, string>
---@field receivedCount integer
---@field startedAt integer
---@field sender string canonical
---@field channel string
---@field raw string the sender as the client reported it

---@class InFlightTransfer
---@field sender string
---@field receivedCount integer
---@field partCount integer
---@field ageSeconds integer

---@class GuildAccess
---@field IsGuilded fun(): boolean
---@field GetGuildRoster fun(): table<string, boolean>
---@field RequestRoster fun()
---@field IsOnline? fun(playerName: string): boolean|nil false = the roster shows the member offline

---@class ChannelOptions
---@field prefix string|fun(): string addon-message prefix (at most 16 bytes)
---@field codec table the addon's Codec instance (protocol version)
---@field log table the addon's Log instance
---@field trace table the addon's Trace instance
---@field me fun(): string|nil my canonical name in this addon
---@field version? string addon version, for the log
---@field priorityTypes? table<string, boolean> small single-chunk messages that jump the queue
---@field replaceableTypes? table<string, boolean> record answers: a newer one to the same recipient replaces a waiting one
---@field maximumWaitSeconds? table<string, integer> message types that are worthless when late: dropped once they waited
--- longer than this (every other type: MAXIMUM_WAIT_SECONDS). Messages wait in a lockdown (Channel.Waiting).
---@field holdOnLockdown? table<string, boolean> ignored: since MINOR 12 every message waits out a lockdown
---@field guild? GuildAccess|fun(): GuildAccess default lib.Guild
---@field newSync fun(channel: table): table builds the Sync engine when the channel starts
---@field onIncompatible? fun(kind: HintKind, sender: string) once per kind and session: tell the player
---@field onIdentityProblem? fun(myName: string|nil, reason: string) once per session: my name is not in the roster
---@field canonicalizeStored? fun(): integer re-keys the addon's stored names; returns how many changed
---@field onRoster? fun(roster: table<string, boolean>) after a roster update (drop records of members who left)
---@field onMinute? fun(now: integer, minutesRunning: integer) once a minute while active
---@field guildOnly? boolean send only on GUILD and reject every inbound WHISPER (the addon's Sync sets guildOnly too)
---@field open? OpenAccess talk to players outside the guild: no roster, no HELLO, no records; starts only after Enable()

-- An open channel hears strangers, so the addon decides who is heard, and everything kept per sender is bounded.
---@class OpenAccess
---@field accept fun(sender: string, chatChannel: string): boolean, string|nil asked for every chunk, before it is parsed
---@field admit? fun(sender: string): boolean, string|nil asked once per complete message, before it is decoded
---@field channelNumber? fun(): integer|nil number of the joined chat channel for sends on CHANNEL (it can change)
---@field onSendFailed? fun(reason: string, chatChannel: string, target: string|nil, messageType: string|nil)

Channel.BUCKET_CAPACITY, Channel.REFILL_PER_SECOND = 5, 0.9   -- burst / refill per second (server allows 10 burst, 1/s)
Channel.MAXIMUM_QUEUED_CHUNKS = 600
-- bounds of an open channel, where the guild does not bound the number of senders
Channel.OPEN_BUFFERS_PER_SENDER, Channel.OPEN_BUFFERS, Channel.OPEN_MAXIMUM_PARTS = 3, 30, 24
Channel.OPEN_REJECTIONS_REMEMBERED = 100
Channel.CHANNEL_THROTTLE_RETRIES = 3   -- a chunk the chat channel's own throttle refused goes to the end of the queue
Channel.THROTTLE_RESULT_CODE = 3   -- Enum.SendAddonMessageResult.AddonMessageThrottle
-- the client refuses addon messages in a lockdown (combat in a dungeon or raid): the queue waits instead of sending.
-- A refusal the instance check did not predict is tried again after LOCKDOWN_RETRY_SECONDS. A message that waited
-- longer than MAXIMUM_WAIT_SECONDS (or its type's maximumWaitSeconds) is dropped: the next HELLO carries what it had.
Channel.LOCKDOWN_RETRY_SECONDS = 15
Channel.MAXIMUM_WAIT_SECONDS = 1800
Channel.HELLO_INTERVAL_SECONDS = 30
Channel.STALE_BUFFER_SECONDS = 60
-- a member heard from this recently counts as online even if the (older) roster says otherwise
Channel.RECENTLY_HEARD_SECONDS = 120
---@class ChannelShared
---@field tokens number send tokens available to every channel together
---@field channels table[] every initialized channel, in Init order
---@field minutesRunning integer
Channel.shared = Channel.shared or { tokens = Channel.BUCKET_CAPACITY, channels = {}, minutesRunning = 0 }

---@param value any
---@return any
local function resolve(value)
    if type(value) == "function" then return value() end
    return value
end

---@param channel table
---@return GuildAccess
local function guildOf(channel) return resolve(channel.options.guild) or lib.Guild end

-- The key of a sender: an open channel never completes a bare first name from my guild (Utility.ExactName).
---@param channel table
---@param rawName string
---@return string|nil
local function nameOf(channel, rawName)
    if channel.options.open then return lib.Utility.ExactName(rawName) end
    return lib.Utility.CanonicalName(rawName)
end

---@param channel table
---@return string
local function prefixOf(channel) return resolve(channel.options.prefix) end

------------------------------------------------------------------ send result codes
-- Modern clients return an Enum.SendAddonMessageResult (0 = Success), older ones a boolean, very old ones nothing.
---@type table<integer, string>
local RESULT_NAMES = { [0] = "Success", "InvalidPrefix", "InvalidMessage", "AddonMessageThrottle", "InvalidChatType",
    "NotInGroup", "TargetRequired", "InvalidChannel", "ChannelThrottle", "GeneralError", "NotInGuild",
    "AddOnMessageLockdown", "TargetOffline" }

---@param resultCode any
---@return string
function Channel.ResultName(resultCode)
    local resultEnumeration = Enum and Enum.SendAddonMessageResult
    if type(resultEnumeration) == "table" then
        for name, code in pairs(resultEnumeration) do if code == resultCode then return name end end
    end
    return RESULT_NAMES[resultCode] or ("code " .. tostring(resultCode))
end

-- Whether a SendAddonMessage call (as returned by pcall) delivered the chunk to the client; false and why otherwise.
---@param ok boolean
---@param result any
---@return boolean delivered
---@return string|nil reason
function Channel.InterpretResult(ok, result)
    if not ok then return false, "lua error: " .. tostring(result) end
    if result == nil or result == true or result == 0 then return true end
    if result == false then return false, "SendAddonMessage returned false" end
    if type(result) == "number" then return false, Channel.ResultName(result) end
    return true
end

------------------------------------------------------------------ outbound

-- Encodes and queues a message (the Sync environment's send). Failures are traced and logged, never thrown.
---@param channel table
---@param message table
---@param chatChannel string
---@param target? string
function Channel.Send(channel, message, chatChannel, target)
    if not channel.active then return end
    local codec, log, trace = channel.options.codec, channel.options.log, channel.options.trace
    local traceEntry = trace.Add({ dir = "out", ch = chatChannel, peer = target, mt = message.t, st = "queued", info = trace.Summarize(message) })
    if channel.options.guildOnly and chatChannel ~= "GUILD" then
        traceEntry.st, traceEntry.why = "dropped", "guild-only sync sends only on GUILD"
        log.Error("communication.send", "a message for another chat channel was dropped (guild-only sync)",
            { messageType = message.t, channel = chatChannel })
        return
    end
    if message.t == "HELLO" then
        -- a newer HELLO carries every change of one still waiting; a login HELLO's flag must not get lost with it
        for _, queuedChunk in ipairs(channel.queue) do
            local waitingEntry = queuedChunk.traceEntry
            if queuedChunk.login and waitingEntry and waitingEntry.mt == "HELLO" and (waitingEntry.sentParts or 0) == 0 then
                message.login = true
            end
        end
    end
    local ok, encoded = pcall(codec.Encode, message)
    if not ok then
        log.Exception("communication.send", "a message could not be encoded", encoded,
            { messageType = message.t, channel = chatChannel, target = target })
        traceEntry.st, traceEntry.why = "failed", "encode: " .. tostring(encoded)
        return
    end
    channel.messageCounter = channel.messageCounter + 1
    local transferID = string.format("%04x%x", channel.salt % 65536, channel.messageCounter % 65536)
    local partCount = math.ceil(#encoded / codec.CHUNK_BYTES)
    traceEntry.parts, traceEntry.bytes = partCount, #encoded
    if partCount > codec.MAXIMUM_PARTS then
        log.Error("communication.send", "a message is too big to send and was dropped",
            { messageType = message.t, bytes = #encoded, parts = partCount, maximumParts = codec.MAXIMUM_PARTS })
        traceEntry.st, traceEntry.why = "dropped", ("too big: %d chunks > %d"):format(partCount, codec.MAXIMUM_PARTS)
        return
    end
    Channel.DropStale(channel, lib.Utility.Now())
    if #channel.queue + partCount > Channel.MAXIMUM_QUEUED_CHUNKS then
        log.Error("communication.send", "the send queue is full; a message was dropped",
            { messageType = message.t, queuedChunks = #channel.queue, parts = partCount })
        traceEntry.st, traceEntry.why = "dropped", ("send queue full (%d chunks waiting)"):format(#channel.queue)
        return
    end
    traceEntry.sentParts = 0
    if channel.options.replaceableTypes and channel.options.replaceableTypes[message.t] then
        Channel.RemoveWaiting(channel, function(waitingEntry, queuedChunk)
            return waitingEntry ~= traceEntry and waitingEntry.mt == message.t and (waitingEntry.sentParts or 0) == 0
                and queuedChunk.channel == chatChannel and queuedChunk.target == target
        end, "replaced", ("a newer %s to the same recipient was queued"):format(tostring(message.t)))
    end
    if message.t == "HELLO" then
        Channel.RemoveWaiting(channel, function(waitingEntry)
            return waitingEntry ~= traceEntry and waitingEntry.mt == "HELLO" and (waitingEntry.sentParts or 0) == 0
        end, "replaced", "a newer HELLO carries every change")
    end
    local isPriority = channel.options.priorityTypes and channel.options.priorityTypes[message.t]
    local queuedAt = lib.Utility.Now()
    for partIndex = 1, partCount do
        local payload = encoded:sub((partIndex - 1) * codec.CHUNK_BYTES + 1, partIndex * codec.CHUNK_BYTES)
        local queuedChunk = { channel = chatChannel, target = target, text = codec.Header(transferID, partIndex, partCount) .. payload,
            traceEntry = traceEntry, queuedAt = queuedAt, login = message.t == "HELLO" and message.login == true or nil }
        if isPriority then
            table.insert(channel.queue, 1, queuedChunk)
        else
            channel.queue[#channel.queue + 1] = queuedChunk
        end
    end
end

-- Removes every queued chunk whose message matches `matches(traceEntry, queuedChunk)` and marks those messages
-- `status` / `reason` in the trace. Returns the number of chunks removed.
---@param channel table
---@param matches fun(traceEntry: table, queuedChunk: table): boolean
---@param status string
---@param reason string
---@return integer
function Channel.RemoveWaiting(channel, matches, status, reason)
    local keptChunks, removedCount, removedEntries = {}, 0, {}
    for _, queuedChunk in ipairs(channel.queue) do
        local traceEntry = queuedChunk.traceEntry
        if traceEntry and (removedEntries[traceEntry] or matches(traceEntry, queuedChunk)) then
            removedEntries[traceEntry] = true
            removedCount = removedCount + 1
        else
            keptChunks[#keptChunks + 1] = queuedChunk
        end
    end
    if removedCount == 0 then return 0 end
    channel.queue = keptChunks
    for traceEntry in pairs(removedEntries) do traceEntry.st, traceEntry.why = status, reason end
    return removedCount
end

-- A whisper is not worth sending when the guild roster shows its recipient offline and nothing was heard from them
-- recently: the game would only answer with "no player named ... is online".
---@param channel table
---@param target string|nil
---@return boolean
function Channel.RecipientOffline(channel, target)
    if channel.options.open then return false end   -- the roster knows nothing about strangers
    local guild = guildOf(channel)
    if type(target) ~= "string" or not guild.IsOnline or guild.IsOnline(target) ~= false then return false end
    local heardAt = channel.lastHeardAt[target]
    return not (heardAt and lib.Utility.Now() - heardAt < Channel.RECENTLY_HEARD_SECONDS)
end

------------------------------------------------------------------ system chat lines

-- An older copy of the library added a CHAT_MSG_SYSTEM chat filter and event frame that call these two through the module
-- table; both addons sync on GUILD only and never whisper, so there is no notice to hide or log. Kept as no-ops so those
-- hooks do nothing (and never touch the line, which the client may hand over as a secret).
---@return boolean hide
function Channel.FilterSystemMessage() return false end
function Channel.OnSystemMessage() end

-- Refills the shared token bucket for `elapsedSeconds`.
---@param elapsedSeconds number
function Channel.Refill(elapsedSeconds)
    local shared = Channel.shared
    shared.tokens = math.min(Channel.BUCKET_CAPACITY, shared.tokens + elapsedSeconds * Channel.REFILL_PER_SECOND)
end

-- Removes the messages nobody has started sending that waited longer than their type allows (maximumWaitSeconds, else
-- MAXIMUM_WAIT_SECONDS). Returns the number of chunks removed.
---@param channel table
---@param now integer
---@return integer
function Channel.DropStale(channel, now)
    local limits = channel.options.maximumWaitSeconds or {}
    local removedCount = Channel.RemoveWaiting(channel, function(traceEntry, queuedChunk)
        local limit = traceEntry.mt and limits[traceEntry.mt] or Channel.MAXIMUM_WAIT_SECONDS
        return (traceEntry.sentParts or 0) == 0 and queuedChunk.queuedAt ~= nil and now - queuedChunk.queuedAt > limit
    end, "dropped", "waited too long to be worth sending")
    if removedCount > 0 then
        channel.options.log.Debug("communication.send", "messages that waited too long were dropped", { chunks = removedCount })
    end
    return removedCount
end

-- Whether the client answers the instance and combat questions with: in combat inside a dungeon or raid. A hidden
-- (secret) or failed answer counts as no.
---@return boolean
function Channel.InInstanceCombat()
    local isInInstance, inCombatLockdown = rawget(_G, "IsInInstance"), rawget(_G, "InCombatLockdown")
    if type(isInInstance) ~= "function" or type(inCombatLockdown) ~= "function" then return false end
    local okCombat, inCombat = pcall(inCombatLockdown)
    local okInstance, _, kind = pcall(isInInstance)
    if not okCombat or not okInstance then return false end
    local isSecretValue = rawget(_G, "issecretvalue")
    if isSecretValue and (isSecretValue(inCombat) or isSecretValue(kind)) then return false end
    return (inCombat and true or false) and (kind == "party" or kind == "raid")
end

-- Whether the queue waits now: the client refused a message in a lockdown less than LOCKDOWN_RETRY_SECONDS ago, or the
-- player is in combat inside a dungeon or raid. Shared by every channel (the client's lockdown is per player). Notes the
-- start and the end of a wait once per channel in its journal.
---@param channel table
---@param now integer
---@return boolean
function Channel.Waiting(channel, now)
    local shared = Channel.shared
    local reason
    if shared.refusedAt and now - shared.refusedAt < Channel.LOCKDOWN_RETRY_SECONDS then
        reason = "refused"
    elseif Channel.InInstanceCombat() then
        reason = "combat in an instance"
    end
    local log = channel.options.log
    if reason and not channel.waitingSince then
        channel.waitingSince = now
        log.Debug("communication.send", "addon messages wait until the lockdown is over",
            { reason = reason, queuedChunks = #channel.queue })
    elseif not reason and channel.waitingSince then
        log.Debug("communication.send", "addon messages go out again",
            { waitedSeconds = now - channel.waitingSince, queuedChunks = #channel.queue })
        channel.waitingSince = nil
    end
    return reason ~= nil
end

-- Hands one chunk to the client and records the outcome. Returns false when the client throttled it, or refused it in
-- a lockdown and the chunk is held (not sent).
---@param channel table
---@param queuedChunk table
---@return boolean notThrottled
function Channel.SendChunk(channel, queuedChunk)
    local log = channel.options.log
    -- same realm: name only (Utility.WhisperTarget)
    local resolvedTarget = queuedChunk.channel == "WHISPER" and lib.Utility.WhisperTarget(queuedChunk.target) or queuedChunk.target
    local open = channel.options.open
    if open and queuedChunk.channel == "CHANNEL" then
        resolvedTarget = open.channelNumber and open.channelNumber() or nil
        if not resolvedTarget then
            local waitingEntry = queuedChunk.traceEntry
            if waitingEntry then waitingEntry.st, waitingEntry.why = "dropped", "the chat channel is not joined" end
            return true
        end
    end
    local ok, result = pcall(C_ChatInfo.SendAddonMessage, prefixOf(channel), queuedChunk.text, queuedChunk.channel, resolvedTarget)
    if ok and type(result) == "number" and result == Channel.THROTTLE_RESULT_CODE then return false end
    local delivered, reason = Channel.InterpretResult(ok, result)
    local traceEntry = queuedChunk.traceEntry
    if reason == "AddOnMessageLockdown" then
        -- expected in combat in an instance: the chunk stays first and the queue waits (Channel.Waiting)
        Channel.shared.refusedAt = lib.Utility.Now()
        if traceEntry then traceEntry.why = "waiting: AddOnMessageLockdown" end
        log.Debug("communication.send", "the client refused an addon message in a lockdown; it waits",
            { channel = queuedChunk.channel, messageType = traceEntry and traceEntry.mt })
        return false
    end
    if open and reason == "ChannelThrottle" and (queuedChunk.retries or 0) < Channel.CHANNEL_THROTTLE_RETRIES then
        queuedChunk.retries = (queuedChunk.retries or 0) + 1
        channel.queue[#channel.queue + 1] = queuedChunk   -- the caller removes the first one
        return true
    end
    if traceEntry then
        if resolvedTarget ~= queuedChunk.target then traceEntry.via = resolvedTarget end
        if delivered then
            traceEntry.sentParts = (traceEntry.sentParts or 0) + 1
            if traceEntry.st == "queued" and traceEntry.sentParts >= (traceEntry.parts or 1) then traceEntry.st = "sent" end
        else
            traceEntry.st, traceEntry.why = "failed", reason
        end
    end
    if not delivered then
        channel.sendFailures = channel.sendFailures + 1
        channel.lastSendFailureAt = lib.Utility.Now()
        -- a stranger who logged out is everyday life, not an error of the addon
        local write = open and log.Debug or log.Error
        write("communication.send", "the client refused an addon message",
            { reason = reason, channel = queuedChunk.channel, target = resolvedTarget, messageType = traceEntry and traceEntry.mt })
        -- a lost HELLO would leave the guild on my old revision (and build) until my next change: one more when the
        -- interval is over (SendDueHello), which also carries every change since
        if traceEntry and traceEntry.mt == "HELLO" and not channel.helloDueAt then
            channel.helloDueAt = lib.Utility.Now() + Channel.HELLO_INTERVAL_SECONDS
        end
    end
    channel.chunksSent = channel.chunksSent + 1
    if open and not delivered and open.onSendFailed then
        open.onSendFailed(reason, queuedChunk.channel, queuedChunk.target, traceEntry and traceEntry.mt)
    end
    return true
end

-- Drops every waiting whisper to `target` (the roster shows them offline).
---@param channel table
---@param target string
function Channel.DropWhispersTo(channel, target)
    local removedCount = Channel.RemoveWaiting(channel, function(_, waitingChunk)
        return waitingChunk.channel == "WHISPER" and waitingChunk.target == target
    end, "dropped", "recipient offline (guild roster)")
    if removedCount == 0 then table.remove(channel.queue, 1) end   -- a chunk without trace entry: drop it alone
    channel.options.log.Debug("communication.send", "whispers to a member who went offline were dropped",
        { target = target, chunks = math.max(1, removedCount) })
end

-- Sends up to `maximumChunks` queued chunks of one channel while shared tokens last. Returns false when throttled or
-- waiting out a lockdown.
-- Whispers to a member the roster shows offline are dropped on the way (they cost no token).
---@param channel table
---@param maximumChunks? integer
---@return boolean notThrottled
function Channel.SendQueued(channel, maximumChunks)
    local shared = Channel.shared
    local now = lib.Utility.Now()
    if #channel.queue > 0 then Channel.DropStale(channel, now) end
    if Channel.Waiting(channel, now) then return false end   -- nothing leaves in a lockdown (the wait is shared); tokens stay
    local sentCount = 0
    while shared.tokens >= 1 and #channel.queue > 0 and (not maximumChunks or sentCount < maximumChunks) do
        local queuedChunk = channel.queue[1]
        if queuedChunk.channel == "WHISPER" and Channel.RecipientOffline(channel, queuedChunk.target) then
            Channel.DropWhispersTo(channel, queuedChunk.target)
        else
            if not Channel.SendChunk(channel, queuedChunk) then   -- throttled or held: the chunk stays first, retry later
                shared.tokens = 0
                return false
            end
            table.remove(channel.queue, 1)
            shared.tokens = shared.tokens - 1
            sentCount = sentCount + 1
        end
    end
    return true
end

-- Sends the queued chunks of every active channel while tokens last, one chunk per channel in turn (fair share).
function Channel.SendAll()
    local active = {}
    for _, channel in ipairs(Channel.shared.channels) do
        if channel.active and #channel.queue > 0 then active[#active + 1] = channel end
    end
    while Channel.shared.tokens >= 1 and #active > 0 do
        local stillQueued = {}
        for _, channel in ipairs(active) do
            if Channel.shared.tokens < 1 then break end
            if not Channel.SendQueued(channel, 1) then return end
            if #channel.queue > 0 then stillQueued[#stillQueued + 1] = channel end
        end
        active = stillQueued
    end
end

------------------------------------------------------------------ inbound

---@param channel table
---@param chatChannel string
---@param sender string|nil
---@param raw string
---@param reason string
local function traceRejection(channel, chatChannel, sender, raw, reason)
    -- rejections can arrive once per chunk; one trace entry per (sender, reason) every 30 s is enough to see them
    local rejectionKey = tostring(sender) .. "|" .. reason
    local now = lib.Utility.Now()
    if channel.lastRejectionTraced[rejectionKey] and now - channel.lastRejectionTraced[rejectionKey] < 30 then return end
    if channel.options.open and lib.Utility.Count(channel.lastRejectionTraced) >= Channel.OPEN_REJECTIONS_REMEMBERED then
        channel.lastRejectionTraced = {}
    end
    channel.lastRejectionTraced[rejectionKey] = now
    channel.options.trace.Add({ dir = "in", ch = chatChannel, peer = sender, raw = raw, st = "rejected", why = reason })
end

-- One notice per kind per session; the sender is only recorded (bounded), never printed.
---@param channel table
---@param kind HintKind
---@param sender string
local function noteIncompatiblePeer(channel, kind, sender)
    channel.rejected = channel.rejected + (kind == "newer-minor" and 0 or 1)
    if not lib.Guard.Note(channel.hints, kind, sender) then return end
    channel.options.log.Warning("communication.version",
        channel.options.open and "a player runs an incompatible or newer version" or "a guild member runs an incompatible or newer version",
        { kind = kind, sender = sender })
    if channel.options.onIncompatible then channel.options.onIncompatible(kind, sender) end
end

-- Whether an open channel has room for one more incomplete message of `sender`.
---@param channel table
---@param sender string
---@param partCount integer
---@return boolean
local function hasBufferRoom(channel, sender, partCount)
    if partCount > Channel.OPEN_MAXIMUM_PARTS then return false end
    local total, ofSender = 0, 0
    for _, buffer in pairs(channel.buffers) do
        total = total + 1
        if buffer.sender == sender then ofSender = ofSender + 1 end
    end
    return total < Channel.OPEN_BUFFERS and ofSender < Channel.OPEN_BUFFERS_PER_SENDER
end

-- One accepted chunk: buffered until its message is complete, then decoded and handed to Sync.
---@param channel table
---@param text string
---@param sender string canonical
---@param chatChannel string
---@param raw string the sender as the client reported it
function Channel.OnChunk(channel, text, sender, chatChannel, raw)
    local codec, trace, log = channel.options.codec, channel.options.trace, channel.options.log
    local protocol = codec.protocol
    local header, reason = codec.ParseHeader(text)
    if not header then
        if reason == "legacy" then noteIncompatiblePeer(channel, "older", sender) end   -- builds without a version in the header
        traceRejection(channel, chatChannel, sender, raw, reason == "legacy" and "legacy 0.1/0.2 header" or "malformed chunk header")
        return
    end
    if header.major ~= protocol.major then
        noteIncompatiblePeer(channel, codec.Compatibility(header.major, header.minor), sender)   -- before any buffer is allocated
        traceRejection(channel, chatChannel, sender, raw, ("protocol %d.%d, mine %d.%d"):format(header.major, header.minor,
            protocol.major, protocol.minor))
        return
    end
    if codec.Compatibility(header.major, header.minor) == "newer-minor" then noteIncompatiblePeer(channel, "newer-minor", sender) end
    channel.chunksReceived = channel.chunksReceived + 1
    local bufferKey = sender .. ":" .. header.transferID
    local buffer = channel.buffers[bufferKey]
    if not buffer or buffer.partCount ~= header.partCount then
        if channel.options.open and not hasBufferRoom(channel, sender, header.partCount) then
            traceRejection(channel, chatChannel, sender, raw, "too many or too long incomplete messages")
            return
        end
        buffer = { partCount = header.partCount, parts = {}, receivedCount = 0, startedAt = lib.Utility.Now(), sender = sender,
            channel = chatChannel, raw = raw }
        channel.buffers[bufferKey] = buffer
    end
    if not buffer.parts[header.partIndex] then
        buffer.parts[header.partIndex] = header.payload
        buffer.receivedCount = buffer.receivedCount + 1
    end
    if buffer.receivedCount == header.partCount then
        channel.buffers[bufferKey] = nil
        local open = channel.options.open
        if open and open.admit then
            local admitted, refusal = open.admit(sender)
            if not admitted then
                channel.rejected = channel.rejected + 1
                traceRejection(channel, chatChannel, sender, raw, refusal or "refused")
                return
            end
        end
        local encoded = table.concat(buffer.parts)
        local traceEntry = trace.Add({ dir = "in", ch = chatChannel, peer = sender, raw = raw, st = "error", parts = header.partCount,
            bytes = #encoded })
        local message, decodeReason = codec.Decode(encoded)
        if message then
            traceEntry.mt, traceEntry.info = message.t, trace.Summarize(message)
            local status, handlerReason = channel.sync:OnMessage(message, sender)
            traceEntry.st, traceEntry.why = status or "ok", handlerReason
        else
            channel.sync.statistics.dropped = channel.sync.statistics.dropped + 1
            local write = open and log.Debug or log.Warning   -- strangers must not fill the journal
            write("communication.receive", "a received message could not be decoded",
                { sender = sender, reason = decodeReason, bytes = #encoded })
            traceEntry.why = "decode: " .. tostring(decodeReason)
        end
    end
end

-- Entry point for CHAT_MSG_ADDON. The gate runs FIRST: nothing from outside the guild is parsed, buffered or answered.
---@param channel table
---@param prefix string
---@param text string
---@param chatChannel string
---@param rawSender string
function Channel.OnAddonMessage(channel, prefix, text, chatChannel, rawSender)
    if prefix ~= prefixOf(channel) or not channel.active or type(text) ~= "string" or type(rawSender) ~= "string" then return end
    if chatChannel == "GUILD" and Channel.LearnFromEcho(channel, text, rawSender) then   -- only the server-filtered guild channel teaches
        channel.lastEcho = rawSender
        return
    end
    local Utility, trace = lib.Utility, channel.options.trace
    local open = channel.options.open
    local sender = nameOf(channel, rawSender)
    if sender then Channel.NoteSeen(channel, rawSender, sender) end
    if not sender or sender == channel.options.me() then return end
    local accepted, rejectReason
    if open then
        accepted, rejectReason = open.accept(sender, chatChannel)
    else
        accepted, rejectReason = lib.Guard.Accept(chatChannel, sender, channel.roster, channel.options.guildOnly)
    end
    if not accepted then
        channel.rejected = channel.rejected + 1
        local reason = rejectReason
        if rejectReason == "whisper" then
            reason = "whisper: not used in guild-only sync"
        elseif rejectReason == "not in guild" then
            local rosterSize = Utility.Count(channel.roster)
            if rosterSize == 0 then
                reason = "whisper before the guild roster loaded"
            else
                local lookalikes = trace.RosterLookalikes(sender, channel.roster)
                reason = lookalikes
                    and ("not in roster as " .. sender .. "; roster has " .. table.concat(lookalikes, ", ") .. " (name form mismatch)")
                    or ("not in guild roster (" .. rosterSize .. " members)")
            end
        end
        traceRejection(channel, chatChannel, sender, rawSender, reason or "refused")
        return
    end
    if not open then channel.lastHeardAt[sender] = Utility.Now() end
    local ok, errorMessage = pcall(Channel.OnChunk, channel, text, sender, chatChannel, rawSender)
    if not ok then
        channel.options.log.Exception("communication.receive", "handling a received chunk failed", errorMessage,
            { sender = sender, channel = chatChannel })
        trace.Add({ dir = "in", ch = chatChannel, peer = sender, raw = rawSender, st = "error", why = "chunk: " .. tostring(errorMessage) })
    end
end

------------------------------------------------------------------ identity

-- My name as this client builds it must be the form the roster and the other clients use: the whisper gate, the record
-- requests ("send me YOUR record") and the record check ("record name == sender") all compare those strings. If the roster
-- does not contain my name, every whisper-based sync fails silently: warn once, loudly.
---@param channel table
---@return boolean|nil inRoster nil while the roster is unknown
function Channel.CheckIdentity(channel)
    local rosterSize = lib.Utility.Count(channel.roster)
    if rosterSize == 0 then return nil end
    local myName = channel.options.me()
    if channel.roster[myName] then return true end
    local trace = channel.options.trace
    local lookalikes = trace.RosterLookalikes(myName, channel.roster)
    local reason = lookalikes and ("roster lists me as " .. table.concat(lookalikes, ", ")) or ("not found among " .. rosterSize .. " roster names")
    trace.System("warn", "identity: my name " .. tostring(myName) .. " is not in the guild roster", reason)
    if not channel.identityWarned then
        channel.identityWarned = true
        channel.options.log.Error("communication.identity", "my character name is not in the guild roster; whisper sync will fail",
            { myName = myName, reason = reason })
        if channel.options.onIdentityProblem then channel.options.onIdentityProblem(myName, reason) end
    end
    return false
end

-- My own GUILD messages come back to me. The id in the chunk header starts with this session's salt, so an echo is
-- recognised for certain, and its raw sender is how the server spells MY name for addon senders: a different realm
-- spelling is learned as my realm (Utility.LearnMyRealm). Returns true for an echo (the caller ignores it).
---@param channel table
---@param text string
---@param rawSender string
---@return boolean isEcho
function Channel.LearnFromEcho(channel, text, rawSender)
    local salt = text:match("^%d+%.%d+|(%x%x%x%x)")
    if salt ~= ("%04x"):format(channel.salt % 65536) then return false end
    local myCharacterName = (tostring(channel.options.me())):match("^([^-]+)")
    local characterName, realmName = rawSender:match("^([^-]+)-(.+)$")
    if not characterName then return rawSender == myCharacterName end
    if characterName ~= myCharacterName then return false end
    if lib.Utility.LearnMyRealm(realmName) then
        channel.options.trace.System("info", "learned my realm spelling from my own echo", rawSender)
        channel.options.log.Information("communication.identity", "learned another spelling of my realm from my own echo", { sender = rawSender })
        -- the realm state is shared: every addon's stored names are canonicalized again
        Channel.CanonicalizeStoredNames(channel)
        for _, other in ipairs(Channel.shared.channels) do
            if other ~= channel then Channel.CanonicalizeStoredNames(other) end
        end
    end
    return true
end

-- Raw sender spellings as CHAT_MSG_ADDON delivered them, by canonical name (name check in a debug view; bounded).
---@param channel table
---@param rawSender string
---@param canonicalSender string
function Channel.NoteSeen(channel, rawSender, canonicalSender)
    if channel.seen[canonicalSender] == nil and lib.Utility.Count(channel.seen) >= 20 then return end
    channel.seen[canonicalSender] = rawSender
end

-- After a new spelling of my realm was learned: every stored and cached name is canonicalized again.
---@param channel table
---@return integer changedCount
function Channel.CanonicalizeStoredNames(channel)
    local Utility = lib.Utility
    if channel.canonicalNameVersion == Utility.realmAliasVersion then return 0 end
    channel.canonicalNameVersion = Utility.realmAliasVersion
    local changedCount = channel.options.canonicalizeStored and channel.options.canonicalizeStored() or 0
    local roster = {}
    for playerName in pairs(channel.roster) do roster[Utility.CanonicalName(playerName) or playerName] = true end
    channel.roster = roster
    if channel.sync and channel.sync.CanonicalizePulls then channel.sync:CanonicalizePulls() end
    if changedCount > 0 then
        local me = channel.options.me()
        channel.options.trace.System("info", "names normalized", ("%d stored names rewritten, me=%s"):format(changedCount, tostring(me)))
        channel.options.log.Information("communication.names", "stored player names were normalized", { count = changedCount, me = me })
    end
    return changedCount
end

-- Takes the current guild roster, normalizes names, checks my identity and lets the addon drop records of players who left.
---@param channel table
function Channel.PruneRoster(channel)
    local roster = guildOf(channel).GetGuildRoster()
    local rosterSize = lib.Utility.Count(roster)
    if rosterSize == 0 then return end
    local firstRoster = lib.Utility.Count(channel.roster) == 0
    channel.roster = roster
    Channel.CanonicalizeStoredNames(channel)   -- the roster may have taught a new spelling of my realm
    if firstRoster then
        local me = channel.options.me()
        channel.options.trace.System("info", "roster loaded", ("%d members, me (%s) %s"):format(rosterSize, tostring(me),
            roster[me] and "found" or "NOT found"))
    end
    Channel.CheckIdentity(channel)
    if channel.options.onRoster then channel.options.onRoster(channel.roster) end
end

-- Incomplete transfers waiting for chunks (debug view and export), oldest first.
---@param channel table
---@return InFlightTransfer[]
function Channel.InFlight(channel)
    local transfers, now = {}, lib.Utility.Now()
    for _, buffer in pairs(channel.buffers) do
        transfers[#transfers + 1] = { sender = buffer.sender, receivedCount = buffer.receivedCount, partCount = buffer.partCount,
            ageSeconds = now - buffer.startedAt }
    end
    table.sort(transfers, function(left, right) return left.ageSeconds > right.ageSeconds end)
    return transfers
end

---@param channel table
---@param now integer
function Channel.DropStaleBuffers(channel, now)
    for bufferKey, buffer in pairs(channel.buffers) do
        if now - buffer.startedAt > Channel.STALE_BUFFER_SECONDS then
            channel.buffers[bufferKey] = nil
            -- a multi-chunk message that never completed: chunks were lost on the way
            channel.options.trace.Add({ dir = "in", ch = buffer.channel, peer = buffer.sender, raw = buffer.raw, st = "dropped",
                why = ("incomplete: got %d of %d chunks in %d s"):format(buffer.receivedCount, buffer.partCount, Channel.STALE_BUFFER_SECONDS) })
            local write = channel.options.open and channel.options.log.Debug or channel.options.log.Warning
            write("communication.receive", "an incomplete message was dropped after 60 seconds",
                { sender = buffer.sender, receivedParts = buffer.receivedCount, partCount = buffer.partCount })
        end
    end
end

------------------------------------------------------------------ HELLO

-- Broadcasts my HELLO (at most every HELLO_INTERVAL_SECONDS unless forced or at login).
---@param channel table
---@param isLogin? boolean
---@param force? boolean
function Channel.RequestHello(channel, isLogin, force)
    if not channel.active then return end
    local now = lib.Utility.Now()
    local lastHello = math.max(channel.lastHello, channel.sync and channel.sync.lastHelloAt or 0)
    if not force and not isLogin and now - lastHello < Channel.HELLO_INTERVAL_SECONDS then return end
    channel.lastHello = now
    channel.helloDueAt = nil   -- this HELLO carries every change so far
    channel.sync:Hello(isLogin)
end

-- Announces a change that peers may pull lazily (a game play): a HELLO now if the last one is old enough, else one HELLO
-- when the interval is over (SendDueHello, from the 1 s tick). Ten plays in a minute = 2-3 HELLOs.
---@param channel table
function Channel.RequestHelloSoon(channel)
    if not channel.active then return end
    local now = lib.Utility.Now()
    if now - channel.lastHello >= Channel.HELLO_INTERVAL_SECONDS then
        Channel.RequestHello(channel, false, true)
    elseif not channel.helloDueAt then
        channel.helloDueAt = channel.lastHello + Channel.HELLO_INTERVAL_SECONDS
    end
end

-- Sends the coalesced HELLO once it is due. Called every second.
---@param channel table
---@param now integer
function Channel.SendDueHello(channel, now)
    if channel.active and channel.helloDueAt and now >= channel.helloDueAt then
        Channel.RequestHello(channel, false, true)
    end
end

------------------------------------------------------------------ build versions in HELLO

-- Nothing else on the wire says which build a member runs: the chunk header carries only the protocol version, and a fix
-- that changes no message looks the same from both builds. Every HELLO therefore
-- carries `ver` = "<addon version>/<active LibGuildSync MINOR>" ("1.0.1/3"), an optional field older clients of the same
-- protocol major ignore. Received tags are kept per sender for this session and noted in the HELLO's trace line.
Channel.MAXIMUM_VERSION_LENGTH = 32
Channel.MAXIMUM_PEER_VERSIONS = 200

---@param channel table
---@return string
function Channel.VersionTag(channel)
    return tostring((channel.options or {}).version or "?") .. "/" .. tostring(lib.MINOR)
end

-- A peer's tag, or nil when it is missing or not a short plain version string (it reaches the trace and the UI).
---@param value any
---@return string|nil
function Channel.SanitizeVersionTag(value)
    if type(value) ~= "string" or value == "" or #value > Channel.MAXIMUM_VERSION_LENGTH then return nil end
    if not value:match("^[%w%.%-%+/_]+$") then return nil end
    return value
end

---@param channel table
---@param sync table
local function addVersionHook(channel, sync)
    if type(sync) ~= "table" or type(sync.AddHelloHook) ~= "function" then return end
    channel.peerVersions = channel.peerVersions or {}   -- a channel built by a MINOR 2 copy before the upgrade has none
    sync:AddHelloHook({
        build = function(_, message) message.ver = Channel.VersionTag(channel) end,
        handle = function(_, message, sender, notes)
            if message.ver == nil then notes[#notes + 1] = "version: not sent (a build before the version field)" return end
            local versionTag = Channel.SanitizeVersionTag(message.ver)
            if not versionTag then notes[#notes + 1] = "version: invalid, ignored" return end
            notes[#notes + 1] = "version " .. versionTag
            if channel.peerVersions[sender] == nil and lib.Utility.Count(channel.peerVersions) >= Channel.MAXIMUM_PEER_VERSIONS then return end
            channel.peerVersions[sender] = { ver = versionTag, t = lib.Utility.Now() }
        end,
    })
end

-- "Name 1.0.1/3" per member whose HELLO was seen this session, sorted by name; members that sent no version are absent.
---@param channel table
---@return { name: string, ver: string, t: integer }[]
function Channel.PeerVersions(channel)
    local rows = {}
    for playerName, entry in pairs(channel.peerVersions or {}) do rows[#rows + 1] = { name = playerName, ver = entry.ver, t = entry.t } end
    table.sort(rows, function(left, right) return left.name < right.name end)
    return rows
end

------------------------------------------------------------------ status

---@class ChannelStatus
---@field active boolean
---@field guildOnly boolean
---@field waiting boolean the queue waits out a lockdown (combat in an instance)
---@field queuedChunks integer chunks waiting to be sent
---@field queuedMessages integer messages those chunks belong to
---@field queuedAnswers integer of those messages, record answers (the replaceable types)
---@field estimatedSeconds integer about how long the queue takes at the refill rate
---@field oldestQueuedSeconds integer age of the oldest waiting chunk (0 when none)
---@field inFlight integer incomplete received transfers
---@field partsReceived integer chunks received of those transfers
---@field partsTotal integer chunks those transfers have in all
---@field lastHelloAt? integer when my last HELLO went out
---@field lastHeardAt? integer when the last message from a member arrived
---@field sendFailures integer chunks the client refused this session
---@field lastSendFailureAt? integer
---@field rejected integer inbound chunks rejected this session
---@field peersSeen integer members whose HELLO carried a build version this session
---@field peersOlder integer members on an older protocol (cannot sync)
---@field peersNewer integer members on a newer protocol (cannot sync)

-- How far the transport has got, for a status display. Pure: reads plain fields, and a channel built by an older copy
-- of the library (fields missing) gives zeros instead of an error.
---@param channel table
---@param now integer
---@return ChannelStatus
function Channel.Status(channel, now)
    local replaceableTypes = channel.options and channel.options.replaceableTypes or {}
    local status = { active = channel.active == true, guildOnly = (channel.options and channel.options.guildOnly) == true,
        queuedChunks = 0, queuedMessages = 0, queuedAnswers = 0, estimatedSeconds = 0, oldestQueuedSeconds = 0, inFlight = 0,
        waiting = channel.waitingSince ~= nil, partsReceived = 0, partsTotal = 0, sendFailures = channel.sendFailures or 0, lastSendFailureAt = channel.lastSendFailureAt,
        rejected = channel.rejected or 0, peersSeen = 0, peersOlder = 0, peersNewer = 0 }
    local seenEntries = {}
    for _, queuedChunk in ipairs(channel.queue or {}) do
        status.queuedChunks = status.queuedChunks + 1
        if queuedChunk.queuedAt then status.oldestQueuedSeconds = math.max(status.oldestQueuedSeconds, now - queuedChunk.queuedAt) end
        local traceEntry = queuedChunk.traceEntry or queuedChunk
        if not seenEntries[traceEntry] then
            seenEntries[traceEntry] = true
            status.queuedMessages = status.queuedMessages + 1
            if traceEntry.mt and replaceableTypes[traceEntry.mt] then status.queuedAnswers = status.queuedAnswers + 1 end
        end
    end
    status.estimatedSeconds = math.ceil(status.queuedChunks / Channel.REFILL_PER_SECOND)
    for _, buffer in pairs(channel.buffers or {}) do
        status.inFlight = status.inFlight + 1
        status.partsReceived = status.partsReceived + (buffer.receivedCount or 0)
        status.partsTotal = status.partsTotal + (buffer.partCount or 0)
    end
    local lastHello = math.max(channel.lastHello or 0, channel.sync and channel.sync.lastHelloAt or 0)
    if lastHello > 0 then status.lastHelloAt = lastHello end
    for _, heardAt in pairs(channel.lastHeardAt or {}) do
        if not status.lastHeardAt or heardAt > status.lastHeardAt then status.lastHeardAt = heardAt end
    end
    status.peersSeen = lib.Utility.Count(channel.peerVersions)
    for _, kind in pairs(channel.hints and channel.hints.seen or {}) do
        if kind == "older" then status.peersOlder = status.peersOlder + 1
        elseif kind == "newer" then status.peersNewer = status.peersNewer + 1 end
    end
    return status
end

------------------------------------------------------------------ control

-- Idempotent; called at login and whenever guild membership may have changed. Never before the addon set `ready`
-- (until PLAYER_LOGIN the stored name can still be the previously played character).
---@param channel table
function Channel.Start(channel)
    if channel.active or not channel.ready or channel.disabled then return end
    if channel.options.open then
        channel.sync = channel.options.newSync(channel)
        channel.active = true
        channel.options.trace.System("info", "open channel started", "me=" .. tostring(channel.options.me()))
        return
    end
    local guild = guildOf(channel)
    if not guild.IsGuilded() then return end
    channel.sync = channel.options.newSync(channel)
    addVersionHook(channel, channel.sync)
    channel.active = true
    channel.roster = guild.GetGuildRoster()   -- may be empty until the first roster update; WHISPERs fail closed meanwhile
    local me, protocol, rosterSize = channel.options.me(), channel.options.codec.protocol, lib.Utility.Count(channel.roster)
    channel.options.log.Information("communication.start", "sync started",
        { me = me, version = channel.options.version, rosterSize = rosterSize })
    channel.options.trace.System("info", "sync started", ("me=%s v%s protocol %d.%d roster=%d build %s"):format(tostring(me),
        tostring(channel.options.version), protocol.major, protocol.minor, rosterSize, Channel.VersionTag(channel)))
    guild.RequestRoster()
end

-- Lets the channel run (again) and starts it when it is ready. An open channel is disabled until this call.
---@param channel table
function Channel.Enable(channel)
    channel.disabled = false
    Channel.Start(channel)
end

-- Stops the channel and forgets what waits: nothing is sent, heard or buffered, and the minute tick does not start it
-- again until Enable.
---@param channel table
function Channel.Stop(channel)
    channel.disabled = true
    channel.active = false
    channel.queue, channel.buffers, channel.lastRejectionTraced, channel.seen = {}, {}, {}, {}
    channel.helloDueAt, channel.waitingSince = nil, nil
end

-- Every second while active: due sends and pull retries, then a coalesced HELLO.
---@param channel table
---@param now integer
function Channel.Tick(channel, now)
    if not channel.active then return end
    channel.sync:Tick(now)
    Channel.SendDueHello(channel, now)
end

-- Once a minute: start late joiners, drop stale buffers, refresh the roster (5 min), anti-entropy HELLO (15 min).
---@param channel table
---@param minutesRunning integer
function Channel.Minute(channel, minutesRunning)
    if not channel.active then Channel.Start(channel) end
    if not channel.active then return end
    local now = lib.Utility.Now()
    Channel.DropStaleBuffers(channel, now)
    if not channel.options.open then
        if minutesRunning % 5 == 0 then guildOf(channel).RequestRoster() end
        if minutesRunning % 15 == 0 then Channel.RequestHello(channel, false, true) end   -- changes missed while away are found
    end
    if channel.options.onMinute then channel.options.onMinute(now, minutesRunning) end
end

-- The shared driver: pumps every channel every 0.25 s, ticks them every second.
---@param elapsedSeconds number
function Channel.Drive(elapsedSeconds)
    local shared = Channel.shared
    shared.secondsSincePump = (shared.secondsSincePump or 0) + elapsedSeconds
    if shared.secondsSincePump < 0.25 then return end
    shared.secondsSinceTick = (shared.secondsSinceTick or 0) + shared.secondsSincePump
    Channel.Refill(shared.secondsSincePump)
    shared.secondsSincePump = 0
    Channel.SendAll()
    if shared.secondsSinceTick >= 1 then
        shared.secondsSinceTick = 0
        local now = lib.Utility.Now()
        for _, channel in ipairs(shared.channels) do
            local ok, errorMessage = pcall(Channel.Tick, channel, now)
            if not ok then channel.options.log.Exception("communication.tick", "the sync tick failed", errorMessage) end
        end
    end
end

-- The shared minute ticker.
function Channel.EveryMinute()
    local shared = Channel.shared
    shared.minutesRunning = shared.minutesRunning + 1
    for _, channel in ipairs(shared.channels) do
        local ok, errorMessage = pcall(Channel.Minute, channel, shared.minutesRunning)
        if not ok then channel.options.log.Exception("communication.minute", "the minute ticker failed", errorMessage) end
    end
end

-- Registers the prefix and joins the shared driver. Call once, at ADDON_LOADED.
---@param channel table
function Channel.Initialize(channel)
    channel.salt = math.random(0, 65535)
    local prefix = prefixOf(channel)
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        local ok, result = pcall(function() return C_ChatInfo.RegisterAddonMessagePrefix(prefix) end)
        if not ok or result == false or (type(result) == "number" and result ~= 0) then
            channel.options.trace.System("warn", "prefix registration failed", tostring(result))
            channel.options.log.Error("communication.init", "the addon-message prefix could not be registered; messages will not arrive",
                { prefix = prefix, result = result })
        end
    end
    local shared = Channel.shared
    local known = false
    for _, other in ipairs(shared.channels) do if other == channel then known = true end end
    if not known then shared.channels[#shared.channels + 1] = channel end
    if not shared.driverFrame and CreateFrame then
        shared.driverFrame = CreateFrame("Frame")
        shared.driverFrame:SetScript("OnUpdate", function(_, elapsedSeconds) Channel.Drive(elapsedSeconds) end)
    end
    if not shared.ticker and C_Timer and C_Timer.NewTicker then
        shared.ticker = C_Timer.NewTicker(60, function() Channel.EveryMinute() end)
    end
end

-- A channel for one addon prefix. Every function is bound to the channel and called with a dot.
---@param options ChannelOptions
---@return table channel
function Channel.New(options)
    local channel = { options = options, active = false, ready = false, queue = {}, buffers = {}, lastHello = 0, helloDueAt = nil,
        messageCounter = 0, salt = 0, roster = {}, hints = lib.Guard.NewHints(), rejected = 0, chunksSent = 0, chunksReceived = 0,
        sendFailures = 0, identityWarned = false, canonicalNameVersion = nil, lastEcho = nil, sync = nil, seen = {},
        lastRejectionTraced = {}, peerVersions = {}, lastHeardAt = {}, disabled = options.open ~= nil, InterpretResult = Channel.InterpretResult }
    function channel.VersionTag() return Channel.VersionTag(channel) end
    function channel.PeerVersions() return Channel.PeerVersions(channel) end
    function channel.Me() return options.me() end
    function channel.Send(message, chatChannel, target) return Channel.Send(channel, message, chatChannel, target) end
    -- offline tests drive one channel's pump directly
    function channel._pump(elapsedSeconds) Channel.Refill(elapsedSeconds); Channel.SendQueued(channel) end
    function channel.OnAddonMessage(prefix, text, chatChannel, rawSender)
        return Channel.OnAddonMessage(channel, prefix, text, chatChannel, rawSender)
    end
    function channel.CheckIdentity() return Channel.CheckIdentity(channel) end
    function channel.RequestHello(isLogin, force) return Channel.RequestHello(channel, isLogin, force) end
    function channel.RequestHelloSoon() return Channel.RequestHelloSoon(channel) end
    function channel.SendDueHello(now) return Channel.SendDueHello(channel, now) end
    function channel.LearnFromEcho(text, rawSender) return Channel.LearnFromEcho(channel, text, rawSender) end
    function channel.NoteSeen(rawSender, canonicalSender) return Channel.NoteSeen(channel, rawSender, canonicalSender) end
    function channel.CanonicalizeStoredNames() return Channel.CanonicalizeStoredNames(channel) end
    function channel.PruneRoster() return Channel.PruneRoster(channel) end
    function channel.InFlight() return Channel.InFlight(channel) end
    function channel.Status(now) return Channel.Status(channel, now or lib.Utility.Now()) end
    function channel.Start() return Channel.Start(channel) end
    function channel.Stop() return Channel.Stop(channel) end
    function channel.Enable() return Channel.Enable(channel) end
    function channel.Init() return Channel.Initialize(channel) end
    return channel
end
