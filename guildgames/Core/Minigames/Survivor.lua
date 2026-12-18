local addonName, addon = ...

-- Survivor (third game). Pure Lua: the whole simulation, so it runs and is balanced offline. UI/SurvivorArena.lua only
-- draws a run and forwards the item choices.
--
-- A tower stands in the middle of the arena. Monsters walk in from the edges and hurt the tower while they touch it. The
-- tower fights on its own with its attacks: it starts with a bolt (projectile at the nearest monster); more abilities
-- come from level-ups. Kills give experience; every level offers up to 3 abilities (new ones or a level of an owned one)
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
---@field kind "shot"|"hit"|"kill"|"cleave"|"nova"|"blast"|"zap"|"hurt"|"shieldbreak"|"levelup"|"milestone"|"capped"|"revive"|"lost"
---@field weapon? string shot, blast, zap: the ability key (blast: also "retribution" and "revenge", around the tower)
---@field points? number[][] zap: the chain's points { x, y }, from the tower
---@field pct? integer milestone, capped: the payout percent reached
---@field x? number
---@field y? number
---@field radius? number
---@field enemy? string

---@class SurvivorChoice
---@field key string item key (Survivor.ITEM_BY_KEY), or "heal" (the fallback when nothing can level)
---@field level integer the level it reaches when picked (0 for the heal)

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
---@field undyingUsed? boolean undying has risen the tower in this run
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

-- what the upgrades upgrade (Survivor.Unlocked)
local PROJECTILES = { "bolt", "arcane", "shadow", "arrows", "fireball", "icelance", "knives", "axe" }
local AREAS = { "cleave", "nova", "fireball", "smite", "starfall", "bramble", "frostaura", "revenge", "retribution" }
local ATTACKS = { "bolt", "cleave", "nova", "arcane", "shadow", "arrows", "lightning", "fireball", "icelance", "smite",
    "knives", "axe", "starfall" }
local DAMAGING = { "thorns", "deflect", "revenge", "retribution" }
for _, key in ipairs(ATTACKS) do DAMAGING[#DAMAGING + 1] = key end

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
        requires = ATTACKS },
    { key = "volley", kind = "upgrade", maximum = 2, icon = "Interface\\Icons\\Ability_Marksmanship", color = { 1, 0.85, 0.4 },
        requires = PROJECTILES },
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
        requires = { "regen", "leech", "siphon" } },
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

-- damage multiplier of "might"
---@param run SurvivorRun
---@return number
local function might(run) return 1 + 0.2 * (run.items.might or 0) end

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
---@field bramble number px beyond the wall that thorns still reach
---@field siphon number share of thorns, deflect and venom damage healed
---@field retribution number damage of the blast when the barrier breaks
---@field overgrowth number most green shield points from healing at full health
---@field revenge number damage of a revenge shockwave
---@field laststandTaken number damage taken multiplier below LASTSTAND_HEALTH
---@field laststandHealing number healing multiplier below LASTSTAND_HEALTH
---@field frostRadius number frost aura reach around the tower (px, from the wall of the monster)
---@field frostSlow number share of speed lost inside the frost aura
---@field undying number health share the tower rises with (0: not owned)

Survivor.BARRIER_PAUSE, Survivor.BARRIER_REFILL = 3, 20   -- seconds without damage, then refill per second
Survivor.VENOM_SECONDS = 3
Survivor.RETRIBUTION_RADIUS = 55
-- revenge has no push: with cleave and the nova it held every monster off the tower and a run never ended
Survivor.REVENGE_THRESHOLD, Survivor.REVENGE_RADIUS = 30, 60
Survivor.REVENGE_COOLDOWN = 1   -- at most one shockwave a second, whatever the damage taken
Survivor.LASTSTAND_HEALTH = 0.4
Survivor.UNDYING_SECONDS = 2
Survivor.UNDYING_HEALTH = { 0.2, 0.35, 0.5 }

-- The tower's defensive numbers from its items (one place, also shown in the UI).
---@param run SurvivorRun
---@return DefenseStats
function Survivor.DefenseStats(run)
    local items = run.items
    local bulwark = items.bulwark or 0
    local shield = (items.barrier or 0) > 0 and 15 * items.barrier + 5 * bulwark or 0
    local laststand = items.laststand or 0
    local frost = items.frostaura or 0
    return { armor = 0.85 ^ (items.armor or 0), deflect = math.min(0.6, 0.1 * (items.deflect or 0)), reflect = 3,
        thorns = 5 * (items.thorns or 0) * might(run), shield = shield,
        shieldPause = Survivor.BARRIER_PAUSE - 0.5 * bulwark, shieldRefill = Survivor.BARRIER_REFILL * (1 + 0.25 * bulwark),
        leech = 0.6 * (items.leech or 0), venom = 4 * (items.venom or 0) * might(run), bramble = 8 * (items.bramble or 0) * area(run),
        siphon = 0.04 * (items.siphon or 0),
        retribution = (items.retribution or 0) > 0 and shield * (0.6 + 0.3 * items.retribution) * might(run) or 0,
        overgrowth = 10 * (items.overgrowth or 0), revenge = 12 * (items.revenge or 0) * might(run),
        laststandTaken = 1 - 0.1 * laststand, laststandHealing = 1 + 0.5 * laststand,
        frostRadius = frost > 0 and (45 + 5 * frost) * area(run) or 0, frostSlow = 0.08 * frost,
        undying = Survivor.UNDYING_HEALTH[items.undying or 0] or 0 }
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
    if ranged then
        local stats = ranged.stats(level)
        stats.damage, stats.cooldown = stats.damage * might(run), stats.cooldown * haste(run)
        if ranged.fire == "projectile" then
            stats.count = stats.count + (run.items.volley or 0)                 -- volley: +1 projectile per volley
            stats.pierce = (stats.pierce or 0) + (run.items.pierce or 0)        -- penetration: +1 monster passed through
        end
        if stats.splash then stats.splash = stats.splash * area(run) end
        if stats.radius then stats.radius = stats.radius * area(run) end
        stats.shots = stats.count
        return stats
    elseif key == "cleave" then
        return { damage = (9 + 5 * (level - 1)) * might(run), cooldown = 1.5 * 0.9 ^ (level - 1) * haste(run),
            radius = (36 + 5 * level) * area(run) }
    end
    return { damage = (5 + 4 * (level - 1)) * might(run), cooldown = 4.5 * 0.9 ^ (level - 1) * haste(run),
        radius = (70 + 10 * level) * area(run) }
end

Survivor.NOVA_SLOW_SECONDS, Survivor.NOVA_SLOW_FACTOR = 2, 0.45
Survivor.CLEAVE_KNOCKBACK = 10

------------------------------------------------------------------ run

---@param level integer
---@return integer experience to the next level
local function experienceFor(level) return 3 + 2 * level end

-- A new run (no storage; Survivor.Begin also books the stake as pending).
---@param name string
---@param stake integer
---@param randomFunction fun(): number
---@return SurvivorRun
function Survivor.NewRun(name, stake, randomFunction)
    return { name = name, stake = stake, random = randomFunction, time = 0, hp = Survivor.BASE_HP,
        maxHp = Survivor.BASE_HP, level = 1, xp = 0, xpNext = experienceFor(1), kills = 0, items = { bolt = 1 },
        cooldowns = { bolt = 0.4 }, spirals = {}, enemies = {}, projectiles = {}, spawnTimer = 0.5, nextID = 0,
        backlog = 0, maxAlive = 0, choices = nil, pendingLevels = 0, finished = nil, events = {}, accumulator = 0,
        shield = 0, shieldPause = 0, overgrowth = 0, revengeCharge = 0, revengeCooldown = 0, invulnerable = 0 }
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
    local _, healthFactor = Survivor.Difficulty(run.time)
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
-- least one ability it upgrades.
---@param run SurvivorRun
---@param item SurvivorItem
---@return boolean
function Survivor.Unlocked(run, item)
    if not item.requires then return true end
    for _, key in ipairs(item.requires) do
        if (run.items[key] or 0) > 0 then return true end
    end
    return false
end

-- Up to OFFER_SIZE different abilities that can still level up, drawn at random: owned ones below their maximum, and new
-- ones whose group has room and that are unlocked. A plain heal when nothing can level.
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
    local choices = {}
    while #choices < Survivor.OFFER_SIZE and #open > 0 do
        local index = math.min(#open, 1 + math.floor(run.random() * #open))
        local key = table.remove(open, index)
        choices[#choices + 1] = { key = key, level = (run.items[key] or 0) + 1 }
    end
    if #choices == 0 then choices[1] = { key = Survivor.HEAL.key, level = 0 } end
    return choices
end

-- Takes one of the offered items (index into run.choices). Returns false when there is no such choice.
---@param run SurvivorRun
---@param index integer
---@return boolean
function Survivor.Choose(run, index)
    local choice = run.choices and run.choices[index]
    if not choice then return false end
    if choice.key == Survivor.HEAL.key then
        run.hp = math.min(run.maxHp, run.hp + Survivor.HEAL_AMOUNT)
    else
        local item = Survivor.ITEM_BY_KEY[choice.key]
        run.items[choice.key] = math.min(item.maximum, (run.items[choice.key] or 0) + 1)
        if choice.key == "barrier" or choice.key == "bulwark" then run.shield = Survivor.DefenseStats(run).shield end
        if choice.key == "vitality" then
            run.maxHp = Survivor.BASE_HP + 25 * run.items.vitality
            run.hp = math.min(run.maxHp, run.hp + 25)
        end
    end
    run.choices = nil
    if run.pendingLevels > 0 then
        run.pendingLevels = run.pendingLevels - 1
        run.choices = Survivor.Offer(run)
    end
    return true
end

---@param x number
---@param y number
---@return number
local function length(x, y) return math.sqrt(x * x + y * y) end

-- Damages every monster within `radius` of (x, y) (an explosion or a strike from the sky).
---@param run SurvivorRun
---@param x number
---@param y number
---@param radius number
---@param damage number
---@param weapon string
local function blast(run, x, y, radius, damage, weapon)
    for _, enemy in ipairs(run.enemies) do
        if enemy.hp > 0 and length(enemy.x - x, enemy.y - y) <= radius + enemy.radius then hurtEnemy(run, enemy, damage) end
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
        pierce = stats.pierce or 0, hits = {}, splash = stats.splash, slow = spec.slow, homing = spec.homing,
        boomerang = spec.boomerang }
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
            hurtEnemy(run, current, stats.damage)
            local nextEnemy, best = nil, spec.jump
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
            blast(run, enemy.x, enemy.y, stats.radius, stats.damage, key)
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
                                local away = math.max(1, distance(enemy))
                                enemy.x = enemy.x + enemy.x / away * Survivor.CLEAVE_KNOCKBACK
                                enemy.y = enemy.y + enemy.y / away * Survivor.CLEAVE_KNOCKBACK
                            end
                            hurtEnemy(run, enemy, stats.damage)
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
                    hurtEnemy(run, enemy, projectile.damage)
                    if projectile.splash then
                        blast(run, projectile.x, projectile.y, projectile.splash, projectile.damage * 0.6, projectile.weapon)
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
local function strikeBack(run, enemy, damage, defense, poisons)
    local dealt = math.min(damage, enemy.hp)
    hurtEnemy(run, enemy, damage)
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
            if (enemy.poison or 0) > 0 then   -- venom ticks
                enemy.poison = math.max(0, enemy.poison - stepSeconds)
                strikeBack(run, enemy, enemy.poisonDps * stepSeconds, defense, false)
            end
        end
        if enemy.hp > 0 then
            local length = distance(enemy)
            local contact = Survivor.TOWER_RADIUS + enemy.radius
            if length > contact then
                local factor = enemy.slow > 0 and Survivor.NOVA_SLOW_FACTOR or 1
                if defense.frostSlow > 0 and length - enemy.radius <= Survivor.TOWER_RADIUS + defense.frostRadius then
                    factor = factor * (1 - defense.frostSlow)
                end
                local step = math.min(enemy.speed * stepSeconds * factor, length - contact)
                enemy.x, enemy.y = enemy.x - enemy.x / length * step, enemy.y - enemy.y / length * step
                -- bramble: thorns reach monsters before they touch
                if defense.thorns > 0 and defense.bramble > 0 and length - step - contact <= defense.bramble then
                    strikeBack(run, enemy, defense.thorns * stepSeconds, defense, true)
                end
            else
                touching = true
                local damage = enemy.damage * defense.armor * stepSeconds
                local deflected = damage * defense.deflect
                incoming = incoming + damage - deflected
                local back = deflected * defense.reflect + defense.thorns * stepSeconds
                if back > 0 then strikeBack(run, enemy, back, defense, true) end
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
        if defense.revenge > 0 then run.revengeCharge = math.min(Survivor.REVENGE_THRESHOLD, run.revengeCharge + incoming) end
    else
        run.shieldPause = math.max(0, run.shieldPause - stepSeconds)
        if run.shieldPause == 0 then run.shield = math.min(defense.shield, run.shield + defense.shieldRefill * stepSeconds) end
    end
    -- blasts after the monster loop: what they kill is counted once and leaves the list next step
    if broke and defense.retribution > 0 then
        blast(run, 0, 0, Survivor.RETRIBUTION_RADIUS * area(run), defense.retribution, "retribution")
    end
    run.revengeCooldown = math.max(0, run.revengeCooldown - stepSeconds)
    if defense.revenge > 0 and run.revengeCharge >= Survivor.REVENGE_THRESHOLD and run.revengeCooldown == 0 then
        run.revengeCharge, run.revengeCooldown = 0, Survivor.REVENGE_COOLDOWN
        blast(run, 0, 0, Survivor.REVENGE_RADIUS * area(run), defense.revenge, "revenge")
    end
    return touching
end

---@param run SurvivorRun
---@param stepSeconds number
local function step(run, stepSeconds)
    run.time = run.time + stepSeconds
    run.invulnerable = math.max(0, run.invulnerable - stepSeconds)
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
    -- undying: once per run the fallen tower rises again and takes no damage for a moment
    if run.hp <= 0 and not run.undyingUsed and (run.items.undying or 0) > 0 then
        run.undyingUsed = true
        run.hp = run.maxHp * Survivor.DefenseStats(run).undying
        run.invulnerable = Survivor.UNDYING_SECONDS
        emit(run, { kind = "revive" })
    end
    -- levels
    while run.xp >= run.xpNext do
        run.xp = run.xp - run.xpNext
        run.level = run.level + 1
        run.xpNext = experienceFor(run.level)
        if run.choices then run.pendingLevels = run.pendingLevels + 1 else run.choices = Survivor.Offer(run) end
        emit(run, { kind = "levelup" })
    end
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
