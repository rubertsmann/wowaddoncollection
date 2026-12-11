-- The daily spellbook shop: 8 offers per UTC day, the same for everyone, each once per character per day.
local DAY = 86400
local NOW = 1794873600 + 3600   -- 01:00 UTC
local C = 10000
local ME = "Me-R"

local function fresh(harness, now)
    local addon = harness.addon({ now = now or NOW })
    addon.Store.db.me = ME
    return addon
end

local function rich(addon, amount)
    addon.Wallet.Earn(ME, amount or 5000 * C, "test", addon.Utility.Now(), "test")
end

return {
    ["book shop: same day same offers on every client; rarity per slot; no repeats; another day differs"] = function(harness)
        local first, second = fresh(harness), fresh(harness)
        local day = first.BookShop.Today(NOW)
        harness.equal(day, math.floor(NOW / DAY))
        local offers, again = first.BookShop.Offers(day), second.BookShop.Offers(day)
        harness.equal(#offers, 8)
        local seen = {}
        for index, offer in ipairs(offers) do
            harness.equal(offer.slot, index)
            harness.equal(offer.ability.id, again[index].ability.id, "same offer on another client")
            harness.truthy(not seen[offer.ability.id], "no repeat"); seen[offer.ability.id] = true
            harness.truthy(first.Items.Get(offer.bookID), "a known book")
            local inRow = (index - 1) % 4 + 1
            local expected = inRow <= 2 and "common" or inRow == 3 and "rare"
                or (first.BookShop.IsLegendaryDay(day) and "legendary" or "epic")
            harness.equal(offer.ability.rarity, expected, "slot " .. index)
            harness.equal(offer.price, first.DuelAbilities.RARITIES[expected].bookPrice * C)
        end
        local differs = false
        for offset = 1, 5 do
            for index, offer in ipairs(first.BookShop.Offers(day + offset)) do
                if offer.ability.id ~= offers[index].ability.id then differs = true end
            end
        end
        harness.truthy(differs, "other days offer other books")
        harness.equal(first.BookShop.SecondsLeft(NOW), DAY - 3600)
    end,

    ["book shop: slots 1-4 offer what the four-book shop offered, on normal and legendary days; marks 5-8 are kept"] = function(harness)
        local addon = fresh(harness)
        local BookShop = addon.BookShop
        local eight = BookShop.SLOTS
        local legendaryDays = 0
        for day = 20000, 20060 do
            local now = BookShop.Offers(day)
            BookShop.SLOTS = { eight[1], eight[2], eight[3], eight[4] }
            local before = BookShop.Offers(day)
            BookShop.SLOTS = eight
            for index = 1, 4 do harness.equal(now[index].ability.id, before[index].ability.id, "day " .. day .. " slot " .. index) end
            if BookShop.IsLegendaryDay(day) then legendaryDays = legendaryDays + 1 end
        end
        harness.truthy(legendaryDays > 0, "a legendary day was compared")
        local caught = { bookShop = { d = 20000, b = { [5] = true, [8] = true, [9] = true } } }
        harness.equal(BookShop.SanitizePersisted(caught), true, "slot 9 is dropped")
        harness.equal(caught.bookShop.b[5], true)
        harness.equal(caught.bookShop.b[8], true)
        harness.equal(caught.bookShop.b[9], nil)
    end,

    ["book shop: legendary about 1 in 7 over 700 days; retired abilities are never offered (RF2)"] = function(harness)
        local addon = fresh(harness)
        local legendary = 0
        for day = 20000, 20699 do
            if addon.BookShop.IsLegendaryDay(day) then
                legendary = legendary + 1
                local offers = addon.BookShop.Offers(day)
                harness.equal(offers[4].ability.rarity, "legendary")
                harness.equal(offers[8].ability.rarity, "legendary")
                harness.truthy(offers[4].ability.id ~= offers[8].ability.id, "two different legendary books")
            end
        end
        harness.truthy(legendary >= 70 and legendary <= 130, "legendary days: " .. legendary)
        for _, entry in ipairs(addon.DuelAbilities.LIST) do
            if entry.rarity == "rare" then entry.retired = true end
        end
        for day = 20000, 20030 do
            local offers = addon.BookShop.Offers(day)
            harness.equal(#offers, 6, "no rare left: both rare slots are out")
            for _, offer in ipairs(offers) do harness.truthy(not offer.ability.retired) end
        end
    end,

    ["book shop: buy once per day, price from the wallet, a new day resets, the old day's card is refused (RF1, RF3)"] = function(harness)
        local addon = fresh(harness)
        local BookShop, Items, Wallet = addon.BookShop, addon.Items, addon.Wallet
        local day = BookShop.Today(NOW)
        harness.equal(select(1, BookShop.Buy(day, 1, ME, NOW)), nil)
        harness.equal(select(2, BookShop.Buy(day, 1, ME, NOW)), "funds")
        rich(addon)
        local before = Wallet.Balance(ME)
        local offer = assert(BookShop.Buy(day, 3, ME, NOW))
        harness.equal(Wallet.Balance(ME), before - 300 * C)
        harness.equal(Items.Count(offer.bookID), 1)
        harness.equal(BookShop.Sold(day, 3), true)
        harness.equal(select(2, BookShop.Buy(day, 3, ME, NOW + 60)), "sold")
        harness.equal(select(2, BookShop.Buy(day, 9, ME, NOW)), "slot")
        -- the card was built yesterday: refused after midnight
        harness.equal(select(2, BookShop.Buy(day, 1, ME, NOW + DAY)), "changed")
        -- a new day: the marks of the old one count as none, every slot sells again
        harness.equal(BookShop.Sold(day + 1, 3), false)
        assert(BookShop.Buy(day + 1, 3, ME, NOW + DAY))
        harness.equal(BookShop.Sold(day, 3), false, "yesterday's marks are gone")
        -- saved data: a bad mark is dropped, a good one stays
        local caught = addon.AzeCaught.State()
        caught.bookShop.b[9] = true; caught.bookShop.b[2] = "yes"
        harness.equal(BookShop.SanitizePersisted(caught), true)
        harness.equal(caught.bookShop.b[3], true); harness.equal(caught.bookShop.b[9], nil); harness.equal(caught.bookShop.b[2], nil)
        caught.bookShop = "junk"
        harness.equal(BookShop.SanitizePersisted(caught), true)
        harness.equal(BookShop.Sold(day + 1, 3), false)
    end,

    ["book shop: the legendary badge shows until the Shop was opened that day"] = function(harness)
        local addon = fresh(harness)
        local BookShop = addon.BookShop
        local legendaryDay
        for day = 20500, 20600 do if BookShop.IsLegendaryDay(day) then legendaryDay = day break end end
        local now = legendaryDay * DAY + 100
        harness.equal(BookShop.LegendaryUnseen(now), true)
        BookShop.MarkSeen(now)
        harness.equal(BookShop.LegendaryUnseen(now), false)
        harness.equal(BookShop.LegendaryUnseen((legendaryDay + 1) * DAY), false, "no legendary: no badge")
        BookShop.devOffset = 1
        harness.equal(BookShop.Today(now), legendaryDay + 1, "the dev preview shifts the day")
        BookShop.devOffset = 0
    end,

    ["book shop: on a legendary day slot 8 offers a boss book and slot 4 a catalog legendary, never mixed"] = function(harness)
        local addon = harness.addon()
        local BookShop = addon.BookShop
        local legendaryDays, bosses = 0, {}
        for day = 20000, 20700 do
            local offers = BookShop.Offers(day)
            for _, offer in ipairs(offers) do
                if offer.slot ~= BookShop.BOSS_SLOT or not BookShop.IsLegendaryDay(day) then
                    harness.truthy(not offer.ability.boss, ("day %d slot %d: no boss book"):format(day, offer.slot))
                end
            end
            if BookShop.IsLegendaryDay(day) then
                legendaryDays = legendaryDays + 1
                local boss = offers[8].ability
                harness.truthy(boss.boss, ("day %d slot 8: a boss book"):format(day))
                harness.equal(offers[8].price, addon.DuelAbilities.RARITIES.legendary.bookPrice * 10000)
                bosses[boss.id] = true
                harness.truthy(not offers[4].ability.boss, ("day %d slot 4: a catalog legendary"):format(day))
            end
        end
        harness.truthy(legendaryDays >= 80, "legendary days: " .. legendaryDays)
        harness.truthy(addon.Utility.Count(bosses) >= 40, "the boss books vary: " .. addon.Utility.Count(bosses))
    end,
}
