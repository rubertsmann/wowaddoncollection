local addonName, addon = ...

-- Companion duels over the guild channel: the only network piece of the duels (docs/protocol.md "Companion duels").
--   DuelRemote.Parse          one incoming DUEL message -> a clean copy, or nil and the reason (every field bounded)
--   DuelRemote.Controller     the seat of the remote player: its own seat's actions come from the network
--                             (Receive), every action of the other seat goes out as a message (Observe)
--   DuelRemote.Endpoint       one client's door: sends invites, routes incoming messages to the running session,
--                             declines what it cannot take, voids the duel when the opponent goes offline
--   DuelRemote.Loopback       two endpoints joined in memory (tests and the dev build's loop mode), through the codec
-- Pure: names, clock, sending and the session holder come from the endpoint's environment.
---@class DuelRemoteModule
local DuelRemote = {}
addon.DuelRemote = DuelRemote

DuelRemote.MESSAGE_TYPE = "DUEL"
DuelRemote.MAXIMUM_VERSION_BYTES = 32
DuelRemote.MAXIMUM_MOVES = 4
DuelRemote.MAXIMUM_TEAM_BYTES = 2048   -- a 6-fighter team message, encoded
DuelRemote.ACTIONS = { move = true, switch = true, item = true }
DuelRemote.ENDS = { forfeit = true, timeout = true, left = true, desync = true, abort = true, combat = true }
DuelRemote.KINDS = { inv = true, acc = true, dec = true, cnt = true, team = true, act = true, rep = true, ["end"] = true,
    pz = true, rs = true }
DuelRemote.STATE_REPLY_EVERY = 3   -- seconds between two corrections of the opponent's view of my pause
DuelRemote.STATE_REPEAT = 10   -- seconds between the repeats of my pause state while the duel is paused

local ID_PATTERN = "^[a-z][%w]*$"
local MAXIMUM_ID_BYTES = 24

local function other(side) return side == "a" and "b" or "a" end

---@param name any
---@param nameOf? fun(name: string): string|nil how names become keys (default: Utility.CanonicalName)
---@return string|nil
local function canonical(name, nameOf) return type(name) == "string" and (nameOf or addon.Utility.CanonicalName)(name) or nil end

-- A clean move list of a fighter (`mv`): exactly MAXIMUM_MOVES distinct known moves its creature type `typeID` may
-- know, or nil (the fighter is bad then).
---@param raw any
---@param typeID any
---@return string[]|nil
function DuelRemote.SanitizeMoves(raw, typeID)
    return addon.DuelAbilities.ValidMoves(raw, typeID)
end

-- A clean team: 1..TEAM_LIMIT sanitized fighters without holes, or nil when any entry is bad.
---@param raw any
---@return table[]|nil
function DuelRemote.SanitizeTeam(raw)
    if type(raw) ~= "table" then return nil end
    local count = #raw
    if count < 1 or count > addon.Duel.TEAM_LIMIT or addon.Utility.Count(raw) ~= count then return nil end
    local team = {}
    for index = 1, count do
        local fighter = addon.Arena.SanitizeFighter(raw[index])
        if not fighter then return nil end
        if raw[index].mv ~= nil then
            fighter.mv = DuelRemote.SanitizeMoves(raw[index].mv, fighter.ty)
            if not fighter.mv then return nil end
        end
        team[index] = fighter
    end
    return team
end

---@param value any
---@return integer|nil
local function slotOf(value) return addon.Utility.SafeInteger(value, 1, addon.Duel.TEAM_LIMIT) end

---@param value any
---@return integer|nil
local function turnOf(value) return addon.Utility.SafeInteger(value, 1, addon.Duel.TURN_LIMIT + 1) end

---@param value any
---@return integer|nil
local function checksumOf(value) return addon.Utility.SafeInteger(value, 0, 2147483647) end

-- A clean copy of an incoming DUEL message for me (`myName`), or nil and why it is dropped. A team with a bad entry
-- comes back as { k = "team", bad = true } (the duel ends as desync).
---@param message any
---@param myName string
---@param nameOf? fun(name: string): string|nil
---@return table|nil clean
---@return string|nil reason
function DuelRemote.Parse(message, myName, nameOf)
    if type(message) ~= "table" then return nil, "message" end
    local target = canonical(message.to, nameOf)
    if not target or target ~= canonical(myName, nameOf) then return nil, "not for me" end
    if not addon.Arena.ParseID(message.id) then return nil, "id" end
    local kind = message.k
    if type(kind) ~= "string" or not DuelRemote.KINDS[kind] then return nil, "kind" end
    local clean = { k = kind, id = message.id }
    if kind == "inv" then
        clean.ver = addon.Utility.CleanString(message.ver, DuelRemote.MAXIMUM_VERSION_BYTES)
        if not clean.ver then return nil, "ver" end
        if message.pz ~= nil then
            if message.pz ~= 0 and message.pz ~= 1 then return nil, "pz" end
            clean.pz = message.pz
        end
        clean.g = addon.OutsideDuels.CleanGuild(message.g)   -- only shown: a bad one is dropped alone
    elseif kind == "pz" or kind == "rs" then
        if message.o ~= nil then
            if message.o ~= 0 and message.o ~= 1 then return nil, "o" end
            clean.o = message.o
        end
    elseif kind == "dec" then
        if not addon.DuelSession.DECLINES[message.why] then return nil, "why" end
        clean.why = message.why
    elseif kind == "cnt" then
        clean.c = addon.Utility.SafeInteger(message.c, 0, addon.Duel.TEAM_LIMIT)
        if not clean.c then return nil, "c" end
    elseif kind == "team" then
        clean.f = DuelRemote.SanitizeTeam(message.f)
        if not clean.f then clean.bad = true end
    elseif kind == "act" or kind == "rep" then
        clean.n, clean.h = turnOf(message.n), checksumOf(message.h)
        if not (clean.n and clean.h) then return nil, "turn" end
        if message.sl ~= nil then
            clean.sl = slotOf(message.sl)
            if not clean.sl then return nil, "sl" end
        end
        if kind == "rep" then
            if not clean.sl then return nil, "sl" end
        else
            if not DuelRemote.ACTIONS[message.a] then return nil, "a" end
            clean.a = message.a
            if message.mv ~= nil then
                if type(message.mv) ~= "string" or #message.mv > MAXIMUM_ID_BYTES or not message.mv:match(ID_PATTERN) then
                    return nil, "mv"
                end
                clean.mv = message.mv
            end
            if clean.a == "move" and not clean.mv then return nil, "mv" end
            if clean.a == "switch" and not clean.sl then return nil, "sl" end
            if clean.a == "item" and not clean.mv then return nil, "mv" end
        end
    elseif kind == "end" then
        if not DuelRemote.ENDS[message.why] then return nil, "why" end
        clean.why = message.why
    end
    return clean
end

-- The message that tells the opponent about my action `action`, or nil when nothing is sent.
---@param session DuelSessionObject
---@param action table
---@return table|nil
function DuelRemote.MessageFor(session, action)
    local kind = action.k
    if kind == "accept" then return { k = "acc" } end
    if kind == "decline" then return { k = "dec", why = action.why } end
    if kind == "count" then return { k = "cnt", c = action.c } end
    if kind == "team" then return { k = "team", f = action.f } end
    if kind == "forfeit" then return { k = "end", why = "forfeit" } end
    if kind == "end" then return DuelRemote.ENDS[action.why] and { k = "end", why = action.why } or nil end
    local before = session.previous
    if not before then return nil end
    local checksum = addon.Duel.Checksum(before)
    if kind == "replace" then return { k = "rep", n = before.turn, sl = action.slot, h = checksum } end
    if DuelRemote.ACTIONS[kind] then
        return { k = "act", n = before.turn, a = kind, mv = action.id, sl = action.slot, h = checksum }
    end
    return nil
end

-- Lower id first: the earlier server time, then the lower inviter name (crossed invites keep the first).
---@param left string
---@param right string
---@return boolean
function DuelRemote.InviteBefore(left, right)
    local leftName, leftAt = addon.Arena.ParseID(left)
    local rightName, rightAt = addon.Arena.ParseID(right)
    if leftAt ~= rightAt then return (leftAt or 0) < (rightAt or 0) end
    return tostring(leftName) < tostring(rightName)
end

------------------------------------------------------------------ the remote seat

---@class DuelRemoteController: DuelController
---@field endpoint table
---@field opponent string canonical name
---@field side "a"|"b" the opponent's side
---@field applied table<string, boolean> keys of applied act/rep messages (a repeat is ignored)

---@param endpoint table
---@param opponent string
---@param side "a"|"b"
---@return DuelRemoteController
function DuelRemote.Controller(endpoint, opponent, side)
    local controller = { kind = "remote", remote = true, endpoint = endpoint, opponent = opponent, side = side, applied = {} }
    -- the remote player is asked through its own client: only the invite itself is a message
    function controller:Prompt(session, _, need)
        if need == "accept" then
            local environment = self.endpoint.environment
            self.endpoint:Send(session, self.opponent, { k = "inv", ver = environment.version, pz = session.pause and 1 or nil,
                g = environment.guildName and environment.guildName() or nil })
        end
    end
    function controller:Observe(session, side, action)
        if side == self.side then return end
        local message = DuelRemote.MessageFor(session, action)
        if message then self.endpoint:Send(session, self.opponent, message) end
    end
    -- Ends the duel as desync on both clients.
    function controller:Desync(session, reason)
        self.endpoint:Log("duel.desync", "a duel message did not fit my duel", { id = session.id, reason = reason })
        session:Submit(self.side, { k = "end", why = "desync" }, self)
        self.endpoint:Send(session, self.opponent, { k = "end", why = "desync" })
    end
    -- Applies a clean message of the opponent. Returns a status ("ok", "ignored") for the caller's trace.
    ---@param session DuelSessionObject
    ---@param clean table
    ---@return string status
    function controller:Receive(session, clean)
        local kind = clean.k
        if kind == "inv" then return "ignored" end
        if kind == "acc" then
            return session:Submit(self.side, { k = "accept" }, self) and "ok" or "ignored"
        elseif kind == "dec" then
            return session:Submit(self.side, { k = "decline", why = clean.why }, self) and "ok" or "ignored"
        elseif kind == "cnt" then
            return session:Submit(self.side, { k = "count", c = clean.c }, self) and "ok" or "ignored"
        elseif kind == "team" then
            if clean.bad then self:Desync(session, "team") return "ok" end
            local ownNames = self.endpoint.environment.ownNames
            if ownNames then ownNames(clean.f) end
            for _, fighter in ipairs(clean.f) do fighter.isForeign = true end   -- only here: for the nickname option
            local ok, reason = session:Submit(self.side, { k = "team", f = clean.f }, self)
            if not ok then self:Desync(session, "team " .. tostring(reason)) end
            return "ok"
        elseif kind == "pz" or kind == "rs" then
            local now = self.endpoint.environment.now()
            if kind == "pz" then session:Pause(self.side, now) else session:Resume(self.side, now) end
            -- the opponent's view of my pause is wrong (a lost message): tell my state again at once
            local mine = session.paused[other(self.side)] and 1 or 0
            local isDue = now - (self.stateRepliedAt or -math.huge) >= DuelRemote.STATE_REPLY_EVERY   -- a flood gets no echo
            if (clean.o or 0) ~= mine and session.phase ~= "ended" and isDue then
                self.stateRepliedAt = now
                self.endpoint:SendState(session)
            end
            return "ok"
        elseif kind == "end" then
            if clean.why == "forfeit" and session.phase == "fighting" then
                session:Submit(self.side, { k = "forfeit" }, self)
            else
                session:Submit(self.side, { k = "end", why = clean.why == "forfeit" and "abort" or clean.why }, self)
            end
            return "ok"
        end
        local key = table.concat({ kind, clean.n, clean.a or "", clean.mv or "", clean.sl or "", clean.h }, ":")
        if self.applied[key] then return "ignored" end
        local state = session.state
        if session.phase ~= "fighting" or not state then self:Desync(session, "phase") return "ok" end
        if clean.n ~= state.turn or clean.h ~= addon.Duel.Checksum(state) then self:Desync(session, "checksum") return "ok" end
        local action = kind == "rep" and { k = "replace", slot = clean.sl } or { k = clean.a, id = clean.mv, slot = clean.sl }
        local ok, reason = session:Submit(self.side, action, self)
        if not ok then self:Desync(session, "refused " .. tostring(reason)) return "ok" end
        self.applied[key] = true
        return "ok"
    end
    return controller
end

---@param session DuelSessionObject|nil
---@return DuelRemoteController|nil
function DuelRemote.RemoteSeat(session)
    if not session then return nil end
    for _, side in ipairs({ "a", "b" }) do
        if session.seats[side].kind == "remote" then return session.seats[side] end
    end
    return nil
end

------------------------------------------------------------------ the endpoint

---@class DuelEndpointEnvironment
---@field me fun(): string|nil my canonical name
---@field now fun(): number server time
---@field version string my addon version
---@field send fun(message: table) puts a DUEL message on the guild channel
---@field busy fun(): boolean a duel, a pick, a Survivor run or combat
---@field current fun(): DuelSessionObject|nil the session this client holds
---@field start fun(options: table): DuelSessionObject|nil, string|nil starts a session (Duels.Start)
---@field localSeat fun(side: "a"|"b", opponent: string): DuelController|nil my seat for an incoming invite (nil: decline)
---@field isOnline? fun(name: string): boolean|nil false = the roster shows the member offline or gone
---@field pauseOnCombat? fun(): boolean my option: combat pauses the duels I invite to (else it ends them)
---@field log? table addon.Log
---@field nameOf? fun(name: string): string|nil how names become keys (default: Utility.CanonicalName)
---@field isOutside? boolean the door for players outside my guild
---@field guildName? fun(): string|nil my guild name, sent with my invites
---@field ownNames? fun(team: table[]) replaces the creature names of a received team
---@field mayReply? fun(name: string): boolean whether this player still gets an automatic refusal

---@param environment DuelEndpointEnvironment
---@return table endpoint
function DuelRemote.Endpoint(environment)
    local endpoint = { environment = environment }

    ---@param name any
    ---@return string|nil
    local function keyOf(name) return canonical(name, environment.nameOf) end

    function endpoint:Log(area, text, details)
        if environment.log then environment.log.Information(area, text, details) end
    end

    ---@param session DuelSessionObject|{ id: string }
    ---@param opponent string
    ---@param fields table
    function endpoint:Send(session, opponent, fields)
        local message = { t = DuelRemote.MESSAGE_TYPE, to = opponent, id = session.id }
        for key, value in pairs(fields) do message[key] = value end
        environment.send(message)
    end

    -- Invites `opponent`; `seat` plays my side (a). Returns the session, or nil and why not.
    ---@param opponent string
    ---@param seat DuelController
    ---@param guild? string the opponent's guild name, for the duel's display
    ---@return DuelSessionObject|nil
    ---@return string|nil reason
    function endpoint:Invite(opponent, seat, guild)
        local myName, target = environment.me(), keyOf(opponent)
        if not (myName and target) or not addon.Utility.IsSafeName(target) then return nil, "name" end
        if target == keyOf(myName) then return nil, "self" end
        if environment.busy() then return nil, "busy" end
        local id = keyOf(myName) .. "#" .. math.floor(environment.now())
        local pause = environment.pauseOnCombat and environment.pauseOnCombat() or false
        return environment.start({ id = id, seats = { a = seat, b = DuelRemote.Controller(self, target, "b") },
            mySides = { a = true }, pause = pause, opponent = target, guild = guild })
    end

    -- Refuses an invite, unless this player got enough answers already.
    ---@param clean table
    ---@param sender string
    ---@param why string
    ---@return string status
    ---@return string|nil reason
    function endpoint:_refuse(clean, sender, why)
        if environment.mayReply and not environment.mayReply(sender) then return "dropped", why .. ", no more answers" end
        self:Send(clean, sender, { k = "dec", why = why })
        return "ok", why
    end

    ---@param clean table
    ---@param sender string
    ---@return string status
    ---@return string|nil reason
    function endpoint:_onInvite(clean, sender)
        local inviter, at = addon.Arena.ParseID(clean.id)
        if keyOf(inviter) ~= sender then return "dropped", "inviter" end
        if math.abs(environment.now() - at) > addon.DuelSession.TIMERS.accept then return "dropped", "stale" end
        local current = environment.current()
        if current and current.phase ~= "ended" then
            if current.id == clean.id then return "ignored", "repeat" end
            local remote = DuelRemote.RemoteSeat(current)
            if current.phase == "invite" and remote and remote.side == "b" and remote.opponent == sender then
                if not DuelRemote.InviteBefore(clean.id, current.id) then return "ignored", "crossed, mine first" end
                current:Submit("a", { k = "end", why = "abort" }, current.seats.a)
            elseif current.phase == "invite" and remote and remote.side == "a" and remote.endpoint.environment.isOutside
                and not environment.isOutside then
                current:Submit("b", { k = "decline", why = "busy" }, current.seats.b)   -- a guild member goes first
            else
                return self:_refuse(clean, sender, "busy")
            end
        end
        if environment.busy() then return self:_refuse(clean, sender, "busy") end
        if clean.ver ~= environment.version then return self:_refuse(clean, sender, "version") end
        local seat = environment.localSeat("b", sender)
        if not seat then return self:_refuse(clean, sender, "declined") end
        local session, reason = environment.start({ id = clean.id, seats = { a = DuelRemote.Controller(self, sender, "a"), b = seat },
            mySides = { b = true }, pause = clean.pz == 1, opponent = sender, guild = clean.g })
        if not session then self:_refuse(clean, sender, "busy") return "ok", reason end
        self:Log("duel.invited", "a duel invite came in", { id = clean.id })
        return "ok"
    end

    -- One incoming DUEL message from `sender` (canonical). Returns "ok", "ignored" or "dropped" and a reason.
    ---@param message any
    ---@param sender string
    ---@return string status
    ---@return string|nil reason
    function endpoint:OnMessage(message, sender)
        local myName = environment.me()
        if not myName then return "dropped", "no name yet" end
        local clean, reason = DuelRemote.Parse(message, myName, environment.nameOf)
        if not clean then return "dropped", reason end
        sender = keyOf(sender)
        if not sender then return "dropped", "sender" end
        if clean.k == "inv" then return self:_onInvite(clean, sender) end
        local current = environment.current()
        if not current or current.id ~= clean.id then return "dropped", "no such duel" end
        local remote = DuelRemote.RemoteSeat(current)
        if not remote or remote.opponent ~= sender then return "dropped", "not my opponent" end
        if remote.endpoint ~= self then return "dropped", "the other door" end
        if current.phase == "ended" then return "ignored", "ended" end
        return remote:Receive(current, clean)
    end

    -- Tells the opponent whether my player is in combat ("pz") or not ("rs"), with `o` = 1 when I hold the opponent's
    -- side paused (so a side that missed a message corrects itself).
    ---@param session DuelSessionObject
    function endpoint:SendState(session)
        local remote = DuelRemote.RemoteSeat(session)
        if not remote or session.phase == "ended" or not session.pause then return end
        local mySide = other(remote.side)
        self:Send(session, remote.opponent, { k = session.paused[mySide] and "pz" or "rs", o = session.paused[remote.side] and 1 or 0 })
        self.stateSentAt = environment.now()
    end

    -- While the duel is paused: repeats my pause state every STATE_REPEAT seconds. Voids the duel when the roster shows
    -- the opponent offline or gone.
    function endpoint:Tick()
        local current = environment.current()
        local remote = DuelRemote.RemoteSeat(current)
        if not remote or current.phase == "ended" then return end
        local door = remote.endpoint   -- the endpoint of the duel's seat (the dev loop holds its own)
        if current:IsPaused() and environment.now() - (door.stateSentAt or 0) >= DuelRemote.STATE_REPEAT then
            door:SendState(current)
        end
        -- the roster of the door the opponent came through: my guild's says nothing about a player outside it
        local isOnline = door.environment and door.environment.isOnline
        if isOnline and isOnline(remote.opponent) == false then
            current:Submit(remote.side, { k = "end", why = "left" }, remote)
            self:Log("duel.left", "the duel opponent went offline", { id = current.id })
        end
    end

    return endpoint
end

------------------------------------------------------------------ loopback

-- Two (or more) endpoints in one process: each sent message is encoded with the addon codec, then decoded and handed to
-- every other joined endpoint (like the guild channel), when Flush runs. Returns the loop.
---@return table loop { Join(name, endpoint) -> send, Flush(limit?) -> delivered, queue }
function DuelRemote.Loopback()
    local loop = { queue = {}, members = {}, order = {} }
    -- Joins `endpoint` as `name`; returns the send function for its environment.
    function loop.Join(name, endpoint)
        if not loop.members[name] then loop.order[#loop.order + 1] = name end
        loop.members[name] = endpoint
        return function(message)
            loop.queue[#loop.queue + 1] = { from = name, encoded = addon.Codec.Encode(message) }
        end
    end
    -- Delivers what waits, including what the deliveries send, up to `limit` messages (default 1000).
    function loop.Flush(limit)
        local delivered = 0
        while #loop.queue > 0 and delivered < (limit or 1000) do
            local entry = table.remove(loop.queue, 1)
            local message = addon.Codec.Decode(entry.encoded)
            for _, name in ipairs(loop.order) do
                if name ~= entry.from and message then loop.members[name]:OnMessage(message, entry.from) end
            end
            delivered = delivered + 1
        end
        return delivered
    end
    return loop
end
