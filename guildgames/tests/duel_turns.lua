-- For tests of single moves and effects: runs a duel turn by turn, one side after the other in a fixed order, on top of
-- Duel.Turn. The rounds of a real fight (secret choices, order by speed) are in tests/test_duel_rounds.lua.
--   local Turns = dofile("tests/duel_turns.lua")(addon.Duel)
--   local state = Turns.New(teamA, teamB, id)   state.side: whose turn it is
--   local after, events = Turns.Apply(state, side, action)   or nil and the reason

---@param Duel DuelModule
return function(Duel)
    local Turns = {}

    local function other(side) return side == "a" and "b" or "a" end

    local function append(events, more) for _, event in ipairs(more) do events[#events + 1] = event end end

    -- fallen duelists are replaced before the next turn
    local function askReplacements(state)
        if state.phase ~= "choose" then return end
        for _, side in ipairs({ "a", "b" }) do
            if Duel.Active(state, side).hp <= 0 then state.replace[side], state.phase = true, "replace" end
        end
    end

    -- the start of the turn of state.side (once per turn), and every turn that runs by itself
    local function begin(state, events)
        while state.phase == "choose" and state.begun ~= state.turn do
            state.begun = state.turn
            local after, more = Duel.Turn(state, state.side, nil, "start")
            append(events, more)
            if after.turn ~= state.turn then after.side = other(state.side) end
            state = after
            askReplacements(state)
        end
        return state, events
    end

    function Turns.New(teamA, teamB, id, startHealth)
        local state, reason = Duel.New(teamA, teamB, id, startHealth)
        if not state then return nil, reason end
        state.side = (state.sides.b.team[1].f.spd or 0) > (state.sides.a.team[1].f.spd or 0) and "b" or "a"
        state.begun = 1
        return state
    end

    function Turns.Refusal(state, side, action)
        if state.phase == "choose" and side ~= state.side and action.k ~= "forfeit" and action.k ~= "replace" then return "turn" end
        return Duel.Refusal(state, side, action)
    end

    function Turns.Apply(state, side, action)
        local refusal = Turns.Refusal(state, side, action)
        if refusal then return nil, refusal end
        if action.k == "forfeit" then return Duel.Apply(state, side, action) end
        if action.k == "replace" then
            local after, events = Duel.Apply(state, side, action)
            return begin(after, events)
        end
        local after, events = Duel.Turn(state, side, action, "act")
        after.side = other(side)
        askReplacements(after)
        return begin(after, events)
    end

    return Turns
end
