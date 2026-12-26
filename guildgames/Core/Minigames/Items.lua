local addonName, addon = ...

-- AzeCaught items: the catalog of things the shop sells, the inventory (db.caught.items: id -> count) and the running
-- boosts (db.caught.boosts: id -> server time the boost ends). Pure Lua: buying spends from the wallet, using an item
-- runs the effect of its kind. Items are local only, nothing about them is sent to the guild.
--
-- A new item is one CATALOG entry. A new kind also needs an EFFECTS handler; a new group a GROUPS entry.
-- Ids are stored in SavedVariables: an id never changes and is never reused (a removed item's id goes to RETIRED).
---@class ItemsModule
local Items = {}
addon.Items = Items
local Text = addon.Text
local COIN = 10000   -- Games.COIN: base units per AzeCoin

Items.MAXIMUM_STACK = 99
-- care items (the bought food) stack higher: they are used up on their own (Items.AutoCare)
Items.CARE_STACK = 100
Items.MAXIMUM_ID_BYTES = 24

---@class ItemGroup
---@field id string
---@field name string display text

-- shown in this order in the shop and the inventory
---@type ItemGroup[]
Items.GROUPS = {
    { id = "catch", name = Text["Catch items"] },
    { id = "charms", name = Text["Charms"] },
    { id = "care", name = Text["Care"] },
    { id = "trinkets", name = Text["Trinkets"] },
    { id = "arena", name = Text["Arena"] },
    { id = "duel", name = Text["Duel items"] },
    { id = "games", name = Text["Games"] },
    { id = "spellbooks", name = Text["Spellbooks"] },
}

-- trap tiers: a trap catches NPCs whose classification rank is at most its tier's rank
Items.TIER_RANK = { normal = 1, elite = 2, rare = 3, worldboss = 4 }
Items.CLASS_RANK = { normal = 1, elite = 2, rare = 3, rareelite = 3, worldboss = 4 }

---@class ItemDefinition
---@field id string stable, stored in SavedVariables
---@field group string Items.GROUPS id
---@field kind "booster"|"trap"|"charm"|"trinket"|"care"|"heart"|"rest"|"arenaBuff"|"runner"|"survivor"|"battle"|"spellbook"|"bookBox" Items.EFFECTS key
-- (rest: the innkeeper's rest for the party, anywhere; bookBox: becomes a random spellbook, Items.MYSTERY_WEIGHTS)
-- (battle: used from a companion duel's Items menu; its duel effect is DuelMoves.ITEMS[id]; a battle item with `wound`
-- also works outside a duel, on the companion the Abilities view shows; spellbook: teaches its
-- ability in the Abilities view, generated from DuelAbilities by Items.RegisterBook)
---@field price integer base units (whole AzeCoin)
---@field icon string texture path
---@field name string display text
---@field effect string display text of what it does ({seconds} is the duration)
---@field duration? integer booster: seconds the boost lasts
---@field boost? "catch"|"care" booster: what it boosts ("catch": every catch roll succeeds; "care": the needs don't drop)
---@field tier? "normal"|"elite"|"rare"|"worldboss" trap: the highest classification it catches
---@field noFight? boolean trap: the NPC need not be fighting me
---@field otherFaction? boolean trap: never an NPC of my own faction
---@field stack? integer most a player can own (default MAXIMUM_STACK)
---@field charm? "reward"|"best"|"second"|"lure" charm: what the equipped charm changes
---@field value? number charm: its strength (reward/lure factor, best-moment seconds, extra throws)
---@field trinket? "autoSleep"|"fastMend"|"heartGuard" trinket: what the worn trinket does ("autoSleep": a companion whose
-- energy turns critical goes to sleep on its own, AzeCaught.AutoSleep; "fastMend": wounds heal at twice the rate,
-- Wounds.RegenPerHour; "heartGuard": the first heart a companion would lose to neglect each day is kept)
---@field fills? string[] care: the needs it fills to full
---@field stat? "atk"|"def"|"spd"|"vit" arenaBuff: the fighter stat it raises
---@field factor? number arenaBuff: the stat multiplier
---@field fights? integer arenaBuff: fights it lasts
---@field run? "shield"|"start" runner: what it does to the next run
---@field ability? string spellbook: the DuelAbilities id it teaches
---@field wound? "heal"|"revive" battle: outside a duel it heals a wounded companion or revives a fainted one (the
-- share is the duel's: the `share` of its DuelMoves.ITEMS entry)
---@field hearts? integer heart: the hearts one use gives the companion
---@field daily? integer most that can be bought per day (Wallet.DayOf); rewards (Items.Give) are not counted
---@field unlisted? true not in the Shop list (spellbooks: weekly task rewards and the book shop)

---@type ItemDefinition[]
Items.CATALOG = {
    { id = "meat", group = "catch", kind = "booster", boost = "catch", duration = 20, price = 13 * COIN,
      icon = "Interface\\Icons\\INV_Misc_Food_14", name = Text["Delicious Meat"],
      effect = Text["Every catch roll succeeds for {seconds} seconds."] },
    { id = "trap", group = "catch", kind = "trap", tier = "normal", price = 125 * COIN,
      icon = "Interface\\Icons\\Ability_Ensnare", name = Text["Magic Trap"],
      effect = Text["Catches a normal enemy at once, without a fight. Never a world boss."] },
    { id = "trapElite", group = "catch", kind = "trap", tier = "elite", price = 250 * COIN,
      icon = "Interface\\Icons\\Spell_Frost_ChainsOfIce", name = Text["Elite Magic Trap"],
      effect = Text["Catches a normal or elite enemy at once, without a fight. Never a world boss."] },
    { id = "trapRare", group = "catch", kind = "trap", tier = "rare", price = 375 * COIN,
      icon = "Interface\\Icons\\Spell_Shadow_ShadowWordDominate", name = Text["Rare Magic Trap"],
      effect = Text["Catches a normal, elite or rare enemy at once, without a fight. Never a world boss."] },
    { id = "trapFinal", group = "catch", kind = "trap", tier = "worldboss", noFight = true, otherFaction = true, stack = 1,
      price = 2500 * COIN,
      icon = "Interface\\Icons\\Spell_Shadow_SoulGem", name = Text["Final Trap"],
      effect = Text["Catches any enemy at once, even a world boss, also one that is not fighting you. Never one of your own faction."] },
    { id = "charmLuck", group = "charms", kind = "charm", charm = "reward", value = 1.10, stack = 1, price = 75 * COIN,
      icon = "Interface\\Icons\\INV_Misc_Rune_07", name = Text["Lucky Charm"],
      effect = Text["Equipped: catch rewards +10%."] },
    { id = "charmSteady", group = "charms", kind = "charm", charm = "best", value = 1.5, stack = 1, price = 75 * COIN,
      icon = "Interface\\Icons\\INV_Misc_Rune_01", name = Text["Steady Hand"],
      effect = Text["Equipped: the best moment lasts 1.5 seconds after the throw instead of 1 second."] },
    { id = "charmSecond", group = "charms", kind = "charm", charm = "second", value = 1, stack = 1, price = 75 * COIN,
      icon = "Interface\\Icons\\INV_Misc_Rune_05", name = Text["Second Chance"],
      effect = Text["Equipped: when the rope slips off (the enemy died too late), you can throw once more at it."] },
    { id = "charmLure", group = "charms", kind = "charm", charm = "lure", value = 1.25, stack = 1, price = 75 * COIN,
      icon = "Interface\\Icons\\INV_Misc_Rune_09", name = Text["Rare Lure"],
      effect = Text["Equipped: elite and rare catches pay +25%."] },
    { id = "feast", group = "care", kind = "care", fills = { "hunger", "thirst" }, stack = Items.CARE_STACK, price = 1 * COIN,
      icon = "Interface\\Icons\\INV_Misc_Food_63", name = Text["Feast"],
      effect = Text["Fills the hunger and thirst of your companion."] },
    { id = "toy", group = "care", kind = "care", fills = { "affection" }, stack = Items.CARE_STACK, price = 1 * COIN,
      icon = "Interface\\Icons\\INV_Misc_Toy_01", name = Text["Squeaky Toy"],
      effect = Text["Fills the affection of your companion."] },
    { id = "energyDrink", group = "care", kind = "care", fills = { "energy" }, stack = Items.CARE_STACK, price = 1 * COIN,
      icon = "Interface\\Icons\\INV_Drink_04", name = Text["Energy Drink"],
      effect = Text["Fills the energy of your companion."] },
    { id = "elixir", group = "care", kind = "booster", boost = "care", duration = 4 * 3600, stack = Items.CARE_STACK,
      price = 1 * COIN,
      icon = "Interface\\Icons\\INV_Potion_27", name = Text["Care Elixir"],
      effect = Text["Hunger, thirst and affection don't drop for 4 hours."] },
    { id = "heartMedallion", group = "care", kind = "heart", hearts = 1, daily = 2, price = 200 * COIN,
      icon = "Interface\\Icons\\INV_ValentinesCandy", name = Text["Heart Medallion"],
      effect = Text["Gives your companion 1 heart. At most 2 can be bought per day."] },
    { id = "sleepingBed", group = "trinkets", kind = "trinket", trinket = "autoSleep", stack = 1, price = 700 * COIN,
      icon = "Interface\\Icons\\INV_Misc_Bag_EnchantedRunecloth", name = Text["Sleeping Bed"],
      effect = Text["Worn: a companion whose energy turns critical goes to sleep on its own (no hearts). It never stops a training or a duel."] },
    { id = "surgeonSatchel", group = "trinkets", kind = "trinket", trinket = "fastMend", stack = 1, price = 700 * COIN,
      icon = "Interface\\Icons\\INV_Misc_Bag_11", name = Text["Field Surgeon's Satchel"],
      effect = Text["Worn: your companions' wounds heal twice as fast (50% per hour)."] },
    { id = "heartLocket", group = "trinkets", kind = "trinket", trinket = "heartGuard", stack = 1, price = 900 * COIN,
      icon = "Interface\\Icons\\INV_Jewelry_Necklace_01", name = Text["Heart Locket"],
      effect = Text["Worn: the first heart each companion would lose to neglect each day is kept."] },
    { id = "warPaint", group = "arena", kind = "arenaBuff", stat = "atk", factor = 1.10, fights = 3, price = 63 * COIN,
      icon = "Interface\\Icons\\Ability_Warrior_BattleShout", name = Text["War Paint"],
      effect = Text["Attack +10% for your next 3 arena fights."] },
    { id = "barkSkin", group = "arena", kind = "arenaBuff", stat = "vit", factor = 1.10, fights = 3, price = 63 * COIN,
      icon = "Interface\\Icons\\Spell_Nature_StoneClawTotem", name = Text["Bark Skin"],
      effect = Text["Health +10% for your next 3 arena fights."] },
    { id = "swiftTonic", group = "arena", kind = "arenaBuff", stat = "spd", factor = 1.25, fights = 1, price = 25 * COIN,
      icon = "Interface\\Icons\\INV_Potion_95", name = Text["Swift Tonic"],
      effect = Text["Speed +25% for your next arena fight: it nearly always acts first."] },
    { id = "campfireKit", group = "care", kind = "rest", price = 100 * COIN,
      icon = "Interface\\Icons\\Spell_Fire_Fire", name = Text["Campfire Kit"],
      effect = Text["Rests your party anywhere like at an inn: heals, revives and fills all needs."] },
    { id = "healingDraught", group = "duel", kind = "battle", wound = "heal", price = 20 * COIN,
      icon = "Interface\\Icons\\INV_Potion_54", name = Text["Healing Draught"],
      effect = Text["In a companion duel: heals your active companion by 35% of its health. Uses your turn, but comes before moves. Outside a duel: heals the companion shown in the Abilities view by 35%."] },
    { id = "greaterDraught", group = "duel", kind = "battle", wound = "heal", price = 50 * COIN,
      icon = "Interface\\Icons\\INV_Potion_53", name = Text["Greater Healing Draught"],
      effect = Text["In a companion duel: heals your active companion by 65% of its health. Uses your turn, but comes before moves. Outside a duel: heals the companion shown in the Abilities view by 65%."] },
    { id = "smellingSalts", group = "duel", kind = "battle", wound = "revive", price = 40 * COIN,
      icon = "Interface\\Icons\\INV_Misc_Dust_02", name = Text["Smelling Salts"],
      effect = Text["In a companion duel: a fainted companion of your team gets up with 25% of its health and waits on the bench. Uses your turn, but comes before moves. Outside a duel: a fainted companion shown in the Abilities view gets up with 25%."] },
    { id = "phoenixFeather", group = "duel", kind = "battle", wound = "revive", price = 90 * COIN,
      icon = "Interface\\Icons\\Spell_Holy_Resurrection", name = Text["Phoenix Feather"],
      effect = Text["In a companion duel: a fainted companion of your team gets up with 60% of its health and waits on the bench. Uses your turn, but comes before moves. Outside a duel: a fainted companion shown in the Abilities view gets up with 60%."] },
    { id = "rallyingHorn", group = "duel", kind = "battle", price = 30 * COIN,
      icon = "Interface\\Icons\\INV_Misc_Horn_01", name = Text["Rallying Horn"],
      effect = Text["In a companion duel: your active companion's attack rises by 2 stages. Uses your turn, but comes before moves."] },
    { id = "stoneskinFlask", group = "duel", kind = "battle", price = 30 * COIN,
      icon = "Interface\\Icons\\INV_Potion_67", name = Text["Stoneskin Flask"],
      effect = Text["In a companion duel: your active companion's defense rises by 2 stages. Uses your turn, but comes before moves."] },
    { id = "caltrops", group = "duel", kind = "battle", price = 25 * COIN,
      icon = "Interface\\Icons\\INV_Misc_Ammo_Bullet_01", name = Text["Throwing Caltrops"],
      effect = Text["In a companion duel: hits the opponent for physical damage (power 40) with your companion's attack. Never misses. Uses your turn, but comes before moves."] },
    { id = "purifyingSalts", group = "duel", kind = "battle", price = 25 * COIN,
      icon = "Interface\\Icons\\Spell_Holy_DispelMagic", name = Text["Purifying Salts"],
      effect = Text["In a companion duel: removes burn, poison, bleed, decay, silence and taunt from your active companion and undoes its lowered stats. Uses your turn, but comes before moves."] },
    { id = "mirrorShard", group = "duel", kind = "battle", price = 80 * COIN,
      icon = "Interface\\Icons\\INV_Misc_Gem_Crystal_01", name = Text["Mirror Shard"],
      effect = Text["In a companion duel: your active companion uses the opponent's last move, with its own strength. Not a move that charges first, not twice in a row. Uses your turn, but comes before moves."] },
    { id = "mysteryTome", group = "spellbooks", kind = "bookBox", price = 200 * COIN,
      icon = "Interface\\Icons\\INV_Misc_Book_09", name = Text["Mystery Tome"],
      effect = Text["Use: becomes a random spellbook (75% common, 20% rare, 5% epic)."] },
    { id = "dashShield", group = "games", kind = "runner", run = "shield", price = 3 * COIN,
      icon = "Interface\\Icons\\INV_Shield_06", name = Text["Dash Shield"],
      effect = Text["Your next Companion Dash run survives one hit."] },
    { id = "headStart", group = "games", kind = "runner", run = "start", price = 1 * COIN,
      icon = "Interface\\Icons\\Ability_Rogue_Sprint", name = Text["Head Start"],
      effect = Text["Your next Companion Dash run starts at 200 m (those 200 m do not count on the guild board)."] },
    { id = "bomb", group = "games", kind = "survivor", price = 25 * COIN,
      icon = "Interface\\Icons\\INV_Misc_Bomb_05", name = Text["Survivor Bomb"],
      effect = Text["Once per Companion Survivor run with a stake of at most 250 AzeCoin: clears every monster on the screen."] },
}

-- the highest stake a Survivor Bomb works in: its gain grows with the stake, its price does not
Items.BOMB_MAXIMUM_STAKE = 250 * COIN

-- a Mystery Tome's rarity roll, in this order (its expected book value stays below its price)
Items.MYSTERY_WEIGHTS = { { rarity = "common", weight = 75 }, { rarity = "rare", weight = 20 }, { rarity = "epic", weight = 5 } }

-- ids of removed items: never used again
Items.RETIRED = {}

local byID = {}
for _, item in ipairs(Items.CATALOG) do byID[item.id] = item end

---@param id any
---@return ItemDefinition|nil
function Items.Get(id) return byID[id] end

-- The spellbook item id of an ability ("flameLash" -> "tomeFlameLash").
---@param abilityID string
---@return string
function Items.BookID(abilityID) return "tome" .. abilityID:sub(1, 1):upper() .. abilityID:sub(2) end

-- Adds the spellbook of an ability to the catalog (DuelAbilities calls it for each ability when it loads).
---@param ability DuelAbility
function Items.RegisterBook(ability)
    local id = Items.BookID(ability.id)
    assert(not byID[id] and #id <= Items.MAXIMUM_ID_BYTES, "spellbook id taken or too long: " .. id)
    local item = { id = id, group = "spellbooks", kind = "spellbook", ability = ability.id, unlisted = true,
        price = addon.DuelAbilities.RARITIES[ability.rarity].bookPrice * COIN, icon = ability.icon,
        name = addon.Locale.Format(Text["Tome: {name}"], { name = ability.name }), effect = ability.description }
    Items.CATALOG[#Items.CATALOG + 1] = item
    byID[id] = item
end

-- The item's effect line with its numbers filled in.
---@param item ItemDefinition
---@return string
function Items.EffectText(item)
    return addon.Locale.Format(item.effect, { seconds = item.duration or 0 })
end

------------------------------------------------------------------ inventory

---@return table<string, integer>
function Items.Inventory()
    local caught = addon.AzeCaught.State()
    if type(caught.items) ~= "table" then caught.items = {} end
    return caught.items
end

---@param id string
---@return integer
function Items.Count(id)
    local count = Items.Inventory()[id]
    return type(count) == "number" and count or 0
end

-- Owned items of a group, catalog order: { item, count }.
---@param group string|nil nil: every group
---@return { item: ItemDefinition, count: integer }[]
function Items.Owned(group)
    local owned = {}
    for _, item in ipairs(Items.CATALOG) do
        local count = Items.Count(item.id)
        if count > 0 and (group == nil or item.group == group) then owned[#owned + 1] = { item = item, count = count } end
    end
    return owned
end

-- How many of `id` were bought on the day of `now` (db.caught.bought keeps only one day).
---@param id string
---@param now integer|nil server time (default: now)
---@return integer
function Items.BoughtToday(id, now)
    local bought = addon.AzeCaught.State().bought
    if type(bought) ~= "table" or bought.day ~= addon.Wallet.DayOf(now or addon.Utility.Now()) then return 0 end
    local count = type(bought.counts) == "table" and bought.counts[id]
    return type(count) == "number" and count or 0
end

-- How many more of a daily-limited `id` can be bought today, or nil when it has no daily limit.
---@param id string
---@param now integer|nil
---@return integer|nil
function Items.DailyLeft(id, now)
    local item = byID[id]
    if not (item and item.daily) then return nil end
    return math.max(0, item.daily - Items.BoughtToday(id, now))
end

-- Why `id` cannot be bought now, or nil: "unknown", "readonly", "unlisted", "stack", "daily", "funds".
---@param id string
---@param myName string|nil
---@param now integer|nil server time (default: now)
---@return string|nil
function Items.BuyRefusal(id, myName, now)
    local item = byID[id]
    if not item then return "unknown" end
    if addon.Store.db.readonly then return "readonly" end
    if item.unlisted then return "unlisted" end
    if Items.Count(id) >= (item.stack or Items.MAXIMUM_STACK) then return "stack" end
    if item.daily and Items.DailyLeft(id, now) <= 0 then return "daily" end
    if item.price > addon.Wallet.Balance(myName) then return "funds" end
    return nil
end

-- Counts one purchase of `id` for the day of `now` (a counter from an earlier day starts over).
---@param id string
---@param now integer
local function countPurchase(id, now)
    local caught, day = addon.AzeCaught.State(), addon.Wallet.DayOf(now)
    if type(caught.bought) ~= "table" or caught.bought.day ~= day then caught.bought = { day = day, counts = {} } end
    caught.bought.counts[id] = Items.BoughtToday(id, now) + 1
end

-- Buys one `id`: the price is spent from the wallet (ledger kind "shop"), the count goes up. Returns the new count, or
-- nil and the refusal (Items.BuyRefusal).
---@param id string
---@param myName string|nil
---@param now integer server time
---@return integer|nil count
---@return string|nil reason
function Items.Buy(id, myName, now)
    local refusal = Items.BuyRefusal(id, myName, now)
    if refusal then
        addon.AzeCaught.Journal("DEBUG", "item.buy", "a purchase was refused", { item = tostring(id), reason = refusal })
        return nil, refusal
    end
    local item = byID[id]
    local balance, problem = addon.Wallet.Spend(myName, item.price, "shop", now, id)
    if not balance then return nil, problem end
    local inventory = Items.Inventory()
    inventory[id] = Items.Count(id) + 1
    if item.daily then countPurchase(id, now) end
    addon.AzeCaught.Journal("INFORMATION", "item.buy", "an item was bought", { item = id, count = inventory[id], price = item.price })
    return inventory[id]
end

------------------------------------------------------------------ boosts

---@return table<string, integer>
function Items.Boosts()
    local caught = addon.AzeCaught.State()
    if type(caught.boosts) ~= "table" then caught.boosts = {} end
    return caught.boosts
end

-- Seconds left of the boost of `id` (0: not running). Never more than its duration, also when the clock went back.
---@param id string
---@param now integer server time
---@return integer
function Items.BoostLeft(id, now)
    local item, ends = byID[id], Items.Boosts()[id]
    if not item or not item.duration or type(ends) ~= "number" then return 0 end
    return math.max(0, math.min(item.duration, ends - (tonumber(now) or 0)))
end

-- The running boost of a kind ("catch"), the one with the most time left: item, seconds left. Nil when none runs.
---@param boost string
---@param now integer
---@return ItemDefinition|nil
---@return integer
function Items.ActiveBoost(boost, now)
    local best, bestLeft = nil, 0
    for _, item in ipairs(Items.CATALOG) do
        if item.boost == boost then
            local left = Items.BoostLeft(item.id, now)
            if left > bestLeft then best, bestLeft = item, left end
        end
    end
    return best, bestLeft
end

-- True while a catch boost runs: every catch roll succeeds.
---@param now integer
---@return boolean
function Items.CatchBoosted(now) return Items.ActiveBoost("catch", now) ~= nil end

------------------------------------------------------------------ the charm slot

-- The equipped charm (one slot), or nil. A charm that is no longer owned or known is not equipped.
---@return ItemDefinition|nil
function Items.Equipped()
    local item = byID[addon.AzeCaught.State().equipped]
    if item and item.kind == "charm" and Items.Count(item.id) > 0 then return item end
    return nil
end

-- Equips charm `id` (nil: empties the slot). Returns true when the slot changed.
---@param id string|nil
---@return boolean
function Items.Equip(id)
    local item = id and byID[id]
    if id ~= nil and not (item and item.kind == "charm" and Items.Count(id) > 0) then return false end
    local caught = addon.AzeCaught.State()
    if caught.equipped == id then return false end
    caught.equipped = id
    addon.AzeCaught.Journal("INFORMATION", "item.equip", id and "a charm was equipped" or "the charm was taken off", { item = id })
    return true
end

-- The strength of the equipped charm when it changes `charm` ("reward", "best", "second", "lure"), else nil.
---@param charm string
---@return number|nil
function Items.CharmValue(charm)
    local item = Items.Equipped()
    return item and item.charm == charm and item.value or nil
end

------------------------------------------------------------------ the trinket slot

-- The worn trinket (one slot, apart from the charm slot), or nil. A trinket that is no longer owned or known is not worn.
---@return ItemDefinition|nil
function Items.Worn()
    local item = byID[addon.AzeCaught.State().trinket]
    if item and item.kind == "trinket" and Items.Count(item.id) > 0 then return item end
    return nil
end

-- Wears trinket `id` (nil: empties the slot). Returns true when the slot changed.
---@param id string|nil
---@return boolean
function Items.Wear(id)
    local item = id and byID[id]
    if id ~= nil and not (item and item.kind == "trinket" and Items.Count(id) > 0) then return false end
    local caught = addon.AzeCaught.State()
    if caught.trinket == id then return false end
    -- the recovery so far is counted at the old rate before a satchel goes on or comes off
    for _, companion in ipairs(addon.AzeCaught.Party()) do addon.Wounds.Settle(companion, caught.activeSeconds) end
    caught.trinket = id
    addon.AzeCaught.Journal("INFORMATION", "item.wear", id and "a trinket was put on" or "the trinket was taken off", { item = id })
    return true
end

-- Whether the worn trinket does `trinket` ("autoSleep").
---@param trinket string
---@return boolean
function Items.TrinketActive(trinket)
    local item = Items.Worn()
    return item ~= nil and item.trinket == trinket
end

------------------------------------------------------------------ arena buffs

-- Fights left per running arena buff (db.caught.arenaBuffs: id -> fights).
---@return table<string, integer>
function Items.ArenaBuffs()
    local caught = addon.AzeCaught.State()
    if type(caught.arenaBuffs) ~= "table" then caught.arenaBuffs = {} end
    return caught.arenaBuffs
end

-- The running arena buffs, catalog order.
---@return ItemDefinition[]
function Items.RunningArenaBuffs()
    local running, buffs = {}, Items.ArenaBuffs()
    for _, item in ipairs(Items.CATALOG) do
        if item.kind == "arenaBuff" and (buffs[item.id] or 0) > 0 then running[#running + 1] = item end
    end
    return running
end

-- A fighter snapshot with the buffs `ids` was published: each of them loses one fight.
---@param ids string[]|nil
function Items.SpendArenaBuffs(ids)
    local buffs = Items.ArenaBuffs()
    for _, id in ipairs(ids or {}) do
        if buffs[id] then
            buffs[id] = buffs[id] - 1
            if buffs[id] <= 0 then buffs[id] = nil end
        end
    end
end

------------------------------------------------------------------ use

-- Whether trap `item` can catch an NPC of `classification`.
---@param item ItemDefinition
---@param classification string|nil
---@return boolean
function Items.TrapAllows(item, classification)
    local rank = Items.CLASS_RANK[addon.AzeCaught.Classification(classification)]
    return item.kind == "trap" and rank ~= nil and rank <= (Items.TIER_RANK[item.tier] or 0)
end

-- Why trap `item` cannot catch `target` for what the NPC is: "tier" (too weak) or "faction" (an `otherFaction` trap on an
-- NPC of my own faction, or my faction unknown), else nil. An NPC without a faction or a neutral one is not mine.
---@param item ItemDefinition
---@param target ThrowTarget with faction (the NPC's) and myFaction (the client's English tokens, nil when unknown)
---@return "tier"|"faction"|nil
function Items.TrapRefusal(item, target)
    if not Items.TrapAllows(item, target.classification) then return "tier" end
    if item.otherFaction and (type(target.myFaction) ~= "string" or target.faction == target.myFaction) then return "faction" end
    return nil
end

------------------------------------------------------------------ gifts

-- Items a command gives once per character (kept in the character's own state): id -> true.
Items.GIFTS = { trapFinal = true }

---@return table<string, boolean>
function Items.Gifts()
    local caught = addon.AzeCaught.State()
    if type(caught.gifts) ~= "table" then caught.gifts = {} end
    return caught.gifts
end

-- Gives the gift `id` once. Returns the new count, or nil and why: "unknown" (not a gift), "readonly", "claimed",
-- "owned" (one is owned already: the gift is kept for later).
---@param id string
---@return integer|nil count
---@return string|nil reason
function Items.ClaimGift(id)
    local function refuse(reason)
        addon.AzeCaught.Journal("DEBUG", "item.gift", "a gift was refused", { item = tostring(id), reason = reason })
        return nil, reason
    end
    local item = byID[id]
    if not (item and Items.GIFTS[id]) then return refuse("unknown") end
    if addon.Store.db.readonly then return refuse("readonly") end
    if Items.Gifts()[id] then return refuse("claimed") end
    if Items.Count(id) >= (item.stack or Items.MAXIMUM_STACK) then return refuse("owned") end
    Items.Gifts()[id] = true
    local inventory = Items.Inventory()
    inventory[id] = Items.Count(id) + 1
    addon.AzeCaught.Journal("INFORMATION", "item.gift", "a gift was claimed", { item = id, count = inventory[id] })
    return inventory[id]
end

-- Gives `count` (default 1) of `id` as a reward (a weekly task's spellbook or items): the count goes up, at most to the
-- item's stack. Returns how many were given (fewer when the stack fills up), or nil when it is unknown, the data is
-- read-only or the stack is already full. A daily purchase limit does not apply.
---@param id string
---@param why string journal reason ("challenge")
---@param count? integer
---@return integer|nil given
function Items.Give(id, why, count)
    local item = byID[id]
    count = math.max(1, math.floor(tonumber(count) or 1))
    local room = item and (item.stack or Items.MAXIMUM_STACK) - Items.Count(id) or 0
    if not item or addon.Store.db.readonly or room <= 0 then
        addon.AzeCaught.Journal("WARNING", "item.give", "a reward item was not given", { item = tostring(id), why = why })
        return nil
    end
    local given = math.min(count, room)
    local inventory = Items.Inventory()
    inventory[id] = Items.Count(id) + given
    addon.AzeCaught.Journal(given < count and "WARNING" or "INFORMATION", "item.give", "a reward item was given",
        { item = id, given = given, due = count, count = inventory[id], why = why })
    return given
end

---@class ItemUseContext
---@field myName string|nil
---@field now integer server time
---@field clock? number GetTime() (traps)
---@field target? ThrowTarget the unit a trap is used on
---@field runStart? boolean a Companion Dash run starts (runner items)
---@field survivorRun? SurvivorRun the running Survivor run (the bomb)
---@field duel? boolean a companion duel applied the item's action (battle items)
---@field teach? { uid: string, slot: integer } spellbook: the companion and the move slot it replaces
---@field busy? boolean spellbook, battle outside a duel, rest: a companion duel or team pick runs (no teaching, no healing)
---@field companion? table battle outside a duel: the companion it heals or revives
---@field uid? string care: the active companion it is for (default: the shown one)
---@field random? fun(): number bookBox: the roll in [0, 1) (default math.random)

-- The effect of each kind: returns true (and a result), or nil and why. The item is only removed on success.
---@type table<string, fun(item: ItemDefinition, context: ItemUseContext): any, any>
Items.EFFECTS = {
    booster = function(item, context)
        Items.Boosts()[item.id] = context.now + item.duration
        return true, { left = item.duration }
    end,
    charm = function(item)
        Items.Equip(Items.Equipped() ~= item and item.id or nil)
        return true, { equipped = Items.Equipped() == item }, true
    end,
    trinket = function(item)
        Items.Wear(Items.Worn() ~= item and item.id or nil)
        return true, { worn = Items.Worn() == item }, true
    end,
    care = function(item, context)
        local result, reason = addon.AzeCaught.CareItem(item.fills, context.now, context.uid)
        if not result then return nil, reason end
        return true, result
    end,
    heart = function(item, context)
        local result, reason = addon.AzeCaught.GiveHearts(item.hearts, item.id, context.uid)
        if not result then return nil, reason end
        return true, result
    end,
    arenaBuff = function(item)
        local buffs = Items.ArenaBuffs()
        if (buffs[item.id] or 0) > 0 then return nil, "running" end
        buffs[item.id] = item.fights
        return true, { fights = item.fights }
    end,
    runner = function(item, context)
        if not context.runStart then return nil, "norun" end
        return true, { run = item.run }
    end,
    survivor = function(item, context)
        local run = context.survivorRun
        if not run or run.finished then return nil, "norun" end
        if run.stake > Items.BOMB_MAXIMUM_STAKE then return nil, "stake" end
        if run.bombed then return nil, "used" end
        return true, addon.Survivor.Bomb(run)
    end,
    battle = function(item, context)
        if context.duel then return true end
        if not context.companion then return nil, "duel" end
        local reason = Items.WoundRefusal(item.id, context.companion, context.busy)
        if reason then return nil, reason end
        local Wounds, companion = addon.Wounds, context.companion
        local before = Wounds.Pct(companion)
        local share = addon.DuelMoves.ITEMS[item.id].share
        if item.wound == "heal" then
            Wounds.Heal(companion, share * 100)
        else
            Wounds.Revive(companion, share * 100)
        end
        local after = Wounds.Pct(companion)
        addon.AzeCaught.Journal("INFORMATION", "wounds.item", "an item healed a companion",
            { uid = tostring(companion.uid), item = item.id, from = math.floor(before), to = math.floor(after) })
        return true, { before = before, after = after, revived = item.wound == "revive" }
    end,
    rest = function(item, context)
        if context.busy then return nil, "busy" end
        local party = addon.AzeCaught.Party()
        if not addon.Innkeeper.NeedsRest(party) then return nil, "rested" end
        local rested = addon.Innkeeper.RestParty(party)
        addon.AzeCaught.Journal("INFORMATION", "item.rest", "the party rested with an item", { item = item.id, rested = #rested })
        return true, { rested = rested }
    end,
    bookBox = function(item, context)
        local book, reason = Items.MysteryBook(context.random or math.random)
        if not book then return nil, reason end
        if not Items.Give(book.id, item.id) then return nil, "stack" end
        return true, { book = book }
    end,
    spellbook = function(item, context)
        local teach = context.teach
        if type(teach) ~= "table" then return nil, "teach" end
        local companion = addon.AzeCaught.State().roster[teach.uid]
        local old, reason = addon.DuelAbilities.Teach(companion, teach.slot, item.ability, context.busy)
        if not old then return nil, reason end
        addon.AzeCaught.Journal("INFORMATION", "duel.teach", "a companion learned an ability",
            { uid = teach.uid, slot = teach.slot, old = old, new = item.ability })
        return true, { old = old, new = item.ability }
    end,
    trap = function(item, context)
        if not context.target then return nil, "notarget" end
        local result, reason = addon.AzeCaught.TrapCatch(context.target, item, context.myName, context.clock or 0, context.now)
        if not result then return nil, reason end
        return true, result
    end,
}

-- The spellbook a Mystery Tome becomes for roll source `random`: the rarity by Items.MYSTERY_WEIGHTS (a rarity without
-- a teachable ability falls back to common), then one of its abilities. Nil and "stack" when that book's stack is full
-- (the tome is kept).
---@param random fun(): number
---@return ItemDefinition|nil
---@return string|nil reason
function Items.MysteryBook(random)
    local total = 0
    for _, entry in ipairs(Items.MYSTERY_WEIGHTS) do total = total + entry.weight end
    local roll, rarity = random() * total, Items.MYSTERY_WEIGHTS[1].rarity
    for _, entry in ipairs(Items.MYSTERY_WEIGHTS) do
        if roll < entry.weight then rarity = entry.rarity break end
        roll = roll - entry.weight
    end
    local list = addon.DuelAbilities.OfRarity(rarity)
    if #list == 0 then list = addon.DuelAbilities.OfRarity(Items.MYSTERY_WEIGHTS[1].rarity) end
    local ability = list[math.min(#list, 1 + math.floor(random() * #list))]
    local book = ability and byID[Items.BookID(ability.id)]
    if not book then return nil, "unknown" end
    if Items.Count(book.id) >= (book.stack or Items.MAXIMUM_STACK) then return nil, "stack" end
    return book
end

-- Uses one `id`. Returns true and the effect's result, or nil and why: "unknown", "readonly", "none" (not owned), or
-- the effect's refusal (the item is kept). A charm or trinket is not used up: using it puts it on or takes it off.
---@param id string
---@param context ItemUseContext
---@return boolean|nil
---@return any result or reason
function Items.Use(id, context)
    local item = byID[id]
    local function refuse(reason)
        addon.AzeCaught.Journal("DEBUG", "item.use", "an item use was refused", { item = tostring(id), reason = reason })
        return nil, reason
    end
    if not item then return refuse("unknown") end
    if addon.Store.db.readonly then return refuse("readonly") end
    if Items.Count(id) < 1 then return refuse("none") end
    local ok, result, keep = Items.EFFECTS[item.kind](item, context)
    if not ok then return refuse(result) end
    if keep then return true, result end
    local inventory = Items.Inventory()
    inventory[id] = Items.Count(id) - 1
    if inventory[id] <= 0 then inventory[id] = nil end
    addon.AzeCaught.Journal("INFORMATION", "item.use", "an item was used", { item = id, left = Items.Count(id) })
    return true, result
end

------------------------------------------------------------------ care items on their own

-- Care items use themselves: for each need of `companion` that is about to turn critical (or empty), the first owned
-- care item in catalog order that fills it is used on it, before the zone change, so no streak breaks and no heart is
-- lost. One item can fill several low needs at once (a Feast for hunger and thirst). Nothing for a sleeping companion,
-- a need its profile never has, or read-only data. Returns the items used, in order.
---@param companion CompanionState an active companion
---@param now integer|nil server time
---@return ItemDefinition[]
function Items.AutoCare(companion, now)
    local used = {}
    if addon.Store.db.readonly or companion.asleep then return used end
    local AzeCaught = addon.AzeCaught
    local intervals = AzeCaught.ProfileOf(companion).intervals
    for _, need in ipairs(AzeCaught.NEEDS) do
        local zone = intervals[need] and AzeCaught.ZoneOf(companion, need)
        if zone == "critical" or zone == "empty" then
            for _, item in ipairs(Items.CATALOG) do
                if item.kind == "care" and Items.Count(item.id) > 0 and Items.Fills(item, need) then
                    if Items.Use(item.id, { now = now or 0, uid = companion.uid }) then
                        used[#used + 1] = item
                        AzeCaught.Journal("INFORMATION", "care.auto", "a care item was used on its own",
                            { item = item.id, need = need, uid = tostring(companion.uid), left = Items.Count(item.id) })
                        break
                    end
                end
            end
        end
    end
    return used
end

-- Whether care item `item` fills `need`.
---@param item ItemDefinition
---@param need string
---@return boolean
function Items.Fills(item, need)
    for _, filled in ipairs(item.fills or {}) do
        if filled == need then return true end
    end
    return false
end

------------------------------------------------------------------ healing outside a duel

-- Why battle item `id` cannot heal `companion` outside a duel now, or nil when it can: "unknown" (not a healing item),
-- "nocompanion", "busy" (a duel or its team pick runs), "none" (not owned), "full", "fainted" (a draught: it needs
-- salts), "notfainted" (salts on a companion that stands).
---@param id string
---@param companion table|nil
---@param busy? boolean
---@return string|nil
function Items.WoundRefusal(id, companion, busy)
    local item = byID[id]
    if not (item and item.wound) then return "unknown" end
    if type(companion) ~= "table" then return "nocompanion" end
    if busy then return "busy" end
    if Items.Count(id) < 1 then return "none" end
    local pct = addon.Wounds.Pct(companion)
    if item.wound == "heal" then
        if pct <= 0 then return "fainted" end
        if pct >= addon.Wounds.FULL then return "full" end
    elseif pct > 0 then
        return "notfainted"
    end
    return nil
end

------------------------------------------------------------------ items used on one companion

-- Whether `item` acts on one companion chosen by the player: a healing item, a care item or a heart item.
---@param item ItemDefinition|nil
---@return boolean
local function onCompanion(item)
    return item ~= nil and (item.wound ~= nil or item.kind == "care" or item.kind == "heart")
end

-- The items used on one companion (the Abilities view's Items tab), catalog order.
---@return ItemDefinition[]
function Items.CompanionItems()
    local list = {}
    for _, item in ipairs(Items.CATALOG) do
        if onCompanion(item) then list[#list + 1] = item end
    end
    return list
end

-- Why item `id` cannot be used on `companion` now, or nil when it can: a healing item gives Items.WoundRefusal's
-- reasons; a care or heart item "unknown", "nocompanion", "none" (not owned), "asleep" (care), "full" (care: none of
-- its needs is low), "maximum" (hearts).
---@param id string
---@param companion table|nil
---@param busy? boolean
---@return string|nil
function Items.CompanionRefusal(id, companion, busy)
    local item = byID[id]
    if not onCompanion(item) then return "unknown" end
    if item.wound then return Items.WoundRefusal(id, companion, busy) end
    if type(companion) ~= "table" then return "nocompanion" end
    if Items.Count(id) < 1 then return "none" end
    local AzeCaught = addon.AzeCaught
    if item.kind == "heart" then
        return companion.hearts + item.hearts > AzeCaught.MAXIMUM_HEARTS and "maximum" or nil
    end
    if companion.asleep then return "asleep" end
    local intervals = AzeCaught.ProfileOf(companion).intervals
    for _, need in ipairs(item.fills or {}) do
        if intervals[need] and companion[need] < AzeCaught.FULL_LEVEL then return nil end
    end
    return "full"
end

-- Uses item `id` on `companion` (Items.Use: used up only when it acts). A healing item works outside a duel and
-- returns { before, after, revived }; a care item { filled }; a heart item { before, after }. Nil and the refusal
-- otherwise (the effect's reasons, "unknown", "nocompanion", "readonly").
---@param id string
---@param companion table|nil
---@param busy? boolean
---@return boolean|nil
---@return any
function Items.UseOnCompanion(id, companion, busy)
    local item = byID[id]
    if not onCompanion(item) then return nil, "unknown" end
    if type(companion) ~= "table" then return nil, "nocompanion" end
    if item.wound then return Items.Use(id, { companion = companion, busy = busy, now = 0 }) end
    return Items.Use(id, { uid = companion.uid, now = addon.Utility.Now(), myName = addon.Utility.Me() })
end

------------------------------------------------------------------ saved data

-- Re-validates db.caught.items, boosts, equipped, trinket, arenaBuffs and gifts (SavedVariables are untrusted on load): unknown ids and bad counts
-- are dropped, counts kept within 1..MAXIMUM_STACK (an item's higher stack, care items: CARE_STACK). Returns true when something had to be repaired.
---@param caught table db.caught
---@return boolean repaired
function Items.SanitizePersisted(caught)
    local repaired = false
    local SafeInteger = addon.Utility.SafeInteger
    if caught.items ~= nil then
        local clean = {}
        for id, count in pairs(type(caught.items) == "table" and caught.items or {}) do
            local whole = byID[id] and SafeInteger(count, 1, 1000000000)
            if whole then clean[id] = math.min(whole, math.max(byID[id].stack or 0, Items.MAXIMUM_STACK)) end
            if clean[id] ~= count then repaired = true end
        end
        if type(caught.items) ~= "table" then repaired = true end
        caught.items = clean
    end
    if caught.boosts ~= nil then
        local clean = {}
        for id, ends in pairs(type(caught.boosts) == "table" and caught.boosts or {}) do
            local item = byID[id]
            if item and item.duration and SafeInteger(ends, 0) then clean[id] = ends else repaired = true end
        end
        if type(caught.boosts) ~= "table" then repaired = true end
        caught.boosts = clean
    end
    if caught.equipped ~= nil then
        local item = byID[caught.equipped]
        if not (item and item.kind == "charm" and type(caught.items) == "table" and caught.items[caught.equipped]) then
            caught.equipped, repaired = nil, true
        end
    end
    if caught.trinket ~= nil then
        local item = byID[caught.trinket]
        if not (item and item.kind == "trinket" and type(caught.items) == "table" and caught.items[caught.trinket]) then
            caught.trinket, repaired = nil, true
        end
    end
    if caught.arenaBuffs ~= nil then
        local clean = {}
        for id, fights in pairs(type(caught.arenaBuffs) == "table" and caught.arenaBuffs or {}) do
            local item = byID[id]
            local whole = item and item.kind == "arenaBuff" and SafeInteger(fights, 1, item.fights)
            if whole then clean[id] = whole else repaired = true end
        end
        if type(caught.arenaBuffs) ~= "table" then repaired = true end
        caught.arenaBuffs = clean
    end
    if caught.gifts ~= nil then
        local clean = {}
        for id, claimed in pairs(type(caught.gifts) == "table" and caught.gifts or {}) do
            if Items.GIFTS[id] and claimed == true then clean[id] = true else repaired = true end
        end
        if type(caught.gifts) ~= "table" then repaired = true end
        caught.gifts = clean
    end
    if caught.bought ~= nil then
        local bought, clean = caught.bought, nil
        local day = type(bought) == "table" and SafeInteger(bought.day, 0)
        if day then
            clean = { day = day, counts = {} }
            for id, count in pairs(type(bought.counts) == "table" and bought.counts or {}) do
                local whole = byID[id] and byID[id].daily and SafeInteger(count, 1, byID[id].daily)
                if whole then clean.counts[id] = whole else repaired = true end
            end
            if type(bought.counts) ~= "table" then repaired = true end
        else
            repaired = true
        end
        caught.bought = clean
    end
    return repaired
end
