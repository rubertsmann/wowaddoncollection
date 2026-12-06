-- Guild boards: one best per member per board, day and week; the top 3 are paid once when a period ends.
local NOW = 1794873600   -- 2026-11-17 00:00 UTC, a Tuesday
local DAY = 86400
local C = 10000          -- base units per AzeCoin
local ME = "Me-R"

local function fresh(harness)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = ME
    return addon
end

-- my record plus peers with the given bests: { ["A-R"] = { coin = { [periodKey] = value } } }
local function records(addon, peers)
    local list = { [ME] = addon.Games.Get(ME) }
    for name, boards in pairs(peers) do list[name] = { name = name, boards = boards } end
    return list
end

return {
    ["boards: period keys; a period counts as ended PAY_DELAY after its last second"] = function(harness)
        local Boards = fresh(harness).Boards
        harness.equal(Boards.DayKey(NOW), "D" .. NOW / DAY)
        harness.equal(Boards.DayKey(NOW + DAY - 1), Boards.DayKey(NOW)); harness.truthy(Boards.DayKey(NOW + DAY) ~= Boards.DayKey(NOW))
        harness.equal(Boards.PeriodKind(Boards.DayKey(NOW)), "day"); harness.equal(Boards.PeriodKind(Boards.WeekKey(NOW)), "week")
        for _, bad in ipairs({ "D", "Dx", "D12345678", "2026-W60", "1999-W01", 5, {} }) do harness.equal(Boards.PeriodKind(bad), nil) end
        local today = Boards.DayKey(NOW)
        harness.equal(Boards.Ended(today, NOW + DAY + Boards.PAY_DELAY - 1), false)
        harness.equal(Boards.Ended(today, NOW + DAY + Boards.PAY_DELAY), true)
        local week = Boards.WeekKey(NOW)
        local monday = NOW + 6 * DAY
        harness.truthy(Boards.WeekKey(monday) ~= week, "the next Monday starts a new week")
        harness.equal(Boards.Ended(week, monday + Boards.PAY_DELAY - 1), false)
        harness.equal(Boards.Ended(week, monday + Boards.PAY_DELAY), true)
    end,

    ["boards: a submit raises only a higher best, for today and this week; the run's end time picks the day"] = function(harness)
        local addon = fresh(harness)
        local Boards = addon.Boards
        harness.equal(Boards.Submit(ME, "dash", 300, NOW + 10), true)
        harness.equal(Boards.Submit(ME, "dash", 200, NOW + 20), false, "lower: nothing stored")
        harness.equal(Boards.Submit(ME, "dash", 300, NOW + 30), false, "equal: nothing stored")
        harness.equal(Boards.Submit(ME, "dash", 0, NOW + 40), false); harness.equal(Boards.Submit(ME, "nope", 5, NOW), false)
        harness.equal(Boards.Submit("bad|name", "dash", 5, NOW), false)
        -- a run that ends after midnight counts for the new day; the week keeps the higher one
        harness.equal(Boards.Submit(ME, "dash", 250, NOW + DAY + 5), true)
        local board = Boards.Mine(ME).dash
        harness.equal(board[Boards.DayKey(NOW)], 300); harness.equal(board[Boards.DayKey(NOW + DAY)], 250)
        harness.equal(board[Boards.WeekKey(NOW)], 300)
        -- capped at the board's maximum
        Boards.Submit(ME, "lever", 10 ^ 9, NOW)
        harness.equal(Boards.Mine(ME).lever[Boards.DayKey(NOW)], Boards.BY_ID.lever.maximum)
        -- only the newest days are kept
        for day = 2, 12 do Boards.Submit(ME, "dash", 1000 + day, NOW + day * DAY) end
        local days = 0
        for periodKey in pairs(Boards.Mine(ME).dash) do if Boards.PeriodKind(periodKey) == "day" then days = days + 1 end end
        harness.equal(days, Boards.MAXIMUM_DAYS)
        harness.truthy(addon.Boards.SanitizeSection(Boards.Mine(ME), NOW + 12 * DAY), "my own section stays valid")
        -- read-only saved data stores nothing
        addon.Store.db.readonly = true
        harness.equal(Boards.Submit(ME, "coin", 5, NOW), false)
    end,

    ["boards: the coin streak grows on wins (free or staked), a loss starts it over"] = function(harness)
        local addon = fresh(harness)
        local Boards = addon.Boards
        local function flip(stake, value, at) return addon.Games.Flip(ME, stake, "H", at, function() return value end) end
        assert(flip(0, 0.1, NOW + 1)); assert(flip(C, 0.1, NOW + 2)); assert(flip(0, 0.1, NOW + 3))
        harness.equal(Boards.State().streak, 3)
        assert(flip(0, 0.9, NOW + 4))
        harness.equal(Boards.State().streak, 0)
        assert(flip(0, 0.1, NOW + 5))
        harness.equal(Boards.Mine(ME).coin[Boards.DayKey(NOW)], 3, "the best streak stays")
    end,

    ["boards: ranking is highest first, ties by name; zero and missing values stay out"] = function(harness)
        local addon = fresh(harness)
        local Boards = addon.Boards
        local day = Boards.DayKey(NOW)
        Boards.Submit(ME, "coin", 4, NOW)
        local rows = Boards.Ranking(records(addon, {
            ["Zed-R"] = { coin = { [day] = 4 } }, ["Amy-R"] = { coin = { [day] = 4 } }, ["Top-R"] = { coin = { [day] = 9 } },
            ["Old-R"] = { coin = { ["D1"] = 50 } }, ["Dash-R"] = { dash = { [day] = 80 } }, ["None-R"] = {},
        }), "coin", day, ME)
        harness.equal(#rows, 4)
        harness.equal(rows[1].nameRaw, "Top-R"); harness.equal(rows[2].nameRaw, "Amy-R")
        harness.equal(rows[3].nameRaw, ME); harness.equal(rows[3].mine, true); harness.equal(rows[3].rank, 3)
        harness.equal(rows[4].nameRaw, "Zed-R")
        harness.equal(Boards.Reward("day", 1), 60 * C); harness.equal(Boards.Reward("week", 3), 120 * C)
        harness.equal(Boards.Reward("day", 4), 0); harness.equal(Boards.Reward("week", nil), 0)
    end,

    ["boards: an ended period pays the podium once; a reload or a later call never pays twice; below the podium earns nothing"] = function(harness)
        local addon = fresh(harness)
        local Boards, Wallet = addon.Boards, addon.Wallet
        local day, week = Boards.DayKey(NOW), Boards.WeekKey(NOW)
        Boards.Submit(ME, "dash", 500, NOW + 100)
        Boards.Submit(ME, "survivor", 30, NOW + 100)
        local peers = records(addon, {
            ["A-R"] = { dash = { [day] = 900, [week] = 900 }, survivor = { [day] = 90, [week] = 90 } },
            ["B-R"] = { survivor = { [day] = 80, [week] = 80 } }, ["D-R"] = { survivor = { [day] = 70, [week] = 70 } },
        })
        harness.equal(#Boards.Payout(ME, peers, NOW + DAY), 0, "the day is not over plus the delay")
        local before = Wallet.Balance(ME)
        local paid = Boards.Payout(ME, peers, NOW + DAY + Boards.PAY_DELAY)
        harness.equal(#paid, 2, "both day boards settled")
        local byBoard = {}
        for _, payment in ipairs(paid) do byBoard[payment.board] = payment end
        harness.equal(byBoard.dash.rank, 2); harness.equal(byBoard.dash.amount, 40 * C); harness.equal(byBoard.dash.kind, "day")
        harness.equal(byBoard.survivor.rank, 4); harness.equal(byBoard.survivor.amount, 0)
        harness.equal(Wallet.Balance(ME), before + 40 * C)
        local entries = Wallet.Ledger().entries
        harness.equal(entries[#entries].k, "board")
        -- again, and after a reload of the saved data: nothing more
        harness.equal(#Boards.Payout(ME, peers, NOW + DAY + 2 * Boards.PAY_DELAY), 0)
        local character = addon.Store.Character()
        character.caught = addon.Utility.DeepCopy(character.caught)   -- a /reload reads the saved copy back
        harness.equal(addon.AzeCaught.SanitizePersisted(character, ME), 0, "nothing to repair")
        harness.equal(addon.Utility.Count(Boards.State().paid), 2, "the paid marks survive the reload")
        harness.equal(#Boards.Payout(ME, peers, NOW + DAY + 3 * Boards.PAY_DELAY), 0)
        harness.equal(Wallet.Balance(ME), before + 40 * C)
        -- the week ends: the weekly boards are settled the same way
        local monday = NOW + 6 * DAY
        local weekly = Boards.Payout(ME, peers, monday + Boards.PAY_DELAY)
        harness.equal(#weekly, 2)
        harness.equal(Wallet.Balance(ME), before + 40 * C + 200 * C)
    end,

    ["boards: after days offline every missed period is paid once, by the records held"] = function(harness)
        local addon = fresh(harness)
        local Boards, Wallet = addon.Boards, addon.Wallet
        for day = 0, 2 do Boards.Submit(ME, "lever", 10 + day, NOW + day * DAY) end
        local before = Wallet.Balance(ME)
        local paid = Boards.Payout(ME, records(addon, {}), NOW + 9 * DAY)
        -- three days and one week, all first place (alone)
        harness.equal(#paid, 4)
        harness.equal(Wallet.Balance(ME), before + 3 * 60 * C + 300 * C)
        harness.equal(#Boards.Payout(ME, records(addon, {}), NOW + 9 * DAY + 60), 0)
        -- read-only pays nothing
        addon.Store.db.readonly = true
        harness.equal(#Boards.Payout(ME, records(addon, {}), NOW + 30 * DAY), 0)
    end,

    ["boards: a forged peer section is dropped board by board; persisted state is repaired"] = function(harness)
        local addon = fresh(harness)
        local Boards = addon.Boards
        local day, week = Boards.DayKey(NOW), Boards.WeekKey(NOW)
        local horizon = NOW + DAY
        harness.equal(Boards.SanitizeSection("x", horizon), nil)
        local clean = Boards.SanitizeSection({
            dash = { [day] = 100, [week] = 100 },
            coin = { [day] = -5 },                       -- negative
            lever = { [day] = 10 ^ 9 },                  -- above the maximum
            subway = { ["today"] = 5 },                  -- bad key
            survivor = { ["D" .. (NOW / DAY + 30)] = 5 },  -- a future day
            tlevel = "x",
            future = { [day] = 5 },                      -- a board of a newer version: skipped
        }, horizon)
        harness.equal(clean.dash[day], 100); harness.equal(clean.dash[week], 100)
        for _, boardID in ipairs({ "coin", "lever", "subway", "survivor", "tlevel", "future" }) do harness.equal(clean[boardID], nil, boardID) end
        local many = {}
        for index = 1, 20 do many["D" .. (NOW / DAY - index)] = 1 end
        harness.equal(Boards.SanitizeSection({ dash = many }, horizon).dash, nil, "too many periods")
        -- through the record: a bad boards section does not drop the record
        Boards.Submit(ME, "coin", 2, NOW)
        local forged = addon.Utility.DeepCopy(addon.Games.Get(ME))
        forged.name, forged.boards = "P-R", { dash = { [day] = -1 }, coin = forged.boards.coin }
        local record = addon.Games.Sanitize(forged)
        harness.truthy(record, "the record stays"); harness.equal(record and record.boards.dash, nil)
        harness.equal(record and record.boards.coin[day], 2, "the good board stays")
        -- persisted
        local caught = { boards = { streak = -3, paid = { ["dash:" .. day] = 5, ["nope:" .. day] = 5, ["dash:x"] = 5, [1] = 2 } } }
        harness.equal(Boards.SanitizePersisted(caught), true)
        harness.equal(caught.boards.streak, 0); harness.equal(caught.boards.paid["dash:" .. day], 5)
        harness.equal(addon.Utility.Count(caught.boards.paid), 1)
        local broken = { boards = "x" }
        harness.equal(Boards.SanitizePersisted(broken), true); harness.equal(type(broken.boards.paid), "table")
    end,
    ["boards: RankRows ranks by any value getter, skips nil and 0"] = function(harness)
        local Boards = fresh(harness).Boards
        local list = { ["B-R"] = { x = 5 }, ["A-R"] = { x = 5 }, ["C-R"] = { x = 0 }, ["D-R"] = {} }
        local rows = Boards.RankRows(list, function(gameRecord) return gameRecord.x end, "B-R")
        harness.equal(#rows, 2)
        harness.equal(rows[1].nameRaw, "A-R"); harness.equal(rows[2].nameRaw, "B-R")
        harness.equal(rows[1].rank, 1); harness.equal(rows[2].rank, 2)
        harness.equal(rows[2].mine, true); harness.equal(rows[1].mine, false)
    end,
}
