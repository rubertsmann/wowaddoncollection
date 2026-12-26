local addonName, addon = ...

-- One companion duel from invite to end: two seats (side a = the inviter, side b = the invited), each run by a
-- controller, around the Duel engine. Pure: no messages, no client calls; the clock and the delays come from the
-- environment, so every mode (me vs a bot, me on both sides, bot vs bot, a remote peer) runs the same code offline.
--
-- Every action, from any controller, goes through session:Submit(side, action, controller):
--   invite   { k = "accept" }  { k = "decline", why = "declined"|"busy"|"version" }   (side b only)
--   picking  { k = "count", c = 0..6 }  { k = "team", f = { fighter, ... } }          (once per side)
--   fighting move, switch, item: the side's choice for the round; once every side that must choose has chosen, the
--            engine plays the round (Duel.ResolveRound). replace, forfeit: at once (Duel.Apply).
--            { k = "commit" }: a remote seat has chosen, its choice itself comes later (it is shown after mine is in)
--   any      { k = "end", why = "timeout"|"idle"|"left"|"desync"|"abort"|"combat" }
-- The session asks a seat for input with controller:Prompt(session, side, need) (need: "accept", "pick", "choose",
-- "replace"; "open" of a remote seat: show what you chose) and tells every seat what happened with
-- controller:Observe(session, side, action, events). A choice is private: all seats hear is { k = "chosen" }, then
-- { k = "round", a = action|nil, b = action|nil } with the events of the round.
-- Each need has a timer (TIMERS); a remote seat gets GRACE more, and running out on a remote seat voids the duel
-- ("left"), because the peer's own client is the one that enforces its timer and would have said so.
-- A duel whose rule says so (session.pause) pauses while a side's player is in combat (Pause / Resume): every timer
-- keeps the seconds it had left, my own seats' actions wait, and PAUSE_LIMIT seconds paused in total end it ("combat").
---@class DuelSessionModule
local DuelSession = {}
addon.DuelSession = DuelSession

DuelSession.TIMERS = { accept = 30, pick = 90, choose = 60, open = 15, replace = 30 }
DuelSession.GRACE = 15
DuelSession.PAUSE_LIMIT = 300   -- seconds a duel may stay paused in total before it ends without a winner
-- the ends a seat may submit; "timeout" in the fight loses it for the submitting side, every other one has no winner
-- ("idle": both sides let the time run out)
DuelSession.ENDS = { timeout = true, idle = true, left = true, desync = true, abort = true, combat = true }
DuelSession.DECLINES = { declined = true, busy = true, version = true }

local SIDES = { "a", "b" }

local function other(side) return side == "a" and "b" or "a" end

local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, inner in pairs(value) do result[key] = copy(inner) end
    return result
end

---@class DuelController
---@field kind string "local", "bot", "remote", "scripted"
---@field remote? boolean the seat's timers are enforced by another client (GRACE, silence voids)
---@field Prompt? fun(self: DuelController, session: DuelSessionObject, side: "a"|"b", need: string)
---@field Observe? fun(self: DuelController, session: DuelSessionObject, side: "a"|"b", action: table, events: table[]|nil)

---@class DuelSessionEnvironment
---@field now fun(): number
---@field schedule? fun(delaySeconds: number, callback: fun()) runs `callback` later (a bot's thinking time)
---@field onChange? fun(session: DuelSessionObject)
---@field onAction? fun(session: DuelSessionObject, side: "a"|"b", action: table, events: table[]|nil) after every accepted action
---@field log? table addon.Log (a controller error is logged, not raised)

---@class DuelSessionObject
---@field id string the fight id (the seed comes from it)
---@field phase "invite"|"picking"|"fighting"|"ended"
---@field seats { a: DuelController, b: DuelController }
---@field teams { a: table[]|nil, b: table[]|nil }
---@field counts { a: integer, b: integer }
---@field state DuelState|nil the engine state while fighting (and at the end, if the fight started)
---@field previous DuelState|nil the engine state before the last engine action
---@field settled DuelState|nil the engine state right after the last round: two replacements at once both refer to it
---@field choices table<string, table> per side: its choice for this round (private: read it with Choice)
---@field committed table<string, boolean> the remote sides that have chosen without showing it yet
---@field events table[] the events of the last action
---@field parts { last: integer, state: DuelState }[]|nil the state after each part of these events, for whoever plays them
---@field winner "a"|"b"|"draw"|nil
---@field why string|nil how it ended
---@field deadlines table<string, number> per side: when its current need runs out
---@field promptKeys table<string, string> per side: the need it was last asked for
---@field pause boolean|nil combat pauses this duel instead of ending it
---@field paused table<string, boolean> the sides whose player is in combat now
---@field frozen table<string, number> while paused: the seconds each side's timer had left
---@field pausedAt number|nil when the current pause began
---@field pausedTotal number seconds of the pauses that are over
---@field resumedAt table<string, number> when each side last left combat
local Session = {}
Session.__index = Session

-- A new session. `options.phase` "picking" skips the invite (the local test modes).
---@param options { id: string, seats: { a: DuelController, b: DuelController }, environment: DuelSessionEnvironment, phase?: string, pause?: boolean }
---@return DuelSessionObject
function DuelSession.New(options)
    assert(type(options.id) == "string", "a duel session needs an id")
    assert(options.seats and options.seats.a and options.seats.b, "a duel session needs two seats")
    local session = setmetatable({
        id = options.id, phase = options.phase == "picking" and "picking" or "invite", seats = options.seats,
        environment = options.environment, teams = {}, counts = { a = 0, b = 0 }, events = {},
        choices = {}, committed = {}, deadlines = {}, promptKeys = {}, startedAt = options.environment.now(),
        pause = options.pause and true or nil, paused = {}, frozen = {}, pausedTotal = 0, resumedAt = {},
    }, Session)
    return session
end

-- What each side must do now: { a = need|nil, b = need|nil }.
---@return table<string, string>
function Session:Needs()
    local needs = {}
    if self.phase == "invite" then
        needs.b = "accept"
    elseif self.phase == "picking" then
        for _, side in ipairs(SIDES) do if not self.teams[side] then needs[side] = "pick" end end
    elseif self.phase == "fighting" then
        local state = self.state
        if state.phase == "choose" then
            for _, side in ipairs(SIDES) do
                if addon.Duel.MustChoose(state, side) and not self.choices[side] then
                    if not self.committed[side] then
                        needs[side] = "choose"
                    elseif self.choices[other(side)] or not addon.Duel.MustChoose(state, other(side)) then
                        needs[side] = "open"
                    end
                end
            end
        elseif state.phase == "replace" then
            for _, side in ipairs(SIDES) do if state.replace[side] then needs[side] = "replace" end end
        end
    end
    return needs
end

-- Whether `side` has chosen for this round (what it chose stays private).
---@param side "a"|"b"
---@return boolean
function Session:HasChosen(side) return self.choices[side] ~= nil or self.committed[side] == true end

-- What `side` chose for this round. Only for the seat of that side and the network door that carries it.
---@param side "a"|"b"
---@return table|nil
function Session:Choice(side) return self.choices[side] end

---@param side "a"|"b"
---@param action table
---@param events table[]|nil
function Session:_notify(side, action, events)
    for _, seatSide in ipairs(SIDES) do
        local seat = self.seats[seatSide]
        if seat.Observe then self:_call(seat, "Observe", side, action, events) end
    end
    if self.environment.onAction then self.environment.onAction(self, side, action, events) end
    if self.environment.onChange then self.environment.onChange(self) end
end

-- Calls a controller function; an error there is logged and does not stop the session.
---@param seat DuelController
---@param name string
function Session:_call(seat, name, ...)
    local ok, errorMessage = pcall(seat[name], seat, self, ...)
    if not ok and self.environment.log then
        self.environment.log.Warning("duel.controller", "a duel controller failed",
            { controller = seat.kind, call = name, error = tostring(errorMessage) })
    end
end

-- Asks every seat whose need changed for input, and (re)starts its timer. Re-entrant: a controller that answers at
-- once (a scripted seat, a bot without delay) runs inside the loop, not in a deeper call.
function Session:Refresh()
    if self.refreshing then self.refreshAgain = true return end
    self.refreshing = true
    repeat
        self.refreshAgain = false
        local needs, prompts = self:Needs(), {}
        local turn = self.state and (self.state.phase .. self.state.round) or ""
        for _, side in ipairs(SIDES) do
            local need = needs[side]
            local key = need and (self.phase .. ":" .. need .. ":" .. turn) or nil
            if key ~= self.promptKeys[side] then
                self.promptKeys[side] = key
                local duration = need and (DuelSession.TIMERS[need] + (self.seats[side].remote and DuelSession.GRACE or 0)) or nil
                if self:IsPaused() then
                    self.frozen[side], self.deadlines[side] = duration, nil
                else
                    self.deadlines[side] = duration and (self.environment.now() + duration) or nil
                end
                if need then prompts[#prompts + 1] = { side = side, need = need, key = key } end
            end
        end
        for _, prompt in ipairs(prompts) do
            local seat = self.seats[prompt.side]
            if self.promptKeys[prompt.side] == prompt.key and seat.Prompt then
                self:_call(seat, "Prompt", prompt.side, prompt.need)
            end
        end
    until not self.refreshAgain
    self.refreshing = false
end

-- The prompt key of `side` right now (a delayed answer checks it is still the question it was asked).
---@param side "a"|"b"
---@return string|nil
function Session:PromptKey(side) return self.promptKeys[side] end

---@param winner "a"|"b"|"draw"|nil
---@param why string
function Session:_finish(winner, why)
    self.phase, self.winner, self.why = "ended", winner, why
    self.deadlines, self.promptKeys = {}, {}
    if self.pausedAt then self.pausedTotal = self.pausedTotal + math.max(0, self.environment.now() - self.pausedAt) end
    self.paused, self.frozen, self.pausedAt = {}, {}, nil
end

---@param side "a"|"b"
---@param action table
---@return boolean|nil ok
---@return string|nil reason
function Session:_picking(side, action)
    if action.k == "count" then
        if type(action.c) ~= "number" or action.c % 1 ~= 0 or action.c < 0 or action.c > addon.Duel.TEAM_LIMIT then
            return nil, "count"
        end
        if self.teams[side] then return nil, "team" end
        self.counts[side] = action.c
        return true
    end
    if action.k ~= "team" then return nil, "phase" end
    if self.teams[side] then return nil, "team" end
    local team = action.f
    if type(team) ~= "table" or #team < 1 or #team > addon.Duel.TEAM_LIMIT then return nil, "team" end
    for index = 1, #team do if type(team[index]) ~= "table" then return nil, "team" end end
    self.teams[side], self.counts[side] = copy(team), #team
    if self.teams.a and self.teams.b then
        local state = addon.Duel.New(self.teams.a, self.teams.b, self.id, self.startHealth)
        if not state then self:_finish(nil, "desync") return true end
        self.state, self.settled, self.phase = state, state, "fighting"
    end
    return true
end

-- Takes `side`'s choice for this round (or the news that a remote side has chosen).
---@param side "a"|"b"
---@param action table
---@return boolean|nil ok
---@return string|nil reason
function Session:_choose(side, action)
    if self.choices[side] then return nil, "chosen" end
    if action.k == "commit" then
        if not self.seats[side].remote then return nil, "seat" end
        if self.committed[side] then return nil, "chosen" end
        if not addon.Duel.MustChoose(self.state, side) then return nil, "turn" end
        self.committed[side] = true
        return true
    end
    local refused = addon.Duel.Refusal(self.state, side, action)
    if refused then return nil, refused end
    self.choices[side] = copy(action)
    return true
end

-- True when every side that must choose has.
---@return boolean
function Session:_allChosen()
    for _, side in ipairs(SIDES) do
        if addon.Duel.MustChoose(self.state, side) and not self.choices[side] then return false end
    end
    return true
end

---@param state DuelState
---@param events table[]
function Session:_advance(state, events)
    self.previous, self.state, self.events = self.state, state, events
    self.choices, self.committed = {}, {}
    if state.phase == "ended" then self:_finish(state.winner, state.why) end
end

-- Plays the round both sides have chosen for and tells everybody.
---@return table[] events
function Session:_playRound()
    local choices = self.choices
    local parts = {}
    local state, events = addon.Duel.ResolveRound(self.state, choices, parts)
    assert(state, events)
    self.parts = parts
    self:_advance(state, events)
    self.settled = state
    self:_notify("a", { k = "round", a = choices.a, b = choices.b }, events)
    return events
end

-- Submits one action of `side`. `controller`, when given, must be that side's seat. Returns true and the engine
-- events, or nil and the reason (the session is unchanged then).
---@param side "a"|"b"
---@param action table
---@param controller? DuelController
---@return boolean|nil ok
---@return table[]|string events, or the reason
function Session:Submit(side, action, controller)
    if self.phase == "ended" then return nil, "ended" end
    if side ~= "a" and side ~= "b" then return nil, "side" end
    if controller and self.seats[side] ~= controller then return nil, "seat" end
    if type(action) ~= "table" then return nil, "action" end
    -- a remote seat's action is kept: its client took it before it heard of the pause; giving up never waits
    if action.k ~= "end" and action.k ~= "forfeit" and self:IsPaused() and not self.seats[side].remote then return nil, "paused" end
    local events = {}
    self.parts = nil
    if action.k == "end" then
        if not DuelSession.ENDS[action.why] then return nil, "why" end
        local winner = (action.why == "timeout" and self.phase == "fighting") and other(side) or nil
        self:_finish(winner, action.why)
    elseif self.phase == "invite" then
        if side ~= "b" then return nil, "turn" end
        if action.k == "accept" then
            self.phase = "picking"
        elseif action.k == "decline" and DuelSession.DECLINES[action.why] then
            self:_finish(nil, action.why)
        else
            return nil, "phase"
        end
    elseif self.phase == "picking" then
        local ok, reason = self:_picking(side, action)
        if not ok then return nil, reason end
    elseif self.state.phase == "choose" and action.k ~= "forfeit" then
        local ok, reason = self:_choose(side, action)
        if not ok then return nil, reason end
        self:_notify(side, { k = "chosen" }, nil)
        if self.phase == "fighting" and self:_allChosen() then events = self:_playRound() end
        self:Refresh()
        return true, events
    else
        local parts = {}
        local state, result = addon.Duel.Apply(self.state, side, action, parts)
        if not state then return nil, result end
        self.parts = parts
        events = result
        self:_advance(state, events)
    end
    self.events = events
    self:_notify(side, action, events)
    self:Refresh()
    return true, events
end

-- Runs the timers: a need that ran out ends the duel. Accept: "expired" (no winner, nothing sent). A remote seat: "left"
-- (void). Pick: "timeout" without a winner. Choice or replacement: "timeout", that side loses; "idle" without a winner
-- when the other side owes one too.
---@param now number
function Session:Tick(now)
    if self.phase == "ended" then return end
    if self:IsPaused() then
        if self:PausedFor(now) >= DuelSession.PAUSE_LIMIT then
            local side = self.paused.a and "a" or "b"
            self:_finish(nil, "combat")
            self.events = {}
            self:_notify(side, { k = "end", why = "combat" }, nil)
        end
        return
    end
    for _, side in ipairs(SIDES) do
        local deadline = self.deadlines[side]
        if deadline and now >= deadline then
            local needs = self:Needs()
            local owed = self.phase == "fighting" and needs[other(side)] or nil
            local why = needs[side] == "accept" and "expired" or self.seats[side].remote and "left"
                or (owed == "choose" or owed == "replace") and "idle" or "timeout"
            local winner = why == "timeout" and self.phase == "fighting" and other(side) or nil
            self:_finish(winner, why)
            self.events = {}
            self:_notify(side, { k = "end", why = why }, nil)
            return
        end
    end
end

-- Seconds left on `side`'s timer (nil: no timer runs for it).
---@param side "a"|"b"
---@param now number
---@return number|nil
function Session:SecondsLeft(side, now)
    if self.frozen[side] then return self.frozen[side] end
    local deadline = self.deadlines[side]
    return deadline and math.max(0, deadline - now) or nil
end

------------------------------------------------------------------ pause

-- True while a side's player is in combat (only in a duel whose rule pauses).
---@return boolean
function Session:IsPaused() return next(self.paused) ~= nil end

-- Seconds this duel has been paused in total, the running pause included.
---@param now number
---@return number
function Session:PausedFor(now)
    return self.pausedTotal + (self.pausedAt and math.max(0, now - self.pausedAt) or 0)
end

-- `side`'s player entered combat: the first paused side freezes every timer. Only in the pick or the fight of a duel
-- whose rule pauses. Returns true when it changed something, or nil and why not.
---@param side "a"|"b"
---@param now number
---@return boolean|nil
---@return string|nil reason
function Session:Pause(side, now)
    if not self.pause then return nil, "rule" end
    if self.phase ~= "picking" and self.phase ~= "fighting" then return nil, "phase" end
    if side ~= "a" and side ~= "b" then return nil, "side" end
    if self.paused[side] then return nil, "paused" end
    if not self:IsPaused() then
        self.pausedAt = now
        for timerSide, deadline in pairs(self.deadlines) do self.frozen[timerSide] = math.max(0, deadline - now) end
        self.deadlines = {}
    end
    self.paused[side] = true
    if self.environment.onChange then self.environment.onChange(self) end
    return true
end

-- `side`'s player left combat: when no side is paused any more, every timer runs on with the seconds it had left and
-- a bot asked before the pause is asked again (its answer waited). Returns true when it changed something.
---@param side "a"|"b"
---@param now number
---@return boolean|nil
---@return string|nil reason
function Session:Resume(side, now)
    if self.phase == "ended" then return nil, "ended" end
    if not self.paused[side] then return nil, "running" end
    self.paused[side] = nil
    self.resumedAt[side] = now
    if not self:IsPaused() then
        self.pausedTotal = self.pausedTotal + math.max(0, now - (self.pausedAt or now))
        self.pausedAt = nil
        for timerSide, left in pairs(self.frozen) do self.deadlines[timerSide] = now + left end
        self.frozen = {}
        local needs = self:Needs()
        for _, seatSide in ipairs(SIDES) do
            local seat = self.seats[seatSide]
            if needs[seatSide] and seat.kind == "bot" and seat.Prompt then self:_call(seat, "Prompt", seatSide, needs[seatSide]) end
        end
    end
    if self.environment.onChange then self.environment.onChange(self) end
    return true
end

------------------------------------------------------------------ controllers

-- A seat played from a list of actions in order (tests): each prompt takes actions until the question changes (a pick
-- is a count, then the team); a refused action stops it. An empty list: the seat stays silent.
---@param actions table[]
---@return DuelController
function DuelSession.Scripted(actions)
    local controller = { kind = "scripted", actions = actions or {} }
    function controller:Prompt(session, side, need)
        while #self.actions > 0 and session:Needs()[side] == need do
            if not session:Submit(side, table.remove(self.actions, 1), self) then return end
        end
    end
    return controller
end

-- My own seat: the UI (or the dev chat commands) answers the prompt by calling session:Submit(side, action, seat).
---@param handlers? { onPrompt?: fun(session, side, need), onObserve?: fun(session, side, action, events) }
---@return DuelController
function DuelSession.Local(handlers)
    handlers = handlers or {}
    local controller = { kind = "local" }
    function controller:Prompt(session, side, need) if handlers.onPrompt then handlers.onPrompt(session, side, need) end end
    function controller:Observe(session, side, action, events)
        if handlers.onObserve then handlers.onObserve(session, side, action, events) end
    end
    return controller
end

------------------------------------------------------------------ who can be invited

---@class DuelInviteFacts
---@field isPlayer boolean the target is a player character
---@field isMe boolean the target is me
---@field isGuildMember boolean the target's name is in my guild roster
---@field friendly boolean the target is on my side (not an enemy faction)
---@field instance string|nil my instance type: "none", "party" (5-player dungeon), "raid", "pvp", "arena", ...; nil when
--- the client does not say (a loading screen): treated as the open world
---@field duelOpen boolean a duel of mine runs (invite, pick or fight)
---@field online boolean|nil false = the roster shows the member offline
---@field meInCombat boolean
---@field targetInCombat boolean
---@field inRange boolean|nil nil = not checked (in combat the client refuses the range read)
---@field sameVersion boolean the member runs my exact addon version
---@field theirCompanions integer|nil companions in the member's record (nil: no record)
---@field myCompanions integer

-- The duel button's state for a target: "hidden" (no button), "grey" (shown, cannot start now) or "ready", with the
-- reason for hidden and grey. Hidden reasons: player, me, guild, enemy, instance, open. Grey reasons (in this order):
-- offline, combat, range, version, companions. In a 5-player dungeon there is no range rule (the whole dungeon counts);
-- every other instance (raid, battleground, arena, scenario) hides the button.
---@param facts DuelInviteFacts
---@return "hidden"|"grey"|"ready" state
---@return string|nil reason
function DuelSession.CanInvite(facts)
    if not facts.isPlayer then return "hidden", "player" end
    if facts.isMe then return "hidden", "me" end
    if not facts.isGuildMember and not facts.isOutsider then return "hidden", "guild" end
    if not facts.friendly then return "hidden", "enemy" end
    local instance = facts.instance
    local inDungeon = instance == "party"
    if instance ~= nil and instance ~= "none" and not inDungeon then return "hidden", "instance" end
    if facts.duelOpen then return "hidden", "open" end
    if facts.online == false then return "grey", "offline" end
    if facts.meInCombat or facts.targetInCombat then return "grey", "combat" end
    if not inDungeon and not facts.inRange then return "grey", "range" end
    if not facts.sameVersion then return "grey", "version" end
    if (facts.myCompanions or 0) < 1 or (facts.theirCompanions or 0) < 1 then return "grey", "companions" end
    return "ready"
end
