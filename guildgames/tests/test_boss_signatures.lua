-- The signature moves of dungeon bosses (DuelBossMoves.SIGNATURES): the table, the once-per-duel revive, the spin.

local Turns = dofile("tests/duel_turns.lua")

local function fighter(moves, fields)
    local result = { npc = 100, n = "Wolf", cls = "normal", disp = 1, ty = 7, al = 1, atk = 100, def = 100, spd = 100, vit = 100, mv = moves }
    for key, value in pairs(fields or {}) do result[key] = value end
    return result
end

local function with(id) return { id, "attack", "guard", "focus" } end

local function rolls(addon, value) addon.Duel.Random = function() return function() return value end end end

local function use(harness, addon, state, side, id)
    local after, events = Turns(addon.Duel).Apply(state, side, { k = "move", id = id })
    harness.truthy(after, id .. " refused: " .. tostring(events))
    return after, events
end

-- a value as text, tables by their sorted fields
local function describe(value)
    if type(value) ~= "table" then return tostring(value) end
    local fields = {}
    for key, inner in pairs(value) do fields[#fields + 1] = tostring(key) .. "=" .. describe(inner) end
    table.sort(fields)
    return "{" .. table.concat(fields, ",") .. "}"
end

local function find(events, kind)
    for _, event in ipairs(events) do if event.k == kind then return event end end
end

return {
    ["boss signatures: each names a shipped boss, has its own name and no twin"] = function(harness)
        local addon = harness.addon()
        local catalog = addon.DuelAbilities
        local count, names, designs = 0, {}, {}
        for _, entry in ipairs(catalog.LIST) do
            harness.truthy(not names[entry.name], "name twice: " .. entry.name); names[entry.name] = true
        end
        for npc, signature in pairs(catalog.BOSS_SIGNATURES) do
            count = count + 1
            local move = catalog.BossMove(npc)
            harness.truthy(move and move.kind == "signature", npc .. " uses its signature")
            harness.equal(move.name, signature.name)
            harness.equal(move.id, "boss" .. npc, "the id books and companions store")
            harness.truthy(addon.Items.Get("tomeBoss" .. npc), npc .. " book")
            local design = describe({ move.element, move.power, move.effects })
            harness.truthy(not designs[design], move.name .. " is a twin of " .. tostring(designs[design])); designs[design] = move.name
        end
        harness.equal(count, 62 + 18 + 1 + 2)   -- the Classic dungeons, the WoW Forever ones (two each), Onyxia, Hyjal Summit
        for _, entry in ipairs(catalog.LIST) do
            if entry.kind == "signature" then harness.truthy(catalog.BOSS_SIGNATURES[entry.boss], entry.id .. " has a design") end
        end
    end,

    ["boss signatures: a move learned or a book kept from before stays, with the new move behind it"] = function(harness)
        local addon = harness.addon()
        local moves = addon.DuelAbilities.CleanMoves({ "boss3975", "attack", "block", "guard" }, 7)
        harness.equal(moves[1], "boss3975")
        harness.equal(addon.DuelMoves.MOVES[moves[1]].name, "Whirlwind")
        local caught = { items = { tomeBoss3975 = 2 } }
        addon.Items.SanitizePersisted(caught)
        harness.equal(caught.items.tomeBoss3975, 2)
    end,

    ["boss signatures: Resurrection hits, brings one fainted member back, once per duel and side"] = function(harness)
        local addon = harness.addon()
        rolls(addon, 0.5)
        local id = "boss3977"
        local state = assert(Turns(addon.Duel).New({ fighter(with(id)), fighter(), fighter() }, { fighter(nil, { vit = 1000 }) }, "revive"))
        local early, events = use(harness, addon, state, "a", id)
        harness.truthy(find(events, "hit") and not find(events, "revive"), "nobody fainted: only the hit")
        harness.equal(early.sides.a.revived, nil, "the revive is still there")
        local team = state.sides.a.team
        team[2].hp, team[2].fainted, team[3].hp, team[3].fainted = 0, true, 0, true
        local checksum = addon.Duel.Checksum(state)
        state, events = use(harness, addon, state, "a", id)
        harness.equal(find(events, "revive").slot, 2, "the first fainted slot")
        harness.equal(state.sides.a.team[2].hp, math.floor(state.sides.a.team[2].mhp * 0.35 + 0.5))
        harness.equal(state.sides.a.team[2].fainted, nil)
        harness.equal(state.sides.a.team[3].hp, 0)
        harness.truthy(state.sides.a.revived and checksum ~= addon.Duel.Checksum(state))
        local used = addon.Duel.Checksum(state)
        state.sides.a.revived = nil
        harness.truthy(used ~= addon.Duel.Checksum(state), "the checksum sees the used revive")
        state.sides.a.revived = true
        state = use(harness, addon, state, "b", "attack")
        state.sides.a.team[1].cd = {}
        state, events = use(harness, addon, state, "a", id)
        harness.truthy(find(events, "hit") and not find(events, "revive"), "a second time only hits")
        -- the last companion faints: the duel ends, no revive rescues it
        state.sides.a.team[1].hp, state.sides.a.team[2].hp, state.sides.a.revived = 1, 0, nil
        state.sides.a.team[2].fainted = true
        state = use(harness, addon, state, "b", "attack")
        harness.equal(state.phase, "ended"); harness.equal(state.winner, "b")
    end,

    ["boss signatures: Whirlwind spins on every hit and not with reduced effects"] = function(harness)
        local addon = harness.addon()
        rolls(addon, 0.99)
        local state = assert(Turns(addon.Duel).New({ fighter(with("boss3975")) }, { fighter(nil, { vit = 1000 }) }, "spin"))
        local after, events = use(harness, addon, state, "a", "boss3975")
        harness.equal(after.sides.a.team[1].stages.def, -1)
        for _, reduced in ipairs({ false, true }) do
            local contexts, hits, spins = addon.Model.DuelPlanContexts(events, after, reduced), 0, 0
            for index, event in ipairs(events) do
                if event.k == "hit" then hits = hits + 1 end
                for _, step in ipairs(addon.Model.DuelEffectPlan(event, contexts[index]).steps) do
                    if step.kind == "spin" then
                        spins = spins + 1
                        harness.equal(step.who, "user"); harness.truthy(step.duration > 0)
                    end
                end
            end
            harness.equal(hits, 5)
            harness.equal(spins, reduced and 0 or 5)
        end
    end,

    ["boss signatures: Awaken the Guardians needs 66% health, Unmasked clears its user, Walking Bomb charges"] = function(harness)
        local addon = harness.addon()
        local Duel = addon.Duel
        rolls(addon, 0)
        local state = assert(Turns(Duel).New({ fighter(with("boss2748"), { ty = 5 }) }, { fighter() }, "guardians"))
        local action = { k = "move", id = "boss2748" }
        harness.equal(Turns(Duel).Refusal(state, "a", action), "selfBelow")
        state.sides.a.team[1].hp = math.floor(state.sides.a.team[1].mhp * 0.5)
        harness.equal(Turns(Duel).Refusal(state, "a", action), nil)
        state = assert(Turns(Duel).New({ fighter(with("boss10813"), { ty = 3 }) }, { fighter() }, "unmasked"))
        local demon = state.sides.a.team[1]
        demon.stages.def, demon.cd.attack = -2, 3
        addon.DuelMoves.SetStatus(demon, "burn", { turns = 2, pct = 5 })
        state = use(harness, addon, state, "a", "boss10813")
        demon = state.sides.a.team[1]
        harness.equal(demon.stages.def, 0); harness.equal(addon.DuelMoves.Status(demon, "burn"), nil)
        harness.equal(demon.cd.attack, nil); harness.equal(demon.cd.boss10813, 5, "itself still waits")
        state = assert(Turns(Duel).New({ fighter(with("boss7800"), { ty = 9 }) }, { fighter() }, "bomb"))
        local _, events = use(harness, addon, state, "a", "boss7800")
        harness.truthy(find(events, "charge") and not find(events, "hit"))
    end,
}
