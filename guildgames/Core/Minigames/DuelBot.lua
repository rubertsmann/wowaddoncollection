local addonName, addon = ...

-- The duel bot: picks a team and chooses each action for a seat no player controls (the dev test modes, the balance
-- simulations). Pure: every choice comes from the state and the `random` it is given, so a bot fight replays offline.
-- It only ever chooses actions Duel.Refusal accepts, and it never uses battle items.
---@class DuelBotModule
local DuelBot = {}
addon.DuelBot = DuelBot

DuelBot.FINISH_SHARE = 0.35   -- the target is this low: the bot takes the move that hits hardest
DuelBot.SWITCH_SHARE = 0.20   -- my active one is this low and a healthier one waits: the bot switches
DuelBot.HIT_WEIGHT = 4        -- otherwise a random usable move, one that deals damage this many times as likely
DuelBot.IDLE_WEIGHT = 0.05    -- a move that would change nothing now (a heal at full health, a status it already has)
DuelBot.READY_FACTOR = 3      -- a prepared move whose moment is now is this many times as likely
DuelBot.EARLY_FACTOR = 0.25   -- and this many times before its moment
DuelBot.SETUP_FACTOR = 2      -- a move after which a prepared move finds its moment

---@param duelist Duelist
---@return number
local function share(duelist) return duelist.mhp > 0 and duelist.hp / duelist.mhp or 0 end

-- `count` fighters of `roster` (fighter snapshots), in a random order without repeats.
---@param roster table[]
---@param count integer
---@param random fun(): number
---@return table[]
function DuelBot.Pick(roster, count, random)
    local pool, picked = {}, {}
    for index = 1, #roster do pool[index] = roster[index] end
    for _ = 1, math.min(count, #pool) do
        local index = math.min(#pool, 1 + math.floor(random() * #pool))
        picked[#picked + 1] = table.remove(pool, index)
    end
    return picked
end

-- What the user and the target look like: health, stages and statuses (to see whether a move changes anything).
local function looks(duelist)
    local parts = { duelist.hp, duelist.stages.atk, duelist.stages.def, duelist.block and 1 or 0 }
    for _, status in ipairs(duelist.status or {}) do parts[#parts + 1] = status.kind .. (status.turns or "") .. (status.hp or "") end
    return table.concat(parts, ",")
end

-- The damage a move would deal now and whether it changes anything (tried on the engine; the state is not changed).
---@param state DuelState
---@param side "a"|"b"
---@param id string
---@return integer damage
---@return boolean changes
---@return DuelState|nil after
local function tryMove(state, side, id)
    local after, events = addon.Duel.Apply(state, side, { k = "move", id = id })
    if not after then return 0, false end
    local other = side == "a" and "b" or "a"
    local before = addon.Duel.Active(state, other)
    local team = after.sides[other]
    local damage = before.hp - team.team[state.sides[other].active].hp
    local mine = state.sides[side]
    local changes = damage ~= 0 or looks(mine.team[mine.active]) ~= looks(after.sides[side].team[mine.active])
        or looks(before) ~= looks(team.team[state.sides[other].active]) or team.active ~= state.sides[other].active
    if not changes and after.field and not (state.field and state.field.element == after.field.element) then changes = true end
    for _, event in ipairs(events) do
        if event.k == "heal" and event.s == side or event.k == "charge" or event.k == "miss" then changes = true end
    end
    return damage, changes, after
end

-- How much more likely a move is for what it prepares or finishes: its own moment, and whether after it a prepared
-- move of the same duelist that waits now would find its moment.
---@param state DuelState
---@param after DuelState|nil the state after the move
---@param side "a"|"b"
---@param id string
---@return number
local function timing(state, after, side, id)
    local DuelEffects, MOVES = addon.DuelEffects, addon.DuelMoves.MOVES
    local ready = DuelEffects.Ready(MOVES[id], state, side)
    local factor = ready == true and DuelBot.READY_FACTOR or ready == false and DuelBot.EARLY_FACTOR or 1
    local team = state.sides[side]
    if not after or after.phase ~= "turn" or after.sides[side].active ~= team.active then return factor end
    local cooldowns = after.sides[side].team[team.active].cd
    for _, other in ipairs(team.team[team.active].moves) do
        if (cooldowns[other] or 0) <= 1 and DuelEffects.Ready(MOVES[other], state, side) == false
            and DuelEffects.Ready(MOVES[other], after, side) == true then
            -- a move that sets itself up is not early
            return other == id and DuelBot.SETUP_FACTOR or factor * DuelBot.SETUP_FACTOR
        end
    end
    return factor
end

-- The slot of the healthiest living duelist of `side` other than the active one, or nil.
---@param team DuelSide
---@return integer|nil
local function healthiestWaiting(team)
    local best, bestShare
    for slot, duelist in ipairs(team.team) do
        if slot ~= team.active and duelist.hp > 0 and (not bestShare or share(duelist) > bestShare) then
            best, bestShare = slot, share(duelist)
        end
    end
    return best
end

-- The action the bot takes for `side` now: a replacement in the replace phase, else a move or a switch. Nil when
-- `side` has nothing to do.
---@param state DuelState
---@param side "a"|"b"
---@param random fun(): number
---@return table|nil action
function DuelBot.Choose(state, side, random)
    local Duel = addon.Duel
    local team = state.sides[side]
    if state.phase == "replace" then
        if not state.replace[side] then return nil end
        local slot = healthiestWaiting(team)
        return slot and { k = "replace", slot = slot } or nil
    end
    if state.phase ~= "turn" or state.side ~= side then return nil end
    local active = Duel.Active(state, side)
    local waiting = healthiestWaiting(team)
    if waiting and share(active) < DuelBot.SWITCH_SHARE and share(team.team[waiting]) > share(active) then
        return { k = "switch", slot = waiting }
    end
    local usable = {}
    for _, id in ipairs(active.moves) do
        local action = { k = "move", id = id }
        if not Duel.Refusal(state, side, action) then usable[#usable + 1] = action end
    end
    if #usable == 0 then return waiting and { k = "switch", slot = waiting } or { k = "forfeit" } end
    local other = side == "a" and "b" or "a"
    local finishing = share(Duel.Active(state, other)) <= DuelBot.FINISH_SHARE
    local best, bestDamage, totalWeight, weights = nil, 0, 0, {}
    for index, action in ipairs(usable) do
        local damage, changes, after = tryMove(state, side, action.id)
        if damage > bestDamage then best, bestDamage = action, damage end
        weights[index] = damage > 0 and DuelBot.HIT_WEIGHT or changes and 1 or DuelBot.IDLE_WEIGHT
        weights[index] = weights[index] * timing(state, after, side, action.id)
        totalWeight = totalWeight + weights[index]
    end
    if finishing and best then return best end
    local roll = random() * totalWeight
    for index, action in ipairs(usable) do
        roll = roll - weights[index]
        if roll < 0 then return action end
    end
    return usable[#usable]
end

-- A whole fight of two bots on the engine (the balance runs): `moves` overrides each side's move lists per slot
-- (`moves.a[slot]`), so any ability can be tried on any fighter. Returns the final state and counts: actions,
-- damaging actions (one hit or more of the acting side), faints, and the uses of each move per side.
---@param teamA table[]
---@param teamB table[]
---@param id string the fight id (seed)
---@param moves? { a?: table<integer, string[]>, b?: table<integer, string[]> }
---@return DuelState state
---@return { actions: integer, damaging: integer, faints: integer, used: table<string, table<string, integer>> } counts
function DuelBot.Simulate(teamA, teamB, id, moves)
    local Duel = addon.Duel
    local state = assert(Duel.New(teamA, teamB, id))
    for _, side in ipairs({ "a", "b" }) do
        for slot, list in pairs(moves and moves[side] or {}) do state.sides[side].team[slot].moves = list end
    end
    local counts = { actions = 0, damaging = 0, faints = 0, used = { a = {}, b = {} } }
    local step = 0
    while state.phase ~= "ended" do
        step = step + 1
        local side = state.phase == "replace" and (state.replace.a and "a" or "b") or state.side
        local action = DuelBot.Choose(state, side, Duel.Random(state.seed + step, state.turn))
        if not action then action = { k = "forfeit" } end
        local after, events = Duel.Apply(state, side, action)
        if not after then after, events = Duel.Apply(state, side, { k = "forfeit" }) end
        state = after
        if action.k == "move" then
            counts.actions = counts.actions + 1
            counts.used[side][action.id] = (counts.used[side][action.id] or 0) + 1
            for _, event in ipairs(events) do
                if event.k == "hit" and event.s == side and (event.d or 0) > 0 then counts.damaging = counts.damaging + 1 break end
            end
        end
        for _, event in ipairs(events) do if event.k == "faint" then counts.faints = counts.faints + 1 end end
    end
    return state, counts
end

DuelBot.DELAY = 1.5   -- seconds the bot "thinks" before it answers

-- A seat the bot plays. It accepts every invite, picks up to TEAM_LIMIT of `roster` (`ordered`: the first ones, in
-- roster order: an NPC's fixed team) and answers each prompt after `delay` seconds (environment.schedule; at once
-- without one), unless the question has changed by then. `name` is what the battle view calls it.
---@param options { roster: table[], delay?: number, count?: integer, ordered?: boolean, name?: string }
---@return DuelController
function DuelBot.Controller(options)
    local Duel = addon.Duel
    local controller = { kind = "bot", roster = options.roster or {}, delay = options.delay or DuelBot.DELAY,
        count = options.count, ordered = options.ordered, name = options.name }
    ---@param session DuelSessionObject
    ---@param side "a"|"b"
    local function answer(session, side, need)
        if need == "accept" then
            session:Submit(side, { k = "accept" }, controller)
        elseif need == "pick" then
            local count = math.min(controller.count or Duel.TEAM_LIMIT, Duel.TEAM_LIMIT, #controller.roster)
            local team = {}
            if controller.ordered then
                for index = 1, count do team[index] = controller.roster[index] end
            else
                team = DuelBot.Pick(controller.roster, count, Duel.Random(Duel.Seed(session.id), side == "a" and 1 or 2))
            end
            if #team == 0 then session:Submit(side, { k = "end", why = "abort" }, controller) return end
            session:Submit(side, { k = "count", c = #team }, controller)
            session:Submit(side, { k = "team", f = team }, controller)
        else
            local state = session.state
            local random = Duel.Random(state.seed + (side == "a" and 1 or 2), state.turn)
            local action = DuelBot.Choose(state, side, random)
            if action then session:Submit(side, action, controller) end
        end
    end
    function controller:Prompt(session, side, need)
        local key = session:PromptKey(side)
        local schedule = session.environment.schedule
        if not schedule or self.delay <= 0 then return answer(session, side, need) end
        schedule(self.delay, function()
            if session.phase ~= "ended" and session:PromptKey(side) == key then answer(session, side, need) end
        end)
    end
    return controller
end
