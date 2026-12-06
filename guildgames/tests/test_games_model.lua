-- Games view-models: the play feed, durations, refusal texts.
local function totals(won, lost, wins, losses) return { won = won, lost = lost, wins = wins, losses = losses } end

local function gameRecord(name, total, weeks, recent)
    return { name = name, rev = 1, total = total, weeks = weeks or {}, recent = recent or {} }
end

return {
    ["games model: peer names are escaped in the feed"] = function(harness)
        local Model = harness.addon().Model
        local records = { ["Evil|cff-R"] = gameRecord("Evil|cff-R", totals(5, 0, 1, 0), {}, { { c = 5, r = "W", t = 9 } }) }
        harness.equal(Model.BuildFlipFeedRows(records, nil)[1].name, "Evil||cff-R")
    end,

    ["games model: the flip feed merges every player's flips, newest first, limit 15 (R7)"] = function(harness)
        local Model = harness.addon().Model
        local recentA, recentB = {}, {}
        for index = 1, 10 do recentA[index] = { c = index, r = "W", t = 200 - index * 2 } end      -- 198, 196, ...
        for index = 1, 10 do recentB[index] = { c = index, r = "L", t = 199 - index * 2 } end      -- 197, 195, ...
        local records = { ["A-R"] = gameRecord("A-R", totals(55, 0, 10, 0), {}, recentA),
            ["B-R"] = gameRecord("B-R", totals(0, 55, 0, 10), {}, recentB) }
        local rows = Model.BuildFlipFeedRows(records, "B-R")
        harness.equal(#rows, 15)
        harness.equal(rows[1].nameRaw, "A-R"); harness.equal(rows[1].net, 1); harness.equal(rows[1].t, 198)
        harness.equal(rows[2].nameRaw, "B-R"); harness.equal(rows[2].net, -1); harness.truthy(rows[2].mine)
        for index = 2, #rows do harness.truthy(rows[index - 1].t >= rows[index].t) end
        harness.equal(#Model.BuildFlipFeedRows(records, nil, 5), 5)
        harness.equal(#Model.BuildFlipFeedRows({}, nil), 0)
    end,

    -- the one duration text (companion panel, minimap tooltip and NPC info used three copies)
    ["model: Duration rounds to minutes, whole hours without minutes, never is a dash"] = function(harness)
        local Model = harness.addon().Model
        harness.equal(Model.Duration(math.huge), "-"); harness.equal(Model.Duration(nil), "-")
        harness.equal(Model.Duration(0), "0m"); harness.equal(Model.Duration(-30), "0m")
        harness.equal(Model.Duration(89), "1m"); harness.equal(Model.Duration(91), "2m")
        harness.equal(Model.Duration(7200), "2h"); harness.equal(Model.Duration(5400), "1h 30m")
    end,

    ["model: CommonRefusalText words read-only and funds, leaves every other refusal to the caller"] = function(harness)
        local addon = harness.addon()
        local Model = addon.Model
        harness.equal(Model.CommonRefusalText("readonly", "Me-R"), "Saved data is read-only in this session.")
        local fundsText = Model.CommonRefusalText("funds", "Me-R")
        harness.truthy(fundsText:find("Not enough money in the pool", 1, true), fundsText)
        harness.truthy(fundsText:find(Model.MoneyWords(addon.Wallet.Balance("Me-R")), 1, true), "shows the balance: " .. fundsText)
        for _, refusal in ipairs({ "name", "stake", "full", "asleep", "cooldown" }) do
            harness.equal(Model.CommonRefusalText(refusal, "Me-R"), nil, refusal)
        end
        harness.equal(Model.CommonRefusalText(nil, "Me-R"), nil)
    end,

    ["games model: challenge rows show goal progress, the best-of rank and done tasks"] = function(harness)
        local W50 = 1796601600
        local addon = harness.addon({ now = W50 + 3600 })
        local Model, Challenges = addon.Model, addon.Challenges
        local week = Challenges.Week("2026-W50")
        week.progress.bugs20 = 14
        week.progress.multikill = 4
        week.progress.talk15, week.done.talk15 = 18, true
        local records = { ["A-R"] = { challenges = { ["2026-W50"] = { multikill = 9, talk15 = 25 } } },
            ["B-R"] = { challenges = { ["2026-W50"] = { multikill = 6 } } },
            ["C-R"] = { challenges = { ["2026-W50"] = { multikill = 2 } } } }
        local rows = Model.ChallengeRows("Me-R", W50 + 3600, records)
        harness.equal(#rows, 4)
        local byId = {}
        for _, row in ipairs(rows) do byId[row.id] = row end
        harness.equal(byId.bugs20.progressText, "14 / 20"); harness.equal(byId.bugs20.fill, 0.7); harness.equal(byId.bugs20.done, false)
        harness.equal(byId.multikill.progressText, "best 4 (#3)")
        harness.equal(byId.talk15.done, true); harness.equal(byId.talk15.fill, 1)
        harness.equal(byId.talk15.progressText, "18 / 15 (#2)", "past the target: the count and my place")
        harness.truthy(byId.talk15.podiumText:find("60", 1, true), "the podium for the top 3 past the target")
        harness.equal(byId.beasts50.progressText, "0 / 50")
        harness.truthy(byId.bugs20.rewardText ~= "" and byId.multikill.rewardText ~= "", "rewards shown")
    end,

    ["games model: the week's time left reads in days and hours, then hours and minutes"] = function(harness)
        local W50 = 1796601600
        local Model = harness.addon({ now = W50 }).Model
        harness.equal(Model.ChallengeTimeLeft(W50 + 4 * 86400 + 20 * 3600), "2d 4h")
        harness.equal(Model.ChallengeTimeLeft(W50 + 7 * 86400 - 2 * 3600 - 300), "2h 5m")
    end,

    ["games model: challenge progress rows list every member, mine marked, goal tasks as value / target"] = function(harness)
        local W50 = 1796601600
        local addon = harness.addon({ now = W50 + 3600 })
        local records = { ["A-R"] = { challenges = { ["2026-W50"] = { bugs20 = 20 } } },
            ["Me-R"] = { challenges = { ["2026-W50"] = { bugs20 = 14 } } },
            ["Far-R"] = { challenges = { ["2026-W50"] = { bugs20 = 33 } } },
            ["Evil|cff-R"] = { challenges = { ["2026-W50"] = { bugs20 = 3 } } } }
        local rows = addon.Model.ChallengeProgressRows(records, "bugs20", "2026-W50", "Me-R")
        harness.equal(#rows, 4)
        harness.equal(rows[1].nameRaw, "Far-R"); harness.equal(rows[1].text, "33 / 20"); harness.equal(rows[1].done, true)
        harness.equal(rows[2].nameRaw, "A-R"); harness.equal(rows[2].text, "20 / 20"); harness.equal(rows[2].done, true)
        harness.equal(rows[3].mine, true); harness.equal(rows[3].text, "14 / 20"); harness.equal(rows[3].done, false)
        harness.equal(rows[4].name, "Evil||cff-R")
    end,
}
