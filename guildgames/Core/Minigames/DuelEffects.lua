local addonName, addon = ...

-- The parts of a duel ability that look at what happened before: conditions (`when`), counts (`scale`, `bolts`) and
-- the effects that move, use up or renew what is already on the field (burst, feast, passOn, steal, throw, ...).
-- DuelAbilities runs them in its one generic resolve; this file knows no ability by name. Pure Lua, no `pairs` order
-- in anything that changes a state. Loaded after DuelMoves, before DuelAbilities.
---@class DuelEffectsModule
local DuelEffects = {}
addon.DuelEffects = DuelEffects
local DuelMoves = addon.DuelMoves

------------------------------------------------------------------ what a duelist did (duelist.past)

---@class DuelPast
---@field did? "hit"|"still"|"miss" its last action: a move that hit, one without a hit, a miss; nil after an item or a skipped turn
---@field healed? boolean its last move healed it
---@field streak integer moves in a row that hit
---@field acted? boolean it used a move since it entered
---@field skipped? boolean its last turn was skipped (stun, sleep)
---@field used table<string, boolean> the moves it used since it entered
---@field last? string the move of its last action
---@field same integer how often in a row it used that move
---@field form integer how often it used a move with forms (rotate) since it entered

---@return DuelPast
function DuelEffects.NewPast() return { streak = 0, used = {}, same = 0, form = 0 } end

-- The events that count as a hit of the acting side besides `hit`.
local HARMS = { hit = true, burst = true, shatter = true, cashIn = true }

-- Notes a finished move of `duelist` (team slot `slot` of `side`) from the events it caused (index `first` on).
-- A move that counts the moves used (scale movesUsed) starts the count over.
---@param duelist Duelist
---@param side "a"|"b"
---@param slot integer
---@param entry DuelMove
---@param events table[]
---@param first integer
function DuelEffects.Record(duelist, side, slot, entry, events, first)
    local past = duelist.past
    local did, healed = "still", nil
    for index = first, #events do
        local event = events[index]
        if event.s == side then
            if HARMS[event.k] then did = "hit" elseif event.k == "miss" then did = "miss" end
            if event.k == "heal" and event.slot == slot and (event.d or 0) > 0 then healed = true end
        end
    end
    past.did, past.healed, past.skipped, past.acted = did, healed, nil, true
    past.streak = did == "hit" and past.streak + 1 or 0
    past.same = past.last == entry.id and past.same + 1 or 1
    past.last = entry.id
    for _, effect in ipairs(entry.effects or {}) do
        if effect.per == "movesUsed" then past.used = {} end
        if effect.type == "rotate" then past.form = past.form + 1 end
    end
    past.used[entry.id] = true
end

-- A turn without a move of its own (an item, or a skipped turn): the row of moves is broken.
---@param duelist Duelist
---@param skipped? boolean
function DuelEffects.Pause(duelist, skipped)
    local past = duelist.past
    past.did, past.healed, past.streak, past.skipped = nil, nil, 0, skipped or nil
    past.last, past.same = nil, 0
end

-- The past as text in a fixed order (Duel.Checksum).
---@param past DuelPast
---@return string
function DuelEffects.PastKey(past)
    local used = {}
    for id in pairs(past.used) do used[#used + 1] = id end
    table.sort(used)
    return table.concat({ past.did or "", past.healed and 1 or 0, past.streak, past.acted and 1 or 0, past.skipped and 1 or 0,
        table.concat(used, "+"), past.last or "", past.same, past.form }, ":")
end

------------------------------------------------------------------ conditions and counts

---@class DuelLook what a condition sees
---@field user Duelist
---@field target Duelist
---@field team DuelSide the user's side
---@field enemies DuelSide the target's side
---@field id string the move

---@param state DuelState
---@param side "a"|"b"
---@param id string
---@return DuelLook
function DuelEffects.Look(state, side, id)
    local team, enemies = state.sides[side], state.sides[side == "a" and "b" or "a"]
    return { user = team.team[team.active], target = enemies.team[enemies.active], team = team, enemies = enemies, id = id }
end

-- The living waiting slots of a side, in team order.
---@param side DuelSide
---@return integer[]
function DuelEffects.Waiting(side)
    local slots = {}
    for slot, duelist in ipairs(side.team) do if slot ~= side.active and duelist.hp > 0 then slots[#slots + 1] = slot end end
    return slots
end

---@param duelist Duelist
---@return integer
local function dotCount(duelist)
    local count = 0
    for _, kind in ipairs(DuelMoves.DOT_KINDS) do if DuelMoves.Status(duelist, kind) then count = count + 1 end end
    return count
end

---@param duelist Duelist
---@param status string a status kind, or "dot" for any damage over time
local function has(duelist, status)
    if status == "dot" then return dotCount(duelist) > 0 end
    return DuelMoves.Status(duelist, status) ~= nil
end

-- What is wrong with a duelist: each kind of damage over time, control and lowered stat counts once.
---@param duelist Duelist
---@return integer
local function ailments(duelist)
    local count = 0
    for _, kind in ipairs(DuelMoves.CLEANSED) do if DuelMoves.Status(duelist, kind) then count = count + 1 end end
    if duelist.stages.atk < 0 then count = count + 1 end
    if duelist.stages.def < 0 then count = count + 1 end
    return count
end

-- Conditions of `when`: name -> function(look, value).
---@type table<string, fun(look: DuelLook, value: any): boolean>
DuelEffects.CONDITIONS = {
    afterHit = function(look) return look.user.past.did == "hit" end,
    afterStill = function(look) return look.user.past.did == "still" end,
    afterHeal = function(look) return look.user.past.healed == true end,
    fresh = function(look) return not look.user.past.acted end,
    streak = function(look, value) return look.user.past.streak >= value end,
    selfHas = function(look, value) return has(look.user, value) end,
    targetHas = function(look, value) return has(look.target, value) end,
    targetBelow = function(look, value) return look.target.hp * 100 < value * look.target.mhp end,
    targetWeakened = function(look) return look.target.stages.def < 0 end,
    targetBoosted = function(look) return look.target.stages.atk > 0 or look.target.stages.def > 0 end,
    targetHeld = function(look)
        return has(look.target, "stun") or has(look.target, "sleep") or look.target.past.skipped == true
            or #DuelEffects.Waiting(look.enemies) == 0
    end,
    targetLastCooled = function(look)
        local last = look.target.lastMove
        return last ~= nil and (look.target.cd[last] or 0) > 0
    end,
}
-- one of several: value = { { condition, value }, ... }
function DuelEffects.CONDITIONS.anyOf(look, value)
    for _, part in ipairs(value) do if DuelEffects.Holds(part, look) then return true end end
    return false
end

---@param part { condition: string, value: any }
---@param look DuelLook
---@return boolean
function DuelEffects.Holds(part, look) return DuelEffects.CONDITIONS[part.condition](look, part.value) end

-- Counts of `scale` and `bolts`: name -> function(look).
---@type table<string, fun(look: DuelLook): integer>
DuelEffects.COUNTS = {
    fallen = function(look) return #DuelMoves.FaintedSlots(look.team) end,
    movesUsed = function(look)
        local count = 0
        for id in pairs(look.user.past.used) do if id ~= look.id then count = count + 1 end end
        return count
    end,
    quartersLost = function(look) return math.floor((1 - look.target.hp / look.target.mhp) * 4) end,
    ailments = function(look) return ailments(look.target) end,
    sameMove = function(look) return look.user.past.last == look.id and look.user.past.same or 0 end,
}

---@param effect table a scale or bolts effect
---@param look DuelLook
---@return integer
local function counted(effect, look) return math.min(effect.most, DuelEffects.COUNTS[effect.per](look)) end
DuelEffects.Counted = counted

------------------------------------------------------------------ the plan of one use

local SHAPES = { when = true, scale = true, rotate = true }

-- Whether an ability's power or effects depend on the moment.
---@param entry DuelAbility
---@return boolean
function DuelEffects.Depends(entry)
    for _, effect in ipairs(entry.effects) do if SHAPES[effect.type] then return true end end
    return false
end

-- What an ability does now: its power and its flat effect list, every `when` decided and every `scale` added.
---@param entry DuelAbility
---@param look DuelLook
---@return { power: number, effects: table[], keepSleep: boolean, form?: integer }
function DuelEffects.Plan(entry, look)
    local plan = { power = entry.power, effects = {}, keepSleep = false }
    local extra = 0
    local function addAll(effects) for _, effect in ipairs(effects or {}) do plan.effects[#plan.effects + 1] = effect end end
    for _, effect in ipairs(entry.effects) do
        if effect.type == "when" then
            if DuelEffects.Holds(effect, look) then
                plan.power = effect.power or plan.power
                plan.keepSleep = plan.keepSleep or effect.keepSleep == true
                addAll(effect.effects)
            else
                addAll(effect.instead)
            end
        elseif effect.type == "scale" then
            extra = extra + effect.add * counted(effect, look)
        elseif effect.type == "rotate" then
            plan.form = look.user.past.form % #effect.forms + 1
            local form = effect.forms[plan.form]
            plan.power = form.power
            addAll(form.effects)
        else
            plan.effects[#plan.effects + 1] = effect
        end
    end
    plan.power = plan.power + extra
    return plan
end

-- When an effect without a condition of its own finds something to use: type -> function(effect, look).
local PAYS = {
    when = function(effect, look) return DuelEffects.Holds(effect, look) end,
    -- a count of the move itself is no moment to wait for
    scale = function(effect, look, entry) return effect.add * counted(effect, look) * 2 >= entry.power end,
    bolts = function(effect, look) return counted(effect, look) > 0 end,
    burst = function(effect, look) return has(look.target, effect.kind or "dot") end,
    feast = function(_, look) return dotCount(look.user) + dotCount(look.target) > 0 end,
    passOn = function(_, look) return ailments(look.user) > 0 end,
    shatter = function(_, look) return has(look.user, "shield") end,
    throw = function(effect, look) return has(look.target, effect.kind) and #DuelEffects.Waiting(look.enemies) > 0 end,
}

-- Whether the moment a prepared ability waits for is now: true, false, or nil for an ability that waits for nothing.
---@param entry DuelMove|DuelAbility|nil
---@param state DuelState
---@param side "a"|"b"
---@return boolean|nil
function DuelEffects.Ready(entry, state, side)
    local waits, look = nil, nil
    for _, effect in ipairs(entry and entry.effects or {}) do
        local pays = effect.per ~= "sameMove" and PAYS[effect.type]
        if pays then
            look = look or DuelEffects.Look(state, side, entry.id)
            if pays(effect, look, entry) then return true end
            waits = false
        end
    end
    return waits
end

------------------------------------------------------------------ effects

-- One helper per effect type, as in DuelAbilities.APPLY: helper(context, effect, dealt).
---@type table<string, fun(context: DuelContext, effect: table, dealt: integer)>
local APPLY = {}
DuelEffects.APPLY = APPLY

-- Fixed damage to the target, past block, guard and shield; a hit of kind `kind` for the view.
local function harm(context, kind, points)
    local target = context.target
    local amount = math.min(target.hp, math.max(1, math.floor(points + 0.5)))
    target.hp = target.hp - amount
    context.Event(kind, { t = context.other, d = amount, hp = target.hp })
    if target.hp > 0 and DuelMoves.Status(target, "sleep") then
        DuelMoves.ClearStatus(target, "sleep")
        context.Event("wake", { t = context.other })
    end
end

-- The health a damage or heal over time still has to give.
local function left(duelist, status) return duelist.mhp * status.pct / 100 * status.turns end

function APPLY.burst(context, effect)
    local target, points = context.target, 0
    for _, kind in ipairs(DuelMoves.DOT_KINDS) do
        local status = (effect.kind == nil or effect.kind == kind) and DuelMoves.Status(target, kind)
        if status then
            points = points + left(target, status)
            DuelMoves.ClearStatus(target, kind)
        end
    end
    if points > 0 then harm(context, "burst", points * effect.factor) end
end

function APPLY.feast(context, effect)
    local count = 0
    for _, duelist in ipairs({ context.user, context.target }) do
        for _, kind in ipairs(DuelMoves.DOT_KINDS) do
            if DuelMoves.Status(duelist, kind) then
                DuelMoves.ClearStatus(duelist, kind)
                count = count + 1
            end
        end
    end
    if count == 0 then return end
    context.Event("feast", { n = count })
    if context.user.hp < context.user.mhp then context.Heal(effect.pct * count / 100) end
end

-- Statuses that harm by the turn move over; one the target has already stays when it is the stronger one.
local MOVED = { "burn", "poison", "bleed", "decay", "silence", "taunt", "weaken", "panic", "echo" }
function APPLY.passOn(context)
    local user, target, moved = context.user, context.target, 0
    for _, kind in ipairs(MOVED) do
        local status = DuelMoves.Status(user, kind)
        if status then
            local there = DuelMoves.Status(target, kind)
            if not there or (there.turns or there.uses or 1) * (there.pct or 1) < (status.turns or status.uses or 1) * (status.pct or 1) then
                DuelMoves.SetStatus(target, kind, { turns = status.turns, pct = status.pct, full = status.full, uses = status.uses,
                    power = status.power })
            end
            DuelMoves.ClearStatus(user, kind)
            moved = moved + 1
        end
    end
    for _, stat in ipairs({ "atk", "def" }) do
        local stage = user.stages[stat]
        if stage < 0 then
            user.stages[stat] = 0
            target.stages[stat] = math.max(-DuelMoves.STAGE_LIMIT, target.stages[stat] + stage)
            moved = moved + 1
        end
    end
    if moved > 0 then context.Event("passOn", { t = context.other, n = moved }) end
end

function APPLY.steal(context)
    local user, target, taken = context.user, context.target, 0
    for _, stat in ipairs({ "atk", "def" }) do
        local stage = target.stages[stat]
        if stage > 0 then
            target.stages[stat] = 0
            user.stages[stat] = math.min(DuelMoves.STAGE_LIMIT, user.stages[stat] + stage)
            taken = taken + 1
        end
    end
    if taken > 0 then context.Event("steal", { t = context.other, n = taken }) end
end

-- The damage over time `kind` of the target starts over at its full length.
function APPLY.rekindle(context, effect)
    local status = DuelMoves.Status(context.target, effect.kind)
    if not status then return end
    status.turns = status.full or status.turns
    context.Event("dot", { t = context.other, kind = effect.kind, turns = status.turns })
end

-- The target is thrown out; its damage over time `kind` jumps to the one that takes its place, at full length.
function APPLY.throw(context, effect)
    local leaver = context.target
    if #DuelEffects.Waiting(context.state.sides[context.other]) == 0 then return end
    local status = DuelMoves.Status(leaver, effect.kind)
    addon.DuelAbilities.APPLY.forceSwitch(context, effect, 0)
    if not status then return end
    DuelMoves.ClearStatus(leaver, effect.kind)
    local turns = status.full or status.turns
    DuelMoves.SetStatus(context.target, effect.kind, { turns = turns, pct = status.pct, full = turns })
    context.Event("dot", { t = context.other, kind = effect.kind, turns = turns })
end

function APPLY.shatter(context, effect)
    local shield = DuelMoves.Status(context.user, "shield")
    if not shield then return end
    DuelMoves.ClearStatus(context.user, "shield")
    harm(context, "shatter", shield.hp * effect.factor)
end

function APPLY.jam(context, effect)
    local target = context.target
    local last = target.lastMove
    if not last or (target.cd[last] or 0) <= 0 then return end
    target.cd[last] = target.cd[last] + effect.turns
    context.Event("jam", { t = context.other, mv = last, turns = effect.turns })
end

-- The rest of the user's heal over time at once, and as much damage to the target.
function APPLY.cashIn(context)
    local user = context.user
    local hot = DuelMoves.Status(user, "hot")
    if not hot then return end
    local points = math.floor(left(user, hot) + 0.5)
    DuelMoves.ClearStatus(user, "hot")
    context.HealPoints(points)
    if context.target.hp > 0 then harm(context, "cashIn", points) end
end

-- A waiting enemy takes a share of the damage dealt; it never faints from it.
function APPLY.splash(context, effect, dealt)
    local side = context.state.sides[context.other]
    local slots = DuelEffects.Waiting(side)
    if dealt <= 0 or #slots == 0 then return end
    local slot = slots[math.min(#slots, 1 + math.floor(context.Random() * #slots))]
    local duelist = side.team[slot]
    local amount = math.min(duelist.hp - 1, math.max(1, math.floor(dealt * effect.pct / 100 + 0.5)))
    if amount <= 0 then return end
    duelist.hp = duelist.hp - amount
    context.Event("splash", { t = context.other, slot = slot, d = amount, hp = duelist.hp })
end
