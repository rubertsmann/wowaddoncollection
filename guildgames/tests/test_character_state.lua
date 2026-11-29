-- Saved state per character: schema 3 -> 4 (db.legacy, claimed by the first character bound), binding, renaming,
-- the records kept for the account's characters, and the arena entries that belong to one character.
local NOW = 1794873600

local function fighter()
    return { npc = 1, n = "A", cls = "normal", disp = 0, ty = 1, al = 1, atk = 50, def = 50, spd = 50, vit = 50, ab = "strike" }
end

local function record(name)
    return { name = name, rev = NOW, total = { won = 0, lost = 0, wins = 0, losses = 0 }, weeks = {}, recent = {} }
end

-- schema-3 saved data: one account-wide state, last used by "A-R"
local function schema3()
    return { schema = 3, me = "A-R", games = {},
        ui = { survivorPending = { name = "A-R", c = 500, t = NOW }, dashPending = { name = "C-R", c = 700, t = NOW, ti = 1 } },
        caught = { collection = {}, notify = false, verbose = true, icon = { shown = false, x = 5, y = 6, size = 30 },
            ledger = { earned = 50000, spent = 0, entries = { { t = NOW, k = "dev", a = 50000, b = 250000 } } },
            items = { trap = 2 }, gifts = { trapFinal = true },
            arena = { ch = { ["A-R#100"] = { to = "B-R", at = 100, wg = 30000, t = { fighter(), fighter(), fighter() } } } } },
        runner = { b = 900, n = 3, weeks = {}, recent = {} } }
end

return {
    ["characters: the first character bound after the update takes the old state; the next starts fresh"] = function(harness)
        local addon = harness.addon({ now = NOW })
        local first, status, whole = harness.load(addon, schema3(), "A-R")
        harness.equal(status, "migrated")
        harness.equal(whole.caught, nil); harness.equal(whole.runner, nil); harness.equal(whole.legacy, nil, "claimed")
        harness.equal(first.caught.items.trap, 2); harness.equal(first.runner.b, 900)
        harness.equal(addon.Wallet.Balance("A-R"), 20 * 10000 + 50000 - 500, "grant + ledger - its own pending stake")
        harness.truthy(first.caught.arena.ch["A-R#100"], "its own open challenge survives (sanitized with its name)")
        harness.equal(first.survivorPending.c, 500)
        -- the account settings moved to ui.caught
        harness.equal(whole.ui.caught.notify, false); harness.equal(whole.ui.caught.verbose, true)
        harness.equal(whole.ui.caught.icon.size, 30); harness.equal(first.caught.icon, nil)
        harness.equal(addon.AzeCaught.Settings().notify, false)
        -- another character of the account
        addon.Store.BindCharacter("B-R")
        harness.equal(addon.Wallet.Balance("B-R"), 20 * 10000, "a fresh 20g")
        harness.equal(addon.Items.Count("trap"), 0)
        harness.equal(addon.Items.ClaimGift("trapFinal"), 1, "its own gift")
        harness.equal(addon.AzeCaught.Settings().notify, false, "the settings are the account's")
        addon.Store.BindCharacter("A-R")
        harness.equal(addon.Items.Count("trap"), 2, "the first one unchanged")
        harness.equal(addon.Wallet.Balance("A-R"), 20 * 10000 + 50000 - 500)
    end,

    ["characters: what is keyed by another name stays with it: open arena fights, pending stakes"] = function(harness)
        local addon = harness.addon({ now = NOW })
        -- "B-R" logs in first, but the old state was last used by "A-R" (its challenge) and "C-R" (its Dash stake)
        local claimer = harness.load(addon, schema3(), "B-R")
        harness.equal(claimer.caught.items.trap, 2, "B takes the old state")
        harness.equal(claimer.caught.arena, nil, "but not A's open challenge")
        harness.equal(claimer.survivorPending, nil); harness.equal(claimer.dashPending, nil)
        harness.equal(addon.Wallet.Balance("B-R"), 20 * 10000 + 50000, "no stake of another character counts against B")
        addon.Store.BindCharacter("A-R")
        local challenge = addon.Store.Character().caught.arena.ch["A-R#100"]
        harness.truthy(challenge and challenge.wg == 30000, "A's challenge and its wager are A's, not wiped")
        harness.equal(addon.Store.Character().survivorPending.c, 500)
        addon.Store.BindCharacter("C-R")
        harness.equal(addon.Store.Character().dashPending.c, 700)
    end,

    ["characters: a state sanitized again under its own name keeps its open fights"] = function(harness)
        local addon = harness.addon({ now = NOW })
        harness.load(addon, schema3(), "A-R")
        addon.Store.BindCharacter("B-R")
        addon.Store.BindCharacter("A-R")   -- a later login of A: its state is checked with A as the owner
        harness.truthy(addon.Store.Character().caught.arena.ch["A-R#100"], "still there")
    end,

    ["characters: lines written before the bind land in the bound character, not the last session's"] = function(harness)
        local addon = harness.addon({ now = NOW })
        local saved = schema3()
        local loaded = addon.Store.Init(saved)
        harness.equal(loaded.me, nil, "the saved name is not trusted before the login")
        addon.AzeCaught.Journal("INFORMATION", "test.early", "an early line", {})
        harness.equal(addon.Store.IsOwnCharacter("A-R"), false, "nothing was written into a character yet")
        addon.Store.BindCharacter("B-R")
        local journal = table.concat(addon.AzeCaught.State().journal, "\n")
        harness.truthy(journal:find("an early line", 1, true), "merged into B")
        harness.truthy(journal:find("the character's state was bound", 1, true))
    end,

    ["characters: a name completed after login moves the state; nothing is split or claimed twice"] = function(harness)
        local addon = harness.addon({ now = NOW })
        harness.load(addon, schema3(), "A")
        harness.equal(addon.Items.Count("trap"), 2)
        harness.truthy(addon.Store.RenameCharacter("A", "A-R"))
        harness.equal(addon.Store.db.me, "A-R")
        harness.equal(addon.Store.IsOwnCharacter("A"), false)
        harness.equal(addon.Items.Count("trap"), 2, "the state followed the name")
        -- both names have state: the full name's stays, the early one only gives its journal lines
        addon.Store.BindCharacter("A")
        addon.Items.Inventory().meat = 1
        harness.truthy(addon.Store.RenameCharacter("A", "A-R"))
        harness.equal(addon.Items.Count("trap"), 2); harness.equal(addon.Items.Count("meat"), 0)
        -- an empty state under the full name gives way to the early one
        local fresh = harness.addon({ now = NOW })
        harness.load(fresh, schema3(), "Z")
        fresh.Store.db.characters["Z-R"] = {}
        fresh.Store.RenameCharacter("Z", "Z-R")
        harness.equal(fresh.Items.Count("trap"), 2)
    end,

    ["characters: read-only sessions migrate and bind nothing"] = function(harness)
        local addon = harness.addon({ now = NOW })
        local saved = { schema = 5, games = {}, caught = { items = { trap = 1 } } }
        local kept, status = addon.Store.Init(saved)
        harness.equal(status, "newer"); harness.truthy(kept == saved)
        harness.truthy(addon.Store.BindCharacter("A-R"))
        harness.equal(saved.characters, nil); harness.equal(saved.caught.items.trap, 1, "the file is untouched")
    end,

    ["characters: own records survive a prune and /gg clean, and are shown only in their guild"] = function(harness)
        local addon = harness.addon({ now = NOW })
        harness.load(addon, { schema = 4, games = { ["A-R"] = record("A-R"), ["Alt-R"] = record("Alt-R"), ["Peer-R"] = record("Peer-R") },
            characters = { ["Alt-R"] = { caught = { collection = {} } } } }, "A-R")
        addon.Store.Prune({ ["A-R"] = true }, "A-R")
        harness.truthy(addon.Games.Get("Alt-R"), "the alt's record (its casino results) is kept")
        harness.equal(addon.Games.Get("Peer-R"), nil, "a stranger outside the roster is pruned")
        harness.equal(addon.Games.AllRecords()["Alt-R"], nil, "but the alt is not shown in this guild")
        addon.Store.Prune({ ["A-R"] = true, ["Alt-R"] = true }, "A-R")
        harness.truthy(addon.Games.AllRecords()["Alt-R"], "shown when it is in this guild")
        addon.Games.Put(record("Peer-R"))
        harness.equal(addon.Store.Clean(), 1, "clean removes only the stranger")
        harness.truthy(addon.Games.Get("Alt-R")); harness.truthy(addon.Games.Get("A-R"))
    end,

    ["characters: garbage character entries are dropped on load, never a Lua error"] = function(harness)
        local addon = harness.addon({ now = NOW })
        local _, _, whole = harness.load(addon, { schema = 4, games = {},
            characters = { ["A-R"] = "x", [5] = {}, ["B-R"] = { caught = "junk", runner = 7, survivorPending = { name = "X-R", c = 5 } } },
            legacy = "nope" }, "B-R")
        harness.equal(whole.characters[5], nil); harness.equal(whole.legacy, nil)
        harness.equal(type(whole.characters["B-R"].caught), "table")
        harness.equal(whole.characters["B-R"].survivorPending, nil, "a stake mark of another name is dropped")
        harness.equal(addon.Wallet.Balance("B-R"), 20 * 10000)
    end,
}
