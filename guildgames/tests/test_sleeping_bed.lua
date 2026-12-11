-- The Sleeping Bed trinket: a companion whose energy turns critical goes to sleep on its own, once per critical
-- stretch, never during a training or a duel, each active companion on its own; the trinket slot in saved data.
local NOW = 1794873600
local ME = "Me-R"

local function fresh(harness, coins)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = ME
    addon.AzeCaught.throws, addon.AzeCaught.rolled, addon.AzeCaught.thrown, addon.AzeCaught.lastThrowAt = {}, {}, {}, nil
    addon.AzeCaught.again, addon.AzeCaught.forceNextCatch = {}, false
    addon.AzeCaught.State().firstCatchDone = true
    if coins then addon.Wallet.Earn(ME, coins * 10000, "dev", NOW) end
    return addon
end

-- catches NPC `npc` once through the real throw and roll
local function catch(addon, npc, serial)
    local AzeCaught = addon.AzeCaught
    local guid = ("Creature-0-1-2-3-%d-%08X"):format(npc, serial)
    AzeCaught.lastThrowAt = nil
    assert(AzeCaught.Throw({ guid = guid, health = 0.1, name = "Npc" .. npc, level = 10 }, 10, serial * 10, NOW))
    AzeCaught.forceNextCatch = true
    assert(AzeCaught.OnDeath(guid, ME, serial * 10 + 1, NOW, function() return 0.99 end).caught, "caught")
end

-- `count` active companions of different NPCs, in catch order
local function team(addon, count)
    local AzeCaught = addon.AzeCaught
    for index = 1, count do catch(addon, 100 + index, index) end
    local list = {}
    for index = 1, count do
        for _, companion in pairs(AzeCaught.State().roster) do
            if companion.npc == 100 + index then list[index] = companion end
        end
        if not AzeCaught.IsActive(list[index].uid) then assert(AzeCaught.Activate(list[index].uid, NOW)) end
    end
    return list
end

local function wearBed(addon)
    addon.Items.Inventory().sleepingBed = 1
    assert(addon.Items.Use("sleepingBed", { myName = ME, now = NOW }))
end

return {
    ["sleeping bed: worn, a companion whose energy turns critical sleeps, free and without hearts or streaks"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught, Items = addon.AzeCaught, addon.Items
        local companion = team(addon, 1)[1]
        companion.energy = 5
        harness.equal(#AzeCaught.Tick(1, NOW).autoSlept, 0, "no bed: nothing happens")
        harness.equal(companion.asleep, nil)
        wearBed(addon)
        harness.equal(Items.Count("sleepingBed"), 1, "wearing does not use it up")
        harness.equal(Items.Worn().id, "sleepingBed")
        local hearts, streak, balance = companion.hearts, companion.careStreak, addon.Wallet.Balance(ME)
        local result = AzeCaught.Tick(1, NOW)
        harness.equal(#result.autoSlept, 1); harness.equal(result.autoSlept[1], companion)
        harness.truthy(result.changed, "the panel and the record refresh")
        harness.equal(companion.asleep, AzeCaught.SLEEP_DURATION)
        harness.equal(companion.hearts, hearts, "no hearts"); harness.equal(companion.careStreak, streak, "no streak")
        harness.equal(addon.Wallet.Balance(ME), balance, "free")
        harness.equal(#AzeCaught.Tick(1, NOW).autoSlept, 0, "already asleep")
        -- an empty energy bar (a long stretch without play) is caught the same way
        local other = fresh(harness)
        local lone = team(other, 1)[1]
        wearBed(other)
        lone.energy = 0
        harness.equal(#other.AzeCaught.Tick(1, NOW).autoSlept, 1, "empty energy")
    end,

    ["sleeping bed: a woken companion stays awake until its energy left critical and fell back in"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        local companion = team(addon, 1)[1]
        wearBed(addon)
        companion.energy = 5
        AzeCaught.Tick(1, NOW)
        harness.truthy(companion.asleep)
        assert(AzeCaught.Care("wake", ME, NOW, companion.uid))
        for _ = 1, 10 do harness.equal(#AzeCaught.Tick(1, NOW).autoSlept, 0, "not put back to sleep") end
        harness.equal(companion.asleep, nil)
        -- rested above critical, then critical again: the bed acts again
        companion.energy = 90
        AzeCaught.Tick(1, NOW)
        harness.equal(companion.bedDone, nil)
        companion.energy = 5
        harness.equal(#AzeCaught.Tick(1, NOW).autoSlept, 1)
        -- a reload keeps the mark (a woken companion stays awake after /reload)
        local uid = companion.uid
        local loaded = harness.load(harness.addon({ now = NOW }), { schema = 3, games = {}, me = ME, caught = AzeCaught.State() })
        harness.equal(loaded.caught.roster[uid].bedDone, true, "bedDone survives the sanitizer")
    end,

    ["sleeping bed: never stops a training or a duel; it waits and acts when they are over"] = function(harness)
        local addon = fresh(harness, 100)
        local AzeCaught, Arena = addon.AzeCaught, addon.Arena
        local companion = team(addon, 1)[1]
        wearBed(addon)
        assert(Arena.Train(ME, "atk", NOW, companion.uid))
        companion.energy = 5
        harness.equal(#AzeCaught.Tick(1, NOW).autoSlept, 0, "training runs")
        harness.truthy(Arena.TrainingLeft(companion.uid) > 0, "the training is not cancelled")
        harness.equal(companion.asleep, nil)
        Arena.State().trainings[companion.uid].done = AzeCaught.State().activeSeconds
        harness.equal(#AzeCaught.Tick(1, NOW, true).autoSlept, 0, "a duel runs")
        harness.equal(companion.asleep, nil)
        harness.equal(#AzeCaught.Tick(1, NOW, false).autoSlept, 1, "both over: it sleeps")
        -- read-only data: nothing
        local other = fresh(harness)
        local lone = team(other, 1)[1]
        wearBed(other)
        other.Store.db.readonly = true
        lone.energy = 5
        harness.equal(#other.AzeCaught.Tick(1, NOW).autoSlept, 0, "read-only")
    end,

    ["sleeping bed: several active companions each on their own; taking it off stops it, a sleeper sleeps on"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught, Items = addon.AzeCaught, addon.Items
        local list = team(addon, 3)
        harness.equal(#AzeCaught.ActiveList(), 3)
        wearBed(addon)
        list[1].energy, list[2].energy, list[3].energy = 5, 90, 3
        local result = AzeCaught.Tick(1, NOW)
        harness.equal(#result.autoSlept, 2)
        harness.truthy(list[1].asleep); harness.equal(list[2].asleep, nil); harness.truthy(list[3].asleep)
        assert(Items.Use("sleepingBed", { myName = ME, now = NOW }))
        harness.equal(Items.Worn(), nil, "taken off")
        harness.truthy(list[1].asleep, "sleeps on")
        list[2].energy = 5
        harness.equal(#AzeCaught.Tick(1, NOW).autoSlept, 0, "not worn: nothing")
        harness.equal(list[2].asleep, nil)
    end,

    ["sleeping bed: the trinket slot is sanitized on load (unknown, not a trinket, not owned)"] = function(harness)
        local addon = fresh(harness)
        local Items = addon.Items
        for _, case in ipairs({
            { trinket = "nope", items = { sleepingBed = 1 } },
            { trinket = "charmLuck", items = { charmLuck = 1 } },
            { trinket = "sleepingBed", items = {} },
            { trinket = 42, items = { sleepingBed = 1 } },
        }) do
            local caught = { trinket = case.trinket, items = case.items }
            harness.truthy(Items.SanitizePersisted(caught), tostring(case.trinket) .. ": repaired")
            harness.equal(caught.trinket, nil, tostring(case.trinket))
        end
        local good = { trinket = "sleepingBed", items = { sleepingBed = 1 } }
        harness.equal(Items.SanitizePersisted(good), false)
        harness.equal(good.trinket, "sleepingBed")
        harness.equal(Items.Wear("charmLuck"), false, "a charm is not a trinket")
        harness.equal(Items.Wear("sleepingBed"), false, "not owned")
    end,
}
