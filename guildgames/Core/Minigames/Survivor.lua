local addonName, addon = ...

-- Survivor (third game). Pure Lua: the whole simulation, so it runs and is balanced offline. UI/SurvivorArena.lua only
-- draws a run and forwards the item choices.
--
-- A tower stands in the middle of the arena. Monsters walk in from the edges and hurt the tower while they touch it. The
-- tower fights on its own with its attacks: it starts with none and picks its first ability (at least one attack is on
-- the cards) before anything moves; more abilities
-- come from level-ups. Kills give experience; every level offers up to OFFER_SIZE abilities (new ones or a level of an owned one)
-- and the run pauses until one is picked. Abilities come in three groups of at most five each (Survivor.MAXIMUM):
-- attacks (deal damage on their own cooldown), upgrades (make owned abilities better; offered only while the tower owns
-- something they upgrade, `requires`) and passive effects (act on their own all the time).
--
-- Betting: every run is endless. The payout rises with the time survived (Survivor.PercentAt): nothing before 1:00, then
-- 105% of the stake (stake included, at least 1 AzeCoin more), rising linearly by PAYOUT_STEP percent per minute in
-- whole percent steps up to MAXIMUM_PERCENT at MAXIMUM_SECONDS. The run goes on after that (the guild board counts the
-- seconds) until the tower falls or the player cashes out (the Give up button); either way the percent reached is paid.
-- A run is a game of skill (the item picks), so it cannot be decided before it is played like the coin flip: instead
-- the stake is marked PENDING in the saved data when the run starts, and the reached percent is kept in that mark (pct).
-- A /reload or logout mid-run then books what was reached, no more (Survivor.ResolvePending, at login).
--
-- Stake 0 is free play: the run is played, nothing is marked pending, stored or paid. Every win goes through the daily
-- win limit of the money pool (Wallet.BookCasino, via Games.RecordPlay).

---@class SurvivorEnemy
---@field id integer
---@field kind string key into Survivor.ENEMY_BY_KEY
---@field x number
---@field y number
---@field hp number
---@field maxHp number
---@field radius number
---@field speed number
---@field damage number per second while touching the tower
---@field slow number seconds of nova slow left
---@field flash number seconds of hit flash left (drawing only)
---@field poison? number seconds of venom left
---@field poisonDps? number venom damage per second
---@field burn? number seconds of burn left (fire element)
---@field burnDps? number burn damage per second
---@field root? number seconds the monster cannot move (bramble ring)
---@field rooted? boolean the bramble ring has rooted it once (never again)
---@field chill? number seconds of frost element slow left (CHILL_FACTOR)

---@class SurvivorProjectile
---@field weapon string
---@field x number
---@field y number
---@field vx number
---@field vy number
---@field life number seconds left
---@field damage number
---@field radius number hit radius
---@field pierce integer monsters it may still pass through (below 0: gone)
---@field hits table<integer, boolean> enemy ids already hit (each monster once per projectile)
---@field splash? number
---@field slow? number
---@field homing? number
---@field boomerang? number
---@field maxLife number

---@class SurvivorEvent
---@field kind "shot"|"hit"|"kill"|"cleave"|"nova"|"blast"|"zap"|"hurt"|"shieldbreak"|"levelup"|"milestone"|"capped"|"revive"|"lost"|"element"
---@field weapon? string shot, blast, zap: the ability key (blast: also "retribution", "revenge" and "phoenix", around the tower); element: the ability that received it
---@field element? string zap, blast: the element that made it (an arc or a quake); element: the element applied
---@field points? number[][] zap: the chain's points { x, y }, from the tower
---@field pct? integer milestone, capped: the payout percent reached
---@field x? number
---@field y? number
---@field radius? number
---@field enemy? string

---@class SurvivorChoice
---@field key string item key (Survivor.ITEM_BY_KEY), "heal" (the fallback when nothing can level), an element key (pick "element") or the ability that receives the element (pick "target")
---@field level integer the level it reaches when picked (0 for the heal and elements; targets: the ability's level)
---@field pick? "element"|"target" the element menu: step 1 (an element card), step 2 (an ability for the chosen element)
---@field element? string pick "target": the element it receives

---@class SurvivorRun
---@field name string
---@field stake integer copper
---@field random fun(): number
---@field time number seconds survived
---@field hp number
---@field maxHp number
---@field level integer
---@field xp integer
---@field xpNext integer
---@field kills integer
---@field items table<string, integer> item key -> level (0 or missing = not owned)
---@field cooldowns table<string, number>
---@field enemies SurvivorEnemy[]
---@field projectiles SurvivorProjectile[]
---@field spawnTimer number
---@field backlog integer spawns that wait for a free place (more than MAXIMUM_ENEMIES would be alive)
---@field maxAlive integer the most monsters alive at once in this run
---@field nextID integer
---@field choices SurvivorChoice[]|nil set while a level-up waits for a pick (the run is paused)
---@field pendingLevels integer level-ups still to offer after the current choice
---@field finished "lost"|nil set when the run ended (the tower fell, the player cashed out or gave up)
---@field events SurvivorEvent[] what happened since the UI last took them
---@field accumulator number unsimulated seconds (fixed step)
---@field reachedPercent? integer the payout percent reached so far
---@field minutesReached? integer whole minutes announced so far (milestone events, up to the cap)
---@field paid? integer after Settle: what the money pool got (a win cut to the daily limit left)
---@field spirals table<string, number> spiral weapons: the angle of the next volley
---@field shield number barrier points left
---@field shieldPause number seconds until the barrier refills
---@field overgrowth number green shield points left (overgrowth: healing above full health)
---@field revengeCharge number damage taken towards the next revenge shockwave
---@field revengeCooldown number seconds until revenge may strike again
---@field undyingReady? number seconds until undying can rise the tower again (0 or nil: ready; math.huge: used, no eternal)
---@field elements table<string, string> ability key -> element it carries (for the rest of the run)
---@field elementPrompt? { offer: string[], element?: string } the open element menu (run.choices holds its cards)
---@field elementDue integer element menus earned on prompt levels and not opened yet
---@field elementBank integer a prompt level that found no free ability (at most Survivor.ELEMENT_BANK)
---@field invulnerable number seconds the tower takes no damage (after undying)
---@field net? integer set by Settle
---@field bombed? boolean a Survivor Bomb was used (the play is marked)

---@class SurvivorModule
local Survivor = {}
addon.Survivor = Survivor

Survivor.STEP = 1 / 30                     -- fixed simulation step (seconds)
Survivor.HALF_WIDTH, Survivor.HALF_HEIGHT = 145, 100   -- arena, tower at (0, 0); y grows upwards
Survivor.TOWER_RADIUS = 14
Survivor.BASE_HP = 100
-- At most this many monsters are alive at once; the arena draws exactly this many, so every monster that can hurt the
-- tower is on screen. A spawn past the cap waits in a backlog and walks in when a place frees up.
Survivor.MAXIMUM_ENEMIES = 120
Survivor.MAXIMUM_BACKLOG = 1000   -- the waiting spawns are only counted; past this the oldest are dropped

-- The payout curve; a win nets at most half the stake (inside Games.KINDS.survivor.maximumWinFactor = 1)
Survivor.MILESTONE_SECONDS = 60      -- a ring and a burst every whole minute until the cap
Survivor.PAYOUT_FROM = 60            -- seconds: before this the stake is lost
Survivor.PAYOUT_FIRST = 105          -- percent at PAYOUT_FROM
Survivor.PAYOUT_STEP = 5             -- percent more per minute after that
Survivor.MAXIMUM_PERCENT = 150
Survivor.MAXIMUM_SECONDS = Survivor.PAYOUT_FROM + 60 * (Survivor.MAXIMUM_PERCENT - Survivor.PAYOUT_FIRST) / Survivor.PAYOUT_STEP

-- The payout after `time` seconds, in percent of the stake: 0 before 1:00, then 105 rising by PAYOUT_STEP per minute,
-- floored to a whole percent (a new percent every 12 s), capped at MAXIMUM_PERCENT from MAXIMUM_SECONDS on.
---@param time number
---@return integer
function Survivor.PercentAt(time)
    time = time or 0
    if time < Survivor.PAYOUT_FROM then return 0 end
    local rise = math.floor(Survivor.PAYOUT_STEP * (time - Survivor.PAYOUT_FROM) / 60 + 1e-9)
    return math.min(Survivor.MAXIMUM_PERCENT, Survivor.PAYOUT_FIRST + rise)
end

-- The net of a won run: what `pct` percent pays above the stake, in whole AzeCoin, at least 1 AzeCoin (a win must net
-- something, or peers would reject the record entry).
---@param stake integer
---@param pct integer > 100
---@return integer
function Survivor.WinNet(stake, pct)
    return math.max(addon.Games.COIN, addon.Games.WholeCoins(stake * (pct - 100) / 100))
end

-- A pending mark written before the percent payouts carries `factor` (2, 4, ... 64 = the endless minute reached as a
-- power of two): the percent of the same minute today (the curve is unchanged up to 6:00).
---@param factor integer
---@return integer pct
local function percentOfOldFactor(factor)
    local minutes = 0
    while 2 ^ (minutes + 1) <= factor do minutes = minutes + 1 end
    return Survivor.PercentAt(minutes * 60)
end

---@class SurvivorEnemyKind
---@field key string
---@field hp number at 0 s (grows with time)
---@field speed number px per second
---@field damage number per second while touching
---@field radius number
---@field xp integer
---@field from number seconds into the run before it appears
---@field weight integer spawn weight once it appears
---@field icon string
---@field color number[] fallback colour

---@type SurvivorEnemyKind[]
Survivor.ENEMIES = {
    { key = "spider", hp = 9, speed = 24, damage = 6, radius = 7, xp = 1, from = 0, weight = 6,
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Spider", color = { 0.5, 0.35, 0.6 } },
    { key = "wolf", hp = 6, speed = 46, damage = 4, radius = 7, xp = 1, from = 25, weight = 4,
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Wolf", color = { 0.6, 0.6, 0.65 } },
    { key = "bear", hp = 45, speed = 14, damage = 14, radius = 10, xp = 4, from = 40, weight = 2,
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Bear", color = { 0.55, 0.35, 0.2 } },
}
---@type table<string, SurvivorEnemyKind>
Survivor.ENEMY_BY_KEY = {}
for _, kind in ipairs(Survivor.ENEMIES) do Survivor.ENEMY_BY_KEY[kind.key] = kind end

---@class SurvivorItem
---@field key string
---@field kind "active"|"upgrade"|"passive" attack, upgrade of owned abilities, passive effect
---@field maximum integer highest level
---@field icon string
---@field color number[]
---@field requires? string[] upgrades only: offered while the tower owns at least one of these
---@field excludes? string[] split paths: never offered while the tower owns one of these (always mutual)

-- what the upgrades upgrade (Survivor.Unlocked)
local PROJECTILES = { "bolt", "arcane", "shadow", "arrows", "fireball", "icelance", "knives", "axe" }
local RANGED = { "lightning", "smite", "starfall" }   -- every ranged weapon: the projectiles plus these
for _, key in ipairs(PROJECTILES) do RANGED[#RANGED + 1] = key end
local AREAS = { "cleave", "nova", "fireball", "smite", "starfall", "thorns", "bramble", "frostaura", "revenge", "retribution" }
local ATTACKS = { "bolt", "cleave", "nova", "arcane", "shadow", "arrows", "lightning", "fireball", "icelance", "smite",
    "knives", "axe", "starfall" }
local DAMAGING = { "thorns", "deflect", "revenge", "retribution" }
for _, key in ipairs(ATTACKS) do DAMAGING[#DAMAGING + 1] = key end
local HASTENED = { "barrier", "revenge" }   -- haste: attacks recharge, the barrier refills, revenge needs less damage
for _, key in ipairs(ATTACKS) do HASTENED[#HASTENED + 1] = key end

---@type SurvivorItem[] (names and descriptions: UI/SurvivorArena.lua, localized)
Survivor.ITEMS = {
    { key = "bolt", kind = "active", maximum = 5, icon = "Interface\\Icons\\Spell_Fire_FireBolt02", color = { 1, 0.6, 0.2 } },
    { key = "cleave", kind = "active", maximum = 5, icon = "Interface\\Icons\\Ability_Warrior_Cleave", color = { 0.8, 0.8, 0.9 } },
    { key = "nova", kind = "active", maximum = 4, icon = "Interface\\Icons\\Spell_Frost_FrostNova", color = { 0.4, 0.7, 1 } },
    { key = "arcane", kind = "active", maximum = 5, icon = "Interface\\Icons\\Spell_Nature_StarFall", color = { 0.85, 0.45, 1 } },
    { key = "shadow", kind = "active", maximum = 5, icon = "Interface\\Icons\\Spell_Shadow_ShadowBolt", color = { 0.6, 0.25, 0.85 } },
    { key = "arrows", kind = "active", maximum = 5, icon = "Interface\\Icons\\Ability_UpgradeMoonGlaive", color = { 0.85, 0.8, 0.55 } },
    { key = "lightning", kind = "active", maximum = 5, icon = "Interface\\Icons\\Spell_Nature_ChainLightning", color = { 0.55, 0.8, 1 } },
    { key = "fireball", kind = "active", maximum = 5, icon = "Interface\\Icons\\Spell_Fire_FlameBolt", color = { 1, 0.4, 0.1 } },
    { key = "icelance", kind = "active", maximum = 5, icon = "Interface\\Icons\\Spell_Frost_FrostBolt02", color = { 0.6, 0.9, 1 } },
    { key = "smite", kind = "active", maximum = 5, icon = "Interface\\Icons\\Spell_Holy_HolySmite", color = { 1, 0.95, 0.6 } },
    { key = "knives", kind = "active", maximum = 5, icon = "Interface\\Icons\\INV_ThrowingKnife_02", color = { 0.8, 0.85, 0.8 } },
    { key = "axe", kind = "active", maximum = 5, icon = "Interface\\Icons\\INV_ThrowingAxe_01", color = { 0.75, 0.55, 0.35 } },
    { key = "starfall", kind = "active", maximum = 5, icon = "Interface\\Icons\\Spell_Arcane_StarFire", color = { 0.7, 0.6, 1 } },
    { key = "might", kind = "upgrade", maximum = 5, icon = "Interface\\Icons\\Spell_Nature_Strength", color = { 1, 0.3, 0.3 },
        requires = DAMAGING },
    { key = "haste", kind = "upgrade", maximum = 5, icon = "Interface\\Icons\\Spell_Nature_Invisibilty", color = { 1, 1, 0.4 },
        requires = HASTENED },
    { key = "volley", kind = "upgrade", maximum = 2, icon = "Interface\\Icons\\Ability_Marksmanship", color = { 1, 0.85, 0.4 },
        requires = RANGED },
    { key = "pierce", kind = "upgrade", maximum = 3, icon = "Interface\\Icons\\Ability_ImpalingBolt", color = { 0.85, 0.85, 1 },
        requires = PROJECTILES },
    { key = "reach", kind = "upgrade", maximum = 4, icon = "Interface\\Icons\\Spell_Nature_WispSplode", color = { 0.6, 0.6, 1 },
        requires = AREAS },
    { key = "venom", kind = "upgrade", maximum = 5, icon = "Interface\\Icons\\Ability_Creature_Poison_02", color = { 0.45, 0.9, 0.3 },
        requires = { "thorns", "deflect" } },
    { key = "bramble", kind = "upgrade", maximum = 4, icon = "Interface\\Icons\\Spell_Nature_StrangleVines", color = { 0.4, 0.65, 0.25 },
        requires = { "thorns" } },
    { key = "siphon", kind = "upgrade", maximum = 5, icon = "Interface\\Icons\\Spell_Shadow_DeathPact", color = { 0.75, 0.3, 0.55 },
        requires = { "thorns", "deflect" } },
    { key = "bulwark", kind = "upgrade", maximum = 4, icon = "Interface\\Icons\\Ability_Warrior_ShieldWall", color = { 0.55, 0.75, 1 },
        requires = { "barrier" } },
    { key = "retribution", kind = "upgrade", maximum = 4, icon = "Interface\\Icons\\Spell_Holy_AuraOfLight", color = { 1, 0.9, 0.45 },
        requires = { "barrier" } },
    { key = "overgrowth", kind = "upgrade", maximum = 4, icon = "Interface\\Icons\\Spell_Nature_Tranquility", color = { 0.35, 0.95, 0.45 },
        requires = { "regen", "leech", "siphon", "undying" } },
    -- split paths: vitality leads to heartwood or colossus, undying to phoenix or eternal (one of each pair per run)
    { key = "heartwood", kind = "upgrade", maximum = 3, icon = "Interface\\Icons\\Spell_Nature_ResistNature", color = { 0.45, 0.8, 0.35 },
        requires = { "vitality" }, excludes = { "colossus" } },
    { key = "colossus", kind = "upgrade", maximum = 3, icon = "Interface\\Icons\\Ability_Warrior_InnerRage", color = { 0.9, 0.5, 0.35 },
        requires = { "vitality" }, excludes = { "heartwood" } },
    { key = "phoenix", kind = "upgrade", maximum = 3, icon = "Interface\\Icons\\Spell_Fire_SealOfFire", color = { 1, 0.5, 0.15 },
        requires = { "undying" }, excludes = { "eternal" } },
    { key = "eternal", kind = "upgrade", maximum = 3, icon = "Interface\\Icons\\Spell_Nature_Reincarnation", color = { 1, 0.95, 0.7 },
        requires = { "undying" }, excludes = { "phoenix" } },
    { key = "armor", kind = "passive", maximum = 5, icon = "Interface\\Icons\\INV_Shield_06", color = { 0.7, 0.7, 0.7 } },
    { key = "vitality", kind = "passive", maximum = 5, icon = "Interface\\Icons\\Spell_Holy_Heal", color = { 0.3, 1, 0.4 } },
    { key = "regen", kind = "passive", maximum = 5, icon = "Interface\\Icons\\Spell_Nature_Rejuvenation", color = { 0.3, 0.9, 0.6 } },
    { key = "thorns", kind = "passive", maximum = 5, icon = "Interface\\Icons\\Spell_Nature_Thorns", color = { 0.5, 0.8, 0.3 } },
    { key = "deflect", kind = "passive", maximum = 5, icon = "Interface\\Icons\\Ability_Parry", color = { 0.9, 0.9, 0.6 } },
    { key = "barrier", kind = "passive", maximum = 5, icon = "Interface\\Icons\\Spell_Holy_PowerWordShield", color = { 0.4, 0.7, 1 } },
    { key = "leech", kind = "passive", maximum = 5, icon = "Interface\\Icons\\Spell_Shadow_LifeDrain02", color = { 0.8, 0.2, 0.3 } },
    { key = "revenge", kind = "passive", maximum = 5, icon = "Interface\\Icons\\Ability_Warrior_Revenge", color = { 1, 0.45, 0.3 } },
    { key = "laststand", kind = "passive", maximum = 3, icon = "Interface\\Icons\\Spell_Holy_AshesToAshes", color = { 1, 0.7, 0.35 } },
    { key = "frostaura", kind = "passive", maximum = 4, icon = "Interface\\Icons\\Spell_Frost_FrostArmor02", color = { 0.6, 0.85, 1 } },
    { key = "undying", kind = "passive", maximum = 3, icon = "Interface\\Icons\\Spell_Holy_Resurrection", color = { 1, 0.85, 0.3 } },
}
-- a tower holds at most this many abilities of each group; a full group offers only its owned ones that can still level
Survivor.MAXIMUM = { active = 5, upgrade = 5, passive = 5 }
---@type string[] the groups in drawing order (HUD rows bottom up, card corner colours)
Survivor.GROUPS = { "active", "passive", "upgrade" }
---@type table<string, string> the icon each level-up card shows for its group
Survivor.GROUP_ICONS = {
    active = "Interface\\Icons\\INV_Sword_04",
    upgrade = "Interface\\Icons\\Ability_Warrior_BattleShout",
    passive = "Interface\\Icons\\Spell_Holy_WordFortitude",
}
Survivor.OFFER_SIZE = 5     -- level-up cards drawn per pick, fewer when fewer abilities can level
Survivor.HEAL_AMOUNT = 25   -- the card offered when nothing can level: heals, adds no ability
---@type table<string, SurvivorItem>
Survivor.ITEM_BY_KEY = {}
---@type string[] every texture the game uses (the dev probe checks they exist on this client)
Survivor.ICONS = {}
---@type string[] attack keys in item order (the order they fire in)
Survivor.WEAPON_KEYS = {}
for _, item in ipairs(Survivor.ITEMS) do
    Survivor.ITEM_BY_KEY[item.key] = item
    Survivor.ICONS[#Survivor.ICONS + 1] = item.icon
    if item.kind == "active" then Survivor.WEAPON_KEYS[#Survivor.WEAPON_KEYS + 1] = item.key end
end
Survivor.HEAL = { key = "heal", kind = "heal", maximum = 0, icon = "Interface\\Icons\\Spell_Holy_FlashHeal", color = { 0.4, 1, 0.5 } }
Survivor.ICONS[#Survivor.ICONS + 1] = Survivor.HEAL.icon
for _, kind in ipairs(Survivor.ENEMIES) do Survivor.ICONS[#Survivor.ICONS + 1] = kind.icon end
Survivor.TOWER_ICON = "Interface\\Icons\\Spell_Holy_DivineIntervention"
Survivor.ICONS[#Survivor.ICONS + 1] = Survivor.TOWER_ICON
for _, group in ipairs(Survivor.GROUPS) do Survivor.ICONS[#Survivor.ICONS + 1] = Survivor.GROUP_ICONS[group] end

---@class WeaponStats
---@field damage number
---@field cooldown number seconds
---@field count? integer projectiles per volley, chain jumps or strikes
---@field shots? integer the same as count (bolt)
---@field pierce? integer extra monsters a projectile passes through
---@field splash? number explosion radius on impact
---@field radius? number cleave and nova reach, strike radius

---@class RangedWeapon
---@field fire "projectile"|"chain"|"strike"
---@field aim? "nearest"|"spread"|"spiral" projectile: at the nearest monsters, a fan at the nearest one, or a rotating ring
---@field speed? number projectile px per second
---@field life? number projectile seconds
---@field radius? number projectile hit radius
---@field size? number drawn size
---@field spread? number fan width (radians)
---@field step? number spiral: turn per volley (radians)
---@field homing? number turn rate towards the nearest monster (radians per second)
---@field slow? number seconds of slow on hit
---@field boomerang? number pull back to the tower (px per second squared): the projectile flies out and returns
---@field jump? number chain: reach of each jump
---@field stats fun(level: integer): WeaponStats base numbers at a level (before might and haste)

-- Every ranged weapon: how it fires and its numbers per level. Data only; fireRanged() and moveProjectiles() run them.
---@type table<string, RangedWeapon>
Survivor.RANGED = {
    bolt = { fire = "projectile", aim = "nearest", speed = 240, life = 0.9, radius = 6, size = 14,
        stats = function(level) return { damage = 10 + 3 * (level - 1), cooldown = 0.8 * 0.9 ^ (level - 1), count = 1 + math.floor(level / 2) } end },
    arcane = { fire = "projectile", aim = "spread", spread = 1.2, speed = 150, life = 1.8, radius = 6, size = 11, homing = 6,
        stats = function(level) return { damage = 4 + 2 * (level - 1), cooldown = 1.6 * 0.92 ^ (level - 1), count = 2 + math.floor(level / 2) } end },
    shadow = { fire = "projectile", aim = "nearest", speed = 120, life = 2.2, radius = 9, size = 20,
        stats = function(level) return { damage = 14 + 6 * (level - 1), cooldown = 2.4 * 0.9 ^ (level - 1), count = 1,
            pierce = 2 + math.floor(level / 2) } end },
    arrows = { fire = "projectile", aim = "spread", spread = 0.6, speed = 280, life = 0.8, radius = 5, size = 9,
        stats = function(level) return { damage = 5 + 2 * (level - 1), cooldown = 1.3 * 0.92 ^ (level - 1), count = 2 + level } end },
    lightning = { fire = "chain", jump = 60,
        stats = function(level) return { damage = 7 + 3 * (level - 1), cooldown = 2 * 0.92 ^ (level - 1), count = 2 + level } end },
    fireball = { fire = "projectile", aim = "nearest", speed = 170, life = 1.4, radius = 7, size = 17,
        stats = function(level) return { damage = 8 + 4 * (level - 1), cooldown = 2.2 * 0.9 ^ (level - 1),
            count = 1 + math.floor((level - 1) / 2), splash = 30 + 4 * level } end },
    icelance = { fire = "projectile", aim = "nearest", speed = 260, life = 1, radius = 5, size = 12, slow = 1.5,
        stats = function(level) return { damage = 6 + 3 * (level - 1), cooldown = 1.4 * 0.92 ^ (level - 1),
            count = 1 + math.floor(level / 3), pierce = 1 + math.floor(level / 2) } end },
    smite = { fire = "strike",
        stats = function(level) return { damage = 10 + 5 * (level - 1), cooldown = 2 * 0.92 ^ (level - 1),
            count = 1 + math.floor(level / 2), radius = 22 + 3 * level } end },
    knives = { fire = "projectile", aim = "spiral", step = 0.7, speed = 230, life = 0.8, radius = 5, size = 9,
        stats = function(level) return { damage = 5 + 2 * (level - 1), cooldown = 0.5 * 0.92 ^ (level - 1),
            count = 1 + math.floor(level / 2) } end },
    axe = { fire = "projectile", aim = "nearest", speed = 210, life = 2, radius = 8, size = 16, boomerang = 260,
        stats = function(level) return { damage = 8 + 4 * (level - 1), cooldown = 2 * 0.92 ^ (level - 1),
            count = 1 + math.floor((level - 1) / 2), pierce = 99 } end },
    starfall = { fire = "strike",
        stats = function(level) return { damage = 6 + 3 * (level - 1), cooldown = 3.2 * 0.92 ^ (level - 1),
            count = 2 + level, radius = 18 } end },
}

------------------------------------------------------------------ item stats (one place, also shown in the UI)

-- damage multiplier of "might", and of colossus (more damage the more maximum health the tower has)
---@param run SurvivorRun
---@return number
local function might(run)
    return 1 + 0.2 * (run.items.might or 0) + 0.06 * (run.items.colossus or 0) * run.maxHp / 100
end

-- cooldown multiplier of "haste"
---@param run SurvivorRun
---@return number
local function haste(run) return 0.88 ^ (run.items.haste or 0) end

-- radius multiplier of "reach" (cleave, nova, explosions, strikes)
---@param run SurvivorRun
---@return number
local function area(run) return 1 + 0.15 * (run.items.reach or 0) end

---@class DefenseStats
---@field armor number share of contact damage taken after armor
---@field deflect number share of contact damage turned away (and sent back to the attacker)
---@field reflect number damage multiplier of what is deflected
---@field thorns number damage per second to every monster touching the tower (or within bramble of it)
---@field shield number barrier capacity (absorbs damage first; refills after a pause)
---@field shieldPause number seconds without damage before the barrier refills
---@field shieldRefill number barrier points refilled per second
---@field leech number health per kill
---@field venom number venom damage per second on monsters hit by thorns or deflect
---@field bramble number px beyond the wall that thorns still reach (bramble ring and reach)
---@field siphon number share of thorns, deflect and venom damage healed
---@field retribution number damage of the blast when the barrier breaks
---@field overgrowth number most green shield points from healing at full health
---@field revenge number damage of a revenge shockwave
---@field revengeThreshold number damage taken that charges one revenge shockwave
---@field laststandTaken number damage taken multiplier below LASTSTAND_HEALTH
---@field laststandHealing number healing multiplier below LASTSTAND_HEALTH
---@field frostRadius number frost aura reach around the tower (px, from the wall of the monster)
---@field frostSlow number share of speed lost inside the frost aura
---@field undying number health share the tower rises with (0: not owned)
---@field undyingSafe number seconds without damage after rising
---@field root number seconds the bramble ring roots a monster entering it (once per monster)
---@field phoenix number damage of the phoenix burst when the tower rises
---@field eternal number seconds until undying is ready again after rising (0: once per run)

Survivor.BARRIER_PAUSE, Survivor.BARRIER_REFILL = 3, 20   -- seconds without damage, then refill per second
Survivor.VENOM_SECONDS = 3
Survivor.RETRIBUTION_RADIUS = 55
-- revenge has no push: with cleave and the nova it held every monster off the tower and a run never ended
Survivor.REVENGE_THRESHOLD, Survivor.REVENGE_RADIUS = 30, 60
Survivor.REVENGE_COOLDOWN = 1   -- at most one shockwave a second, whatever the damage taken
Survivor.LASTSTAND_HEALTH = 0.4
Survivor.UNDYING_SECONDS = { 2, 2.5, 3 }   -- no damage for this long after rising, by undying level
Survivor.UNDYING_HEALTH = { 0.2, 0.35, 0.5 }
Survivor.VITALITY_HP, Survivor.VITALITY_GROWTH = 25, 1   -- per vitality level: health, and more per tower level reached
Survivor.HEARTWOOD_SHARE = 0.12           -- maximum health per heartwood level
Survivor.BRAMBLE_STEP = 10                -- px of bramble ring per level
Survivor.BRAMBLE_ROOT = 0.3               -- seconds of root per bramble level
Survivor.PHOENIX_RADIUS, Survivor.PHOENIX_PUSH = 70, 40
Survivor.ETERNAL_SECONDS = { 150, 120, 90 }

-- The tower's maximum health: vitality (VITALITY_HP a level, and VITALITY_GROWTH a level for every tower level reached),
-- times heartwood.
-- The only place it is computed; refreshHealth() applies it.
---@param run SurvivorRun
---@return number
function Survivor.MaxHealth(run)
    local vitality = run.items.vitality or 0
    return (Survivor.BASE_HP + vitality * (Survivor.VITALITY_HP + Survivor.VITALITY_GROWTH * (run.level - 1)))
        * (1 + Survivor.HEARTWOOD_SHARE * (run.items.heartwood or 0))
end

-- Raises the maximum health to Survivor.MaxHealth and heals what it gained (never shrinks it: tests and dev runs set a
-- larger one; a fallen tower is not healed back).
---@param run SurvivorRun
local function refreshHealth(run)
    local maximum = Survivor.MaxHealth(run)
    if maximum <= run.maxHp then return end
    if run.hp > 0 then run.hp = run.hp + maximum - run.maxHp end
    run.maxHp = maximum
end

-- The tower's defensive numbers from its items (one place, also shown in the UI).
---@param run SurvivorRun
---@return DefenseStats
function Survivor.DefenseStats(run)
    local items = run.items
    local bulwark = items.bulwark or 0
    local shield = (items.barrier or 0) > 0 and 15 * items.barrier + 5 * bulwark or 0
    local laststand = items.laststand or 0
    local frost = items.frostaura or 0
    local elements = run.elements or {}
    local undying = items.undying or 0
    return { armor = 0.85 ^ (items.armor or 0), deflect = math.min(0.6, 0.1 * (items.deflect or 0)),
        reflect = elements.deflect == "arcane" and 3.5 or 3,
        thorns = 5 * (items.thorns or 0) * might(run), shield = shield,
        shieldPause = (Survivor.BARRIER_PAUSE - 0.5 * bulwark) * haste(run),
        shieldRefill = Survivor.BARRIER_REFILL * (1 + 0.25 * bulwark) / haste(run),
        leech = 0.6 * (items.leech or 0), venom = 4 * (items.venom or 0) * might(run),
        bramble = (Survivor.BRAMBLE_STEP * (items.bramble or 0) + Survivor.TOWER_RADIUS) * area(run) - Survivor.TOWER_RADIUS
            + (elements.thorns == "arcane" and 10 or 0),
        root = Survivor.BRAMBLE_ROOT * (items.bramble or 0),
        siphon = 0.04 * (items.siphon or 0),
        retribution = (items.retribution or 0) > 0 and shield * (0.6 + 0.3 * items.retribution) * might(run) or 0,
        overgrowth = 0.1 * (items.overgrowth or 0) * run.maxHp, revenge = 12 * (items.revenge or 0) * might(run),
        revengeThreshold = (elements.revenge == "arcane" and 24 or Survivor.REVENGE_THRESHOLD) * haste(run),
        laststandTaken = 1 - 0.1 * laststand, laststandHealing = 1 + 0.5 * laststand,
        frostRadius = frost > 0 and (45 + 5 * frost) * area(run) or 0, frostSlow = 0.08 * frost,
        undying = Survivor.UNDYING_HEALTH[undying] or 0, undyingSafe = Survivor.UNDYING_SECONDS[undying] or 0,
        phoenix = 0.5 * (items.phoenix or 0) * run.maxHp * might(run),
        eternal = Survivor.ETERNAL_SECONDS[items.eternal or 0] or 0 }
end

-- Heals the tower by `amount` (last stand makes it more below 40% health); what goes past full health fills the
-- overgrowth shield up to its cap.
---@param run SurvivorRun
---@param amount number
---@param defense? DefenseStats
local function heal(run, amount, defense)
    if amount <= 0 or run.hp <= 0 then return end
    defense = defense or Survivor.DefenseStats(run)
    if run.hp < Survivor.LASTSTAND_HEALTH * run.maxHp then amount = amount * defense.laststandHealing end
    local room = run.maxHp - run.hp
    if amount <= room then run.hp = run.hp + amount return end
    run.hp = run.maxHp
    if defense.overgrowth > 0 then run.overgrowth = math.min(defense.overgrowth, (run.overgrowth or 0) + amount - room) end
end

-- The current numbers of a weapon (nil when not owned).
---@param run SurvivorRun
---@param key string a weapon key
---@return WeaponStats|nil
function Survivor.WeaponStats(run, key)
    local level = run.items[key] or 0
    if level <= 0 then return nil end
    local ranged = Survivor.RANGED[key]
    -- the arcane element: attacks that are not projectiles reach further (projectiles home in instead)
    local focus = (run.elements and run.elements[key] == "arcane") and Survivor.ARCANE_REACH or 1
    if ranged then
        local stats = ranged.stats(level)
        stats.damage, stats.cooldown = stats.damage * might(run), stats.cooldown * haste(run)
        stats.count = stats.count + (run.items.volley or 0)   -- volley: +1 missile, chain jump or strike
        if ranged.fire == "projectile" then
            stats.pierce = (stats.pierce or 0) + (run.items.pierce or 0)        -- penetration: +1 monster passed through
        end
        if stats.splash then stats.splash = stats.splash * area(run) end
        if stats.radius then stats.radius = stats.radius * area(run) * focus end
        stats.shots = stats.count
        return stats
    elseif key == "cleave" then
        return { damage = (9 + 5 * (level - 1)) * might(run), cooldown = 1.5 * 0.9 ^ (level - 1) * haste(run),
            radius = (36 + 5 * level) * area(run) * focus }
    end
    return { damage = (5 + 4 * (level - 1)) * might(run), cooldown = 4.5 * 0.9 ^ (level - 1) * haste(run),
        radius = (70 + 10 * level) * area(run) * focus }
end

Survivor.NOVA_SLOW_SECONDS, Survivor.NOVA_SLOW_FACTOR = 2, 0.45
Survivor.CLEAVE_KNOCKBACK = 10

------------------------------------------------------------------ elements

-- Elemental afflictions: on prompt levels (ELEMENT_FIRST, then every ELEMENT_EVERY) the run pauses for a menu of up to
-- ELEMENT_OFFER elements; the picked one goes on an owned attack or offensive passive without one, for the rest of the
-- run. Every hit of that ability then carries the element (applyHit). Names and texts: UI/SurvivorArena.lua.
Survivor.ELEMENT_FIRST, Survivor.ELEMENT_EVERY = 5, 8
Survivor.ELEMENT_OFFER = 3
Survivor.ELEMENT_BANK = 1   -- prompt levels with no free ability kept for later
---@type string[] the offensive passives that take an element (strike back sources: they never push)
Survivor.ELEMENT_PASSIVES = { "thorns", "deflect", "revenge" }
---@class SurvivorElement
---@field key string
---@field icon string
---@field color number[]
---@field natives table<string, boolean> attacks that already are this element (never offered as its target)
---@type SurvivorElement[]
Survivor.ELEMENTS = {
    { key = "fire", icon = "Interface\\Icons\\Spell_Fire_Fire", color = { 1, 0.35, 0.16 }, natives = { fireball = true } },
    { key = "frost", icon = "Interface\\Icons\\Spell_Frost_FrostShock", color = { 0.49, 0.78, 1 }, natives = { icelance = true } },
    { key = "storm", icon = "Interface\\Icons\\Spell_Nature_Lightning", color = { 0.66, 0.55, 1 }, natives = { lightning = true } },
    { key = "shadow", icon = "Interface\\Icons\\Spell_Shadow_ShadowWordPain", color = { 0.69, 0.31, 0.85 }, natives = {} },
    { key = "earth", icon = "Interface\\Icons\\Spell_Nature_EarthBindTotem", color = { 0.73, 0.54, 0.32 }, natives = {} },
    { key = "arcane", icon = "Interface\\Icons\\Spell_Holy_MagicalSentry", color = { 1, 0.48, 0.85 }, natives = {} },
}
---@type table<string, SurvivorElement>
Survivor.ELEMENT_BY_KEY = {}
for _, element in ipairs(Survivor.ELEMENTS) do
    Survivor.ELEMENT_BY_KEY[element.key] = element
    Survivor.ICONS[#Survivor.ICONS + 1] = element.icon
end
---@type string[] every ability that can take an element, in item order (attacks, then the offensive passives)
Survivor.ELEMENT_TARGET_KEYS = {}
for _, key in ipairs(Survivor.WEAPON_KEYS) do Survivor.ELEMENT_TARGET_KEYS[#Survivor.ELEMENT_TARGET_KEYS + 1] = key end
for _, key in ipairs(Survivor.ELEMENT_PASSIVES) do Survivor.ELEMENT_TARGET_KEYS[#Survivor.ELEMENT_TARGET_KEYS + 1] = key end

-- The numbers of each element by target type (attack, thorns, deflect, revenge):
--   fire: burn, a share of the hit over BURN_SECONDS (thorns: a share of the thorns damage per second, for 2 s)
--   frost: seconds of slow (thorns: refreshed every tick while inside)
--   storm: share of the hit that arcs to one more monster (revenge: to ARC_REVENGE monsters outside the shockwave)
--   shadow: share of the damage dealt that heals the tower (attacks: share of maximum health healed per kill)
--   earth: kills deal this share of the hit around the corpse (thorns: seconds of thorns damage; revenge: radius factor)
Survivor.ELEMENT_EFFECTS = {
    fire = { attack = 0.3, thorns = 0.5, deflect = 0.5, revenge = 0.3 },
    frost = { attack = 1, thorns = 0.2, deflect = 1, revenge = 1.5 },
    storm = { attack = 0.4, thorns = 0.4, deflect = 0.4, revenge = 0.4 },
    shadow = { attack = 0.005, thorns = 0.03, deflect = 0.05, revenge = 0.05 },
    earth = { attack = 0.25, thorns = 1, deflect = 0.25, revenge = 1.25 },
}
Survivor.BURN_SECONDS, Survivor.THORNS_BURN_SECONDS = 3, 2
Survivor.ARC_JUMP, Survivor.THORNS_ARC_JUMP, Survivor.ARC_REVENGE = 50, 60, 2
Survivor.QUAKE_RADIUS, Survivor.QUAKE_PUSH = 25, 6
Survivor.CHILL_FACTOR = 0.7   -- frost element: share of speed kept
Survivor.ARCANE_HOMING, Survivor.ARCANE_REACH = 3, 1.1

-- "attack" for an attack, else the passive's own key (the target type of the element lines)
---@param key string
---@return string
function Survivor.ElementTargetType(key)
    return Survivor.ITEM_BY_KEY[key].kind == "active" and "attack" or key
end

-- True when tower level `level` earns an element menu.
---@param level integer
---@return boolean
function Survivor.ElementDue(level)
    return level >= Survivor.ELEMENT_FIRST and (level - Survivor.ELEMENT_FIRST) % Survivor.ELEMENT_EVERY == 0
end

------------------------------------------------------------------ run

---@param level integer
---@return integer experience to the next level
local function experienceFor(level) return 3 + 2 * level end

-- A new run (no storage; Survivor.Begin also books the stake as pending). It opens with the first cards to pick from.
---@param name string
---@param stake integer
---@param randomFunction fun(): number
---@return SurvivorRun
function Survivor.NewRun(name, stake, randomFunction)
    local run = { name = name, stake = stake, random = randomFunction, time = 0, hp = Survivor.BASE_HP,
        maxHp = Survivor.BASE_HP, level = 1, xp = 0, xpNext = experienceFor(1), kills = 0, items = {},
        cooldowns = {}, spirals = {}, enemies = {}, projectiles = {}, spawnTimer = 0.5, nextID = 0,
        backlog = 0, maxAlive = 0, choices = nil, pendingLevels = 0, finished = nil, events = {}, accumulator = 0,
        shield = 0, shieldPause = 0, overgrowth = 0, revengeCharge = 0, revengeCooldown = 0, invulnerable = 0,
        elements = {}, elementDue = 0, elementBank = 0 }
    run.choices = Survivor.Offer(run)   -- the tower starts empty: the first pick happens before anything moves
    return run
end

---@param run SurvivorRun
---@param event SurvivorEvent
local function emit(run, event) run.events[#run.events + 1] = event end

Survivor.FRENZY_FROM = 240     -- seconds: from here monsters grow stronger every minute, so every run ends
Survivor.FRENZY_GROWTH = 2.5   -- health and damage multiplier per minute of frenzy, until FRENZY_GENTLE_FROM
-- from here the frenzy grows slowly, so long runs still tell players apart (difficulty only: the payout curve has its
-- own constants)
Survivor.FRENZY_GENTLE_FROM = 360
Survivor.FRENZY_GENTLE_GROWTH = 1.05   -- the best builds then last about 13 minutes (tools/survivor_sim.lua)

-- The frenzy multiplier at `time`: 1 until FRENZY_FROM, then FRENZY_GROWTH per minute, from FRENZY_GENTLE_FROM on
-- FRENZY_GENTLE_GROWTH per minute (continuous).
---@param time number
---@return number
function Survivor.Frenzy(time)
    if time <= Survivor.FRENZY_FROM then return 1 end
    local steepMinutes = (math.min(time, Survivor.FRENZY_GENTLE_FROM) - Survivor.FRENZY_FROM) / 60
    local gentleMinutes = math.max(0, time - Survivor.FRENZY_GENTLE_FROM) / 60
    return Survivor.FRENZY_GROWTH ^ steepMinutes * Survivor.FRENZY_GENTLE_GROWTH ^ gentleMinutes
end

-- seconds between spawns and enemy health factor at `time`
---@param time number
---@return number interval
---@return number healthFactor
function Survivor.Difficulty(time)
    return math.max(0.16, 1.05 - time * 0.0065), (1 + time / 50 + (time / 70) ^ 2.1) * Survivor.Frenzy(time)
end

-- A young tower meets frail monsters: through tower level EARLY_LEVELS the health factor is at most EARLY_HEALTH[level]
-- (most level-1 abilities kill a spider with one hit), then the cap grows EARLY_RAMP per level until the time curve
-- of Survivor.Difficulty takes over (about level 7). Late runs never reach the cap.
Survivor.EARLY_HEALTH = { 0.55, 0.55, 0.6, 0.65, 0.7 }
Survivor.EARLY_LEVELS = #Survivor.EARLY_HEALTH
Survivor.EARLY_RAMP = 3.3

-- The health factor of a monster spawning now: the time curve, capped while the tower is young.
---@param run SurvivorRun
---@return number
function Survivor.HealthFactor(run)
    local _, healthFactor = Survivor.Difficulty(run.time)
    local level = math.max(1, run.level or 1)
    local cap = Survivor.EARLY_HEALTH[math.min(level, Survivor.EARLY_LEVELS)]
        * Survivor.EARLY_RAMP ^ math.max(0, level - Survivor.EARLY_LEVELS)
    return math.min(healthFactor, cap)
end

---@param run SurvivorRun
local function spawn(run)
    local random = run.random
    local total, available = 0, {}
    for _, kind in ipairs(Survivor.ENEMIES) do
        if run.time >= kind.from then total = total + kind.weight; available[#available + 1] = kind end
    end
    local pick, chosen = random() * total, available[1]
    for _, kind in ipairs(available) do
        pick = pick - kind.weight
        if pick < 0 then chosen = kind break end
    end
    -- a point on the arena's edge
    local w, h = Survivor.HALF_WIDTH, Survivor.HALF_HEIGHT
    local along = random() * 2 * (w + h) * 2
    local x, y
    if along < 2 * w then x, y = -w + along, h
    elseif along < 2 * w + 2 * h then x, y = w, h - (along - 2 * w)
    elseif along < 4 * w + 2 * h then x, y = w - (along - 2 * w - 2 * h), -h
    else x, y = -w, -h + (along - 4 * w - 2 * h) end
    local healthFactor = Survivor.HealthFactor(run)
    run.nextID = run.nextID + 1
    local hp = chosen.hp * healthFactor
    run.enemies[#run.enemies + 1] = { id = run.nextID, kind = chosen.key, x = x, y = y, hp = hp, maxHp = hp,
        radius = chosen.radius, speed = chosen.speed * (0.9 + 0.2 * random()), damage = chosen.damage * (1 + run.time / 90) * Survivor.Frenzy(run.time),
        slow = 0, flash = 0 }
end

---@param enemy SurvivorEnemy
---@return number
local function distance(enemy) return math.sqrt(enemy.x * enemy.x + enemy.y * enemy.y) end

-- the alive enemies sorted by distance to the tower (nearest first)
---@param run SurvivorRun
---@return SurvivorEnemy[]
local function nearest(run)
    local sorted = {}
    for _, enemy in ipairs(run.enemies) do if enemy.hp > 0 then sorted[#sorted + 1] = enemy end end
    table.sort(sorted, function(left, right)
        local leftDistance, rightDistance = distance(left), distance(right)
        if leftDistance ~= rightDistance then return leftDistance < rightDistance end
        return left.id < right.id
    end)
    return sorted
end

---@param run SurvivorRun
---@param enemy SurvivorEnemy
---@param damage number
local function hurtEnemy(run, enemy, damage)
    if enemy.hp <= 0 then return end
    enemy.hp = enemy.hp - damage
    enemy.flash = 0.12
    if enemy.hp <= 0 then
        run.kills = run.kills + 1
        if (run.items.leech or 0) > 0 then heal(run, Survivor.DefenseStats(run).leech) end
        run.xp = run.xp + Survivor.ENEMY_BY_KEY[enemy.kind].xp
        emit(run, { kind = "kill", x = enemy.x, y = enemy.y, enemy = enemy.kind })
    else
        emit(run, { kind = "hit", x = enemy.x, y = enemy.y })
    end
end

-- A Survivor Bomb: every living enemy dies at once (kills and experience count). Returns how many it killed.
---@param run SurvivorRun
---@return { killed: integer }
function Survivor.Bomb(run)
    local killed = 0
    for _, enemy in ipairs(run.enemies) do
        if enemy.hp > 0 then
            hurtEnemy(run, enemy, enemy.hp)
            killed = killed + 1
        end
    end
    run.bombed = true
    emit(run, { kind = "bomb" })
    return { killed = killed }
end

-- How many abilities of each group the tower owns.
---@param run SurvivorRun
---@return table<string, integer>
function Survivor.GroupCounts(run)
    local counts = { active = 0, upgrade = 0, passive = 0 }
    for _, item in ipairs(Survivor.ITEMS) do
        if (run.items[item.key] or 0) > 0 then counts[item.kind] = counts[item.kind] + 1 end
    end
    return counts
end

-- True when an ability may be offered as new: attacks and passive effects always, an upgrade while the tower owns at
-- least one ability it upgrades; never while the tower owns the other side of its split path (excludes).
---@param run SurvivorRun
---@param item SurvivorItem
---@return boolean
function Survivor.Unlocked(run, item)
    for _, key in ipairs(item.excludes or {}) do
        if (run.items[key] or 0) > 0 then return false end
    end
    if not item.requires then return true end
    for _, key in ipairs(item.requires) do
        if (run.items[key] or 0) > 0 then return true end
    end
    return false
end

-- Up to OFFER_SIZE different abilities that can still level up, drawn at random: owned ones below their maximum, and new
-- ones whose group has room and that are unlocked. While the tower owns no attack, at least one card is an attack (the
-- last card makes room for one). A plain heal when nothing can level.
---@param run SurvivorRun
---@return SurvivorChoice[]
function Survivor.Offer(run)
    local open, counts = {}, Survivor.GroupCounts(run)
    for _, item in ipairs(Survivor.ITEMS) do
        local level = run.items[item.key] or 0
        local new = level == 0
        local allowed = not new or (counts[item.kind] < Survivor.MAXIMUM[item.kind] and Survivor.Unlocked(run, item))
        if level < item.maximum and allowed then open[#open + 1] = item.key end
    end
    local choices, weaponShown = {}, false
    while #choices < Survivor.OFFER_SIZE and #open > 0 do
        local index = math.min(#open, 1 + math.floor(run.random() * #open))
        local key = table.remove(open, index)
        choices[#choices + 1] = { key = key, level = (run.items[key] or 0) + 1 }
        weaponShown = weaponShown or Survivor.ITEM_BY_KEY[key].kind == "active"
    end
    if counts.active == 0 and not weaponShown and #choices > 0 then
        local weapons = {}
        for _, key in ipairs(open) do
            if Survivor.ITEM_BY_KEY[key].kind == "active" then weapons[#weapons + 1] = key end
        end
        if #weapons > 0 then
            local key = weapons[math.min(#weapons, 1 + math.floor(run.random() * #weapons))]
            choices[#choices] = { key = key, level = 1 }
        end
    end
    if #choices == 0 then choices[1] = { key = Survivor.HEAL.key, level = 0 } end
    return choices
end

-- The owned abilities that can still take an element, in item order: attacks and offensive passives without one; with
-- `element`, also without the attacks that already are that element.
---@param run SurvivorRun
---@param element? string
---@return string[]
function Survivor.ElementTargets(run, element)
    local natives = element and Survivor.ELEMENT_BY_KEY[element].natives or {}
    local targets = {}
    for _, key in ipairs(Survivor.ELEMENT_TARGET_KEYS) do
        if (run.items[key] or 0) > 0 and not run.elements[key] and not natives[key] then targets[#targets + 1] = key end
    end
    return targets
end

-- Up to ELEMENT_OFFER different elements that have at least one free ability, drawn at random (run.random).
---@param run SurvivorRun
---@return string[]
function Survivor.ElementOffer(run)
    local open = {}
    for _, element in ipairs(Survivor.ELEMENTS) do
        if #Survivor.ElementTargets(run, element.key) > 0 then open[#open + 1] = element.key end
    end
    local offer = {}
    while #offer < Survivor.ELEMENT_OFFER and #open > 0 do
        offer[#offer + 1] = table.remove(open, math.min(#open, 1 + math.floor(run.random() * #open)))
    end
    return offer
end

---@param offer string[]
---@return SurvivorChoice[]
local function elementChoices(offer)
    local choices = {}
    for index, key in ipairs(offer) do choices[index] = { key = key, level = 0, pick = "element" } end
    return choices
end

-- Opens the element menu when one is earned (or banked) and nothing else waits: run.choices then holds the element
-- cards. A menu that finds no free ability is banked (at most ELEMENT_BANK) until one becomes free.
---@param run SurvivorRun
local function openElementMenu(run)
    if run.choices or run.elementPrompt or run.finished or run.hp <= 0 or run.elementDue + run.elementBank == 0 then return end
    local offer = Survivor.ElementOffer(run)
    if #offer == 0 then
        run.elementBank, run.elementDue = math.min(Survivor.ELEMENT_BANK, run.elementBank + run.elementDue), 0
        return
    end
    if run.elementDue > 0 then run.elementDue = run.elementDue - 1 else run.elementBank = run.elementBank - 1 end
    run.elementPrompt = { offer = offer }
    run.choices = elementChoices(offer)
end

-- Back from the abilities of the element menu to the same element cards. Returns false when there is nothing to go
-- back to.
---@param run SurvivorRun
---@return boolean
function Survivor.ElementBack(run)
    local prompt = run.elementPrompt
    if not prompt or not prompt.element then return false end
    prompt.element = nil
    run.choices = elementChoices(prompt.offer)
    return true
end

-- Takes one of the offered cards (index into run.choices): a level-up item, an element (then its free abilities are
-- offered) or the ability that receives the chosen element. Returns false when there is no such choice.
---@param run SurvivorRun
---@param index integer
---@return boolean
function Survivor.Choose(run, index)
    local choice = run.choices and run.choices[index]
    if not choice then return false end
    if choice.pick == "element" then
        run.elementPrompt.element = choice.key
        run.choices = {}
        for _, key in ipairs(Survivor.ElementTargets(run, choice.key)) do
            run.choices[#run.choices + 1] = { key = key, level = run.items[key], pick = "target", element = choice.key }
        end
        return true
    elseif choice.pick == "target" then
        run.elements[choice.key] = choice.element
        run.elementPrompt, run.choices = nil, nil
        emit(run, { kind = "element", weapon = choice.key, element = choice.element })
        openElementMenu(run)
        return true
    end
    if choice.key == Survivor.HEAL.key then
        run.hp = math.min(run.maxHp, run.hp + Survivor.HEAL_AMOUNT)
    else
        local item = Survivor.ITEM_BY_KEY[choice.key]
        run.items[choice.key] = math.min(item.maximum, (run.items[choice.key] or 0) + 1)
        refreshHealth(run)
        if choice.key == "barrier" or choice.key == "bulwark" then run.shield = Survivor.DefenseStats(run).shield end
        -- eternal taken after the tower already rose: the recharge starts now
        if choice.key == "eternal" and run.undyingReady == math.huge then run.undyingReady = Survivor.DefenseStats(run).eternal end
    end
    run.choices = nil
    if run.pendingLevels > 0 then
        run.pendingLevels = run.pendingLevels - 1
        run.choices = Survivor.Offer(run)
    else
        openElementMenu(run)   -- the element menu of a prompt level comes after its level-up cards
    end
    return true
end

---@param x number
---@param y number
---@return number
local function length(x, y) return math.sqrt(x * x + y * y) end

-- Pushes a monster `pixels` away from the tower.
---@param enemy SurvivorEnemy
---@param pixels number
local function push(enemy, pixels)
    local away = math.max(1, distance(enemy))
    enemy.x, enemy.y = enemy.x + enemy.x / away * pixels, enemy.y + enemy.y / away * pixels
end

-- Burns a monster for `dps` damage per second for `seconds` (fire element): refreshed, not stacked (the stronger burn
-- and the longer time win). Burn ticks beside venom.
---@param enemy SurvivorEnemy
---@param dps number
---@param seconds number
local function burn(enemy, dps, seconds)
    enemy.burnDps = (enemy.burn or 0) > 0 and math.max(enemy.burnDps or 0, dps) or dps
    enemy.burn = math.max(enemy.burn or 0, seconds)
end

-- Chills a monster for `seconds` (frost element): CHILL_FACTOR of its speed; never on top of the nova slow (the
-- stronger slow wins), so frost on a fast attack cannot hold the line.
---@param enemy SurvivorEnemy
---@param seconds number
local function chill(enemy, seconds) enemy.chill = math.max(enemy.chill or 0, seconds) end

-- The storm element: `damage` jumps from `from` to the nearest other living monster within `jump` (a zap line when
-- `quiet` is not set; thorns arc every tick and draw at most every ZAP_GAP seconds per monster).
---@param run SurvivorRun
---@param from SurvivorEnemy
---@param damage number
---@param jump number
---@param quiet? boolean
local function arc(run, from, damage, jump, quiet)
    local target, best = nil, jump
    for _, enemy in ipairs(run.enemies) do
        if enemy ~= from and enemy.hp > 0 then
            local gap = length(enemy.x - from.x, enemy.y - from.y)
            if gap <= best then target, best = enemy, gap end
        end
    end
    if not target then return end
    local x, y = target.x, target.y
    hurtEnemy(run, target, damage)
    if not quiet or run.time >= (from.zapAt or 0) then
        from.zapAt = run.time + 0.25
        emit(run, { kind = "zap", points = { { from.x, from.y }, { x, y } }, element = "storm" })
    end
end

-- The earth element: a kill shakes the ground around the corpse for `damage` (attacks also push PUSH px out).
---@param run SurvivorRun
---@param x number
---@param y number
---@param damage number
---@param pushes boolean
local function quake(run, x, y, damage, pushes)
    local radius = Survivor.QUAKE_RADIUS
    for _, enemy in ipairs(run.enemies) do
        if enemy.hp > 0 and length(enemy.x - x, enemy.y - y) <= radius + enemy.radius then
            hurtEnemy(run, enemy, damage)
            if pushes and enemy.hp > 0 then push(enemy, Survivor.QUAKE_PUSH) end
        end
    end
    emit(run, { kind = "blast", x = x, y = y, radius = radius, element = "earth" })
end

-- One hit of an ability on a monster: the damage, then the element the ability carries (run.elements[source]) with the
-- line for its target type. Strike back sources (thorns, deflect, revenge) never push. `rate`: thorns damage per
-- second (thorns hit in small ticks). Returns the damage dealt (at most the monster's health).
---@param run SurvivorRun
---@param enemy SurvivorEnemy
---@param damage number
---@param source? string the ability that hit (nil: no element, e.g. venom, burn, retribution)
---@param rate? number
---@return number dealt
local function applyHit(run, enemy, damage, source, rate)
    if enemy.hp <= 0 then return 0 end
    local dealt = math.min(damage, enemy.hp)
    local x, y = enemy.x, enemy.y
    hurtEnemy(run, enemy, damage)
    local element = source and run.elements and run.elements[source]
    if not element then return dealt end
    local kind = Survivor.ElementTargetType(source)
    local value = (Survivor.ELEMENT_EFFECTS[element] or {})[kind]
    if element == "fire" and enemy.hp > 0 then
        if kind == "thorns" then burn(enemy, value * (rate or 0), Survivor.THORNS_BURN_SECONDS)
        else burn(enemy, value * damage / Survivor.BURN_SECONDS, Survivor.BURN_SECONDS) end
    elseif element == "frost" and enemy.hp > 0 then
        chill(enemy, value)
    elseif element == "storm" and kind ~= "revenge" then   -- revenge chains outside its shockwave (moveEnemies)
        arc(run, enemy, value * damage, kind == "thorns" and Survivor.THORNS_ARC_JUMP or Survivor.ARC_JUMP, kind == "thorns")
    elseif element == "shadow" then   -- attacks drain on kills (a share of maximum health), the rest from the damage
        if kind ~= "attack" then heal(run, dealt * value) elseif enemy.hp <= 0 then heal(run, value * run.maxHp) end
    elseif element == "earth" and kind ~= "revenge" and enemy.hp <= 0 then   -- revenge reaches further instead
        quake(run, x, y, kind == "thorns" and value * (rate or 0) or value * damage, kind == "attack")
    end
    return dealt
end

-- Damages every monster within `radius` of (x, y) (an explosion or a strike from the sky). `source`: the ability whose
-- element the hits carry (nil: none).
---@param run SurvivorRun
---@param x number
---@param y number
---@param radius number
---@param damage number
---@param weapon string
---@param source? string
local function blast(run, x, y, radius, damage, weapon, source)
    for _, enemy in ipairs(run.enemies) do
        if enemy.hp > 0 and length(enemy.x - x, enemy.y - y) <= radius + enemy.radius then applyHit(run, enemy, damage, source) end
    end
    emit(run, { kind = "blast", x = x, y = y, radius = radius, weapon = weapon })
end

---@param run SurvivorRun
---@param key string
---@param spec RangedWeapon
---@param stats WeaponStats
---@param angle number
local function launch(run, key, spec, stats, angle)
    run.projectiles[#run.projectiles + 1] = { weapon = key, x = 0, y = 0, vx = math.cos(angle) * spec.speed,
        vy = math.sin(angle) * spec.speed, life = spec.life, maxLife = spec.life, damage = stats.damage, radius = spec.radius,
        pierce = stats.pierce or 0, hits = {}, splash = stats.splash, slow = spec.slow,
        homing = spec.homing or (run.elements[key] == "arcane" and Survivor.ARCANE_HOMING or nil), boomerang = spec.boomerang }
end

---@param enemy SurvivorEnemy
---@return number
local function angleTo(enemy) return math.atan2(enemy.y, enemy.x) end

-- Fires one volley of a ranged weapon. Returns false when it had nothing to aim at (it then fires next step).
---@param run SurvivorRun
---@param key string
---@param stats WeaponStats
---@param targets SurvivorEnemy[] alive monsters, nearest first
---@return boolean
local function fireRanged(run, key, stats, targets)
    local spec = Survivor.RANGED[key]
    if #targets == 0 then return false end
    if spec.fire == "projectile" then
        if spec.aim == "spiral" then
            local base = run.spirals[key] or 0
            for index = 1, stats.count do launch(run, key, spec, stats, base + (index - 1) * 2 * math.pi / stats.count) end
            run.spirals[key] = base + spec.step
        elseif spec.aim == "spread" then
            local centre = angleTo(targets[1])
            for index = 1, stats.count do
                local offset = stats.count == 1 and 0 or ((index - 1) / (stats.count - 1) - 0.5) * spec.spread
                launch(run, key, spec, stats, centre + offset)
            end
        else   -- nearest: one projectile per monster, nearest first; more projectiles than monsters fan out a little
            for index = 1, stats.count do
                local round = math.floor((index - 1) / #targets)
                launch(run, key, spec, stats, angleTo(targets[(index - 1) % #targets + 1]) + round * 0.25)
            end
        end
    elseif spec.fire == "chain" then
        local current, points, struck = targets[1], { { 0, 0 } }, {}
        for _ = 1, stats.count do
            struck[current.id] = true
            points[#points + 1] = { current.x, current.y }
            applyHit(run, current, stats.damage, key)
            local nextEnemy, best = nil, spec.jump * (run.elements[key] == "arcane" and Survivor.ARCANE_REACH or 1)
            for _, enemy in ipairs(run.enemies) do
                if enemy.hp > 0 and not struck[enemy.id] then
                    local gap = length(enemy.x - current.x, enemy.y - current.y)
                    if gap <= best then nextEnemy, best = enemy, gap end
                end
            end
            if not nextEnemy then break end
            current = nextEnemy
        end
        emit(run, { kind = "zap", points = points, weapon = key })
    else   -- strike: random monsters anywhere in the arena
        local pool = {}
        for index, enemy in ipairs(targets) do pool[index] = enemy end
        for _ = 1, math.min(stats.count, #pool) do
            local enemy = table.remove(pool, math.min(#pool, 1 + math.floor(run.random() * #pool)))
            blast(run, enemy.x, enemy.y, stats.radius, stats.damage, key, key)
        end
    end
    emit(run, { kind = "shot", weapon = key })
    return true
end

---@param run SurvivorRun
---@param stepSeconds number
local function fire(run, stepSeconds)
    local targets = nil
    for _, key in ipairs(Survivor.WEAPON_KEYS) do
        local stats = Survivor.WeaponStats(run, key)
        if stats then
            run.cooldowns[key] = (run.cooldowns[key] or 0) - stepSeconds
            if run.cooldowns[key] <= 0 then
                targets = targets or nearest(run)
                if Survivor.RANGED[key] then
                    if fireRanged(run, key, stats, targets) then
                        run.cooldowns[key] = stats.cooldown
                        targets = nil   -- monsters may have died
                    end
                else
                    local hitAny = false
                    for _, enemy in ipairs(targets) do
                        local reach = distance(enemy) - enemy.radius
                        if enemy.hp > 0 and reach <= stats.radius then
                            hitAny = true
                            if key == "nova" then enemy.slow = Survivor.NOVA_SLOW_SECONDS end
                            if key == "cleave" and enemy.hp > stats.damage then   -- survivors are pushed back
                                push(enemy, Survivor.CLEAVE_KNOCKBACK)
                            end
                            applyHit(run, enemy, stats.damage, key)
                        end
                    end
                    -- only swing when something is in reach; the nova always pulses on cooldown
                    if hitAny or key == "nova" then
                        emit(run, { kind = key, radius = stats.radius })
                        run.cooldowns[key] = stats.cooldown
                        targets = nil
                    end
                end
            end
        end
    end
end

-- turns a projectile towards the nearest monster by at most `homing` x stepSeconds radians, keeping its speed
---@param run SurvivorRun
---@param projectile SurvivorProjectile
---@param stepSeconds number
local function steer(run, projectile, stepSeconds)
    local target, best = nil, math.huge
    for _, enemy in ipairs(run.enemies) do
        if enemy.hp > 0 and not projectile.hits[enemy.id] then
            local gap = length(enemy.x - projectile.x, enemy.y - projectile.y)
            if gap < best then target, best = enemy, gap end
        end
    end
    if not target then return end
    local speed = length(projectile.vx, projectile.vy)
    local heading = math.atan2(projectile.vy, projectile.vx)
    local wanted = math.atan2(target.y - projectile.y, target.x - projectile.x)
    local turn = (wanted - heading + math.pi) % (2 * math.pi) - math.pi
    local maximum = projectile.homing * stepSeconds
    heading = heading + addon.Utility.Clamp(turn, -maximum, maximum)
    projectile.vx, projectile.vy = math.cos(heading) * speed, math.sin(heading) * speed
end

---@param run SurvivorRun
---@param stepSeconds number
local function moveProjectiles(run, stepSeconds)
    local kept = {}
    for _, projectile in ipairs(run.projectiles) do
        if projectile.homing then steer(run, projectile, stepSeconds) end
        if projectile.boomerang then   -- pulled back to the tower: flies out, slows, returns; caught at the tower
            local away = length(projectile.x, projectile.y)
            if away > 0 then
                projectile.vx = projectile.vx - projectile.x / away * projectile.boomerang * stepSeconds
                projectile.vy = projectile.vy - projectile.y / away * projectile.boomerang * stepSeconds
            end
            if projectile.life < projectile.maxLife * 0.6 and away < Survivor.TOWER_RADIUS then projectile.life = 0 end
        end
        projectile.x, projectile.y = projectile.x + projectile.vx * stepSeconds, projectile.y + projectile.vy * stepSeconds
        projectile.life = projectile.life - stepSeconds
        local alive = true
        for _, enemy in ipairs(run.enemies) do
            if enemy.hp > 0 and not projectile.hits[enemy.id] then
                local reach = enemy.radius + projectile.radius
                local dx, dy = enemy.x - projectile.x, enemy.y - projectile.y
                if dx * dx + dy * dy <= reach * reach then
                    projectile.hits[enemy.id] = true
                    if projectile.slow then enemy.slow = math.max(enemy.slow, projectile.slow) end
                    applyHit(run, enemy, projectile.damage, projectile.weapon)
                    if projectile.splash then
                        blast(run, projectile.x, projectile.y, projectile.splash, projectile.damage * 0.6, projectile.weapon,
                            projectile.weapon)
                    end
                    projectile.pierce = projectile.pierce - 1
                    if projectile.pierce < 0 then alive = false break end
                end
            end
        end
        if alive and projectile.life > 0 then kept[#kept + 1] = projectile end
    end
    run.projectiles = kept
end

-- Thorns, deflect and venom hit `enemy` for `damage`: venom poisons it, siphon heals a share of what was dealt.
---@param run SurvivorRun
---@param enemy SurvivorEnemy
---@param damage number
---@param defense DefenseStats
---@param poisons boolean thorns or deflect (venom applies), false for the venom tick itself
---@param source? "thorns"|"deflect" whose element the hit carries (nil: the venom tick)
local function strikeBack(run, enemy, damage, defense, poisons, source)
    local dealt = applyHit(run, enemy, damage, source, source == "thorns" and defense.thorns or nil)
    if poisons and defense.venom > 0 and enemy.hp > 0 then enemy.poison, enemy.poisonDps = Survivor.VENOM_SECONDS, defense.venom end
    if defense.siphon > 0 then heal(run, dealt * defense.siphon, defense) end
end

---@param run SurvivorRun
---@param stepSeconds number
local function moveEnemies(run, stepSeconds)
    local defense = Survivor.DefenseStats(run)
    local touching, incoming = false, 0
    local kept = {}
    for _, enemy in ipairs(run.enemies) do
        if enemy.hp > 0 then
            enemy.flash = math.max(0, enemy.flash - stepSeconds)
            enemy.slow = math.max(0, enemy.slow - stepSeconds)
            enemy.root = math.max(0, (enemy.root or 0) - stepSeconds)
            enemy.chill = math.max(0, (enemy.chill or 0) - stepSeconds)
            if (enemy.poison or 0) > 0 then   -- venom ticks
                enemy.poison = math.max(0, enemy.poison - stepSeconds)
                strikeBack(run, enemy, enemy.poisonDps * stepSeconds, defense, false)
            end
            if (enemy.burn or 0) > 0 and enemy.hp > 0 then   -- burn ticks beside venom
                enemy.burn = math.max(0, enemy.burn - stepSeconds)
                hurtEnemy(run, enemy, enemy.burnDps * stepSeconds)
            end
        end
        if enemy.hp > 0 then
            local length = distance(enemy)
            local contact = Survivor.TOWER_RADIUS + enemy.radius
            if length > contact then
                local factor = enemy.root > 0 and 0 or enemy.slow > 0 and Survivor.NOVA_SLOW_FACTOR
                    or enemy.chill > 0 and Survivor.CHILL_FACTOR or 1
                if defense.frostSlow > 0 and length - enemy.radius <= Survivor.TOWER_RADIUS + defense.frostRadius then
                    factor = factor * (1 - defense.frostSlow)
                end
                local step = math.min(enemy.speed * stepSeconds * factor, length - contact)
                enemy.x, enemy.y = enemy.x - enemy.x / length * step, enemy.y - enemy.y / length * step
                -- bramble: thorns reach monsters before they touch; a monster entering the ring is rooted once
                if defense.thorns > 0 and defense.bramble > 0 and length - step - contact <= defense.bramble then
                    if defense.root > 0 and not enemy.rooted then enemy.root, enemy.rooted = defense.root, true end
                    strikeBack(run, enemy, defense.thorns * stepSeconds, defense, true, "thorns")
                end
            else
                touching = true
                local damage = enemy.damage * defense.armor * stepSeconds
                local deflected = damage * defense.deflect
                incoming = incoming + damage - deflected
                if deflected > 0 then strikeBack(run, enemy, deflected * defense.reflect, defense, true, "deflect") end
                if defense.thorns > 0 and enemy.hp > 0 then
                    strikeBack(run, enemy, defense.thorns * stepSeconds, defense, true, "thorns")
                end
            end
        end
        if enemy.hp > 0 then kept[#kept + 1] = enemy end
    end
    run.enemies = kept
    if run.invulnerable > 0 then incoming = 0 end
    if incoming > 0 and run.hp < Survivor.LASTSTAND_HEALTH * run.maxHp then incoming = incoming * defense.laststandTaken end
    -- the barrier takes the hit first, then the overgrowth shield, then health; the barrier refills after a pause
    local broke = false
    if incoming > 0 then
        local absorbed = math.min(run.shield, incoming)
        if absorbed > 0 and absorbed == run.shield and defense.shield > 0 then
            emit(run, { kind = "shieldbreak" })
            broke = true
        end
        run.shield = run.shield - absorbed
        local rest = incoming - absorbed
        local green = math.min(run.overgrowth, rest)
        run.overgrowth = run.overgrowth - green
        run.hp = run.hp - (rest - green)
        run.shieldPause = defense.shieldPause
        if defense.revenge > 0 then run.revengeCharge = math.min(defense.revengeThreshold, run.revengeCharge + incoming) end
    else
        run.shieldPause = math.max(0, run.shieldPause - stepSeconds)
        if run.shieldPause == 0 then run.shield = math.min(defense.shield, run.shield + defense.shieldRefill * stepSeconds) end
    end
    -- blasts after the monster loop: what they kill is counted once and leaves the list next step
    if broke and defense.retribution > 0 then
        blast(run, 0, 0, Survivor.RETRIBUTION_RADIUS * area(run), defense.retribution, "retribution")
    end
    run.revengeCooldown = math.max(0, run.revengeCooldown - stepSeconds)
    if defense.revenge > 0 and run.revengeCharge >= defense.revengeThreshold and run.revengeCooldown == 0 then
        run.revengeCharge, run.revengeCooldown = 0, Survivor.REVENGE_COOLDOWN
        local element = run.elements.revenge
        local radius = Survivor.REVENGE_RADIUS * area(run) * (element == "earth" and Survivor.ELEMENT_EFFECTS.earth.revenge or 1)
        blast(run, 0, 0, radius, defense.revenge, "revenge", "revenge")
        if element == "storm" then   -- chains to the nearest monsters outside the shockwave
            local chained = 0
            for _, enemy in ipairs(nearest(run)) do
                if chained >= Survivor.ARC_REVENGE then break end
                if distance(enemy) - enemy.radius > radius then
                    chained = chained + 1
                    local x, y = enemy.x, enemy.y
                    hurtEnemy(run, enemy, defense.revenge * Survivor.ELEMENT_EFFECTS.storm.revenge)
                    emit(run, { kind = "zap", points = { { 0, 0 }, { x, y } }, element = "storm" })
                end
            end
        end
    end
    return touching
end

---@param run SurvivorRun
---@param stepSeconds number
local function step(run, stepSeconds)
    run.time = run.time + stepSeconds
    run.invulnerable = math.max(0, run.invulnerable - stepSeconds)
    if (run.undyingReady or 0) > 0 and run.undyingReady < math.huge then   -- eternal: undying recharges
        run.undyingReady = math.max(0, run.undyingReady - stepSeconds)
    end
    -- spawning
    run.spawnTimer = run.spawnTimer - stepSeconds
    while run.spawnTimer <= 0 do
        run.backlog = math.min(Survivor.MAXIMUM_BACKLOG, run.backlog + 1)
        run.spawnTimer = run.spawnTimer + Survivor.Difficulty(run.time)
    end
    while run.backlog > 0 and #run.enemies < Survivor.MAXIMUM_ENEMIES do
        run.backlog = run.backlog - 1
        spawn(run)
    end
    run.maxAlive = math.max(run.maxAlive, #run.enemies)
    fire(run, stepSeconds)
    moveProjectiles(run, stepSeconds)
    local wasHp = run.hp
    if moveEnemies(run, stepSeconds) and math.floor(wasHp / 5) ~= math.floor(run.hp / 5) then emit(run, { kind = "hurt" }) end
    if (run.items.regen or 0) > 0 then heal(run, 0.8 * run.items.regen * stepSeconds) end
    -- undying: the fallen tower rises again (once per run, with eternal again after a recharge), takes no damage for a
    -- moment and fills the overgrowth shield; phoenix bursts around it and pushes the monsters back
    if run.hp <= 0 and (run.undyingReady or 0) <= 0 and (run.items.undying or 0) > 0 then
        local defense = Survivor.DefenseStats(run)
        run.undyingReady = defense.eternal > 0 and defense.eternal or math.huge
        run.hp = run.maxHp * defense.undying
        run.invulnerable = defense.undyingSafe
        if defense.overgrowth > 0 then run.overgrowth = defense.overgrowth end
        emit(run, { kind = "revive" })
        if defense.phoenix > 0 then
            local radius = Survivor.PHOENIX_RADIUS * area(run)
            blast(run, 0, 0, radius, defense.phoenix, "phoenix")
            for _, enemy in ipairs(run.enemies) do
                if enemy.hp > 0 and distance(enemy) - enemy.radius <= radius then push(enemy, Survivor.PHOENIX_PUSH) end
            end
        end
    end
    -- levels
    while run.xp >= run.xpNext do
        run.xp = run.xp - run.xpNext
        run.level = run.level + 1
        run.xpNext = experienceFor(run.level)
        refreshHealth(run)   -- vitality grows with the tower level
        if Survivor.ElementDue(run.level) then run.elementDue = run.elementDue + 1 end
        if run.choices then run.pendingLevels = run.pendingLevels + 1 else run.choices = Survivor.Offer(run) end
        emit(run, { kind = "levelup" })
    end
    openElementMenu(run)
    -- a new whole percent raises the payout and the pending mark (a reload pays what was reached); every whole minute
    -- up to the cap is a milestone, the cap itself one more
    local pct = Survivor.PercentAt(run.time)
    if pct > (run.reachedPercent or 0) then
        run.reachedPercent = pct
        local pending = addon.Store.Character().survivorPending
        if run.stake > 0 and type(pending) == "table" and pending.name == run.name then pending.pct = pct end
    end
    local lastMinute = Survivor.MAXIMUM_SECONDS / Survivor.MILESTONE_SECONDS
    local minute = math.min(lastMinute, math.floor(run.time / Survivor.MILESTONE_SECONDS + 1e-9))
    if minute > (run.minutesReached or 0) then
        run.minutesReached = minute
        local reached = Survivor.PercentAt(minute * Survivor.MILESTONE_SECONDS)
        emit(run, { kind = minute == lastMinute and "capped" or "milestone", pct = reached })
    end
    -- the end
    if run.hp <= 0 then
        run.hp, run.finished = 0, "lost"
        emit(run, { kind = "lost" })
    end
end

-- Advances the run by `elapsedSeconds` of real time in fixed steps. Nothing moves while a choice waits or after the end.
---@param run SurvivorRun
---@param elapsedSeconds number
function Survivor.Advance(run, elapsedSeconds)
    run.accumulator = math.min(run.accumulator + math.max(0, elapsedSeconds or 0), 0.25)   -- a hitch skips, not races
    while run.accumulator >= Survivor.STEP and not run.choices and not run.finished do
        run.accumulator = run.accumulator - Survivor.STEP
        step(run, Survivor.STEP)
    end
    if run.choices or run.finished then run.accumulator = 0 end
end

-- Takes (and clears) what happened since the last call.
---@param run SurvivorRun
---@return SurvivorEvent[]
function Survivor.TakeEvents(run)
    local events = run.events
    run.events = {}
    return events
end

------------------------------------------------------------------ betting and storage

---@return table db.ui (free-form settings)
-- the bound character's state: the pending stake mark lives there
local function settings() return addon.Store.Character() end

-- The payout in percent if the run ended now (Survivor.PercentAt of the time survived).
---@param run SurvivorRun
---@return integer
function Survivor.Percent(run)
    return Survivor.PercentAt(run.time)
end

-- The net of a run if it ended now: a payout above 100% nets Survivor.WinNet, anything else loses the stake. 0 in free
-- play.
---@param run SurvivorRun
---@return integer
function Survivor.Net(run)
    if run.stake == 0 then return 0 end
    local pct = Survivor.Percent(run)
    return pct > 100 and Survivor.WinNet(run.stake, pct) or -run.stake
end

-- Starts a run: checks the stake like every play, then books it as PENDING (so leaving mid-run still loses it). Stake 0
-- starts a free run: no checks, nothing pending. Returns the run, or nil and the refusal.
---@param myName string|nil
---@param stake any copper, 0 (free play) or 1..Games.MAXIMUM_STAKE
---@param now integer
---@param randomFunction fun(): number
---@return SurvivorRun|nil
---@return FlipRefusal|nil
function Survivor.Begin(myName, stake, now, randomFunction)
    Survivor.ResolvePending(now)   -- a run left open by a crash is booked before the next one starts (and before the funds check)
    if stake == 0 then return Survivor.NewRun(myName, 0, randomFunction) end
    local refused = addon.Games.Refusal(myName, stake, true)
    if refused then return nil, refused end
    settings().survivorPending = { name = myName, c = stake, t = now }
    return Survivor.NewRun(myName, stake, randomFunction)
end

-- Books the end of a run (Survivor.Net: the percent reached, or the stake lost before 1:00) and clears the pending mark. Returns the signed net
-- in copper (the record's value) and what the money pool got (a win cut to the daily limit left); 0, 0 in free play.
---@param run SurvivorRun
---@param now integer
---@return integer net
---@return integer paid
function Survivor.Settle(run, now)
    run.finished = run.finished or "lost"
    local net = Survivor.Net(run)
    run.net, run.paid = net, 0
    addon.Boards.Submit(run.name, "survivor", math.floor(run.time or 0), now)
    if run.stake == 0 then return 0, 0 end
    settings().survivorPending = nil
    local stored, _, paid = addon.Games.RecordPlay(run.name, "survivor", run.stake, net, now, run.bombed)
    run.paid = stored and paid or 0
    return net, run.paid
end

-- A run that was still pending (the game was closed or reloaded mid-run) is booked at the percent it had reached, or as
-- lost before 1:00 (a mark written before the percent payouts carries `factor` and is converted). Returns
-- true when one was booked.
---@param now integer
---@return boolean
function Survivor.ResolvePending(now)
    local character = addon.Store.Character()
    local pending = character.survivorPending
    if pending == nil then return false end
    character.survivorPending = nil
    if type(pending) ~= "table" or addon.Store.db.readonly then return false end
    local stake = addon.Utility.SafeInteger(pending.c, 1, addon.Games.MAXIMUM_STAKE)
    if not stake or not addon.Utility.IsSafeName(pending.name) then return false end
    local pct = addon.Utility.SafeInteger(pending.pct, 101, Survivor.MAXIMUM_PERCENT)
    if not pct then
        local factor = addon.Utility.SafeInteger(pending.factor, 2, addon.Games.SURVIVOR_MAXIMUM_FACTOR)
        pct = factor and percentOfOldFactor(factor) or nil
    end
    local stored = addon.Games.RecordPlay(pending.name, "survivor", stake, pct and Survivor.WinNet(stake, pct) or -stake, now)
    return stored and true or false
end
