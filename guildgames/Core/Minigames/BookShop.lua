local addonName, addon = ...

-- The daily spellbook shop: 10 offers per server day (UTC), the same for every member with the same catalog: every
-- rarity every day, more of the lower ones (5 common, 2 rare, 2 epic, 1 legendary); on about one day in seven the
-- second epic slot offers a dungeon boss's book instead. Each offer can be bought once per character per day;
-- the bought marks live in db.caught.bookShop and count only for their day. Pure Lua; the Shop view shows it.
---@class BookShopModule
local BookShop = {}
addon.BookShop = BookShop

local SECONDS_PER_DAY = 86400
local COIN = 10000   -- Games.COIN

BookShop.SLOTS = { "common", "common", "common", "common", "common", "rare", "rare", "epic", "epic", "legendary" }   -- each offer's rarity
BookShop.BOSS_SLOT = 9                                     -- on a legendary day: a dungeon boss's book (the boss moves)
BookShop.LEGENDARY_EVERY = 7                               -- a legendary day: the day's seed % this is 0
BookShop.devOffset = 0                                     -- dev build: days added to today (preview another day)

---@class BookOffer
---@field slot integer
---@field ability DuelAbility
---@field bookID string
---@field price integer base units

-- The shop day of `now`: days since 1970-01-01 UTC (plus the dev preview offset).
---@param now integer server time
---@return integer
function BookShop.Today(now) return math.floor((tonumber(now) or 0) / SECONDS_PER_DAY) + BookShop.devOffset end

-- Seconds until the next day's books (UTC midnight).
---@param now integer
---@return integer
function BookShop.SecondsLeft(now) return SECONDS_PER_DAY - math.floor(tonumber(now) or 0) % SECONDS_PER_DAY end

-- Whether `day` offers a dungeon boss's book (in BOSS_SLOT; the gold star on the shop flap).
---@param day integer
---@return boolean
function BookShop.IsLegendaryDay(day) return addon.Duel.Seed("books:" .. day) % BookShop.LEGENDARY_EVERY == 0 end

-- The offers of `day`, slot order. A slot's pick is the seed of day and slot over the teachable abilities of its
-- rarity in catalog order (on a legendary day: BOSS_SLOT over the boss moves, at the legendary price); one already
-- offered that day gives way to the next in the list. A rarity without a teachable ability leaves its slot out.
-- Legendary days are the days whose seed is a multiple of LEGENDARY_EVERY, and the slot's seed keeps that pattern: the
-- boss pick drops it first, or a pool of a multiple of LEGENDARY_EVERY moves would only ever show a seventh of them.
---@param day integer
---@return BookOffer[]
function BookShop.Offers(day)
    local DuelAbilities, offers, taken = addon.DuelAbilities, {}, {}
    for slot, rarity in ipairs(BookShop.SLOTS) do
        local boss = slot == BookShop.BOSS_SLOT and BookShop.IsLegendaryDay(day)
        if boss then rarity = "legendary" end
        local pool = boss and DuelAbilities.BossMoves() or DuelAbilities.OfRarity(rarity)
        local seed = addon.Duel.Seed("books:" .. day .. ":" .. slot)
        if boss then seed = math.floor(seed / BookShop.LEGENDARY_EVERY) end
        local start = seed % math.max(1, #pool)
        for step = 0, #pool - 1 do
            local ability = pool[(start + step) % #pool + 1]
            if not taken[ability.id] then
                taken[ability.id] = true
                offers[#offers + 1] = { slot = slot, ability = ability, bookID = addon.Items.BookID(ability.id),
                    price = DuelAbilities.RARITIES[rarity].bookPrice * COIN }
                break
            end
        end
    end
    return offers
end

---@class BookShopState
---@field d integer|nil the day the bought marks belong to
---@field b table<integer, true> bought slots of day d
---@field seen integer|nil the last day the Shop was opened (the legendary badge)

---@return BookShopState
function BookShop.State()
    local caught = addon.AzeCaught.State()
    if type(caught.bookShop) ~= "table" then caught.bookShop = { b = {} } end
    if type(caught.bookShop.b) ~= "table" then caught.bookShop.b = {} end
    return caught.bookShop
end

-- Whether offer `slot` of `day` was bought by this character (marks of another day count as none).
---@param day integer
---@param slot integer
---@return boolean
function BookShop.Sold(day, slot)
    local state = addon.AzeCaught.State().bookShop
    return type(state) == "table" and state.d == day and type(state.b) == "table" and state.b[slot] == true or false
end

-- Why offer `slot` of `day` cannot be bought now, or nil: "changed" (the day is over), "slot", "sold", "readonly",
-- "stack", "funds".
---@param day integer the day the offer was shown for
---@param slot any
---@param myName string|nil
---@param now integer
---@return string|nil
---@return BookOffer|nil
function BookShop.BuyRefusal(day, slot, myName, now)
    if day ~= BookShop.Today(now) then return "changed" end
    local offer
    for _, candidate in ipairs(BookShop.Offers(day)) do if candidate.slot == slot then offer = candidate end end
    if not offer then return "slot" end
    if BookShop.Sold(day, slot) then return "sold", offer end
    if addon.Store.db.readonly then return "readonly", offer end
    if addon.Items.Count(offer.bookID) >= addon.Items.MAXIMUM_STACK then return "stack", offer end
    if offer.price > addon.Wallet.Balance(myName) then return "funds", offer end
    return nil, offer
end

-- Buys offer `slot` of `day`: the price is spent (ledger kind "shop"), the book goes to the inventory, the slot is
-- sold for the day. Returns the offer, or nil and the refusal (BookShop.BuyRefusal).
---@param day integer
---@param slot integer
---@param myName string|nil
---@param now integer
---@return BookOffer|nil
---@return string|nil reason
function BookShop.Buy(day, slot, myName, now)
    local refusal, offer = BookShop.BuyRefusal(day, slot, myName, now)
    if refusal or not offer then
        addon.AzeCaught.Journal("DEBUG", "books.buy", "a spellbook purchase was refused", { day = day, slot = tostring(slot), reason = refusal })
        return nil, refusal
    end
    local balance, problem = addon.Wallet.Spend(myName, offer.price, "shop", now, offer.bookID)
    if not balance then return nil, problem end
    local state = BookShop.State()
    if state.d ~= day then state.d, state.b = day, {} end
    state.b[slot] = true
    local inventory = addon.Items.Inventory()
    inventory[offer.bookID] = addon.Items.Count(offer.bookID) + 1
    addon.AzeCaught.Journal("INFORMATION", "books.buy", "a spellbook was bought",
        { day = day, slot = slot, item = offer.bookID, price = offer.price })
    return offer
end

-- Whether today offers a legendary book the Shop was not opened for yet (the gold star on the shop flap).
---@param now integer
---@return boolean
function BookShop.LegendaryUnseen(now)
    local day = BookShop.Today(now)
    if not BookShop.IsLegendaryDay(day) then return false end
    local state = addon.AzeCaught.State().bookShop
    return not (type(state) == "table" and state.seen == day)
end

-- The Shop was opened today.
---@param now integer
function BookShop.MarkSeen(now)
    if addon.Store.db.readonly then return end
    BookShop.State().seen = BookShop.Today(now)
end

-- Re-validates db.caught.bookShop (SavedVariables are untrusted on load): a bad day, slot or mark is dropped.
-- Returns true when something had to be repaired.
---@param caught table
---@return boolean
function BookShop.SanitizePersisted(caught)
    local raw = caught.bookShop
    if raw == nil then return false end
    local SafeInteger = addon.Utility.SafeInteger
    local clean = { b = {} }
    local repaired = type(raw) ~= "table"
    if type(raw) == "table" then
        clean.d = SafeInteger(raw.d, 0, 10000000)
        clean.seen = SafeInteger(raw.seen, 0, 10000000)
        if clean.d ~= raw.d or clean.seen ~= raw.seen then repaired = true end
        for slot, mark in pairs(type(raw.b) == "table" and raw.b or {}) do
            if clean.d and SafeInteger(slot, 1, #BookShop.SLOTS) and mark == true then clean.b[slot] = true else repaired = true end
        end
    end
    caught.bookShop = clean
    return repaired
end
