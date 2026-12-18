-- QuestProgress: quest progress set by hand (wins while the game's answer stays, ends when it changes), its stored shape
-- and caps; the quest line view's states, counts and map pins (places, the next place of a quest, a moved NPC), and
-- picking the world map of a zone by its name.
local BIG = 1700000000
local ME, OTHER = "Me-Realm", "Other-Realm"

local function fresh(harness)
    local addon = harness.addon({ now = BIG })
    addon.QuestLineDataset = {
        version = 1,
        lines = { { key = "sample_line", title = { enUS = "Sample line" }, parts = { { steps = {
            { quests = { { id = 20 } } }, { quests = { { id = 30 } } }, { quests = { { id = 31 } } } } } } } },
        quests = {
            [20] = { zone = 139, giver = { npc = 2, zone = 1537, x = 40, y = 50 }, ender = { npc = 3, zone = 2017, x = 60, y = 70 } },
            [30] = { giver = { item = 9200 }, ender = { npc = 4, zone = 1537 } },
            [31] = { zone = 1537, giver = { npc = 5, zone = 1537, x = 10, y = 20 } },
        },
        sources = {},
    }
    return addon
end

local ZONES = { [1537] = "Ironforge", [139] = "Eastern Plaguelands", [2017] = "Stratholme" }

---@param states table<integer, string>
local function lookups(states)
    return { questName = function() return nil end, questState = function(questID) return states[questID] end,
        areaName = function(areaID) return ZONES[areaID] end, creatureName = function() return nil end,
        itemName = function() return nil end, held = function() return 0 end }
end

local function build(addon, states)
    local view = addon.QuestLineView.Build("sample_line", { class = "MAGE", side = "A", me = ME }, lookups(states), {})
    local quests, places = {}, {}
    for _, row in ipairs(view.rows) do
        if row.kind == "quest" then quests[row.questID] = row end
        if row.kind == "place" then places[row.questID .. ":" .. row.role] = row end
    end
    return view, quests, places
end

return {
    ["quest progress: a tick by hand wins while the game says the same, and ends when the game changes"] = function(harness)
        local addon = fresh(harness)
        local QuestProgress = addon.QuestProgress
        local state = QuestProgress.Effective(20, "open", ME)
        harness.equal(state.state, "open"); harness.equal(state.manual, false)
        harness.equal(QuestProgress.Set(20, true, "open", ME, BIG), true, "done by hand while the game says open")
        state = QuestProgress.Effective(20, "open", ME)
        harness.equal(state.state, "done"); harness.equal(state.manual, true); harness.equal(state.game, "open")
        harness.equal(QuestProgress.Effective(20, "log", ME).state, "done", "picked up again: the game still says not done")
        harness.equal(QuestProgress.Effective(20, nil, ME).state, "done", "an unknown game answer keeps it")
        harness.equal(QuestProgress.Effective(20, "open", OTHER).state, "open", "another character is not touched")
        harness.equal(QuestProgress.Effective(20, "done", ME).manual, false, "the game says done now: the tick ends")
        harness.equal(addon.Store.db.qdone[ME][20], nil, "and is gone")
        harness.equal(QuestProgress.Effective(20, "open", ME).state, "open", "the game decides again")
    end,

    ["quest progress: not done by hand over the game's done; a click that matches the game stores nothing"] = function(harness)
        local addon = fresh(harness)
        local QuestProgress = addon.QuestProgress
        harness.equal(QuestProgress.Set(31, false, "done", ME, BIG), true)
        local state = QuestProgress.Effective(31, "done", ME)
        harness.equal(state.state, "open"); harness.equal(state.manual, true); harness.equal(state.game, "done")
        harness.equal(QuestProgress.Set(31, true, "done", ME, BIG + 1), false, "back to the game's answer: the override goes")
        harness.equal(addon.Store.db.qdone[ME][31], nil)
        harness.equal(QuestProgress.Set(20, false, "log", ME, BIG), false, "not done while the game says not done: nothing stored")
        harness.equal(addon.Store.db.qdone[ME][20], nil)
        harness.equal(QuestProgress.Set(20, true, "open", nil, BIG), false, "no character: nothing stored")
        harness.equal(QuestProgress.Set("x", true, "open", ME, BIG), false, "not a quest id")
    end,

    ["quest progress: broken saved data is repaired, each character is capped, schema 13 gets qdone"] = function(harness)
        local addon = fresh(harness)
        local QuestProgress = addon.QuestProgress
        local saved = { qdone = {
            [ME] = { [20] = { d = true, g = false, t = BIG }, [21] = { d = true, g = true }, [22] = "junk", [-1] = { d = true, g = false },
                [23] = { d = "yes", g = false } },
            [5] = { [20] = { d = true, g = false } },
            [OTHER] = "junk",
        } }
        harness.equal(QuestProgress.SanitizePersisted(saved), 6)
        harness.truthy(saved.qdone[ME][20]); harness.equal(saved.qdone[ME][21], nil, "an override equal to the game is dropped")
        harness.equal(saved.qdone[5], nil); harness.equal(saved.qdone[OTHER], nil)
        harness.equal(QuestProgress.SanitizePersisted({ qdone = "junk" }), 0)
        addon.Store.db.qdone = saved.qdone
        local maximum = QuestProgress.MAXIMUM_PER_CHARACTER
        for questID = 1000, 1000 + maximum do QuestProgress.Set(questID, true, "open", ME, BIG + questID) end
        harness.equal(addon.Utility.Count(addon.Store.db.qdone[ME]), maximum)
        harness.equal(addon.Store.db.qdone[ME][20], nil, "the oldest goes first")
        local migrated, status = addon.Store.Migrate({ schema = 13, chars = {}, orders = {} })
        harness.equal(status, "migrated"); harness.equal(migrated.schema, addon.Store.SCHEMA)
        harness.equal(type(migrated.qdone), "table")
    end,

    ["quest progress view: a tick by hand counts in the popup and the Quests tab"] = function(harness)
        local addon = fresh(harness)
        local states = { [20] = "open", [30] = "done", [31] = "log" }
        local view, quests = build(addon, states)
        harness.equal(view.done, 1)
        addon.QuestProgress.Set(20, true, "open", ME, BIG)
        addon.QuestProgress.Set(30, false, "done", ME, BIG)
        view, quests = build(addon, states)
        harness.equal(view.done, 1, "one more and one less")
        harness.equal(quests[20].state, "done"); harness.equal(quests[20].manual, true); harness.equal(quests[20].gameState, "open")
        harness.equal(quests[20].open, false, "done by hand starts closed")
        harness.equal(quests[30].state, "open"); harness.equal(quests[30].manual, true)
        harness.equal(quests[31].manual, false)
        local rows = addon.QuestLineView.LineRows({ class = "MAGE", side = "A", me = ME }, "", lookups(states))
        harness.equal(rows[1].done, 1)
        rows = addon.QuestLineView.LineRows({ class = "MAGE", side = "A", me = OTHER }, "", lookups(states))
        harness.equal(rows[1].done, 1, "another character: only the game's answer")
        harness.equal(addon.QuestLineView.LineRows({ class = "MAGE", side = "A", me = OTHER }, "",
            lookups({ [20] = "done", [30] = "done", [31] = "done" }))[1].done, 3)
    end,

    ["quest progress view: places carry their map pin, the quest row the next place to go"] = function(harness)
        local addon = fresh(harness)
        local _, quests, places = build(addon, { [20] = "open", [30] = "log", [31] = "log" })
        local giver = places["20:giver"].pin
        harness.equal(giver.area, 1537); harness.equal(giver.x, 40); harness.equal(giver.y, 50); harness.equal(giver.map, nil)
        harness.equal(giver.text, "Ironforge (40.0, 50.0)")
        harness.equal(places["20:ender"].pin.area, 2017)
        harness.equal(quests[20].pin, giver, "not taken yet: go to the giver"); harness.equal(quests[20].pinRole, "giver")
        harness.equal(places["30:giver"].pin, nil, "starts from an item: no pin")
        harness.equal(places["30:ender"].pin, nil, "no position in the data: no pin")
        harness.equal(quests[30].pin, nil); harness.equal(quests[30].pinRole, "ender")
        harness.equal(quests[31].pin, places["31:giver"].pin, "no ender in the data: turned in where it starts")
        _, quests = build(addon, { [20] = "log" })
        harness.equal(quests[20].pin.area, 2017, "in the log: go to the ender")
        _, quests = build(addon, { [20] = "done" })
        harness.equal(quests[20].pin, nil, "done: nowhere to go")
    end,

    ["quest progress view: a place the game showed elsewhere pins where the game showed it"] = function(harness)
        local addon = fresh(harness)
        addon.Store.db.qseen = {
            [20] = { t = BIG, giver = { npc = 2, map = 1455, zone = "Ironforge", x = 70, y = 80, t = BIG } },
            [31] = { t = BIG, giver = { npc = 5, map = 1455, zone = "Ironforge", x = 11, y = 21, t = BIG } },
        }
        local _, _, places = build(addon, { [20] = "open", [31] = "open" })
        local pin = places["20:giver"].pin
        harness.equal(pin.map, 1455); harness.equal(pin.x, 70); harness.equal(pin.y, 80); harness.equal(pin.area, nil)
        pin = places["31:giver"].pin
        harness.equal(pin.area, 1537, "within the tolerance: the data's place"); harness.equal(pin.x, 10)
    end,

    ["quest progress view: the world map of a zone is picked by name, a zone map first"] = function(harness)
        local QuestLineView = fresh(harness).QuestLineView
        local maps = { { mapID = 1, name = "Kalimdor", mapType = 2 }, { mapID = 20, name = "Ironforge", mapType = 4 },
            { mapID = 1455, name = "Ironforge", mapType = 3 }, { mapID = 1400, name = "Ironforge", mapType = 3 },
            { mapID = 9, name = "Stratholme" } }
        harness.equal(QuestLineView.PickMap("Ironforge", maps), 1400, "a zone map, the lowest id")
        harness.equal(QuestLineView.PickMap("Stratholme", maps), 9, "a map without a type still counts")
        harness.equal(QuestLineView.PickMap("Nowhere", maps), nil)
        harness.equal(QuestLineView.PickMap(nil, maps), nil)
        harness.equal(QuestLineView.PickMap("Ironforge", nil), nil)
    end,
}
