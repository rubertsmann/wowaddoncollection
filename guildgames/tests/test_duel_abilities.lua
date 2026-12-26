-- Companion duel abilities in the engine: cooldowns, accuracy, matchups and every effect helper of
-- Core/Minigames/DuelAbilities.lua, run through Core/Minigames/Duel.lua.

local Turns = dofile("tests/duel_turns.lua")

---@param fields? table
---@return table fighter an arena fighter snapshot (type 0, equal stats)
local function fighter(fields)
    local result = { npc = 100, n = "Wolf", cls = "normal", disp = 1, ty = 0, al = 1, atk = 100, def = 100, spd = 100, vit = 100 }
    for key, value in pairs(fields or {}) do result[key] = value end
    return result
end

-- A duel of `a` against `b`: each a list of fighters (or one fighter's moves as a list of ids).
local function duel(addon, a, b)
    local function teamOf(value)
        if type(value[1]) == "string" then return { fighter({ mv = value }) } end
        return value
    end
    return assert(Turns(addon.Duel).New(teamOf(a), teamOf(b), "abilities"))
end

-- Every roll of every turn returns `value` (0: no miss, every chance lands, the lowest damage, the fewest hits).
local function rolls(addon, value)
    addon.Duel.Random = function() return function() return value end end
end

local function apply(harness, Duel, state, side, action)
    local result, events = Turns(Duel).Apply(state, side, action)
    harness.truthy(result, "refused: " .. tostring(events))
    return result, events
end

local function use(harness, Duel, state, side, id) return apply(harness, Duel, state, side, { k = "move", id = id }) end

local function find(events, kind, from)
    for index = from or 1, #events do if events[index].k == kind then return events[index], index end end
end

local function count(events, kind)
    local total = 0
    for _, event in ipairs(events) do if event.k == kind then total = total + 1 end end
    return total
end

local BASE = { "attack", "block", "guard", "focus" }
local function with(id, second) return { id, second or "block", "guard", "focus" } end

return {
    ------------------------------------------------------------------ cooldowns, accuracy, matchups

    ["duel abilities: a cooldown of N blocks the move for the next N own turns"] = function(harness)
        local addon = harness.addon()
        local Duel = addon.Duel
        rolls(addon, 0.5)   -- the 15% stun does not land
        local state = duel(addon, with("headbutt", "attack"), BASE)   -- headbutt: cooldown 1
        state = use(harness, Duel, state, "a", "headbutt")
        state = use(harness, Duel, state, "b", "guard")
        harness.equal(Turns(Duel).Refusal(state, "a", { k = "move", id = "headbutt" }), "cooldown", "blocked one own turn")
        harness.equal(Duel.Active(state, "a").cd.headbutt, 1)
        state = use(harness, Duel, state, "a", "attack")
        state = use(harness, Duel, state, "b", "focus")
        harness.equal(Turns(Duel).Refusal(state, "a", { k = "move", id = "headbutt" }), nil, "ready after one own turn")
        harness.equal(Duel.Active(state, "a").cd.headbutt, nil)
        -- the base moves have none
        harness.equal(addon.DuelMoves.MOVES.attack.cooldown, nil)
    end,

    ["duel abilities: a roll above accuracy misses (cooldown still starts); base moves never roll"] = function(harness)
        local addon = harness.addon()
        local Duel = addon.Duel
        rolls(addon, 0.95)   -- rake has accuracy 90
        local state = duel(addon, with("rake"), BASE)
        local events
        state, events = use(harness, Duel, state, "a", "rake")
        harness.truthy(find(events, "miss"), "a miss event")
        harness.equal(find(events, "hit"), nil)
        harness.equal(Duel.Active(state, "b").hp, Duel.Active(state, "b").mhp)
        state, events = use(harness, Duel, state, "b", "attack")
        harness.truthy(find(events, "hit"), "attack (accuracy 100) hits at any roll")
    end,

    ["duel abilities: weak and resisted damage by creature type; base moves are physical"] = function(harness)
        local addon = harness.addon()
        local Duel = addon.Duel
        rolls(addon, 0)
        local function hitOn(typeID, id)
            local state = duel(addon, { fighter({ mv = with(id) }) }, { fighter({ ty = typeID }) })
            local _, events = use(harness, Duel, state, "a", id)
            return find(events, "hit")
        end
        local plain = hitOn(0, "searingClaw")
        local weak = hitOn(1, "searingClaw")        -- beast: weak to fire
        local resisted = hitOn(2, "searingClaw")    -- dragonkin: resists fire
        harness.equal(weak.eff, "weak"); harness.equal(resisted.eff, "resist"); harness.equal(plain.eff, nil)
        harness.equal(weak.d, math.floor(plain.d * 1.5 + 0.5))
        harness.equal(resisted.d, math.floor(plain.d * 0.75 + 0.5))
        harness.equal(hitOn(8, "attack").eff, "weak", "critter: weak to physical, so to Attack")
        harness.equal(hitOn(5, "attack").eff, "resist", "giant: resists physical")
    end,

    ------------------------------------------------------------------ statuses

    ["duel abilities: damage over time ticks at the owner's turn start and ends after its turns"] = function(harness)
        local addon = harness.addon()
        local Duel = addon.Duel
        rolls(addon, 0)
        local state = duel(addon, with("immolate"), BASE)   -- burn 7% for 3 turns
        local events
        state, events = use(harness, Duel, state, "a", "immolate")
        local applied, appliedAt = find(events, "dot")
        harness.equal(applied.kind, "burn"); harness.equal(applied.t, "b"); harness.equal(applied.d, nil)
        local tick = find(events, "dot", appliedAt + 1)
        harness.truthy(tick and tick.d == math.floor(350 * 0.07 + 0.5), "b burns at the start of its turn")
        local ticks = 1
        for _ = 1, 4 do
            state = use(harness, Duel, state, "b", "guard")
            state, events = use(harness, Duel, state, "a", "guard")
            ticks = ticks + count(events, "dot")
            if state.sides.a.team[1].stages.def >= 3 then break end
        end
        harness.equal(ticks, 3, "three ticks")
        harness.equal(addon.DuelMoves.Status(Duel.Active(state, "b"), "burn"), nil, "the burn is gone")
    end,

    ["duel abilities: a stunned duelist skips its turn on its own; selfStun skips the user's"] = function(harness)
        local addon = harness.addon()
        local Duel = addon.Duel
        rolls(addon, 0)
        local state = duel(addon, with("absoluteZero"), BASE)   -- not learnable by type 0: falls back to base moves
        harness.equal(Duel.Active(state, "a").moves[1], "attack", "a type-bound ability its type can't learn: base moves")
        state = duel(addon, { fighter({ ty = 4, mv = with("absoluteZero") }) }, { fighter() })   -- elemental
        local events
        state, events = use(harness, Duel, state, "a", "absoluteZero")
        harness.truthy(find(events, "stun"), "stun applied")
        local skip = find(events, "skip")
        harness.truthy(skip and skip.s == "b" and skip.why == "stun", "b skips at once")
        -- the turn came back to a, which is frozen itself: it skips too, then b acts
        local selfSkip = find(events, "skip", select(2, find(events, "skip")) + 1)
        harness.truthy(selfSkip and selfSkip.s == "a", "a skips its own next turn")
        harness.equal(state.side, "b")
        harness.equal(Turns(Duel).Refusal(state, "b", { k = "move", id = "attack" }), nil, "b may act now")
    end,

    ["duel abilities: sleep skips until hit; a damage over time tick does not wake it; Nightmare keeps it asleep"] = function(harness)
        local addon = harness.addon()
        local Duel = addon.Duel
        rolls(addon, 0)
        local state = duel(addon, { "deepFreeze", "venomFang", "nightmare", "attack" }, BASE)   -- sleep 2 turns
        local events
        state, events = use(harness, Duel, state, "a", "deepFreeze")
        harness.truthy(find(events, "sleep")); harness.equal(find(events, "skip").why, "sleep")
        state, events = use(harness, Duel, state, "a", "venomFang")   -- poison and a hit: the hit wakes it
        harness.truthy(find(events, "wake"), "a hit wakes it")
        -- RF2: asleep and poisoned, the tick does not wake it
        state = duel(addon, { "sporeCloud", "venomFang", "nightmare", "attack" }, BASE)
        local b = state.sides.b.team[1]
        addon.DuelMoves.SetStatus(b, "poison", { turns = 3, pct = 4 })
        state, events = use(harness, Duel, state, "a", "sporeCloud")
        harness.truthy(find(events, "dot") and find(events, "skip"), "ticked, then skipped")
        harness.truthy(addon.DuelMoves.Status(Duel.Active(state, "b"), "sleep"), "still asleep after the tick")
        addon.DuelMoves.Status(Duel.Active(state, "b"), "sleep").turns = 3   -- so it does not run out right after
        state, events = use(harness, Duel, state, "a", "nightmare")
        harness.truthy(find(events, "hit")); harness.equal(find(events, "wake"), nil, "Nightmare does not wake it")
        harness.equal(find(events, "skip").why, "sleep")
        -- Nightmare only on a sleeper
        local awake = duel(addon, { "nightmare", "block", "guard", "focus" }, BASE)
        harness.equal(Turns(Duel).Refusal(awake, "a", { k = "move", id = "nightmare" }), "targetAsleep")
    end,

    ["duel abilities: silence allows only moves without a cooldown, taunt only damaging ones"] = function(harness)
        local addon = harness.addon()
        local Duel = addon.Duel
        rolls(addon, 0)
        local state = duel(addon, with("counterspell"), { "headbutt", "attack", "guard", "focus" })
        state = use(harness, Duel, state, "a", "counterspell")
        harness.equal(Turns(Duel).Refusal(state, "b", { k = "move", id = "headbutt" }), "silenced")
        harness.equal(Turns(Duel).Refusal(state, "b", { k = "move", id = "guard" }), nil)
        state = use(harness, Duel, state, "b", "attack")
        state = use(harness, Duel, state, "a", "block")
        harness.equal(Turns(Duel).Refusal(state, "b", { k = "move", id = "headbutt" }), "silenced", "two own turns")
        state = use(harness, Duel, state, "b", "attack")
        state = use(harness, Duel, state, "a", "guard")
        harness.equal(Turns(Duel).Refusal(state, "b", { k = "move", id = "headbutt" }), nil, "silence over")
        state = duel(addon, with("taunt"), BASE)
        state = use(harness, Duel, state, "a", "taunt")
        harness.equal(Turns(Duel).Refusal(state, "b", { k = "move", id = "guard" }), "taunted")
        harness.equal(Turns(Duel).Refusal(state, "b", { k = "move", id = "attack" }), nil)
    end,

    ["duel abilities: cleanse removes damage over time, control and lowered stages; dispel raised stages and shield"] = function(harness)
        local addon = harness.addon()
        local Duel, DuelMoves = addon.Duel, addon.DuelMoves
        rolls(addon, 0)
        local state = duel(addon, with("blessing"), with("shatter"))
        local a = state.sides.a.team[1]
        DuelMoves.SetStatus(a, "bleed", { turns = 2, pct = 5 }); DuelMoves.SetStatus(a, "weaken", { uses = 2, pct = 20 })
        a.stages.atk, a.stages.def = -2, 1
        state = use(harness, Duel, state, "a", "blessing")
        a = Duel.Active(state, "a")
        harness.equal(DuelMoves.Status(a, "bleed"), nil); harness.equal(DuelMoves.Status(a, "weaken"), nil)
        harness.equal(a.stages.atk, 0, "lowered stage cleared"); harness.equal(a.stages.def, 2, "raised kept, +1 from Blessing")
        DuelMoves.SetStatus(a, "shield", { turns = 2, hp = 50 })
        local events
        state, events = use(harness, Duel, state, "b", "shatter")
        a = Duel.Active(state, "a")
        harness.truthy(find(events, "dispel")); harness.equal(a.stages.def, 0); harness.equal(DuelMoves.Status(a, "shield"), nil)
        harness.equal(find(events, "hit").absorbed, nil, "the shield went before the hit")
    end,

    ------------------------------------------------------------------ hit shapers

    ["duel abilities: shield absorbs, guard 0 stops a hit, pierce ignores block, shield and raised defense"] = function(harness)
        local addon = harness.addon()
        local Duel, DuelMoves = addon.Duel, addon.DuelMoves
        rolls(addon, 0)
        local state = duel(addon, with("divineAegis"), with("arcaneBolt", "attack"))
        local events
        state = use(harness, Duel, state, "a", "divineAegis")   -- 35% of 350 = 123
        state, events = use(harness, Duel, state, "b", "attack")
        local hit = find(events, "hit")
        harness.equal(hit.absorbed, 60); harness.equal(hit.d, 0)
        harness.equal(DuelMoves.Status(Duel.Active(state, "a"), "shield").hp, 123 - 60)
        -- blink: guard 0
        state = duel(addon, with("blink"), BASE)
        state = use(harness, Duel, state, "a", "blink")
        state, events = use(harness, Duel, state, "b", "attack")
        harness.equal(find(events, "hit").d, 0); harness.truthy(find(events, "hit").guarded)
        harness.equal(Turns(Duel).Refusal(state, "a", { k = "move", id = "blink" }), "cooldown")
        -- pierce
        state = duel(addon, BASE, with("arcaneBolt"))
        state = use(harness, Duel, state, "a", "guard")
        local plain = duel(addon, BASE, with("arcaneBolt"))
        plain = use(harness, Duel, plain, "a", "focus")
        local _, plainEvents = use(harness, Duel, plain, "b", "arcaneBolt")
        state.sides.a.team[1].block = true
        DuelMoves.SetStatus(state.sides.a.team[1], "shield", { turns = 2, hp = 99 })
        state, events = use(harness, Duel, state, "b", "arcaneBolt")
        harness.equal(find(events, "hit").d, find(plainEvents, "hit").d, "pierce: same damage as on an unprotected target")
    end,

    ["duel abilities: counter returns a share; counter against counter does not bounce (RF3)"] = function(harness)
        local addon = harness.addon()
        local Duel = addon.Duel
        rolls(addon, 0)
        local state = duel(addon, with("counterStance", "attack"), with("staticCharge", "attack"))
        state = use(harness, Duel, state, "a", "counterStance")
        state = use(harness, Duel, state, "b", "staticCharge")
        local events
        state, events = use(harness, Duel, state, "a", "attack")   -- a's own counter ended when it acted; b's fires
        local hit, counter = find(events, "hit"), find(events, "counter")
        harness.truthy(counter and counter.d == math.floor(hit.d * 0.3 + 0.5) and counter.s == "b" and counter.t == "a")
        harness.equal(count(events, "counter"), 1, "no counter of the counter")
    end,

    ["duel abilities: charge uses the turn, the charged hit fires on its own next turn, then the cooldown"] = function(harness)
        local addon = harness.addon()
        local Duel = addon.Duel
        rolls(addon, 0)
        local state = duel(addon, { fighter({ ty = 5, mv = with("earthshatter") }) }, { fighter({ vit = 400 }) })
        local events
        state, events = use(harness, Duel, state, "a", "earthshatter")
        harness.truthy(find(events, "charge")); harness.equal(find(events, "hit"), nil)
        harness.equal(Duel.Active(state, "a").cd.earthshatter, nil, "no cooldown for the charge")
        state.sides.b.team[1].block = false
        state, events = use(harness, Duel, state, "b", "block")
        local fired = find(events, "move", 2)
        harness.truthy(fired and fired.s == "a" and fired.charged, "a fired on its own")
        harness.truthy(find(events, "hit").d > 0 and not find(events, "hit").blocked, "pierces b's block")
        harness.equal(state.side, "b")
        harness.equal(Duel.Active(state, "a").cd.earthshatter, 4)
    end,

    ["duel abilities: multi hit counts, execute bonus and kill, lifesteal at full health heals nothing"] = function(harness)
        local addon = harness.addon()
        local Duel = addon.Duel
        rolls(addon, 0.99)
        local state = duel(addon, { fighter({ ty = 1, mv = with("frenzy") }) }, { fighter({ vit = 2000 }) })
        local _, events = use(harness, Duel, state, "a", "frenzy")
        harness.equal(count(events, "hit"), 5, "the highest roll: 5 hits")
        rolls(addon, 0)
        _, events = use(harness, Duel, state, "a", "frenzy")
        harness.equal(count(events, "hit"), 2, "the lowest roll: 2 hits")
        -- execute: double damage below 30%
        state = duel(addon, { fighter({ mv = with("finishingBlow") }) }, { fighter({ vit = 1000 }) })
        local full = select(2, use(harness, Duel, state, "a", "finishingBlow"))
        state.sides.b.team[1].hp = 1000   -- below 30% of 3500
        local low = select(2, use(harness, Duel, state, "a", "finishingBlow"))
        harness.equal(find(low, "hit").d, find(full, "hit").d * 2)
        -- Death Mark: a target below 25% faints
        state = duel(addon, { fighter({ ty = 6, mv = with("deathMark") }) }, { fighter(), fighter() })
        state.sides.b.team[1].hp = 80
        state, events = use(harness, Duel, state, "a", "deathMark")
        harness.truthy(find(events, "execute")); harness.truthy(find(events, "faint")); harness.equal(state.phase, "replace")
        -- lifesteal at full health: no heal event (RF3)
        state = duel(addon, with("lifeTap", "attack"), BASE)
        state, events = use(harness, Duel, state, "a", "lifeTap")
        harness.equal(find(events, "heal"), nil)
        state.sides.a.team[1].hp = 100
        state = use(harness, Duel, state, "b", "guard")
        state, events = use(harness, Duel, state, "a", "attack")
        state = use(harness, Duel, state, "b", "focus")
        state, events = use(harness, Duel, state, "a", "lifeTap")
        harness.equal(find(events, "heal").d, math.floor(find(events, "hit").d * 0.5 + 0.5))
    end,

    ["duel abilities: recoil that faints the user on the last hit is a draw (RF3); sacrifice; self damage"] = function(harness)
        local addon = harness.addon()
        local Duel = addon.Duel
        rolls(addon, 0)
        local state = duel(addon, with("bodySlam"), BASE)
        state.sides.a.team[1].hp, state.sides.b.team[1].hp = 1, 10
        local events
        state, events = use(harness, Duel, state, "a", "bodySlam")
        harness.truthy(find(events, "recoil")); harness.equal(state.winner, "draw")
        state = duel(addon, { fighter({ ty = 3, mv = with("soulSacrifice") }), fighter() }, { fighter({ vit = 2000 }) })
        state, events = use(harness, Duel, state, "a", "soulSacrifice")
        harness.truthy(find(events, "sacrifice") and find(events, "faint")); harness.equal(state.replace.a, true)
        state = duel(addon, { fighter({ ty = 3, mv = with("darkPact") }) }, { fighter() })
        state, events = use(harness, Duel, state, "a", "darkPact")
        harness.equal(find(events, "recoil").d, 70); harness.equal(Duel.Active(state, "a").stages.atk, 2)
    end,

    ------------------------------------------------------------------ field and specials

    ["duel abilities: a field raises its element for both sides and ends after its caster's turns"] = function(harness)
        local addon = harness.addon()
        local Duel = addon.Duel
        rolls(addon, 0)
        local plain = duel(addon, with("searingClaw"), with("searingClaw"))
        local plainHit = find(select(2, use(harness, Duel, plain, "a", "searingClaw")), "hit").d
        local state = duel(addon, with("blazingSun"), with("searingClaw"))
        local events
        state, events = use(harness, Duel, state, "a", "blazingSun")
        harness.equal(find(events, "field").element, "fire"); harness.equal(state.field.turns, 5)
        state, events = use(harness, Duel, state, "b", "searingClaw")
        harness.equal(find(events, "hit").d, math.floor(plainHit * 1.5 + 0.5), "the other side gets it too")
        -- it ticks at each of a's turn starts: 5 -> gone at the fifth
        local aMoves, bMoves, endedAt = { "guard", "block", "focus", "block", "guard" }, { "block", "guard", "block", "focus", "block" }
        for round = 1, 5 do
            state = use(harness, Duel, state, "a", aMoves[round])
            state, events = use(harness, Duel, state, "b", bMoves[round])
            if find(events, "fieldEnd") then endedAt = round break end
            harness.truthy(state.field, "still on in round " .. round)
        end
        harness.equal(endedAt, 4, "the field ended at a's fifth turn start"); harness.equal(state.field, nil)
    end,

    ["duel abilities: force switch brings a random living member in; nothing when none is left (RF4)"] = function(harness)
        local addon = harness.addon()
        local Duel = addon.Duel
        rolls(addon, 0)
        local state = duel(addon, with("gust"), { fighter(), fighter(), fighter() })
        state.sides.b.team[1].stages.atk = 2
        local events
        state, events = use(harness, Duel, state, "a", "gust")
        local forced = find(events, "forceSwitch")
        harness.truthy(forced and forced.slot == 2 and forced.t == "b"); harness.equal(state.sides.b.active, 2)
        harness.equal(state.sides.b.team[1].stages.atk, 0, "the one blown away leaves like a switch")
        state = duel(addon, with("gust"), { fighter() })
        state, events = use(harness, Duel, state, "a", "gust")
        harness.equal(find(events, "forceSwitch"), nil); harness.equal(state.sides.b.active, 1)
    end,

    ["duel abilities: team heal, bonus against a status, requires, reset cooldowns, no repeat, heal over time"] = function(harness)
        local addon = harness.addon()
        local Duel, DuelMoves = addon.Duel, addon.DuelMoves
        rolls(addon, 0)
        local state = duel(addon, { fighter({ mv = with("wildGrowth") }), fighter(), fighter() }, { fighter() })
        local team = state.sides.a.team
        team[1].hp, team[2].hp, team[3].hp = 100, 0, 200
        team[3].fainted = nil
        local events
        state, events = use(harness, Duel, state, "a", "wildGrowth")
        harness.equal(count(events, "heal"), 2, "the active one and the living bench member; not the fainted one")
        harness.equal(state.sides.a.team[2].hp, 0)
        -- bonus against a burn
        state = duel(addon, with("cinderToss"), BASE)
        local plain = find(select(2, use(harness, Duel, state, "a", "cinderToss")), "hit").d
        DuelMoves.SetStatus(state.sides.b.team[1], "burn", { turns = 2, pct = 5 })
        harness.equal(find(select(2, use(harness, Duel, state, "a", "cinderToss")), "hit").d, math.floor(plain * 1.5 + 0.5))
        -- requires selfBelow
        state = duel(addon, { fighter({ ty = 1, mv = with("lastStand") }) }, { fighter() })
        harness.equal(Turns(Duel).Refusal(state, "a", { k = "move", id = "lastStand" }), "selfBelow")
        state.sides.a.team[1].hp = 100
        harness.equal(Turns(Duel).Refusal(state, "a", { k = "move", id = "lastStand" }), nil)
        -- reset cooldowns (no stun from Headbutt)
        rolls(addon, 0.5)
        state = duel(addon, { fighter({ ty = 2, mv = { "timeWarp", "headbutt", "guard", "focus" } }) }, { fighter() })
        state = use(harness, Duel, state, "a", "headbutt")
        state = use(harness, Duel, state, "b", "guard")
        harness.equal(Duel.Active(state, "a").cd.headbutt, 1)
        state = use(harness, Duel, state, "a", "timeWarp")
        harness.equal(Duel.Active(state, "a").cd.headbutt, nil); harness.equal(Duel.Active(state, "a").cd.timeWarp, 5)
        -- heal over time
        rolls(addon, 0)
        state = duel(addon, with("rejuvenate"), BASE)
        state.sides.a.team[1].hp = 100
        state = use(harness, Duel, state, "a", "rejuvenate")
        state, events = use(harness, Duel, state, "b", "guard")
        local heal = find(events, "heal")
        harness.truthy(heal and heal.s == "a" and heal.d == 28, "8% at a's turn start")
    end,

    ["duel abilities: the checksum covers cooldowns, statuses and the field (RF5)"] = function(harness)
        local addon = harness.addon()
        local Duel, DuelMoves = addon.Duel, addon.DuelMoves
        local state = duel(addon, with("immolate"), BASE)
        local base = Duel.Checksum(state)
        local function differs(change)
            local copy = Turns(Duel).Apply(state, "a", { k = "forfeit" }) and nil
            local fresh = duel(addon, with("immolate"), BASE)
            change(fresh)
            harness.truthy(Duel.Checksum(fresh) ~= base, "a change the checksum sees")
        end
        differs(function(fresh) fresh.sides.a.team[1].cd.immolate = 2 end)
        differs(function(fresh) DuelMoves.SetStatus(fresh.sides.b.team[1], "burn", { turns = 3, pct = 7 }) end)
        differs(function(fresh) fresh.field = { element = "fire", turns = 3, bonus = 25, s = "a" } end)
        differs(function(fresh) DuelMoves.SetStatus(fresh.sides.a.team[1], "shield", { turns = 2, hp = 40 }) end)
        -- two engines with random loadouts fed the same bot actions end equal
        local DuelBot = addon.DuelBot
        for seed = 1, 6 do
            local random = Duel.Random(seed, 0)
            local function side()
                local result = {}
                for index = 1, 3 do
                    local typeID = ({ 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 15 })[1 + (seed * 3 + index) % 11]
                    result[index] = fighter({ ty = typeID, mv = addon.DuelAbilities.RandomLoadout(typeID, random) })
                end
                return result
            end
            local teamA, teamB = side(), side()
            local first, second = Turns(Duel).New(teamA, teamB, "sync" .. seed), Turns(Duel).New(teamA, teamB, "sync" .. seed)
            local guard = 0
            while first.phase ~= "ended" and guard < 400 do
                guard = guard + 1
                local actor = first.phase == "replace" and (first.replace.a and "a" or "b") or first.side
                local action = DuelBot.Choose(first, actor, Duel.Random(seed + guard, 1))
                first = apply(harness, Duel, first, actor, action)
                second = apply(harness, Duel, second, actor, action)
                harness.equal(Duel.Checksum(first), Duel.Checksum(second))
            end
            harness.equal(first.phase, "ended", "the fight ends")
        end
    end,

    ------------------------------------------------------------------ moves of a companion

    ["duel abilities: wire moves need exactly 4 distinct ones the type may learn; saved moves are repaired (RF6)"] = function(harness)
        local addon = harness.addon()
        local DuelAbilities = addon.DuelAbilities
        harness.truthy(DuelAbilities.ValidMoves({ "rake", "block", "guard", "focus" }, 0))
        harness.equal(DuelAbilities.ValidMoves({ "rake", "block", "guard" }, 0), nil, "three")
        harness.equal(DuelAbilities.ValidMoves({ "rake", "rake", "guard", "focus" }, 0), nil, "twice")
        harness.equal(DuelAbilities.ValidMoves({ "nova", "block", "guard", "focus" }, 0), nil, "unknown")
        harness.equal(DuelAbilities.ValidMoves({ "dragonfire", "block", "guard", "focus" }, 8), nil, "critter with Dragonfire")
        harness.truthy(DuelAbilities.ValidMoves({ "dragonfire", "block", "guard", "focus" }, 2), "dragonkin may")
        harness.equal(DuelAbilities.ValidMoves({ "rake", "block", "guard", "focus", "attack" }, 0), nil, "five")
        local clean = DuelAbilities.CleanMoves({ "dragonfire", "rake", "rake", "nova" }, 8)
        harness.equal(table.concat(clean, ","), "attack,rake,guard,focus")
        clean = DuelAbilities.CleanMoves({ "block", "block", 7 }, 0)
        harness.equal(table.concat(clean, ","), "block,attack,guard,focus")
        harness.equal(DuelAbilities.CleanMoves("x", 0), nil)
        harness.equal(table.concat(DuelAbilities.MovesOf({}), ","), "attack,block,guard,focus")
        -- learnable: type 0 gets the 79 open ones, every type its signatures on top
        harness.equal(#DuelAbilities.LearnableBy(0), 79)
        harness.truthy(#DuelAbilities.LearnableBy(1) > 79)
        local loadout = DuelAbilities.RandomLoadout(8, function() return 0.5 end)
        harness.truthy(DuelAbilities.ValidMoves(loadout, 8), "a random loadout is valid")
    end,
    ["duel abilities: saved moves are repaired on load and my duel team carries each companion's 4 moves (RF6)"] = function(harness)
        local NOW = 1794873600
        local addon = harness.addon({ now = NOW })
        addon.Store.db.me = "A-R"
        local entry = addon.AzeCaught.NoteFound({ npc = 100, name = "Npc100", level = 20, classification = "normal", stats = { type = 8 } }, NOW)
        entry.caught = 2
        assert(addon.AzeCaught.Select(100, NOW))
        local roster = addon.AzeCaught.Roster()
        roster[1].mv = { "dragonfire", "rake", "rake", "focus" }   -- a critter can't know Dragonfire; Rake twice
        roster[2].mv = { "rake", "smite", "guard", "focus" }
        local character = addon.Store.Character()
        character.caught = addon.Utility.DeepCopy(character.caught)
        addon.AzeCaught.SanitizePersisted(character, "A-R")
        local first, second = addon.AzeCaught.Companion(roster[1].uid), addon.AzeCaught.Companion(roster[2].uid)
        harness.equal(table.concat(first.mv, ","), "attack,rake,guard,focus")
        harness.equal(table.concat(second.mv, ","), "rake,smite,guard,focus", "a valid list stays")
        local team = assert(addon.Duel.Team({ roster[2].uid, roster[1].uid }))
        harness.equal(table.concat(team[1].mv, ","), "rake,smite,guard,focus")
        local state = assert(Turns(addon.Duel).New(team, team, "loadout"))
        harness.equal(table.concat(state.sides.a.team[1].moves, ","), "rake,smite,guard,focus", "the duel uses them in slot order")
    end,

}
