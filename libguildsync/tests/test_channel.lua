-- Channel: chunking, reassembly, the guild gate, echo learning, the SHARED send bucket (spec RF2) and HELLO coalescing.

-- C_ChatInfo stub that records every SendAddonMessage call; returns 0 (Success) unless `result` says otherwise.
local function withChat(result, body)
    local saved = C_ChatInfo
    local calls = {}
    C_ChatInfo = { SendAddonMessage = function(prefix, text, channel, target)
        calls[#calls + 1] = { prefix = prefix, text = text, channel = channel, target = target }
        return result
    end, RegisterAddonMessagePrefix = function() return true end }
    local ok, errorMessage = pcall(body, calls)
    C_ChatInfo = saved
    if not ok then error(errorMessage, 0) end
end

-- the instance and combat answers of the client while `body` runs (kind "party", "raid", "none", or a secret)
local SECRET = "\0secret"
local function withInstance(kind, inCombat, body)
    local saved = { IsInInstance = IsInInstance, InCombatLockdown = InCombatLockdown, issecretvalue = issecretvalue }
    IsInInstance = function() return kind ~= "none", kind end
    InCombatLockdown = function() return inCombat end
    issecretvalue = function(value) return value == SECRET end
    local ok, errorMessage = pcall(body)
    IsInInstance, InCombatLockdown, issecretvalue = saved.IsInInstance, saved.InCombatLockdown, saved.issecretvalue
    if not ok then error(errorMessage, 0) end
end

-- ERROR lines in the journal `db`
local function errorLines(db)
    local count = 0
    for _, entry in ipairs(db.debug or {}) do
        local text = type(entry) == "table" and (entry.level or entry.l or entry[2]) or tostring(entry)
        if tostring(text):find("ERROR") or tostring(text) == "error" then count = count + 1 end
    end
    return count
end

-- A channel for `prefix` with a recording sync; `me` and `roster` as given.
local function newChannel(harness, lib, prefix, me, roster, major, extra)
    local log, trace, db = harness.logAndTrace(lib)
    extra = extra or {}
    local received = {}
    local codec = lib.Codec.New({ major = major or 1, minor = 0 })
    local channel = lib.Channel.New({
        prefix = prefix, codec = codec, log = log, trace = trace, me = function() return me end,
        priorityTypes = { HELLO = true }, replaceableTypes = extra.replaceableTypes, guildOnly = extra.guildOnly, maximumWaitSeconds = extra.maximumWaitSeconds,
        guild = { IsGuilded = function() return true end, GetGuildRoster = function() return roster or {} end, RequestRoster = function() end,
            IsOnline = extra.isOnline },
        newSync = function()
            return { statistics = { dropped = 0 }, Hello = function() received.hello = (received.hello or 0) + 1 end, Tick = function() end,
                OnMessage = function(_, message, sender) received[#received + 1] = { message = message, sender = sender }; return "ok" end }
        end,
    })
    channel.ready = true
    channel.Start()
    channel.salt = #prefix * 1000
    return channel, received, db
end

-- An open channel (players outside the guild) of `me`; `open` overrides its access functions.
local function newOpenChannel(harness, lib, me, open)
    local log, trace, db = harness.logAndTrace(lib)
    local received = {}
    open.accept = open.accept or function() return true end
    open.channelNumber = open.channelNumber or function() return 7 end
    local channel = lib.Channel.New({
        prefix = "GGDuel", codec = lib.Codec.New({ major = 1, minor = 0 }), log = log, trace = trace, me = function() return me end, open = open,
        guild = { IsGuilded = function() return false end, GetGuildRoster = function() error("an open channel asks for no roster") end,
            RequestRoster = function() error("an open channel asks for no roster") end },
        newSync = function()
            return { statistics = { dropped = 0 }, Hello = function() error("an open channel sends no HELLO") end, Tick = function() end,
                OnMessage = function(_, message, sender) received[#received + 1] = { message = message, sender = sender }; return "ok" end }
        end,
    })
    channel.ready = true
    channel.salt = #me * 1000
    return channel, received, db
end

-- delivers every chunk `calls` holds (from index `from`) to `channel` as CHAT_MSG_ADDON with `sender`
local function deliver(channel, calls, sender, from)
    for index = from or 1, #calls do
        local call = calls[index]
        channel.OnAddonMessage(call.prefix, call.text, call.channel, sender)
    end
end

return {
    ["channel: a big message is chunked, sent under the channel's prefix and reassembled"] = function(harness)
        local lib = harness.library()
        withChat(0, function(calls)
            local sender = newChannel(harness, lib, "GGames", "A-R", { ["B-R"] = true })
            local receiver, received = newChannel(harness, lib, "GGames", "B-R", { ["A-R"] = true })
            local big = {}
            for index = 1, 400 do big[index] = ("entry %d %x"):format(index, index * 7919) end
            sender.Send({ t = "GAMES", list = big }, "WHISPER", "B-R")
            harness.truthy(#sender.queue > 1, "several chunks")
            while #sender.queue > 0 do sender._pump(10) end
            for _, call in ipairs(calls) do
                harness.equal(call.prefix, "GGames")
                harness.truthy(#call.text <= 255, "chunk too long: " .. #call.text)
            end
            deliver(receiver, calls, "A-R")
            harness.equal(#received, 1)
            harness.equal(received[1].message.list[400], big[400])
            harness.equal(received[1].sender, "A-R")
        end)
    end,

    ["channel: whispers from outside the roster and foreign prefixes are dropped before parsing"] = function(harness)
        local lib = harness.library()
        withChat(0, function(calls)
            local sender = newChannel(harness, lib, "GGames", "M-R", {})
            local receiver, received, db = newChannel(harness, lib, "GGames", "B-R", { ["A-R"] = true })
            sender.Send({ t = "HELLO" }, "WHISPER", "B-R"); sender._pump(10)
            deliver(receiver, calls, "M-R")
            harness.equal(#received, 0)
            harness.equal(db.trace[#db.trace].st, "rejected")
            receiver.OnAddonMessage("PShare", calls[1].text, "GUILD", "A-R")
            harness.equal(#received, 0, "another addon's prefix is not ours")
        end)
    end,

    ["channel: another major is reported once and never buffered"] = function(harness)
        local lib = harness.library()
        withChat(0, function(calls)
            local hints = {}
            local sender = newChannel(harness, lib, "GGames", "A-R", {}, 2)
            local receiver, received = newChannel(harness, lib, "GGames", "B-R", {})
            receiver.options.onIncompatible = function(kind) hints[#hints + 1] = kind end
            sender.Send({ t = "HELLO" }, "GUILD"); sender.Send({ t = "HELLO" }, "GUILD"); sender._pump(10)
            deliver(receiver, calls, "A-R")
            harness.equal(#received, 0); harness.equal(#hints, 1); harness.equal(hints[1], "newer")
            harness.equal(next(receiver.buffers), nil)
        end)
    end,

    ["channel: one token bucket for every channel (two addons together keep the server rate)"] = function(harness)
        local lib = harness.library()
        withChat(0, function(calls)
            local first = newChannel(harness, lib, "PShare", "A-R", {})
            local second = newChannel(harness, lib, "GGames", "A-R", {})
            lib.Channel.Initialize(first); lib.Channel.Initialize(second)
            for index = 1, 10 do first.Send({ t = "X", n = index }, "GUILD"); second.Send({ t = "X", n = index }, "GUILD") end
            lib.Channel.shared.tokens = lib.Channel.BUCKET_CAPACITY
            lib.Channel.SendAll()
            harness.equal(#calls, lib.Channel.BUCKET_CAPACITY, "the burst is shared")
            local prefixes = {}
            for _, call in ipairs(calls) do prefixes[call.prefix] = (prefixes[call.prefix] or 0) + 1 end
            harness.truthy(prefixes.PShare and prefixes.GGames, "both channels get a turn")
            lib.Channel.Refill(1); lib.Channel.SendAll()
            harness.equal(#calls, lib.Channel.BUCKET_CAPACITY, "less than one token after 1 s at 0.9/s")
            lib.Channel.Refill(10); lib.Channel.SendAll()
            harness.equal(#calls, 2 * lib.Channel.BUCKET_CAPACITY, "refill is capped at the burst")
        end)
    end,

    ["channel: a throttled send stays queued and empties the bucket"] = function(harness)
        local lib = harness.library()
        withChat(lib.Channel.THROTTLE_RESULT_CODE, function(calls)
            local channel = newChannel(harness, lib, "GGames", "A-R", {})
            channel.Send({ t = "X" }, "GUILD")
            channel._pump(10)
            harness.equal(#channel.queue, 1); harness.equal(lib.Channel.shared.tokens, 0)
            harness.equal(#calls, 1)
        end)
    end,

    ["channel: my own GUILD echo is recognised and teaches my realm spelling to every channel"] = function(harness)
        local lib = harness.library()
        local saved = GetNormalizedRealmName
        GetNormalizedRealmName = function() return "MyRealm" end
        local ok, errorMessage = pcall(withChat, 0, function(calls)
            local renamed = 0
            local first = newChannel(harness, lib, "PShare", "Me-MyRealm", {})
            local second = newChannel(harness, lib, "GGames", "Me-MyRealm", {})
            second.options.canonicalizeStored = function() renamed = renamed + 1; return 0 end
            lib.Channel.Initialize(first); lib.Channel.Initialize(second)
            first.Send({ t = "HELLO" }, "GUILD"); first._pump(10)
            first.OnAddonMessage("PShare", calls[1].text, "GUILD", "Me-Other Spelling")
            harness.equal(first.lastEcho, "Me-Other Spelling")
            harness.truthy(lib.Utility.IsMyRealm("OtherSpelling"), "alias learned")
            harness.equal(renamed, 1, "the other addon re-keyed its names too")
        end)
        GetNormalizedRealmName = saved
        if not ok then error(errorMessage, 0) end
    end,

    -- every HELLO names the sender's build, the receiver keeps it per member and notes it in the trace
    ["channel: HELLO carries the build ('<addon version>/<MINOR>'), the receiver records it per member"] = function(harness)
        local lib = harness.library()
        withChat(0, function(calls)
            local function realChannel(me, version)
                local log, trace = harness.logAndTrace(lib)
                local channel
                channel = lib.Channel.New({
                    prefix = "PShare", codec = lib.Codec.New({ major = 2, minor = 3 }), log = log, trace = trace, version = version,
                    me = function() return me end, priorityTypes = { HELLO = true },
                    guild = { IsGuilded = function() return true end, GetGuildRoster = function() return { ["A-R"] = true, ["B-R"] = true } end,
                        RequestRoster = function() end },
                    newSync = function(self)
                        return lib.Sync.New({ send = self.Send, now = function() return harness.clock end, random = function() return 0 end,
                            me = me, protocol = 2, log = log, trace = trace })
                    end,
                })
                channel.ready = true
                channel.Start()
                return channel, trace
            end
            local sender = realChannel("A-R", "1.0.1")
            local receiver, receiverTrace = realChannel("B-R", "1.0.1")
            harness.equal(sender.VersionTag(), "1.0.1/" .. lib.MINOR)
            sender.sync:Hello()
            while #sender.queue > 0 do sender._pump(10) end
            deliver(receiver, calls, "A-R")
            local rows = receiver.PeerVersions()
            harness.equal(#rows, 1); harness.equal(rows[1].name, "A-R"); harness.equal(rows[1].ver, "1.0.1/" .. lib.MINOR)
            local helloEntry = receiverTrace.List("in")[1]
            harness.truthy(helloEntry and tostring(helloEntry.why):find("version 1.0.1/" .. lib.MINOR, 1, true), tostring(helloEntry and helloEntry.why))
            -- an older build sends no version; a garbage tag is not stored
            harness.equal(lib.Channel.SanitizeVersionTag("1.0.0|cffff0000x"), nil)
            harness.equal(lib.Channel.SanitizeVersionTag(string.rep("1", 40)), nil)
            harness.equal(lib.Channel.SanitizeVersionTag(5), nil)
            local status, reason = receiver.sync:OnMessage({ v = 2, t = "HELLO", ver = "evil|r" }, "C-R")
            harness.equal(status, "ok"); harness.truthy(reason:find("version: invalid", 1, true), reason)
            status, reason = receiver.sync:OnMessage({ v = 2, t = "HELLO" }, "D-R")
            harness.truthy(reason:find("version: not sent", 1, true), reason)
            harness.equal(#receiver.PeerVersions(), 1)
        end)
    end,

    ["channel: HELLOs are coalesced to one per interval"] = function(harness)
        local lib = harness.library()
        withChat(0, function()
            local channel, received = newChannel(harness, lib, "GGames", "A-R", {})
            channel.RequestHelloSoon()
            harness.equal(received.hello, 1)
            for _ = 1, 5 do channel.RequestHelloSoon() end
            harness.equal(received.hello, 1)
            harness.clock = harness.clock + lib.Channel.HELLO_INTERVAL_SECONDS
            channel.SendDueHello(harness.clock)
            harness.equal(received.hello, 2)
            channel.SendDueHello(harness.clock + 100)
            harness.equal(received.hello, 2, "nothing due")
        end)
    end,

    ["channel: in combat in a dungeon nothing is sent; after the fight everything goes out, no error"] = function(harness)
        local lib = harness.library()
        withInstance("party", true, function()
            withChat(0, function(calls)
                local channel, _, db = newChannel(harness, lib, "GGames", "A-R", {})
                channel.Send({ t = "WANTG", names = { "B-R" } }, "GUILD")
                channel.Send({ t = "DUEL", k = "pz" }, "GUILD")
                lib.Channel.shared.tokens = lib.Channel.BUCKET_CAPACITY
                lib.Channel.SendQueued(channel)
                harness.equal(#calls, 0, "nothing handed to the client in a lockdown")
                harness.equal(#channel.queue, 2, "both wait"); harness.equal(channel.sendFailures, 0)
                harness.truthy(channel.Status(harness.clock).waiting, "the status says the messages wait")
                harness.equal(errorLines(db), 0)
                InCombatLockdown = function() return false end   -- the fight is over
                lib.Channel.shared.tokens = lib.Channel.BUCKET_CAPACITY
                lib.Channel.SendQueued(channel)
                harness.equal(#calls, 2, "both sent after the fight"); harness.equal(#channel.queue, 0)
                harness.equal(channel.Status(harness.clock).waiting, false)
                harness.equal(errorLines(db), 0)
            end)
        end)
    end,

    ["channel: in combat outside an instance, or a hidden instance answer, messages go out as usual"] = function(harness)
        local lib = harness.library()
        for _, case in ipairs({ { kind = "none", combat = true }, { kind = SECRET, combat = true } }) do
            withInstance(case.kind, case.combat, function()
                withChat(0, function(calls)
                    local channel = newChannel(harness, lib, "GGames", "A-R", {})
                    channel.Send({ t = "WANTG" }, "GUILD")
                    lib.Channel.shared.tokens = lib.Channel.BUCKET_CAPACITY
                    lib.Channel.SendQueued(channel)
                    harness.equal(#calls, 1, "sent (" .. tostring(case.kind):gsub("%z", "") .. ")")
                end)
            end)
        end
    end,

    ["channel: a message the client refuses (lockdown) waits, is tried again later, and is never logged as an error"] = function(harness)
        local lib = harness.library()
        local result = 11   -- AddOnMessageLockdown, where the instance check did not predict it
        local saved = C_ChatInfo
        local calls = {}
        C_ChatInfo = { SendAddonMessage = function(_, text) calls[#calls + 1] = text; return result end,
            RegisterAddonMessagePrefix = function() return true end }
        local ok, errorMessage = pcall(function()
            local channel, received, db = newChannel(harness, lib, "GGames", "A-R", {})
            channel.Send({ t = "HELLO" }, "GUILD")
            channel.Send({ t = "OTHER" }, "GUILD")
            lib.Channel.shared.tokens = lib.Channel.BUCKET_CAPACITY
            lib.Channel.SendQueued(channel)
            harness.equal(#calls, 1, "one try"); harness.equal(#channel.queue, 2, "both wait")
            harness.equal(channel.sendFailures, 0, "no failure counted"); harness.equal(errorLines(db), 0, "no ERROR line")
            harness.equal(channel.helloDueAt, nil, "the waiting HELLO needs no extra one")
            lib.Channel.shared.tokens = lib.Channel.BUCKET_CAPACITY
            lib.Channel.SendQueued(channel)
            harness.equal(#calls, 1, "no new try before the retry time")
            harness.clock = harness.clock + lib.Channel.LOCKDOWN_RETRY_SECONDS
            lib.Channel.shared.tokens = lib.Channel.BUCKET_CAPACITY
            lib.Channel.SendQueued(channel)
            harness.equal(#calls, 2, "tried again after the retry time"); harness.equal(#channel.queue, 2, "refused again: still waiting")
            result = 0   -- the lockdown is over
            harness.clock = harness.clock + lib.Channel.LOCKDOWN_RETRY_SECONDS
            lib.Channel.shared.tokens = lib.Channel.BUCKET_CAPACITY
            lib.Channel.SendQueued(channel)
            harness.equal(#channel.queue, 0, "both sent after the lockdown"); harness.equal(channel.sendFailures, 0)
            harness.equal(errorLines(db), 0); harness.equal(received.hello, nil, "no HELLO rebuilt: the waiting one went out")
            result = 9   -- GeneralError: a real failure is still an error
            channel.Send({ t = "OTHER" }, "GUILD")
            lib.Channel.shared.tokens = lib.Channel.BUCKET_CAPACITY
            lib.Channel.SendQueued(channel)
            harness.equal(#channel.queue, 0); harness.equal(channel.sendFailures, 1); harness.equal(errorLines(db), 1)
        end)
        C_ChatInfo = saved
        if not ok then error(errorMessage, 0) end
    end,

    ["channel: a newer HELLO replaces one still waiting and keeps its login flag"] = function(harness)
        local lib = harness.library()
        withInstance("raid", true, function()
            withChat(0, function(calls)
                local channel = newChannel(harness, lib, "GGames", "A-R", {})
                local receiver, received = newChannel(harness, lib, "GGames", "B-R", { ["A-R"] = true })
                channel.Send({ t = "HELLO", login = true, rev = 1 }, "GUILD")
                channel.Send({ t = "HELLO", rev = 2 }, "GUILD")
                channel.Send({ t = "HELLO", rev = 3 }, "GUILD")
                harness.equal(#channel.queue, 1, "one HELLO waits")
                InCombatLockdown = function() return false end
                lib.Channel.shared.tokens = lib.Channel.BUCKET_CAPACITY
                lib.Channel.SendQueued(channel)
                deliver(receiver, calls, "A-R")
                harness.equal(#received, 1)
                harness.equal(received[1].message.rev, 3, "the newest goes out")
                harness.equal(received[1].message.login, true, "the login flag of the replaced one is kept")
            end)
        end)
    end,

    ["channel: a message that waited longer than its type allows is dropped, not sent late"] = function(harness)
        local lib = harness.library()
        withInstance("party", true, function()
            withChat(0, function(calls)
                local channel, _, db = newChannel(harness, lib, "PShare", "A-R", {}, nil, { maximumWaitSeconds = { DROP = 900 } })
                channel.Send({ t = "DROP", item = 1 }, "GUILD")
                channel.Send({ t = "OPUSH", id = 1 }, "GUILD")
                harness.clock = harness.clock + 901
                InCombatLockdown = function() return false end
                lib.Channel.shared.tokens = lib.Channel.BUCKET_CAPACITY
                lib.Channel.SendQueued(channel)
                harness.equal(#calls, 1, "only the message without a short limit goes out")
                harness.equal(errorLines(db), 0, "a stale drop is no error")
                channel.Send({ t = "OPUSH", id = 2 }, "GUILD")
                harness.clock = harness.clock + lib.Channel.MAXIMUM_WAIT_SECONDS + 1
                lib.Channel.shared.tokens = lib.Channel.BUCKET_CAPACITY
                lib.Channel.SendQueued(channel)
                harness.equal(#calls, 1, "every type has an upper limit"); harness.equal(#channel.queue, 0)
            end)
        end)
    end,

    ["channel: not in a guild -> not started, sends are ignored"] = function(harness)
        local lib = harness.library()
        local log, trace = harness.logAndTrace(lib)
        local channel = lib.Channel.New({ prefix = "GGames", codec = lib.Codec.New({ major = 1, minor = 0 }), log = log, trace = trace,
            me = function() return "A-R" end, guild = { IsGuilded = function() return false end },
            newSync = function() error("must not start") end })
        channel.ready = true
        channel.Start()
        harness.equal(channel.active, false)
        channel.Send({ t = "HELLO" }, "GUILD")
        harness.equal(#channel.queue, 0)
        channel.RequestHelloSoon()
    end,

    ["channel: the pump resolves whisper targets with Utility.WhisperTarget"] = function(harness)
        local lib = harness.library()
        local saved = GetNormalizedRealmName
        GetNormalizedRealmName = function() return "MyRealm" end
        local ok, errorMessage = pcall(withChat, 0, function(calls)
            local channel = newChannel(harness, lib, "GGames", "A-MyRealm", {})
            channel.Send({ t = "X" }, "WHISPER", "Peer-MyRealm"); channel._pump(10)
            harness.equal(calls[1].target, "Peer", "same realm: the name alone")
        end)
        GetNormalizedRealmName = saved
        if not ok then error(errorMessage, 0) end
    end,

    ["channel: a newer record answer to the same recipient replaces the one still waiting (none of it sent)"] = function(harness)
        local lib = harness.library()
        withChat(0, function(calls)
            local sender, _, db = newChannel(harness, lib, "PShare", "A-R", { ["B-R"] = true, ["C-R"] = true }, nil,
                { replaceableTypes = { SNAP = true } })
            local function big(rev) local list = {} for index = 1, 300 do list[index] = ("%d-%d"):format(rev, index) end return list end
            sender.Send({ t = "SNAP", rev = 1, list = big(1) }, "WHISPER", "B-R")
            local firstChunks = #sender.queue
            harness.truthy(firstChunks > 1, "several chunks")
            sender.Send({ t = "SNAP", rev = 1, list = big(1) }, "WHISPER", "C-R")
            sender.Send({ t = "OPUSH", list = { 1 } }, "WHISPER", "B-R")
            sender.Send({ t = "SNAP", rev = 2, list = big(2) }, "WHISPER", "B-R")
            local toB, opush = 0, 0
            for _, chunk in ipairs(sender.queue) do
                if chunk.target == "B-R" and chunk.traceEntry.mt == "SNAP" then toB = toB + 1 end
                if chunk.traceEntry.mt == "OPUSH" then opush = opush + 1 end
            end
            harness.equal(toB, firstChunks, "only the newer SNAP to B is queued")
            harness.equal(opush, 1, "other types are never replaced")
            harness.equal(#sender.queue, firstChunks * 2 + 1, "C's SNAP stays")
            local replaced = 0
            for _, entry in ipairs(db.trace) do if entry.st == "replaced" then replaced = replaced + 1 end end
            harness.equal(replaced, 1)
            -- once a chunk of a message went out, it is finished, not replaced (the receiver already buffers it)
            lib.Channel.shared.tokens = 2
            sender._pump(0)   -- exactly two chunks go out: the head of the queue is the SNAP to C
            sender.Send({ t = "SNAP", rev = 3, list = big(3) }, "WHISPER", "C-R")
            local started = 0
            for _, chunk in ipairs(sender.queue) do if chunk.target == "C-R" and chunk.traceEntry.mt == "SNAP" then started = started + 1 end end
            harness.equal(started, firstChunks * 2 - 2, "the partly sent SNAP stays, the new one is added")
        end)
    end,

    ["channel: whispers to a member the roster shows offline are dropped, unless heard from recently"] = function(harness)
        local lib = harness.library()
        local online = { ["B-R"] = false, ["C-R"] = false, ["D-R"] = true }
        withChat(0, function(calls)
            local sender, _, db = newChannel(harness, lib, "PShare", "A-R", { ["B-R"] = true, ["C-R"] = true, ["D-R"] = true }, nil,
                { isOnline = function(name) return online[name] end })
            -- C just sent me something: the roster is older than that, so C counts as online
            local peerC = newChannel(harness, lib, "PShare", "C-R", { ["A-R"] = true })
            local before = #calls
            peerC.Send({ t = "HELLO" }, "WHISPER", "A-R"); peerC._pump(10)
            deliver(sender, calls, "C-R", before + 1)
            local sentBefore = #calls
            sender.Send({ t = "SNAP", list = { 1 } }, "WHISPER", "B-R")
            sender.Send({ t = "SNAP", list = { 2 } }, "WHISPER", "C-R")
            sender.Send({ t = "SNAP", list = { 3 } }, "WHISPER", "D-R")
            sender.Send({ t = "SNAP", list = { 4 } }, "WHISPER", "E-R")   -- not known to the roster: sent
            sender._pump(10)
            local targets = {}
            for index = sentBefore + 1, #calls do targets[calls[index].target] = true end
            harness.equal(targets["B-R"], nil, "offline: not sent"); harness.truthy(targets["C-R"]); harness.truthy(targets["D-R"])
            harness.truthy(targets["E-R"])
            harness.equal(#sender.queue, 0, "the dropped message left the queue")
            local dropped
            for _, entry in ipairs(db.trace) do if entry.peer == "B-R" and entry.st == "dropped" then dropped = entry end end
            harness.truthy(dropped and dropped.why:find("offline"), "traced as dropped")
        end)
    end,

    ["channel: system chat lines are left alone, also when the client hands one over as a secret"] = function(harness)
        local lib = harness.library()
        local savedMatch, savedFind, savedGsub = string.match, string.find, string.gsub
        local secret = "No player named 'B-R' is currently playing."
        local touched = false
        local function guard(original)
            return function(text, ...)
                if text == secret then touched = true; error("attempt to index local 'text' (a secret string value)") end
                return original(text, ...)
            end
        end
        string.match, string.find, string.gsub = guard(savedMatch), guard(savedFind), guard(savedGsub)
        local ok, errorMessage = pcall(withChat, 0, function()
            local sender = newChannel(harness, lib, "PShare", "A-R", { ["B-R"] = true })
            lib.Channel.Initialize(sender)
            harness.equal(lib.Channel.FilterSystemMessage(nil, "CHAT_MSG_SYSTEM", secret), false, "the line stays visible")
            lib.Channel.OnSystemMessage(secret)
        end)
        string.match, string.find, string.gsub = savedMatch, savedFind, savedGsub
        if not ok then error(errorMessage, 0) end
        harness.equal(touched, false, "the line is never read")
    end,

    ["guild: the roster records who is online; unknown names are nil"] = function(harness)
        local lib = harness.library()
        local saved = { IsInGuild, GetNumGuildMembers, GetGuildRosterInfo, UnitName }
        IsInGuild = function() return true end
        GetNumGuildMembers = function() return 2 end
        GetGuildRosterInfo = function(index)
            if index == 1 then return "Anna Berg", "", 0, 60, "", "", "", "", true end
            return "Bert Stein", "", 0, 60, "", "", "", "", false
        end
        UnitName = function() return "Anna", "Berg" end
        local ok, errorMessage = pcall(function()
            lib.Guild.GetGuildRoster()
            local function canonical(name) return lib.Utility.CanonicalName(name) end
            harness.equal(lib.Guild.IsOnline(canonical("Anna Berg")), true)
            harness.equal(lib.Guild.IsOnline(canonical("Bert Stein")), false)
            harness.equal(lib.Guild.IsOnline("Nobody Here"), nil)
        end)
        IsInGuild, GetNumGuildMembers, GetGuildRosterInfo, UnitName = unpack(saved)
        if not ok then error(errorMessage, 0) end
    end,

    ["guild-only: every inbound WHISPER is rejected by the gate, even from a roster member; nothing is whispered"] = function(harness)
        local lib = harness.library()
        withChat(0, function(calls)
            local sender = newChannel(harness, lib, "GGames", "A-R", { ["B-R"] = true })
            local receiver, received, db = newChannel(harness, lib, "GGames", "B-R", { ["A-R"] = true }, nil, { guildOnly = true })
            sender.Send({ t = "HELLO" }, "WHISPER", "B-R"); sender._pump(10)
            deliver(receiver, calls, "A-R")
            harness.equal(#received, 0)
            harness.equal(db.trace[#db.trace].st, "rejected")
            harness.equal(db.trace[#db.trace].why, "whisper: not used in guild-only sync")
            local before = #calls
            receiver.Send({ t = "HELLO" }, "WHISPER", "A-R"); receiver._pump(10)
            harness.equal(#calls, before, "a guild-only channel sends no whisper")
            harness.equal(db.trace[#db.trace].st, "dropped")
            receiver.Send({ t = "HELLO" }, "GUILD"); receiver._pump(10)
            harness.equal(calls[#calls].channel, "GUILD")
            deliver(receiver, { calls[#calls] }, "A-R")
            harness.equal(#received, 1, "GUILD is accepted")
        end)
        harness.equal(select(2, lib.Guard.Accept("WHISPER", "A-R", { ["A-R"] = true }, true)), "whisper")
        harness.equal(lib.Guard.Accept("WHISPER", "A-R", { ["A-R"] = true }), true, "the option is off by default")
    end,

    ["channel status: queue, answers, estimate, in-flight transfers, failures; an old or empty channel gives zeros"] = function(harness)
        local lib = harness.library()
        withChat(0, function()
            local channel = newChannel(harness, lib, "GGames", "A-R", { ["B-R"] = true }, nil, { replaceableTypes = { NOTE = true } })
            local big = {}
            for index = 1, 300 do big[index] = ("entry %d %x"):format(index, index * 7919) end
            channel.Send({ t = "NOTE", list = big }, "GUILD")
            channel.Send({ t = "WANTN", names = { "B-R" } }, "GUILD")
            harness.clock = harness.clock + 7
            channel.buffers["B-R:1"] = { partCount = 4, parts = {}, receivedCount = 1, startedAt = harness.clock, sender = "B-R" }
            local status = channel.Status(harness.clock)
            harness.equal(status.queuedMessages, 2); harness.equal(status.queuedAnswers, 1)
            harness.truthy(status.queuedChunks > 2)
            harness.equal(status.estimatedSeconds, math.ceil(status.queuedChunks / lib.Channel.REFILL_PER_SECOND))
            harness.equal(status.oldestQueuedSeconds, 7)
            harness.equal(status.inFlight, 1); harness.equal(status.partsReceived, 1); harness.equal(status.partsTotal, 4)
            harness.equal(status.sendFailures, 0)
        end)
        local empty = lib.Channel.Status({}, harness.clock)
        harness.equal(empty.active, false); harness.equal(empty.queuedChunks, 0); harness.equal(empty.peersSeen, 0)
    end,

    ["open channel: starts without a guild, only after Enable; stopped stays stopped through the minute ticks"] = function(harness)
        local lib = harness.library()
        withChat(0, function(calls)
            local channel = newOpenChannel(harness, lib, "A", {})
            channel.Start(); channel.Send({ t = "HI" }, "CHANNEL")
            harness.equal(channel.active, false, "disabled until Enable")
            channel.Enable()
            harness.equal(channel.active, true)
            for minute = 1, 30 do lib.Channel.Minute(channel, minute) end
            channel._pump(10)
            harness.equal(#calls, 0, "no HELLO and no records")
            channel.Send({ t = "HI" }, "CHANNEL"); channel._pump(10)
            harness.equal(#calls, 1); harness.equal(calls[1].channel, "CHANNEL"); harness.equal(calls[1].target, 7)
            channel.Send({ t = "HI" }, "CHANNEL"); channel.Stop()
            harness.equal(#channel.queue, 0)
            for minute = 1, 30 do lib.Channel.Minute(channel, minute) end
            channel.Start()
            harness.equal(channel.active, false, "the minute tick must not start it again")
            channel.OnAddonMessage(calls[1].prefix, calls[1].text, "CHANNEL", "B")
            harness.equal(lib.Utility.Count(channel.buffers), 0)
            channel.Enable()
            harness.equal(channel.active, true)
        end)
    end,

    ["open channel: accept runs before parsing, admit before decoding, the sender is never completed from the roster"] = function(harness)
        local lib = harness.library()
        withChat(0, function(calls)
            local refused = {}
            local sender = newOpenChannel(harness, lib, "A", {})
            sender.Enable(); sender.Send({ t = "DUEL", k = "inv" }, "WHISPER", "Me Myself"); sender._pump(10)
            local receiver, received = newOpenChannel(harness, lib, "Me Myself", {
                accept = function(name) return name ~= "Blocked", "blocked" end,
                admit = function(name) return not refused[name], "muted" end })
            lib.Utility.SetRosterNames({ "Mira Holt" })
            receiver.Enable()
            deliver(receiver, calls, "Mira")
            harness.equal(received[1].sender, "Mira", "not the guild member Mira Holt")
            deliver(receiver, calls, "Mira Stone")
            harness.equal(received[2].sender, "Mira Stone")
            deliver(receiver, calls, "Blocked"); refused["Mira"] = true; deliver(receiver, calls, "Mira")
            harness.equal(#received, 2)
            lib.Utility.SetRosterNames({})
        end)
    end,

    ["open channel: incomplete messages are bounded per sender, in total and in length"] = function(harness)
        local lib = harness.library()
        withChat(0, function()
            local channel = newOpenChannel(harness, lib, "A", {})
            channel.Enable()
            local codec = channel.options.codec
            for sender = 1, 50 do
                for transfer = 1, 10 do
                    channel.OnAddonMessage("GGDuel", codec.Header(("%04x%x"):format(sender, transfer), 1, 2) .. "x", "WHISPER", "S" .. sender)
                end
            end
            harness.equal(lib.Utility.Count(channel.buffers), lib.Channel.OPEN_BUFFERS)
            harness.truthy(lib.Utility.Count(channel.lastRejectionTraced) <= lib.Channel.OPEN_REJECTIONS_REMEMBERED)
            harness.equal(lib.Utility.Count(channel.lastHeardAt), 0)
            channel.Stop(); channel.Enable()
            for transfer = 1, 10 do
                channel.OnAddonMessage("GGDuel", codec.Header(("%04x%x"):format(1, transfer), 1, 2) .. "x", "WHISPER", "S")
            end
            harness.equal(lib.Utility.Count(channel.buffers), lib.Channel.OPEN_BUFFERS_PER_SENDER)
            channel.OnAddonMessage("GGDuel", codec.Header("ffff1", 1, lib.Channel.OPEN_MAXIMUM_PARTS + 1) .. "x", "WHISPER", "T")
            harness.equal(lib.Utility.Count(channel.buffers), lib.Channel.OPEN_BUFFERS_PER_SENDER)
        end)
    end,

    ["open channel: a throttled chat channel is retried a few times, an offline target is reported and is no error"] = function(harness)
        local lib = harness.library()
        withChat(8, function(calls)
            local failures = {}
            local channel = newOpenChannel(harness, lib, "A", { onSendFailed = function(reason, _, target) failures[#failures + 1] = { reason, target } end })
            channel.Enable(); channel.Send({ t = "HI" }, "CHANNEL"); channel._pump(20)
            harness.equal(#calls, 1 + lib.Channel.CHANNEL_THROTTLE_RETRIES)
            harness.equal(#channel.queue, 0); harness.equal(#failures, 1); harness.equal(failures[1][1], "ChannelThrottle")
        end)
        withChat(12, function()
            local failures = {}
            local channel, _, db = newOpenChannel(harness, lib, "A", { onSendFailed = function(reason, _, target) failures[#failures + 1] = { reason, target } end })
            channel.Enable(); channel.Send({ t = "DUEL" }, "WHISPER", "B"); channel._pump(20)
            harness.equal(failures[1][1], "TargetOffline"); harness.equal(failures[1][2], "B")
            harness.equal(errorLines(db), 0)
        end)
        withChat(0, function(calls)
            local channel = newOpenChannel(harness, lib, "A", { channelNumber = function() return nil end })
            channel.Enable(); channel.Send({ t = "HI" }, "CHANNEL"); channel._pump(20)
            harness.equal(#calls, 0, "never sent to a wrong channel"); harness.equal(#channel.queue, 0)
        end)
    end,
}
