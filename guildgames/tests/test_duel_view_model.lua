-- The duel battle view's pure part (Core/View/DuelModel.lua): plates, turn, journal lines, the end, effect plans.

local Turns = dofile("tests/duel_turns.lua")


local function fighter(stats)
    local result = { npc = 100, n = "Wolf", cls = "normal", disp = 1, ty = 0, al = 7, atk = 100, def = 100, spd = 100, vit = 100 }
    for key, value in pairs(stats or {}) do result[key] = value end
    return result
end

local function newState(addon, countA, countB)
    local teamA, teamB = {}, {}
    for index = 1, countA do teamA[index] = fighter({ nk = "A" .. index }) end
    for index = 1, countB do teamB[index] = fighter({ n = "Bear" .. index }) end
    return assert(Turns(addon.Duel).New(teamA, teamB, "Me-R#1"))
end

local function play(harness, addon, state, side, action)
    local result, events = Turns(addon.Duel).Apply(state, side, action)
    harness.truthy(result, "refused: " .. tostring(events))
    return result, events
end

return {
    ["duel view model: plate rows: escaped, cut names, health text, stage and block icons, team states"] = function(harness)
        local addon = harness.addon()
        local Model = addon.Model
        local state = newState(addon, 2, 3)
        local long = string.rep("Ü", 40)
        state.sides.a.team[1].f.nk = long .. "|cffff0000"
        local row = Model.DuelSideRow(state, "a")
        harness.truthy(row.fullName:find("||cff", 1, true), "the colour code is escaped")
        harness.truthy(#row.name < #row.fullName and row.name:find("…", 1, true), "a long nickname is cut with …")
        harness.equal(row.species, "Wolf", "species in the tooltip when the companion has a nickname")
        harness.equal(row.level, 45, "duel level from atk/def 100/100"); harness.equal(row.arenaLevel, 7)
        harness.equal(row.tlevel, nil, "no TLevel in the snapshot: none in the tooltip")
        harness.equal(row.healthText, row.hp .. " / " .. row.mhp); harness.equal(row.share, 1)
        harness.equal(#row.icons, 0)
        harness.equal(Model.DuelSideRow(state, "b").species, nil, "no nickname: no species line")
        -- a block and stages show as icons
        local duelist = state.sides.a.team[1]
        duelist.block, duelist.stages.atk, duelist.stages.def = true, 2, -1
        row = Model.DuelSideRow(state, "a")
        harness.equal(row.icons[1].key, "block"); harness.equal(row.icons[2].key, "atkUp"); harness.equal(row.icons[2].value, 2)
        harness.equal(row.icons[3].key, "defDown")
        local title, detail = Model.DuelIconText(row.icons[2])
        harness.truthy(title:find("+2", 1, true) and detail:find("+50", 1, true))
        -- many statuses: the row keeps to its slots
        duelist.status = {}
        for index = 1, 12 do duelist.status[index] = { kind = "burn", turns = 2 } end
        harness.equal(#Model.DuelSideRow(state, "a").icons, Model.DUEL_ICON_SLOTS, "the icon row has fixed slots")
        -- team: active, alive, fainted
        state.sides.b.team[2].hp = 0
        local team = Model.DuelSideRow(state, "b").team
        harness.equal(team[1].state, "active"); harness.equal(team[2].state, "fainted"); harness.equal(team[3].state, "alive")
    end,

    ["duel view model: whose turn: mine, theirs, a replacement, both sides with a badge; the ring turns red under 10 s"] = function(harness)
        local addon = harness.addon()
        local Model = addon.Model
        local names = { b = "Bob" }
        local turn = Model.DuelTurn({ a = "choose", b = "choose" }, { a = true }, names)
        harness.equal(turn.side, "a"); harness.truthy(turn.mine); harness.equal(turn.badge, nil)
        harness.equal(turn.title, addon.Text["Choose"])
        turn = Model.DuelTurn({ b = "choose" }, { a = true }, names)
        harness.truthy(not turn.mine); harness.truthy(turn.title:find("Bob", 1, true))
        turn = Model.DuelTurn({ b = "choose" }, { a = true, b = true }, {})
        harness.truthy(turn.mine); harness.equal(turn.badge, "B")
        turn = Model.DuelTurn({ a = "replace", b = "replace" }, { b = true }, names)
        harness.equal(turn.side, "b", "my replacement first"); harness.equal(turn.need, "replace")
        harness.equal(Model.DuelTurn({ a = "replace", b = "choose" }, { b = true }, names).side, "b", "what I owe comes first")
        harness.equal(Model.DuelTurn({ b = "open" }, { a = true }, names).title, addon.Text["Both have chosen"])
        harness.equal(Model.DuelTurn({}, { a = true }, names).side, nil)
        harness.equal(Model.DuelRingState(10), "low"); harness.equal(Model.DuelRingState(11), "normal"); harness.equal(Model.DuelRingState(nil), "normal")
        harness.equal(Model.DuelRefusalText("repeat"), addon.Text["Not twice in a row."])
        harness.truthy(Model.DuelRefusalText("whatever") ~= "")
    end,

    ["duel view model: every engine event has a journal line with escaped names; an unknown kind too"] = function(harness)
        local addon = harness.addon()
        local Model = addon.Model
        local state = newState(addon, 2, 1)
        state.sides.a.team[1].f.nk = "Evil|r"
        local players = { b = "Bob" }
        local seen = {}
        local function lines(events, after)
            for _, event in ipairs(events) do
                local line = Model.DuelEventText(event, after, players)
                harness.truthy(type(line) == "string" and line ~= "", "a line for " .. event.k)
                harness.truthy(not line:find("|r", 1, true) or line:find("||r", 1, true), "escaped: " .. line)
                seen[event.k] = true
            end
        end
        local events
        state, events = play(harness, addon, state, state.side, { k = "move", id = "focus" }); lines(events, state)
        state, events = play(harness, addon, state, state.side, { k = "move", id = "block" }); lines(events, state)
        state, events = play(harness, addon, state, state.side, { k = "move", id = "attack" }); lines(events, state)
        local switchSide = state.sides.a.team[2] and "a"
        if state.side == switchSide then state, events = play(harness, addon, state, "a", { k = "switch", slot = 2 }); lines(events, state) end
        lines({ { k = "faint", s = "a", slot = 1 }, { k = "heal", s = "a", slot = 1, d = 5, hp = 9 }, { k = "revive", s = "a", slot = 1, hp = 3 },
            { k = "switch", s = "b", slot = 1 }, { k = "win", s = "a" }, { k = "win", s = "draw" } }, state)
        for _, kind in ipairs({ "move", "hit", "block", "boost", "faint", "heal", "revive", "switch", "win" }) do
            harness.truthy(seen[kind], "covered: " .. kind)
        end
        harness.truthy(Model.DuelEventText({ k = "switch", s = "b", slot = 1 }, state, players):find("Bob", 1, true), "their switch names the player")
        harness.truthy(Model.DuelEventText({ k = "nova|r", s = "a" }, state, players):find("nova||r", 1, true), "unknown kind, escaped")
    end,

    ["duel view model: the end: victory, defeat, draw, forfeit, round limit, one text per cancel reason"] = function(harness)
        local addon = harness.addon()
        local Model = addon.Model
        harness.equal(Model.DuelEnd("a", "ko", "a").kind, "victory")
        harness.equal(Model.DuelEnd("a", "ko", "b").kind, "defeat")
        harness.equal(Model.DuelEnd("draw", "ko", "a").kind, "draw")
        harness.equal(Model.DuelEnd("b", "turns", "b").reason, addon.Text["Round limit reached."])
        harness.equal(Model.DuelEnd("a", "forfeit", "b").reason, addon.Text["You gave up."])
        harness.equal(Model.DuelEnd("a", "forfeit", "a").reason, addon.Text["The other side gave up."])
        local reasons = {}
        for why in pairs(addon.DuelSession.ENDS) do
            local row = Model.DuelEnd(nil, why, "a")
            harness.equal(row.kind, "cancelled")
            harness.truthy(row.reason, "a reason for " .. why)
            harness.truthy(not reasons[row.reason], "one text per reason: " .. why)
            reasons[row.reason] = true
        end
    end,

    ["duel view model: every event and effect has a plan"] = function(harness)
        local addon = harness.addon()
        local Model = addon.Model
        local kinds = { "move", "item", "hit", "block", "boost", "heal", "revive", "faint", "switch", "win", "miss", "skip", "wake",
            "fieldEnd" }
        local catalog = addon.DuelAbilities
        for effect in pairs(catalog.EFFECTS) do
            if not Model.DUEL_EFFECT_MODIFIERS[effect] then kinds[#kinds + 1] = effect end   -- modifiers have no event
        end
        for _, kind in ipairs(kinds) do
            local plan = Model.DuelEffectPlan({ k = kind, s = "a", t = "b", d = 5, hp = 10, st = 1, kind = "poison" }, { damage = true })
            harness.truthy(not plan.unknown, "a plan for " .. kind)
            harness.truthy(#plan.steps > 0, kind .. " has steps")
            for _, step in ipairs(plan.steps) do
                harness.truthy(step.at >= 0 and step.at <= plan.duration + 1e-9, kind .. ": a step inside the plan")
                harness.truthy(step.who == "user" or step.who == "target" or step.who == "scene", kind .. ": who")
            end
        end
        for status in pairs(Model.DUEL_STATUS_EFFECTS) do
            local plan = Model.DuelEffectPlan({ k = "dot", s = "a", t = "b", kind = status })
            harness.truthy(#plan.steps > 0, "status " .. status)
        end
        for element in pairs(Model.DUEL_ELEMENT_COLORS) do
            local plan = Model.DuelEffectPlan({ k = "move", s = "a", mv = "x" }, { entry = { element = element, icon = "i" }, damage = true })
            local travel = {}
            for _, step in ipairs(plan.steps) do travel[step.kind] = true end
            harness.truthy(element == "physical" and travel.lunge or element ~= "physical" and travel.projectile, element .. ": travel")
        end
        harness.truthy(Model.DuelEffectPlan({ k = "comet" }).unknown, "an unknown kind: no plan, the line only")
        for modifier in pairs(Model.DUEL_EFFECT_MODIFIERS) do harness.truthy(catalog.EFFECTS[modifier], "a catalog effect: " .. modifier) end
        -- the base moves: attack lunges, the others cast
        local attack = Model.DuelEffectPlan({ k = "move", s = "a", mv = "attack" }, { entry = addon.DuelMoves.MOVES.attack, damage = true })
        harness.equal(attack.steps[1].pose, "attack")
        local guard = Model.DuelEffectPlan({ k = "move", s = "a", mv = "guard" }, { entry = addon.DuelMoves.MOVES.guard })
        local pose
        for _, step in ipairs(guard.steps) do if step.kind == "pose" then pose = step.pose end end
        harness.equal(pose, "cast")
    end,

    ["duel view model: plans stay within 1.2 s per hit and the particle budget; reduced drops the particles"] = function(harness)
        local addon = harness.addon()
        local Model = addon.Model
        for _, rarity in ipairs({ "common", "legendary" }) do
            for element in pairs(Model.DUEL_ELEMENT_COLORS) do
                local entry = { element = element, rarity = rarity, icon = "i" }
                local cast = Model.DuelEffectPlan({ k = "move", s = "a", mv = "x" }, { entry = entry, damage = true })
                local hit = Model.DuelEffectPlan({ k = "hit", s = "a", t = "b", d = 90, hp = 10 }, { entry = entry, mhp = 100 })
                harness.truthy(cast.duration + hit.duration <= Model.DUEL_HIT_SECONDS + 1e-9,
                    ("%s %s: %.2f s"):format(rarity, element, cast.duration + hit.duration))
                local extra = Model.DuelEffectPlan({ k = "hit", s = "a", t = "b", d = 1, hp = 10 }, { entry = entry, extraHit = true, mhp = 100 })
                harness.truthy(extra.duration <= Model.DUEL_EXTRA_HIT_SECONDS + 1e-9, "a further hit")
                local count = 0
                for _, plan in ipairs({ cast, hit }) do
                    for _, step in ipairs(plan.steps) do count = count + (step.count or 0) end
                end
                harness.truthy(count <= Model.DUEL_PARTICLE_BUDGET, "particles of one hit within the budget: " .. count)
                local reduced = Model.DuelEffectPlan({ k = "hit", s = "a", t = "b", d = 90, hp = 10 }, { entry = entry, mhp = 100, reduced = true })
                local kept = {}
                for _, step in ipairs(reduced.steps) do
                    harness.truthy(not Model.DUEL_PARTICLE_STEPS[step.kind], "reduced: no " .. step.kind)
                    kept[step.kind] = true
                end
                harness.truthy(kept.pose and kept.number and kept.health, "reduced keeps poses, numbers and the bar")
            end
        end
    end,

    ["duel view model: legendary plans are the signature variant (double particles, a flash, a slower travel)"] = function(harness)
        local addon = harness.addon()
        local Model = addon.Model
        local function summary(rarity)
            local plan = Model.DuelEffectPlan({ k = "move", s = "a", mv = "x" }, { entry = { element = "fire", rarity = rarity, icon = "i" }, damage = true })
            local result = { particles = 0 }
            for _, step in ipairs(plan.steps) do
                result.particles = result.particles + (step.count or 0)
                if step.kind == "flash" then result.flash = true end
                if step.kind == "projectile" then result.travel = step.duration end
            end
            return result
        end
        local common, legendary = summary("common"), summary("legendary")
        harness.equal(legendary.particles, 2 * common.particles)
        harness.truthy(legendary.flash and not common.flash)
        harness.truthy(math.abs(legendary.travel - common.travel - 0.2) < 1e-9, "the travel is 0.2 s slower")
    end,

    ["duel view model: a big hit is critical, a blocked one clashes; contexts find the move, the damage and further hits"] = function(harness)
        local addon = harness.addon()
        local Model = addon.Model
        local function kinds(plan)
            local result = {}
            for _, step in ipairs(plan.steps) do result[step.kind .. (step.pose and (":" .. step.pose) or "")] = true end
            return result
        end
        harness.truthy(kinds(Model.DuelEffectPlan({ k = "hit", t = "b", d = 30, hp = 70 }, { mhp = 100 }))["pose:critical"], "30% is critical")
        harness.truthy(kinds(Model.DuelEffectPlan({ k = "hit", t = "b", d = 29, hp = 70 }, { mhp = 100 }))["pose:hurt"])
        local blocked = kinds(Model.DuelEffectPlan({ k = "hit", t = "b", d = 30, hp = 70, blocked = true }, { mhp = 100 }))
        harness.truthy(blocked.clash and not blocked["pose:critical"])
        local state = newState(addon, 1, 1)
        local events = { { k = "move", s = "a", mv = "attack" }, { k = "hit", s = "a", t = "b", d = 3, hp = 5 },
            { k = "hit", s = "a", t = "b", d = 3, hp = 2 }, { k = "move", s = "a", mv = "guard" }, { k = "boost", s = "a", t = "a", st = 1, now = 1 } }
        local contexts = Model.DuelPlanContexts(events, state)
        harness.equal(contexts[1].entry, addon.DuelMoves.MOVES.attack); harness.truthy(contexts[1].damage)
        harness.truthy(not contexts[2].extraHit); harness.truthy(contexts[3].extraHit)
        harness.equal(contexts[2].mhp, state.sides.b.team[1].mhp)
        harness.truthy(not contexts[4].damage, "guard deals no damage")
        harness.truthy(Model.DuelPlaySeconds(events, state) > 1)
        harness.equal(Model.DuelBottomSide({ b = true }), "b"); harness.equal(Model.DuelBottomSide({}), "a")
        harness.equal(Model.DuelBottomSide({ a = true, b = true }), "a")
    end,

    ["duel view model: battle items play their icon, then green bubbles and the heal or a gold ring and the revive"] = function(harness)
        local addon = harness.addon()
        local Model = addon.Model
        local state = newState(addon, 2, 1)
        state.sides.a.team[1].hp = 10
        local after, events = play(harness, addon, state, "a", { k = "item", id = "healingDraught" })
        local contexts = Model.DuelPlanContexts(events, after)
        local function steps(plan, kind)
            local found = {}
            for _, step in ipairs(plan.steps) do if step.kind == kind then found[#found + 1] = step end end
            return found
        end
        local use = Model.DuelEffectPlan(events[1], contexts[1])
        harness.equal(steps(use, "icon")[1].icon, addon.Items.Get("healingDraught").icon, "the item's own icon pops up")
        local heal = Model.DuelEffectPlan(events[2], contexts[2])
        harness.equal(events[2].k, "heal")
        local bubbles = steps(heal, "burst")[1]
        harness.truthy(bubbles and bubbles.gravity < 0 and bubbles.color[2] > bubbles.color[1], "green bubbles rise")
        harness.equal(#steps(heal, "health"), 1)
        state = play(harness, addon, after, "b", { k = "move", id = "block" })
        state.sides.a.team[2].hp, state.sides.a.team[2].fainted = 0, true
        local revived, reviveEvents = play(harness, addon, state, "a", { k = "item", id = "smellingSalts", slot = 2 })
        contexts = Model.DuelPlanContexts(reviveEvents, revived)
        harness.equal(steps(Model.DuelEffectPlan(reviveEvents[1], contexts[1]), "icon")[1].icon, addon.Items.Get("smellingSalts").icon)
        local revive = Model.DuelEffectPlan(reviveEvents[2], contexts[2])
        harness.equal(reviveEvents[2].k, "revive")
        harness.equal(steps(revive, "ring")[1].slot, 2); harness.equal(#steps(revive, "revive"), 1)
        harness.truthy(Model.DuelPlaySeconds(reviveEvents, revived) <= 2.5)
        for _, line in ipairs({ Model.DuelEventText(events[1], after), Model.DuelEventText(reviveEvents[2], revived) }) do
            harness.truthy(not line:find("healingDraught") and not line:find("Duel event"), line)
        end
    end,
    ["duel view model: every ability event has its own journal line, status titles and refusal texts"] = function(harness)
        local addon = harness.addon()
        local Model = addon.Model
        local state = newState(addon, 2, 2)
        local fallback = addon.Text["Duel event: {kind}"]:gsub("{kind}", "")
        local events = {
            { k = "miss", s = "a", t = "b" }, { k = "dot", s = "a", t = "b", kind = "burn", turns = 3 },
            { k = "dot", s = "b", t = "b", kind = "poison", d = 9, hp = 50 }, { k = "stun", s = "a", t = "b" },
            { k = "sleep", s = "a", t = "b", turns = 2 }, { k = "wake", s = "b", t = "b" }, { k = "skip", s = "b", t = "b", why = "sleep" },
            { k = "skip", s = "b", t = "b", why = "stun" }, { k = "silence", s = "a", t = "b", turns = 2 },
            { k = "taunt", s = "a", t = "b", turns = 2 }, { k = "hot", s = "a", t = "a", turns = 3 },
            { k = "shield", s = "a", t = "a", hp = 40, turns = 2 }, { k = "guard", s = "a", share = 50 }, { k = "counter", s = "a", pct = 30 },
            { k = "counter", s = "b", t = "a", d = 7, hp = 20 }, { k = "charge", s = "a" }, { k = "cleanse", s = "a", t = "a" },
            { k = "dispel", s = "a", t = "b" }, { k = "execute", s = "a", t = "b" }, { k = "field", s = "a", element = "fire", turns = 5 },
            { k = "fieldEnd", s = "a", element = "fire" }, { k = "recoil", s = "a", d = 5, hp = 10 },
            { k = "forceSwitch", s = "a", t = "b", slot = 2 }, { k = "resetCooldowns", s = "a" }, { k = "sacrifice", s = "a", hp = 0 },
            { k = "hit", s = "a", t = "b", d = 30, hp = 10, eff = "weak", absorbed = 5 },
        }
        for _, event in ipairs(events) do
            local line = Model.DuelEventText(event, state, {})
            harness.truthy(not line:find(fallback, 1, true), "own line for " .. event.k)
            harness.truthy(#Model.DuelEffectPlan(event, {}).steps > 0, "a plan for " .. event.k)
        end
        for _, kind in ipairs({ "burn", "poison", "bleed", "decay", "hot", "shield", "guard", "counter", "charge", "stun", "sleep", "silence", "taunt" }) do
            harness.truthy(Model.DUEL_STATUS_TITLES[kind], "a title for " .. kind)
        end
        for _, reason in ipairs({ "cooldown", "silenced", "taunted", "selfBelow", "targetAsleep" }) do
            harness.truthy(Model.DuelRefusalText(reason) ~= addon.Text["Not now."], "a text for " .. reason)
        end
    end,

}
