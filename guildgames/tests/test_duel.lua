-- Companion duels: the turn engine (Core/Minigames/Duel.lua) and the move registry (Core/Minigames/DuelMoves.lua).
-- The rounds are in tests/test_duel_rounds.lua.

local Turns = dofile("tests/duel_turns.lua")

---@param stats? table
---@return table fighter an arena fighter snapshot
local function fighter(stats)
    stats = stats or {}
    local result = { npc = 100, n = "Wolf", cls = "normal", disp = 1, ty = 0, al = 1,   -- type 0: the default moveset
        atk = 100, def = 100, spd = 100, vit = 100 }
    for key, value in pairs(stats) do result[key] = value end
    return result
end

---@param count integer
---@param stats? table
---@return table[]
local function team(count, stats)
    local result = {}
    for index = 1, count do result[index] = fighter(stats) end
    return result
end

local MOVE = { attack = { k = "move", id = "attack" }, block = { k = "move", id = "block" },
    guard = { k = "move", id = "guard" }, focus = { k = "move", id = "focus" } }

-- Applies an action that must be legal; returns the new state and the events.
local function apply(harness, Duel, state, side, action)
    local result, events = Turns(Duel).Apply(state, side, action)
    harness.truthy(result, "refused: " .. tostring(events))
    return result, events
end

local function find(events, kind)
    for _, event in ipairs(events) do if event.k == kind then return event end end
end

return {
    -- the pick: 1..6 different companions of mine in fighting order; the arena still needs exactly 3
    ["duel: team of 1..6 different companions of mine; the arena keeps exactly 3"] = function(harness)
        local NOW = 1794873600
        local addon = harness.addon({ now = NOW })
        addon.Store.db.me = "A-R"
        local entry = addon.AzeCaught.NoteFound({ npc = 100, name = "Npc100", level = 20, classification = "normal", stats = { type = 1 } }, NOW)
        entry.caught = 7
        assert(addon.AzeCaught.Select(100, NOW))
        local uids = {}
        for index, companion in ipairs(addon.AzeCaught.Roster()) do uids[index] = companion.uid end
        harness.equal(#uids, 7)
        local Duel = addon.Duel
        harness.equal(#assert(Duel.Team({ uids[1] })), 1, "one is a team")
        harness.equal(#assert(Duel.Team({ uids[1], uids[2] })), 2, "a roster of two can confirm two")
        local six = assert(Duel.Team({ uids[6], uids[5], uids[4], uids[3], uids[2], uids[1] }))
        harness.equal(six[1].n, addon.Arena.Fighter(addon.AzeCaught.Companion(uids[6])).n, "pick order is fighting order")
        harness.equal(select(2, Duel.Team(uids)), "team", "seven is too many")
        harness.equal(select(2, Duel.Team({})), "team", "none is no team")
        harness.equal(select(2, Duel.Team({ uids[1], uids[1] })), "team", "no companion twice")
        harness.equal(select(2, Duel.Team({ uids[1], "u999" })), "team", "a released or foreign companion refuses")
        harness.equal(select(2, Duel.Team("u1")), "team")
        harness.equal(select(2, addon.Arena.Team({ uids[1], uids[2] })), "team", "the arena still needs 3")
        harness.truthy(addon.Arena.Team({ uids[1], uids[2], uids[3] }))
    end,

    ["duel: new duel builds full-health duelists with the four base moves"] = function(harness)
        local addon = harness.addon()
        local state = Turns(addon.Duel).New(team(2), team(6), "A-R#1000")
        harness.equal(#state.sides.a.team, 2); harness.equal(#state.sides.b.team, 6)
        local duelist = state.sides.a.team[1]
        harness.equal(duelist.hp, duelist.mhp); harness.equal(duelist.mhp, 350)
        harness.equal(table.concat(duelist.moves, ","), "attack,block,guard,focus")
        harness.equal(state.phase, "choose"); harness.equal(state.turn, 1)
        harness.equal(Turns(addon.Duel).New({}, team(1), "x"), nil, "an empty team is refused")
        harness.equal(Turns(addon.Duel).New(team(7), team(1), "x"), nil, "seven is too many")
    end,

    ["duel: the same seed and turn give the same rolls"] = function(harness)
        local Duel = harness.addon().Duel
        local first, second, third = Duel.Random(42, 3), Duel.Random(42, 3), Duel.Random(42, 4)
        local a, b, c = first(), second(), third()
        harness.equal(a, b); harness.truthy(a ~= c)
        harness.truthy(a >= 0 and a < 1)
    end,

    ["duel: move registry guard"] = function(harness)
        local addon = harness.addon()
        local DuelMoves = addon.DuelMoves
        local orders = {}
        for id, entry in pairs(DuelMoves.MOVES) do
            harness.truthy(id:match("^[a-z][%w]*$"), "id " .. id)
            harness.equal(entry.id, id)
            harness.truthy(type(entry.name) == "string" and entry.name ~= "", id .. " name")
            harness.truthy(entry.icon:find("^Interface\\Icons\\"), id .. " icon")
            harness.equal(type(entry.resolve), "function")
            harness.truthy(not orders[entry.order], id .. " shares its order")
            orders[entry.order] = true
        end
        for _, id in ipairs(DuelMoves.DEFAULT_MOVESET) do harness.truthy(DuelMoves.MOVES[id], "default move " .. id) end
        harness.equal(pcall(DuelMoves.Register, { id = "attack", name = "x", description = "", icon = "Interface\\Icons\\x",
            order = 99, resolve = function() end }), false, "an id twice is refused")
        harness.equal(pcall(DuelMoves.Register, { id = "Bad-Id", name = "x", description = "", icon = "Interface\\Icons\\x",
            order = 99, resolve = function() end }), false, "a bad id is refused")
        -- the hook for movesets by creature type
        DuelMoves.TYPE_MOVESETS[7] = { "focus", "attack", "unknownMove" }
        harness.equal(table.concat(DuelMoves.MovesetFor({ ty = 7 }), ","), "attack,focus")
    end,

    ["duel: attack damage stays in its range and never exceeds the target's health"] = function(harness)
        local addon = harness.addon()
        local Duel = addon.Duel
        for seed = 1, 50 do
            local state = Turns(Duel).New(team(1), team(1), "A-R#" .. seed)
            local result, events = apply(harness, Duel, state, state.side, MOVE.attack)
            local hit = find(events, "hit")
            harness.truthy(hit.d >= 60 and hit.d <= 70, "damage " .. hit.d)
            local target = Duel.Active(result, state.side == "a" and "b" or "a")
            harness.equal(target.hp, target.mhp - hit.d)
        end
        -- extreme stats: integer, at least 1, at most the target's health
        local state = Turns(Duel).New(team(1, { atk = 1e6 }), team(1, { def = 1, vit = 1 }), "x")
        local result, events = apply(harness, Duel, state, "a", MOVE.attack)
        harness.equal(find(events, "hit").d, 4); harness.equal(Duel.Active(result, "b").hp, 0)
        state = Turns(Duel).New(team(1, { atk = 1 }), team(1, { def = 1e6, vit = 1e6 }), "x")
        result, events = apply(harness, Duel, state, "a", MOVE.attack)
        local damage = find(events, "hit").d
        harness.truthy(damage >= 1 and damage == math.floor(damage), "damage " .. tostring(damage))
    end,

    ["duel: block cuts the next hit to half and ends at the blocker's next turn"] = function(harness)
        local Duel = harness.addon().Duel
        local state = Turns(Duel).New(team(1), team(1), "x")
        state = apply(harness, Duel, state, "a", MOVE.block)
        harness.truthy(Duel.Active(state, "a").block)
        local events
        state, events = apply(harness, Duel, state, "b", MOVE.attack)
        local hit = find(events, "hit")
        harness.truthy(hit.blocked); harness.truthy(hit.d >= 30 and hit.d <= 35, "blocked damage " .. hit.d)
        harness.equal(Duel.Active(state, "a").block, false, "a block absorbs one hit")
        -- an unused block ends when the blocker acts again
        state = Turns(Duel).New(team(1), team(1), "y")
        state = apply(harness, Duel, state, "a", MOVE.block)
        state = apply(harness, Duel, state, "b", MOVE.guard)
        state = apply(harness, Duel, state, "a", MOVE.attack)
        harness.equal(Duel.Active(state, "a").block, false)
    end,

    ["duel: block is not allowed twice in a row"] = function(harness)
        local Duel = harness.addon().Duel
        local state = Turns(Duel).New(team(1), team(1), "x")
        state = apply(harness, Duel, state, "a", MOVE.block)
        state = apply(harness, Duel, state, "b", MOVE.attack)
        local result, reason = Turns(Duel).Apply(state, "a", MOVE.block)
        harness.equal(result, nil); harness.equal(reason, "repeat")
        state = apply(harness, Duel, state, "a", MOVE.attack)
        state = apply(harness, Duel, state, "b", MOVE.attack)
        apply(harness, Duel, state, "a", MOVE.block)
    end,

    ["duel: stages clamp at three and change damage"] = function(harness)
        local addon = harness.addon()
        local Duel = addon.Duel
        local state = Turns(Duel).New(team(1), team(1), "x")
        for _ = 1, 3 do
            state = apply(harness, Duel, state, "a", MOVE.focus)
            state = apply(harness, Duel, state, "b", MOVE.guard)
        end
        harness.equal(Duel.Active(state, "a").stages.atk, 3); harness.equal(Duel.Active(state, "b").stages.def, 3)
        local result, reason = Turns(Duel).Apply(state, "a", MOVE.focus)
        harness.equal(result, nil); harness.equal(reason, "limit")
        harness.equal(addon.DuelMoves.StageFactor(-3), 0.4)
        -- +3 attack against +3 defense: the stages cancel out
        local _, events = apply(harness, Duel, state, "a", MOVE.attack)
        local damage = find(events, "hit").d
        harness.truthy(damage >= 60 and damage <= 70, "damage " .. damage)
    end,

    ["duel: illegal actions are refused and leave the state unchanged"] = function(harness)
        local Duel = harness.addon().Duel
        local state = Turns(Duel).New(team(2), team(2), "x")
        local before = Duel.Checksum(state)
        local cases = {
            { "b", MOVE.attack, "turn" }, { "a", { k = "move", id = "nope" }, "move" },
            { "a", { k = "switch", slot = 1 }, "slot" }, { "a", { k = "switch", slot = 9 }, "slot" },
            { "a", { k = "replace", slot = 2 }, "phase" }, { "a", { k = "dance" }, "action" },
            { "a", "attack", "action" }, { "a", { k = "item", id = "nothing" }, "item" },
        }
        for _, case in ipairs(cases) do
            local result, reason = Turns(Duel).Apply(state, case[1], case[2])
            harness.equal(result, nil); harness.equal(reason, case[3])
        end
        harness.equal(Duel.Checksum(state), before)
    end,

    ["duel: a move that raises an error costs its turn; both engines go on in the same state"] = function(harness)
        local addon = harness.addon()
        local Duel, DuelMoves = addon.Duel, addon.DuelMoves
        DuelMoves.Register({ id = "broken", order = 50, name = "Broken", description = "", icon = "Interface\\Icons\\x",
            resolve = function() error("boom") end })
        local state = Duel.New(team(1), team(1), "x")
        table.insert(state.sides.a.team[1].moves, "broken")
        local before = Duel.Checksum(state)
        local actions = { a = { k = "move", id = "broken" }, b = MOVE.attack }
        local first, events = Duel.ResolveRound(state, actions)
        harness.equal(find(events, "lost").s, "a"); harness.equal(find(events, "lost").why, "move")
        harness.truthy(find(events, "hit"), "the other side still acts")
        harness.equal(first.round, 2)
        harness.equal(Duel.Checksum(first), Duel.Checksum((Duel.ResolveRound(state, actions))))
        harness.equal(Duel.Checksum(state), before, "the given state is unchanged")
    end,

    ["duel: switching uses the turn and resets the leaving duelist"] = function(harness)
        local Duel = harness.addon().Duel
        local state = Turns(Duel).New(team(2), team(1), "x")
        state = apply(harness, Duel, state, "a", MOVE.focus)
        state = apply(harness, Duel, state, "b", MOVE.guard)
        state = apply(harness, Duel, state, "a", MOVE.block)
        state = apply(harness, Duel, state, "b", MOVE.guard)
        harness.truthy(Duel.Active(state, "a").block, "the block waits for a hit")
        local events
        state, events = apply(harness, Duel, state, "a", { k = "switch", slot = 2 })
        harness.equal(state.sides.a.active, 2); harness.equal(state.side, "b")
        harness.equal(find(events, "switch").slot, 2)
        local left = state.sides.a.team[1]
        harness.equal(left.stages.atk, 0); harness.equal(left.block, false); harness.equal(left.lastMove, nil)
        state, events = apply(harness, Duel, state, "b", MOVE.attack)
        harness.equal(find(events, "hit").blocked, nil, "no block carried to the new duelist")
    end,

    ["duel: a faint needs a free replacement before the next turn"] = function(harness)
        local Duel = harness.addon().Duel
        local state = Turns(Duel).New(team(1, { atk = 1e6 }), team(3, { vit = 1, def = 1 }), "x")
        local events
        state, events = apply(harness, Duel, state, "a", MOVE.attack)
        harness.truthy(find(events, "faint")); harness.equal(state.phase, "replace"); harness.truthy(state.replace.b)
        harness.equal(state.side, "b")
        local result, reason = Turns(Duel).Apply(state, "b", MOVE.attack)
        harness.equal(result, nil); harness.equal(reason, "replace")
        result, reason = Turns(Duel).Apply(state, "a", { k = "replace", slot = 1 })
        harness.equal(result, nil); harness.equal(reason, "turn")
        result, reason = Turns(Duel).Apply(state, "b", { k = "replace", slot = 1 })
        harness.equal(reason, "slot", "the fainted one can't come back")
        state = apply(harness, Duel, state, "b", { k = "replace", slot = 3 })
        harness.equal(state.phase, "choose"); harness.equal(state.side, "b"); harness.equal(state.sides.b.active, 3)
        result, reason = Turns(Duel).Apply(state, "b", { k = "switch", slot = 1 })
        harness.equal(reason, "slot", "a fainted one can't be switched in")
    end,

    ["duel: the last faint wins, forfeit ends at once"] = function(harness)
        local Duel = harness.addon().Duel
        local state = Turns(Duel).New(team(1, { atk = 1e6 }), team(1, { vit = 1, def = 1 }), "x")
        local events
        state, events = apply(harness, Duel, state, "a", MOVE.attack)
        harness.equal(state.phase, "ended"); harness.equal(state.winner, "a"); harness.equal(state.why, "ko")
        harness.equal(find(events, "win").s, "a")
        local result, reason = Turns(Duel).Apply(state, "b", MOVE.attack)
        harness.equal(result, nil); harness.equal(reason, "ended")
        -- forfeit, also on the other side's turn
        state = Turns(Duel).New(team(1), team(1), "y")
        state = apply(harness, Duel, state, "b", { k = "forfeit" })
        harness.equal(state.winner, "a"); harness.equal(state.why, "forfeit")
        harness.equal(Turns(Duel).Apply(Turns(Duel).New(team(1), team(1), "z"), "c", { k = "forfeit" }), nil)
    end,

    ["duel: both sides out at once is a draw"] = function(harness)
        local addon = harness.addon()
        local Duel, DuelMoves = addon.Duel, addon.DuelMoves
        DuelMoves.Register({ id = "recoilTest", order = 51, name = "Recoil", description = "", icon = "Interface\\Icons\\x",
            resolve = function(context) context.Damage(40); context.user.hp = 0 end })
        local state = Turns(Duel).New(team(1, { atk = 1e6 }), team(1, { vit = 1, def = 1 }), "x")
        table.insert(state.sides.a.team[1].moves, "recoilTest")
        state = apply(harness, Duel, state, "a", { k = "move", id = "recoilTest" })
        harness.equal(state.winner, "draw")
    end,

    ["duel: the round limit goes to the higher health share"] = function(harness)
        local Duel = harness.addon().Duel
        local state = Duel.New(team(1, { vit = 1e5 }), team(1, { vit = 1e5 }), "x")
        for _ = 1, Duel.ROUND_LIMIT do
            harness.equal(state.phase, "choose")
            state = Duel.ResolveRound(state, { a = MOVE.attack, b = Duel.Active(state, "b").lastMove ~= "block" and MOVE.block or MOVE.attack })
        end
        harness.equal(state.phase, "ended"); harness.equal(state.why, "turns"); harness.equal(state.winner, "a")
    end,

    ["duel: two engines fed the same actions end in the same state"] = function(harness)
        local Duel = harness.addon().Duel
        local teamA = { fighter({ spd = 120 }), fighter({ atk = 140, vit = 80 }), fighter({ def = 160 }) }
        local teamB = { fighter({ atk = 90 }), fighter({ vit = 150 }) }
        local first, second = Duel.New(teamA, teamB, "A-R#77"), Duel.New(teamA, teamB, "A-R#77")
        local plan = { "attack", "guard", "focus", "block", "attack", "attack", "attack", "focus", "attack", "attack" }
        local step = 0
        local function choose(side)
            step = step + 1
            local action = MOVE[plan[step % #plan + 1]]
            return Duel.Refusal(first, side, action) and MOVE.attack or action
        end
        while first.phase ~= "ended" and step < 400 do
            if first.phase == "replace" then
                local side = first.replace.a and "a" or "b"
                local action
                for slot, duelist in ipairs(first.sides[side].team) do
                    if duelist.hp > 0 and slot ~= first.sides[side].active then action = { k = "replace", slot = slot }; break end
                end
                first, second = Duel.Apply(first, side, action), Duel.Apply(second, side, action)
            else
                local actions = { a = choose("a"), b = choose("b") }
                first, second = Duel.ResolveRound(first, actions), Duel.ResolveRound(second, actions)
            end
            harness.equal(Duel.Checksum(first), Duel.Checksum(second))
        end
        harness.equal(first.phase, "ended"); harness.equal(first.winner, second.winner)
    end,

    ["duel: balance, equal duelists faint after 5.5 to 7.5 base Attacks on average (learned abilities hit harder)"] = function(harness)
        local Duel = harness.addon().Duel
        local hits, faints = 0, 0
        for seed = 1, 200 do
            local level = 20 + (seed * 37) % 400
            local stats = { atk = level, def = level, vit = level, spd = level }
            local state = Duel.New(team(6, stats), team(6, stats), "B-R#" .. seed)
            while state.phase ~= "ended" do
                if state.phase == "replace" then
                    local side = state.replace.a and "a" or "b"
                    state = Duel.Apply(state, side, { k = "replace", slot = state.sides[side].active + 1 })
                else
                    local events
                    state, events = Duel.ResolveRound(state, { a = MOVE.attack, b = MOVE.attack })
                    for _, event in ipairs(events) do
                        if event.k == "hit" then hits = hits + 1 elseif event.k == "faint" then faints = faints + 1 end
                    end
                end
            end
        end
        local average = hits / faints
        if os.getenv("DUEL_BALANCE") then print("hits per faint " .. average) end
        harness.truthy(average >= 5.5 and average <= 7.5, "hits per faint " .. average)
    end,

    -- battle items: the effects of the catalog's battle items, each a turn; three per side and fight
    ["duel: Healing Draught heals 35% of the active one, refused at full health (turn kept)"] = function(harness)
        local Duel = harness.addon().Duel
        local state = Turns(Duel).New(team(2), team(2), "x")
        local draught = { k = "item", id = "healingDraught" }
        harness.equal(select(2, Turns(Duel).Apply(state, "a", draught)), "full", "full health refuses")
        harness.equal(state.turn, 1); harness.equal(state.sides.a.items, 0)
        local duelist = Duel.Active(state, "a")
        duelist.hp = 10
        local after, events = apply(harness, Duel, state, "a", draught)
        local healed = Duel.Active(after, "a")
        harness.equal(healed.hp, 10 + math.floor(healed.mhp * 0.35 + 0.5))
        harness.equal(events[1].k, "item"); harness.equal(events[1].id, "healingDraught")
        harness.equal(find(events, "heal").d, healed.hp - 10)
        harness.equal(after.sides.a.items, 1); harness.equal(after.side, "b", "the item used the turn")
        -- near full: heals only up to the maximum
        duelist.hp = duelist.mhp - 3
        local topped = apply(harness, Duel, state, "a", draught)
        harness.equal(Duel.Active(topped, "a").hp, duelist.mhp)
    end,

    ["duel: Greater Healing Draught heals 65% of the active one, refused at full health and past three items"] = function(harness)
        local Duel = harness.addon().Duel
        local state = Turns(Duel).New(team(2), team(2), "x")
        local greater = { k = "item", id = "greaterDraught" }
        harness.equal(select(2, Turns(Duel).Apply(state, "a", greater)), "full", "full health refuses")
        harness.equal(state.turn, 1); harness.equal(state.sides.a.items, 0)
        Duel.Active(state, "a").hp = 10
        local after, events = apply(harness, Duel, state, "a", greater)
        local healed = Duel.Active(after, "a")
        harness.equal(healed.hp, 10 + math.floor(healed.mhp * 0.65 + 0.5))
        harness.equal(events[1].id, "greaterDraught")
        harness.equal(after.sides.a.items, 1); harness.equal(after.side, "b", "the item used the turn")
        after.sides.a.items = 3
        Duel.Active(after, "a").hp = 10
        after.side = "a"
        harness.equal(select(2, Turns(Duel).Apply(after, "a", greater)), "items", "RF3: a fourth item is refused")
    end,

    ["duel: Smelling Salts revive a fainted bench member at 25%, refused without one or on a standing one"] = function(harness)
        local Duel = harness.addon().Duel
        local state = Turns(Duel).New(team(3), team(2), "x")
        harness.equal(select(2, Turns(Duel).Apply(state, "a", { k = "item", id = "smellingSalts", slot = 2 })), "fainted", "none fainted")
        harness.equal(select(2, Turns(Duel).Apply(state, "a", { k = "item", id = "smellingSalts" })), "fainted")
        local benched = state.sides.a.team[2]
        benched.hp, benched.fainted = 0, true
        harness.equal(select(2, Turns(Duel).Apply(state, "a", { k = "item", id = "smellingSalts", slot = 3 })), "slot", "a standing one")
        harness.equal(select(2, Turns(Duel).Apply(state, "a", { k = "item", id = "smellingSalts" })), "slot", "no slot named")
        harness.equal(select(2, Turns(Duel).Apply(state, "a", { k = "item", id = "smellingSalts", slot = 9 })), "slot")
        harness.equal(select(2, Turns(Duel).Apply(state, "a", { k = "switch", slot = 2 })), "slot", "a fainted one cannot come in")
        local after, events = apply(harness, Duel, state, "a", { k = "item", id = "smellingSalts", slot = 2 })
        local revived = after.sides.a.team[2]
        harness.equal(revived.hp, math.floor(revived.mhp * 0.25 + 0.5)); harness.equal(revived.fainted, nil)
        harness.equal(after.sides.a.active, 1, "it stays on the bench")
        harness.equal(find(events, "revive").slot, 2)
        local back = apply(harness, Duel, after, "b", MOVE.block)
        harness.truthy(Turns(Duel).Apply(back, "a", { k = "switch", slot = 2 }), "it can come in again")
    end,

    ["duel: three battle items per side and fight; an unknown item is refused"] = function(harness)
        local Duel = harness.addon().Duel
        local state = Turns(Duel).New(team(1), team(1), "x")
        for round = 1, 3 do
            Duel.Active(state, "a").hp = 10
            state = apply(harness, Duel, state, "a", { k = "item", id = "healingDraught" })
            state = apply(harness, Duel, state, "b", round == 2 and MOVE.guard or MOVE.block)
        end
        harness.equal(state.sides.a.items, 3)
        Duel.Active(state, "a").hp = 10
        local before = Duel.Checksum(state)
        harness.equal(select(2, Turns(Duel).Apply(state, "a", { k = "item", id = "healingDraught" })), "items", "a fourth is refused")
        harness.equal(select(2, Turns(Duel).Apply(state, "a", { k = "item", id = "meat" })), "item", "not a battle item")
        harness.equal(Duel.Checksum(state), before)
        harness.truthy(Turns(Duel).Apply(state, "a", MOVE.attack), "moves still work")
    end,

    ["duel: every battle item has a duel effect and every item effect a battle item"] = function(harness)
        local addon = harness.addon()
        local battle = 0
        for _, item in ipairs(addon.Items.CATALOG) do
            if item.kind == "battle" then
                battle = battle + 1
                harness.truthy(addon.DuelMoves.ITEMS[item.id], item.id .. " has no duel effect")
                harness.equal(item.group, "duel", item.id)
            end
        end
        for id, entry in pairs(addon.DuelMoves.ITEMS) do
            local item = addon.Items.Get(id)
            harness.truthy(item and item.kind == "battle", id .. " is not a battle item")
            harness.equal(entry.name, item and item.name, id .. ": the catalog name")
        end
        harness.truthy(battle >= 2)
    end,
    ["duel: Phoenix Feather revives a fainted bench member at 60%; refused without one or on a standing one"] = function(harness)
        local Duel = harness.addon().Duel
        local state = Turns(Duel).New(team(3), team(2), "x")
        harness.equal(select(2, Turns(Duel).Apply(state, "a", { k = "item", id = "phoenixFeather", slot = 2 })), "fainted", "none fainted")
        local benched = state.sides.a.team[2]
        benched.hp, benched.fainted = 0, true
        harness.equal(select(2, Turns(Duel).Apply(state, "a", { k = "item", id = "phoenixFeather", slot = 3 })), "slot", "RF1: a standing one")
        local after, events = apply(harness, Duel, state, "a", { k = "item", id = "phoenixFeather", slot = 2 })
        local revived = after.sides.a.team[2]
        harness.equal(revived.hp, math.floor(revived.mhp * 0.60 + 0.5)); harness.equal(revived.fainted, nil)
        harness.equal(find(events, "revive").slot, 2); harness.equal(after.sides.a.items, 1)
    end,

    ["duel: Rallying Horn and Stoneskin Flask raise a stage by 2, clamped at the limit, refused at it"] = function(harness)
        local addon = harness.addon()
        local Duel, limit = addon.Duel, addon.DuelMoves.STAGE_LIMIT
        local state = Turns(Duel).New(team(1), team(1), "x")
        local after, events = apply(harness, Duel, state, "a", { k = "item", id = "rallyingHorn" })
        harness.equal(Duel.Active(after, "a").stages.atk, 2); harness.equal(find(events, "boost").st, 2)
        Duel.Active(state, "a").stages.atk = limit - 1
        after, events = apply(harness, Duel, state, "a", { k = "item", id = "rallyingHorn" })
        harness.equal(Duel.Active(after, "a").stages.atk, limit); harness.equal(find(events, "boost").st, 1, "RF1: +1 at the limit - 1")
        Duel.Active(state, "a").stages.atk = limit
        harness.equal(select(2, Turns(Duel).Apply(state, "a", { k = "item", id = "rallyingHorn" })), "limit")
        Duel.Active(state, "a").stages.def = -2
        after = apply(harness, Duel, state, "a", { k = "item", id = "stoneskinFlask" })
        harness.equal(Duel.Active(after, "a").stages.def, 0, "RF1 (153): a lowered defense rises from there")
        Duel.Active(state, "a").stages.def = limit
        harness.equal(select(2, Turns(Duel).Apply(state, "a", { k = "item", id = "stoneskinFlask" })), "limit")
    end,

    ["duel: Throwing Caltrops hit with power 40, halved by a block, and can end the duel"] = function(harness)
        local Duel = harness.addon().Duel
        local state = Turns(Duel).New(team(1), team(1), "x")
        local after, events = apply(harness, Duel, state, "a", { k = "item", id = "caltrops" })
        local hit = find(events, "hit")
        harness.truthy(hit and hit.d >= 85 and hit.d <= 100, "power 40 with equal stats: 85..100, got " .. tostring(hit and hit.d))
        harness.equal(hit.mv, "caltrops"); harness.equal(after.side, "b")
        Duel.Active(state, "b").block = true
        local _, blocked = apply(harness, Duel, state, "a", { k = "item", id = "caltrops" })
        harness.truthy(find(blocked, "hit").blocked and find(blocked, "hit").d <= 50, "a block halves it")
        Duel.Active(state, "b").block = false
        Duel.Active(state, "b").hp = 5
        local ended = apply(harness, Duel, state, "a", { k = "item", id = "caltrops" })
        harness.equal(ended.winner, "a", "RF1: the last duelist faints, the duel ends")
    end,

    ["duel: Purifying Salts remove the cleansed statuses and lowered stages, keep the shield; refused with nothing to cleanse"] = function(harness)
        local addon = harness.addon()
        local Duel, DuelMoves = addon.Duel, addon.DuelMoves
        local state = Turns(Duel).New(team(1), team(1), "x")
        harness.equal(select(2, Turns(Duel).Apply(state, "a", { k = "item", id = "purifyingSalts" })), "nothingToCleanse")
        local me = Duel.Active(state, "a")
        DuelMoves.SetStatus(me, "poison", { turns = 3, pct = 5 })
        DuelMoves.SetStatus(me, "silence", { turns = 2 })
        DuelMoves.SetStatus(me, "shield", { turns = 2, hp = 10 })
        me.stages.atk = -1
        local after, events = apply(harness, Duel, state, "a", { k = "item", id = "purifyingSalts" })
        local cleansed = Duel.Active(after, "a")
        harness.equal(DuelMoves.Status(cleansed, "poison"), nil); harness.equal(DuelMoves.Status(cleansed, "silence"), nil)
        harness.truthy(DuelMoves.Status(cleansed, "shield"), "RF1: a good status stays")
        harness.equal(cleansed.stages.atk, 0); harness.truthy(find(events, "cleanse"))
        harness.equal(addon.Model.DuelRefusalText("nothingToCleanse"), "Nothing to cleanse.")
    end,

    ["duel: Mirror Shard copies the opponent's last move with my stats; not before it moved, not a charge, not twice in a row"] = function(harness)
        local addon = harness.addon()
        local Duel = addon.Duel
        local state = Turns(Duel).New(team(1), team(1), "x")
        Duel.Active(state, "b").moves = { "emberSpit", "attack", "block", "earthshatter" }
        local shard = { k = "item", id = "mirrorShard" }
        harness.equal(select(2, Turns(Duel).Apply(state, "a", shard)), "nothingToMirror", "the opponent has not moved")
        state = apply(harness, Duel, state, "a", MOVE.attack)
        state = apply(harness, Duel, state, "b", { k = "move", id = "emberSpit" })
        local after, events = apply(harness, Duel, state, "a", shard)
        harness.equal(find(events, "mirror").mv, "emberSpit")
        local hit = find(events, "hit")
        harness.equal(hit.mv, "emberSpit"); harness.equal(hit.t, "b", "it hits the opponent")
        harness.equal(Duel.Active(after, "a").lastMove, nil, "R5: no last move")
        harness.equal(Duel.Active(after, "a").cd.emberSpit, nil, "R5: no cooldown")
        local again = Turns(Duel).Apply(state, "a", shard)
        harness.truthy(again, "both clients get the same result")
        harness.equal(Duel.Checksum(again), Duel.Checksum(after), "RF1: deterministic")
        state = apply(harness, Duel, after, "b", MOVE.attack)
        harness.equal(select(2, Turns(Duel).Apply(state, "a", shard)), "repeat", "R4: not twice in a row")
        state = apply(harness, Duel, state, "a", MOVE.block)
        state = apply(harness, Duel, state, "b", { k = "move", id = "earthshatter" })
        harness.equal(select(2, Turns(Duel).Apply(state, "a", shard)), "nothingToMirror", "RF2: a charge move")
        harness.equal(addon.Model.DuelEventText(find(events, "mirror"), after), "Wolf mirrors Ember Spit.")
        local plan = addon.Model.DuelEffectPlan(find(events, "mirror"), {})
        harness.truthy(#plan.steps > 0 and not plan.unknown, "the mirror has a plan")
    end,
}
