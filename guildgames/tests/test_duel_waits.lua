-- Duel effects that wait (Core/Minigames/DuelWaits.lua): marks, traps, preparations and effects on a side of the field,
-- through the boss moves that lay them. Each goes off once, sets off nothing else and is part of the checksum.

local Turns = dofile("tests/duel_turns.lua")

local function fighter(fields)
    local result = { npc = 100, n = "Wolf", cls = "normal", disp = 1, ty = 7, al = 1, atk = 100, def = 100, spd = 100, vit = 400 }
    for key, value in pairs(fields or {}) do result[key] = value end
    return result
end

-- A fight of two against two (or `count`) in which every roll is `roll` (0: everything hits, every chance happens).
local function fight(addon, movesA, movesB, roll, count)
    addon.Duel.Random = function() return function() return roll or 0 end end
    local teamA, teamB = {}, {}
    for index = 1, count or 2 do teamA[index], teamB[index] = fighter(), fighter() end
    local state = assert(Turns(addon.Duel).New(teamA, teamB, "waits"))
    for _, duelist in ipairs(state.sides.a.team) do duelist.moves = movesA end
    for _, duelist in ipairs(state.sides.b.team) do duelist.moves = movesB end
    state.side = "a"
    local run = { state = state }
    function run.a(slot) return run.state.sides.a.team[slot or run.state.sides.a.active] end
    function run.b(slot) return run.state.sides.b.team[slot or run.state.sides.b.active] end
    -- one action of the side whose turn it is
    function run.act(what)
        if what == "focus" then
            -- the filler that changes nothing: its boost is taken back
            local side = run.state.side
            local duelist = run[side]()
            local slot, stage = run.state.sides[side].active, duelist.stages.atk
            duelist.stages.atk = 0
            local after, events = Turns(addon.Duel).Apply(run.state, side, { k = "move", id = "focus" })
            assert(after, "focus refused: " .. tostring(events))
            after.sides[side].team[slot].stages.atk = stage
            run.state = after
            return events
        end
        local action = type(what) == "number" and { k = "switch", slot = what } or { k = "move", id = what }
        local after, events = Turns(addon.Duel).Apply(run.state, run.state.side, action)
        assert(after, tostring(what) .. " refused: " .. tostring(events))
        run.state = after
        return events
    end
    return run
end

local function find(events, kind, test)
    local first, count = nil, 0
    for _, event in ipairs(events) do
        if event.k == kind and (not test or test(event)) then first, count = first or event, count + 1 end
    end
    return first, count
end
local function off(event) return event.d ~= nil or event.on == true end
local function has(addon, duelist, kind) return addon.DuelMoves.Status(duelist, kind) end
local function hitBy(events, side) return (find(events, "hit", function(event) return event.s == side end) or { d = 0 }).d end

return {
    ["duel waits: weakness: two attacks deal less, each strengthens the one who cursed"] = function(harness)
        local addon = harness.addon()
        local run = fight(addon, { "boss11518", "block", "focus" }, { "attack", "block" })
        local plain = fight(addon, { "focus", "block" }, { "attack", "block" })
        plain.act("focus"); local full = hitBy(plain.act("attack"), "b")
        run.act("boss11518")
        harness.equal(has(addon, run.b(), "weaken").uses, 2)
        local events = run.act("attack")
        harness.truthy(hitBy(events, "b") < full * 0.7, "40% less")
        harness.equal(run.a().stages.atk, 1)
        run.act("block"); run.act("block")
        harness.equal(has(addon, run.b(), "weaken").uses, 1, "a block uses none up")
        run.act("focus"); events = run.act("attack")
        harness.equal(run.a().stages.atk, 2)
        harness.equal(has(addon, run.b(), "weaken"), nil); harness.truthy(find(events, "waitEnd"))
    end,

    ["duel waits: panic: the next hit drives the target out, but not over the vines"] = function(harness)
        local addon = harness.addon()
        local run = fight(addon, { "boss1663", "boss5775", "attack", "focus" }, { "focus" })
        local events = run.act("boss1663")
        harness.equal(run.state.sides.b.active, 1, "the shout itself drives nobody out"); harness.equal(run.b().stages.atk, -1)
        run.act("focus"); events = run.act("boss5775")
        harness.truthy(find(events, "panic", off)); harness.equal(run.state.sides.b.active, 2)
        harness.equal(find(events, "vines", off), nil, "a trap sets off no other")
        harness.equal(has(addon, run.b(1), "panic"), nil)
        -- nobody else to take the place: the mark stays
        run = fight(addon, { "boss1663", "attack" }, { "focus" }, 0, 1)
        run.act("boss1663"); run.act("focus"); events = run.act("attack")
        harness.equal(find(events, "panic", off), nil); harness.equal(run.state.sides.b.active, 1)
    end,

    ["duel waits: pummel: two hits, the move that is ready first stays locked"] = function(harness)
        local addon = harness.addon()
        local run = fight(addon, { "boss6229", "focus" }, { "boss10268", "attack" })
        local events = run.act("boss6229")
        local _, hits = find(events, "hit"); harness.equal(hits, 2)
        harness.equal(find(events, "lock").mv, "boss10268")
        harness.equal((Turns(addon.Duel).Apply(run.state, "b", { k = "move", id = "boss10268" })), nil)
        run = fight(addon, { "boss6229" }, { "attack", "headbuttless" })
        harness.equal(find(run.act("boss6229"), "lock"), nil, "nothing to lock")
    end,

    ["duel waits: corrupted blood: the whole enemy team decays, a waiting one once it fights"] = function(harness)
        local addon = harness.addon()
        local run = fight(addon, { "boss8443", "focus" }, { "focus" })
        run.act("boss8443")
        harness.truthy(has(addon, run.b(1), "decay")); harness.equal(has(addon, run.b(2), "decay").turns, 3)
        local before = run.b(2).hp
        run.act(2); run.act("focus"); run.act("focus")
        harness.truthy(run.b(2).hp < before)
    end,

    ["duel waits: echo: a silenced target's moves strike it back until the silence ends"] = function(harness)
        local addon = harness.addon()
        local run = fight(addon, { "boss10502", "focus" }, { "attack", "focus" }, 0.5)
        run.act("boss10502")
        local before = run.b().hp
        local events = run.act("attack")
        harness.truthy(find(events, "echo", off)); harness.truthy(run.b().hp < before)
        run.act("focus"); run.act("attack"); run.act("focus")
        harness.equal(has(addon, run.b(), "silence"), nil); harness.equal(has(addon, run.b(), "echo"), nil)
        harness.equal(find(run.act("attack"), "echo", off), nil)
    end,

    ["duel waits: smoke: the next attack misses, then the ambush deals more, once"] = function(harness)
        local addon = harness.addon()
        local run = fight(addon, { "boss1716", "attack", "focus" }, { "attack", "boss6229", "focus" })
        run.act("boss1716")
        local before = run.a().hp
        local events = run.act("boss6229")
        harness.equal(run.a().hp, before); harness.equal(find(events, "hit"), nil); harness.truthy(find(events, "miss"))
        harness.equal(find(events, "lock"), nil, "the whole move misses")
        local strong = hitBy(run.act("attack"), "a"); run.act("focus")
        local plain = hitBy(run.act("attack"), "a")
        harness.truthy(strong > plain * 1.6 and strong < plain * 2, strong .. " / " .. plain)
        -- unused smoke is gone with the next turn
        run = fight(addon, { "boss1716", "attack" }, { "focus" })
        run.act("boss1716"); run.act("focus"); run.act("attack")
        harness.equal(has(addon, run.a(), "smoke"), nil); harness.equal(has(addon, run.a(), "ambush"), nil)
    end,

    ["duel waits: crystal: who hits the gaze skips one turn, and the next one is its own again"] = function(harness)
        local addon = harness.addon()
        local run = fight(addon, { "boss4854", "focus" }, { "attack", "focus" })
        run.act("boss4854")
        harness.truthy(find(run.act("attack"), "crystal", off))
        local events = run.act("focus")
        harness.truthy(find(events, "skip")); harness.equal(run.state.side, "a", "b lost its turn")
        run.act("focus"); harness.equal(run.state.side, "b", "and has the next")
        run.act("attack"); harness.equal(has(addon, run.b(), "stun"), nil, "the gaze is spent")
    end,

    ["duel waits: stun lock: gaze and stuns always leave a turn between two"] = function(harness)
        local addon = harness.addon()
        local run = fight(addon, { "boss4854", "boss6229", "boss10811", "attack" }, { "attack" })
        local skipped, longest = 0, 0
        for _ = 1, 14 do
            if run.state.winner then break end
            for _, side in ipairs({ "a", "b" }) do
                for _, duelist in ipairs(run.state.sides[side].team) do duelist.hp = duelist.mhp end
            end
            if run.state.side == "b" then run.act("attack"); skipped = 0 else
                local id = "attack"
                for _, wish in ipairs({ "boss4854", "boss10811", "boss6229" }) do if (run.a().cd[wish] or 0) == 0 then id = wish; break end end
                if find(run.act(id), "skip") then skipped = skipped + 1; longest = math.max(longest, skipped) end
            end
        end
        harness.truthy(longest <= 1, "skipped in a row: " .. longest)
    end,

    ["duel waits: envenomed blade: two hits poison, more against the poisoned"] = function(harness)
        local addon = harness.addon()
        local run = fight(addon, { "boss11519", "attack" }, { "focus" })
        run.act("boss11519"); run.act("focus")
        local first = hitBy(run.act("attack"), "a")
        harness.equal(has(addon, run.b(), "poison").pct, 7); run.act("focus")
        local second = hitBy(run.act("attack"), "a"); run.act("focus")
        harness.truthy(second > first * 1.25, second .. " > " .. first)
        harness.equal(has(addon, run.a(), "coating"), nil)
        harness.truthy(hitBy(run.act("attack"), "a") < second)
    end,

    ["duel waits: rampage: stronger in a row up to a limit, another move starts over"] = function(harness)
        local addon = harness.addon()
        local run = fight(addon, { "boss4422", "focus" }, { "focus" })
        local last = 0
        for use = 1, 5 do
            run.b().hp = run.b().mhp
            local now = hitBy(run.act("boss4422"), "a"); run.act("focus")
            if use <= 4 then harness.truthy(now > last, "use " .. use) else harness.equal(now, last, "the limit") end
            last = now
        end
        harness.truthy(run.a().stages.def < 0)
        run.act("focus"); run.act("focus"); run.b().hp = run.b().mhp
        harness.truthy(hitBy(run.act("boss4422"), "a") < last)
    end,

    ["duel waits: bloodthirst: a finished enemy readies the moves, the finishing one too"] = function(harness)
        local addon = harness.addon()
        local run = fight(addon, { "boss7267", "boss10268", "attack" }, { "focus" })
        run.act("boss7267"); run.act("focus")
        run.b().hp = 1
        run.act("boss10268")
        harness.equal(run.a().cd.boss10268 or 0, 0); harness.equal(run.a().cd.boss7267 or 0, 0); harness.equal(run.a().stages.atk, 1)
    end,

    ["duel waits: garb: priest, mage, shaman, then again; leaving starts over"] = function(harness)
        local addon = harness.addon()
        local run = fight(addon, { "boss14324", "focus" }, { "focus" })
        run.a().hp = math.floor(run.a().mhp / 2)
        for _, form in ipairs({ 1, 2, 3, 1 }) do
            run.a().cd = {}; run.b().hp = run.b().mhp
            local events = run.act("boss14324")
            harness.equal(find(events, "garb").form, form)
            harness.truthy(find(events, "hit"), "every form strikes"); harness.equal(find(events, "heal") ~= nil, form == 1)
            harness.equal(find(events, "field") ~= nil, form == 3)
            run.act("focus")
        end
        run.act(2); run.act("focus"); run.act(1); run.act("focus"); run.a().cd = {}
        harness.equal(find(run.act("boss14324"), "garb").form, 1)
    end,

    ["duel waits: vines: leaving and entering hurts, never to death, for five turns"] = function(harness)
        local addon = harness.addon()
        local run = fight(addon, { "boss5775", "focus" }, { "focus" })
        run.act("boss5775")
        run.b(1).hp = 2
        local _, count = find(run.act(2), "vines", off)
        harness.equal(count, 2); harness.equal(run.b(1).hp, 1); harness.equal(run.b(2).hp, run.b(2).mhp - math.floor(run.b(2).mhp * 0.12 + 0.5))
        for _ = 1, 4 do run.act("focus"); run.act("focus") end
        harness.equal(#run.state.sides.b.waits, 0)
        run.act("focus"); harness.equal(find(run.act(1), "vines", off), nil)
    end,

    ["duel waits: stew: heals whoever fights for four turns"] = function(harness)
        local addon = harness.addon()
        local run = fight(addon, { "boss645", "focus" }, { "focus" })
        for slot = 1, 2 do run.a(slot).hp = math.floor(run.a(slot).mhp * 0.2) end
        run.act("boss645")
        local meals = 0
        for turn = 1, 6 do
            if find(run.act("focus"), "stew", off) then meals = meals + 1 end
            run.act(turn == 1 and 2 or "focus")
        end
        harness.equal(meals, 4)
        harness.truthy(run.a(2).hp > run.a(2).mhp * 0.2)
    end,

    ["duel waits: pack: bites on own turns until its side was hit twice"] = function(harness)
        local addon = harness.addon()
        local run = fight(addon, { "boss3927", "focus" }, { "attack", "focus" })
        harness.equal(find(run.act("boss3927"), "pack", off), nil)
        run.act("focus"); harness.truthy(find(run.act("focus"), "pack", off))
        run.act("attack"); harness.truthy(find(run.act(2), "pack", off), "also when somebody else fights")
        harness.truthy(find(run.act("attack"), "waitEnd"))
        harness.equal(find(run.act("focus"), "pack", off), nil)
    end,

    ["duel waits: fire jets: a move with a cooldown burns its user, a basic one does not"] = function(harness)
        local addon = harness.addon()
        local run = fight(addon, { "boss9938", "focus" }, { "boss10268", "attack" })
        run.act("boss9938")
        harness.equal(find(run.act("attack"), "jets", off), nil)
        run.act("focus")
        local before = run.b().hp
        harness.truthy(find(run.act("boss10268"), "jets", off)); harness.truthy(run.b().hp < before)
        run.act("focus"); run.act("attack")
        harness.equal(#run.state.sides.b.waits, 0)
    end,

    ["duel waits: a fire jet can cost the last health: a normal faint and a replacement, both down is decided"] = function(harness)
        local addon = harness.addon()
        local run = fight(addon, { "boss9938", "focus" }, { "boss645", "attack" })
        run.act("boss9938"); run.b().hp = 1
        run.act("boss645")
        harness.truthy(run.state.replace.b, "the next one has to come in")
        run = fight(addon, { "boss9938", "focus" }, { "boss10268", "attack" }, 0, 1)
        run.act("boss9938"); run.a().hp, run.b().hp = 1, 1
        run.act("boss10268")
        harness.truthy(run.state.winner, "somebody won or it is a draw")
    end,

    ["duel waits: three at most on a side, the same one renews, leaving, cleanse and dispel"] = function(harness)
        local addon = harness.addon()
        local DuelWaits, DuelMoves = addon.DuelWaits, addon.DuelMoves
        local run = fight(addon, { "boss645", "boss3927", "focus" }, { "boss5775", "boss9938", "focus" })
        for _, id in ipairs({ "boss645", "boss5775", "boss3927", "boss9938" }) do run.act(id) end
        harness.equal(#run.state.sides.a.waits, 3); harness.equal(DuelWaits.On(run.state.sides.a, "stew"), nil, "the oldest gave way")
        run.a().cd = {}; run.act("boss3927")
        harness.equal(#run.state.sides.a.waits, 3); harness.equal(DuelWaits.On(run.state.sides.a, "pack").hits, 2)
        for _, kind in ipairs({ "weaken", "panic", "echo", "smoke", "ambush", "crystal", "coating", "bloodthirst" }) do
            DuelMoves.SetStatus(run.b(), kind, {})
            DuelMoves.Leave(run.b())
            harness.equal(has(addon, run.b(), kind), nil, kind .. " ends on leaving")
        end
        local cleansed = {}
        for _, kind in ipairs(DuelMoves.CLEANSED) do cleansed[kind] = true end
        harness.truthy(cleansed.weaken and cleansed.panic and cleansed.echo)
        DuelMoves.SetStatus(run.a(), "crystal", {})
        DuelWaits.Dispel(run.state, "a", {})
        harness.equal(has(addon, run.a(), "crystal"), nil)
        harness.equal(DuelWaits.On(run.state.sides.a, "pack"), nil); harness.truthy(DuelWaits.On(run.state.sides.a, "vines"), "what harms stays")
    end,

    ["duel waits: everything new is part of the checksum"] = function(harness)
        local addon = harness.addon()
        local run = fight(addon, { "boss645", "focus" }, { "focus" })
        local function sum() return addon.Duel.Checksum(run.state) end
        run.act("boss645")
        local before = sum()
        run.state.sides.a.waits[1].turns = 1
        harness.truthy(sum() ~= before, "turns of a side effect")
        for _, field in ipairs({ "uses", "power", "bonus" }) do
            addon.DuelMoves.SetStatus(run.a(), "weaken", { [field] = 1 }); before = sum()
            addon.DuelMoves.SetStatus(run.a(), "weaken", { [field] = 2 })
            harness.truthy(sum() ~= before, field)
        end
        before = sum(); run.a().past.same = 3; harness.truthy(sum() ~= before, "uses in a row")
        before = sum(); run.a().past.form = 2; harness.truthy(sum() ~= before, "robe")
    end,

    ["duel waits: the bot lays each when it is missing and rarely when it lies there"] = function(harness)
        local addon = harness.addon()
        for _, id in ipairs({ "boss645", "boss3927", "boss1716", "boss11519", "boss5775", "boss9938", "boss4854" }) do
            local run = fight(addon, { id, "focus" }, { "focus" })
            local entry = addon.DuelMoves.MOVES[id]
            harness.equal(addon.DuelWaits.Running(entry, run.state, "a"), false, id)
            local after = Turns(addon.Duel).Apply(run.state, "a", { k = "move", id = id })
            harness.equal(addon.DuelWaits.Running(entry, after, "a"), true, id)
        end
        harness.equal(addon.DuelWaits.Running(addon.DuelMoves.MOVES.attack, fight(addon, { "attack" }, { "attack" }).state, "a"), nil)
    end,

    ["duel waits: plates and journal name all of it, with turns, uses or hits"] = function(harness)
        local addon = harness.addon()
        local Model = addon.Model
        local run = fight(addon, { "boss645", "boss3927", "boss11518", "focus" }, { "focus" })
        local fallback = addon.Text["Duel event: {kind}"]:gsub("{kind}", "")
        local seen = {}
        for _, entry in ipairs(addon.DuelAbilities.LIST) do
            for _, effect in ipairs(entry.effects or {}) do
                if (addon.DuelWaits.CARRIER[effect.type] or effect.type == "rotate" or effect.type == "lock" or effect.type == "plague") and not seen[effect.type] then
                    seen[effect.type] = true
                    local fresh = fight(addon, { entry.id }, { "boss10268" })
                    for _, event in ipairs(fresh.act(entry.id)) do
                        local line = Model.DuelEventText(event, fresh.state, {})
                        harness.truthy(not line:find(fallback, 1, true) and not line:find("[{}]"), entry.id .. ": " .. line)
                    end
                end
            end
        end
        for kind in pairs(addon.DuelWaits.CARRIER) do
            harness.truthy(seen[kind], kind .. " is laid by a move"); harness.truthy(Model.DUEL_STATUS_TITLES[kind], kind)
            for _, event in ipairs({ { k = kind, s = "a", t = "b", d = 5, on = true, slot = 1 }, { k = "waitEnd", s = "a", t = "a", what = kind } }) do
                harness.truthy(not Model.DuelEventText(event, run.state, {}):find("[{}]"), kind)
            end
        end
        run.act("boss645"); run.act("focus"); run.act("boss3927"); run.act("focus"); run.act("boss11518")
        local function icon(side, key)
            for _, entry in ipairs(Model.DuelSideRow(run.state, side).icons) do if entry.key == key then return entry end end
        end
        local _, detail = Model.DuelIconText(icon("a", "pack")); harness.equal(detail, addon.Text["{n} hits drive it away"]:gsub("{n}", 2), nil)
        _, detail = Model.DuelIconText(icon("b", "weaken")); harness.equal(detail, (addon.Text["{n} uses left"]:gsub("{n}", 2)))
        harness.truthy(icon("a", "stew").value > 0)
    end,
}
