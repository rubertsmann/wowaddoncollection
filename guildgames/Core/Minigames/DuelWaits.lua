local addonName, addon = ...

-- Duel effects that wait: marks on the target (weaken, panic, echo), traps and preparations on the user (smoke,
-- ambush, crystal, coating, bloodthirst) and effects on a whole side of the field (vines, stew, pack, jets). Marks and
-- preparations are statuses of a duelist; side effects are `side.waits`, an ordered list of { kind, turns?, pct?,
-- power?, hits? } with at most one entry per kind and MOST entries. The same move again renews, nothing stacks.
-- Two rules hold everywhere: only what lay there before an action goes off in it, and what goes off sets off nothing
-- else (its damage takes none of the paths a hit takes). Pure Lua. Loaded after DuelEffects, before DuelAbilities.
---@class DuelWaitsModule
local DuelWaits = {}
addon.DuelWaits = DuelWaits
local DuelMoves, DuelEffects = addon.DuelMoves, addon.DuelEffects

DuelWaits.MOST = 3                                -- side effects on one side at once: a further one ends the oldest
DuelWaits.HELPS = { stew = true, pack = true }    -- the side effects a dispel takes from the target's side

---@param side "a"|"b"
local function other(side) return side == "a" and "b" or "a" end

---@param state DuelState
---@param side "a"|"b"
---@return Duelist
local function active(state, side) local team = state.sides[side]; return team.team[team.active] end

------------------------------------------------------------------ side effects

---@param side DuelSide
---@param kind string
---@return table|nil wait
---@return integer|nil index
function DuelWaits.On(side, kind)
    for index, wait in ipairs(side.waits or {}) do if wait.kind == kind then return wait, index end end
    return nil
end

---@param events table[]
---@param key "a"|"b"
---@param kind string
local function ended(events, key, kind) events[#events + 1] = { k = "waitEnd", s = key, t = key, what = kind } end

-- Lays a side effect (renews one of the same kind in place).
---@param state DuelState
---@param key "a"|"b"
---@param kind string
---@param fields table
---@param events table[]
local function lay(state, key, kind, fields, events)
    local side = state.sides[key]
    side.waits = side.waits or {}
    local wait = { kind = kind }
    for field, value in pairs(fields) do wait[field] = value end
    local _, index = DuelWaits.On(side, kind)
    if not index and #side.waits >= DuelWaits.MOST then ended(events, key, table.remove(side.waits, 1).kind) end
    side.waits[index or #side.waits + 1] = wait
end

---@param state DuelState
---@param key "a"|"b"
---@param kind string
---@param events table[]
local function lift(state, key, kind, events)
    local _, index = DuelWaits.On(state.sides[key], kind)
    if not index then return end
    table.remove(state.sides[key].waits, index)
    ended(events, key, kind)
end

-- One turn less for side effect `kind`.
local function tick(state, key, kind, events)
    local wait = DuelWaits.On(state.sides[key], kind)
    if not wait then return end
    wait.turns = wait.turns - 1
    if wait.turns <= 0 then lift(state, key, kind, events) end
end

-- The side effects as text (Duel.Checksum, the bot's comparison).
---@param side DuelSide
---@return string
function DuelWaits.Key(side)
    local parts = {}
    for index, wait in ipairs(side.waits or {}) do
        parts[index] = table.concat({ wait.kind, wait.turns or "", wait.pct or "", wait.power or "", wait.hits or "", wait.fresh and 1 or "" }, ":")
    end
    return table.concat(parts, "+")
end

-- What a dispel takes besides raised stats and shield: the target's preparations and its side's helpful effects.
---@param state DuelState
---@param key "a"|"b" the target's side
---@param events table[]
function DuelWaits.Dispel(state, key, events)
    local target = active(state, key)
    for _, kind in ipairs(DuelMoves.PREPARED) do DuelMoves.ClearStatus(target, kind) end
    for index = #(state.sides[key].waits or {}), 1, -1 do
        local kind = state.sides[key].waits[index].kind
        if DuelWaits.HELPS[kind] then lift(state, key, kind, events) end
    end
end

-- Fixed damage past block, guard and shield that sets off nothing; returns the points.
local function sting(duelist, points, floor)
    local amount = math.min(duelist.hp - (floor or 0), math.max(1, math.floor(points + 0.5)))
    if amount <= 0 then return 0 end
    duelist.hp = duelist.hp - amount
    return amount
end

-- Damage of a strike by the active one of `from` at the active one of the other side, element matchup included.
local function struck(state, from, power, element, roll)
    local target = active(state, other(from))
    local amount = DuelMoves.DamageAmount(active(state, from), target, power, roll, true)
    return sting(target, amount * addon.DuelAbilities.Factor(element, target.f.ty)), target
end

-- Vines: a duelist of `key` leaves the field or enters it. They never take its last health.
---@param state DuelState
---@param key "a"|"b"
---@param slot integer
---@param events table[]
function DuelWaits.Crossed(state, key, slot, events)
    local vines = DuelWaits.On(state.sides[key], "vines")
    local duelist = state.sides[key].team[slot]
    if not vines or duelist.hp <= 0 then return end
    local amount = sting(duelist, duelist.mhp * vines.pct / 100, 1)
    if amount > 0 then events[#events + 1] = { k = "vines", s = other(key), t = key, slot = slot, d = amount, hp = duelist.hp } end
end

-- The start of a turn of `key`: the stew feeds whoever fights.
---@param state DuelState
---@param key "a"|"b"
---@param events table[]
function DuelWaits.Begin(state, key, events)
    local stew = DuelWaits.On(state.sides[key], "stew")
    if not stew then return end
    local team = state.sides[key]
    local duelist = team.team[team.active]
    if duelist.hp <= 0 then return end
    local amount = math.min(duelist.mhp - duelist.hp, math.max(1, math.floor(duelist.mhp * stew.pct / 100 + 0.5)))
    if amount > 0 then
        duelist.hp = duelist.hp + amount
        events[#events + 1] = { k = "stew", s = key, slot = team.active, d = amount, hp = duelist.hp }
    end
    tick(state, key, "stew", events)
end

-- The end of a turn of `key` (a skipped one too): the pack bites, from the turn after it was called.
---@param state DuelState
---@param key "a"|"b"
---@param roll number
---@param events table[]
function DuelWaits.Bite(state, key, roll, events)
    local pack = DuelWaits.On(state.sides[key], "pack")
    if not pack or active(state, key).hp <= 0 then return end
    if pack.fresh then
        pack.fresh = nil
        return
    end
    local amount, target = struck(state, key, pack.power, "physical", roll)
    if amount > 0 then events[#events + 1] = { k = "pack", s = key, t = other(key), d = amount, hp = target.hp } end
end

-- The end of a turn of `key` that `actor` took: what lies on its side and on it loses a turn.
---@param state DuelState
---@param key "a"|"b"
---@param actor Duelist
---@param events table[]
function DuelWaits.Finish(state, key, actor, events)
    for _, kind in ipairs({ "vines", "jets" }) do tick(state, key, kind, events) end
    local thirst = DuelMoves.Status(actor, "bloodthirst")
    if thirst then
        thirst.turns = thirst.turns - 1
        if thirst.turns <= 0 then
            DuelMoves.ClearStatus(actor, "bloodthirst")
            ended(events, key, "bloodthirst")
        end
    end
    if not DuelMoves.Status(actor, "silence") then DuelMoves.ClearStatus(actor, "echo") end
end

------------------------------------------------------------------ inside a hit (DuelContext.Damage)

-- Whether the hit goes into the target's smoke: it misses, and the target's next attack comes out of the smoke.
---@param context DuelContext
---@return boolean
function DuelWaits.Evaded(context)
    local smoke = DuelMoves.Status(context.target, "smoke")
    if not smoke then return false end
    DuelMoves.ClearStatus(context.target, "smoke")
    DuelMoves.SetStatus(context.target, "ambush", { pct = smoke.pct })
    context.Event("miss", { t = context.other, mv = context.id })
    context.events[#context.events + 1] = { k = "smoke", s = context.other, t = context.side, on = true }
    return true
end

-- The factor the user's preparations and the mark on it put on its damage.
---@param context DuelContext
---@return number
function DuelWaits.Factor(context)
    local user, bonus = context.user, 0
    local ambush, coating, weaken = DuelMoves.Status(user, "ambush"), DuelMoves.Status(user, "coating"), DuelMoves.Status(user, "weaken")
    if ambush then bonus = bonus + ambush.pct end
    if coating and DuelMoves.Status(context.target, coating.move) then bonus = bonus + coating.bonus end
    return (1 + bonus / 100) * (weaken and 1 - weaken.pct / 100 or 1)
end

-- After a hit landed: a pack of the target's side loses heart, a crystalline gaze catches the attacker.
---@param context DuelContext
function DuelWaits.Hit(context)
    local pack = DuelWaits.On(context.state.sides[context.other], "pack")
    if pack then
        pack.hits = pack.hits - 1
        if pack.hits <= 0 then lift(context.state, context.other, "pack", context.events) end
    end
    if DuelMoves.Status(context.target, "crystal") and context.user.hp > 0 then
        DuelMoves.ClearStatus(context.target, "crystal")
        DuelMoves.SetStatus(context.user, "stun", {})
        context.events[#context.events + 1] = { k = "crystal", s = context.other, t = context.side, on = true }
    end
end

------------------------------------------------------------------ around a whole move or item

-- What lay there before the action (only that may go off in it).
---@param context DuelContext
---@return table before
function DuelWaits.Before(context)
    local before = { first = #context.events, target = context.target, on = {} }
    for _, kind in ipairs({ "weaken", "echo", "ambush", "coating", "bloodthirst" }) do
        before.on[kind] = DuelMoves.Status(context.user, kind) ~= nil
    end
    before.panic = DuelMoves.Status(context.target, "panic") ~= nil
    before.jets = DuelWaits.On(context.state.sides[context.side], "jets") ~= nil
    return before
end

-- One use less for a status of the user.
local function useUp(context, kind)
    local status = DuelMoves.Status(context.user, kind)
    if not status then return end
    status.uses = status.uses - 1
    if status.uses <= 0 then
        DuelMoves.ClearStatus(context.user, kind)
        ended(context.events, context.side, kind)
    end
end

-- After the action: the marks and preparations its hits set off, then what a move itself sets off (echo, jets).
---@param context DuelContext
---@param before table
function DuelWaits.After(context, before)
    local state, side, events, user, target = context.state, context.side, context.events, context.user, before.target
    local hit, attacked = false, false
    for index = before.first + 1, #events do
        local event = events[index]
        if event.s == side then
            if event.k == "hit" then hit, attacked = true, true elseif event.k == "miss" then attacked = true end
        end
    end
    local stillThere = target.hp > 0 and active(state, context.other) == target
    if attacked and before.on.ambush then DuelMoves.ClearStatus(user, "ambush") end
    if hit and before.on.coating then
        local coating = DuelMoves.Status(user, "coating")
        if coating and stillThere then
            DuelMoves.SetStatus(target, coating.move, { turns = coating.turns, pct = coating.pct, full = coating.turns })
            context.Event("dot", { t = context.other, kind = coating.move, turns = coating.turns })
        end
        useUp(context, "coating")
    end
    if attacked and before.on.weaken and DuelMoves.Status(user, "weaken") then
        useUp(context, "weaken")
        local marker = active(state, context.other)
        if marker.hp > 0 then
            local stages = marker.stages
            local now = math.min(DuelMoves.STAGE_LIMIT, stages.atk + 1)
            events[#events + 1] = { k = "boost", s = context.other, t = context.other, stat = "atk", st = now - stages.atk, now = now }
            stages.atk = now
        end
    end
    if hit and before.panic and stillThere and #DuelEffects.Waiting(state.sides[context.other]) > 0 then
        DuelMoves.ClearStatus(target, "panic")
        context.Event("panic", { t = context.other, on = true })
        context.sprung = true
        addon.DuelAbilities.APPLY.forceSwitch(context, {}, 0)
    end
    if target.hp <= 0 and before.on.bloodthirst and user.hp > 0 then
        context.Boost("self", "atk", 1)
        addon.DuelAbilities.APPLY.resetCooldowns(context)
        context.readied = true
    end
    if not DuelMoves.MOVES[context.id] or context.noCooldown then return end
    local echo = before.on.echo and DuelMoves.Status(user, "silence") and DuelMoves.Status(user, "echo")
    if echo and user.hp > 0 and active(state, context.other).hp > 0 then
        local amount = struck(state, context.other, echo.power, "shadow", context.Random())
        events[#events + 1] = { k = "echo", s = context.other, t = side, d = amount, hp = user.hp }
    end
    local jets = before.jets and DuelWaits.On(state.sides[side], "jets")
    if jets and user.hp > 0 and (context.entry.cooldown or 0) > 0 then
        local amount = sting(user, user.mhp * jets.pct / 100)
        events[#events + 1] = { k = "jets", s = context.other, t = side, d = amount, hp = user.hp }
    end
end

------------------------------------------------------------------ the effects that lay them

local APPLY = DuelEffects.APPLY

-- marks on the target
function APPLY.weaken(context, effect)
    DuelMoves.SetStatus(context.target, "weaken", { uses = effect.uses, pct = effect.pct })
    context.Event("weaken", { t = context.other, uses = effect.uses })
end

function APPLY.panic(context)
    DuelMoves.SetStatus(context.target, "panic", {})
    context.Event("panic", { t = context.other })
end

-- goes off while the target is silenced (Finish ends it with the silence)
function APPLY.echo(context, effect)
    DuelMoves.SetStatus(context.target, "echo", { power = effect.power })
    context.Event("echo", { t = context.other })
end

-- preparations of the user
function APPLY.smoke(context, effect)
    DuelMoves.SetStatus(context.user, "smoke", { pct = effect.pct })
    context.Event("smoke")
end

function APPLY.crystal(context)
    DuelMoves.SetStatus(context.user, "crystal", {})
    context.Event("crystal")
end

-- (`move` of the status holds the kind of damage over time)
function APPLY.coating(context, effect)
    DuelMoves.SetStatus(context.user, "coating", { uses = effect.uses, move = effect.kind, turns = effect.turns, pct = effect.pct,
        bonus = effect.bonus })
    context.Event("coating", { uses = effect.uses })
end

-- the end of this very turn takes one off again
function APPLY.bloodthirst(context, effect)
    DuelMoves.SetStatus(context.user, "bloodthirst", { turns = effect.turns + 1 })
    context.Event("bloodthirst", { turns = effect.turns })
end

-- effects on a side
function APPLY.vines(context, effect)
    lay(context.state, context.other, "vines", { turns = effect.turns, pct = effect.pct }, context.events)
    context.Event("vines", { t = context.other, turns = effect.turns })
end

function APPLY.jets(context, effect)
    lay(context.state, context.other, "jets", { turns = effect.turns, pct = effect.pct }, context.events)
    context.Event("jets", { t = context.other, turns = effect.turns })
end

function APPLY.stew(context, effect)
    lay(context.state, context.side, "stew", { turns = effect.turns, pct = effect.pct }, context.events)
    context.Event("stew", { turns = effect.turns })
end

function APPLY.pack(context, effect)
    lay(context.state, context.side, "pack", { power = effect.power, hits = effect.hits, fresh = true }, context.events)
    context.Event("pack")
end

-- at once: the target's cooldown move that is ready first (then the longer cooldown, then its place) waits longer
function APPLY.lock(context, effect)
    local target, best, bestLeft, bestCooldown = context.target, nil, nil, nil
    for _, id in ipairs(target.moves) do
        local cooldown = DuelMoves.MOVES[id] and DuelMoves.MOVES[id].cooldown or 0
        local left = target.cd[id] or 0
        if cooldown > 0 and (not best or left < bestLeft or left == bestLeft and cooldown > bestCooldown) then
            best, bestLeft, bestCooldown = id, left, cooldown
        end
    end
    if not best then return end
    target.cd[best] = bestLeft + effect.turns
    context.Event("lock", { t = context.other, mv = best, turns = effect.turns })
end

-- at once: a damage over time on every living enemy (a waiting one suffers it while it fights)
function APPLY.plague(context, effect)
    for _, duelist in ipairs(context.state.sides[context.other].team) do
        if duelist.hp > 0 then DuelMoves.SetStatus(duelist, effect.kind, { turns = effect.turns, pct = effect.pct, full = effect.turns }) end
    end
    context.Event("plague", { t = context.other, kind = effect.kind, turns = effect.turns })
end

-- effect type -> who carries what it lays: the target, the user, the enemy side, the own side
local CARRIER = { weaken = "target", panic = "target", echo = "target", smoke = "user", crystal = "user", coating = "user",
    bloodthirst = "user", vines = "enemies", jets = "enemies", stew = "team", pack = "team" }
DuelWaits.CARRIER = CARRIER

-- Whether everything a move lays lies there already (the bot then prefers something else); nil: it lays nothing.
---@param entry DuelMove|nil
---@param state DuelState
---@param side "a"|"b"
---@return boolean|nil
function DuelWaits.Running(entry, state, side)
    local result, look = nil, nil
    for _, effect in ipairs(entry and entry.effects or {}) do
        local carrier = CARRIER[effect.type]
        if carrier then
            look = look or DuelEffects.Look(state, side, entry.id)
            local there
            if carrier == "team" or carrier == "enemies" then there = DuelWaits.On(look[carrier], effect.type)
            else there = DuelMoves.Status(look[carrier], effect.type) or effect.type == "smoke" and DuelMoves.Status(look.user, "ambush") end
            if not there then return false end
            result = true
        end
    end
    return result
end
