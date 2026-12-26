local addonName, addon = ...

-- Companion duels: a turn-based fight of two teams of 1..TEAM_LIMIT companions. Pure and deterministic: the two clients
-- of a duel feed the same actions into the same state and get the same result (randomness only from the fight id and
-- the turn). Moves and battle item effects come from DuelMoves; this module only runs the rounds.
--
-- A round: both sides choose one action without knowing the other's, then both run (Duel.ResolveRound), each as one
-- turn of its side:
--   { k = "move", id }   { k = "switch", slot }   { k = "item", id, slot? }   { k = "forfeit" } (any time, either side)
-- Duel.Order says who runs first: a switch, then a battle item, then a move that always acts first (`first`), then the
-- other moves by speed. A side whose active duelist is stunned, asleep or charging has nothing to choose (MustChoose);
-- a round in which nobody chooses runs at once. A fainted active duelist is replaced at the end of the round
-- ({ k = "replace", slot }), which is free.
-- Nothing here changes the state it gets: a new state and the events come back, or nil and a reason.
--
-- A turn (of the side's active duelist), start: its own field ticks; the shield ticks; damage and heal over time tick;
-- a stunned or sleeping duelist skips and a charging one fires its charged move. Then the action, checked again: the
-- round may have made it impossible (a `lost` event). End: the whole team's cooldowns and the actor's silence and taunt
-- tick. Cooldown N = blocked for the next N own turns. Block, guard and counter last until the duelist's next turn.
---@class DuelModule
local Duel = {}
addon.Duel = Duel

Duel.TEAM_LIMIT = 6
Duel.ROUND_LIMIT = 75
Duel.HEALTH_PER_VIT = 3.5
Duel.ITEMS_PER_FIGHT = 3

local MODULUS, MULTIPLIER = 2147483647, 48271   -- Park-Miller, as in Arena: exact in doubles on every client

---@class Duelist
---@field f table the arena fighter snapshot (atk, def, spd, vit, al, npc, n, nk, disp, ...)
---@field hp integer
---@field mhp integer
---@field stages { atk: integer, def: integer }
---@field block boolean
---@field lastMove string|nil
---@field moves string[]
---@field cd table<string, integer> move id -> own turns it still waits
---@field status table[] statuses in order (DuelMoves.Status)
---@field past DuelPast what it did since it entered (DuelEffects.Record)

---@class DuelSide
---@field team Duelist[]
---@field active integer
---@field items integer battle items used this fight
---@field revived boolean|nil the side's one revive by an ability is used
---@field lastItem string|nil the battle item of the side's last action (nil: its last action was no item)

---@class DuelState
---@field seed integer
---@field round integer
---@field turn integer turns taken so far + 1 (each turn has its own rolls)
---@field phase "choose"|"replace"|"ended"
---@field replace { a: boolean|nil, b: boolean|nil } sides that must pick a replacement
---@field sides { a: DuelSide, b: DuelSide }
---@field winner "a"|"b"|"draw"|nil
---@field why string|nil how it ended: "ko", "forfeit", "turns"
---@field field { element: string, turns: integer, bonus: number, s: "a"|"b" }|nil the arena field (one at a time)

local function other(side) return side == "a" and "b" or "a" end

local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, inner in pairs(value) do result[key] = copy(inner) end
    return result
end

-- My duel team: 1..TEAM_LIMIT different roster companions (uids) in fighting order (Arena.TeamOf, same reasons), each
-- fighter with its 4 moves (`mv`).
---@param uids any
---@return table[]|nil
---@return string|nil reason
function Duel.Team(uids)
    local team, reason = addon.Arena.TeamOf(uids, 1, Duel.TEAM_LIMIT)
    if not team then return nil, reason end
    for index, uid in ipairs(uids) do team[index].mv = addon.DuelAbilities.MovesOf(addon.AzeCaught.Companion(uid)) end
    return team
end

-- A seed from the fight id (same hash as Arena.Seed).
---@param id string
---@return integer
function Duel.Seed(id) return addon.Arena.Seed(id) end

-- The roll generator of one turn: the same seed and turn always give the same rolls.
---@param seed integer
---@param turn integer
---@return fun(): number in [0, 1)
function Duel.Random(seed, turn)
    local value = (seed + (turn or 0) * 7919) % (MODULUS - 1) + 1
    for _ = 1, 3 do value = (value * MULTIPLIER) % MODULUS end
    return function()
        value = (value * MULTIPLIER) % MODULUS
        return (value - 1) / (MODULUS - 1)
    end
end

---@param fighter table an arena fighter snapshot
---@return integer
function Duel.MaximumHealth(fighter)
    return math.max(1, math.floor(Duel.HEALTH_PER_VIT * math.max(1, fighter.vit or 1) + 0.5))
end

-- A duelist at full health from an arena fighter snapshot (the snapshot itself is not changed).
---@param fighter table
---@return Duelist
function Duel.Duelist(fighter)
    local health = Duel.MaximumHealth(fighter)
    return { f = copy(fighter), hp = health, mhp = health, stages = { atk = 0, def = 0 }, block = false,
        moves = addon.DuelMoves.MovesetFor(fighter), cd = {}, status = {}, past = addon.DuelEffects.NewPast() }
end

---@param team table[]
---@param shares? table<integer, number> start health shares (percent) by team index; absent: full
---@return DuelSide|nil
local function newSide(team, shares)
    if type(team) ~= "table" or #team < 1 or #team > Duel.TEAM_LIMIT then return nil end
    local side = { team = {}, active = 1, items = 0 }
    for index = 1, #team do
        if type(team[index]) ~= "table" then return nil end
        local duelist = Duel.Duelist(team[index])
        local share = type(shares) == "table" and tonumber(shares[index])
        if share then duelist.hp = math.max(1, addon.Wounds.StartHealth(share, duelist.mhp)) end
        side.team[index] = duelist
    end
    return side
end

-- A new duel: `teamA` is the inviter's (fighter snapshots in fighting order), `id` the fight id. `startHealth` (NPC
-- duels only, never sent) starts wounded duelists below full: { a = { [index] = percent }, b = ... }.
---@param teamA table[]
---@param teamB table[]
---@param id string
---@param startHealth? { a?: table<integer, number>, b?: table<integer, number> }
---@return DuelState|nil
---@return string|nil reason
function Duel.New(teamA, teamB, id, startHealth)
    startHealth = type(startHealth) == "table" and startHealth or {}
    local sideA, sideB = newSide(teamA, startHealth.a), newSide(teamB, startHealth.b)
    if not (sideA and sideB) then return nil, "team" end
    return { seed = Duel.Seed(id), round = 1, turn = 1, phase = "choose", replace = {}, sides = { a = sideA, b = sideB } }
end

---@param side DuelSide
---@return boolean
local function anyAlive(side)
    for _, duelist in ipairs(side.team) do if duelist.hp > 0 then return true end end
    return false
end

---@param side DuelSide
---@return number
local function healthShare(side)
    local health, maximum = 0, 0
    for _, duelist in ipairs(side.team) do health, maximum = health + duelist.hp, maximum + duelist.mhp end
    return maximum > 0 and health / maximum or 0
end

---@param state DuelState
---@param winner "a"|"b"|"draw"
---@param why string
---@param events table[]
local function finish(state, winner, why, events)
    state.phase, state.winner, state.why, state.replace = "ended", winner, why, {}
    events[#events + 1] = { k = "win", s = winner, why = why }
end

-- After a turn or a part of it: faints, and the end when a team has nobody left (replacements wait for the round's end).
---@param state DuelState
---@param events table[]
local function settle(state, events)
    local alive = {}
    for _, key in ipairs({ "a", "b" }) do
        local side = state.sides[key]
        local duelist = side.team[side.active]
        if duelist.hp <= 0 and not duelist.fainted then
            duelist.fainted, duelist.block, duelist.status, duelist.past = true, false, {}, addon.DuelEffects.NewPast()
            events[#events + 1] = { k = "faint", s = key, slot = side.active }
        end
        alive[key] = anyAlive(side)
    end
    if not alive.a and not alive.b then return finish(state, "draw", "ko", events) end
    if not alive.a then return finish(state, "b", "ko", events) end
    if not alive.b then return finish(state, "a", "ko", events) end
end

---@param side DuelSide
---@param slot any
---@return boolean
local function canEnter(side, slot)
    return type(slot) == "number" and slot ~= side.active and side.team[slot] ~= nil and side.team[slot].hp > 0
end

---@param state DuelState
---@param side "a"|"b"
---@param entry DuelMove
---@param action table
---@param events table[]
---@return boolean|nil ok
---@return string|nil reason
---@return DuelContext|nil context
---@return string|nil reason
local function resolve(state, side, entry, action, events)
    local context = addon.DuelMoves.Context(state, side, entry.id, Duel.Random(state.seed, state.turn), events)
    context.slot, context.charged = action.slot, action.charged
    local ok = pcall(function()
        local before = addon.DuelWaits.Before(context)
        entry.resolve(context)
        addon.DuelWaits.After(context, before)
    end)
    if not ok then return nil, action.k end
    return context
end

local BITE_ROLL = 17   -- added to the seed: the roll of a bite is not the one of the move before it
local ORDER_ROLL = 29  -- the roll that breaks a tie in speed

-- The duelist acts (or its turn is taken from it): its block, guard, counter, smoke and crystal end (they last until its next turn).
---@param duelist Duelist
local function ready(duelist)
    duelist.block = false
    for _, kind in ipairs({ "guard", "counter", "smoke", "crystal" }) do addon.DuelMoves.ClearStatus(duelist, kind) end
end

-- The turn of `side` is over: faints, cooldowns, silence and taunt of `actor`, `used` starts its cooldown.
---@param state DuelState
---@param side "a"|"b"
---@param events table[]
---@param actor Duelist the duelist that took the turn
---@param used? { id: string, cooldown: integer }
local function endTurn(state, side, events, actor, used)
    addon.DuelWaits.Bite(state, side, Duel.Random(state.seed + BITE_ROLL, state.turn)(), events)
    settle(state, events)
    if state.phase == "ended" then return end
    for _, duelist in ipairs(state.sides[side].team) do
        for id, left in pairs(duelist.cd) do duelist.cd[id] = left > 1 and left - 1 or nil end
    end
    for _, kind in ipairs({ "silence", "taunt" }) do
        local status = addon.DuelMoves.Status(actor, kind)
        if status then
            status.turns = status.turns - 1
            if status.turns <= 0 then addon.DuelMoves.ClearStatus(actor, kind) end
        end
    end
    addon.DuelWaits.Finish(state, side, actor, events)
    if used then actor.cd[used.id] = used.cooldown end
    state.turn = state.turn + 1
end

-- Runs a move of the active duelist of `side`; returns the cooldown it starts, or nil and why it failed.
---@return { id: string, cooldown: integer }|false|nil used
---@return string|nil reason
local function runMove(state, side, entry, action, events)
    events[#events + 1] = { k = "move", s = side, mv = entry.id, charged = action.charged }
    local first = #events
    local context, reason = resolve(state, side, entry, action, events)
    if not context then return nil, reason end
    context.user.lastMove = entry.id
    if not context.noCooldown and context.user.hp > 0 then
        addon.DuelEffects.Record(context.user, side, state.sides[side].active, entry, events, first)
    end
    if (entry.cooldown or 0) > 0 and not context.noCooldown and not context.readied then return { id = entry.id, cooldown = entry.cooldown } end
    return false
end

-- The start of a turn of `side`: its field, the active duelist's shield, damage and heal over time, the stew.
---@param state DuelState
---@param side "a"|"b"
---@param events table[]
local function startTurn(state, side, events)
    local DuelMoves = addon.DuelMoves
    local team = state.sides[side]
    local duelist = team.team[team.active]
    local field = state.field
    if field and field.s == side then
        field.turns = field.turns - 1
        if field.turns <= 0 then
            state.field = nil
            events[#events + 1] = { k = "fieldEnd", s = side, element = field.element }
        end
    end
    local shield = DuelMoves.Status(duelist, "shield")
    if shield then
        shield.turns = shield.turns - 1
        if shield.turns <= 0 then DuelMoves.ClearStatus(duelist, "shield") end
    end
    for _, kind in ipairs(DuelMoves.DOT_KINDS) do
        local status = DuelMoves.Status(duelist, kind)
        if status and duelist.hp > 0 then
            local amount = math.min(duelist.hp, math.max(1, math.floor(duelist.mhp * status.pct / 100 + 0.5)))
            duelist.hp = duelist.hp - amount
            events[#events + 1] = { k = "dot", s = side, t = side, kind = kind, d = amount, hp = duelist.hp }
            status.turns = status.turns - 1
            if status.turns <= 0 then DuelMoves.ClearStatus(duelist, kind) end
        end
    end
    local hot = DuelMoves.Status(duelist, "hot")
    if hot and duelist.hp > 0 then
        local amount = math.min(duelist.mhp - duelist.hp, math.max(1, math.floor(duelist.mhp * hot.pct / 100 + 0.5)))
        if amount > 0 then
            duelist.hp = duelist.hp + amount
            events[#events + 1] = { k = "heal", s = side, slot = team.active, d = amount, hp = duelist.hp }
        end
        hot.turns = hot.turns - 1
        if hot.turns <= 0 then DuelMoves.ClearStatus(duelist, "hot") end
    end
    addon.DuelWaits.Begin(state, side, events)
    settle(state, events)
end

-- A duelist whose turn runs by itself: "stun", "sleep", "charge", or nil.
---@param duelist Duelist
---@return string|nil
local function bound(duelist)
    for _, kind in ipairs({ "stun", "sleep", "charge" }) do if addon.DuelMoves.Status(duelist, kind) then return kind end end
end

-- Whether what an action does has nothing to work on: it needs the opponent's active duelist, and that one has fallen.
---@param state DuelState
---@param side "a"|"b"
---@param entry DuelMove
---@return boolean
local function missesTarget(state, side, entry)
    local enemies = state.sides[other(side)]
    if enemies.team[enemies.active].hp > 0 then return false end
    local needs = entry.needsTarget
    if type(needs) == "function" then return needs(state.sides[side], state) end
    return needs == true or addon.DuelAbilities.NeedsTarget(entry)
end

-- Why the active duelist of `side` can't take this action now, or nil when it can.
---@param state DuelState
---@param side "a"|"b"
---@param action table
---@return string|nil
local function usable(state, side, action)
    local team = state.sides[side]
    local duelist = team.team[team.active]
    if action.k == "switch" then return not canEnter(team, action.slot) and "slot" or nil end
    if action.k == "move" then
        local entry = addon.DuelMoves.MOVES[action.id]
        local known = false
        for _, id in ipairs(duelist.moves) do if id == action.id then known = true end end
        if not (entry and known) then return "move" end
        if (duelist.cd[action.id] or 0) > 0 then return "cooldown" end
        if addon.DuelMoves.Status(duelist, "silence") and (entry.cooldown or 0) > 0 then return "silenced" end
        if addon.DuelMoves.Status(duelist, "taunt") and (entry.power or 0) <= 0 then return "taunted" end
        if entry.usable then
            local ok, reason = entry.usable(duelist, team, state)
            if not ok then return reason or "move" end
        end
        return nil
    end
    if action.k == "item" then
        local entry = addon.DuelMoves.ITEMS[action.id]
        if not entry then return "item" end
        if team.items >= Duel.ITEMS_PER_FIGHT then return "items" end
        if entry.usable then
            local ok, reason = entry.usable(duelist, team, state, action.slot)
            if not ok then return reason or "item" end
        end
        return nil
    end
    return "action"
end

-- The duelist's action is taken from it (nothing is used up, no cooldown starts); `action` is nil when it had none.
local function lose(state, side, duelist, action, why, events)
    events[#events + 1] = { k = "lost", s = side, t = side, slot = state.sides[side].active, why = why,
        mv = action and action.k == "move" and action.id or nil, id = action and action.k == "item" and action.id or nil }
    duelist.lastMove = nil
    addon.DuelEffects.Pause(duelist)
end

-- The action of the active duelist of `side`; returns the cooldown it starts, if any.
---@return { id: string, cooldown: integer }|nil used
local function act(state, side, duelist, action, events)
    local team = state.sides[side]
    team.lastItem = nil
    if action.k == "switch" then
        addon.DuelWaits.Crossed(state, side, team.active, events)
        addon.DuelMoves.Leave(duelist)
        team.active = action.slot
        events[#events + 1] = { k = "switch", s = side, slot = action.slot }
        addon.DuelWaits.Crossed(state, side, action.slot, events)
        return nil
    end
    if action.k == "move" then
        local used, reason = runMove(state, side, addon.DuelMoves.MOVES[action.id], action, events)
        if used == nil then lose(state, side, duelist, action, reason, events) end
        return used or nil
    end
    events[#events + 1] = { k = "item", s = side, id = action.id }
    if not resolve(state, side, addon.DuelMoves.ITEMS[action.id], action, events) then
        lose(state, side, duelist, action, "item", events)
        return nil
    end
    team.lastItem = action.id
    team.items = team.items + 1
    duelist.lastMove = nil
    addon.DuelEffects.Pause(duelist)
end

-- What a stunned, sleeping or charging duelist does with its turn.
---@return { id: string, cooldown: integer }|nil used
local function actBound(state, side, duelist, kind, events)
    local DuelMoves = addon.DuelMoves
    if kind == "charge" then
        local id = DuelMoves.Status(duelist, "charge").move
        local entry = DuelMoves.MOVES[id]
        if entry and missesTarget(state, side, entry) then
            -- the charge is kept for the opponent that comes next
            events[#events + 1] = { k = "lost", s = side, t = side, slot = state.sides[side].active, why = "target", mv = id }
            return nil
        end
        DuelMoves.ClearStatus(duelist, "charge")
        return entry and runMove(state, side, entry, { k = "move", id = id, charged = true }, events) or nil
    end
    events[#events + 1] = { k = "skip", s = side, t = side, why = kind }
    addon.DuelEffects.Pause(duelist, true)
    local status = DuelMoves.Status(duelist, kind)
    if kind == "stun" then DuelMoves.ClearStatus(duelist, "stun") return nil end
    status.turns = status.turns - 1
    if status.turns <= 0 then
        DuelMoves.ClearStatus(duelist, "sleep")
        events[#events + 1] = { k = "wake", s = side, t = side }
    end
end

-- One turn of `side` with the action chosen for `chosen` (its active duelist when the round began).
---@param state DuelState
---@param side "a"|"b"
---@param action table|nil
---@param chosen Duelist
---@param events table[]
---@param part? "start"|"act" only the start (with the whole turn when it runs by itself) or only the rest
local function takeTurn(state, side, action, chosen, events, part)
    if part ~= "act" then
        startTurn(state, side, events)
        if state.phase == "ended" then return end
    end
    local team = state.sides[side]
    local duelist = team.team[team.active]
    local kind = part ~= "act" and duelist.hp > 0 and bound(duelist) or nil
    if part == "start" and not kind then return end
    ready(duelist)
    local used
    if kind then
        used = actBound(state, side, duelist, kind, events)
    elseif duelist.hp > 0 then
        local why = duelist ~= chosen and "replaced" or not action and "woken" or usable(state, side, action)
        if not why and action.k ~= "switch" then
            local entry = (action.k == "move" and addon.DuelMoves.MOVES or addon.DuelMoves.ITEMS)[action.id]
            if missesTarget(state, side, entry) then why = "target" end
        end
        if why then
            team.lastItem = nil
            lose(state, side, duelist, action, why, events)
        else
            used = act(state, side, duelist, action, events)
        end
    end
    endTurn(state, side, events, duelist, used)
end

-- One turn of one side alone, for the bot and the tests: a new state and its events.
---@param state DuelState
---@param side "a"|"b"
---@param action table|nil
---@param part? "start"|"act"
---@return DuelState
---@return table[] events
function Duel.Turn(state, side, action, part)
    local result, events = copy(state), {}
    takeTurn(result, side, action, Duel.Active(result, side), events, part)
    return result, events
end

---@param duelist Duelist
---@param speed? "quick"|"normal"|"slow"
---@return integer
function Duel.SpeedOf(duelist, speed)
    return math.floor((duelist.f.spd or 0) * addon.DuelMoves.SPEEDS[speed or "normal"] / 100 + 0.5)
end

local ORDER_REASONS = { "switch", "item", "first", "speed" }

-- The order group of what a side does this round and the speed it does it with.
local function haste(state, side, action)
    local duelist = Duel.Active(state, side)
    local kind = bound(duelist)
    if kind then
        local charge = kind == "charge" and addon.DuelMoves.Status(duelist, "charge")
        local entry = charge and addon.DuelMoves.MOVES[charge.move]
        return 4, Duel.SpeedOf(duelist, entry and entry.speed), entry ~= nil and entry ~= false
    end
    if not action then return 4, Duel.SpeedOf(duelist), false end
    if action.k == "switch" then return 1, Duel.SpeedOf(duelist), true end
    if action.k == "item" then return 2, Duel.SpeedOf(duelist), true end
    local entry = addon.DuelMoves.MOVES[action.id]
    if entry and entry.first then return 3, Duel.SpeedOf(duelist), true end
    return 4, Duel.SpeedOf(duelist, entry and entry.speed), true
end

-- Who runs first this round and why: "switch", "item", "first", "speed" or "roll" (the same speed); `a` and `b` are the
-- speeds the two act with, `both` whether both really act.
---@param state DuelState
---@param actions { a: table|nil, b: table|nil }
---@return { first: "a"|"b", why: string, a: integer, b: integer, both: boolean }
function Duel.Order(state, actions)
    local groupA, speedA, actsA = haste(state, "a", actions.a)
    local groupB, speedB, actsB = haste(state, "b", actions.b)
    local first, why
    if groupA ~= groupB then
        first, why = groupA < groupB and "a" or "b", ORDER_REASONS[math.min(groupA, groupB)]
    elseif speedA ~= speedB then
        first, why = speedA > speedB and "a" or "b", "speed"
    else
        first, why = Duel.Random(state.seed + ORDER_ROLL, state.turn)() < 0.5 and "a" or "b", "roll"
    end
    return { first = first, why = why, a = speedA, b = speedB, both = actsA and actsB }
end

-- Whether `side` has an action to choose in this round.
---@param state DuelState
---@param side "a"|"b"
---@return boolean
function Duel.MustChoose(state, side)
    return state.phase == "choose" and state.sides[side] ~= nil and bound(Duel.Active(state, side)) == nil
end

-- Runs the round with the chosen actions, then every following round in which nobody has anything to choose.
---@param state DuelState changed in place
---@param actions { a: table|nil, b: table|nil }
---@param events table[]
---@param parts? { last: integer, state: DuelState }[] filled with the state after each part of the events
local function runRounds(state, actions, events, parts)
    local function part() if parts then parts[#parts + 1] = { last = #events, state = copy(state) } end end
    while true do
        local order = Duel.Order(state, actions)
        if order.both then events[#events + 1] = { k = "order", s = order.first, why = order.why, a = order.a, b = order.b } part() end
        local chosen = { a = Duel.Active(state, "a"), b = Duel.Active(state, "b") }
        for _, side in ipairs({ order.first, other(order.first) }) do
            takeTurn(state, side, actions[side], chosen[side], events)
            if state.phase == "ended" then return end
            part()
        end
        if state.round >= Duel.ROUND_LIMIT then
            local shareA, shareB = healthShare(state.sides.a), healthShare(state.sides.b)
            return finish(state, shareA > shareB and "a" or shareB > shareA and "b" or "draw", "turns", events)
        end
        for _, side in ipairs({ "a", "b" }) do
            if Duel.Active(state, side).hp <= 0 then state.replace[side], state.phase = true, "replace" end
        end
        if state.phase == "replace" then return end
        state.round = state.round + 1
        if Duel.MustChoose(state, "a") or Duel.MustChoose(state, "b") then return end
        actions = {}
    end
end

-- The reason an action can't be chosen now, or nil when it can.
---@param state DuelState
---@param side "a"|"b"
---@param action table
---@return string|nil
function Duel.Refusal(state, side, action)
    if type(state) ~= "table" or state.phase == "ended" then return "ended" end
    if type(action) ~= "table" then return "action" end
    if action.k == "forfeit" then return nil end
    local team = state.sides[side]
    if not team then return "side" end
    if state.phase == "replace" then
        if action.k ~= "replace" then return "replace" end
        if not state.replace[side] then return "turn" end
        return not canEnter(team, action.slot) and "slot" or nil
    end
    if action.k == "replace" then return "phase" end
    if not Duel.MustChoose(state, side) then return "turn" end
    return usable(state, side, action)
end

-- Runs a round: `actions` has one action for every side that must choose. Returns the new state and its events, or nil
-- and the reason ("choose": an action is missing).
---@param state DuelState
---@param actions { a: table|nil, b: table|nil }
---@param parts? { last: integer, state: DuelState }[] an empty table to fill for whoever plays the events: the state after each turn
---@return DuelState|nil
---@return table[]|string events, or the reason
function Duel.ResolveRound(state, actions, parts)
    if state.phase ~= "choose" then return nil, state.phase == "ended" and "ended" or "phase" end
    for _, side in ipairs({ "a", "b" }) do
        if Duel.MustChoose(state, side) and not actions[side] then return nil, "choose" end
        if actions[side] then
            local kind = actions[side].k
            if kind ~= "move" and kind ~= "switch" and kind ~= "item" then return nil, "action" end
            local refusal = Duel.Refusal(state, side, actions[side])
            if refusal then return nil, refusal end
        end
    end
    local result, events = copy(state), {}
    runRounds(result, actions, events, parts)
    return result, events
end

-- Applies what one side does alone: a forfeit, or the replacement of a fainted duelist. Returns the new state and its
-- events, or nil and the reason it is not allowed (moves, switches and items only run in a round).
---@param state DuelState
---@param side "a"|"b"
---@param action table
---@param parts? { last: integer, state: DuelState }[] as for Duel.ResolveRound
---@return DuelState|nil
---@return table[]|string events, or the reason
function Duel.Apply(state, side, action, parts)
    local refusal = Duel.Refusal(state, side, action)
    if refusal then return nil, refusal end
    if side ~= "a" and side ~= "b" then return nil, "side" end
    if action.k ~= "forfeit" and action.k ~= "replace" then return nil, "phase" end
    local result, events = copy(state), {}
    if action.k == "forfeit" then
        finish(result, other(side), "forfeit", events)
        return result, events
    end
    result.sides[side].active = action.slot
    events[#events + 1] = { k = "switch", s = side, slot = action.slot }
    addon.DuelWaits.Crossed(result, side, action.slot, events)
    if parts then parts[#parts + 1] = { last = #events, state = copy(result) } end
    result.replace[side] = nil
    if not (result.replace.a or result.replace.b) then
        result.phase, result.round = "choose", result.round + 1
        if not (Duel.MustChoose(result, "a") or Duel.MustChoose(result, "b")) then runRounds(result, {}, events, parts) end
    end
    return result, events
end

-- A number both clients compute from their state: equal states give equal checksums (fields in a fixed order).
---@param state DuelState
---@return integer
function Duel.Checksum(state)
    local parts = { state.turn, state.round, state.phase, state.replace.a and 1 or 0, state.replace.b and 1 or 0 }
    for _, key in ipairs({ "a", "b" }) do
        local side = state.sides[key]
        parts[#parts + 1] = side.active
        parts[#parts + 1] = side.items
        parts[#parts + 1] = side.revived and 1 or 0
        parts[#parts + 1] = addon.DuelWaits.Key(side)
        for _, duelist in ipairs(side.team) do
            parts[#parts + 1] = duelist.hp
            parts[#parts + 1] = duelist.stages.atk
            parts[#parts + 1] = duelist.stages.def
            parts[#parts + 1] = duelist.block and 1 or 0
            parts[#parts + 1] = duelist.lastMove or "-"
            parts[#parts + 1] = addon.DuelEffects.PastKey(duelist.past)
            local ids = {}
            for id in pairs(duelist.cd or {}) do ids[#ids + 1] = id end
            table.sort(ids)
            for _, id in ipairs(ids) do parts[#parts + 1] = id .. "=" .. duelist.cd[id] end
            for _, status in ipairs(duelist.status or {}) do
                parts[#parts + 1] = table.concat({ status.kind, status.turns or "", status.pct or "", status.hp or "",
                    status.share or "", status.move or "", status.full or "", status.uses or "", status.power or "",
                    status.bonus or "" }, ":")
            end
        end
    end
    local field = state.field
    parts[#parts + 1] = field and table.concat({ field.element, field.turns, field.bonus, field.s }, ":") or "-"
    return Duel.Seed(table.concat(parts, ","))
end

-- The active duelist of a side.
---@param state DuelState
---@param side "a"|"b"
---@return Duelist
function Duel.Active(state, side)
    local team = state.sides[side]
    return team.team[team.active]
end
