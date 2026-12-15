-- The Heart Medallion: +1 heart for the shown companion, refusals that keep it, at most 2 bought per day, the stored
-- daily counter repaired on load, rewards not counted.
local NOW = 1794873600
local DAY = 86400
local ME = "Me-R"

local function fresh(harness, gold)
    local addon = harness.addon({ now = NOW })
    addon.Store.db.me = ME
    addon.AzeCaught.throws, addon.AzeCaught.rolled, addon.AzeCaught.thrown, addon.AzeCaught.lastThrowAt = {}, {}, {}, nil
    addon.AzeCaught.again, addon.AzeCaught.forceNextCatch = {}, false
    addon.AzeCaught.State().firstCatchDone = true
    if gold then addon.Wallet.Earn(ME, gold * 10000, "dev", NOW) end
    return addon
end

-- catches NPC `npc` once through the real throw and roll; returns its companion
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

local function heartLines(addon)
    return addon.AzeCaught.JournalLines(50, "hearts changed")
end

return {
    ["heart medallion: the shop entry (care group, 200 AzeCoin, 2 a day)"] = function(harness)
        local item = fresh(harness).Items.Get("heartMedallion")
        harness.truthy(item, "in the catalog")
        harness.equal(item.group, "care"); harness.equal(item.kind, "heart")
        harness.equal(item.price, 200 * 10000); harness.equal(item.hearts, 1); harness.equal(item.daily, 2)
        harness.equal(item.unlisted, nil, "sold in the shop")
    end,

    ["heart medallion: a use gives the shown companion +1 heart through the journal, the others keep theirs"] = function(harness)
        local addon = fresh(harness, 1000)
        local AzeCaught, Items = addon.AzeCaught, addon.Items
        local first, second = catch(addon, 101, 1), catch(addon, 102, 2)
        harness.truthy(AzeCaught.IsActive(first.uid) and AzeCaught.IsActive(second.uid), "both active")
        assert(AzeCaught.SetShown(second.uid))
        first.hearts, second.hearts = 5, 7
        harness.equal(Items.Buy("heartMedallion", ME, NOW), 1)
        local ok, result = Items.Use("heartMedallion", { myName = ME, now = NOW })
        harness.truthy(ok, "used")
        harness.equal(result.before, 7); harness.equal(result.after, 8)
        harness.equal(second.hearts, 8, "the shown one"); harness.equal(first.hearts, 5, "not the other one")
        harness.equal(Items.Count("heartMedallion"), 0, "used up")
        local lines = heartLines(addon)
        harness.truthy(lines[#lines]:find("reason=heartMedallion", 1, true), "journal reason: " .. tostring(lines[#lines]))
        -- an explicit uid targets that active companion
        Items.Give("heartMedallion", "test")
        harness.truthy(Items.Use("heartMedallion", { myName = ME, now = NOW, uid = first.uid }))
        harness.equal(first.hearts, 6)
    end,

    ["heart medallion: refused and kept without a companion, read-only, at the heart maximum; asleep is fine"] = function(harness)
        local addon = fresh(harness)
        local AzeCaught, Items = addon.AzeCaught, addon.Items
        Items.Give("heartMedallion", "test")
        harness.equal(select(2, Items.Use("heartMedallion", { myName = ME, now = NOW })), "none", "no companion")
        local companion = catch(addon, 101, 1)
        companion.hearts = AzeCaught.MAXIMUM_HEARTS
        harness.equal(select(2, Items.Use("heartMedallion", { myName = ME, now = NOW })), "maximum")
        harness.equal(companion.hearts, AzeCaught.MAXIMUM_HEARTS)
        harness.equal(#heartLines(addon), 0, "no heart line for a refusal")
        companion.hearts = 0
        addon.Store.db.readonly = true
        harness.equal(select(2, Items.Use("heartMedallion", { myName = ME, now = NOW })), "readonly")
        addon.Store.db.readonly = false
        harness.equal(Items.Count("heartMedallion"), 1, "kept through every refusal")
        companion.asleep = 600
        harness.truthy(Items.Use("heartMedallion", { myName = ME, now = NOW }), "a sleeping companion gets it")
        harness.equal(companion.hearts, 1)
    end,

    ["heart medallion: 2 bought per day, the 3rd is refused, the next day counts from 0, rewards are not counted"] = function(harness)
        local addon = fresh(harness, 2000)
        local Items = addon.Items
        harness.equal(Items.DailyLeft("heartMedallion", NOW), 2)
        harness.equal(Items.DailyLeft("meat", NOW), nil, "no limit on other items")
        harness.equal(Items.Buy("heartMedallion", ME, NOW), 1)
        harness.equal(Items.Buy("heartMedallion", ME, NOW + 60), 2)
        harness.equal(Items.DailyLeft("heartMedallion", NOW), 0)
        local balance = addon.Wallet.Balance(ME)
        harness.equal(select(2, Items.Buy("heartMedallion", ME, NOW + 120)), "daily")
        harness.equal(Items.BuyRefusal("heartMedallion", ME, NOW + 120), "daily")
        harness.equal(addon.Wallet.Balance(ME), balance, "nothing spent on the refusal")
        -- using them does not give the purchases back
        assert(Items.Use("heartMedallion", { myName = ME, now = NOW }) == nil)   -- no companion: kept
        harness.equal(Items.DailyLeft("heartMedallion", NOW), 0)
        -- rewards: neither counted nor limited
        harness.truthy(Items.Give("heartMedallion", "challenge"))
        harness.equal(Items.Count("heartMedallion"), 3)
        harness.equal(Items.BoughtToday("heartMedallion", NOW), 2)
        -- the next UTC day
        local nextDay = (math.floor(NOW / DAY) + 1) * DAY
        harness.equal(Items.DailyLeft("heartMedallion", nextDay - 1), 0, "still today one second before midnight")
        harness.equal(Items.DailyLeft("heartMedallion", nextDay), 2, "a new day")
        harness.equal(Items.Buy("heartMedallion", ME, nextDay), 4)
        harness.equal(Items.BoughtToday("heartMedallion", nextDay), 1)
        harness.equal(Items.BoughtToday("heartMedallion", NOW), 0, "only one day is kept")
    end,

    ["heart medallion: a corrupt daily counter is repaired on load and never blocks buying"] = function(harness)
        local addon = fresh(harness, 2000)
        local Items = addon.Items
        local day = addon.Wallet.DayOf(NOW)
        local cases = {
            { "a string", "x", nil },
            { "no day", { counts = { heartMedallion = 2 } }, nil },
            { "a bad day", { day = -5, counts = {} }, nil },
            { "counts not a table", { day = day, counts = 7 }, {} },
            { "unknown id, unlimited id, too many, negative, fraction",
              { day = day, counts = { nope = 1, meat = 1, heartMedallion = 99 } }, {} },
            { "negative", { day = day, counts = { heartMedallion = -1 } }, {} },
            { "a fraction", { day = day, counts = { heartMedallion = 1.5 } }, {} },
            { "kept when valid", { day = day, counts = { heartMedallion = 1 } }, { heartMedallion = 1 } },
        }
        for _, case in ipairs(cases) do
            local caught = { bought = case[2] }
            local repaired = Items.SanitizePersisted(caught)
            if case[3] == nil then
                harness.equal(caught.bought, nil, case[1] .. ": dropped")
                harness.truthy(repaired, case[1] .. ": repaired")
            else
                harness.equal(caught.bought.day, day, case[1] .. ": day")
                local count = 0
                for id, n in pairs(caught.bought.counts) do count = count + 1; harness.equal(n, case[3][id], case[1] .. " " .. id) end
                for _ in pairs(case[3]) do count = count - 1 end
                harness.equal(count, 0, case[1] .. ": the same ids")
            end
        end
        -- a live state with garbage still lets me buy
        addon.AzeCaught.State().bought = "garbage"
        harness.equal(Items.DailyLeft("heartMedallion", NOW), 2)
        harness.equal(Items.Buy("heartMedallion", ME, NOW), 1)
        harness.equal(Items.BoughtToday("heartMedallion", NOW), 1)
    end,
}
