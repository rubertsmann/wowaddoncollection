-- The daily win limit of each house game (coin, slots, survivor, Survivor Dash), free play, the "run" refusal and the "tower" record
-- section that holds survivor plays with small percent payouts.
local NOW = 1794873600   -- 2026-11-17 00:00 UTC
local DAY = 86400
local GOLD = 10000

local function fresh(harness)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = "Me-R"
    addon.Wallet.Ledger().earned = 100000 * GOLD   -- enough pool for big stakes
    return addon
end

local function constant(value) return function() return value end end

-- heads wins a flip on "H" with constant(0.1); constant(0.9) gives tails
local WIN, LOSE = constant(0.1), constant(0.9)

-- a slot spin whose middle row shows three bags (x3) and nothing else
local function bagRow(addon)
    local Slots = addon.Slots
    for stop = 1, #Slots.STRIP do
        local stops = { stop, stop, stop }
        local lines, multiplier = Slots.Evaluate(Slots.Grid(stops))
        if multiplier > 0 and #lines >= 1 then
            local draws, index = {}, 0
            for reel = 1, Slots.REELS do draws[reel] = (stops[reel] - 1 + 0.5) / #Slots.STRIP end
            return function() index = index + 1; return draws[index] end, multiplier
        end
    end
    error("no winning stop")
end

return {
    ["daily cap: a win above the limit left pays the rest only; the record keeps the real result"] = function(harness)
        local addon = fresh(harness)
        local Wallet = addon.Wallet
        harness.equal(Wallet.Cap("coin"), 500 * GOLD)
        local before = Wallet.Balance("Me-R")
        local first = assert(addon.Games.Flip("Me-R", 200 * GOLD, "H", NOW, WIN))
        harness.equal(first.net, 200 * GOLD); harness.equal(first.paid, 200 * GOLD)
        harness.equal(Wallet.WinRemaining(NOW, "coin"), 300 * GOLD)
        local second = assert(addon.Games.Flip("Me-R", 1000 * GOLD, "H", NOW + 1, WIN))
        harness.equal(second.net, 1000 * GOLD, "the play's real result")
        harness.equal(second.paid, 300 * GOLD, "only the limit left is paid")
        harness.equal(Wallet.Balance("Me-R"), before + 500 * GOLD, "the pool rose by exactly the limit")
        harness.equal(addon.Games.Get("Me-R").total.won, 1200 * GOLD, "the record keeps every win")
        local entries = Wallet.Ledger().entries
        local last = entries[#entries]
        harness.equal(last.k, "cap"); harness.equal(last.a, -700 * GOLD); harness.equal(last.note, "coin")
        harness.equal(last.b, Wallet.Balance("Me-R"), "the cap entry explains the balance")
        harness.equal(Wallet.WinRemaining(NOW + 2, "coin"), 0)
        harness.truthy(addon.Games.Sanitize(addon.Games.Get("Me-R")), "my record still passes peer validation")
    end,

    ["daily cap: playing goes on at the limit; a win pays nothing more, a loss costs the stake and makes room"] = function(harness)
        local addon = fresh(harness)
        local Wallet = addon.Wallet
        assert(addon.Games.Flip("Me-R", 500 * GOLD, "H", NOW, WIN))
        local full = Wallet.Balance("Me-R")
        local win = assert(addon.Games.Flip("Me-R", 1 * GOLD, "H", NOW + 1, WIN))
        harness.equal(win.paid, 0, "a 1 AzeCoin win at the limit pays nothing")
        harness.equal(Wallet.Balance("Me-R"), full)
        local loss = assert(addon.Games.Flip("Me-R", 50 * GOLD, "H", NOW + 2, LOSE))
        harness.equal(loss.paid, -50 * GOLD)
        harness.equal(Wallet.Balance("Me-R"), full - 50 * GOLD)
        harness.equal(Wallet.WinRemaining(NOW + 3, "coin"), 50 * GOLD, "net: the loss made room again")
        local back = assert(addon.Games.Flip("Me-R", 80 * GOLD, "H", NOW + 4, WIN))
        harness.equal(back.paid, 50 * GOLD)
        harness.equal(Wallet.Balance("Me-R"), full, "never above +500 AzeCoin for the day")
    end,

    ["daily cap: a loss first raises what may be won back the same day"] = function(harness)
        local addon = fresh(harness)
        local start = addon.Wallet.Balance("Me-R")
        assert(addon.Games.Flip("Me-R", 300 * GOLD, "H", NOW, LOSE))
        harness.equal(addon.Wallet.WinRemaining(NOW, "coin"), 800 * GOLD)
        local win = assert(addon.Games.Flip("Me-R", 1000 * GOLD, "H", NOW + 1, WIN))
        harness.equal(win.paid, 800 * GOLD)
        harness.equal(addon.Wallet.Balance("Me-R"), start + 500 * GOLD)
    end,

    ["daily cap: each game has its own limit: a full coin flip limit does not cut slots or survivor"] = function(harness)
        local addon = fresh(harness)
        local Wallet = addon.Wallet
        assert(addon.Games.Flip("Me-R", 500 * GOLD, "H", NOW, WIN))
        harness.equal(Wallet.WinRemaining(NOW, "coin"), 0)
        local random, multiplier = bagRow(addon)
        local spin = assert(addon.Slots.Spin("Me-R", 10 * GOLD, NOW + 1, random))
        harness.equal(spin.multiplier, multiplier)
        harness.equal(spin.paid, spin.net, "the slots have their own limit")
        local run = assert(addon.Survivor.Begin("Me-R", 100 * GOLD, NOW + 2, constant(0.5)))
        run.time = 60   -- 1:00 reached: 105%
        local net, paid = addon.Survivor.Settle(run, NOW + 70)
        harness.equal(net, 5 * GOLD, "105% of 100 AzeCoin")
        harness.equal(paid, 5 * GOLD)
        local day = Wallet.CasinoDay(NOW + 70).n
        harness.equal(day.coin, 500 * GOLD); harness.equal(day.slots, spin.net); harness.equal(day.survivor, 5 * GOLD)
        harness.equal(Wallet.WinRemaining(NOW + 70, "slots"), 500 * GOLD - spin.net)
    end,

    ["daily cap: a new UTC day starts a new limit; garbage day state is repaired on load"] = function(harness)
        local addon = fresh(harness)
        local Wallet = addon.Wallet
        assert(addon.Games.Flip("Me-R", 500 * GOLD, "H", NOW + DAY - 1, WIN))
        harness.equal(Wallet.WinRemaining(NOW + DAY - 1, "coin"), 0)
        harness.equal(Wallet.WinRemaining(NOW + DAY, "coin"), 500 * GOLD, "00:00 UTC resets the limit")
        harness.equal(assert(addon.Games.Flip("Me-R", 100 * GOLD, "H", NOW + DAY, WIN)).paid, 100 * GOLD)
        -- a run that started before midnight is settled with the new day's limit
        assert(addon.Games.Flip("Me-R", 400 * GOLD, "H", NOW + DAY + 1, WIN))
        local run = assert(addon.Survivor.Begin("Me-R", 100 * GOLD, NOW + 2 * DAY - 30, constant(0.5)))
        run.time = 60   -- 1:00 reached: 105%
        harness.equal(select(2, addon.Survivor.Settle(run, NOW + 2 * DAY + 30)), 5 * GOLD)
        for _, garbage in ipairs({ "x", { d = "1", n = {} }, { d = 1, n = { coin = 1.5 } }, { d = 1, n = { coin = Wallet.Cap("coin") + 1 } },
            { d = 1, n = { arena = 5 } } }) do
            local caught = { casinoDay = garbage }
            harness.equal(Wallet.SanitizePersisted(caught), true, "repaired")
        end
        local caught = { casinoDay = { d = 20000, n = { coin = -5, slots = 7 } } }
        harness.equal(Wallet.SanitizePersisted(caught), false)
        harness.equal(caught.casinoDay.n.coin, -5); harness.equal(caught.casinoDay.n.slots, 7)
        local old = { casinoDay = { d = 20000, n = -5 } }
        harness.equal(Wallet.SanitizePersisted(old), false, "a day from before the limit per game starts over quietly")
        harness.equal(old.casinoDay, nil)
    end,

    ["daily cap: the cap total lives in ledger.spent, so pruning old entries never changes the balance"] = function(harness)
        local addon = fresh(harness)
        local Wallet = addon.Wallet
        assert(addon.Games.Flip("Me-R", 600 * GOLD, "H", NOW, WIN))
        local balance = Wallet.Balance("Me-R")
        for index = 1, Wallet.MAXIMUM_LEDGER + 5 do Wallet.Earn("Me-R", 1, "dev", NOW + index) end
        harness.equal(Wallet.Balance("Me-R"), balance + Wallet.MAXIMUM_LEDGER + 5)
        for _, entry in ipairs(Wallet.Ledger().entries) do harness.truthy(entry.k ~= "cap", "the cap entry was pruned") end
    end,

    ["free play: stake 0 draws a result, stores no play and moves no AzeCoin; it still counts on the boards"] = function(harness)
        local addon = fresh(harness)
        local balance = addon.Wallet.Balance("Me-R")
        local flip = assert(addon.Games.Flip("Me-R", 0, "H", NOW, WIN))
        harness.equal(flip.free, true); harness.equal(flip.won, true); harness.equal(flip.paid, 0)
        local random = bagRow(addon)
        local spin = assert(addon.Slots.Spin("Me-R", 0, NOW, random))
        harness.equal(spin.free, true); harness.truthy(spin.multiplier > 0); harness.equal(spin.net, 0); harness.equal(spin.paid, 0)
        local run = assert(addon.Survivor.Begin("Me-R", 0, NOW, constant(0.5)))
        harness.equal(addon.Store.Character().survivorPending, nil, "a free run marks nothing pending")
        run.time = 60   -- 1:00 reached: 105%
        harness.equal(addon.Survivor.Settle(run, NOW + 70), 0)
        local mine = addon.Games.Get("Me-R")
        harness.equal(#mine.recent, 0, "no play recorded"); harness.equal(mine.slots, nil); harness.equal(mine.tower, nil)
        harness.equal(mine.boards.coin[addon.Boards.DayKey(NOW)], 1, "the free win starts a streak")
        harness.equal(mine.boards.lever[addon.Boards.DayKey(NOW)], spin.multiplier)
        harness.equal(addon.Wallet.Balance("Me-R"), balance)
        harness.equal(next(addon.Wallet.CasinoDay(NOW).n), nil)
        -- free play works at the limit and while read-only
        addon.Store.db.readonly = true
        harness.truthy(addon.Games.Flip("Me-R", 0, "T", NOW, WIN))
    end,

    ["run refusal: coin and slots wait while a survivor stake is pending; free play does not"] = function(harness)
        local addon = fresh(harness)
        local run = assert(addon.Survivor.Begin("Me-R", 10 * GOLD, NOW, constant(0.5)))
        harness.equal(select(2, addon.Games.Flip("Me-R", 1 * GOLD, "H", NOW, WIN)), "run")
        harness.equal(select(2, addon.Slots.Spin("Me-R", 1 * GOLD, NOW, WIN)), "run")
        harness.truthy(addon.Games.Flip("Me-R", 0, "H", NOW, WIN))
        harness.equal(#(addon.Games.Get("Me-R") or { recent = {} }).recent, 0)
        addon.Survivor.Settle(run, NOW + 5)
        harness.truthy(addon.Games.Flip("Me-R", 1 * GOLD, "H", NOW + 6, WIN))
        harness.equal(addon.Model.CommonRefusalText("run", "Me-R"), "Finish your Survivor run first.")
    end,

    ["tower section: a survivor win nets 1c..stake; the old survivor field is kept as history and still counts"] = function(harness)
        local addon = fresh(harness)
        local Games = addon.Games
        local function record(fields)
            local base = { name = "Peer-R", rev = NOW, total = { won = 0, lost = 0, wins = 0, losses = 0 }, weeks = {}, recent = {} }
            for key, value in pairs(fields) do base[key] = value end
            return base
        end
        local function section(net)
            local totals = net > 0 and { won = net, lost = 0, wins = 1, losses = 0 } or { won = 0, lost = -net, wins = 0, losses = 1 }
            return { total = totals, weeks = { [Games.PeriodKey(NOW)] = totals }, recent = { { c = 100, n = net, t = NOW } } }
        end
        harness.truthy(Games.Sanitize(record({ tower = section(1) })), "1c on a 100c stake")
        harness.truthy(Games.Sanitize(record({ tower = section(100) })))
        harness.truthy(Games.Sanitize(record({ tower = section(-100) })))
        harness.equal(Games.Sanitize(record({ tower = section(101) })), nil)
        -- the field from before 1.9: 2x..64x wins stay valid, and count in the pool
        local old = assert(Games.Sanitize(record({ survivor = section(6300) })))
        harness.equal(old.survivor.total.won, 6300)
        harness.equal(Games.Sanitize(record({ survivor = section(50) })), nil, "old field: a win below the stake")
        Games.Put(old)
        harness.equal(Games.Section(Games.Get("Peer-R"), "legacySurvivor").total.won, 6300)
        harness.equal(Games.Section(Games.Get("Peer-R"), "survivor"), nil, "no new plays there")
        addon.db.games["Me-R"] = Games.Sanitize(record({ name = "Me-R", survivor = section(6300), tower = section(5) }))
        local _, byGame = addon.Wallet.CasinoNet("Me-R")
        harness.equal(byGame.legacySurvivor, 6300); harness.equal(byGame.survivor, 5)
    end,

    ["tower section: a peer that does not know the field drops it and keeps the record"] = function(harness)
        local addon = fresh(harness)
        local Games = addon.Games
        local run = assert(addon.Survivor.Begin("Me-R", 1000 * GOLD, NOW, constant(0.5)))
        run.time = 60   -- 1:00 reached: 105%
        addon.Survivor.Settle(run, NOW + 70)
        assert(addon.Games.Flip("Me-R", 10 * GOLD, "H", NOW + 71, WIN))
        local mine = addon.Utility.DeepCopy(Games.Get("Me-R"))
        harness.equal(mine.tower.recent[1].n, 50 * GOLD)
        -- a 1.8 peer only knows the fields slots and survivor: emulate its field list
        local stored = Games.STORED
        Games.STORED = { "slots", "legacySurvivor" }
        local seen = Games.Sanitize(mine)
        Games.STORED = stored
        harness.truthy(seen, "the record is kept")
        harness.equal(seen.tower, nil, "the unknown field is dropped")
        harness.equal(seen.total.wins, 1, "the coin results are still there")
    end,

    ["stake warning: free play, more than the pool, a cut win per game, big slot wins, nothing when it fits"] = function(harness)
        local addon = fresh(harness)
        local Model = addon.Model
        harness.equal(Model.StakeWarning("coin", 0, "Me-R", NOW).level, "note")
        harness.equal(Model.StakeWarning("coin", nil, "Me-R", NOW), nil, "an unreadable stake: the play refuses it")
        harness.equal(Model.StakeWarning("coin", 100 * GOLD, "Me-R", NOW), nil, "fits the limit")
        harness.equal(Model.StakeWarning("coin", 600 * GOLD, "Me-R", NOW).level, "warning", "a coin win above 500 AzeCoin")
        harness.equal(Model.StakeWarning("slots", 2 * GOLD, "Me-R", NOW).level, "note", "a jackpot (374x) would be cut")
        harness.equal(Model.StakeWarning("slots", 300 * GOLD, "Me-R", NOW).level, "warning", "even 3x (net 600 AzeCoin) is cut")
        harness.equal(Model.StakeWarning("survivor", 5000 * GOLD, "Me-R", NOW, 105, 105), nil, "105% of 5000 AzeCoin nets 250")
        harness.equal(Model.StakeWarning("survivor", 20000 * GOLD, "Me-R", NOW, 105, 130).level, "warning")
        harness.equal(Model.StakeWarning("survivor", 5000 * GOLD, "Me-R", NOW, 105, 130).level, "note", "endless up to 130%")
        addon.Wallet.Ledger().spent = addon.Wallet.Ledger().earned
        harness.equal(Model.StakeWarning("coin", 21 * GOLD, "Me-R", NOW).level, "error", "more than the 20 AzeCoin pool")
        assert(addon.Games.Flip("Me-R", 20 * GOLD, "H", NOW, WIN))
        addon.Wallet.Ledger().earned = addon.Wallet.Ledger().earned + 1000 * GOLD
        assert(addon.Games.Flip("Me-R", 500 * GOLD, "H", NOW + 1, WIN))
        local reached = Model.StakeWarning("coin", 1 * GOLD, "Me-R", NOW + 2)
        harness.equal(reached.level, "warning"); harness.equal(reached.title, "Daily win limit reached")
        local title, lines = Model.PoolTooltip("Me-R", NOW + 2)
        local text = table.concat((function() local out = {} for i, line in ipairs(lines) do out[i] = line.text end return out end)(), "\n")
        harness.truthy(title:find("Money pool", 1, true))
        harness.truthy(text:find("Not paid today", 1, true), "the cut of the second win is listed")
        harness.truthy(text:find("Coin flip: 500/500", 1, true), text)
        harness.truthy(text:find("Slots: 0/500", 1, true), "the other games keep their own limit")
        harness.equal(Model.CutToday(NOW + 2), 20 * GOLD)
        harness.equal(Model.CutToday(NOW + DAY), 0, "the next day starts without cuts")
    end,

    ["percent text: 105 -> x1.05, 110 -> x1.1, 200 -> x2; German uses a comma"] = function(harness)
        local addon = fresh(harness)
        harness.equal(addon.Model.PercentText(105), "x1.05")
        harness.equal(addon.Model.PercentText(110), "x1.1")
        harness.equal(addon.Model.PercentText(130), "x1.3")
        harness.equal(addon.Model.PercentText(200), "x2")
        harness.equal(addon.Model.WinText(50 * GOLD, 50 * GOLD), "You won |cffffd70050|r" .. addon.Model.COIN_MARKUP, "on screen: the number and the coin icon")
        harness.equal(addon.Locale.Format(addon.Locale.strings.deDE["{whole}.{fraction}"], { whole = 1, fraction = "05" }), "1,05")
        harness.truthy(addon.Model.WinText(100 * GOLD, 40 * GOLD):find("daily win limit", 1, true))
        harness.truthy(addon.Model.WinText(100 * GOLD, 0):find("nothing paid", 1, true))
    end,
}
