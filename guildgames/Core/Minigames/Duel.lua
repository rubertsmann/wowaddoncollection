local addonName, addon = ...

-- Companion duels: a turn-based fight of two teams of 1..TEAM_LIMIT companions. Pure and deterministic: the two clients
-- of a duel feed the same actions into the same state and get the same result (randomness only from the fight id and
-- the turn). Moves and battle item effects come from DuelMoves; this module only runs the turns.
--
-- Turns alternate; the side whose first duelist is faster starts (a tie: side a, the inviter). A turn is one action:
--   { k = "move", id }   { k = "switch", slot }   { k = "item", id, slot? }   { k = "forfeit" } (any time, either side)
-- A fainted active duelist must be replaced by its owner ({ k = "replace", slot }) before the next turn; that is free.
-- Apply never changes the state it gets: it returns a new state and the events, or nil and a reason.
--
-- The start of a side's turn (its active duelist): its own field ticks; the shield ticks; damage and heal over time tick (a faint: the replacement comes first, then the turn); a stunned or sleeping
-- duelist skips the turn and a charging one fires its charged move, both on their own. The end of a side's turn: the
-- whole team's cooldowns and the actor's silence and taunt tick. Cooldown N = blocked for the next N own turns.
-- Block, guard and counter last until the duelist acts again (or its turn is skipped).
---@class DuelModule
local Duel = {}
addon.Duel = Duel

Duel.TEAM_LIMIT = 6
Duel.TURN_LIMIT = 150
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
---@field turn integer
---@field side "a"|"b" whose turn it is
---@field phase "turn"|"replace"|"ended"
---@field replace { a: boolean|nil, b: boolean|nil } sides that must pick a replacement
---@field sides { a: DuelSide, b: DuelSide }
---@field winner "a"|"b"|"draw"|nil
---@field why string|nil how it ended: "ko", "forfeit", "turns"
---@field field { element: string, turns: integer, bonus: number, s: "a"|"b" }|nil the arena field (one at a time)
---@field begun integer the turn whose start was processed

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
    local speedA, speedB = sideA.team[1].f.spd or 0, sideB.team[1].f.spd or 0
    return { seed = Duel.Seed(id), turn = 1, side = speedB > speedA and "b" or "a", phase = "turn", replace = {},
        sides = { a = sideA, b = sideB }, begun = 1 }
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

-- After the events of an action: faints, the end, replacements.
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
    for _, key in ipairs({ "a", "b" }) do
        local side = state.sides[key]
        if side.team[side.active].hp <= 0 then state.replace[key] = true end
    end
    if state.replace.a or state.replace.b then state.phase = "replace" end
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
    local ok = pcall(entry.resolve, context)
    if not ok then return nil, action.k end
    return context
end

local beginTurn

-- The duelist acts (or its turn is taken from it): its block, guard and counter end (they last until its next turn).
---@param duelist Duelist
local function ready(duelist)
    duelist.block = false
    addon.DuelMoves.ClearStatus(duelist, "guard")
    addon.DuelMoves.ClearStatus(duelist, "counter")
end

-- The turn of `side` is over: faints, cooldowns, silence and taunt of `actor`, `used` starts its cooldown, the turn
-- passes, the turn limit, the next side's turn start.
---@param state DuelState
---@param side "a"|"b"
---@param events table[]
---@param actor Duelist the duelist that took the turn
---@param used? { id: string, cooldown: integer }
local function endTurn(state, side, events, actor, used)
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
    if used then actor.cd[used.id] = used.cooldown end
    state.turn, state.side = state.turn + 1, other(side)
    if state.turn > Duel.TURN_LIMIT then
        local shareA, shareB = healthShare(state.sides.a), healthShare(state.sides.b)
        return finish(state, shareA > shareB and "a" or shareB > shareA and "b" or "draw", "turns", events)
    end
    beginTurn(state, events)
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
    if (entry.cooldown or 0) > 0 and not context.noCooldown then return { id = entry.id, cooldown = entry.cooldown } end
    return false
end

-- The start of the turn of state.side (once per turn; after a replacement the new duelist acts without it).
---@param state DuelState
---@param events table[]
beginTurn = function(state, events)
    if state.phase ~= "turn" or state.begun == state.turn then return end
    state.begun = state.turn
    local DuelMoves = addon.DuelMoves
    local side = state.side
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
    settle(state, events)
    if state.phase ~= "turn" then return end
    local skipped = DuelMoves.Status(duelist, "stun") or DuelMoves.Status(duelist, "sleep") or DuelMoves.Status(duelist, "charge")
    if skipped then ready(duelist) end
    if DuelMoves.Status(duelist, "stun") then
        DuelMoves.ClearStatus(duelist, "stun")
        events[#events + 1] = { k = "skip", s = side, t = side, why = "stun" }
        addon.DuelEffects.Pause(duelist, true)
        return endTurn(state, side, events, duelist, nil)
    end
    local sleep = DuelMoves.Status(duelist, "sleep")
    if sleep then
        sleep.turns = sleep.turns - 1
        events[#events + 1] = { k = "skip", s = side, t = side, why = "sleep" }
        addon.DuelEffects.Pause(duelist, true)
        if sleep.turns <= 0 then
            DuelMoves.ClearStatus(duelist, "sleep")
            events[#events + 1] = { k = "wake", s = side, t = side }
        end
        return endTurn(state, side, events, duelist, nil)
    end
    local charge = DuelMoves.Status(duelist, "charge")
    if charge then
        DuelMoves.ClearStatus(duelist, "charge")
        local entry = DuelMoves.MOVES[charge.move]
        if entry then
            local used = runMove(state, side, entry, { k = "move", id = entry.id, charged = true }, events)
            return endTurn(state, side, events, duelist, used or nil)
        end
    end
end

-- The reason a move or item can't be used now, or nil when it can.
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
    if state.side ~= side then return "turn" end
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

-- Applies one action of `side`. Returns the new state and its events, or nil and the reason it is not allowed.
---@param state DuelState
---@param side "a"|"b"
---@param action table
---@return DuelState|nil
---@return table[]|string events, or the reason
function Duel.Apply(state, side, action)
    local refusal = Duel.Refusal(state, side, action)
    if refusal then return nil, refusal end
    local result, events = copy(state), {}
    if action.k == "forfeit" then
        if side ~= "a" and side ~= "b" then return nil, "side" end
        finish(result, other(side), "forfeit", events)
        return result, events
    end
    local team = result.sides[side]
    if action.k == "replace" then
        team.active = action.slot
        events[#events + 1] = { k = "switch", s = side, slot = action.slot }
        result.replace[side] = nil
        if not (result.replace.a or result.replace.b) then
            result.phase = "turn"
            beginTurn(result, events)
        end
        return result, events
    end
    local actor = team.team[team.active]
    ready(actor)
    team.lastItem = action.k == "item" and action.id or nil
    local used
    if action.k == "switch" then
        addon.DuelMoves.Leave(actor)
        team.active = action.slot
        events[#events + 1] = { k = "switch", s = side, slot = action.slot }
    elseif action.k == "move" then
        local reason
        used, reason = runMove(result, side, addon.DuelMoves.MOVES[action.id], action, events)
        if used == nil then return nil, reason end
    else
        local entry = addon.DuelMoves.ITEMS[action.id]
        events[#events + 1] = { k = "item", s = side, id = action.id }
        local context, reason = resolve(result, side, entry, action, events)
        if not context then return nil, reason end
        team.items = team.items + 1
        actor.lastMove = nil
        addon.DuelEffects.Pause(actor)
    end
    endTurn(result, side, events, actor, used or nil)
    return result, events
end

-- A number both clients compute from their state: equal states give equal checksums (fields in a fixed order).
---@param state DuelState
---@return integer
function Duel.Checksum(state)
    local parts = { state.turn, state.side, state.phase, state.replace.a and 1 or 0, state.replace.b and 1 or 0 }
    for _, key in ipairs({ "a", "b" }) do
        local side = state.sides[key]
        parts[#parts + 1] = side.active
        parts[#parts + 1] = side.items
        parts[#parts + 1] = side.revived and 1 or 0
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
                    status.share or "", status.move or "", status.full or "" }, ":")
            end
        end
    end
    local field = state.field
    parts[#parts + 1] = field and table.concat({ field.element, field.turns, field.bonus, field.s }, ":") or "-"
    parts[#parts + 1] = state.begun or 0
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
