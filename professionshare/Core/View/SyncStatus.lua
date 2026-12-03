local addonName, addon = ...

-- The sync status button (pure): how far the sync has got and what is still left, from the transport's status
-- (LibGuildSync Channel.Status) and the engine's (Sync:Status). The state colours the button; the lines fill its
-- tooltip, each only when it is not zero. Only counts and times are shown, never a member's name (those are in /ps comm).
--   stuck        a pull was given up, the client refused a message in the last STUCK_FAILURE_SECONDS, or a message has
--                waited longer than STUCK_QUEUE_SECONDS
--   syncing      anything waiting, in progress or scheduled, or a member whose last HELLO shows data I lack
--   in sync      none of that
--   off          not in a guild / sync not started

---@alias SyncState "in sync"|"syncing"|"stuck"|"off"

---@class SyncStatusLine
---@field key string a stable name of the line (for tests and colours)
---@field text string localized, ready to show

---@class SyncStatusView
---@field state SyncState
---@field title string localized "Sync: ..." headline
---@field summary string one short line for the minimap tooltip
---@field left integer things still to do (messages waiting, transfers, pulls, scheduled sends)
---@field lines SyncStatusLine[]

local Text = addon.Text

---@class SyncStatusModule
local SyncStatus = {}
addon.SyncStatus = SyncStatus

---@type fun(channelStatus: ChannelStatus, syncStatus: SyncStatusReport)|nil the dev tools' fake states (UI/DevProbe.lua)
SyncStatus.devOverride = nil

SyncStatus.STUCK_FAILURE_SECONDS = 5 * 60
SyncStatus.STUCK_QUEUE_SECONDS = 120

-- the record kinds in the order the tooltip names them, with their "{n} ..." text
---@type { name: string, text: fun(): string }[]
local KIND_TEXTS = {
    { name = "char", text = function() return Text["{n} characters"] end },
    { name = "offers", text = function() return Text["{n} offers"] end },
    { name = "access", text = function() return Text["{n} keys and attunements"] end },
    { name = "rep", text = function() return Text["{n} reputations"] end },
    { name = "cds", text = function() return Text["{n} cooldowns"] end },
    { name = "feedback", text = function() return Text["{n} feedback"] end },
}

---@param seconds number
---@return string
function SyncStatus.Duration(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    if seconds < 120 then return addon.Locale.Format(Text["{n} s"], { n = seconds }) end
    if seconds < 7200 then return addon.Locale.Format(Text["{n} min"], { n = math.floor(seconds / 60) }) end
    return addon.Locale.Format(Text["{n} h"], { n = math.floor(seconds / 3600) })
end

---@param value any
---@return number
local function number(value) return tonumber(value) or 0 end

-- The view for the button. `channelStatus` and `syncStatus` may be nil or miss fields (before Start, outside a guild, a
-- channel built by an older copy of the library): the state is then "off" or the missing counts are zero.
---@param channelStatus ChannelStatus|nil
---@param syncStatus SyncStatusReport|nil
---@param now integer
---@return SyncStatusView
function SyncStatus.Build(channelStatus, syncStatus, now)
    local Format = addon.Locale.Format
    channelStatus, syncStatus = channelStatus or {}, syncStatus or {}
    local lines = {}
    ---@param key string
    ---@param text string
    local function add(key, text) lines[#lines + 1] = { key = key, text = text } end

    local queuedMessages = number(channelStatus.queuedMessages)
    if queuedMessages > 0 then
        add("sending", Format(Text["Sending: {n} messages waiting (about {time}), {answers} of them answers"], { n = queuedMessages,
            time = SyncStatus.Duration(channelStatus.estimatedSeconds), answers = number(channelStatus.queuedAnswers) }))
    end
    local inFlight = number(channelStatus.inFlight)
    if inFlight > 0 then
        add("receiving", Format(Text["Receiving: {n} transfers in progress ({got} of {total} parts)"], { n = inFlight,
            got = number(channelStatus.partsReceived), total = number(channelStatus.partsTotal) }))
    end

    local pendingPulls, gaveUp, oldestSeconds, kindTexts = 0, 0, 0, {}
    local kinds = type(syncStatus.kinds) == "table" and syncStatus.kinds or {}
    for _, kindText in ipairs(KIND_TEXTS) do
        local kindStatus = kinds[kindText.name]
        if type(kindStatus) == "table" then
            local pending = number(kindStatus.pending)
            if pending > 0 then kindTexts[#kindTexts + 1] = Format(kindText.text(), { n = pending }) end
            pendingPulls = pendingPulls + pending
            gaveUp = gaveUp + number(kindStatus.gaveUp)
            oldestSeconds = math.max(oldestSeconds, number(kindStatus.oldestSeconds))
        end
    end
    if pendingPulls > 0 then
        add("waiting", Format(Text["Waiting for records: {n} ({kinds}), the oldest for {time}"], { n = pendingPulls,
            kinds = table.concat(kindTexts, ", "), time = SyncStatus.Duration(oldestSeconds) }))
    end
    if gaveUp > 0 then add("gaveUp", Format(Text["{n} records given up (their next HELLO retries)"], { n = gaveUp })) end

    local scheduled = type(syncStatus.scheduled) == "table" and syncStatus.scheduled or {}
    local pushes, otherScheduled = number(scheduled.OPUSH), 0
    for messageType, scheduledCount in pairs(scheduled) do
        if messageType ~= "OPUSH" then otherScheduled = otherScheduled + number(scheduledCount) end
    end
    if pushes > 0 then add("orders", Format(Text["Orders: {n} pushes scheduled"], { n = pushes })) end
    if otherScheduled > 0 then add("scheduled", Format(Text["{n} more messages scheduled"], { n = otherScheduled })) end

    local peersDiffering = number(syncStatus.peersDiffering)
    if peersDiffering > 0 then add("differ", Format(Text["{n} members differ from me"], { n = peersDiffering })) end
    local peersSeen = number(channelStatus.peersSeen)
    if peersSeen > 0 then add("members", Format(Text["Members seen with the addon this session: {n}"], { n = peersSeen })) end
    local peersOlder = number(channelStatus.peersOlder)
    if peersOlder > 0 then add("older", Format(Text["On an older version (cannot sync): {n}"], { n = peersOlder })) end
    local peersNewer = number(channelStatus.peersNewer)
    if peersNewer > 0 then add("newer", Format(Text["On a newer version (cannot sync, update): {n}"], { n = peersNewer })) end

    local lastHelloAt = tonumber(channelStatus.lastHelloAt) or tonumber(syncStatus.lastHelloAt)
    if lastHelloAt then add("hello", Format(Text["Last HELLO sent {time} ago"], { time = SyncStatus.Duration(now - lastHelloAt) })) end
    local lastHeardAt = tonumber(channelStatus.lastHeardAt)
    if lastHeardAt then add("heard", Format(Text["Last message received {time} ago"], { time = SyncStatus.Duration(now - lastHeardAt) })) end
    local sendFailures = number(channelStatus.sendFailures)
    if sendFailures > 0 then add("failures", Format(Text["Send failures this session: {n}"], { n = sendFailures })) end
    local rejected = number(channelStatus.rejected)
    if rejected > 0 then add("rejected", Format(Text["Rejected messages this session: {n}"], { n = rejected })) end

    local left = queuedMessages + inFlight + pendingPulls + pushes + otherScheduled
    local lastFailureAt = tonumber(channelStatus.lastSendFailureAt)
    ---@type SyncState
    local state
    if not channelStatus.active then
        state = "off"
    elseif gaveUp > 0 or (lastFailureAt and now - lastFailureAt < SyncStatus.STUCK_FAILURE_SECONDS)
        or number(channelStatus.oldestQueuedSeconds) > SyncStatus.STUCK_QUEUE_SECONDS then
        state = "stuck"
    elseif left > 0 or peersDiffering > 0 then
        state = "syncing"
    else
        state = "in sync"
    end
    local titles = { ["in sync"] = Text["Sync: in sync"], syncing = Text["Sync: syncing"], stuck = Text["Sync: stuck"],
        off = Text["Sync: not syncing (not in a guild)"] }
    local summary = titles[state]
    if state == "syncing" and left > 0 then summary = Format(Text["Sync: {n} left"], { n = left }) end
    return { state = state, title = titles[state], summary = summary, left = left, lines = lines }
end

-- The view for this client right now (Communication and its engine); never an error.
---@param now? integer
---@return SyncStatusView
function SyncStatus.Current(now)
    now = now or addon.Utility.Now()
    local Communication = addon.Communication
    local library = LibStub and LibStub("LibGuildSync-1.0", true)
    local channelStatus, syncStatus
    if Communication and library and library.Channel and library.Channel.Status then
        local ok, result = pcall(library.Channel.Status, Communication, now)
        if ok then channelStatus = result end
        if Communication.active and Communication.sync and Communication.sync.Status then
            ok, result = pcall(Communication.sync.Status, Communication.sync, now)
            if ok then syncStatus = result end
        end
    end
    if SyncStatus.devOverride and channelStatus and channelStatus.active then
        syncStatus = syncStatus or {}
        pcall(SyncStatus.devOverride, channelStatus, syncStatus)
    end
    return SyncStatus.Build(channelStatus, syncStatus, now)
end
