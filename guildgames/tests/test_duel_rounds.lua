-- Companion duels in rounds (Core/Minigames/Duel.lua): both sides choose at once, the order of a round, what happens to
-- an action the round made impossible, replacements at the round's end and rounds nobody has to choose in.

local function fighter(stats)
    local result = { npc = 100, n = "Wolf", cls = "normal", disp = 1, ty = 0, al = 1, atk = 100, def = 100, spd = 100, vit = 100 }
    for key, value in pairs(stats or {}) do result[key] = value end
    return result
end

local function move(id) return { k = "move", id = id } end

-- A one on one (or bigger) fight in which both sides know `moves` on top of the base moves.
local function scene(addon, statsA, statsB, options)
    options = options or {}
    local function team(stats, count)
        local result = {}
        for index = 1, count or 1 do result[index] = fighter(stats) end
        return result
    end
    local state = assert(addon.Duel.New(team(statsA, options.countA), team(statsB, options.countB), options.id or "x"))
    for _, side in ipairs({ "a", "b" }) do
        for _, duelist in ipairs(state.sides[side].team) do
            for _, id in ipairs(options.moves or {}) do table.insert(duelist.moves, id) end
        end
    end
    return state
end

local function find(events, kind, side)
    for index, event in ipairs(events) do if event.k == kind and (not side or event.s == side) then return event, index end end
end

local function count(events, kind)
    local result = 0
    for _, event in ipairs(events) do if event.k == kind then result = result + 1 end end
    return result
end

local function round(harness, addon, state, a, b)
    local after, events = addon.Duel.ResolveRound(state, { a = a, b = b })
    harness.truthy(after, "refused: " .. tostring(events))
    return after, events
end

return {
    ["duel rounds: the faster one acts first, whatever its side; both act once a round"] = function(harness)
        local addon = harness.addon()
        for _, case in ipairs({ { 120, 100, "a" }, { 100, 120, "b" } }) do
            local state = scene(addon, { spd = case[1] }, { spd = case[2] })
            local after, events = round(harness, addon, state, move("attack"), move("attack"))
            local order = events[1]
            harness.equal(order.k, "order"); harness.equal(order.s, case[3]); harness.equal(order.why, "speed")
            harness.equal(order.a, case[1]); harness.equal(order.b, case[2])
            harness.equal(find(events, "move").s, case[3])
            harness.equal(count(events, "hit"), 2)
            harness.equal(after.round, 2); harness.equal(after.turn, 3); harness.equal(after.phase, "choose")
        end
    end,

    ["duel rounds: the order is switch, item, always first, then speed with the move's own factor"] = function(harness)
        local addon = harness.addon()
        local Duel, DuelMoves = addon.Duel, addon.DuelMoves
        for id, fields in pairs({ quickTest = { speed = "quick" }, slowTest = { speed = "slow" } }) do
            DuelMoves.Register({ id = id, order = 60, name = id, description = "", icon = "Interface\\Icons\\x", power = 10,
                speed = fields.speed, resolve = function(context) context.Damage(10) end })
        end
        local state = scene(addon, { spd = 100 }, { spd = 120 }, { countA = 2, moves = { "quickTest", "slowTest" } })
        state.sides.a.team[1].hp = 100
        local function first(a, b) local order = Duel.Order(state, { a = a, b = b }) return order.first .. " " .. order.why end
        local switch, item = { k = "switch", slot = 2 }, { k = "item", id = "healingDraught" }
        harness.equal(first(switch, item), "a switch")
        harness.equal(first(item, move("block")), "a item")
        harness.equal(first(move("block"), move("quickTest")), "a first")
        harness.equal(first(move("attack"), move("attack")), "b speed")
        harness.equal(first(move("quickTest"), move("attack")), "a speed", "150 against 120")
        harness.equal(first(move("attack"), move("slowTest")), "a speed", "100 against 84")
        harness.equal(first(move("block"), move("block")), "b speed", "two of a group: speed decides")
        harness.equal(first(item, item), "b speed")
    end,

    ["duel rounds: at the same speed a roll decides, both ways over many fights"] = function(harness)
        local addon = harness.addon()
        local wins = 0
        for index = 1, 400 do
            local state = scene(addon, nil, nil, { id = "roll" .. index })
            local order = addon.Duel.Order(state, { a = move("attack"), b = move("attack") })
            harness.equal(order.why, "roll")
            if order.first == "a" then wins = wins + 1 end
        end
        harness.truthy(wins > 160 and wins < 240, "side a first in " .. wins .. " of 400")
    end,

    ["duel rounds: a duelist that falls before its turn does not act; it is replaced at the end of the round"] = function(harness)
        local addon = harness.addon()
        local state = scene(addon, { spd = 200, atk = 1e6 }, { vit = 1, def = 1 }, { countB = 2 })
        local after, events = round(harness, addon, state, move("attack"), move("attack"))
        harness.truthy(find(events, "faint", "b")); harness.equal(find(events, "move", "b"), nil)
        harness.equal(find(events, "lost"), nil, "a fallen one needs no line of its own")
        harness.equal(after.phase, "replace"); harness.truthy(after.replace.b); harness.equal(after.round, 1)
        after = assert(addon.Duel.Apply(after, "b", { k = "replace", slot = 2 }))
        harness.equal(after.phase, "choose"); harness.equal(after.round, 2)
        harness.truthy(addon.Duel.MustChoose(after, "a") and addon.Duel.MustChoose(after, "b"))
    end,

    ["duel rounds: with nobody left to hit an attack is lost without a cooldown, a move for oneself still works"] = function(harness)
        local addon = harness.addon()
        -- burn takes b's active one at the start of its own turn, then a acts
        local function burning()
            local state = scene(addon, { spd = 50 }, { spd = 100 }, { countB = 2, moves = { "immolate" } })
            state.sides.b.team[1].hp = 1
            addon.DuelMoves.SetStatus(state.sides.b.team[1], "burn", { turns = 3, pct = 7 })
            return state
        end
        local after, events = round(harness, addon, burning(), move("immolate"), move("attack"))
        local lost = find(events, "lost", "a")
        harness.equal(lost.why, "target"); harness.equal(lost.mv, "immolate")
        harness.equal(addon.Duel.Active(after, "a").cd.immolate, nil)
        after, events = round(harness, addon, burning(), move("focus"), move("attack"))
        harness.equal(find(events, "lost"), nil); harness.equal(addon.Duel.Active(after, "a").stages.atk, 1)
        after, events = round(harness, addon, burning(), { k = "item", id = "caltrops" }, move("attack"))
        harness.truthy(find(events, "item", "a"), "an item comes before the burn's turn")
    end,

    ["duel rounds: a stun, a silence, a forced switch take an action that was already chosen"] = function(harness)
        local addon = harness.addon()
        local Duel, DuelMoves = addon.Duel, addon.DuelMoves
        local function fast(id, run)
            DuelMoves.Register({ id = id, order = 61, name = id, description = "", icon = "Interface\\Icons\\x", power = 0, resolve = run })
        end
        fast("stunTest", function(context) DuelMoves.SetStatus(context.target, "stun", {}) end)
        fast("silenceTest", function(context) DuelMoves.SetStatus(context.target, "silence", { turns = 2 }) end)
        fast("throwTest", function(context) addon.DuelAbilities.APPLY.forceSwitch(context) end)
        local moves = { "stunTest", "silenceTest", "throwTest", "immolate" }
        local function play(id)
            return round(harness, addon, scene(addon, { spd = 200 }, nil, { countB = 2, moves = moves }), move(id), move("immolate"))
        end
        local after, events = play("stunTest")
        harness.equal(find(events, "skip").why, "stun"); harness.equal(find(events, "move", "b"), nil)
        harness.truthy(Duel.MustChoose(after, "b"), "the stun is over in the next round")
        after, events = play("silenceTest")
        harness.equal(find(events, "lost").why, "silenced"); harness.equal(find(events, "lost").mv, "immolate")
        harness.equal(Duel.Active(after, "b").cd.immolate, nil)
        after, events = play("throwTest")
        harness.equal(find(events, "lost").why, "replaced"); harness.equal(after.sides.b.active, 2)
        harness.equal(find(events, "hit"), nil, "the newcomer does not take over the chosen move")
    end,

    ["duel rounds: a slower stun takes the next round; the other side then chooses alone"] = function(harness)
        local addon = harness.addon()
        local Duel, DuelMoves = addon.Duel, addon.DuelMoves
        local state = scene(addon, { spd = 200 })
        DuelMoves.SetStatus(state.sides.a.team[1], "stun", {})
        harness.equal(Duel.MustChoose(state, "a"), false); harness.equal(Duel.MustChoose(state, "b"), true)
        harness.equal(Duel.Refusal(state, "a", move("attack")), "turn")
        harness.equal(select(2, Duel.ResolveRound(state, {})), "choose")
        local after, events = round(harness, addon, state, nil, move("attack"))
        harness.equal(find(events, "order"), nil, "only one acts: no order to explain")
        harness.equal(find(events, "skip").s, "a"); harness.truthy(find(events, "hit", "b"))
        harness.truthy(Duel.MustChoose(after, "a"))
    end,

    ["duel rounds: a sleeper that is hit awake before its turn has no action"] = function(harness)
        local addon = harness.addon()
        local state = scene(addon, { spd = 200 })
        addon.DuelMoves.SetStatus(state.sides.b.team[1], "sleep", { turns = 3 })
        local after, events = round(harness, addon, state, move("attack"), nil)
        harness.equal(find(events, "lost").why, "woken"); harness.equal(find(events, "lost").mv, nil)
        harness.truthy(addon.Duel.MustChoose(after, "b"))
    end,

    ["duel rounds: rounds nobody chooses in run by themselves"] = function(harness)
        local addon = harness.addon()
        local DuelMoves = addon.DuelMoves
        local state = scene(addon, { spd = 200 })
        DuelMoves.SetStatus(state.sides.a.team[1], "sleep", { turns = 3 })
        DuelMoves.Register({ id = "sleepTest", order = 62, name = "s", description = "", icon = "Interface\\Icons\\x", power = 0,
            resolve = function(context) DuelMoves.SetStatus(context.target, "sleep", { turns = 4 }); DuelMoves.SetStatus(context.user, "sleep", { turns = 1 }) end })
        table.insert(state.sides.b.team[1].moves, "sleepTest")
        local after, events = round(harness, addon, state, nil, move("sleepTest"))
        harness.truthy(count(events, "skip") >= 2, "the rounds both slept through are in the events")
        harness.truthy(addon.Duel.MustChoose(after, "a") or addon.Duel.MustChoose(after, "b"))
    end,

    ["duel rounds: a charge has its speed, needs a target and is kept without one"] = function(harness)
        local addon = harness.addon()
        local Duel, DuelMoves = addon.Duel, addon.DuelMoves
        local state = scene(addon, { spd = 50 }, { spd = 100 }, { countB = 2, moves = { "earthshatter" } })
        state = round(harness, addon, state, move("earthshatter"), move("guard"))
        harness.equal(Duel.MustChoose(state, "a"), false, "it fires on its own")
        state.sides.b.team[1].hp = 1
        DuelMoves.SetStatus(state.sides.b.team[1], "burn", { turns = 3, pct = 7 })
        local events
        state, events = round(harness, addon, state, nil, move("guard"))
        harness.equal(find(events, "lost", "a").why, "target")
        harness.truthy(DuelMoves.Status(state.sides.a.team[1], "charge"), "the charge is kept")
        state = assert(Duel.Apply(state, "b", { k = "replace", slot = 2 }))
        state, events = round(harness, addon, state, nil, move("guard"))
        harness.truthy(find(events, "move", "a").charged and find(events, "hit", "a"))
        harness.equal(Duel.Active(state, "a").cd.earthshatter, 4)
    end,

    ["duel rounds: block comes first and takes the hit of the same round, also from a faster one"] = function(harness)
        local addon = harness.addon()
        local state = scene(addon, { spd = 50 }, { spd = 200 })
        local _, events = round(harness, addon, state, move("block"), move("attack"))
        harness.equal(events[1].why, "first"); harness.truthy(find(events, "hit", "b").blocked)
    end,

    ["duel rounds: both active ones can fall in one round, both are replaced in any order"] = function(harness)
        local addon = harness.addon()
        local Duel, DuelMoves = addon.Duel, addon.DuelMoves
        DuelMoves.Register({ id = "bothTest", order = 63, name = "b", description = "", icon = "Interface\\Icons\\x", power = 10,
            resolve = function(context) context.target.hp, context.user.hp = 0, 0 end })
        local state = round(harness, addon, scene(addon, nil, nil, { countA = 2, countB = 2, moves = { "bothTest" } }), move("bothTest"), move("bothTest"))
        harness.truthy(state.replace.a and state.replace.b)
        local slot = { k = "replace", slot = 2 }
        local one = assert(Duel.Apply(assert(Duel.Apply(state, "a", slot)), "b", slot))
        local two = assert(Duel.Apply(assert(Duel.Apply(state, "b", slot)), "a", slot))
        harness.equal(Duel.Checksum(one), Duel.Checksum(two)); harness.equal(one.round, 2)
    end,

    ["duel rounds: moves, switches and items only run in a round; a wrong choice is refused with its reason"] = function(harness)
        local addon = harness.addon()
        local Duel = addon.Duel
        local state = scene(addon, nil, nil, { countA = 2 })
        harness.equal(select(2, Duel.Apply(state, "a", move("attack"))), "phase")
        harness.equal(select(2, Duel.ResolveRound(state, { a = move("attack") })), "choose")
        harness.equal(select(2, Duel.ResolveRound(state, { a = move("nova"), b = move("attack") })), "move")
        harness.equal(select(2, Duel.ResolveRound(state, { a = { k = "switch", slot = 1 }, b = move("attack") })), "slot")
        harness.equal(select(2, Duel.ResolveRound(state, { a = { k = "forfeit" }, b = move("attack") })), "action")
    end,

    ["duel rounds: every move without damage that protects acts first; the speeds cover the catalog"] = function(harness)
        local addon = harness.addon()
        local quick, slow = 0, 0
        for id, entry in pairs(addon.DuelMoves.MOVES) do
            local protects = id == "block"
            for _, effect in ipairs(entry.effects or {}) do
                if effect.type == "guard" or effect.type == "counter" then protects = true end
            end
            harness.equal(entry.first == true, protects and (entry.power or 0) == 0, id)
            if entry.speed == "quick" then quick = quick + 1 elseif entry.speed == "slow" then slow = slow + 1 end
        end
        if os.getenv("DUEL_BALANCE") then print(quick .. " quick, " .. slow .. " slow") end
        harness.truthy(quick >= 15 and slow >= 20, quick .. " quick, " .. slow .. " slow")
    end,
}
