-- Sync engine: the generic record-pull protocol over a fake guild bus (codec round trip on every delivery).
local PROTOCOL = 1

-- One peer holding "note" records { name, rev, text }: a minimal record kind, like GuildGames' games record.
local function peer(harness, lib, bus, name, options)
    options = options or {}
    local p = { name = name, records = {}, changes = {}, log = {} }
    local log, trace, db = harness.logAndTrace(lib)
    p.db = db
    p.sync = lib.Sync.New({
        send = function(message, channel, target) bus.queue[#bus.queue + 1] = { from = name, msg = message, dist = channel, target = target } end,
        now = function() return harness.clock end,
        random = function() return 0.5 end,
        me = name, protocol = PROTOCOL, log = log, trace = trace, guildOnly = options.guildOnly,
        horizon = function() return harness.clock + 86400 end,
        onChange = function(kind) p.changes[#p.changes + 1] = kind end,
    })
    p.sync:AddRecordKind({
        name = "note", label = "note", helloField = options.helloField or "nrev", required = options.required,
        absentNote = "note: peer has none",
        requestType = "WANTN", answerType = "NOTE", recordField = "note",
        heldRevision = function(playerName) local record = p.records[playerName]; return record and record.rev or 0 end,
        myRecord = function(myName) return p.records[myName] end,
        sanitize = function(record)
            if type(record) ~= "table" or type(record.name) ~= "string" or type(record.rev) ~= "number" or type(record.text) ~= "string" then return nil end
            return { name = record.name, rev = record.rev, text = record.text }
        end,
        store = function(_, record)
            local held = p.records[record.name]
            if held and held.rev >= record.rev then return false end
            p.records[record.name] = record
            return true
        end,
    })
    p.codec = lib.Codec.New({ major = PROTOCOL, minor = 0 })
    bus.peers[name] = p
    return p
end

local function newBus() return { peers = {}, queue = {}, log = {} } end

local function pump(bus, drop)
    local guard = 0
    while #bus.queue > 0 and guard < 10000 do
        guard = guard + 1
        local item = table.remove(bus.queue, 1)
        bus.log[#bus.log + 1] = item
        local wire = bus.peers[item.from].codec.Encode(item.msg)
        for name, p in pairs(bus.peers) do
            local to = (item.dist == "GUILD" and name ~= item.from) or (item.dist == "WHISPER" and name == item.target)
            if to and not (drop and drop(item)) then
                local status, reason = p.sync:OnMessage(assert(p.codec.Decode(wire)), item.from)
                p.log[#p.log + 1] = { t = item.msg.t, status = status, reason = reason }
            end
        end
    end
end

local function advance(harness, bus, seconds, drop)
    for _ = 1, seconds do
        harness.clock = harness.clock + 1
        for _, p in pairs(bus.peers) do p.sync:Tick(harness.clock) end
        pump(bus, drop)
    end
end

local function sent(bus, messageType, dist)
    local found = {}
    for _, item in ipairs(bus.log) do
        if item.msg.t == messageType and (not dist or item.dist == dist) then found[#found + 1] = item end
    end
    return found
end

return {
    ["sync: HELLO announces the revision, the peer pulls by whisper and stores the record"] = function(harness)
        local lib = harness.library()
        local bus = newBus()
        local a, b = peer(harness, lib, bus, "A-R"), peer(harness, lib, bus, "B-R")
        a.records["A-R"] = { name = "A-R", rev = 500, text = "hi" }
        a.sync:Hello(); pump(bus)
        harness.equal(sent(bus, "HELLO")[1].msg.nrev, 500)
        harness.equal(#sent(bus, "WANTN", "WHISPER"), 1)
        advance(harness, bus, 3)
        harness.equal(b.records["A-R"].text, "hi")
        harness.equal(b.changes[1], "note")
        b.sync:Hello(); pump(bus)
        harness.equal(sent(bus, "HELLO")[2].msg.nrev, nil, "an optional field is left out when I have no record")
        harness.equal(a.log[#a.log].reason, "note: peer has none")
    end,

    ["sync: lost whispers -> retries on GUILD, the owner answers on GUILD once per revision"] = function(harness)
        local lib = harness.library()
        local bus = newBus()
        local a, b, c = peer(harness, lib, bus, "A-R"), peer(harness, lib, bus, "B-R"), peer(harness, lib, bus, "C-R")
        a.records["A-R"] = { name = "A-R", rev = 700, text = "x" }
        local function dropWhispers(item) return item.dist == "WHISPER" end
        a.sync:Hello(); pump(bus, dropWhispers)
        advance(harness, bus, 50, dropWhispers)
        harness.truthy(#sent(bus, "WANTN", "GUILD") >= 1, "retry went out on GUILD")
        harness.equal(#sent(bus, "NOTE", "GUILD"), 1, "one GUILD answer serves both")
        harness.equal(b.records["A-R"].rev, 700); harness.equal(c.records["A-R"].rev, 700)
    end,

    ["sync: a pull gives up after the last retry and a HELLO a minute later restarts it"] = function(harness)
        local lib = harness.library()
        local bus = newBus()
        local a, b = peer(harness, lib, bus, "A-R"), peer(harness, lib, bus, "B-R")
        a.records["A-R"] = { name = "A-R", rev = 900, text = "x" }
        local function dropAll(item) return item.msg.t ~= "HELLO" end
        a.sync:Hello(); pump(bus, dropAll)
        advance(harness, bus, 45 + 90 + 180 + 1, dropAll)
        harness.truthy(b.sync.pulls.note["A-R"].gaveUp, "gave up")
        harness.equal(b.db.trace[#b.db.trace].st, "warn")
        a.sync:Hello(); pump(bus, dropAll)
        harness.truthy(b.sync.pulls.note["A-R"].gaveUp, "still locked right after giving up")
        harness.clock = harness.clock + lib.Sync.GIVE_UP_RESET_SECONDS
        a.sync:Hello(); pump(bus)
        advance(harness, bus, 3)
        harness.equal(b.records["A-R"].rev, 900)
    end,

    ["sync: a record can only come from its author; invalid records are errors"] = function(harness)
        local lib = harness.library()
        local bus = newBus()
        local b = peer(harness, lib, bus, "B-R")
        local status, reason = b.sync:OnMessage({ v = PROTOCOL, t = "NOTE", note = { name = "A-R", rev = 5, text = "forged" } }, "M-R")
        harness.equal(status, "error"); harness.truthy(reason:find("note/sender mismatch", 1, true), reason)
        status, reason = b.sync:OnMessage({ v = PROTOCOL, t = "NOTE", note = { name = "M-R", rev = "x" } }, "M-R")
        harness.equal(status, "error"); harness.equal(reason, "invalid note")
        status = b.sync:OnMessage({ v = 99, t = "NOTE" }, "M-R")
        harness.equal(status, "dropped")
        status, reason = b.sync:OnMessage({ v = PROTOCOL, t = "NOPE" }, "M-R")
        harness.equal(reason, "unknown message type NOPE")
        harness.equal(b.records["A-R"], nil)
    end,

    ["sync: a required HELLO field must be a sane revision"] = function(harness)
        local lib = harness.library()
        local bus = newBus()
        local b = peer(harness, lib, bus, "B-R", { required = true, helloField = "rev" })
        local status, reason = b.sync:OnMessage({ v = PROTOCOL, t = "HELLO" }, "A-R")
        harness.equal(status, "error"); harness.equal(reason, "bad rev")
        status, reason = b.sync:OnMessage({ v = PROTOCOL, t = "HELLO", rev = 1 / 0 }, "A-R")
        harness.equal(status, "error")
        status, reason = b.sync:OnMessage({ v = PROTOCOL, t = "HELLO", rev = 0 }, "A-R")
        harness.equal(status, "ok"); harness.equal(reason, "note: peer has no record yet")
        harness.equal(b.sync:_helloMessage().rev, 0, "a required field is always sent")
    end,

    ["sync: login HELLOs are answered with a whispered HELLO, within a budget per minute"] = function(harness)
        local lib = harness.library()
        local bus = newBus()
        local b = peer(harness, lib, bus, "B-R")
        for index = 1, lib.Sync.MAXIMUM_LOGIN_REPLIES_PER_MINUTE + 3 do
            b.sync:OnMessage({ v = PROTOCOL, t = "HELLO", login = true }, "P" .. index .. "-R")
        end
        harness.equal(#b.sync.pending, lib.Sync.MAXIMUM_LOGIN_REPLIES_PER_MINUTE)
        harness.equal(b.log[1], nil)
        harness.truthy(b.sync.pending[1].channel == "WHISPER")
    end,

    ["sync: a request names me in any realm spelling; a request for someone else is ignored"] = function(harness)
        local lib = harness.library()
        local bus = newBus()
        local a = peer(harness, lib, bus, "A-R")
        a.records["A-R"] = { name = "A-R", rev = 3, text = "x" }
        local status, reason = a.sync:OnMessage({ v = PROTOCOL, t = "WANTN", names = { "Z-R" } }, "B-R")
        harness.equal(status, "ignored"); harness.truthy(reason:find("name mismatch", 1, true), reason)
        status = a.sync:OnMessage({ v = PROTOCOL, t = "WANTN", names = { "A-R" } }, "B-R")
        harness.equal(status, "ok"); harness.equal(#a.sync.pending, 1)
        harness.equal(a.sync.pending[1].message.note.rev, 3)
    end,

    -- regression: a client without any realm ignored "Dorn Vask-SomeRealm" from a member whose client reports realms
    ["sync: a client without a realm takes a request for 'me-AnyRealm' as a request for me"] = function(harness)
        local lib = harness.library()
        local savedNormalized, savedRealm = GetNormalizedRealmName, GetRealmName
        GetNormalizedRealmName, GetRealmName = function() return nil end, function() return nil end
        local ok, err = pcall(function()
            lib.Utility.NoteMyFullName("Dorn Vask")
            harness.equal(lib.Utility.CanonicalName("Dorn Vask-CAMWOWEU4Realm3PvE"), "Dorn Vask")
            harness.equal(lib.Utility.CanonicalName("Bren Fall-Other Realm"), "Bren Fall")
            local bus = newBus()
            local a = peer(harness, lib, bus, "Dorn Vask")
            a.records["Dorn Vask"] = { name = "Dorn Vask", rev = 3, text = "x" }
            local status, reason = a.sync:OnMessage({ v = PROTOCOL, t = "WANTN", names = { "Dorn Vask-CAMWOWEU4Realm3PvE" } }, "Bren Fall")
            harness.equal(status, "ok", reason); harness.equal(#a.sync.pending, 1)
        end)
        GetNormalizedRealmName, GetRealmName = savedNormalized, savedRealm
        if not ok then error(err, 0) end
    end,

    ["sync: hello hooks and custom handlers extend the protocol"] = function(harness)
        local lib = harness.library()
        local bus = newBus()
        local a, b = peer(harness, lib, bus, "A-R"), peer(harness, lib, bus, "B-R")
        local seen = {}
        a.sync:AddHelloHook({ build = function(_, message) message.extra = 42 end })
        b.sync:AddHelloHook({ handle = function(_, message, sender, notes) seen.extra = message.extra; notes[#notes + 1] = "extra seen" end })
        b.sync:AddHandler("PING", function(sync, message, sender) seen.ping = sender; sync:_note("ok", "pong") end)
        a.sync:Hello(); a.sync:_send({ t = "PING" }, "GUILD"); pump(bus)
        harness.equal(seen.extra, 42); harness.equal(seen.ping, "A-R")
        harness.truthy(b.log[1].reason:find("extra seen", 1, true))
        harness.equal(b.log[2].reason, "pong")
    end,

    ["guild-only: requests, retries and answers go on GUILD; nothing is whispered"] = function(harness)
        local lib = harness.library()
        local bus = newBus()
        local a = peer(harness, lib, bus, "A-R", { guildOnly = true })
        local b = peer(harness, lib, bus, "B-R", { guildOnly = true })
        local c = peer(harness, lib, bus, "C-R", { guildOnly = true })
        a.records["A-R"] = { name = "A-R", rev = 700, text = "x" }
        a.sync:Hello(); pump(bus)
        local requests = sent(bus, "WANTN")
        harness.equal(#requests, 2, "B and C ask")
        harness.equal(requests[1].dist, "GUILD"); harness.equal(requests[1].msg.via, nil)
        harness.equal(#requests[1].msg.names, 1); harness.equal(requests[1].msg.names[1], "A-R")
        advance(harness, bus, 3)
        harness.equal(#sent(bus, "NOTE"), 1, "one GUILD answer serves both")
        harness.equal(b.records["A-R"].rev, 700); harness.equal(c.records["A-R"].rev, 700)
        for _, item in ipairs(bus.log) do harness.equal(item.dist, "GUILD", item.msg.t .. " was whispered") end
    end,

    ["guild-only: a lost answer is asked again on GUILD after 45 s; retry timing and give-up unchanged"] = function(harness)
        local lib = harness.library()
        local bus = newBus()
        local a = peer(harness, lib, bus, "A-R", { guildOnly = true })
        local b = peer(harness, lib, bus, "B-R", { guildOnly = true })
        a.records["A-R"] = { name = "A-R", rev = 900, text = "x" }
        local function dropAll(item) return item.msg.t ~= "HELLO" end
        a.sync:Hello(); pump(bus, dropAll)
        advance(harness, bus, 44, dropAll)
        harness.equal(#sent(bus, "WANTN"), 1)
        advance(harness, bus, 1, dropAll)
        harness.equal(#sent(bus, "WANTN"), 2)
        advance(harness, bus, 90 + 180, dropAll)
        harness.equal(#sent(bus, "WANTN"), 3)
        harness.truthy(b.sync.pulls.note["A-R"].gaveUp)
        local status = b.sync:Status(harness.clock)
        harness.equal(status.kinds.note.gaveUp, 1); harness.equal(status.kinds.note.pending, 0)
    end,

    ["guild-only: three logins in 10 s get at most one HELLO per member per 30 s, each newcomer one after its login"] = function(harness)
        local lib = harness.library()
        local bus = newBus()
        local b = peer(harness, lib, bus, "B-R", { guildOnly = true })
        local helloTimes = {}
        b.sync:AddHelloHook({ build = function() helloTimes[#helloTimes + 1] = harness.clock end })
        local loginTimes = {}
        for index = 1, 3 do
            loginTimes[index] = harness.clock
            b.sync:OnMessage({ v = PROTOCOL, t = "HELLO", login = true }, "N" .. index .. "-R")
            advance(harness, bus, 4)
        end
        advance(harness, bus, 60)
        harness.truthy(#helloTimes >= 1 and #helloTimes <= 2, "hellos " .. #helloTimes)
        for index = 2, #helloTimes do harness.truthy(helloTimes[index] - helloTimes[index - 1] >= 30, "two HELLOs within 30 s") end
        for _, loginTime in ipairs(loginTimes) do
            local answered = false
            for _, helloTime in ipairs(helloTimes) do if helloTime >= loginTime then answered = true end end
            harness.truthy(answered, "login at " .. loginTime .. " got no HELLO after it")
        end
        for _, item in ipairs(bus.log) do harness.equal(item.dist, "GUILD") end
        harness.equal(#b.sync.pending, 0, "nothing left scheduled")
    end,

    ["guild-only: a login reply is skipped when my HELLO already went out after the login"] = function(harness)
        local lib = harness.library()
        local bus = newBus()
        local b = peer(harness, lib, bus, "B-R", { guildOnly = true })
        b.sync:OnMessage({ v = PROTOCOL, t = "HELLO", login = true }, "N-R")
        b.sync:Hello(false)   -- my periodic HELLO went out first
        advance(harness, bus, 11)
        harness.equal(#sent(bus, "HELLO"), 1, "only my own HELLO, no reply")
        harness.equal(#b.sync.pending, 0)
    end,

    ["sync: a cancelled pending send is dropped at its due time"] = function(harness)
        local lib = harness.library()
        local bus = newBus()
        local a = peer(harness, lib, bus, "A-R")
        a.sync:_later(1, { t = "PING" }, "GUILD")
        a.sync.pending[1].cancelled = true
        harness.equal(a.sync:Status(harness.clock).scheduled.PING, nil)
        advance(harness, bus, 3)
        harness.equal(#sent(bus, "PING"), 0)
    end,

    ["sync: status counts pulls, scheduled sends and peers whose HELLO shows a record I lack"] = function(harness)
        local lib = harness.library()
        local bus = newBus()
        local b = peer(harness, lib, bus, "B-R", { guildOnly = true })
        b.sync:OnMessage({ v = PROTOCOL, t = "HELLO", nrev = 50 }, "A-R")
        b.sync:OnMessage({ v = PROTOCOL, t = "HELLO" }, "C-R")
        harness.clock = harness.clock + 10
        local status = b.sync:Status(harness.clock)
        harness.equal(status.kinds.note.pending, 1); harness.equal(status.kinds.note.oldestSeconds, 10)
        harness.equal(status.peersHeard, 2); harness.equal(status.peersDiffering, 1)
        b.records["A-R"] = { name = "A-R", rev = 50, text = "x" }
        status = b.sync:Status(harness.clock)
        harness.equal(status.kinds.note.pending, 0); harness.equal(status.peersDiffering, 0)
        harness.clock = harness.clock + lib.Sync.PEER_HELLO_SECONDS + 1
        harness.equal(b.sync:Status(harness.clock).peersHeard, 0, "old HELLOs no longer count")
        harness.equal(type(lib.Sync.Status({ kindOrder = {}, pulls = {}, pending = {}, helloHooks = {} }, 0)), "table",
            "an engine without peer HELLOs (an older copy) gives a report")
    end,
}
