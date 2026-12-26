local addonName, addon = ...

-- Companion duel moves and battle item effects: a registry. A move is one Register entry; its `resolve(context)` acts
-- only through the context helpers (Damage, Boost, Block, Heal, HealPoints, Revive, UseMove, Event, Random) and the status
-- helpers (Status, SetStatus, ClearStatus), so the duel engine (Core/Minigames/Duel.lua) never changes for a new
-- move. The 4 base moves are here; the learnable abilities are data in DuelAbilities. Pure Lua.
-- Ids are wire data (a duel action names its move or item id): an id never changes and is never reused.
---@class DuelMovesModule
local DuelMoves = {}
addon.DuelMoves = DuelMoves
local Text = addon.Text

DuelMoves.STAGE_LIMIT = 3          -- attack/defense stages -3..+3
DuelMoves.STAGE_STEP = 0.25        -- each stage: +-25%
DuelMoves.STAGE_FLOOR = 0.4        -- the lowest stage factor
DuelMoves.RATIO_LIMITS = { 0.25, 4 }   -- attack/defense ratio clamp, so a huge stat gap cannot one-shot
DuelMoves.ROLL = { 0.85, 1 }       -- damage roll range
DuelMoves.BLOCK_SHARE = 0.5        -- a blocked hit deals this share
DuelMoves.STATS = { atk = true, def = true }
DuelMoves.SLOTS = 4                -- a companion knows exactly this many moves
-- the percent of its speed a duelist acts with, by the `speed` of its move
DuelMoves.SPEEDS = { quick = 150, normal = 100, slow = 70 }
DuelMoves.DOT_KINDS = { "burn", "poison", "bleed", "decay" }
-- what a cleanse removes; what a switch out (or a forced one) ends
DuelMoves.CLEANSED = { "burn", "poison", "bleed", "decay", "stun", "sleep", "silence", "taunt", "weaken", "panic", "echo" }
-- what a duelist prepared for itself (DuelWaits): a dispel removes it
DuelMoves.PREPARED = { "smoke", "ambush", "crystal", "coating", "bloodthirst" }
DuelMoves.LEAVE_ENDS = { "guard", "counter", "charge", "shield", "stun", "weaken", "panic", "echo", "smoke", "ambush",
    "crystal", "coating", "bloodthirst" }

---@class DuelMove
---@field id string camelCase letters/digits, wire data
---@field name string display text (Text[...])
---@field description string display text (Text[...])
---@field icon string Interface\Icons\... path
---@field order number menu position
---@field base? boolean one of the 4 base moves (every companion may know it)
---@field element? string physical when absent
---@field power? number per hit (0: deals no damage)
---@field accuracy? number percent, 100 when absent (only below 100 rolls)
---@field cooldown? integer own turns it waits after a use
---@field speed? "quick"|"normal"|"slow" how fast it is among the other moves (absent: normal)
---@field first? boolean acts before every move that is not (protection)
---@field needsTarget? boolean|fun(side: DuelSide, state: DuelState): boolean battle item: useless once the opponent has fallen
---@field usable? fun(duelist: Duelist, side: DuelSide, state: DuelState, slot?: integer): boolean|nil, string|nil a refusal reason
---@field target? "fainted" battle item: the action names a fainted team slot
---@field resolve fun(context: DuelContext)

---@type table<string, DuelMove>
DuelMoves.MOVES = {}
---@type table<string, DuelMove>
DuelMoves.ITEMS = {}
-- movesets by creature type id (Arena fighter `ty`); a type without one uses DEFAULT_MOVESET
---@type table<integer, string[]>
DuelMoves.TYPE_MOVESETS = {}
DuelMoves.DEFAULT_MOVESET = { "attack", "block", "guard", "focus" }

local ID_PATTERN = "^[a-z][%w]*$"
local MAXIMUM_ID_BYTES = 24

---@param registry table<string, DuelMove>
---@param entry DuelMove
---@return DuelMove
local function register(registry, entry)
    assert(type(entry) == "table", "a duel entry must be a table")
    assert(type(entry.id) == "string" and entry.id:match(ID_PATTERN) and #entry.id <= MAXIMUM_ID_BYTES,
        "bad duel id " .. tostring(entry.id))
    assert(registry[entry.id] == nil, "duel id registered twice: " .. entry.id)
    assert(type(entry.name) == "string" and entry.name ~= "", "duel entry without a name: " .. entry.id)
    assert(type(entry.description) == "string", "duel entry without a description: " .. entry.id)
    assert(type(entry.icon) == "string" and entry.icon:find("^Interface\\Icons\\"), "duel entry without an icon: " .. entry.id)
    assert(type(entry.order) == "number", "duel entry without an order: " .. entry.id)
    assert(type(entry.resolve) == "function", "duel entry without resolve: " .. entry.id)
    assert(entry.usable == nil or type(entry.usable) == "function", "duel usable must be a function: " .. entry.id)
    for _, field in ipairs({ "power", "accuracy", "cooldown" }) do
        assert(entry[field] == nil or (type(entry[field]) == "number" and entry[field] >= 0), "duel " .. field .. ": " .. entry.id)
    end
    assert(entry.speed == nil or DuelMoves.SPEEDS[entry.speed], "unknown duel speed: " .. entry.id)
    assert(entry.first == nil or entry.speed == nil, "a duel move that acts first has no speed: " .. entry.id)
    registry[entry.id] = entry
    return entry
end

---@param entry DuelMove
---@return DuelMove
function DuelMoves.Register(entry) return register(DuelMoves.MOVES, entry) end

-- A battle item's effect in a duel; `id` is the item's id in Items.CATALOG (kind "battle"), whose name, effect line
-- and icon the entry takes unless it names its own. `target = "fainted"`: the action names a fainted team slot.
---@param entry DuelMove
---@return DuelMove
function DuelMoves.RegisterItemEffect(entry)
    local item = addon.Items.Get(entry.id)
    assert(item and item.kind == "battle", "a duel item effect needs a battle item in the catalog: " .. tostring(entry.id))
    entry.name = entry.name or item.name
    entry.description = entry.description or addon.Items.EffectText(item)
    entry.icon = entry.icon or item.icon
    entry.order = entry.order or 0
    assert(entry.target == nil or entry.target == "fainted", "unknown duel item target: " .. entry.id)
    return register(DuelMoves.ITEMS, entry)
end

-- The fainted team slots of a side, in team order.
---@param side DuelSide
---@return integer[]
function DuelMoves.FaintedSlots(side)
    local slots = {}
    for slot, duelist in ipairs(side.team) do if duelist.hp <= 0 then slots[#slots + 1] = slot end end
    return slots
end

-- The move ids a duelist can use, in menu order: the fighter's own 4 (`mv`, learned) when they are valid for its
-- type, else its type's moveset or the base moves.
---@param fighter table an Arena fighter snapshot
---@return string[]
function DuelMoves.MovesetFor(fighter)
    local typeID = type(fighter) == "table" and fighter.ty or nil
    local own = type(fighter) == "table" and addon.DuelAbilities.ValidMoves(fighter.mv, typeID)
    if own then return own end
    local source = DuelMoves.TYPE_MOVESETS[typeID] or DuelMoves.DEFAULT_MOVESET
    local moves = {}
    for _, id in ipairs(source) do if DuelMoves.MOVES[id] then moves[#moves + 1] = id end end
    table.sort(moves, function(left, right) return DuelMoves.MOVES[left].order < DuelMoves.MOVES[right].order end)
    return moves
end

---@param stage integer
---@return number
function DuelMoves.StageFactor(stage)
    return math.max(DuelMoves.STAGE_FLOOR, 1 + DuelMoves.STAGE_STEP * (stage or 0))
end

-- The damage of a hit before blocking: attack x the clamped attack/defense ratio (stages included) x power/40 x roll.
-- Equal stats and no stages: about the attacker's attack per 40 power.
-- `pierce` ignores the defender's raised defense stages (lowered ones still count).
---@param attacker Duelist
---@param defender Duelist
---@param power number
---@param roll number 0..1
---@param pierce? boolean
---@return integer
function DuelMoves.DamageAmount(attacker, defender, power, roll, pierce)
    local attack = math.max(1, attacker.f.atk or 1)
    local defense = math.max(1, defender.f.def or 1)
    local defenseStage = defender.stages.def
    if pierce then defenseStage = math.min(0, defenseStage) end
    local ratio = (attack * DuelMoves.StageFactor(attacker.stages.atk)) / (defense * DuelMoves.StageFactor(defenseStage))
    ratio = math.min(DuelMoves.RATIO_LIMITS[2], math.max(DuelMoves.RATIO_LIMITS[1], ratio))
    local low, high = DuelMoves.ROLL[1], DuelMoves.ROLL[2]
    local factor = low + (high - low) * math.min(1, math.max(0, roll or 0))
    return math.max(1, math.floor(attack * ratio * (power / 40) * factor + 0.5))
end

------------------------------------------------------------------ statuses

-- A duelist's statuses are one ordered list (`duelist.status`) of `{ kind, turns?, pct?, full?, hp?, share?, move?, uses?,
-- power?, bonus? }`: at most one entry per kind. Kinds: the dot kinds, hot, shield, guard, counter, charge, stun, sleep,
-- silence, taunt and those of DuelWaits.

-- The status of `kind` (and its index), or nil.
---@param duelist Duelist
---@param kind string
---@return table|nil
---@return integer|nil
function DuelMoves.Status(duelist, kind)
    for index, status in ipairs(duelist.status or {}) do if status.kind == kind then return status, index end end
    return nil
end

-- Sets a status: replaces one of the same kind in place, else adds it at the end.
---@param duelist Duelist
---@param kind string
---@param fields table
---@return table status
function DuelMoves.SetStatus(duelist, kind, fields)
    duelist.status = duelist.status or {}
    local status = { kind = kind }
    for key, value in pairs(fields or {}) do status[key] = value end
    local _, index = DuelMoves.Status(duelist, kind)
    duelist.status[index or #duelist.status + 1] = status
    return status
end

---@param duelist Duelist
---@param kind string
function DuelMoves.ClearStatus(duelist, kind)
    local _, index = DuelMoves.Status(duelist, kind)
    if index then table.remove(duelist.status, index) end
end

-- A duelist leaves the field (a switch, a forced one): stages, block, last move, what it did (`past`) and LEAVE_ENDS end; damage and heal
-- over time, sleep, silence, taunt and cooldowns stay with it.
---@param duelist Duelist
function DuelMoves.Leave(duelist)
    duelist.stages, duelist.lastMove, duelist.block = { atk = 0, def = 0 }, nil, false
    duelist.past = addon.DuelEffects.NewPast()
    for _, kind in ipairs(DuelMoves.LEAVE_ENDS) do DuelMoves.ClearStatus(duelist, kind) end
end

---@class DuelContext
---@field state DuelState
---@field side "a"|"b" the acting side
---@field other "a"|"b"
---@field user Duelist the acting side's active duelist
---@field target Duelist the other side's active duelist
---@field events table[]
---@field id string the move or item id
---@field entry DuelMove|nil the move or item entry
---@field slot? integer the team slot an item targets
---@field charged? boolean a charged move fires (its charge effect is done)
---@field noCooldown? boolean set by resolve: this use starts no cooldown (it only charged)

-- The helpers a move's resolve gets. `random` gives the next roll of this turn.
---@param state DuelState
---@param side "a"|"b"
---@param id string
---@param random fun(): number
---@param events table[]
---@return DuelContext
function DuelMoves.Context(state, side, id, random, events)
    local other = side == "a" and "b" or "a"
    local function active(which) local team = state.sides[which]; return team.team[team.active] end
    local context = { state = state, side = side, other = other, user = active(side), target = active(other),
        events = events, id = id, entry = DuelMoves.MOVES[id] or DuelMoves.ITEMS[id] }

    function context.Random() return random() end

    ---@param kind string
    ---@param fields? table
    function context.Event(kind, fields)
        local event = { k = kind, s = side }
        for key, value in pairs(fields or {}) do event[key] = value end
        events[#events + 1] = event
        return event
    end

    -- Hits the other side's active duelist; returns the damage dealt. The base damage times the element matchup, the
    -- arena field and `bonus` percent; then guard, block and shield (unless `pierce`). A hit wakes a sleeper (unless
    -- `keepSleep`) and triggers its counter. `kill`: the target faints (an execute).
    ---@param power number
    ---@param options? { element?: string, pierce?: boolean, bonus?: number, keepSleep?: boolean, kill?: boolean }
    ---@return integer
    function context.Damage(power, options)
        options = options or {}
        local DuelWaits = addon.DuelWaits
        if DuelWaits.Evaded(context) then return 0 end
        local target = context.target
        local entry = DuelMoves.MOVES[id]
        local element = options.element or (entry and entry.element) or "physical"
        local amount, effective, blocked, guarded, absorbed
        if options.kill then
            amount = target.hp
        else
            amount = DuelMoves.DamageAmount(context.user, target, power, random(), options.pierce)
            local matchup, field = 1, state.field
            matchup, effective = addon.DuelAbilities.Factor(element, target.f.ty)
            local factor = matchup * (1 + (options.bonus or 0) / 100) * DuelWaits.Factor(context)
            if field and field.element == element then factor = factor * (1 + field.bonus / 100) end
            if factor ~= 1 then amount = math.max(1, math.floor(amount * factor + 0.5)) end
            if not options.pierce then
                if target.block then
                    amount = math.max(1, math.ceil(amount * DuelMoves.BLOCK_SHARE))
                    target.block, blocked = false, true
                end
                local guard = DuelMoves.Status(target, "guard")
                if guard then
                    amount = math.floor(amount * guard.share / 100 + 0.5)
                    DuelMoves.ClearStatus(target, "guard")
                    guarded = true
                end
                local shield = DuelMoves.Status(target, "shield")
                if shield and amount > 0 then
                    absorbed = math.min(shield.hp, amount)
                    shield.hp, amount = shield.hp - absorbed, amount - absorbed
                    if shield.hp <= 0 then DuelMoves.ClearStatus(target, "shield") end
                end
            end
        end
        amount = math.min(amount, target.hp)
        target.hp = target.hp - amount
        context.Event("hit", { t = other, d = amount, hp = target.hp, mv = id, blocked = blocked or nil,
            guarded = guarded or nil, absorbed = absorbed, eff = effective })
        if target.hp > 0 and not options.keepSleep and DuelMoves.Status(target, "sleep") then
            DuelMoves.ClearStatus(target, "sleep")
            context.Event("wake", { t = other })
        end
        local counter = DuelMoves.Status(target, "counter")
        if counter and amount > 0 and context.user.hp > 0 then
            DuelMoves.ClearStatus(target, "counter")
            local back = math.min(context.user.hp, math.max(1, math.floor(amount * counter.pct / 100 + 0.5)))
            context.user.hp = context.user.hp - back
            events[#events + 1] = { k = "counter", s = other, t = side, d = back, hp = context.user.hp }
        end
        DuelWaits.Hit(context)
        return amount
    end

    -- Raises (or lowers) a stage of `who` ("self" or "target"); returns the stages actually applied.
    ---@param who "self"|"target"
    ---@param stat "atk"|"def"
    ---@param stages integer
    ---@return integer
    function context.Boost(who, stat, stages)
        assert(DuelMoves.STATS[stat], "unknown duel stat " .. tostring(stat))
        local duelist = who == "target" and context.target or context.user
        local before = duelist.stages[stat]
        local after = math.max(-DuelMoves.STAGE_LIMIT, math.min(DuelMoves.STAGE_LIMIT, before + stages))
        duelist.stages[stat] = after
        context.Event("boost", { t = who == "target" and other or side, stat = stat, st = after - before, now = after })
        return after - before
    end

    -- The user's next hit taken before its next turn deals BLOCK_SHARE.
    function context.Block()
        context.user.block = true
        context.Event("block")
    end

    -- Heals a duelist of my team (default: the active one) by a share of its maximum; returns the amount.
    ---@param share number
    ---@param slot? integer
    ---@return integer
    function context.Heal(share, slot)
        local team = state.sides[side]
        slot = slot or team.active
        local duelist = team.team[slot]
        local amount = math.min(duelist.mhp - duelist.hp, math.max(1, math.floor(duelist.mhp * share + 0.5)))
        duelist.hp = duelist.hp + amount
        context.Event("heal", { slot = slot, d = amount, hp = duelist.hp })
        return amount
    end

    -- Heals the active duelist of my team by `points` (at most to its maximum); returns the amount.
    ---@param points integer
    ---@return integer
    function context.HealPoints(points)
        local duelist = context.user
        local amount = math.max(0, math.min(duelist.mhp - duelist.hp, points))
        if amount <= 0 then return 0 end
        duelist.hp = duelist.hp + amount
        context.Event("heal", { slot = state.sides[side].active, d = amount, hp = duelist.hp })
        return amount
    end

    -- Runs move `moveID` as the user's own (a mirrored move): its effects use the user's stats and act on the user's
    -- side; it starts no cooldown and leaves the user's last move alone. A `mirror` event comes first.
    ---@param moveID string
    function context.UseMove(moveID)
        local entry = DuelMoves.MOVES[moveID]
        context.Event("mirror", { mv = moveID })
        entry.resolve(DuelMoves.Context(state, side, moveID, random, events))
    end

    -- Brings a fainted duelist of my team back with a share of its maximum.
    ---@param slot integer
    ---@param share number
    function context.Revive(slot, share)
        local duelist = state.sides[side].team[slot]
        duelist.hp, duelist.fainted = math.max(1, math.floor(duelist.mhp * share + 0.5)), nil
        context.Event("revive", { slot = slot, hp = duelist.hp })
    end

    return context
end

------------------------------------------------------------------ base moves

DuelMoves.Register({
    id = "attack", order = 1, name = Text["Attack"], base = true, element = "physical", power = 28,
    description = Text["A plain hit."],
    icon = "Interface\\Icons\\INV_Sword_04",
    resolve = function(context) context.Damage(context.entry.power) end,
})

DuelMoves.Register({
    id = "block", order = 2, first = true, name = Text["Block"], base = true, element = "physical", power = 0,
    description = Text["The next hit before your next turn deals only half. Not twice in a row."],
    icon = "Interface\\Icons\\INV_Shield_06",
    usable = function(duelist) if duelist.lastMove == "block" then return nil, "repeat" end return true end,
    resolve = function(context) context.Block() end,
})

DuelMoves.Register({
    id = "guard", order = 3, name = Text["Defense Up"], base = true, element = "physical", power = 0,
    description = Text["Defense +25% until it switches out (at most three times)."],
    icon = "Interface\\Icons\\Ability_Warrior_DefensiveStance",
    usable = function(duelist) if duelist.stages.def >= DuelMoves.STAGE_LIMIT then return nil, "limit" end return true end,
    resolve = function(context) context.Boost("self", "def", 1) end,
})

DuelMoves.Register({
    id = "focus", order = 4, name = Text["Attack Up"], base = true, element = "physical", power = 0,
    description = Text["Attack +25% until it switches out (at most three times)."],
    icon = "Interface\\Icons\\Ability_Warrior_BattleShout",
    usable = function(duelist) if duelist.stages.atk >= DuelMoves.STAGE_LIMIT then return nil, "limit" end return true end,
    resolve = function(context) context.Boost("self", "atk", 1) end,
})

------------------------------------------------------------------ battle items

DuelMoves.HEALING_DRAUGHT_SHARE = 0.35
DuelMoves.SMELLING_SALTS_SHARE = 0.25
DuelMoves.GREATER_DRAUGHT_SHARE = 0.65
DuelMoves.PHOENIX_FEATHER_SHARE = 0.60
DuelMoves.ITEM_STAGES = 2          -- a horn or flask raises its stat by this many stages
DuelMoves.CALTROPS_POWER = 40

local function healUsable(duelist) if duelist.hp >= duelist.mhp then return nil, "full" end return true end

-- a revive item: the action names a fainted slot of my team
local function faintedUsable(_, side, _, slot)
    if #DuelMoves.FaintedSlots(side) == 0 then return nil, "fainted" end
    local duelist = type(slot) == "number" and side.team[slot]
    if not (duelist and duelist.hp <= 0) then return nil, "slot" end
    return true
end

local function stageUsable(stat)
    return function(duelist) if duelist.stages[stat] >= DuelMoves.STAGE_LIMIT then return nil, "limit" end return true end
end

-- Whether a cleanse would change `duelist`: a cleansed status or a lowered stage.
---@param duelist Duelist
---@return boolean
function DuelMoves.Cleansable(duelist)
    for _, kind in ipairs(DuelMoves.CLEANSED) do if DuelMoves.Status(duelist, kind) then return true end end
    return duelist.stages.atk < 0 or duelist.stages.def < 0
end

-- The move a Mirror Shard would copy for `side`: the last move of the opponent's active duelist, or nil (it has not
-- moved since it came in, its last action was an item, or the move charges first).
---@param side DuelSide
---@param state DuelState
---@return DuelMove|nil
function DuelMoves.MirrorMove(side, state)
    local opponent = state.sides[state.sides.a == side and "b" or "a"]
    local foe = opponent.team[opponent.active]
    local entry = foe and foe.lastMove and DuelMoves.MOVES[foe.lastMove]
    if not entry then return nil end
    local ability = addon.DuelAbilities.Get(entry.id)
    for _, effect in ipairs(ability and ability.effects or {}) do if effect.type == "charge" then return nil end end
    return entry
end

DuelMoves.RegisterItemEffect({
    id = "healingDraught", order = 1, share = DuelMoves.HEALING_DRAUGHT_SHARE, usable = healUsable,
    resolve = function(context) context.Heal(DuelMoves.HEALING_DRAUGHT_SHARE) end,
})

DuelMoves.RegisterItemEffect({
    id = "greaterDraught", order = 2, share = DuelMoves.GREATER_DRAUGHT_SHARE, usable = healUsable,
    resolve = function(context) context.Heal(DuelMoves.GREATER_DRAUGHT_SHARE) end,
})

DuelMoves.RegisterItemEffect({
    id = "smellingSalts", order = 3, target = "fainted", share = DuelMoves.SMELLING_SALTS_SHARE, usable = faintedUsable,
    resolve = function(context) context.Revive(context.slot, DuelMoves.SMELLING_SALTS_SHARE) end,
})

DuelMoves.RegisterItemEffect({
    id = "phoenixFeather", order = 4, target = "fainted", share = DuelMoves.PHOENIX_FEATHER_SHARE, usable = faintedUsable,
    resolve = function(context) context.Revive(context.slot, DuelMoves.PHOENIX_FEATHER_SHARE) end,
})

DuelMoves.RegisterItemEffect({
    id = "rallyingHorn", order = 5, usable = stageUsable("atk"),
    resolve = function(context) context.Boost("self", "atk", DuelMoves.ITEM_STAGES) end,
})

DuelMoves.RegisterItemEffect({
    id = "stoneskinFlask", order = 6, usable = stageUsable("def"),
    resolve = function(context) context.Boost("self", "def", DuelMoves.ITEM_STAGES) end,
})

DuelMoves.RegisterItemEffect({
    id = "caltrops", order = 7, needsTarget = true,
    resolve = function(context) context.Damage(DuelMoves.CALTROPS_POWER, { element = "physical" }) end,
})

DuelMoves.RegisterItemEffect({
    id = "purifyingSalts", order = 8,
    usable = function(duelist) if not DuelMoves.Cleansable(duelist) then return nil, "nothingToCleanse" end return true end,
    resolve = function(context) addon.DuelAbilities.APPLY.cleanse(context) end,
})

DuelMoves.RegisterItemEffect({
    id = "mirrorShard", order = 9,
    needsTarget = function(side, state)
        local entry = DuelMoves.MirrorMove(side, state)
        return entry ~= nil and addon.DuelAbilities.NeedsTarget(entry)
    end,
    usable = function(duelist, side, state)
        if side.lastItem == "mirrorShard" then return nil, "repeat" end
        local entry = DuelMoves.MirrorMove(side, state)
        if not entry then return nil, "nothingToMirror" end
        if entry.usable then
            local ok, reason = entry.usable(duelist, side, state)
            if not ok then return nil, reason end
        end
        return true
    end,
    resolve = function(context)
        context.UseMove(DuelMoves.MirrorMove(context.state.sides[context.side], context.state).id)
    end,
})
