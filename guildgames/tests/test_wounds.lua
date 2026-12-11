-- Companion wounds between NPC duels: stored share, start health, fainting, recovery by the needs, healing, the
-- views' health model, the fainted refusals, and that guild duels stay at full health.
local NOW = 1794873600
local ME = "Me-R"
local HOUR = 3600

-- an addon with `count` caught beasts on the roster (the first active); returns addon, uids in roster order
local function withCompanions(harness, count)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = ME
    local entry = addon.AzeCaught.NoteFound({ npc = 5300, name = "Hippogryph", level = 40, classification = "normal", display = 3210,
        stats = { type = 1 } }, NOW)
    entry.caught = count
    assert(addon.AzeCaught.Select(5300, NOW))
    local uids = {}
    for _, companion in ipairs(addon.AzeCaught.Roster()) do uids[#uids + 1] = companion.uid end
    return addon, uids
end

local function clockOf(addon) return addon.AzeCaught.State().activeSeconds end

return {
    ["wounds: full by default; set, rounding, fainting, start health at least 1"] = function(harness)
        local addon, uids = withCompanions(harness, 1)
        local Wounds, companion = addon.Wounds, addon.AzeCaught.Companion(uids[1])
        harness.equal(Wounds.Pct(companion), 100); harness.equal(Wounds.State(companion), "full")
        harness.equal(Wounds.Pct(nil), 100)
        Wounds.Set(companion, 40)
        harness.equal(Wounds.Pct(companion), 40)
        Wounds.Set(companion, 120); harness.equal(companion.hpPct, nil, "100 or more clears the fields")
        Wounds.Set(companion, 0)
        harness.equal(Wounds.IsFainted(companion), true); harness.equal(Wounds.State(companion), "fainted")
        harness.equal(Wounds.StartHealth(40, 120), 48)
        harness.equal(Wounds.StartHealth(0.01, 120), 1, "a sliver above 0 still starts with 1 hp")
        harness.equal(Wounds.StartHealth(nil, 120), 120)
        harness.equal(Wounds.StartHealth(0, 120), 0)
        -- RF1: the maximum grows after a wound: the share holds
        harness.equal(Wounds.StartHealth(40, 200), 80)
    end,

    ["wounds: recovery 25%/h only while all four needs are ok; fainted does not recover; no catch-up"] = function(harness)
        local addon, uids = withCompanions(harness, 1)
        local Wounds, companion = addon.Wounds, addon.AzeCaught.Companion(uids[1])
        local start = clockOf(addon)
        Wounds.Set(companion, 40, start)
        harness.equal(Wounds.State(companion, start), "recovering")
        harness.equal(Wounds.Pct(companion, start + HOUR), 65)
        harness.equal(Wounds.Pct(companion, start + 10 * HOUR), 100, "capped at full")
        -- RF6: a need drops below its threshold: paused from that settle on, no catch-up afterwards
        Wounds.Settle(companion, start + HOUR)
        companion.hunger = 5
        harness.equal(Wounds.State(companion, start + HOUR), "paused")
        harness.equal(Wounds.Pct(companion, start + 2 * HOUR), 65, "paused")
        Wounds.Settle(companion, start + 2 * HOUR)
        companion.hunger = 100
        harness.equal(Wounds.Pct(companion, start + 3 * HOUR), 90, "only the hour after the need was ok again")
        Wounds.Set(companion, 0, start)
        harness.equal(Wounds.Pct(companion, start + 10 * HOUR), 0, "a fainted companion needs healing")
    end,

    ["wounds: the needs tick settles the recovery; a resting companion recovers by its frozen needs"] = function(harness)
        local addon, uids = withCompanions(harness, 2)
        local Wounds, AzeCaught = addon.Wounds, addon.AzeCaught
        local active = AzeCaught.Active()
        Wounds.Set(active, 50)
        for _ = 1, 12 do AzeCaught.Tick(5, NOW) end   -- one minute
        harness.truthy(math.abs(active.hpPct - (50 + 25 / 60)) < 0.02, "one minute: +0.42 (" .. tostring(active.hpPct) .. ")")
        harness.equal(active.hpAt, clockOf(addon), "settled on the tick")
        -- the other one rests: wounded, its needs frozen ok
        local resting
        for _, uid in ipairs(uids) do if AzeCaught.Companion(uid) ~= active then resting = AzeCaught.Companion(uid) end end
        Wounds.Set(resting, 20)
        local from = clockOf(addon)
        harness.equal(Wounds.Pct(resting, from + HOUR), 45, "resting with ok needs recovers")
        resting.thirst = 1
        harness.equal(Wounds.Pct(resting, from + HOUR), 20, "resting with a low need does not")
        resting.thirst = 100
        -- switching settles both: the old one before it rests, the new one when it wakes
        AzeCaught.State().activeSeconds = from + HOUR
        assert(AzeCaught.Select(resting.uid, NOW))
        harness.equal(resting.hpPct, 45); harness.equal(resting.hpAt, from + HOUR)
        harness.equal(active.hpAt, from + HOUR, "the old one was settled when it went to rest")
    end,

    ["wounds: an NPC duel starts at the stored share, a guild duel at full (RF3)"] = function(harness)
        local addon, uids = withCompanions(harness, 2)
        local Wounds, Duel = addon.Wounds, addon.Duel
        Wounds.Set(addon.AzeCaught.Companion(uids[1]), 40)
        local team = assert(Duel.Team(uids))
        local enemy = addon.NpcDuels.Team({ npc = 6740, level = 40, map = 1 }, "deDE")
        local shares = Wounds.StartShares(uids)
        harness.equal(shares[1], 40); harness.equal(shares[2], nil, "a healthy companion is not listed")
        local npcDuel = assert(Duel.New(team, enemy, "npc#1", { a = shares }))
        local first = npcDuel.sides.a.team[1]
        harness.equal(first.hp, Wounds.StartHealth(40, first.mhp)); harness.truthy(first.hp < first.mhp)
        harness.equal(npcDuel.sides.a.team[2].hp, npcDuel.sides.a.team[2].mhp)
        local guildDuel = assert(Duel.New(team, enemy, "guild#1"))
        harness.equal(guildDuel.sides.a.team[1].hp, guildDuel.sides.a.team[1].mhp, "without start health: full")
        -- the session only passes start health it was given (DuelPick sets it for NPC duels only)
        local session = addon.DuelSession.New({ id = "x", seats = { a = { Prompt = function() end }, b = { Prompt = function() end } },
            phase = "picking", environment = { now = function() return 1000 end, onChange = function() end } })
        session.startHealth = { a = shares }
        session:Submit("a", { k = "team", f = team }); session:Submit("b", { k = "team", f = enemy })
        harness.equal(session.state.sides.a.team[1].hp, first.hp)
    end,

    ["wounds: after the duel each fighter keeps its share; a missing uid is skipped (RF2)"] = function(harness)
        local addon, uids = withCompanions(harness, 3)
        local Wounds = addon.Wounds
        local duelists = { { hp = 30, mhp = 120 }, { hp = 0, mhp = 100 }, { hp = 100, mhp = 100 } }
        addon.AzeCaught.State().roster[uids[3]] = nil   -- released during the fight
        harness.equal(Wounds.AfterDuel(uids, duelists), 2)
        harness.equal(Wounds.Pct(addon.AzeCaught.Companion(uids[1])), 25)
        harness.equal(Wounds.IsFainted(addon.AzeCaught.Companion(uids[2])), true)
        harness.equal(Wounds.AfterDuel(nil, duelists), 0)
        harness.equal(Wounds.AfterDuel({ "u999" }, { { hp = 1, mhp = 1000 } }), 0)
        local companion = addon.AzeCaught.Companion(uids[1])
        Wounds.AfterDuel({ uids[1] }, { { hp = 1, mhp = 100000 } })
        harness.equal(Wounds.IsFainted(companion), false, "1 hp left is not fainted")
        harness.equal(Wounds.StartHealth(Wounds.Pct(companion), 100000) >= 1, true)
    end,

    ["wounds: heal, revive, heal all (most wounded first), summary"] = function(harness)
        local addon, uids = withCompanions(harness, 3)
        local Wounds, Companion = addon.Wounds, addon.AzeCaught.Companion
        Wounds.Set(Companion(uids[1]), 50); Wounds.Set(Companion(uids[2]), 0)
        harness.equal(Wounds.Heal(Companion(uids[1]), 35), 35)
        harness.equal(Wounds.Heal(Companion(uids[1]), 35), 15, "capped at full")
        harness.equal(Wounds.Heal(Companion(uids[2]), 35), 0, "a fainted companion needs reviving")
        harness.equal(Wounds.Heal(Companion(uids[3]), 35), 0, "already full")
        harness.equal(Wounds.Revive(Companion(uids[3]), 25), false)
        local summary = Wounds.Summary(addon.AzeCaught.Roster())
        harness.equal(summary.fainted, 1); harness.equal(summary.ready, 2); harness.equal(summary.wounded, 1)
        harness.equal(Wounds.Revive(Companion(uids[2]), 25), true); harness.equal(Wounds.Pct(Companion(uids[2])), 25)
        Wounds.Set(Companion(uids[1]), 70); Wounds.Set(Companion(uids[2]), 0)
        local healed = Wounds.HealAll(addon.AzeCaught.Roster())
        harness.equal(#healed, 2); harness.equal(healed[1].pct, 0, "fainted first"); harness.equal(healed[2].pct, 70)
        harness.equal(Wounds.Summary(addon.AzeCaught.Roster()).wounded, 0)
    end,

    ["wounds: stored through a reload; broken values dropped"] = function(harness)
        local addon, uids = withCompanions(harness, 2)
        local Wounds = addon.Wounds
        Wounds.Set(addon.AzeCaught.Companion(uids[1]), 33.333)
        local second = addon.AzeCaught.Companion(uids[2])
        second.hpPct, second.hpAt = 0 / 0, -5
        local character = addon.Store.Character()
        character.caught = addon.Utility.DeepCopy(character.caught)
        addon.AzeCaught.SanitizePersisted(character, ME)
        local roster = character.caught.roster
        harness.equal(roster[uids[1]].hpPct, 33.333)
        harness.equal(roster[uids[2]].hpPct, nil, "a broken share is full again")
        harness.equal(roster[uids[2]].hpAt, nil)
    end,

    ["wounds: the view model: hidden at full, colours, the tooltip line, the bar markup"] = function(harness)
        local addon, uids = withCompanions(harness, 1)
        local Model, Wounds, companion = addon.Model, addon.Wounds, addon.AzeCaught.Companion(uids[1])
        local view = Model.HealthView(companion)
        harness.equal(view.shown, false); harness.equal(view.state, "full")
        Wounds.Set(companion, 64)
        view = Model.HealthView(companion)
        harness.equal(view.shown, true); harness.equal(view.valueText, "64%"); harness.equal(view.color, Model.HEALTH_COLOR.good)
        harness.equal(view.line, "Health 64% · +25%/h")
        companion.energy = 1
        harness.equal(Model.HealthView(companion).line, "Health 64% · paused: a need is low")
        companion.energy = 100
        Wounds.Set(companion, 30); harness.equal(Model.HealthView(companion).color, Model.HEALTH_COLOR.good, "green at any share")
        Wounds.Set(companion, 10); harness.equal(Model.HealthView(companion).color, Model.HEALTH_COLOR.good)
        Wounds.Set(companion, 0.2); harness.equal(Model.HealthView(companion).valueText, "1%", "a sliver shows as 1%")
        Wounds.Set(companion, 99.8); harness.equal(Model.HealthView(companion).valueText, "99%", "never 100% while wounded")
        Wounds.Set(companion, 0)
        view = Model.HealthView(companion)
        harness.equal(view.state, "fainted"); harness.equal(view.line, "Fainted: heal it at an innkeeper")
        harness.equal(view.color, Model.HEALTH_COLOR.fainted)
        Wounds.Set(companion, 50)
        local markup = Model.HealthBarMarkup(Model.HealthView(companion), 100, 6)
        harness.equal(select(2, markup:gsub(":6:50:0:0:", "")), 2, "half filled, half dark: " .. markup)
    end,

    ["wounds: fainted refusals at the NPC duel icon and the start"] = function(harness)
        local addon = withCompanions(harness, 1)
        local NpcDuels = addon.NpcDuels
        local npc = { npc = 6740, name = "x", level = 30, map = 1 }
        harness.equal(NpcDuels.Refusal(npc, { fighters = 2, ready = 0 }), "fainted")
        harness.equal(NpcDuels.Refusal(npc, { fighters = 2, ready = 1 }), nil)
        harness.equal(NpcDuels.Refusal(npc, { fighters = 0, ready = 0 }), "companion", "no companion says so first")
        local facts = { npc = 6740, shown = true, hostile = false, inRange = true, fighters = 2, ready = 0 }
        local status, reason = NpcDuels.CanChallenge(facts)
        harness.equal(status, "grey"); harness.equal(reason, "fainted")
        facts.ready = nil
        harness.equal((NpcDuels.CanChallenge(facts)), "ready", "unknown readiness: as before")
    end,
}
