local addonName, addon = ...

-- Companion duel abilities: the 100 learnable moves (8 elements, 4 rarities) as data, and the one generic resolve
-- that runs an ability's effect list through the duel helpers. Every effect type of EFFECTS is one helper below; a new
-- ability is a new data entry, never new engine code. Pure Lua. Loaded after DuelMoves, before Duel.
-- Ids are wire data and saved data (a companion's moves, a duel action): an id never changes and is never reused.
-- Learners may be widened after release, never narrowed (a learned move must stay valid on the wire and when saved).
-- An ability is retired with `retired = true`, never removed: companions keep it, its book stays, nobody learns it anew.
-- Every ability has a spellbook item (Items, kind "spellbook") that teaches it.
---@class DuelAbilitiesModule
local DuelAbilities = {}
addon.DuelAbilities = DuelAbilities
local Text = addon.Text
local DuelMoves = addon.DuelMoves
local DuelEffects = addon.DuelEffects

local ICONS = "Interface\\Icons\\"

-- The eight elements: name, icon and colour. Base moves (Attack, Block, Defense Up, Attack Up) are physical.
DuelAbilities.ELEMENTS = { "physical", "fire", "frost", "nature", "arcane", "shadow", "holy", "storm" }
DuelAbilities.ELEMENT_INFO = {
    physical = { name = Text["Physical"], icon = ICONS .. "INV_Sword_04", color = { 0.85, 0.85, 0.82 } },
    fire = { name = Text["Fire"], icon = ICONS .. "Spell_Fire_FlameBolt", color = { 1, 0.5, 0.12 } },
    frost = { name = Text["Frost"], icon = ICONS .. "Spell_Frost_FrostBolt02", color = { 0.55, 0.82, 1 } },
    nature = { name = Text["Nature"], icon = ICONS .. "Spell_Nature_Thorns", color = { 0.35, 0.9, 0.3 } },
    arcane = { name = Text["Arcane"], icon = ICONS .. "Spell_Arcane_Blast", color = { 0.72, 0.45, 1 } },
    shadow = { name = Text["Shadow"], icon = ICONS .. "Spell_Shadow_ShadowBolt", color = { 0.42, 0.22, 0.62 } },
    holy = { name = Text["Holy"], icon = ICONS .. "Spell_Holy_HolyBolt", color = { 1, 0.86, 0.35 } },
    storm = { name = Text["Storm"], icon = ICONS .. "Spell_Nature_Lightning", color = { 0.75, 0.97, 1 } },
}

-- Creature types by name -> the WoW creature type id (the companion's st.type, a fighter's `ty`). Abilities name types
-- only by these names; they become ids once on load. Type 0 (unknown) has no name.
DuelAbilities.CREATURE_TYPES = { beast = 1, dragonkin = 2, demon = 3, elemental = 4, giant = 5, undead = 6, humanoid = 7,
    critter = 8, mechanical = 9, unspecified = 10, aberration = 15 }
-- display names of the creature types
DuelAbilities.TYPE_TEXTS = { beast = Text["Beast"], dragonkin = Text["Dragonkin"], demon = Text["Demon"],
    elemental = Text["Elemental"], giant = Text["Giant"], undead = Text["Undead"], humanoid = Text["Humanoid"],
    critter = Text["Critter"], mechanical = Text["Mechanical"], unspecified = Text["Not specified"], aberration = Text["Aberration"] }

-- Creature type name -> the element it resists and the one it is weak to. A type without an entry (aberration,
-- unknown) takes normal damage from everything.
DuelAbilities.MATCHUP_FACTORS = { resists = 0.75, weak = 1.5 }
DuelAbilities.MATCHUPS = {
    beast = { resists = "nature", weak = "fire" },
    dragonkin = { resists = "fire", weak = "frost" },
    demon = { resists = "shadow", weak = "holy" },
    elemental = { resists = "storm", weak = "nature" },
    giant = { resists = "physical", weak = "arcane" },
    undead = { resists = "frost", weak = "holy" },
    humanoid = { resists = "holy", weak = "shadow" },
    critter = { resists = "arcane", weak = "physical" },
    mechanical = { resists = "nature", weak = "storm" },
}

-- Who can learn an ability: `learners` = creature type names; absent = every companion. The 10 legendaries and a few
-- signature epics/rares are bound; every type below can learn at least one legendary; type 0 only the open ones.
DuelAbilities.LEARNER_TYPES = { "beast", "dragonkin", "demon", "elemental", "giant", "undead", "humanoid", "critter",
    "mechanical", "aberration" }
DuelAbilities.LEARNER_LIMITS = { bound = { 15, 25 } }

-- Rarity: how many of the 100, the stat budget of a design (power of a pure damage ability, cooldown in own turns)
-- and the border colour; bookPrice: AzeCoin of its spellbook in the book shop.
DuelAbilities.RARITIES = {
    common = { count = 40, power = { 20, 55 }, cooldown = { 0, 3 }, name = Text["Common"], color = { 1, 1, 1 }, bookPrice = 100 },
    rare = { count = 30, power = { 18, 75 }, cooldown = { 1, 4 }, name = Text["Rare"], color = { 0.0, 0.44, 0.87 }, bookPrice = 300 },
    epic = { count = 20, power = { 25, 95 }, cooldown = { 2, 5 }, name = Text["Epic"], color = { 0.64, 0.21, 0.93 }, bookPrice = 800 },
    legendary = { count = 10, power = { 45, 150 }, cooldown = { 0, 5 }, name = Text["Legendary"], color = { 1, 0.5, 0 }, bookPrice = 2000 },
}

-- The effect vocabulary: every effect of an ability is one of these, with exactly these fields.
-- chance: percent (absent = always); turns: the target's or user's own turns; pct: percent of maximum health.
DuelAbilities.EFFECTS = {
    dot = { "kind", "chance", "turns", "pct" },          -- damage over time; kind burn|bleed|poison|decay
    hot = { "turns", "pct" },                            -- the user heals pct each of its turns
    heal = { "pct" },                                    -- the user heals pct now
    teamHeal = { "pct" },                                -- every living team member heals pct (also the waiting ones)
    lifesteal = { "pct" },                               -- the user heals pct of the damage dealt
    recoil = { "pct" },                                  -- the user takes pct of the damage dealt
    selfDamage = { "pct" },                              -- the user loses pct of its maximum health
    stage = { "who", "stat", "stages", "chance" },       -- who self|target, stat atk|def, stages -2..+2
    shield = { "pct", "turns" },                         -- absorbs damage up to pct of the user's maximum
    guard = { "share" },                                 -- the next hit before the user's next turn deals share (0 = none)
    stun = { "chance" },                                 -- the target skips its next turn
    selfStun = {},                                       -- the user skips its next turn
    sleep = { "chance", "turns" },                       -- the target skips turns until hit or the turns are over
    silence = { "turns" },                               -- the target may only use abilities without a cooldown
    taunt = { "turns" },                                 -- the target may only use abilities that deal damage
    cleanse = {},                                        -- removes the user's damage over time, control and lowered stages
    dispel = {},                                         -- removes the target's raised stages and shield
    multiHit = { "minimum", "maximum" },                 -- power is per hit; each hit can be blocked
    execute = { "below", "bonus", "kill" },              -- target under below% health: +bonus% damage, or faints when kill
    counter = { "pct" },                                 -- the next hit taken before the user's next turn: pct back to the attacker
    charge = {},                                         -- the first use only charges (the turn is used), the hit comes next turn
    pierce = {},                                         -- ignores block, guard, shield and the target's raised defense
    forceSwitch = {},                                    -- the target is replaced by a random living team member
    field = { "element", "turns", "bonus" },             -- abilities of element deal +bonus% for both sides
    sacrifice = {},                                      -- the user faints after the hit
    bonusVsStatus = { "status", "bonus" },               -- +bonus% damage when the target has status burn|poison|bleed|decay|control|boosted
    requires = { "condition", "value" },                 -- only usable when: selfBelow (health %), targetAsleep
    resetCooldowns = {},                                 -- all the user's other cooldowns are ready again
    noRepeat = {},                                       -- not twice in a row
    revive = { "pct" },                                  -- the first fainted team member returns with pct health, once per duel and side
    -- the moment decides (conditions and counts: DuelEffects.CONDITIONS, DuelEffects.COUNTS)
    when = { "condition", "value", "power", "effects", "instead", "keepSleep" },   -- holds: power replaces the ability's, effects join; else instead joins
    scale = { "per", "add", "most" },                    -- + add power per count, at most `most` times
    bolts = { "per", "power", "most" },                  -- one more hit of power per count, at most `most`
    strike = { "power" },                                -- one more hit of power
    splash = { "pct" },                                  -- a waiting enemy takes pct of the damage dealt (never faints from it)
    -- what lies on the field is used up, moved or renewed
    burst = { "kind", "factor" },                        -- the rest of the target's damage over time (kind, or all) x factor at once
    feast = { "pct" },                                   -- every damage over time on both fighters ends; each heals the user pct
    passOn = {},                                         -- the user's damage over time, silence, taunt, lowered stages go to the target
    steal = {},                                          -- the target's raised stages go to the user
    throw = { "kind" },                                  -- the target is replaced; its damage over time kind jumps to the new one
    rekindle = { "kind" },                               -- the target's damage over time kind starts over
    shatter = { "factor" },                              -- the user's shield breaks and hits the target for its points x factor
    jam = { "turns" },                                   -- the running cooldown of the target's last move lasts longer
    cashIn = {},                                         -- the rest of the user's heal over time at once, and as much damage
    lock = { "turns" },                                  -- the target's cooldown move that is ready first waits longer
    plague = { "kind", "turns", "pct" },                 -- a damage over time on every living enemy; a waiting one suffers it once it fights
    rotate = { "forms" },                                -- each use since it entered takes the next of forms { power, effects }
    -- what waits (DuelWaits): marks on the target
    weaken = { "uses", "pct" },                          -- its next attacks deal pct less, each raises its opponent's attack by a stage
    panic = {},                                          -- the next time it is hit a random team member takes its place
    echo = { "power" },                                  -- while silenced, each of its moves strikes it back
    -- on the user
    smoke = { "pct" },                                   -- until its next turn the next attack on it misses; its next attack then deals pct more
    crystal = {},                                        -- until its next turn whoever hits it skips its next turn
    coating = { "uses", "kind", "turns", "pct", "bonus" },   -- its next hitting moves add a damage over time; bonus% against a target that has it
    bloodthirst = { "turns" },                           -- each enemy it finishes raises its attack and readies its moves
    -- on a side of the field
    vines = { "turns", "pct" },                          -- an enemy that leaves or enters loses pct (never its last health)
    jets = { "turns", "pct" },                           -- an enemy that uses a move with a cooldown loses pct
    stew = { "turns", "pct" },                           -- whoever fights for the user's side heals pct at the start of its turns
    pack = { "power", "hits" },                          -- bites at the end of each own turn until the side was hit so many times
}

local function ability(fields) return fields end

---@class DuelAbility: DuelMove
---@field element string
---@field rarity string
---@field power number per hit
---@field accuracy number percent
---@field cooldown integer own turns
---@field effects table[]
---@field learners string[]|nil creature type names
---@field show? "spin" how the battle view plays its hits
---@field retired? true kept for saved data, never taught anew
---@field replaced? true a boss move whose boss uses a catalog skill (BossSkillData): books and companions that have it keep it, nothing gives it any more

---@type DuelAbility[]
DuelAbilities.LIST = {
    ------------------------------------------------------------------ physical (14: 5 common, 4 rare, 3 epic, 2 legendary)
    ability({ id = "rake", name = Text["Rake"], icon = ICONS .. "Ability_Druid_Disembowel", element = "physical", rarity = "common", power = 50, accuracy = 90, cooldown = 0,
        effects = {},
        description = Text["A fast claw strike that hits harder than Attack but misses one time in ten."] }),
    ability({ id = "headbutt", name = Text["Headbutt"], icon = ICONS .. "Ability_Druid_Bash", element = "physical", rarity = "common", power = 40, accuracy = 100, cooldown = 1,
        effects = { { type = "stun", chance = 15 } },
        description = Text["Rams the target; 15% chance to stun it so it skips its next turn."] }),
    ability({ id = "doubleSwipe", name = Text["Double Swipe"], icon = ICONS .. "Ability_Warrior_Cleave", element = "physical", rarity = "common", power = 24, accuracy = 100, cooldown = 1,
        effects = { { type = "multiHit", minimum = 2, maximum = 2 } },
        description = Text["Swipes twice for light damage; a block only stops the first swipe."] }),
    ability({ id = "toughenHide", name = Text["Toughen Hide"], icon = ICONS .. "Spell_Nature_StoneSkinTotem", element = "physical", rarity = "common", power = 0, accuracy = 100, cooldown = 2,
        effects = { { type = "stage", who = "self", stat = "def", stages = 1 }, { type = "heal", pct = 10 } },
        description = Text["Raises its defense by one stage and heals 10% of its maximum health."] }),
    ability({ id = "hamstring", name = Text["Hamstring"], icon = ICONS .. "Ability_ShockWave", element = "physical", rarity = "common", power = 30, accuracy = 100, cooldown = 1,
        effects = { { type = "stage", who = "target", stat = "atk", stages = -1 } },
        description = Text["A light hit that lowers the target's attack by one stage."] }),
    ability({ id = "rendingBite", name = Text["Rending Bite"], icon = ICONS .. "Ability_Gouge", element = "physical", rarity = "rare", power = 40, accuracy = 100, cooldown = 2,
        effects = { { type = "dot", kind = "bleed", turns = 3, pct = 6 } },
        description = Text["Bites deep: the target bleeds for 6% of its maximum health each turn for 3 turns."] }),
    ability({ id = "counterStance", name = Text["Counter Stance"], icon = ICONS .. "Ability_Parry", element = "physical", rarity = "rare", power = 0, accuracy = 100, cooldown = 3,
        effects = { { type = "counter", pct = 50 } },
        description = Text["Waits for the blow: half the damage of the next hit it takes goes back to the attacker."] }),
    ability({ id = "bodySlam", name = Text["Body Slam"], icon = ICONS .. "Ability_Warrior_Charge", element = "physical", rarity = "rare", power = 70, accuracy = 100, cooldown = 2,
        effects = { { type = "recoil", pct = 20 } },
        description = Text["Throws its whole weight at the target; it takes a fifth of the damage itself."] }),
    ability({ id = "sunderArmor", name = Text["Sunder Armor"], icon = ICONS .. "Ability_Warrior_Sunder", element = "physical", rarity = "rare", power = 35, accuracy = 100, cooldown = 2,
        effects = { { type = "stage", who = "target", stat = "def", stages = -1 } },
        description = Text["Hits and cracks the target's armor, lowering its defense by one stage."] }),
    ability({ id = "frenzy", name = Text["Frenzy"], icon = ICONS .. "Ability_GhoulFrenzy", element = "physical", rarity = "epic", power = 25, accuracy = 100, cooldown = 3, learners = { "beast", "demon", "critter" },
        effects = { { type = "multiHit", minimum = 2, maximum = 5 } },
        description = Text["Goes wild and strikes 2 to 5 times in a row."] }),
    ability({ id = "finishingBlow", name = Text["Finishing Blow"], icon = ICONS .. "INV_Sword_48", element = "physical", rarity = "epic", power = 50, accuracy = 100, cooldown = 3,
        effects = { { type = "execute", below = 30, bonus = 100 } },
        description = Text["A heavy blow that deals double damage to a target below 30% health."] }),
    ability({ id = "ironWall", name = Text["Iron Wall"], icon = ICONS .. "Ability_Warrior_ShieldWall", element = "physical", rarity = "epic", power = 0, accuracy = 100, cooldown = 4, learners = { "giant", "mechanical" },
        effects = { { type = "stage", who = "self", stat = "def", stages = 2 }, { type = "guard", share = 25 } },
        description = Text["Braces itself: defense up by two stages, and the next hit before its next turn deals only a quarter."] }),
    ability({ id = "earthshatter", name = Text["Earthshatter"], icon = ICONS .. "Spell_Nature_Earthquake", element = "physical", rarity = "legendary", power = 120, accuracy = 90, cooldown = 4, learners = { "elemental", "giant" },
        effects = { { type = "charge" }, { type = "pierce" } },
        description = Text["Gathers its strength for a turn, then smashes the ground for huge damage that no block or shield stops."] }),
    ability({ id = "lastStand", name = Text["Last Stand"], icon = ICONS .. "Spell_Holy_AshesToAshes", element = "physical", rarity = "legendary", power = 0, accuracy = 100, cooldown = 5, learners = { "beast", "humanoid", "critter" },
        effects = { { type = "requires", condition = "selfBelow", value = 30 }, { type = "heal", pct = 50 },
            { type = "stage", who = "self", stat = "atk", stages = 1 } },
        description = Text["Only below 30% health: heals half its maximum health and raises its attack by one stage."] }),

    ------------------------------------------------------------------ fire (13: 5 common, 4 rare, 3 epic, 1 legendary)
    ability({ id = "emberSpit", name = Text["Ember Spit"], icon = ICONS .. "Spell_Fire_Fireball02", element = "fire", rarity = "common", power = 40, accuracy = 100, cooldown = 0,
        effects = { { type = "dot", kind = "burn", chance = 10, turns = 3, pct = 5 } },
        description = Text["Spits glowing embers; 10% chance to set the target burning for 3 turns."] }),
    ability({ id = "searingClaw", name = Text["Searing Claw"], icon = ICONS .. "Spell_Fire_FlameShock", element = "fire", rarity = "common", power = 50, accuracy = 100, cooldown = 1,
        effects = {},
        description = Text["A claw strike wreathed in flame."] }),
    ability({ id = "kindle", name = Text["Kindle"], icon = ICONS .. "Spell_Fire_Fire", element = "fire", rarity = "common", power = 0, accuracy = 100, cooldown = 2,
        effects = { { type = "stage", who = "self", stat = "atk", stages = 1 }, { type = "hot", turns = 2, pct = 5 } },
        description = Text["Stokes its inner fire: attack up by one stage and it heals 5% for its next 2 turns."] }),
    ability({ id = "smokeScreen", name = Text["Smoke Screen"], icon = ICONS .. "Ability_Rogue_Vanish", element = "fire", rarity = "common", power = 0, accuracy = 100, cooldown = 2,
        effects = { { type = "stage", who = "target", stat = "atk", stages = -1 }, { type = "guard", share = 75 } },
        description = Text["Hides in smoke: the target's attack drops by one stage and the next hit on the user is a quarter weaker."] }),
    ability({ id = "cinderToss", name = Text["Cinder Toss"], icon = ICONS .. "Spell_Fire_Fireball", element = "fire", rarity = "common", power = 35, accuracy = 100, cooldown = 0,
        effects = { { type = "bonusVsStatus", status = "burn", bonus = 50 } },
        description = Text["Throws hot cinders; deals 50% more damage to a burning target."] }),
    ability({ id = "immolate", name = Text["Immolate"], icon = ICONS .. "Spell_Fire_Immolation", element = "fire", rarity = "rare", power = 30, accuracy = 100, cooldown = 2,
        effects = { { type = "dot", kind = "burn", turns = 3, pct = 7 } },
        description = Text["Sets the target ablaze: it burns for 7% of its maximum health each turn for 3 turns."] }),
    ability({ id = "flameShield", name = Text["Flame Shield"], icon = ICONS .. "Spell_Fire_FireArmor", element = "fire", rarity = "rare", power = 0, accuracy = 100, cooldown = 3,
        effects = { { type = "shield", pct = 20, turns = 2 }, { type = "counter", pct = 25 } },
        description = Text["Wraps itself in fire: a shield of 20% of its maximum health for 2 turns, and the next attacker gets burned for a quarter of its hit."] }),
    ability({ id = "scorch", name = Text["Scorch"], icon = ICONS .. "Spell_Fire_SoulBurn", element = "fire", rarity = "rare", power = 65, accuracy = 95, cooldown = 2,
        effects = {},
        description = Text["A blast of fire for strong damage."] }),
    ability({ id = "heatWave", name = Text["Heat Wave"], icon = ICONS .. "Spell_Fire_SelfDestruct", element = "fire", rarity = "rare", power = 45, accuracy = 100, cooldown = 3,
        effects = { { type = "field", element = "fire", turns = 3, bonus = 25 } },
        description = Text["Hits the target and heats the arena: fire abilities deal 25% more for both sides for 3 turns."] }),
    ability({ id = "inferno", name = Text["Inferno"], icon = ICONS .. "Spell_Fire_Volcano", element = "fire", rarity = "epic", power = 85, accuracy = 90, cooldown = 3,
        effects = { { type = "dot", kind = "burn", chance = 50, turns = 3, pct = 6 } },
        description = Text["Engulfs the target in a firestorm; half the time it keeps burning for 3 turns."] }),
    ability({ id = "phoenixEmber", name = Text["Phoenix Ember"], icon = ICONS .. "Spell_Fire_LavaSpawn", element = "fire", rarity = "epic", power = 0, accuracy = 100, cooldown = 5, learners = { "dragonkin", "elemental" },
        effects = { { type = "cleanse" }, { type = "hot", turns = 4, pct = 10 } },
        description = Text["Rekindles itself: removes burns, bleeds, poisons and lowered stats, then heals 10% for its next 4 turns."] }),
    ability({ id = "blazingSun", name = Text["Blazing Sun"], icon = ICONS .. "Spell_Fire_SunKey", element = "fire", rarity = "epic", power = 0, accuracy = 100, cooldown = 5,
        effects = { { type = "field", element = "fire", turns = 5, bonus = 50 } },
        description = Text["Calls a scorching sun: fire abilities deal 50% more for both sides for 5 turns."] }),
    ability({ id = "dragonfire", name = Text["Dragonfire"], icon = ICONS .. "INV_Misc_Head_Dragon_01", element = "fire", rarity = "legendary", power = 140, accuracy = 95, cooldown = 4, learners = { "dragonkin" },
        effects = { { type = "dot", kind = "burn", turns = 2, pct = 8 }, { type = "recoil", pct = 25 } },
        description = Text["Breathes ancient fire: huge damage and a burn for 2 turns, but the user takes a quarter of the damage itself."] }),

    ------------------------------------------------------------------ frost (12: 5 common, 4 rare, 2 epic, 1 legendary)
    ability({ id = "frostbite", name = Text["Frostbite"], icon = ICONS .. "Spell_Frost_FrostArmor", element = "frost", rarity = "common", power = 40, accuracy = 100, cooldown = 0,
        effects = { { type = "stun", chance = 10 } },
        description = Text["An icy bite; 10% chance to freeze the target so it skips its next turn."] }),
    ability({ id = "iceShard", name = Text["Ice Shard"], icon = ICONS .. "Spell_Frost_FrostBolt", element = "frost", rarity = "common", power = 50, accuracy = 100, cooldown = 1,
        effects = {},
        description = Text["Hurls a sharp shard of ice."] }),
    ability({ id = "chillingMist", name = Text["Chilling Mist"], icon = ICONS .. "Spell_Frost_FreezingBreath", element = "frost", rarity = "common", power = 0, accuracy = 100, cooldown = 2,
        effects = { { type = "stage", who = "target", stat = "atk", stages = -1 } },
        description = Text["A freezing mist numbs the target, lowering its attack by one stage."] }),
    ability({ id = "frostArmor", name = Text["Frost Armor"], icon = ICONS .. "Spell_Frost_FrostArmor02", element = "frost", rarity = "common", power = 0, accuracy = 100, cooldown = 2,
        effects = { { type = "stage", who = "self", stat = "def", stages = 1 }, { type = "shield", pct = 10, turns = 1 } },
        description = Text["Coats itself in ice: defense up by one stage and a small shield until its next turn."] }),
    ability({ id = "snowball", name = Text["Snowball"], icon = ICONS .. "INV_Ammo_Snowball", element = "frost", rarity = "common", power = 20, accuracy = 100, cooldown = 0,
        effects = { { type = "multiHit", minimum = 1, maximum = 3 } },
        description = Text["Throws 1 to 3 snowballs, each for light damage."] }),
    ability({ id = "glacialGrip", name = Text["Glacial Grip"], icon = ICONS .. "Spell_Frost_ChainsOfIce", element = "frost", rarity = "rare", power = 35, accuracy = 100, cooldown = 3,
        effects = { { type = "stun", chance = 50 } },
        description = Text["Grabs the target with ice; half the time it is frozen and skips its next turn."] }),
    ability({ id = "iceLance", name = Text["Ice Lance"], icon = ICONS .. "Spell_Frost_ChillingBlast", element = "frost", rarity = "rare", power = 40, accuracy = 100, cooldown = 1,
        effects = { { type = "bonusVsStatus", status = "control", bonus = 100 } },
        description = Text["A piercing lance of ice; deals double damage to a stunned or sleeping target."] }),
    ability({ id = "shatter", name = Text["Shatter"], icon = ICONS .. "Spell_Frost_FrostShock", element = "frost", rarity = "rare", power = 55, accuracy = 100, cooldown = 3,
        effects = { { type = "dispel" } },
        description = Text["Breaks the target's defenses: removes its shield and raised stats, then hits."] }),
    ability({ id = "hailstorm", name = Text["Hailstorm"], icon = ICONS .. "Spell_Frost_WizardMark", element = "frost", rarity = "rare", power = 30, accuracy = 100, cooldown = 3,
        effects = { { type = "field", element = "frost", turns = 4, bonus = 25 } },
        description = Text["Hail pelts the target and the arena: frost abilities deal 25% more for both sides for 4 turns."] }),
    ability({ id = "deepFreeze", name = Text["Deep Freeze"], icon = ICONS .. "Spell_Frost_Glacier", element = "frost", rarity = "epic", power = 0, accuracy = 90, cooldown = 4,
        effects = { { type = "sleep", turns = 2 } },
        description = Text["Freezes the target solid: it can't act for up to 2 turns, until something hits it."] }),
    ability({ id = "blizzard", name = Text["Blizzard"], icon = ICONS .. "Spell_Frost_IceStorm", element = "frost", rarity = "epic", power = 75, accuracy = 90, cooldown = 3,
        effects = { { type = "stage", who = "target", stat = "atk", stages = -1, chance = 50 } },
        description = Text["A howling blizzard for heavy damage; half the time it also lowers the target's attack."] }),
    ability({ id = "absoluteZero", name = Text["Absolute Zero"], icon = ICONS .. "Spell_Frost_Frost", element = "frost", rarity = "legendary", power = 110, accuracy = 95, cooldown = 4, learners = { "elemental", "undead" },
        effects = { { type = "stun", chance = 100 }, { type = "selfStun" } },
        description = Text["Drains all warmth: huge damage and the target is frozen for a turn, but the user is frozen too."] }),

    ------------------------------------------------------------------ nature (13: 5 common, 4 rare, 3 epic, 1 legendary)
    ability({ id = "thornLash", name = Text["Thorn Lash"], icon = ICONS .. "Spell_Nature_Thorns", element = "nature", rarity = "common", power = 40, accuracy = 100, cooldown = 0,
        effects = { { type = "dot", kind = "bleed", chance = 20, turns = 2, pct = 5 } },
        description = Text["Whips the target with thorns; 20% chance it bleeds for 2 turns."] }),
    ability({ id = "venomFang", name = Text["Venom Fang"], icon = ICONS .. "Ability_PoisonSting", element = "nature", rarity = "common", power = 30, accuracy = 100, cooldown = 1,
        effects = { { type = "dot", kind = "poison", turns = 4, pct = 4 } },
        description = Text["A poisoned bite: the target loses 4% of its maximum health each turn for 4 turns."] }),
    ability({ id = "oakhide", name = Text["Oakhide"], icon = ICONS .. "Spell_Nature_StoneClawTotem", element = "nature", rarity = "common", power = 0, accuracy = 100, cooldown = 2,
        effects = { { type = "stage", who = "self", stat = "def", stages = 1 }, { type = "hot", turns = 2, pct = 5 } },
        description = Text["Grows a skin of bark: defense up by one stage and it heals 5% for its next 2 turns."] }),
    ability({ id = "sporeCloud", name = Text["Spore Cloud"], icon = ICONS .. "Spell_Nature_Sleep", element = "nature", rarity = "common", power = 0, accuracy = 100, cooldown = 3,
        effects = { { type = "sleep", chance = 40, turns = 2 } },
        description = Text["Releases drowsy spores; 40% chance the target falls asleep for up to 2 turns."] }),
    ability({ id = "entangle", name = Text["Entangle"], icon = ICONS .. "Spell_Nature_StrangleVines", element = "nature", rarity = "common", power = 25, accuracy = 100, cooldown = 2,
        effects = { { type = "stun", chance = 30 } },
        description = Text["Roots burst from the ground; 30% chance the target is held and skips its next turn."] }),
    ability({ id = "rejuvenate", name = Text["Rejuvenate"], icon = ICONS .. "Spell_Nature_Rejuvenation", element = "nature", rarity = "rare", power = 0, accuracy = 100, cooldown = 3,
        effects = { { type = "hot", turns = 4, pct = 8 } },
        description = Text["Soothing growth heals it for 8% of its maximum health each turn for 4 turns."] }),
    ability({ id = "sappingRoots", name = Text["Sapping Roots"], icon = ICONS .. "Spell_Nature_Regenerate", element = "nature", rarity = "rare", power = 40, accuracy = 100, cooldown = 2,
        effects = { { type = "lifesteal", pct = 50 } },
        description = Text["Roots drink from the target: the user heals half the damage dealt."] }),
    ability({ id = "toxicCloud", name = Text["Toxic Cloud"], icon = ICONS .. "Spell_Nature_CorrosiveBreath", element = "nature", rarity = "rare", power = 0, accuracy = 100, cooldown = 3,
        effects = { { type = "dot", kind = "poison", turns = 5, pct = 5 }, { type = "stage", who = "target", stat = "def", stages = -1 } },
        description = Text["A choking cloud: poisons the target for 5 turns and lowers its defense by one stage."] }),
    ability({ id = "stampede", name = Text["Stampede"], icon = ICONS .. "Ability_Hunter_Pet_Boar", element = "nature", rarity = "rare", power = 65, accuracy = 95, cooldown = 2, learners = { "beast", "giant" },
        effects = {},
        description = Text["Calls the herd: a crushing charge for strong damage."] }),
    ability({ id = "overgrowth", name = Text["Overgrowth"], icon = ICONS .. "Spell_Nature_ProtectionformNature", element = "nature", rarity = "epic", power = 0, accuracy = 100, cooldown = 5,
        effects = { { type = "field", element = "nature", turns = 5, bonus = 50 }, { type = "hot", turns = 3, pct = 5 } },
        description = Text["The arena runs wild: nature abilities deal 50% more for both sides for 5 turns, and the user heals 5% for 3 turns."] }),
    ability({ id = "wildGrowth", name = Text["Wild Growth"], icon = ICONS .. "Spell_Nature_Tranquility", element = "nature", rarity = "epic", power = 0, accuracy = 100, cooldown = 4,
        effects = { { type = "teamHeal", pct = 20 } },
        description = Text["Heals every living member of its team by 20%, also the ones waiting to fight."] }),
    ability({ id = "plagueBite", name = Text["Plague Bite"], icon = ICONS .. "Spell_Shadow_PlagueCloud", element = "nature", rarity = "epic", power = 50, accuracy = 100, cooldown = 3, learners = { "undead", "aberration" },
        effects = { { type = "dot", kind = "poison", turns = 4, pct = 6 }, { type = "stage", who = "target", stat = "def", stages = -1 } },
        description = Text["A diseased bite: poisons for 6% a turn for 4 turns and lowers the target's defense."] }),
    ability({ id = "wrathOfTheWilds", name = Text["Wrath of the Wilds"], icon = ICONS .. "Ability_Hunter_Pet_Wolf", element = "nature", rarity = "legendary", power = 100, accuracy = 95, cooldown = 4, learners = { "beast" },
        effects = { { type = "dot", kind = "poison", turns = 3, pct = 6 }, { type = "lifesteal", pct = 30 } },
        description = Text["The forest strikes back: heavy damage, a poison for 3 turns, and the user heals 30% of the damage."] }),

    ------------------------------------------------------------------ arcane (12: 5 common, 4 rare, 2 epic, 1 legendary)
    ability({ id = "arcaneBolt", name = Text["Arcane Bolt"], icon = ICONS .. "Spell_Arcane_StarFire", element = "arcane", rarity = "common", power = 35, accuracy = 100, cooldown = 0,
        effects = { { type = "pierce" } },
        description = Text["A bolt of pure magic that no block or shield can stop."] }),
    ability({ id = "manaSpark", name = Text["Mana Spark"], icon = ICONS .. "Spell_Arcane_Arcane01", element = "arcane", rarity = "common", power = 50, accuracy = 100, cooldown = 1,
        effects = {},
        description = Text["A crackling spark of mana."] }),
    ability({ id = "mirrorImage", name = Text["Mirror Image"], icon = ICONS .. "Spell_Magic_LesserInvisibilty", element = "arcane", rarity = "common", power = 0, accuracy = 100, cooldown = 2,
        effects = { { type = "guard", share = 50 } },
        description = Text["Creates a decoy: the next hit before its next turn deals only half."] }),
    ability({ id = "manaShield", name = Text["Mana Shield"], icon = ICONS .. "Spell_Shadow_DetectLesserInvisibility", element = "arcane", rarity = "common", power = 0, accuracy = 100, cooldown = 2,
        effects = { { type = "shield", pct = 15, turns = 3 } },
        description = Text["A shimmering barrier absorbs damage up to 15% of its maximum health for 3 turns."] }),
    ability({ id = "blink", name = Text["Blink"], icon = ICONS .. "Spell_Arcane_Blink", element = "arcane", rarity = "common", power = 0, accuracy = 100, cooldown = 2,
        effects = { { type = "guard", share = 0 }, { type = "noRepeat" } },
        description = Text["Teleports a few steps away: the next hit before its next turn misses completely. Not twice in a row."] }),
    ability({ id = "counterspell", name = Text["Counterspell"], icon = ICONS .. "Spell_Frost_IceShock", element = "arcane", rarity = "rare", power = 20, accuracy = 100, cooldown = 3,
        effects = { { type = "silence", turns = 2 } },
        description = Text["Disrupts the target's magic: for 2 turns it can only use abilities without a cooldown."] }),
    ability({ id = "arcaneMissiles", name = Text["Arcane Missiles"], icon = ICONS .. "Spell_Nature_StarFall", element = "arcane", rarity = "rare", power = 18, accuracy = 100, cooldown = 2,
        effects = { { type = "multiHit", minimum = 3, maximum = 5 } },
        description = Text["Fires 3 to 5 small missiles at the target."] }),
    ability({ id = "polymorph", name = Text["Polymorph"], icon = ICONS .. "Spell_Nature_Polymorph", element = "arcane", rarity = "rare", power = 0, accuracy = 85, cooldown = 4, learners = { "dragonkin", "humanoid" },
        effects = { { type = "sleep", turns = 1 } },
        description = Text["Turns the target into a harmless sheep: it can't act for 1 turn, until something hits it."] }),
    ability({ id = "nullify", name = Text["Nullify"], icon = ICONS .. "Spell_Holy_DispelMagic", element = "arcane", rarity = "rare", power = 30, accuracy = 100, cooldown = 2,
        effects = { { type = "dispel" } },
        description = Text["Hits and wipes away the target's raised stats and shield."] }),
    ability({ id = "timeWarp", name = Text["Time Warp"], icon = ICONS .. "INV_Misc_PocketWatch_02", element = "arcane", rarity = "epic", power = 0, accuracy = 100, cooldown = 5, learners = { "dragonkin", "mechanical", "aberration" },
        effects = { { type = "resetCooldowns" }, { type = "stage", who = "self", stat = "atk", stages = 1 } },
        description = Text["Bends time: all its other abilities are ready again and its attack rises by one stage."] }),
    ability({ id = "arcaneBarrage", name = Text["Arcane Barrage"], icon = ICONS .. "Spell_Arcane_Arcane02", element = "arcane", rarity = "epic", power = 80, accuracy = 100, cooldown = 3,
        effects = { { type = "pierce" } },
        description = Text["A barrage of arcane force for heavy damage that ignores blocks and shields."] }),
    ability({ id = "riftCollapse", name = Text["Rift Collapse"], icon = ICONS .. "Spell_Arcane_PortalDarnassus", element = "arcane", rarity = "legendary", power = 130, accuracy = 85, cooldown = 4, learners = { "demon", "aberration" },
        effects = { { type = "dispel" } },
        description = Text["Tears open a rift that collapses on the target: enormous damage, and its raised stats and shield are gone."] }),

    ------------------------------------------------------------------ shadow (14: 5 common, 4 rare, 3 epic, 2 legendary)
    ability({ id = "gloomStrike", name = Text["Gloom Strike"], icon = ICONS .. "Spell_Shadow_ShadowWordPain", element = "shadow", rarity = "common", power = 45, accuracy = 100, cooldown = 0,
        effects = {},
        description = Text["A strike from the dark, a little stronger than Attack."] }),
    ability({ id = "hex", name = Text["Hex"], icon = ICONS .. "Spell_Shadow_CurseOfTounges", element = "shadow", rarity = "common", power = 0, accuracy = 90, cooldown = 2,
        effects = { { type = "stage", who = "target", stat = "atk", stages = -1 }, { type = "stage", who = "target", stat = "def", stages = -1 } },
        description = Text["A curse that lowers the target's attack and defense by one stage each."] }),
    ability({ id = "lifeTap", name = Text["Life Tap"], icon = ICONS .. "Spell_Shadow_BurningSpirit", element = "shadow", rarity = "common", power = 35, accuracy = 100, cooldown = 1,
        effects = { { type = "lifesteal", pct = 50 } },
        description = Text["Drains life: the user heals half the damage dealt."] }),
    ability({ id = "dread", name = Text["Dread"], icon = ICONS .. "Spell_Shadow_Possession", element = "shadow", rarity = "common", power = 0, accuracy = 100, cooldown = 3,
        effects = { { type = "stun", chance = 50 } },
        description = Text["A wave of terror; half the time the target freezes in fear and skips its next turn."] }),
    ability({ id = "siphon", name = Text["Siphon"], icon = ICONS .. "Spell_Shadow_SiphonMana", element = "shadow", rarity = "common", power = 30, accuracy = 100, cooldown = 1,
        effects = { { type = "dot", kind = "decay", turns = 3, pct = 4 } },
        description = Text["Leaves a creeping decay: the target loses 4% each turn for 3 turns."] }),
    ability({ id = "nightmare", name = Text["Nightmare"], icon = ICONS .. "Spell_Shadow_DeathCoil", element = "shadow", rarity = "rare", power = 75, accuracy = 100, cooldown = 2,
        effects = { { type = "requires", condition = "targetAsleep" } },
        description = Text["Only on a sleeping target: torments its dreams for heavy damage, and it does not wake up."] }),
    ability({ id = "shadowStep", name = Text["Shadow Step"], icon = ICONS .. "Ability_Stealth", element = "shadow", rarity = "rare", power = 45, accuracy = 100, cooldown = 2,
        effects = { { type = "pierce" } },
        description = Text["Steps through the shadows and strikes from behind, past any block or shield."] }),
    ability({ id = "vampiricBite", name = Text["Vampiric Bite"], icon = ICONS .. "Spell_Shadow_LifeDrain02", element = "shadow", rarity = "rare", power = 50, accuracy = 100, cooldown = 2, learners = { "beast", "undead" },
        effects = { { type = "lifesteal", pct = 40 } },
        description = Text["A hungry bite: the user heals 40% of the damage dealt."] }),
    ability({ id = "taunt", name = Text["Taunt"], icon = ICONS .. "Spell_Nature_Reincarnation", element = "shadow", rarity = "rare", power = 0, accuracy = 100, cooldown = 3,
        effects = { { type = "taunt", turns = 2 } },
        description = Text["Goads the target: for 2 turns it can only use abilities that deal damage."] }),
    ability({ id = "soulRend", name = Text["Soul Rend"], icon = ICONS .. "Spell_Shadow_SoulGem", element = "shadow", rarity = "epic", power = 65, accuracy = 100, cooldown = 3,
        effects = { { type = "dot", kind = "decay", turns = 3, pct = 6 } },
        description = Text["Tears at the target's soul: heavy damage, then decay for 6% a turn for 3 turns."] }),
    ability({ id = "darkPact", name = Text["Dark Pact"], icon = ICONS .. "Spell_Shadow_DarkRitual", element = "shadow", rarity = "epic", power = 0, accuracy = 100, cooldown = 4, learners = { "demon" },
        effects = { { type = "selfDamage", pct = 20 }, { type = "stage", who = "self", stat = "atk", stages = 2 } },
        description = Text["Pays in blood: loses 20% of its maximum health, attack up by two stages."] }),
    ability({ id = "eclipse", name = Text["Eclipse"], icon = ICONS .. "Spell_Shadow_Twilight", element = "shadow", rarity = "epic", power = 0, accuracy = 100, cooldown = 5,
        effects = { { type = "field", element = "shadow", turns = 5, bonus = 50 } },
        description = Text["Darkens the sky: shadow abilities deal 50% more for both sides for 5 turns."] }),
    ability({ id = "deathMark", name = Text["Death Mark"], icon = ICONS .. "Spell_Shadow_DeathPact", element = "shadow", rarity = "legendary", power = 60, accuracy = 100, cooldown = 5, learners = { "demon", "undead" },
        effects = { { type = "execute", below = 25, kill = true } },
        description = Text["Marks the target for death: a target below 25% health faints at once; otherwise a solid hit."] }),
    ability({ id = "soulSacrifice", name = Text["Soul Sacrifice"], icon = ICONS .. "Spell_Shadow_SacrificialShield", element = "shadow", rarity = "legendary", power = 150, accuracy = 100, cooldown = 0, learners = { "demon", "undead" },
        effects = { { type = "sacrifice" } },
        description = Text["Gives everything: enormous damage, and the user faints afterwards."] }),

    ------------------------------------------------------------------ holy (11: 5 common, 3 rare, 2 epic, 1 legendary)
    ability({ id = "smite", name = Text["Smite"], icon = ICONS .. "Spell_Holy_HolySmite", element = "holy", rarity = "common", power = 45, accuracy = 100, cooldown = 0,
        effects = {},
        description = Text["A flash of holy light, a little stronger than Attack."] }),
    ability({ id = "mendingLight", name = Text["Mending Light"], icon = ICONS .. "Spell_Holy_FlashHeal", element = "holy", rarity = "common", power = 0, accuracy = 100, cooldown = 2,
        effects = { { type = "heal", pct = 25 } },
        description = Text["Warm light heals a quarter of its maximum health."] }),
    ability({ id = "blessing", name = Text["Blessing"], icon = ICONS .. "Spell_Holy_Purify", element = "holy", rarity = "common", power = 0, accuracy = 100, cooldown = 2,
        effects = { { type = "cleanse" }, { type = "stage", who = "self", stat = "def", stages = 1 } },
        description = Text["Removes its damage over time, control and lowered stats, and raises its defense by one stage."] }),
    ability({ id = "radiantSpark", name = Text["Radiant Spark"], icon = ICONS .. "Spell_Holy_SearingLight", element = "holy", rarity = "common", power = 35, accuracy = 100, cooldown = 1,
        effects = { { type = "heal", pct = 10 } },
        description = Text["A spark of light that hits the target and heals the user 10%."] }),
    ability({ id = "judgment", name = Text["Judgment"], icon = ICONS .. "Spell_Holy_RighteousFury", element = "holy", rarity = "common", power = 40, accuracy = 100, cooldown = 1,
        effects = { { type = "bonusVsStatus", status = "boosted", bonus = 50 } },
        description = Text["Punishes pride: 50% more damage against a target with raised stats."] }),
    ability({ id = "divineAegis", name = Text["Divine Aegis"], icon = ICONS .. "Spell_Holy_PowerWordShield", element = "holy", rarity = "rare", power = 0, accuracy = 100, cooldown = 4,
        effects = { { type = "shield", pct = 35, turns = 2 } },
        description = Text["A golden shield absorbs damage up to 35% of its maximum health for 2 turns."] }),
    ability({ id = "holyNova", name = Text["Holy Nova"], icon = ICONS .. "Spell_Holy_HolyNova", element = "holy", rarity = "rare", power = 40, accuracy = 100, cooldown = 3,
        effects = { { type = "teamHeal", pct = 10 } },
        description = Text["A burst of light hits the target and heals every living team member by 10%."] }),
    ability({ id = "consecrate", name = Text["Consecrate"], icon = ICONS .. "Spell_Holy_InnerFire", element = "holy", rarity = "rare", power = 30, accuracy = 100, cooldown = 3,
        effects = { { type = "field", element = "holy", turns = 4, bonus = 25 } },
        description = Text["Hallows the ground and the target: holy abilities deal 25% more for both sides for 4 turns."] }),
    ability({ id = "layOnHands", name = Text["Lay on Hands"], icon = ICONS .. "Spell_Holy_LayOnHands", element = "holy", rarity = "epic", power = 0, accuracy = 100, cooldown = 5, learners = { "humanoid" },
        effects = { { type = "heal", pct = 60 } },
        description = Text["A great healing touch: heals 60% of its maximum health."] }),
    ability({ id = "righteousFury", name = Text["Righteous Fury"], icon = ICONS .. "Spell_Holy_SealOfMight", element = "holy", rarity = "epic", power = 80, accuracy = 100, cooldown = 3,
        effects = { { type = "stage", who = "self", stat = "atk", stages = 1 } },
        description = Text["Strikes with holy fury for heavy damage, and its attack rises by one stage."] }),
    ability({ id = "dawnbreaker", name = Text["Dawnbreaker"], icon = ICONS .. "Spell_Holy_Excorcism_02", element = "holy", rarity = "legendary", power = 110, accuracy = 100, cooldown = 4, learners = { "dragonkin", "humanoid" },
        effects = { { type = "teamHeal", pct = 15 }, { type = "cleanse" } },
        description = Text["The sun rises on the battle: huge damage, every living team member heals 15%, and the user is cleansed."] }),

    ------------------------------------------------------------------ storm (11: 5 common, 3 rare, 2 epic, 1 legendary)
    ability({ id = "staticSpark", name = Text["Static Spark"], icon = ICONS .. "Spell_Nature_Lightning", element = "storm", rarity = "common", power = 40, accuracy = 100, cooldown = 0,
        effects = { { type = "stun", chance = 10 } },
        description = Text["A jolt of static; 10% chance the target is stunned for a turn."] }),
    ability({ id = "gust", name = Text["Gust"], icon = ICONS .. "Spell_Nature_Windfury", element = "storm", rarity = "common", power = 30, accuracy = 100, cooldown = 3,
        effects = { { type = "forceSwitch" } },
        description = Text["A blast of wind blows the target away; a random member of its team has to come in instead."] }),
    ability({ id = "shockJolt", name = Text["Shock Jolt"], icon = ICONS .. "Spell_Lightning_LightningBolt01", element = "storm", rarity = "common", power = 50, accuracy = 100, cooldown = 1,
        effects = {},
        description = Text["A sharp electric shock."] }),
    ability({ id = "tailwind", name = Text["Tailwind"], icon = ICONS .. "Ability_Rogue_Sprint", element = "storm", rarity = "common", power = 0, accuracy = 100, cooldown = 2,
        effects = { { type = "stage", who = "self", stat = "atk", stages = 1 }, { type = "guard", share = 75 } },
        description = Text["Rides the wind: attack up by one stage and the next hit on it is a quarter weaker."] }),
    ability({ id = "staticCharge", name = Text["Static Charge"], icon = ICONS .. "Spell_Nature_LightningShield", element = "storm", rarity = "common", power = 0, accuracy = 100, cooldown = 2,
        effects = { { type = "counter", pct = 30 } },
        description = Text["Charges its body: the next attacker takes back 30% of the damage it deals."] }),
    ability({ id = "chainLightning", name = Text["Chain Lightning"], icon = ICONS .. "Spell_Nature_ChainLightning", element = "storm", rarity = "rare", power = 22, accuracy = 100, cooldown = 2,
        effects = { { type = "multiHit", minimum = 3, maximum = 3 } },
        description = Text["Lightning jumps back and forth: 3 quick hits."] }),
    ability({ id = "thunderclap", name = Text["Thunderclap"], icon = ICONS .. "Ability_ThunderClap", element = "storm", rarity = "rare", power = 55, accuracy = 100, cooldown = 2,
        effects = { { type = "stage", who = "target", stat = "atk", stages = -1, chance = 50 } },
        description = Text["A deafening clap; half the time it also lowers the target's attack."] }),
    ability({ id = "cyclone", name = Text["Cyclone"], icon = ICONS .. "Spell_Nature_Cyclone", element = "storm", rarity = "rare", power = 0, accuracy = 75, cooldown = 4,
        effects = { { type = "stun", chance = 100 } },
        description = Text["Traps the target in a whirlwind so it skips its next turn; misses one time in four."] }),
    ability({ id = "thunderstorm", name = Text["Thunderstorm"], icon = ICONS .. "Spell_Nature_CallStorm", element = "storm", rarity = "epic", power = 0, accuracy = 100, cooldown = 5,
        effects = { { type = "field", element = "storm", turns = 5, bonus = 50 } },
        description = Text["Summons a storm: storm abilities deal 50% more for both sides for 5 turns."] }),
    ability({ id = "ballLightning", name = Text["Ball Lightning"], icon = ICONS .. "Spell_Nature_WispSplode", element = "storm", rarity = "epic", power = 90, accuracy = 85, cooldown = 3, learners = { "elemental", "mechanical" },
        effects = { { type = "stun", chance = 20 } },
        description = Text["A crackling orb for heavy damage; 20% chance to stun. Misses more often than most."] }),
    ability({ id = "wrathOfTheStorm", name = Text["Wrath of the Storm"], icon = ICONS .. "Spell_Nature_UnrelentingStorm", element = "storm", rarity = "legendary", power = 45, accuracy = 100, cooldown = 4, learners = { "elemental", "mechanical" },
        effects = { { type = "multiHit", minimum = 3, maximum = 3 }, { type = "stun", chance = 30 } },
        description = Text["Three lightning strikes in a row; each has a 30% chance to stun the target."] }),
}

------------------------------------------------------------------ boss moves

-- One legendary move per shipped dungeon boss (Core/Data/BossMoveData.lua): a kind below with the boss's element,
-- bound to the boss's creature type, called after the boss ("Oggleflint's Hammer"), or a signature move. They carry `boss` (npc id) and
-- `dungeon` (key); the rarity pools (the shop, rewards) and the random loadouts leave them out, a boss fights with its
-- own. The kinds follow the tested legendary and epic designs above.
local DOT_KIND = { fire = "burn", nature = "poison", shadow = "decay", physical = "bleed" }
DuelAbilities.BOSS_KINDS = {
    smash = { power = 120, accuracy = 90, cooldown = 4, icon = "Spell_Nature_Earthquake", noun = Text["Cataclysm"],
        effects = { { type = "charge" }, { type = "pierce" } },
        description = Text["Gathers its strength for a turn, then strikes for huge damage that no block or shield stops."] },
    drain = { power = 100, accuracy = 95, cooldown = 4, icon = "Spell_Shadow_LifeDrain02", noun = Text["Life Drain"],
        effects = { { type = "lifesteal", pct = 50 } },
        description = Text["Drains the target: heavy damage, and the user heals half of the damage dealt."] },
    blight = { power = 80, accuracy = 95, cooldown = 4, effects = { { type = "dot", turns = 3, pct = 8 } },
        byDot = {
            burn = { icon = "Spell_Fire_Immolation", noun = Text["Blaze"], description = Text["Heavy damage, and the target burns for 8% a turn for 3 turns."] },
            poison = { icon = "Ability_PoisonSting", noun = Text["Venom"], description = Text["Heavy damage, and the target is poisoned for 8% a turn for 3 turns."] },
            bleed = { icon = "Ability_Druid_Disembowel", noun = Text["Rend"], description = Text["Heavy damage, and the target bleeds for 8% a turn for 3 turns."] },
            decay = { icon = "Spell_Shadow_PlagueCloud", noun = Text["Blight"], description = Text["Heavy damage, and the target decays for 8% a turn for 3 turns."] },
        } },
    hammer = { power = 100, accuracy = 95, cooldown = 4, icon = "Ability_Druid_Bash", noun = Text["Hammer"],
        effects = { { type = "stun", chance = 50 } },
        description = Text["A crushing blow for heavy damage; half the time the target is stunned for a turn."] },
    slumber = { power = 60, accuracy = 95, cooldown = 4, icon = "Spell_Nature_Sleep", noun = Text["Slumber"],
        effects = { { type = "sleep", chance = 70, turns = 2 } },
        description = Text["A solid hit; 70% chance the target falls asleep for up to 2 turns, until something hits it."] },
    hush = { power = 90, accuracy = 100, cooldown = 4, icon = "Spell_Frost_IceShock", noun = Text["Silence"],
        effects = { { type = "silence", turns = 2 } },
        description = Text["Heavy damage, and for 2 turns the target may only use abilities without a cooldown."] },
    renewal = { power = 0, accuracy = 100, cooldown = 4, icon = "Spell_Nature_Rejuvenation", noun = Text["Renewal"],
        effects = { { type = "cleanse" }, { type = "heal", pct = 45 } },
        description = Text["Removes its burns, bleeds, poisons, control and lowered stats, then heals 45% of its maximum health."] },
    warcry = { power = 0, accuracy = 100, cooldown = 5, icon = "Ability_Warrior_Charge", noun = Text["Battle Cry"],
        effects = { { type = "stage", who = "self", stat = "atk", stages = 2 }, { type = "stage", who = "self", stat = "def", stages = 1 } },
        description = Text["Roars for battle: attack up by two stages and defense up by one."] },
    curse = { power = 70, accuracy = 100, cooldown = 4, icon = "Spell_Shadow_CurseOfTounges", noun = Text["Curse"],
        effects = { { type = "stage", who = "target", stat = "atk", stages = -1 }, { type = "stage", who = "target", stat = "def", stages = -1 } },
        description = Text["A cursed strike: solid damage, and the target's attack and defense drop by one stage."] },
    flurry = { power = 40, accuracy = 100, cooldown = 4, icon = "Ability_Warrior_Cleave", noun = Text["Onslaught"],
        effects = { { type = "multiHit", minimum = 2, maximum = 4 } },
        description = Text["Strikes 2 to 4 times in a row."] },
    doom = { power = 70, accuracy = 100, cooldown = 4, icon = "INV_Sword_48", noun = Text["Doom"],
        effects = { { type = "execute", below = 35, bonus = 150 } },
        description = Text["A solid hit that deals two and a half times the damage to a target below 35% health."] },
    bulwark = { power = 60, accuracy = 100, cooldown = 4, icon = "Ability_Warrior_ShieldWall", noun = Text["Bulwark"],
        effects = { { type = "shield", pct = 30, turns = 3 }, { type = "counter", pct = 50 } },
        description = Text["A solid hit, then a barrier absorbs up to 30% of its maximum health for 3 turns; the next hit taken is half returned."] },
    dominion = { power = 50, accuracy = 100, cooldown = 5, noun = Text["Dominion"],
        effects = { { type = "field", turns = 5, bonus = 50 } },
        description = Text["A solid hit, and abilities of its element deal 50% more for both sides for 5 turns."] },
    rally = { power = 60, accuracy = 100, cooldown = 4, icon = "Spell_Nature_Tranquility", noun = Text["Rallying Cry"],
        effects = { { type = "teamHeal", pct = 20 } },
        description = Text["A solid hit, and every living member of its team heals 20%, also the ones waiting to fight."] },
    fury = { power = 140, accuracy = 95, cooldown = 4, icon = "Spell_Fire_SelfDestruct", noun = Text["Wrath"],
        effects = { { type = "recoil", pct = 25 } },
        description = Text["Unleashes its wrath: enormous damage, but the user takes a quarter of the damage itself."] },
    terror = { power = 80, accuracy = 100, cooldown = 4, icon = "Spell_Shadow_Possession", noun = Text["Terror"],
        effects = { { type = "forceSwitch" } },
        description = Text["Heavy damage, and the terrified target flees: a random living member of its team takes its place."] },
    sunder = { power = 110, accuracy = 95, cooldown = 4, icon = "Ability_Warrior_Sunder", noun = Text["Sunder"],
        effects = { { type = "dispel" } },
        description = Text["Huge damage, and the target's raised stats and shield are gone."] },
}

-- The signature moves by npc id (Core/Minigames/DuelBossMoves.lua).
DuelAbilities.BOSS_SIGNATURES = addon.DuelBossMoves.SIGNATURES

-- The boss move of one BossMoveData entry, as a catalog entry.
---@param data { npc: integer, dungeon: string, ty: integer, kind: string, element?: string, s: table<string, string> }
---@return DuelAbility
local function bossMove(data)
    local signature = data.kind == "signature" and DuelAbilities.BOSS_SIGNATURES[data.npc] or nil
    local kind = assert(signature or DuelAbilities.BOSS_KINDS[data.kind], "unknown boss move kind: " .. tostring(data.kind))
    local element = signature and signature.element or data.element
    local typeName
    for name, typeID in pairs(DuelAbilities.CREATURE_TYPES) do
        if typeID == data.ty then typeName = name end
    end
    local dotKind = DOT_KIND[element] or "decay"
    local look = kind.byDot and kind.byDot[dotKind] or kind
    local effects = {}
    for index, effect in ipairs(kind.effects) do
        local copy = {}
        for field, value in pairs(effect) do copy[field] = value end
        if copy.type == "dot" then copy.kind = copy.kind or dotKind end
        if copy.type == "field" then copy.element = copy.element or element end
        effects[index] = copy
    end
    local short = data.s[addon.Locale.code] or data.s.enUS
    return { id = "boss" .. data.npc, boss = data.npc, dungeon = data.dungeon, replaced = addon.BossSkillData[data.npc] and true or nil, kind = data.kind, shortName = short,
        name = signature and signature.name or addon.Locale.Format(Text["{boss}'s {move}"], { boss = short, move = look.noun }),
        show = signature and signature.show or nil,
        icon = look.icon and (ICONS .. look.icon) or DuelAbilities.ELEMENT_INFO[element].icon,
        element = element, rarity = "legendary", power = kind.power, accuracy = kind.accuracy, cooldown = kind.cooldown,
        learners = typeName and { typeName } or nil, effects = effects, description = look.description }
end

for _, data in ipairs(addon.BossMoveData.MOVES) do
    DuelAbilities.LIST[#DuelAbilities.LIST + 1] = bossMove(data)
end

------------------------------------------------------------------ lookups

local BY_ID = {}
local TYPE_IDS = {}          -- creature type id -> name
local MATCHUP_BY_TYPE = {}   -- creature type id -> { resists, weak }
for name, typeID in pairs(DuelAbilities.CREATURE_TYPES) do TYPE_IDS[typeID] = name end
for name, matchup in pairs(DuelAbilities.MATCHUPS) do
    local typeID = DuelAbilities.CREATURE_TYPES[name]
    assert(typeID, "a matchup for an unknown creature type: " .. tostring(name))
    MATCHUP_BY_TYPE[typeID] = matchup
end

-- An ability (or nil) by id.
---@param id any
---@return DuelAbility|nil
function DuelAbilities.Get(id) return type(id) == "string" and BY_ID[id] or nil end

-- The own move of dungeon boss `npc` (or nil), also one its boss no longer uses. For what a boss fights with and what
-- its catch gives, ask BossSkill.
---@param npc any
---@return DuelAbility|nil
function DuelAbilities.BossMove(npc) return BY_ID["boss" .. tostring(npc)] end

-- The ability a boss leads with and whose book its catch gives: the catalog skill assigned to it (BossSkillData), else
-- its own move, else nil.
---@param npc any
---@return DuelAbility|nil
function DuelAbilities.BossSkill(npc)
    return DuelAbilities.Get(addon.BossSkillData[npc]) or DuelAbilities.BossMove(npc)
end

-- The moves a boss of creature type `typeID` fights with: its skill first, then abilities of its class's elements, the
-- same ones every time.
---@param npc integer
---@param typeID integer
---@param elements? table<string, boolean>
---@return string[]
function DuelAbilities.BossLoadout(npc, typeID, elements)
    local moves = DuelAbilities.ThemedLoadout(typeID, elements, addon.Duel.Random(addon.Duel.Seed("boss:" .. npc), 0))
    local skill = DuelAbilities.BossSkill(npc)
    if not skill or not DuelAbilities.CanLearn(skill.id, typeID) then return moves end
    local result = { skill.id }
    for _, id in ipairs(moves) do
        if id ~= skill.id and #result < DuelMoves.SLOTS then result[#result + 1] = id end
    end
    return DuelAbilities.CleanMoves(result, typeID)
end

-- Every own move a boss still uses, in catalog order (the shop's boss book slot).
---@return DuelAbility[]
function DuelAbilities.BossMoves()
    local result = {}
    for _, entry in ipairs(DuelAbilities.LIST) do
        if entry.boss and not entry.retired and not entry.replaced then result[#result + 1] = entry end
    end
    return result
end

-- Where a boss move came from: "Learned from <boss> in <dungeon>." with the shipped names in `locale` (the dungeon's
-- key and the move's own short name when a name is missing); nil for any other move.
---@param entry table|nil a move or ability
---@param locale? string
---@return string|nil
function DuelAbilities.Flavor(entry, locale)
    if type(entry) ~= "table" or not entry.boss then return nil end
    local creature = addon.Dungeons.Creature(entry.boss)
    local bossName = creature and addon.CreatureLibrary.Name(creature, locale)
    if not bossName or bossName == "?" then bossName = tostring(entry.shortName or "?") end
    return addon.Locale.Format(Text["Learned from {boss} in {dungeon}."],
        { boss = addon.Utility.Escape(bossName), dungeon = addon.Utility.Escape(addon.Dungeons.Name(entry.dungeon, locale)) })
end

-- The creature type name of a type id ("beast"), or nil.
---@param typeID any
---@return string|nil
function DuelAbilities.TypeName(typeID) return TYPE_IDS[typeID] end

-- The damage factor of `element` against a creature of `typeID`: resisted, weak or 1.
---@param element string|nil
---@param typeID integer|nil
---@return number
---@return "weak"|"resist"|nil
function DuelAbilities.Factor(element, typeID)
    local matchup = MATCHUP_BY_TYPE[typeID]
    if not matchup then return 1 end
    if matchup.weak == element then return DuelAbilities.MATCHUP_FACTORS.weak, "weak" end
    if matchup.resists == element then return DuelAbilities.MATCHUP_FACTORS.resists, "resist" end
    return 1
end

-- The matchup of a creature type (`{ resists, weak }`), or nil.
---@param typeID any
---@return table|nil
function DuelAbilities.Matchup(typeID) return MATCHUP_BY_TYPE[typeID] end

-- Whether a companion of creature type `typeID` may know move `id` (a base move or an ability it is allowed).
---@param id any
---@param typeID any
---@return boolean
function DuelAbilities.CanLearn(id, typeID)
    if type(id) ~= "string" then return false end
    local entry = BY_ID[id]
    if not entry then return DuelMoves.MOVES[id] ~= nil and DuelMoves.MOVES[id].base == true end
    return entry.learnerIDs == nil or entry.learnerIDs[typeID] == true
end

-- A move list from the wire: exactly 4 distinct moves the type may know, else nil.
---@param raw any
---@param typeID any
---@return string[]|nil
function DuelAbilities.ValidMoves(raw, typeID)
    if type(raw) ~= "table" or #raw ~= DuelMoves.SLOTS or addon.Utility.Count(raw) ~= DuelMoves.SLOTS then return nil end
    local clean, seen = {}, {}
    for index = 1, DuelMoves.SLOTS do
        local id = raw[index]
        if not DuelAbilities.CanLearn(id, typeID) or seen[id] then return nil end
        seen[id], clean[index] = true, id
    end
    return clean
end

-- A saved move list made valid: a slot with an unknown move, one the type may not know or a repeat gets a base move
-- back (that slot's, else the first one not in the list yet). Nil when `raw` is no list (the base moves).
---@param raw any
---@param typeID any
---@return string[]|nil
function DuelAbilities.CleanMoves(raw, typeID)
    if type(raw) ~= "table" then return nil end
    local clean, seen = {}, {}
    for index = 1, DuelMoves.SLOTS do
        local id = raw[index]
        if DuelAbilities.CanLearn(id, typeID) and not seen[id] then clean[index], seen[id] = id, true end
    end
    for index = 1, DuelMoves.SLOTS do
        if not clean[index] then
            local base = DuelMoves.DEFAULT_MOVESET[index]
            if seen[base] then
                for _, other in ipairs(DuelMoves.DEFAULT_MOVESET) do if not seen[other] then base = other break end end
            end
            clean[index], seen[base] = base, true
        end
    end
    return clean
end

-- The 4 move ids of a roster companion (its learned ones, else the base moves), a fresh list.
---@param companion table|nil
---@return string[]
function DuelAbilities.MovesOf(companion)
    local moves = type(companion) == "table" and type(companion.mv) == "table" and companion.mv or DuelMoves.DEFAULT_MOVESET
    local result = {}
    for index = 1, DuelMoves.SLOTS do result[index] = moves[index] or DuelMoves.DEFAULT_MOVESET[index] end
    return result
end

-- The abilities a creature type may learn, in catalog order (the boss moves left out: they come from their boss).
---@param typeID any
---@return DuelAbility[]
function DuelAbilities.LearnableBy(typeID)
    local result = {}
    for _, entry in ipairs(DuelAbilities.LIST) do
        if not entry.boss and (entry.learnerIDs == nil or entry.learnerIDs[typeID]) then result[#result + 1] = entry end
    end
    return result
end

-- A random loadout for a creature type (the bot seat of the dev modes, the balance runs): `count` abilities it may
-- learn in the first slots, base moves after them.
---@param typeID any
---@param random fun(): number
---@param count? integer default 4
---@return string[]
function DuelAbilities.RandomLoadout(typeID, random, count)
    local pool, moves = DuelAbilities.LearnableBy(typeID), {}
    for _ = 1, math.min(count or DuelMoves.SLOTS, DuelMoves.SLOTS, #pool) do
        local index = math.min(#pool, 1 + math.floor(random() * #pool))
        moves[#moves + 1] = table.remove(pool, index).id
    end
    return DuelAbilities.CleanMoves(moves, typeID)
end

-- A themed loadout: abilities of `elements` (element name = true) its type may learn first, seeded by `random`; when
-- fewer fit, the remaining slots are random learnable abilities (as RandomLoadout); base moves after them.
---@param typeID any
---@param elements table<string, boolean>|nil
---@param random fun(): number
---@return string[]
function DuelAbilities.ThemedLoadout(typeID, elements, random)
    local themed, others = {}, {}
    for _, entry in ipairs(DuelAbilities.LearnableBy(typeID)) do
        local list = elements and elements[entry.element] and themed or others
        list[#list + 1] = entry
    end
    local moves = {}
    for _, list in ipairs({ themed, others }) do
        while #moves < DuelMoves.SLOTS and #list > 0 do
            local index = math.min(#list, 1 + math.floor(random() * #list))
            moves[#moves + 1] = table.remove(list, index).id
        end
    end
    return DuelAbilities.CleanMoves(moves, typeID)
end

-- The abilities of a rarity that can still be taught, in catalog order (the weekly and shop book picks; the boss
-- moves are not among them).
---@param rarity string
---@return DuelAbility[]
function DuelAbilities.OfRarity(rarity)
    local result = {}
    for _, entry in ipairs(DuelAbilities.LIST) do
        if entry.rarity == rarity and not entry.retired and not entry.boss then result[#result + 1] = entry end
    end
    return result
end

-- The creature type id of a roster companion (0 = unknown): a roster entry keeps no stats, its NPC's seen-list entry
-- has them (a table that carries `st` itself, like a seen-list entry, is read directly).
---@param companion table
---@return integer
function DuelAbilities.TypeOf(companion)
    if type(companion) ~= "table" then return 0 end
    local stats = companion.st
    if type(stats) ~= "table" and companion.npc then
        local entry = addon.AzeCaught.State().collection[companion.npc]
        stats = type(entry) == "table" and entry.st or nil
    end
    return type(stats) == "table" and tonumber(stats.type) or 0
end

-- Why `companion` cannot learn ability `abilityID` into `slot` now, or nil: "busy" (a duel or team pick runs),
-- "companion", "slot", "unknown", "retired", "type" (its creature type may not), "known" (it knows it already).
---@param companion table|nil a roster entry
---@param slot any 1..SLOTS
---@param abilityID any
---@param busy boolean|nil
---@return string|nil
function DuelAbilities.TeachRefusal(companion, slot, abilityID, busy)
    if busy then return "busy" end
    if type(companion) ~= "table" then return "companion" end
    if type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > DuelMoves.SLOTS then return "slot" end
    local entry = DuelAbilities.Get(abilityID)
    if not entry then return "unknown" end
    if entry.retired then return "retired" end
    if not DuelAbilities.CanLearn(abilityID, DuelAbilities.TypeOf(companion)) then return "type" end
    for _, id in ipairs(DuelAbilities.MovesOf(companion)) do if id == abilityID then return "known" end end
    return nil
end

-- Teaches `companion` ability `abilityID` in place of the move in `slot` (that move is gone). Returns the old move id,
-- or nil and the refusal (DuelAbilities.TeachRefusal); nothing changes on a refusal.
---@param companion table|nil
---@param slot any
---@param abilityID any
---@param busy boolean|nil
---@return string|nil old move id
---@return string|nil refusal
function DuelAbilities.Teach(companion, slot, abilityID, busy)
    local refusal = DuelAbilities.TeachRefusal(companion, slot, abilityID, busy)
    if refusal then return nil, refusal end
    ---@cast companion table
    local moves = DuelAbilities.MovesOf(companion)
    local old = moves[slot]
    moves[slot] = abilityID
    companion.mv = moves
    return old
end

-- Whether a move list has a move that deals damage (a power above 0).
---@param moves string[]
---@return boolean
function DuelAbilities.HasDamage(moves)
    for _, id in ipairs(moves) do
        local move = DuelMoves.MOVES[id]
        if move and (move.power or 0) > 0 then return true end
    end
    return false
end

------------------------------------------------------------------ effects

-- target statuses a `bonusVsStatus` effect looks for
local function hasStatus(duelist, status)
    if status == "control" then return DuelMoves.Status(duelist, "stun") ~= nil or DuelMoves.Status(duelist, "sleep") ~= nil end
    if status == "boosted" then return duelist.stages.atk > 0 or duelist.stages.def > 0 end
    return DuelMoves.Status(duelist, status) ~= nil
end
DuelAbilities.HasStatus = hasStatus

-- effects resolved on the target after the hits (rolled once per hit landed when they have a chance)
local TARGET_EFFECTS = { dot = true, stun = true, sleep = true, silence = true, taunt = true, forceSwitch = true,
    burst = true, passOn = true, steal = true, throw = true, rekindle = true, shatter = true, jam = true,
    lock = true, weaken = true, panic = true, echo = true }
-- effects that shape the hit itself or the usable check, not applied afterwards
local HIT_EFFECTS = { multiHit = true, execute = true, pierce = true, charge = true, bonusVsStatus = true, dispel = true,
    requires = true, noRepeat = true, lifesteal = true, recoil = true, strike = true, bolts = true, splash = true }

-- One helper per effect type applied after the hit (target and self effects): helper(context, effect, dealt).
local APPLY = {}

function APPLY.dot(context, effect)
    DuelMoves.SetStatus(context.target, effect.kind, { turns = effect.turns, pct = effect.pct, full = effect.turns })
    context.Event("dot", { t = context.other, kind = effect.kind, turns = effect.turns })
end

function APPLY.stun(context)
    DuelMoves.SetStatus(context.target, "stun", {})
    context.Event("stun", { t = context.other })
end

function APPLY.sleep(context, effect)
    DuelMoves.SetStatus(context.target, "sleep", { turns = effect.turns })
    context.Event("sleep", { t = context.other, turns = effect.turns })
end

function APPLY.silence(context, effect)
    DuelMoves.SetStatus(context.target, "silence", { turns = effect.turns })
    context.Event("silence", { t = context.other, turns = effect.turns })
end

function APPLY.taunt(context, effect)
    DuelMoves.SetStatus(context.target, "taunt", { turns = effect.turns })
    context.Event("taunt", { t = context.other, turns = effect.turns })
end

function APPLY.forceSwitch(context)
    local team = context.state.sides[context.other]
    local living = DuelEffects.Waiting(team)
    if #living == 0 then return end
    local slot = living[math.min(#living, 1 + math.floor(context.Random() * #living))]
    -- a switch that a mark set off does not set off the vines
    if not context.sprung then addon.DuelWaits.Crossed(context.state, context.other, team.active, context.events) end
    DuelMoves.Leave(team.team[team.active])
    team.active = slot
    context.target = team.team[slot]
    context.Event("forceSwitch", { t = context.other, slot = slot })
    if not context.sprung then addon.DuelWaits.Crossed(context.state, context.other, slot, context.events) end
end

function APPLY.stage(context, effect) context.Boost(effect.who, effect.stat, effect.stages) end

function APPLY.heal(context, effect) context.Heal(effect.pct / 100) end

function APPLY.hot(context, effect)
    DuelMoves.SetStatus(context.user, "hot", { turns = effect.turns, pct = effect.pct })
    context.Event("hot", { t = context.side, turns = effect.turns })
end

function APPLY.teamHeal(context, effect)
    for slot, duelist in ipairs(context.state.sides[context.side].team) do
        if duelist.hp > 0 and duelist.hp < duelist.mhp then context.Heal(effect.pct / 100, slot) end
    end
end

function APPLY.shield(context, effect)
    local points = math.max(1, math.floor(context.user.mhp * effect.pct / 100 + 0.5))
    DuelMoves.SetStatus(context.user, "shield", { turns = effect.turns, hp = points })
    context.Event("shield", { t = context.side, hp = points, turns = effect.turns })
end

function APPLY.guard(context, effect)
    DuelMoves.SetStatus(context.user, "guard", { share = effect.share })
    context.Event("guard", { share = effect.share })
end

function APPLY.counter(context, effect)
    DuelMoves.SetStatus(context.user, "counter", { pct = effect.pct })
    context.Event("counter", { pct = effect.pct })
end

function APPLY.cleanse(context)
    local user = context.user
    for _, kind in ipairs(DuelMoves.CLEANSED) do DuelMoves.ClearStatus(user, kind) end
    for _, stat in ipairs({ "atk", "def" }) do if user.stages[stat] < 0 then user.stages[stat] = 0 end end
    context.Event("cleanse", { t = context.side })
end

function APPLY.selfDamage(context, effect)
    local user = context.user
    local amount = math.min(user.hp, math.max(1, math.floor(user.mhp * effect.pct / 100 + 0.5)))
    user.hp = user.hp - amount
    context.Event("recoil", { d = amount, hp = user.hp })
end

function APPLY.selfStun(context)
    DuelMoves.SetStatus(context.user, "stun", {})
    context.Event("stun", { t = context.side })
end

function APPLY.revive(context, effect)
    local team = context.state.sides[context.side]
    local slot = not team.revived and DuelMoves.FaintedSlots(team)[1]
    if not slot then return end
    team.revived = true
    context.Revive(slot, effect.pct / 100)
end

function APPLY.resetCooldowns(context)
    context.user.cd = {}
    context.Event("resetCooldowns")
end

function APPLY.field(context, effect)
    context.state.field = { element = effect.element, turns = effect.turns, bonus = effect.bonus, s = context.side }
    context.Event("field", { element = effect.element, turns = effect.turns })
end

function APPLY.sacrifice(context)
    context.user.hp = 0
    context.Event("sacrifice", { hp = 0 })
end

function APPLY.dispel(context)
    local target = context.target
    for _, stat in ipairs({ "atk", "def" }) do if target.stages[stat] > 0 then target.stages[stat] = 0 end end
    DuelMoves.ClearStatus(target, "shield")
    context.Event("dispel", { t = context.other })
    addon.DuelWaits.Dispel(context.state, context.other, context.events)
end

for kind, helper in pairs(DuelEffects.APPLY) do APPLY[kind] = helper end
DuelAbilities.APPLY = APPLY

-- the first effect of each type of an ability
---@param effects table[]
---@return table<string, table>
local function effectsByType(effects)
    local byType = {}
    for _, effect in ipairs(effects) do byType[effect.type] = byType[effect.type] or effect end
    return byType
end

-- Why an ability can't be used now (requires, noRepeat), or true.
---@param entry DuelAbility
local function usableFor(entry)
    local byType = effectsByType(entry.effects)
    if not (byType.requires or byType.noRepeat) then return nil end
    return function(duelist, team, state)
        if byType.noRepeat and duelist.lastMove == entry.id then return nil, "repeat" end
        local requires = byType.requires
        if requires and requires.condition == "selfBelow" and duelist.hp * 100 >= requires.value * duelist.mhp then
            return nil, "selfBelow"
        end
        if requires and requires.condition == "targetAsleep" then
            local side = state.sides.a == team and "b" or "a"
            local target = state.sides[side].team[state.sides[side].active]
            if not DuelMoves.Status(target, "sleep") then return nil, "targetAsleep" end
        end
        return true
    end
end

-- The generic resolve of an ability: charge, accuracy, dispel, the hits (multi hit, execute, bonuses), the target
-- effects (a chance rolled once per hit landed), lifesteal and recoil, then the user's effects in list order.
-- An ability that depends on the moment (DuelEffects.Depends) gets its power and effect list first, after the
-- accuracy roll. Extra hits (strike, bolts) come after the hits and give no further chance rolls.
---@param entry DuelAbility
---@return fun(context: DuelContext)
local function resolveFor(entry)
    local fixedByType, depends = effectsByType(entry.effects), DuelEffects.Depends(entry)
    local requires = fixedByType.requires
    local fixed = { power = entry.power, effects = entry.effects,
        keepSleep = requires ~= nil and requires.condition == "targetAsleep" }
    return function(context)
        local plan, byType = fixed, fixedByType
        if byType.charge and not context.charged then
            DuelMoves.SetStatus(context.user, "charge", { move = entry.id })
            context.Event("charge", { mv = entry.id })
            context.noCooldown = true
            return
        end
        if entry.accuracy < 100 and context.Random() * 100 >= entry.accuracy then
            context.Event("miss", { t = context.other, mv = entry.id })
            return
        end
        if depends then
            plan = DuelEffects.Plan(entry, DuelEffects.Look(context.state, context.side, entry.id))
            byType = effectsByType(plan.effects)
            if plan.form then context.Event("garb", { form = plan.form }) end
        end
        if plan.power > 0 and addon.DuelWaits.Evaded(context) then return end
        if byType.dispel then APPLY.dispel(context) end
        local dealt, hits = 0, 0
        if plan.power > 0 then
            local count = 1
            if byType.multiHit then
                local low, high = byType.multiHit.minimum, byType.multiHit.maximum
                count = math.min(high, low + math.floor(context.Random() * (high - low + 1)))
            end
            local bonus = 0
            local status = byType.bonusVsStatus
            if status and hasStatus(context.target, status.status) then bonus = bonus + status.bonus end
            local execute = byType.execute
            if execute and context.target.hp * 100 < execute.below * context.target.mhp then
                if execute.kill then
                    context.Event("execute", { t = context.other })
                    dealt, hits, count = context.Damage(0, { kill = true }), 1, 0
                else
                    bonus = bonus + (execute.bonus or 0)
                end
            end
            local function strike(power)
                if context.target.hp <= 0 or context.user.hp <= 0 then return 0 end
                dealt = dealt + context.Damage(power, { element = entry.element, pierce = byType.pierce ~= nil,
                    bonus = bonus, keepSleep = plan.keepSleep })
                return 1
            end
            local bolts = byType.bolts and DuelEffects.Counted(byType.bolts, DuelEffects.Look(context.state, context.side, entry.id)) or 0
            for _ = 1, count do hits = hits + strike(plan.power) end
            if byType.strike then strike(byType.strike.power) end
            for _ = 1, bolts do strike(byType.bolts.power) end
            if byType.splash then APPLY.splash(context, byType.splash, dealt) end
        else
            hits = 1
        end
        for _, effect in ipairs(plan.effects) do
            local apply = APPLY[effect.type]
            local onTarget = TARGET_EFFECTS[effect.type] or (effect.type == "stage" and effect.who == "target")
            if apply and onTarget and not HIT_EFFECTS[effect.type] and context.target.hp > 0 then
                local landed = effect.chance == nil
                for _ = 1, hits do
                    if landed then break end
                    landed = context.Random() * 100 < effect.chance
                end
                if landed then apply(context, effect, dealt) end
            end
        end
        if dealt > 0 and byType.lifesteal and context.user.hp > 0 then
            local points = math.floor(dealt * byType.lifesteal.pct / 100 + 0.5)
            if points > 0 and context.user.hp < context.user.mhp then context.HealPoints(points) end
        end
        if dealt > 0 and byType.recoil and context.user.hp > 0 then
            local user = context.user
            local amount = math.min(user.hp, math.max(1, math.floor(dealt * byType.recoil.pct / 100 + 0.5)))
            user.hp = user.hp - amount
            context.Event("recoil", { d = amount, hp = user.hp })
        end
        for _, effect in ipairs(plan.effects) do
            local apply = APPLY[effect.type]
            local onTarget = TARGET_EFFECTS[effect.type] or (effect.type == "stage" and effect.who == "target")
            if apply and not onTarget and not HIT_EFFECTS[effect.type] and (context.user.hp > 0 or effect.type == "teamHeal") then
                apply(context, effect, dealt)
            end
        end
    end
end

-- Whether every effect of a list that does something works on the opponent's active duelist; `found` counts them.
local function onlyOnTarget(effects)
    local found = false
    for _, effect in ipairs(effects or {}) do
        local onTarget = TARGET_EFFECTS[effect.type] or effect.type == "dispel" or effect.type == "bolts" or effect.type == "strike"
            or (effect.type == "stage" and effect.who == "target")
        local inner = { effect.effects, effect.instead }
        for _, form in ipairs(effect.forms or {}) do inner[#inner + 1] = form.effects end
        if (effect.power or 0) > 0 then onTarget = true end
        for _, list in pairs(inner) do
            local all, some = onlyOnTarget(list)
            if some and not all then return false, true end
            onTarget = onTarget or some
        end
        if onTarget then
            found = true
        elseif APPLY[effect.type] and not HIT_EFFECTS[effect.type] then
            return false, true
        end
    end
    return found, found
end

-- Whether a move does nothing once the opponent's active duelist has fallen: it hits, or all it does lands on that one.
---@param entry DuelMove
---@return boolean
function DuelAbilities.NeedsTarget(entry)
    return (entry.power or 0) > 0 or (onlyOnTarget(entry.effects)) == true
end

-- Every effect of a list is in the vocabulary, the lists inside a `when` too.
---@param id string
---@param effects table[]
local function checkEffects(id, effects)
    for _, effect in ipairs(effects) do
        assert(DuelAbilities.EFFECTS[effect.type], "ability with an unknown effect: " .. id .. " " .. tostring(effect.type))
        if effect.type == "when" then
            assert(DuelEffects.CONDITIONS[effect.condition], "ability with an unknown condition: " .. id .. " " .. tostring(effect.condition))
            checkEffects(id, effect.effects)
            checkEffects(id, effect.instead or {})
        elseif effect.type == "rotate" then
            for _, form in ipairs(effect.forms) do checkEffects(id, form.effects) end
        elseif effect.per then
            assert(DuelEffects.COUNTS[effect.per], "ability with an unknown count: " .. id .. " " .. tostring(effect.per))
        end
    end
end

------------------------------------------------------------------ speed

-- The speed an ability gets unless its entry names one (`speed`, `first`): protection without damage always acts first,
-- light hits are quick, heavy hits and sure control are slow, everything else is normal. A charge already waits a round.
DuelAbilities.QUICK_POWER = 35      -- at most this much power in all its hits
DuelAbilities.SLOW_POWER = 70       -- at least this much
DuelAbilities.SURE_CONTROL = 50     -- percent chance from which a control counts as sure
local PROTECTS = { guard = true, counter = true }
local CONTROLS = { stun = true, sleep = true, forceSwitch = true }

---@param entry DuelAbility
---@return "quick"|"slow"|nil speed
---@return boolean|nil first
local function hasteOf(entry)
    local byType = effectsByType(entry.effects)
    local power, control = entry.power or 0, false
    if byType.multiHit then power = power * (byType.multiHit.minimum + byType.multiHit.maximum) / 2 end
    for _, effect in ipairs(entry.effects) do
        if PROTECTS[effect.type] and power == 0 then return nil, true end
        if CONTROLS[effect.type] and (effect.chance or 100) >= DuelAbilities.SURE_CONTROL then control = true end
    end
    if byType.charge then return nil end
    if control or power >= DuelAbilities.SLOW_POWER then return "slow" end
    if power > 0 and power <= DuelAbilities.QUICK_POWER then return "quick" end
end

------------------------------------------------------------------ register

for index, entry in ipairs(DuelAbilities.LIST) do
    assert(not BY_ID[entry.id], "ability id twice: " .. entry.id)
    assert(DuelAbilities.ELEMENT_INFO[entry.element], "ability with an unknown element: " .. entry.id)
    assert(DuelAbilities.RARITIES[entry.rarity], "ability with an unknown rarity: " .. entry.id)
    checkEffects(entry.id, entry.effects)
    if entry.learners then
        entry.learnerIDs = {}
        for _, name in ipairs(entry.learners) do
            local typeID = DuelAbilities.CREATURE_TYPES[name]
            assert(typeID, "ability learner is no creature type: " .. entry.id .. " " .. tostring(name))
            entry.learnerIDs[typeID] = true
        end
    end
    if not (entry.speed or entry.first) then entry.speed, entry.first = hasteOf(entry) end
    entry.order = 100 + index
    entry.usable = usableFor(entry)
    entry.resolve = resolveFor(entry)
    BY_ID[entry.id] = entry
    DuelMoves.Register(entry)
    addon.Items.RegisterBook(entry)
end
