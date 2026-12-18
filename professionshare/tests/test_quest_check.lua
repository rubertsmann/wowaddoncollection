-- QuestCheck: what the quest screens showed for the quests of the quest lines, and how it differs from the shipped data
-- (places by zone name and distance, item counts, money, rewards as sets), plus the stored shape and its caps.
local BIG = 1700000000
local OIL, DROP, REWARD_A, REWARD_B, OTHER = 13423, 22338, 500, 501, 777

local function fresh(harness)
    local addon = harness.addon({ now = BIG })
    addon.QuestLineDataset = {
        version = 1,
        lines = { { key = "sample_line", title = { enUS = "Sample line" }, parts = { { steps = {
            { quests = { { id = 20 } } }, { quests = { { id = 30 } } }, { quests = { { id = 31 } } } } } } } },
        quests = {
            [20] = { zone = 139, giver = { npc = 2, zone = 1537, x = 40, y = 50 }, ender = { npc = 3, zone = 2017 },
                need = { { DROP, 25 }, { OIL, 1 } }, money = 400000, reward = { REWARD_A, REWARD_B } },
            [30] = { giver = { item = 9200 }, need = { { OIL, 20 } } },
            [31] = { zone = 1537 },
        },
        sources = {},
    }
    return addon
end

local ZONES = { [1537] = "Ironforge", [139] = "Eastern Plaguelands", [2017] = "Stratholme" }
local LOOKUPS = { areaName = function(areaID) return ZONES[areaID] end }

local function fieldsOf(differences)
    local fields = {}
    for _, difference in ipairs(differences) do fields[#fields + 1] = difference.field .. (difference.itemID and (":" .. difference.itemID) or "") end
    table.sort(fields)
    return table.concat(fields, ",")
end

return {
    ["quest check: only quests of the quest lines are recorded, each screen sets its own fields"] = function(harness)
        local addon = fresh(harness)
        local QuestCheck = addon.QuestCheck
        harness.equal(QuestCheck.Record({ questID = 99999, kind = "detail", who = { npc = 1 } }, BIG), false, "unknown quest")
        harness.equal(QuestCheck.Record({ questID = 20, kind = "nonsense" }, BIG), false, "unknown screen")
        harness.equal(QuestCheck.Record(nil, BIG), false)
        harness.truthy(QuestCheck.Record({ questID = 20, kind = "detail", who = { npc = 2 }, map = 1455, zone = "Ironforge",
            x = 40.5, y = 50.5, reward = { REWARD_B, REWARD_A }, choice = {} }, BIG))
        harness.truthy(QuestCheck.Record({ questID = 20, kind = "progress", who = { npc = 3 }, zone = "Stratholme",
            need = { { DROP, 25 }, { OIL, 1 } }, money = 400000 }, BIG + 10))
        local entry = QuestCheck.Seen(20)
        harness.equal(entry.giver.npc, 2); harness.equal(entry.giver.t, BIG)
        harness.equal(entry.ender.npc, 3); harness.equal(entry.ender.t, BIG + 10)
        harness.equal(#entry.need, 2); harness.equal(entry.money, 400000); harness.equal(#entry.reward, 2)
        harness.equal(entry.t, BIG + 10)
        harness.equal(#QuestCheck.Compare(20, LOOKUPS).conflicts, 0, "same data in another order: no conflict")
        harness.equal(QuestCheck.ConflictCount(20, LOOKUPS), 0)
        harness.equal(QuestCheck.ConflictCount(31, LOOKUPS), 0, "nothing seen: nothing to flag")
    end,

    ["quest check: a list the client could not read whole keeps the earlier one"] = function(harness)
        local addon = fresh(harness)
        local QuestCheck = addon.QuestCheck
        QuestCheck.Record({ questID = 20, kind = "detail", reward = { REWARD_A } }, BIG)
        QuestCheck.Record({ questID = 20, kind = "complete", reward = nil, choice = { "x" } }, BIG + 1)
        local entry = QuestCheck.Seen(20)
        harness.equal(#entry.reward, 1, "nil list: the old one stays")
        harness.equal(entry.choice, nil, "a list with garbage is not recorded")
        QuestCheck.Record({ questID = 20, kind = "progress", need = { { DROP, 0 } }, money = -5 }, BIG + 2)
        harness.equal(QuestCheck.Seen(20).need, nil, "count 0 is no need")
        harness.equal(QuestCheck.Seen(20).money, nil)
    end,

    ["quest check: giver and ender places by npc, zone name and distance"] = function(harness)
        local addon = fresh(harness)
        local QuestCheck = addon.QuestCheck
        local near = { giver = { npc = 2, zone = "Ironforge", x = 42, y = 51, t = BIG }, t = BIG }
        harness.equal(fieldsOf(QuestCheck.Compare(20, LOOKUPS, near).conflicts), "", "2.2 percent away: the same place")
        local far = { giver = { npc = 2, zone = "Ironforge", x = 50, y = 50, t = BIG }, t = BIG }
        local result = QuestCheck.Compare(20, LOOKUPS, far)
        harness.equal(fieldsOf(result.conflicts), "giver")
        harness.equal(result.conflicts[1].where, true); harness.equal(result.conflicts[1].who, false)
        local otherNpc = { giver = { npc = 9, zone = "Ironforge", x = 40, y = 50, t = BIG }, t = BIG }
        harness.equal(QuestCheck.Compare(20, LOOKUPS, otherNpc).conflicts[1].who, true)
        local otherZone = { ender = { npc = 3, zone = "Orgrimmar", t = BIG }, t = BIG }
        harness.equal(fieldsOf(QuestCheck.Compare(20, LOOKUPS, otherZone).conflicts), "ender")
        local unknownZone = { giver = { npc = 2, zone = "Ironforge", x = 80, y = 10, t = BIG }, t = BIG }
        harness.equal(#QuestCheck.Compare(20, { areaName = function() return nil end }, unknownZone).conflicts, 0,
            "the data's zone has no name in this client: no place conflict")
        local noPosition = { ender = { npc = 3, zone = "Stratholme", x = 30, y = 30, t = BIG }, t = BIG }
        local gapResult = QuestCheck.Compare(20, LOOKUPS, noPosition)
        harness.equal(#gapResult.conflicts, 0); harness.equal(fieldsOf(gapResult.gaps), "ender", "the data has no coordinates")
    end,

    ["quest check: a quest from an item and a quest without places"] = function(harness)
        local addon = fresh(harness)
        local QuestCheck = addon.QuestCheck
        local fromItem = { giver = { zone = "Somewhere", x = 1, y = 1, t = BIG }, t = BIG }
        harness.equal(#QuestCheck.Compare(30, LOOKUPS, fromItem).conflicts, 0, "an item quest is offered anywhere")
        local noPlaces = { giver = { npc = 5, zone = "Ironforge", x = 10, y = 10, t = BIG }, ender = { npc = 6, zone = "Ironforge", t = BIG }, t = BIG }
        local result = QuestCheck.Compare(31, LOOKUPS, noPlaces)
        harness.equal(#result.conflicts, 0); harness.equal(fieldsOf(result.gaps), "ender,giver")
    end,

    ["quest check: item counts, money and rewards"] = function(harness)
        local addon = fresh(harness)
        local QuestCheck = addon.QuestCheck
        local entry = { need = { { DROP, 30 }, { OTHER, 2 } }, money = 100, reward = { REWARD_A }, choice = { OTHER }, t = BIG }
        local result = QuestCheck.Compare(20, LOOKUPS, entry)
        harness.equal(fieldsOf(result.conflicts), "money,need:" .. OIL .. ",need:" .. DROP .. ",need:" .. OTHER .. ",reward")
        for _, conflict in ipairs(result.conflicts) do
            if conflict.itemID == DROP then harness.equal(conflict.data, 25); harness.equal(conflict.seen, 30) end
            if conflict.itemID == OIL then harness.equal(conflict.seen, nil, "missing on the screen") end
            if conflict.itemID == OTHER then harness.equal(conflict.data, nil, "missing in the data") end
        end
        harness.equal(fieldsOf(result.gaps), "choice", "the data has no choice rewards")
        local money = QuestCheck.Compare(30, LOOKUPS, { money = 5000, t = BIG })
        harness.equal(fieldsOf(money.gaps), "money")
    end,

    ["quest check: broken saved data is repaired, dev records are replaced, the record is capped"] = function(harness)
        local addon = fresh(harness)
        local QuestCheck = addon.QuestCheck
        local saved = { qseen = { [20] = { t = BIG, giver = { npc = -1, zone = ("x"):rep(200) }, need = "junk",
            reward = { REWARD_A }, fake = true }, bad = { t = 1 }, [21] = "junk" } }
        local dropped = QuestCheck.SanitizePersisted(saved)
        harness.equal(dropped, 2)
        harness.equal(saved.qseen[20].giver, nil); harness.equal(saved.qseen[20].need, nil)
        harness.equal(#saved.qseen[20].reward, 1); harness.equal(saved.qseen[20].fake, true)
        harness.equal(QuestCheck.SanitizePersisted({ qseen = "junk" }), 0)
        addon.Store.db.qseen = saved.qseen
        QuestCheck.Record({ questID = 20, kind = "progress", money = 1 }, BIG + 5)
        harness.equal(QuestCheck.Seen(20).reward, nil, "a dev record is replaced whole by a real sighting")
        harness.equal(QuestCheck.Seen(20).fake, nil)
        QuestCheck.MAXIMUM_QUESTS = 2
        addon.Store.db.qseen[100], addon.Store.db.qseen[101] = { t = 1 }, { t = 2 }
        QuestCheck.Record({ questID = 31, kind = "detail", who = { npc = 1 } }, BIG + 6)
        harness.equal(addon.Store.db.qseen[100], nil, "the oldest goes first")
        harness.equal(addon.Store.db.qseen[101], nil)
        harness.truthy(addon.Store.db.qseen[31] and addon.Store.db.qseen[20])
    end,

    ["quest check: schema 12 data gets an empty qseen table"] = function(harness)
        local addon = fresh(harness)
        local saved, status = addon.Store.Migrate({ schema = 12, chars = {}, orders = {} })
        harness.equal(status, "migrated"); harness.equal(saved.schema, addon.Store.SCHEMA)
        harness.equal(type(saved.qseen), "table")
    end,

    ["quest check view: the quest row counts conflicts, gaps fill places and rewards"] = function(harness)
        local addon = fresh(harness)
        local viewLookups = { questName = function() return nil end, questState = function() return "open" end,
            areaName = LOOKUPS.areaName, creatureName = function(npcID) return ({ [2] = "Giver" })[npcID] end,
            itemName = function() return nil end, held = function() return 0 end }
        addon.Store.db.qseen = {
            [20] = { t = BIG, giver = { npc = 9, zone = "Ironforge", x = 40, y = 50, t = BIG }, need = { { DROP, 30 }, { OIL, 1 } } },
            [31] = { t = BIG, giver = { npc = 5, zone = "Ironforge", x = 10, y = 20, t = BIG }, reward = { REWARD_A }, money = 300 },
        }
        local view = addon.QuestLineView.Build("sample_line", { class = "MAGE", side = "A" }, viewLookups, {})
        local byQuest, places = {}, {}
        for _, row in ipairs(view.rows) do
            if row.kind == "quest" then byQuest[row.questID] = row end
            if row.kind == "place" then places[#places + 1] = row end
        end
        harness.equal(byQuest[20].conflicts, 2, "another npc and another count")
        harness.equal(byQuest[30].conflicts, 0); harness.equal(byQuest[31].conflicts, 0)
        harness.equal(byQuest[31].reward[1], REWARD_A); harness.truthy(byQuest[31].seenReward)
        harness.equal(byQuest[31].money, 300); harness.truthy(byQuest[31].seenMoney)
        local seenPlace
        for _, place in ipairs(places) do if place.questID == 31 and place.role == "giver" then seenPlace = place end end
        harness.truthy(seenPlace and seenPlace.seen, "the giver the data lacks comes from the game")
        harness.equal(seenPlace.place.text, "NPC 5, Ironforge (10.0, 20.0)")
    end,

    ["quest check view: the panel lists data and game side by side, then the gaps"] = function(harness)
        local addon = fresh(harness)
        local viewLookups = { areaName = LOOKUPS.areaName, creatureName = function() return nil end,
            itemName = function(itemID) return ({ [DROP] = "Fang" })[itemID] end }
        local function ago() return "2 hours ago" end
        local empty = addon.QuestLineView.CheckRows(20, viewLookups, ago)
        harness.equal(#empty, 1); harness.equal(empty[1].text, "Not seen in the game yet.")
        local entry = { t = BIG, giver = { npc = 9, zone = "Ironforge", x = 40, y = 50, t = BIG }, need = { { DROP, 30 }, { OIL, 1 } },
            choice = { REWARD_A } }
        local rows = addon.QuestLineView.CheckRows(20, viewLookups, ago, entry)
        local texts = {}
        for _, row in ipairs(rows) do texts[#texts + 1] = row.kind .. "|" .. row.text .. "|" .. tostring(row.extra) end
        harness.equal(texts[1], "field|Starts at|nil")
        harness.equal(texts[2], "data|Data: Ironforge (40.0, 50.0) [NPC 2]|nil")
        harness.equal(texts[3], "seen|Seen in game: NPC 9, Ironforge (40.0, 50.0) [NPC 9]|2 hours ago")
        harness.equal(texts[4], "field|Needs Fang|nil")
        harness.equal(texts[5], "data|Data: 25x|nil")
        harness.equal(texts[6], "seen|Seen in game: 30x|2 hours ago")
        harness.equal(rows[6].itemID, DROP)
        harness.equal(texts[7], "header|Missing in the data|nil")
        harness.equal(texts[8], "field|Reward: one of these to choose|nil")
        harness.equal(texts[9], "seen|Seen in game: item:" .. REWARD_A .. "|2 hours ago")
        harness.equal(#rows, 9)
        local same = addon.QuestLineView.CheckRows(20, viewLookups, ago, { t = BIG, need = { { DROP, 25 }, { OIL, 1 } } })
        harness.equal(same[1].text, "No differences to what the game showed.")
    end,
}
