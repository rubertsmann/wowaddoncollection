-- The parts of an ability that look at what happened before (Core/Minigames/DuelEffects.lua), through the boss moves
-- built from them: each fires at its moment, not before, and both clients see the same state.

local Turns = dofile("tests/duel_turns.lua")

local function fighter(moves, fields)
    local result = { npc = 100, n = "Wolf", cls = "normal", disp = 1, ty = 7, al = 1, atk = 100, def = 100, spd = 100, vit = 100, mv = moves }
    for key, value in pairs(fields or {}) do result[key] = value end
    return result
end

-- every roll is `value`: 0 = everything hits and every chance happens
local function rolls(addon, value) addon.Duel.Random = function() return function() return value end end end

-- A fight of side a's boss move against a team of two; `before(user, target, state)` sets the scene.
local function scene(addon, id, before)
    local list = { id, "attack", "block", "focus" }
    local state = assert(Turns(addon.Duel).New({ fighter(), fighter() }, { fighter(), fighter() }, "effects"))
    for _, side in ipairs({ "a", "b" }) do for _, duelist in ipairs(state.sides[side].team) do duelist.moves = list end end
    state.side = "a"
    local user, target = state.sides.a.team[1], state.sides.b.team[1]
    user.hp = math.floor(user.mhp * 0.6)   -- room for a heal
    if before then before(user, target, state, addon.DuelMoves) end
    return state
end

local function use(harness, addon, state, id)
    local after, events = Turns(addon.Duel).Apply(state, "a", { k = "move", id = id })
    harness.truthy(after, id .. " refused: " .. tostring(events))
    return after, events
end

local function find(events, kind)
    local first, count = nil, 0
    for _, event in ipairs(events) do if event.k == kind then first, count = first or event, count + 1 end end
    return first, count
end

local function damage(events)
    local total = 0
    for _, event in ipairs(events) do if event.k == "hit" and event.s == "a" then total = total + event.d end end
    return total
end

-- { move, scene in which it pays off, what must happen then (nil: more damage), a kind of event the plain use lacks }
local function dot(kind) return function(_, target, _, DuelMoves) DuelMoves.SetStatus(target, kind, { turns = 3, pct = 5, full = 3 }) end end
local function did(what) return function(user) user.past.did, user.past.acted = what, true end end
local PAYOFFS = {
    { "boss11517", did("hit"), "splash" }, { "boss3886", dot("bleed"), "burst" }, { "boss4278", did("still"), "stun" },
    { "boss4830", dot("bleed"), "heal" }, { "boss4543", dot("burn"), "burst" }, { "boss8567", dot("poison"), "feast" },
    { "boss4832", function(_, target, _, DuelMoves) DuelMoves.SetStatus(target, "sleep", { turns = 2 }) end },
    { "boss3976", function(_, _, state) state.sides.a.team[2].hp = 0; state.sides.a.team[2].fainted = true end },
    { "boss6910", dot("burn") }, { "boss7795", function(user) user.past.healed, user.past.acted = true, true end },
    { "boss7275", function(user, _, _, DuelMoves) DuelMoves.SetStatus(user, "hot", { turns = 3, pct = 10 }) end, "cashIn" },
    { "boss13596", function(_, target) target.past.skipped = true end, "heal" },
    { "boss5720", dot("poison"), "boost" },
    { "boss9319", function(_, target) target.lastMove = "boss9319"; target.cd.boss9319 = 2 end, "jam" },
    { "boss9027", function(user) user.past.used = { attack = true, block = true, focus = true } end },
    { "boss9041", function(user, _, _, DuelMoves) DuelMoves.SetStatus(user, "shield", { turns = 3, hp = 20 }) end, "shatter" },
    { "boss9196", did("still"), "forceSwitch" }, { "boss9237", did("hit"), "stun" },
    { "boss10268", function(_, target) target.hp = math.floor(target.mhp * 0.45) end },
    { "boss10430", dot("burn"), "forceSwitch" }, { "boss11488", did("hit"), "stun" },
    { "boss11261", function(user, _, _, DuelMoves) DuelMoves.SetStatus(user, "poison", { turns = 3, pct = 5, full = 3 }) end, "passOn" },
    { "boss10507", function(_, target) target.stages.def = -1 end, "splash" }, { "boss10811", dot("burn"), "stun" },
    { "boss10435", function(_, target) target.stages.atk = 2 end, "steal" },
    { "boss10439", function(user) user.past.streak, user.past.did, user.past.acted = 2, "hit", true end, "stun" },
    { "boss261311", function(_, target) target.stages.atk = 2 end, "steal" }, { "boss261319", dot("bleed"), "stun" },
    { "boss260325", dot("poison") }, { "boss260243", did("still") }, { "boss255702", dot("burn") },
    { "boss246020", function(user) user.past.used = { attack = true, block = true, focus = true } end },
    { "boss264773", function(_, target, _, DuelMoves) DuelMoves.SetStatus(target, "stun", { turns = 1 }) end },
}

return {
    ["duel effects: every prepared boss move is ready at its moment only, and then does more"] = function(harness)
        local addon = harness.addon()
        rolls(addon, 0)
        for _, case in ipairs(PAYOFFS) do
            local id, prepare, kind = case[1], case[2], case[3]
            local entry = addon.DuelMoves.MOVES[id]
            local plain = scene(addon, id, function(user) if id ~= "boss7354" then user.past.acted = true end end)
            local prepared = scene(addon, id, prepare)
            harness.equal(addon.DuelEffects.Ready(entry, plain, "a"), false, id .. " before its moment")
            harness.equal(addon.DuelEffects.Ready(entry, prepared, "a"), true, id .. " at its moment")
            local _, plainEvents = use(harness, addon, plain, id)
            local _, events = use(harness, addon, prepared, id)
            if kind then
                harness.truthy(find(events, kind), id .. ": " .. kind .. " at its moment")
                harness.truthy(not find(plainEvents, kind), id .. ": no " .. kind .. " before")
            else
                harness.truthy(damage(events) > damage(plainEvents), id .. " hits harder: " .. damage(events) .. " > " .. damage(plainEvents))
            end
        end
    end,

    ["duel effects: every pay-off move of the catalog is tried above"] = function(harness)
        local addon = harness.addon()
        local tried = { boss7354 = true }
        for _, case in ipairs(PAYOFFS) do tried[case[1]] = true end
        local state, count = scene(addon, "attack"), 0
        for _, entry in ipairs(addon.DuelAbilities.LIST) do
            if addon.DuelEffects.Ready(entry, state, "a") ~= nil then
                count = count + 1
                harness.truthy(tried[entry.id], entry.id .. " has a case")
            end
        end
        harness.equal(count, 27 + 7)   -- a count of the move itself (sameMove) is no moment
        harness.equal(addon.DuelEffects.Ready(addon.DuelMoves.MOVES.attack, state, "a"), nil, "attack waits for nothing")
    end,

    ["duel effects: the ambush is ready on entry, again after a switch, not after a move"] = function(harness)
        local addon = harness.addon()
        rolls(addon, 0)
        local entry = addon.DuelMoves.MOVES.boss7354
        local state = scene(addon, "boss7354")
        harness.equal(addon.DuelEffects.Ready(entry, state, "a"), true)
        local function act(side, action) state = assert(Turns(addon.Duel).Apply(state, side, action)) end
        act("a", { k = "move", id = "attack" }); act("b", { k = "move", id = "focus" })
        harness.equal(addon.DuelEffects.Ready(entry, state, "a"), false)
        act("a", { k = "switch", slot = 2 }); act("b", { k = "move", id = "focus" })
        harness.equal(addon.DuelEffects.Ready(entry, state, "a"), true, "the one that came in")
    end,

    ["duel effects: what a move did is noted by the engine: hit, still, streak, a new count after the show"] = function(harness)
        local addon = harness.addon()
        rolls(addon, 0)
        local state = scene(addon, "boss9027")
        local function act(side, id) state = assert(Turns(addon.Duel).Apply(state, side, { k = "move", id = id })) end
        local function past() return state.sides.a.team[1].past end
        act("a", "attack"); harness.equal(past().did, "hit"); harness.equal(past().streak, 1); act("b", "focus")
        act("a", "attack"); harness.equal(past().streak, 2); act("b", "focus")
        act("a", "focus"); harness.equal(past().did, "still"); harness.equal(past().streak, 0); act("b", "focus")
        act("a", "boss9027")
        harness.equal(past().used.attack, nil, "the show starts over")
        harness.truthy(past().used.boss9027)
    end,

    ["duel effects: a splash never takes the last health of a waiting companion"] = function(harness)
        local addon = harness.addon()
        rolls(addon, 0)
        local state = scene(addon, "boss11517", function(user, _, whole) user.past.did = "hit"; whole.sides.b.team[2].hp = 3 end)
        local after = use(harness, addon, state, "boss11517")
        harness.equal(after.sides.b.team[2].hp, 1)
    end,

    ["duel effects: Flamebreak carries the fire over at full length and takes it off the one that left"] = function(harness)
        local addon = harness.addon()
        rolls(addon, 0)
        local state = scene(addon, "boss10430", function(_, target, _, DuelMoves) DuelMoves.SetStatus(target, "burn", { turns = 2, pct = 6, full = 4 }) end)
        local _, events = use(harness, addon, state, "boss10430")
        local caught = find(events, "forceSwitch")
        harness.equal(caught.slot, 2)
        local started
        for _, event in ipairs(events) do if event.k == "dot" and event.turns then started = event end end
        harness.equal(started.turns, 4)
    end,

    ["duel effects: Dream Eater leaves the sleeper asleep, a common hit wakes it"] = function(harness)
        local addon = harness.addon()
        rolls(addon, 0)
        local function asleep(_, target, _, DuelMoves) DuelMoves.SetStatus(target, "sleep", { turns = 3 }) end
        local _, events = use(harness, addon, scene(addon, "boss4832", asleep), "boss4832")
        harness.truthy(not find(events, "wake"))
        local _, common = use(harness, addon, scene(addon, "boss4832", asleep), "attack")
        harness.truthy(find(common, "wake"))
    end,

    ["duel effects: the checksum sees the past and a status's full length"] = function(harness)
        local addon = harness.addon()
        local base = addon.Duel.Checksum(scene(addon, "boss10439"))
        harness.truthy(base ~= addon.Duel.Checksum(scene(addon, "boss10439", function(user) user.past.streak = 1 end)), "streak")
        harness.truthy(base ~= addon.Duel.Checksum(scene(addon, "boss10439", function(user) user.past.used.attack = true end)), "used")
        local three = addon.Duel.Checksum(scene(addon, "boss10439", dot("burn")))
        local four = addon.Duel.Checksum(scene(addon, "boss10439", function(_, target, _, DuelMoves)
            DuelMoves.SetStatus(target, "burn", { turns = 3, pct = 5, full = 4 }) end))
        harness.truthy(three ~= four, "full")
    end,

    ["duel effects: every condition, count and new event has its line and plan"] = function(harness)
        local addon = harness.addon()
        local Model = addon.Model
        local state = scene(addon, "attack")
        local seen = {}
        for _, kind in ipairs({ "burst", "shatter", "cashIn", "splash", "feast", "passOn", "steal", "jam" }) do
            local line = Model.DuelEventText({ k = kind, s = "a", t = "b", slot = 2, d = 7, hp = 5, n = 1, mv = "attack", turns = 2 }, state)
            harness.truthy(not seen[line] and not line:find("Duel event", 1, true) and not line:find("{", 1, true), kind .. ": " .. line)
            seen[line] = true
            harness.truthy(not Model.DuelEffectPlan({ k = kind, s = "a", t = "b", d = 7, hp = 5 }).unknown, kind)
        end
    end,

    ["duel effects: the bot prefers a prepared move at its moment and holds it before"] = function(harness)
        local addon = harness.addon()
        local function uses(prepare)
            local count = 0
            for step = 1, 200 do
                local state = scene(addon, "boss10439", prepare)
                local action = addon.DuelBot.Choose(state, "a", addon.Duel.Random(step, 1))
                if action.id == "boss10439" then count = count + 1 end
            end
            return count
        end
        local before = uses()
        local ready = uses(function(user) user.past.streak = 2 end)
        harness.truthy(before < 50 and ready > 100, "before " .. before .. ", ready " .. ready)
    end,
}
