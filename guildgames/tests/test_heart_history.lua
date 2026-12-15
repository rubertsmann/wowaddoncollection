-- The hearts history: every heart change booked in the companion's own ledger (care, neglect merged, the medallion),
-- capped, repaired on load, local only; the rows of the history window and its column layout.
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

local function catch(addon, npc, serial)
    local AzeCaught = addon.AzeCaught
    local guid = ("Creature-0-1-2-3-%d-%08X"):format(npc, serial)
    AzeCaught.lastThrowAt = nil
    assert(AzeCaught.Throw({ guid = guid, health = 0.1, name = "Npc" .. npc, level = 10 }, 10, serial * 10, NOW))
    AzeCaught.forceNextCatch = true
    assert(assert(AzeCaught.OnDeath(guid, ME, serial * 10 + 1, NOW, function() return 0.99 end)).caught, "caught")
    for _, companion in pairs(AzeCaught.State().roster) do
        if companion.npc == npc then return companion end
    end
end

-- `seconds` of active time in 5 s ticks, moving the server clock along
local function live(harness, addon, seconds)
    for _ = 1, seconds / 5 do
        harness.clock = harness.clock + 5
        addon.AzeCaught.Tick(5, harness.clock)
    end
end

return {
    ["hearts history: a medallion and a care action are booked with time, reason and the hearts after"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        local companion = catch(addon, 101, 1)
        companion.hearts = 4
        addon.Items.Give("heartMedallion", "test")
        assert(addon.Items.Use("heartMedallion", { myName = ME, now = NOW }))
        companion.hunger = 40; companion.zones.hunger = AzeCaught.ZoneOf(companion, "hunger")
        addon.Wallet.Earn(ME, 10 * 10000, "dev", NOW)
        local result = assert(AzeCaught.Care("feed", ME, NOW))
        local ledger = AzeCaught.HeartLedger(companion.uid)
        harness.equal(#ledger, result.hearts > 0 and 2 or 1)
        harness.equal(ledger[1].r, "heartMedallion"); harness.equal(ledger[1].d, 1); harness.equal(ledger[1].a, 5)
        harness.equal(ledger[1].t, NOW)
        if result.hearts > 0 then
            harness.equal(ledger[2].r, "feed"); harness.equal(ledger[2].d, result.hearts); harness.equal(ledger[2].a, 5 + result.hearts)
        end
        local rows = addon.Model.HeartHistory(companion.uid)
        harness.equal(rows[#rows].text, addon.Items.Get("heartMedallion").name, "newest first: the medallion is the oldest")
        harness.equal(rows[#rows].delta, 1); harness.equal(rows[#rows].after, 5)
    end,

    ["hearts history: neglect losses in a row share one line with a count; a later stretch starts a new line"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        local companion = catch(addon, 101, 1)
        companion.thirst = 1; companion.zones.thirst = AzeCaught.ZoneOf(companion, "thirst")
        companion.hunger, companion.affection, companion.energy = 100, 100, 100
        live(harness, addon, 3 * AzeCaught.NEGLECT_STEP)
        local ledger = AzeCaught.HeartLedger(companion.uid)
        harness.equal(#ledger, 1, "three losses, one line")
        harness.equal(ledger[1].r, "neglect"); harness.equal(ledger[1].d, -3); harness.equal(ledger[1].n, 3)
        harness.equal(ledger[1].a, companion.hearts)
        local text = addon.Model.HeartHistory(companion.uid)[1].text
        harness.truthy(text:find("(x3)", 1, true), text)
        -- a care pause longer than the merge gap: the next loss is a new line
        companion.thirst = 100; companion.zones.thirst = "ok"
        live(harness, addon, AzeCaught.HEART_MERGE_GAP + 60)
        companion.thirst = 1; companion.zones.thirst = AzeCaught.ZoneOf(companion, "thirst")
        companion.hunger, companion.affection, companion.energy = 100, 100, 100
        live(harness, addon, AzeCaught.NEGLECT_STEP)
        ledger = AzeCaught.HeartLedger(companion.uid)
        harness.equal(#ledger, 2); harness.equal(ledger[2].n, nil); harness.equal(ledger[2].d, -1)
    end,

    ["hearts history: each companion has its own ledger, capped at the newest entries"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        local first, second = catch(addon, 101, 1), catch(addon, 102, 2)
        for _ = 1, AzeCaught.HEART_LEDGER + 5 do assert(AzeCaught.GiveHearts(1, "heartMedallion", first.uid)) end
        assert(AzeCaught.GiveHearts(1, "heartMedallion", second.uid))
        local ledger = AzeCaught.HeartLedger(first.uid)
        harness.equal(#ledger, AzeCaught.HEART_LEDGER)
        harness.equal(ledger[#ledger].a, AzeCaught.HEART_LEDGER + 5, "the newest kept")
        harness.equal(ledger[1].a, 6, "the oldest 5 dropped")
        harness.equal(#AzeCaught.HeartLedger(second.uid), 1)
        harness.equal(#AzeCaught.HeartLedger("nope"), 0)
    end,

    ["hearts history: a corrupt ledger is repaired entry by entry; the ledger is never published"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught = addon.AzeCaught
        harness.equal(AzeCaught.CleanHeartLedger("x"), nil)
        local clean = AzeCaught.CleanHeartLedger({
            { t = NOW, d = 1, r = "feed", a = 3 },
            { t = NOW, d = 0, r = "feed", a = 3 },             -- no change
            { t = -1, d = 1, r = "feed", a = 3 },              -- bad time
            { t = NOW, d = 1, r = "<b>", a = 3 },              -- bad reason
            { t = NOW, d = 1, r = ("x"):rep(40), a = 3 },     -- reason too long
            { t = NOW, d = 1.5, r = "feed", a = 3 },           -- a fraction
            { t = NOW, d = -2, r = "neglect", a = 1, n = 2 },
            { t = NOW, d = -2, r = "neglect", a = 1, n = 1 },  -- a merged line counts 2 or more
            "garbage",
            { t = NOW, d = 1, r = "oldItem", a = 2 },          -- an unknown but well-formed reason is kept
        })
        harness.equal(#clean, 3)
        harness.equal(clean[2].n, 2); harness.equal(clean[3].r, "oldItem")
        harness.equal(addon.Model.HeartReasonText(clean[3]), "oldItem")
        local long = {}
        for index = 1, 80 do long[index] = { t = NOW + index, d = 1, r = "feed", a = index } end
        clean = AzeCaught.CleanHeartLedger(long)
        harness.equal(#clean, AzeCaught.HEART_LEDGER); harness.equal(clean[#clean].a, 80)
        -- through the load: the companion keeps a valid ledger
        local companion = catch(addon, 101, 1)
        assert(AzeCaught.GiveHearts(1, "heartMedallion", companion.uid))
        table.insert(companion.hl, 1, { t = "x" })
        addon.AzeCaught.SanitizePersisted(addon.Store.Character(), ME)
        local reloaded = AzeCaught.State().roster[companion.uid]
        harness.equal(#reloaded.hl, 1); harness.equal(reloaded.hl[1].r, "heartMedallion")
        -- the guild record carries no ledger
        local section = AzeCaught.BuildSection()
        harness.equal(section.c and section.c.hl, nil)
    end,

    ["hearts history: the window's columns sit side by side inside the list; list and note fit the window"] = function(harness)
        local addon = fresh(harness)
        local view = setmetatable({ Events = { On = function() end } }, { __index = addon })
        assert(loadfile("UI/HeartHistory.lua"))("GuildGames", view)
        local History = view.HeartHistory
        local right = 0
        for _, key in ipairs({ "when", "what", "delta", "after" }) do
            local column = History.COLUMNS[key]
            harness.truthy(column[1] >= right, key .. " starts after the previous column ends")
            right = column[1] + column[2]
        end
        harness.truthy(right <= History.LIST_WIDTH, "the last column ends inside the list")
        local ROW_HEIGHT = 20   -- LibGuildSync Widgets.ROW_HEIGHT
        harness.truthy(History.LIST_TOP + ROW_HEIGHT * History.ROWS + 8 <= History.HEIGHT, "the list fits the window")
    end,
}
