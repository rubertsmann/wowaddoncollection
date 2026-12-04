-- The money pool (R15/R18): balance, ledger, the stake limit in every casino game.
local NOW = 1794873600

local function fresh(harness)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = "Me-R"
    return addon
end

local function constant(value) return function() return value end end

return {
    ["wallet: a new player starts with the 20 AzeCoin grant; casino results move the balance"] = function(harness)
        local addon = fresh(harness)
        local Wallet = addon.Wallet
        harness.equal(Wallet.Balance("Me-R"), 20 * 10000)
        assert(addon.Games.Flip("Me-R", 5 * 10000, "H", NOW, constant(0.1)))   -- heads: won 5g
        harness.equal(Wallet.Balance("Me-R"), 25 * 10000)
        assert(addon.Games.Flip("Me-R", 10 * 10000, "T", NOW, constant(0.1)))  -- lost 10g
        local breakdown = Wallet.Breakdown("Me-R")
        harness.equal(breakdown.balance, 15 * 10000); harness.equal(breakdown.byGame.coin, -5 * 10000)
    end,

    ["wallet: a stake above the balance is refused in every game, one exactly at it is allowed (RF6)"] = function(harness)
        local addon = fresh(harness)
        local balance = addon.Wallet.Balance("Me-R")
        local above = balance + 10000
        harness.equal(select(2, addon.Games.Flip("Me-R", above, "H", NOW, constant(0.1))), "funds")
        harness.equal(addon.Games.Get("Me-R"), nil, "a refused play records nothing")
        harness.equal(select(2, addon.Slots.Spin("Me-R", above, NOW, constant(0.1))), "funds")
        harness.equal(addon.Games.Get("Me-R"), nil)
        harness.equal(select(2, addon.Survivor.Begin("Me-R", above, 1, NOW, constant(0.1))), "funds")
        harness.equal(addon.Store.Character().survivorPending, nil, "nothing pending after a refused start")
        harness.truthy(addon.Games.Flip("Me-R", balance, "H", NOW, constant(0.1)), "all in")
        -- a negative balance from history refuses even 1 AzeCoin
        addon.Wallet.Ledger().spent = 10 ^ 9
        harness.equal(select(2, addon.Games.Flip("Me-R", 10000, "H", NOW, constant(0.1))), "funds")
        local journal = table.concat(addon.AzeCaught.State().journal, "\n")
        harness.truthy(journal:find("a stake above the balance was refused", 1, true))
    end,

    ["wallet: a running survivor stake counts against the balance; settling is never refused"] = function(harness)
        local addon = fresh(harness)
        local run = assert(addon.Survivor.Begin("Me-R", 15 * 10000, 1, NOW, constant(0.5)))
        harness.equal(addon.Wallet.Balance("Me-R"), 5 * 10000, "the pending stake is booked")
        harness.equal(select(2, addon.Games.Flip("Me-R", 6 * 10000, "H", NOW, constant(0.1))), "funds")
        -- spending during the run (care) must not block the settle
        addon.Wallet.Ledger().spent = addon.Wallet.Ledger().spent + 5 * 10000
        run.finished = "lost"
        addon.Survivor.Settle(run, NOW)
        harness.equal(addon.Games.Get("Me-R").tower.total.lost, 15 * 10000, "the loss was booked")
        harness.equal(addon.Wallet.Balance("Me-R"), 0)
    end,

    ["wallet: spend refuses below zero, earn rejects bad amounts, the ledger is bounded and explains the balance"] = function(harness)
        local addon = fresh(harness)
        local Wallet = addon.Wallet
        harness.equal(select(2, Wallet.Spend("Me-R", 21 * 10000, "food", NOW)), "funds")
        harness.equal(select(2, Wallet.Earn("Me-R", 0, "dev", NOW)), "amount")
        harness.equal(select(2, Wallet.Earn("Me-R", 1.5, "dev", NOW)), "amount")
        harness.equal(Wallet.Spend("Me-R", 100, "food", NOW, "Wolf"), 20 * 10000 - 100)
        local ledger = Wallet.Ledger()
        harness.equal(ledger.entries[#ledger.entries].b, 20 * 10000 - 100)
        harness.equal(ledger.entries[#ledger.entries].a, -100); harness.equal(ledger.entries[#ledger.entries].note, "Wolf")
        for _ = 1, Wallet.MAXIMUM_LEDGER + 10 do Wallet.Earn("Me-R", 1, "dev", NOW) end
        harness.equal(#ledger.entries, Wallet.MAXIMUM_LEDGER)
        addon.Store.db.readonly = true
        harness.equal(select(2, Wallet.Earn("Me-R", 1, "dev", NOW)), "readonly")
        harness.equal(select(2, Wallet.Spend("Me-R", 1, "dev", NOW)), "readonly")
    end,

    ["wallet: every character of the account has its own wallet; switching never moves AzeCoin"] = function(harness)
        local addon = harness.addon({ now = NOW })
        local Wallet = addon.Wallet
        addon.Store.BindCharacter("Alt-R")
        assert(addon.Games.Flip("Alt-R", 20 * 10000, "H", NOW, constant(0.1)))   -- the alt wins 20g at the coin
        assert(Wallet.Spend("Alt-R", 30 * 10000, "shop", NOW, "trap"))            -- and spends 30g of its 40g
        addon.Items.Inventory().trap = 1
        harness.equal(Wallet.Balance("Alt-R"), 10 * 10000)
        addon.Store.BindCharacter("Me-R")
        harness.equal(Wallet.Balance("Me-R"), 20 * 10000, "the other character: its own 20 AzeCoin grant, nothing spent")
        harness.equal(addon.Items.Count("trap"), 0, "and not the alt's items")
        addon.Store.BindCharacter("Alt-R")
        harness.equal(Wallet.Balance("Alt-R"), 10 * 10000, "back on the alt: unchanged")
        harness.equal(addon.Items.Count("trap"), 1)
    end,

    ["wallet: an old balance with a part-AzeCoin rest is cut to whole AzeCoin once, not while a stake is pending"] = function(harness)
        local addon = fresh(harness)
        local Wallet = addon.Wallet
        Wallet.Ledger().earned = 12345   -- 1 AzeCoin and 2345 base units
        addon.Store.Character().survivorPending = { name = "Me-R", c = 10000, t = NOW }
        harness.equal(Wallet.NormalizeCoins("Me-R", NOW), 0, "waits while a stake is pending")
        addon.Store.Character().survivorPending = nil
        harness.equal(Wallet.NormalizeCoins("Me-R", NOW), 2345)
        harness.equal(Wallet.Balance("Me-R"), 21 * 10000)
        harness.equal(Wallet.Ledger().entries[#Wallet.Ledger().entries].k, "coins")
        harness.equal(Wallet.NormalizeCoins("Me-R", NOW), 0, "once")
        Wallet.Ledger().spent = Wallet.Ledger().spent + 25 * 10000 + 5   -- -4 AzeCoin and 5 base units
        harness.equal(Wallet.NormalizeCoins("Me-R", NOW), 9995, "a negative balance rounds down too")
        harness.equal(Wallet.Balance("Me-R"), -5 * 10000)
    end,
}
