-- Several active companions: the active list and the shown one, the limit, the move from one active companion, every
-- active one living on its own, care and training per companion, the guild record's strongest companion.
local NOW = 1794873600
local ME = "Me-R"

local function fresh(harness)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = ME
    addon.AzeCaught.throws, addon.AzeCaught.rolled, addon.AzeCaught.thrown, addon.AzeCaught.lastThrowAt = {}, {}, {}, nil
    addon.AzeCaught.again, addon.AzeCaught.forceNextCatch = {}, false
    addon.AzeCaught.State().firstCatchDone = true
    return addon
end

-- catches NPC `npc` once through the real throw and roll
local function catch(addon, npc, serial)
    local AzeCaught = addon.AzeCaught
    local guid = ("Creature-0-1-2-3-%d-%08X"):format(npc, serial)
    AzeCaught.lastThrowAt = nil
    assert(AzeCaught.Throw({ guid = guid, health = 0.1, name = "Npc" .. npc, level = 10 }, 10, serial * 10, NOW))
    AzeCaught.forceNextCatch = true
    local result = assert(AzeCaught.OnDeath(guid, ME, serial * 10 + 1, NOW, function() return 0.99 end))
    assert(result.caught, "caught")
    return result
end

-- `count` companions of different NPCs, the first one active (the others are put into the box: a catch joins the
-- party while it has room); returns them in catch order
local function roster(addon, count)
    for index = 1, count do catch(addon, 100 + index, index) end
    local list = {}
    for index = 1, count do
        for _, companion in pairs(addon.AzeCaught.State().roster) do
            if companion.npc == 100 + index then list[index] = companion end
        end
    end
    for index = 2, count do
        if addon.AzeCaught.IsActive(list[index].uid) then assert(addon.AzeCaught.MoveToBox(list[index].uid, NOW)) end
    end
    return list
end

local function uids(list)
    local out = {}
    for index, companion in ipairs(list) do out[index] = companion.uid end
    return table.concat(out, ",")
end

local function run(AzeCaught, seconds)
    local dead = {}
    for _ = 1, seconds do
        for _, companion in ipairs(AzeCaught.Tick(1, NOW).dead) do dead[#dead + 1] = companion end
    end
    return dead
end

local function reload(harness, addon)
    local loaded = harness.load(harness.addon({ now = NOW }), { schema = 3, games = {}, me = ME, caught = addon.AzeCaught.State() })
    return loaded.caught
end

return {
    ["multi: activate adds, shows the new one and keeps activation order; rest takes one out"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        local list = roster(addon, 3)
        harness.equal(uids(AzeCaught.ActiveList()), list[1].uid, "the first catch is active alone")
        harness.truthy(AzeCaught.Activate(list[3].uid, NOW))
        harness.truthy(AzeCaught.Activate(list[2].uid, NOW))
        harness.equal(uids(AzeCaught.ActiveList()), list[1].uid .. "," .. list[3].uid .. "," .. list[2].uid, "activation order")
        harness.truthy(AzeCaught.Shown() == list[2], "the newly activated one is shown")
        harness.truthy(AzeCaught.Active() == AzeCaught.Shown(), "Active is the shown one")
        harness.equal(select(2, AzeCaught.Activate(list[2].uid, NOW)), "same")
        harness.truthy(AzeCaught.Roster()[1] == list[1] and AzeCaught.Roster()[3] == list[2], "the roster lists the active ones first, in order")
        harness.truthy(AzeCaught.Rest(list[3].uid, NOW))
        harness.equal(uids(AzeCaught.ActiveList()), list[1].uid .. "," .. list[2].uid)
        harness.truthy(AzeCaught.Shown() == list[2], "resting another keeps the shown one")
        harness.equal(select(2, AzeCaught.Rest(list[3].uid, NOW)), "resting")
        harness.truthy(list[3].restAt ~= nil, "the rested one is frozen")
    end,

    ["multi: at the limit Activate is refused and nothing is swapped; Select makes one the only active"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        local list = roster(addon, AzeCaught.MAXIMUM_ACTIVE + 1)
        for index = 2, AzeCaught.MAXIMUM_ACTIVE do assert(AzeCaught.Activate(list[index].uid, NOW)) end
        harness.equal(#AzeCaught.ActiveList(), AzeCaught.MAXIMUM_ACTIVE)
        local before = uids(AzeCaught.ActiveList())
        harness.equal(select(2, AzeCaught.Activate(list[#list].uid, NOW)), "full")
        harness.equal(uids(AzeCaught.ActiveList()), before, "nothing swapped")
        harness.truthy(AzeCaught.Select(list[#list].uid, NOW))
        harness.equal(uids(AzeCaught.ActiveList()), list[#list].uid, "Select: the only active one")
        harness.equal(select(2, AzeCaught.Select(list[#list].uid, NOW)), "same")
        for index = 1, AzeCaught.MAXIMUM_ACTIVE do harness.truthy(list[index].restAt ~= nil, "the others rest") end
    end,

    ["multi: the carousel wraps; SetShown refuses a resting companion; the mirror follows the shown one"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        local list = roster(addon, 4)
        assert(AzeCaught.Activate(list[2].uid, NOW)); assert(AzeCaught.Activate(list[3].uid, NOW))
        harness.truthy(AzeCaught.CycleShown(1) == list[1], "next from the last wraps to the first")
        harness.truthy(AzeCaught.CycleShown(-1) == list[3], "previous from the first wraps to the last")
        harness.truthy(AzeCaught.SetShown(list[2].uid))
        harness.equal(AzeCaught.SetShown(list[4].uid), false, "a resting companion cannot be shown")
        local caught = AzeCaught.State()
        harness.equal(caught.activeID, list[2].uid); harness.truthy(caught.active == list[2], "the old fields name the shown one")
    end,

    ["multi: one activeID from older data loads as a list of one; damaged lists are cleaned"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        local list = roster(addon, 3)
        local caught = AzeCaught.State()
        caught.activeIDs, caught.shownID = nil, nil
        local loaded = reload(harness, addon)
        harness.equal(#loaded.activeIDs, 1); harness.equal(loaded.activeIDs[1], list[1].uid); harness.equal(loaded.shownID, list[1].uid)
        caught.activeIDs = { list[2].uid, 7, "u999", list[2].uid, list[3].uid, list[1].uid, "x", list[1].uid, list[3].uid }
        caught.shownID, caught.activeID = "u999", list[2].uid
        loaded = reload(harness, addon)
        harness.equal(table.concat(loaded.activeIDs, ","), list[2].uid .. "," .. list[3].uid .. "," .. list[1].uid,
            "non-strings, unknown uids and duplicates are dropped")
        harness.equal(loaded.shownID, list[2].uid, "an unknown shown id falls back to the first")
        caught.activeIDs = {}
        for index = 1, 3 do caught.activeIDs[index] = list[index].uid end
        for index = 4, 10 do caught.activeIDs[index] = list[1].uid end
        caught.activeIDs = "garbage"
        caught.activeID = list[3].uid
        loaded = reload(harness, addon)
        harness.equal(table.concat(loaded.activeIDs, ","), list[3].uid, "a broken list starts again from activeID")
    end,

    ["multi: more than MAXIMUM_ACTIVE saved uids keep the first ones; an older version's switch leads the list"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        local list = roster(addon, AzeCaught.MAXIMUM_ACTIVE + 2)
        local caught = AzeCaught.State()
        caught.activeIDs = {}
        for index = 1, #list - 1 do caught.activeIDs[index] = list[index].uid end
        caught.shownID, caught.activeID = list[1].uid, list[1].uid
        local loaded = reload(harness, addon)
        harness.equal(#loaded.activeIDs, AzeCaught.MAXIMUM_ACTIVE)
        harness.equal(loaded.activeIDs[AzeCaught.MAXIMUM_ACTIVE], list[AzeCaught.MAXIMUM_ACTIVE].uid)
        -- a 1.5 client switched to the last companion: it only wrote activeID
        caught.activeIDs = { list[1].uid, list[2].uid }
        caught.shownID, caught.activeID = list[1].uid, list[#list].uid
        loaded = reload(harness, addon)
        harness.equal(loaded.activeIDs[1], list[#list].uid); harness.equal(loaded.shownID, list[#list].uid)
        harness.truthy(loaded.active == loaded.roster[list[#list].uid], "the mirror is the roster entry")
    end,

    ["multi: every active companion decays at the same speed; a resting one stays frozen"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        local list = roster(addon, 3)
        assert(AzeCaught.Activate(list[2].uid, NOW))
        run(AzeCaught, 600)
        harness.truthy(list[1].thirst < 100, "the first decays")
        harness.equal(list[1].thirst, list[2].thirst, "the same speed for both (same NPC profile kind)")
        harness.equal(list[3].thirst, 100, "the resting one is frozen")
        local single = fresh(harness)
        local alone = roster(single, 1)
        run(single.AzeCaught, 600)
        harness.equal(alone[1].thirst, list[1].thirst, "as fast as a single companion")
    end,

    ["multi: one death removes only that companion; the shown one dying shows the next"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        local list = roster(addon, 3)
        assert(AzeCaught.Activate(list[2].uid, NOW)); assert(AzeCaught.Activate(list[3].uid, NOW))
        assert(AzeCaught.SetShown(list[2].uid))
        list[2].hunger, list[2].starve = 0, AzeCaught.STARVE_TIME - 1
        list[1].hunger = 50
        local dead = run(AzeCaught, 2)
        harness.equal(#dead, 1); harness.truthy(dead[1] == list[2], "the starved one died")
        harness.equal(AzeCaught.Companion(list[2].uid), nil, "it left the roster")
        harness.equal(uids(AzeCaught.ActiveList()), list[1].uid .. "," .. list[3].uid, "the others stay active")
        harness.truthy(AzeCaught.Shown() == list[3], "its neighbour is shown")
        harness.equal(AzeCaught.State().activeID, list[3].uid)
        list[1].thirst, list[1].starve = 0, AzeCaught.STARVE_TIME - 1
        list[3].thirst, list[3].starve = 0, AzeCaught.STARVE_TIME - 1
        dead = run(AzeCaught, 2)
        harness.equal(#dead, 2, "two deaths in one tick are both reported")
        harness.equal(AzeCaught.Shown(), nil); harness.equal(#AzeCaught.ActiveList(), 0)
        harness.equal(AzeCaught.State().active, nil)
    end,

    ["multi: offline time across a reload ticks every companion once"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        local list = roster(addon, 3)
        assert(AzeCaught.Activate(list[2].uid, NOW)); assert(AzeCaught.Activate(list[3].uid, NOW))
        local before = list[1].thirst
        local result = AzeCaught.Tick(5, NOW)
        harness.equal(result.changed ~= nil, true)
        local step = before - list[1].thirst
        harness.truthy(step > 0)
        harness.equal(before - list[2].thirst, step, "the second once"); harness.equal(before - list[3].thirst, step, "the shown one once")
    end,

    ["multi: the weekly peak and the guild record use the strongest active companion"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        local list = roster(addon, 3)
        assert(AzeCaught.Activate(list[2].uid, NOW)); assert(AzeCaught.Activate(list[3].uid, NOW))
        list[2].hearts = 40
        AzeCaught.Tick(1, NOW)
        local periodKey = addon.Games.PeriodKey(NOW)
        harness.equal(AzeCaught.State().peaks[periodKey], AzeCaught.CompanionLevel(list[2]), "the highest, not the sum")
        harness.truthy(AzeCaught.Shown() == list[3])
        harness.equal(AzeCaught.BuildSection().c.npc, list[2].npc, "c is the strongest, not the shown one")
        list[3].hearts = 40
        harness.equal(AzeCaught.BuildSection().c.npc, list[2].npc, "a tie goes to the earlier activated")
        assert(AzeCaught.Rest(list[2].uid, NOW))
        harness.equal(AzeCaught.BuildSection().c.npc, list[3].npc, "the strongest rests: the next one")
        assert(AzeCaught.Rest(list[3].uid, NOW)); assert(AzeCaught.Rest(list[1].uid, NOW))
        harness.equal(AzeCaught.BuildSection().c, nil, "none active: no c")
    end,

    ["multi: care and care items act on the named companion only"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        local list = roster(addon, 3)
        assert(AzeCaught.Activate(list[2].uid, NOW))
        addon.Wallet.Earn(ME, 100000, "dev", NOW, "test")
        list[1].hunger, list[2].hunger, list[3].hunger = 40, 40, 40
        harness.truthy(AzeCaught.Care("feed", ME, NOW, list[1].uid))
        harness.equal(list[1].hunger, 100); harness.equal(list[2].hunger, 40, "the shown one is untouched")
        harness.truthy(AzeCaught.Care("feed", ME, NOW))
        harness.equal(list[2].hunger, 100, "no uid: the shown one")
        harness.equal(select(2, AzeCaught.Care("feed", ME, NOW, list[3].uid)), "none", "a resting companion is not cared for")
        harness.equal(select(2, AzeCaught.CareAvailability("feed", ME, list[3].uid)), "none")
        list[1].thirst, list[2].thirst = 30, 30
        harness.truthy(AzeCaught.CareItem({ "thirst" }, NOW, list[1].uid))
        harness.equal(list[1].thirst, 100); harness.equal(list[2].thirst, 30)
    end,

    ["multi: every active companion trains on its own; resting one cancels only its session"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught, Arena = addon.AzeCaught, addon.Arena
        local list = roster(addon, 3)
        assert(AzeCaught.Activate(list[2].uid, NOW))
        addon.Wallet.Earn(ME, 1000000, "dev", NOW, "test")
        assert(Arena.Train(ME, "atk", NOW, list[1].uid))
        assert(Arena.Train(ME, "def", NOW, list[2].uid))
        harness.equal(select(2, Arena.Train(ME, "spd", NOW, list[1].uid)), "busy", "one session per companion")
        harness.equal(Arena.TrainingOf(list[1].uid).stat, "atk"); harness.equal(Arena.TrainingOf(list[2].uid).stat, "def")
        harness.equal(Arena.State().training.uid, list[2].uid, "the mirror is the shown one's session")
        assert(AzeCaught.Activate(list[3].uid, NOW))
        harness.truthy(Arena.TrainingOf(list[1].uid) and Arena.TrainingOf(list[2].uid), "activating another touches no session")
        harness.equal(Arena.State().training, nil, "the shown one (new) has none")
        local _, _, cancelled = AzeCaught.Rest(list[2].uid, NOW)
        harness.truthy(cancelled, "its session stopped")
        harness.equal(Arena.TrainingOf(list[2].uid), nil)
        harness.truthy(Arena.TrainingOf(list[1].uid), "the other keeps training")
        assert(Arena.Train(ME, "vit", NOW, list[3].uid))
        harness.equal(#Arena.FinishTrainings(), 0, "not yet")
        AzeCaught.State().activeSeconds = AzeCaught.State().activeSeconds + Arena.TRAIN_SECONDS
        local finished = Arena.FinishTrainings()
        harness.equal(#finished, 2, "two sessions finishing together are both paid")
        harness.equal(Arena.Progress(list[1]).tr.atk, 1); harness.equal(Arena.Progress(list[3]).tr.vit, 1)
        harness.equal(#Arena.FinishTrainings(), 0, "each once")
    end,

    ["multi: an old single training moves over; damaged sessions are dropped"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught, Arena = addon.AzeCaught, addon.Arena
        local list = roster(addon, 2)
        local state = Arena.State()
        state.trainings = nil
        state.training = { stat = "def", uid = list[1].uid, done = 50 }
        local loaded = reload(harness, addon)
        harness.equal(loaded.arena.trainings[list[1].uid].stat, "def", "the old session moved")
        harness.equal(loaded.arena.training.uid, list[1].uid, "and stays as the mirror")
        state = Arena.State()
        state.trainings = { [list[1].uid] = { stat = "nope", done = 5 }, u999 = { stat = "atk", done = 5 },
            [list[2].uid] = { stat = "atk", done = 0 / 0 }, [7] = { stat = "atk", done = 5 } }
        state.training = nil
        loaded = reload(harness, addon)
        harness.equal(next(loaded.arena.trainings), nil, "bad stat, unknown uid, NaN and a non-string key are dropped")
        harness.equal(loaded.arena.training, nil)
    end,

    ["multi: a new catch joins the party while it has room, else it goes into the box"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        local first = catch(addon, 4711, 1)
        harness.truthy(first.companion, "none active: the catch is active")
        local second = catch(addon, 555, 2)
        harness.truthy(second.companion and not second.boxed, "room: the catch joins the party")
        harness.equal(#AzeCaught.ActiveList(), 2)
        harness.equal(AzeCaught.Shown().npc, 4711, "the shown one stays")
        for index = 3, AzeCaught.MAXIMUM_ACTIVE do catch(addon, 600 + index, index) end
        harness.equal(#AzeCaught.Party(), AzeCaught.MAXIMUM_ACTIVE)
        local seventh = catch(addon, 700, 7)
        harness.truthy(seventh.boxed and not seventh.companion, "a full party: the catch goes into the box")
        harness.truthy(AzeCaught.IsBoxed(seventh.uid) and AzeCaught.Companion(seventh.uid).restAt ~= nil, "frozen in the box")
        harness.equal(#AzeCaught.Party(), AzeCaught.MAXIMUM_ACTIVE)
    end,
}
