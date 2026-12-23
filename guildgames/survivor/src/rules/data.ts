// Survivor (third game): the module table, its constants and data. The whole simulation is pure (no host calls), so
// it runs and is balanced offline, in the addon (generated Lua) and in the web (JavaScript).
//
// A tower stands in the middle of the arena. Monsters walk in from the edges and hurt the tower while they touch it. The
// tower fights on its own with its attacks: it starts with none and picks its first ability (at least one attack is on
// the cards) before anything moves; more abilities come from level-ups. Kills give experience; every level offers up to
// OFFER_SIZE abilities (new ones or a level of an owned one) and the run pauses until one is picked. Abilities come in
// three groups of at most five each (MAXIMUM): attacks (deal damage on their own cooldown), upgrades (make owned
// abilities better; offered only while the tower owns something they upgrade, `requires`) and passive effects (act on
// their own all the time).
//
// Every field is read through the table at run time (never copied into a local), so tests and tools may change a
// constant or replace a function.
import type { SurvivorModule, Item, Path, RangedWeapon } from "./types";

export const Survivor = {} as SurvivorModule;

Survivor.STEP = 1 / 30                     // fixed simulation step (seconds)
Survivor.HALF_WIDTH = 145                  // arena, tower at (0, 0); y grows upwards
Survivor.HALF_HEIGHT = 100
Survivor.TOWER_RADIUS = 14
Survivor.BASE_HP = 100
// At most this many monsters are alive at once; the arena draws exactly this many, so every monster that can hurt the
// tower is on screen. A spawn past the cap waits in a backlog and walks in when a place frees up.
Survivor.MAXIMUM_ENEMIES = 120
Survivor.MAXIMUM_BACKLOG = 1000   // the waiting spawns are only counted; past this the oldest are dropped

// The payout curve (the addon pays it; the web shows it)
Survivor.MILESTONE_SECONDS = 60      // a ring and a burst every whole minute until the cap
Survivor.PAYOUT_FROM = 60            // seconds: before this the stake is lost
Survivor.PAYOUT_FIRST = 105          // percent at PAYOUT_FROM
Survivor.PAYOUT_STEP = 5             // percent more per minute after that
Survivor.MAXIMUM_PERCENT = 150
Survivor.MAXIMUM_SECONDS = Survivor.PAYOUT_FROM + 60 * (Survivor.MAXIMUM_PERCENT - Survivor.PAYOUT_FIRST) / Survivor.PAYOUT_STEP

Survivor.ENEMIES = [
    { key: "spider", hp: 9, speed: 24, damage: 6, radius: 7, xp: 1, from: 0, weight: 6,
        icon: "Interface\\Icons\\Ability_Hunter_Pet_Spider", color: [0.5, 0.35, 0.6] },
    { key: "wolf", hp: 6, speed: 46, damage: 4, radius: 7, xp: 1, from: 25, weight: 4,
        icon: "Interface\\Icons\\Ability_Hunter_Pet_Wolf", color: [0.6, 0.6, 0.65] },
    { key: "bear", hp: 45, speed: 14, damage: 14, radius: 10, xp: 4, from: 40, weight: 2,
        icon: "Interface\\Icons\\Ability_Hunter_Pet_Bear", color: [0.55, 0.35, 0.2] },
];
Survivor.ENEMY_BY_KEY = {};
for (const kind of Survivor.ENEMIES) Survivor.ENEMY_BY_KEY[kind.key] = kind;

// what the upgrades upgrade (Unlocked)
const PROJECTILES = ["bolt", "arcane", "shadow", "arrows", "fireball", "icelance", "knives", "axe"];
const RANGED = ["lightning", "smite", "starfall"];   // every ranged weapon: the projectiles plus these
for (const key of PROJECTILES) RANGED[RANGED.length] = key;
const AREAS = ["cleave", "nova", "fireball", "smite", "starfall", "thorns", "frostaura", "revenge"];
const ATTACKS = ["bolt", "cleave", "nova", "arcane", "shadow", "arrows", "lightning", "fireball", "icelance", "smite",
    "knives", "axe", "starfall"];
const DAMAGING = ["thorns", "deflect", "revenge"];
for (const key of ATTACKS) DAMAGING[DAMAGING.length] = key;
const HASTENED = ["barrier", "revenge"];   // haste: attacks recharge, the barrier refills, revenge needs less damage
for (const key of ATTACKS) HASTENED[HASTENED.length] = key;

// names and descriptions: the hosts' text tables
Survivor.ITEMS = [
    { key: "bolt", kind: "active", maximum: 5, icon: "Interface\\Icons\\Spell_Fire_FireBolt02", color: [1, 0.6, 0.2],
        paths: ["volcano", "ring"] },
    { key: "cleave", kind: "active", maximum: 5, icon: "Interface\\Icons\\Ability_Warrior_Cleave", color: [0.8, 0.8, 0.9],
        paths: ["infinite", "knockout"] },
    { key: "nova", kind: "active", maximum: 4, icon: "Interface\\Icons\\Spell_Frost_FrostNova", color: [0.4, 0.7, 1],
        paths: ["zero", "iced"] },
    { key: "arcane", kind: "active", maximum: 5, icon: "Interface\\Icons\\Spell_Nature_StarFall", color: [0.85, 0.45, 1],
        paths: ["blast", "beam"] },
    { key: "shadow", kind: "active", maximum: 5, icon: "Interface\\Icons\\Spell_Shadow_ShadowBolt", color: [0.6, 0.25, 0.85],
        paths: ["imps", "void"] },
    { key: "arrows", kind: "active", maximum: 5, icon: "Interface\\Icons\\Ability_UpgradeMoonGlaive", color: [0.85, 0.8, 0.55],
        paths: ["rapid", "needle"] },
    { key: "lightning", kind: "active", maximum: 5, icon: "Interface\\Icons\\Spell_Nature_ChainLightning", color: [0.55, 0.8, 1],
        paths: ["tesla", "surge"] },
    { key: "fireball", kind: "active", maximum: 5, icon: "Interface\\Icons\\Spell_Fire_FlameBolt", color: [1, 0.4, 0.1],
        paths: ["napalm", "flamesnake"] },
    { key: "icelance", kind: "active", maximum: 5, icon: "Interface\\Icons\\Spell_Frost_FrostBolt02", color: [0.6, 0.9, 1],
        paths: ["glacier", "bite"] },
    { key: "smite", kind: "active", maximum: 5, icon: "Interface\\Icons\\Spell_Holy_HolySmite", color: [1, 0.95, 0.6],
        paths: ["banish", "scorch"] },
    { key: "knives", kind: "active", maximum: 5, icon: "Interface\\Icons\\INV_ThrowingKnife_02", color: [0.8, 0.85, 0.8],
        paths: ["big", "wind"] },
    { key: "axe", kind: "active", maximum: 5, icon: "Interface\\Icons\\INV_ThrowingAxe_01", color: [0.75, 0.55, 0.35],
        paths: ["dog", "bouncy"] },
    { key: "starfall", kind: "active", maximum: 5, icon: "Interface\\Icons\\Spell_Arcane_StarFire", color: [0.7, 0.6, 1],
        paths: ["prickly", "highlight"] },
    { key: "might", kind: "upgrade", maximum: 5, icon: "Interface\\Icons\\Spell_Nature_Strength", color: [1, 0.3, 0.3],
        requires: DAMAGING },
    { key: "haste", kind: "upgrade", maximum: 5, icon: "Interface\\Icons\\Spell_Nature_Invisibilty", color: [1, 1, 0.4],
        requires: HASTENED },
    { key: "volley", kind: "upgrade", maximum: 2, icon: "Interface\\Icons\\Ability_Marksmanship", color: [1, 0.85, 0.4],
        requires: RANGED },
    { key: "pierce", kind: "upgrade", maximum: 3, icon: "Interface\\Icons\\Ability_ImpalingBolt", color: [0.85, 0.85, 1],
        requires: PROJECTILES },
    { key: "reach", kind: "upgrade", maximum: 4, icon: "Interface\\Icons\\Spell_Nature_WispSplode", color: [0.6, 0.6, 1],
        requires: AREAS },
    { key: "siphon", kind: "upgrade", maximum: 5, icon: "Interface\\Icons\\Spell_Shadow_DeathPact", color: [0.75, 0.3, 0.55],
        requires: ["thorns", "deflect"] },
    { key: "overgrowth", kind: "upgrade", maximum: 4, icon: "Interface\\Icons\\Spell_Nature_Tranquility", color: [0.35, 0.95, 0.45],
        requires: ["regen", "leech", "siphon", "undying"] },
    { key: "armor", kind: "passive", maximum: 5, icon: "Interface\\Icons\\INV_Shield_06", color: [0.7, 0.7, 0.7] },
    { key: "vitality", kind: "passive", maximum: 5, icon: "Interface\\Icons\\Spell_Holy_Heal", color: [0.3, 1, 0.4],
        paths: ["heartwood", "colossus"] },
    { key: "regen", kind: "passive", maximum: 5, icon: "Interface\\Icons\\Spell_Nature_Rejuvenation", color: [0.3, 0.9, 0.6] },
    { key: "thorns", kind: "passive", maximum: 5, icon: "Interface\\Icons\\Spell_Nature_Thorns", color: [0.5, 0.8, 0.3],
        paths: ["venom", "bramble"] },
    { key: "deflect", kind: "passive", maximum: 5, icon: "Interface\\Icons\\Ability_Parry", color: [0.9, 0.9, 0.6] },
    { key: "barrier", kind: "passive", maximum: 5, icon: "Interface\\Icons\\Spell_Holy_PowerWordShield", color: [0.4, 0.7, 1],
        paths: ["bulwark", "retribution"] },
    { key: "leech", kind: "passive", maximum: 5, icon: "Interface\\Icons\\Spell_Shadow_LifeDrain02", color: [0.8, 0.2, 0.3] },
    { key: "revenge", kind: "passive", maximum: 5, icon: "Interface\\Icons\\Ability_Warrior_Revenge", color: [1, 0.45, 0.3],
        paths: ["wrath", "retaliate"] },
    { key: "laststand", kind: "passive", maximum: 3, icon: "Interface\\Icons\\Spell_Holy_AshesToAshes", color: [1, 0.7, 0.35] },
    { key: "frostaura", kind: "passive", maximum: 4, icon: "Interface\\Icons\\Spell_Frost_FrostArmor02", color: [0.6, 0.85, 1] },
    { key: "undying", kind: "passive", maximum: 3, icon: "Interface\\Icons\\Spell_Holy_Resurrection", color: [1, 0.85, 0.3],
        paths: ["phoenix", "eternal"] },
] as Item[];
// a tower holds at most this many abilities of each group; a full group offers only its owned ones that can still level
Survivor.MAXIMUM = { active: 5, upgrade: 5, passive: 5 };
// the groups in drawing order (HUD rows bottom up, card corner colours)
Survivor.GROUPS = ["active", "passive", "upgrade"];
// the icon each level-up card shows for its group
Survivor.GROUP_ICONS = {
    active: "Interface\\Icons\\INV_Sword_04",
    upgrade: "Interface\\Icons\\Ability_Warrior_BattleShout",
    passive: "Interface\\Icons\\Spell_Holy_WordFortitude",
};
Survivor.OFFER_SIZE = 5     // level-up cards drawn per pick, fewer when fewer abilities can level
Survivor.HEAL_AMOUNT = 25   // the card offered when nothing can level: heals, adds no ability
Survivor.ITEM_BY_KEY = {};
// every texture the game uses (the dev probe checks they exist on this client)
Survivor.ICONS = [];
// attack keys in item order (the order they fire in)
Survivor.WEAPON_KEYS = [];
for (const item of Survivor.ITEMS) {
    Survivor.ITEM_BY_KEY[item.key] = item;
    Survivor.ICONS[Survivor.ICONS.length] = item.icon;
    if (item.kind === "active") Survivor.WEAPON_KEYS[Survivor.WEAPON_KEYS.length] = item.key;
}
// Split paths: an ability that lists `paths` may take one of them in the path menu (PromptKind), once per run and at any
// level. The path keeps the ability's icon, level and slot and changes how it plays; its numbers follow the ability's
// level (PathLevel). A path is a sidegrade, not a power step: it gives something and takes something.
Survivor.PATHS = [];
Survivor.PATH_BY_KEY = {};
for (const item of Survivor.ITEMS) {
    for (const key of item.paths ?? []) {
        const path: Path = { key: key, of: item.key };
        Survivor.PATHS[Survivor.PATHS.length] = path;
        Survivor.PATH_BY_KEY[key] = path;
    }
}
Survivor.HEAL = { key: "heal", kind: "heal", maximum: 0, icon: "Interface\\Icons\\Spell_Holy_FlashHeal", color: [0.4, 1, 0.5] };
Survivor.ICONS[Survivor.ICONS.length] = Survivor.HEAL.icon;
for (const kind of Survivor.ENEMIES) Survivor.ICONS[Survivor.ICONS.length] = kind.icon;
Survivor.TOWER_ICON = "Interface\\Icons\\Spell_Holy_DivineIntervention";
Survivor.ICONS[Survivor.ICONS.length] = Survivor.TOWER_ICON;
for (const group of Survivor.GROUPS) Survivor.ICONS[Survivor.ICONS.length] = Survivor.GROUP_ICONS[group];

// Every ranged weapon: how it fires and its numbers per level. Data only; fireRanged() and moveProjectiles() run them.
const ranged: { [key: string]: RangedWeapon } = {
    bolt: { fire: "projectile", aim: "nearest", speed: 240, life: 0.9, radius: 6, size: 14,
        stats: (level) => ({ damage: 10 + 3 * (level - 1), cooldown: 0.8 * 0.9 ** (level - 1), count: 1 + Math.floor(level / 2) }) },
    arcane: { fire: "projectile", aim: "spread", spread: 1.2, speed: 150, life: 1.8, radius: 6, size: 11, homing: 6,
        stats: (level) => ({ damage: 4 + 2 * (level - 1), cooldown: 1.6 * 0.92 ** (level - 1), count: 2 + Math.floor(level / 2) }) },
    shadow: { fire: "projectile", aim: "nearest", speed: 120, life: 2.2, radius: 9, size: 20,
        stats: (level) => ({ damage: 14 + 6 * (level - 1), cooldown: 2.4 * 0.9 ** (level - 1), count: 1,
            pierce: 2 + Math.floor(level / 2) }) },
    arrows: { fire: "projectile", aim: "spread", spread: 0.6, speed: 280, life: 0.8, radius: 5, size: 9,
        stats: (level) => ({ damage: 5 + 2 * (level - 1), cooldown: 1.3 * 0.92 ** (level - 1), count: 2 + level }) },
    lightning: { fire: "chain", jump: 60,
        stats: (level) => ({ damage: 7 + 3 * (level - 1), cooldown: 2 * 0.92 ** (level - 1), count: 2 + level }) },
    fireball: { fire: "projectile", aim: "nearest", speed: 170, life: 1.4, radius: 7, size: 17,
        stats: (level) => ({ damage: 8 + 4 * (level - 1), cooldown: 2.2 * 0.9 ** (level - 1),
            count: 1 + Math.floor((level - 1) / 2), splash: 30 + 4 * level }) },
    icelance: { fire: "projectile", aim: "nearest", speed: 260, life: 1, radius: 5, size: 12, slow: 1.5,
        stats: (level) => ({ damage: 6 + 3 * (level - 1), cooldown: 1.4 * 0.92 ** (level - 1),
            count: 1 + Math.floor(level / 3), pierce: 1 + Math.floor(level / 2) }) },
    smite: { fire: "strike",
        stats: (level) => ({ damage: 10 + 5 * (level - 1), cooldown: 2 * 0.92 ** (level - 1),
            count: 1 + Math.floor(level / 2), radius: 22 + 3 * level }) },
    knives: { fire: "projectile", aim: "spiral", step: 0.7, speed: 230, life: 0.8, radius: 5, size: 9,
        stats: (level) => ({ damage: 5 + 2 * (level - 1), cooldown: 0.5 * 0.92 ** (level - 1),
            count: 1 + Math.floor(level / 2) }) },
    axe: { fire: "projectile", aim: "nearest", speed: 210, life: 2, radius: 8, size: 16, boomerang: 260,
        stats: (level) => ({ damage: 8 + 4 * (level - 1), cooldown: 2 * 0.92 ** (level - 1),
            count: 1 + Math.floor((level - 1) / 2), pierce: 99 }) },
    starfall: { fire: "strike",
        stats: (level) => ({ damage: 6 + 3 * (level - 1), cooldown: 3.2 * 0.92 ** (level - 1),
            count: 2 + level, radius: 18 }) },
};
Survivor.RANGED = ranged;

// every split path deals this much more than its shares say: it multiplies the ability's hit (or the passive's damage)
Survivor.PATH_DAMAGE = 1.1
Survivor.BARRIER_PAUSE = 3      // seconds without damage, then refill per second
Survivor.BARRIER_REFILL = 20
Survivor.VENOM_SECONDS = 3
// thorns paths: venom trades thorn damage for a poison that jumps on once when its monster dies; bramble trades thorn
// damage for a ring beyond the tower that roots each monster once
Survivor.VENOM_THORNS = 0.4               // share of thorn damage kept
Survivor.VENOM_POISON = 3                 // poison damage per second per thorns level
Survivor.VENOM_JUMP = 40                  // px from the dead monster to the next one
Survivor.BRAMBLE_THORNS = 0.6             // share of thorn damage kept
// barrier paths: bulwark trades shield size for a fast refill and one whole hit blocked per fill; retribution keeps the
// shield but hits back and explodes on break, paid for with a longer wait after the break
Survivor.BULWARK_SHIELD = 10              // shield per barrier level, instead of 15
Survivor.BULWARK_PAUSE = 1.5              // seconds without damage before the refill, instead of BARRIER_PAUSE
Survivor.BULWARK_REFILL = 40              // refill per second, instead of BARRIER_REFILL
Survivor.RETRIBUTION_REFLECT = 0.25       // share of what the shield absorbs that goes back to the attackers
Survivor.RETRIBUTION_PAUSE = 4.5          // seconds before the refill after a break, instead of BARRIER_PAUSE
Survivor.RETRIBUTION_SPARK = 0.25         // seconds between two drawn sparks to one monster
Survivor.RETRIBUTION_RADIUS = 55
// revenge has no push: with cleave and the nova it held every monster off the tower and a run never ended
Survivor.REVENGE_THRESHOLD = 30
Survivor.REVENGE_RADIUS = 60
Survivor.REVENGE_COOLDOWN = 1   // at most one shockwave a second, whatever the damage taken
Survivor.LASTSTAND_HEALTH = 0.4
Survivor.UNDYING_SECONDS = [2, 2.5, 3]   // no damage for this long after rising, by undying level
Survivor.UNDYING_HEALTH = [0.2, 0.35, 0.5]
Survivor.VITALITY_HP = 25       // per vitality level: health, and more per tower level reached
Survivor.VITALITY_GROWTH = 1
// vitality paths: heartwood trades vitality's health now for more growth per tower level; colossus keeps part of it and
// turns maximum health into damage
Survivor.HEARTWOOD_HP = 0                 // per vitality level, instead of VITALITY_HP
Survivor.HEARTWOOD_GROWTH = 1.5            // per vitality level and tower level reached, instead of VITALITY_GROWTH
Survivor.COLOSSUS_HEALTH = 0.5            // share of vitality's health kept
Survivor.COLOSSUS_DAMAGE = 0.11            // damage share per 100 maximum health
Survivor.BRAMBLE_STEP = 10                // px of bramble ring per thorns level
Survivor.BRAMBLE_ROOT = 0.3               // seconds of root per thorns level
Survivor.PHOENIX_RADIUS = 70
Survivor.PHOENIX_PUSH = 52
// undying paths: phoenix rises without the safe seconds but bursts and pushes; eternal rises weaker but recharges
Survivor.PHOENIX_SHARE = 0.4              // burst damage per undying level, in maximum health
Survivor.ETERNAL_SECONDS = [180, 150, 120]   // undying ready again after this long, by undying level
Survivor.ETERNAL_HEALTH = 0.5             // share of undying's health on rising
// fireball paths: napalm trades the explosion's size for burning ground that hurts monsters which stay; flamesnake trades
// the explosion for a wavy flame to the arena edge that hits everything in its line once and leaves a short trail
Survivor.NAPALM_SPLASH = 0.6              // explosion radius share
Survivor.NAPALM_SECONDS = 3               // a patch burns this long, as big as the explosion
Survivor.NAPALM_SHARE = 0.3               // of the hit, every GROUND_TICK
Survivor.NAPALM_PATCHES = 3               // alive at most: a new patch puts out the oldest
Survivor.FLAMESNAKE_SHARE = 0.7           // of the hit, once per monster touched
Survivor.FLAMESNAKE_COOLDOWN = 1.2
Survivor.FLAMESNAKE_SPEED = 200           // px per second
Survivor.FLAMESNAKE_SWAY = 18             // px to each side
Survivor.FLAMESNAKE_WAVE = 60             // px travelled per wave
Survivor.FLAMESNAKE_WIDTH = 8             // px half width of the flame and its trail (reach widens it)
Survivor.FLAMESNAKE_SEGMENT = 12          // px travelled per trail segment
Survivor.FLAMESNAKE_SEGMENTS = 40         // trail segments alive at most: a new one puts out the oldest
Survivor.FLAMESNAKE_SECONDS = 1           // a trail segment burns this long
Survivor.FLAMESNAKE_TRAIL_SHARE = 0.2     // of the hit, every GROUND_TICK
// shadow bolt paths: imps trade the bolt's pass-throughs for an imp from every kill that runs to the next monster and
// blows up; void trades bolt rate and one pass-through for a black hole every few kills that gathers and hurts monsters
Survivor.IMP_SPEED = 90                   // px per second
Survivor.IMP_SHARE = 0.6                  // of the bolt's hit, to every monster in the blast
Survivor.IMP_RADIUS = 25                  // px blast (reach widens it)
Survivor.IMP_TOUCH = 4                    // px: the imp's own size, it blows up on touching a monster
Survivor.IMP_SECONDS = 3                  // an imp without a monster to run to fades after this long
Survivor.IMP_MAXIMUM = 6                  // alive at most: a new imp replaces the oldest
Survivor.VOID_KILLS = 10                  // shadow bolt kills per black hole
Survivor.VOID_CORE = 25                   // px core that hurts (reach widens it, and the pull with the FORCES "void" preset)
Survivor.VOID_SHARE = 0.5                 // of the bolt's hit, every VOID_TICK to monsters in the core
Survivor.VOID_TICK = 0.5
Survivor.VOID_COOLDOWN = 1.25
Survivor.VOID_PIERCE = 1                  // pass-throughs the bolt loses
// starfall paths: prickly trades the star's blast and a fifth of its hit for a star stuck in the target that pricks the
// monsters touching it; highlight trades half the hit for a mark that makes the monster take more from everything else
Survivor.PRICKLY_HIT = 0.8                // share of the star's hit kept (no blast: the star hits its target only)
Survivor.PRICKLY_PRICK = 0.4              // of the plain hit, per second to every monster touching the carrier
Survivor.PRICKLY_SECONDS = 3              // a stuck star lasts this long (refreshed, never added)
Survivor.PRICKLY_REACH = 15               // px from the carrier's edge to the pricked monster's edge
Survivor.HIGHLIGHT_HIT = 0.5              // share of the star's hit kept
Survivor.HIGHLIGHT_MARK = 0.088            // more damage taken per starfall level, times might
Survivor.HIGHLIGHT_SECONDS = 4            // a mark lasts this long (refreshed, never added)
Survivor.GROUND_TICK = 0.5                // a monster takes burning ground damage at most this often
// multi-shot paths: rapid trades half of each arrow's hit for twice the volleys; needle trades half the hit for a bleed
// that stacks without a cap and ends all at once when the monster goes unhit
Survivor.RAPID_COOLDOWN = 0.5
Survivor.RAPID_HIT = 0.5
Survivor.NEEDLE_HIT = 0.5
Survivor.NEEDLE_BLEED = 0.1               // of the plain arrow hit, per second per stack
Survivor.NEEDLE_SECONDS = 3               // after the last hit, then every stack ends
// fire bolt paths: volcano trades a quarter of the bolt for a volcano every few bolt kills that spits fireballs in a
// turning ring; ring trades the flight for bolts circling the tower: all there at once, then back one per short cooldown
Survivor.VOLCANO_HIT = 0.75
Survivor.VOLCANO_KILLS = 10               // fire bolt kills per volcano (volcano kills do not count)
Survivor.VOLCANO_SECONDS = 4
Survivor.VOLCANO_EVERY = 0.4              // seconds between two fireballs
Survivor.VOLCANO_TURN = Math.PI / 6       // radians clockwise between two fireballs
Survivor.VOLCANO_RANGE = 45               // px a fireball flies
Survivor.VOLCANO_SPEED = 150
Survivor.VOLCANO_SHARE = 0.5              // of the bolt hit
Survivor.VOLCANO_MAXIMUM = 2              // standing at most: a further 10th kill only resets the count
Survivor.RING_RADIUS = 90                 // px from the tower (reach widens it)
Survivor.RING_COOLDOWN = 0.5             // x the bolt's cooldown: spent bolts come back twice as fast
Survivor.RING_LAP = 1.2                   // seconds per lap
Survivor.RING_SIZE = 6                    // px hitbox of a ring bolt
// cleave paths: infinite trades the swing and the push for a band along a lying 8 that hurts like thorns; knockout
// trades the rate for blocks that sweep a circle and knock monsters far on low friction
Survivor.INFINITE_LOBE = 1.4              // x the cleave radius, to each side
Survivor.INFINITE_WIDTH = 12              // px band (reach widens it)
Survivor.INFINITE_SHARE = 1.6             // of the plain hit per cooldown, per second
Survivor.INFINITE_PUSH_EVERY = 0.5        // a monster is pushed by the band at most this often
Survivor.INFINITE_LAP = 2                 // seconds per lap of the drawn blade
Survivor.KNOCKOUT_BLOCKS = 2              // per cast, volley adds one each
Survivor.KNOCKOUT_SHARE = 0.5             // of the hit, by each block
Survivor.KNOCKOUT_COOLDOWN = 1.5
Survivor.KNOCKOUT_LAP = 0.6               // seconds for the blocks' one circle
Survivor.KNOCKOUT_PUSH = 52               // px of glide per knock
Survivor.KNOCKOUT_GUARD = 2               // seconds a knocked monster cannot be knocked again: it walks back and hits
// frost nova paths: zero trades the pulse for a cold disc whose slow grows towards the tower; iced trades the slow
// for an ice coat that lets projectile hits shove monsters
Survivor.ZERO_EDGE = 0.85                 // share of speed kept at the edge (SLOW_FLOOR at the tower)
Survivor.ZERO_SHARE = 0.5                 // of the plain damage per second
Survivor.ZERO_TICK = 0.5
Survivor.ICED_SECONDS = 2
Survivor.ICED_FRICTION = 9                // slides of iced monsters slow down at most this fast
Survivor.ICED_GUARD = 2                   // seconds before a hit shoves the same iced monster again
// chain lightning paths: tesla trades range for a field around the tower whose zaps jump on; surge trades rate and
// volley for one hit on every monster in the arena
Survivor.TESLA_FIELD = 40                 // px around the tower (reach widens it)
Survivor.TESLA_TICK = 0.5                 // seconds between pulses (haste shortens it)
Survivor.TESLA_SHARE = 0.4                // of the hit per second, per zap
Survivor.TESLA_JUMP = 30
Survivor.TESLA_DEPTH = 2                  // jumps and sub-jumps
Survivor.SURGE_COOLDOWN = 3
Survivor.SURGE_SHARE = 0.5
// throwing axe paths: dog trades the axe's hits for a dog behind a harmless bone that knocks what it touches; bouncy
// trades the line for hops from monster to monster, then drags them together
Survivor.DOG_DELAY = 0.2                  // seconds behind the bone
Survivor.DOG_SIZE = 6                     // px half width
Survivor.BOUNCY_SHARE = 0.5
Survivor.BOUNCY_HOPS = 10
Survivor.BOUNCY_RANGE = 70                // px (reach widens it)
Survivor.BOUNCY_SPEED = 400
// revenge paths: wrath trades steady strikes for strikes that grow while they wait; retaliate trades the ring for
// homing bolts at the monsters that hit the tower
Survivor.WRATH_GROWTH = 0.1               // per second since the last strike
Survivor.WRATH_MAXIMUM = 3
Survivor.RETALIATE_SHARE = 1.2            // of the revenge damage, per bolt
Survivor.RETALIATE_SPEED = 220
Survivor.RETALIATE_LIFE = 1.5
Survivor.RETALIATE_HOMING = 8
Survivor.RETALIATE_KEEP = 8               // attackers remembered
// smite paths: banish trades rate and area for one strike that kills the toughest monster; scorch trades the blast for
// a weak strike that leaves its target scorching until it dies
Survivor.BANISH_COOLDOWN = 3
Survivor.SCORCH_HIT = 0.4
Survivor.SCORCH_SHARE = 0.25              // of the plain hit, per second
// ice lance paths: glacier trades the slow and a third of the hit for a short ice wall in front of the first monster
// hit; bite trades the pass-throughs for a slow that spreads to touching monsters
Survivor.GLACIER_HIT = 0.7
Survivor.GLACIER_RADIUS = 14              // px (reach widens it)
Survivor.GLACIER_OFFSET = 18              // px towards the tower from the monster hit
Survivor.GLACIER_SHARE = 0.5              // of the plain lance hit, once to every monster inside when it forms
Survivor.BITE_HIT = 0.7
Survivor.BITE_TOUCH = 4                   // px edge to edge
Survivor.BITE_FIRST = 6                   // monsters per chain at level 1 ...
Survivor.BITE_STEP = 2                    // ... and this many more per level
Survivor.BITE_SHARE = 0.2                 // of the plain lance hit
// throwing knives paths: big trades the spiral for one heavy knife that passes through and stuns; wind trades a third of
// the hit for whirlwinds that swirl monsters and throw them
Survivor.BIG_SHARE = 1.2                  // x the knives the level throws, x the hit
Survivor.BIG_STUN = 0.25                  // seconds
Survivor.BIG_GUARD = 8                    // seconds before the same monster is stunned again
Survivor.BIG_COOLDOWN = 2.5
Survivor.BIG_SIZE = 3
Survivor.BIG_PIERCE = 3
Survivor.WIND_HIT = 0.7
Survivor.WIND_MAXIMUM = 3                 // open at most: a hit beyond only does damage
Survivor.WIND_GUARD = 2                   // seconds before a whirlwind catches the same monster again
// arcane missiles paths: blast trades range and homing for a pulse at the tower; beam trades the missiles for lines to
// the farthest monsters that never stop hurting
Survivor.BLAST_SHARE = 0.5                // of hit x missiles, to each monster in the pulse
Survivor.BLAST_RADIUS = 50
Survivor.BLAST_STEP = 6                   // px more per level
Survivor.BEAM_SHARE = 0.7                 // of the plain damage per second
Survivor.BEAM_TICK = 0.2                  // seconds between ticks (haste shortens it)
Survivor.BEAM_WIDTH = 8                   // px (reach widens it)
Survivor.BEAM_RETARGET = 0.5

// Statuses on a monster (rules/status.ts), each kept in the monster's own fields; STATUS_ORDER is the order every loop
// takes them in (never `pairs`, so Lua and JavaScript agree).
Survivor.STATUSES = {
    burn: { time: "burn", power: "burnDps", rule: "strongest" },       // fire element
    poison: { time: "poison", power: "poisonDps", rule: "replace" },   // thorns - venom (jumps once on death)
    star: { time: "star", power: "starDps", rule: "strongest", undying: true },   // starfall - prickly
    mark: { time: "mark", power: "markBonus", rule: "replace" },       // starfall - highlight
    bleed: { time: "bleed", power: "bleedDps", stacks: "bleedStacks", rule: "stack", undying: true },   // multi-shot - needle
    scorch: { time: "scorch", power: "scorchDps", rule: "strongest" },   // smite - scorch (until death)
    iced: { time: "iced", rule: "refresh", undying: true },            // frost nova - iced
};
Survivor.STATUS_ORDER = ["burn", "poison", "star", "mark", "bleed", "scorch", "iced"];

Survivor.NOVA_SLOW_SECONDS = 2
Survivor.NOVA_SLOW_FACTOR = 0.45
Survivor.CLEAVE_KNOCKBACK = 13

// Prompts: from tower level PROMPT_FIRST, every PROMPT_EVERY levels, the run pauses for a menu after the level-up cards;
// the menus take turns in PROMPT_ORDER (element 5, path 9, element 13, path 17, ...).
Survivor.PROMPT_FIRST = 5
Survivor.PROMPT_EVERY = 4
Survivor.PROMPT_ORDER = ["element", "path"];

// Elemental afflictions: on element prompt levels the run pauses for a menu of up to ELEMENT_OFFER elements; the picked one goes on an owned attack or offensive passive without one, for the rest of the
// run. Every hit of that ability then carries the element (applyHit).
Survivor.ELEMENT_OFFER = 3
Survivor.ELEMENT_BANK = 1   // prompt levels with no free ability kept for later
// the offensive passives that take an element (strike back sources: they never push)
Survivor.ELEMENT_PASSIVES = ["thorns", "deflect", "revenge"];
Survivor.ELEMENTS = [
    { key: "fire", icon: "Interface\\Icons\\Spell_Fire_Fire", color: [1, 0.35, 0.16], natives: { fireball: true } },
    { key: "frost", icon: "Interface\\Icons\\Spell_Frost_FrostShock", color: [0.49, 0.78, 1], natives: { icelance: true } },
    { key: "storm", icon: "Interface\\Icons\\Spell_Nature_Lightning", color: [0.66, 0.55, 1], natives: { lightning: true } },
    { key: "shadow", icon: "Interface\\Icons\\Spell_Shadow_ShadowWordPain", color: [0.69, 0.31, 0.85], natives: {} },
    { key: "earth", icon: "Interface\\Icons\\Spell_Nature_EarthBindTotem", color: [0.73, 0.54, 0.32], natives: {} },
    { key: "arcane", icon: "Interface\\Icons\\Spell_Holy_MagicalSentry", color: [1, 0.48, 0.85], natives: {} },
];
Survivor.ELEMENT_BY_KEY = {};
for (const element of Survivor.ELEMENTS) {
    Survivor.ELEMENT_BY_KEY[element.key] = element;
    Survivor.ICONS[Survivor.ICONS.length] = element.icon;
}
// every ability that can take an element, in item order (attacks, then the offensive passives)
Survivor.ELEMENT_TARGET_KEYS = [];
for (const key of Survivor.WEAPON_KEYS) Survivor.ELEMENT_TARGET_KEYS[Survivor.ELEMENT_TARGET_KEYS.length] = key;
for (const key of Survivor.ELEMENT_PASSIVES) Survivor.ELEMENT_TARGET_KEYS[Survivor.ELEMENT_TARGET_KEYS.length] = key;

// The numbers of each element by target type (attack, thorns, deflect, revenge):
//   fire: burn, a share of the hit over BURN_SECONDS (thorns: a share of the thorns damage per second, for 2 s)
//   frost: seconds of slow (thorns: refreshed every tick while inside)
//   storm: share of the hit that arcs to one more monster (revenge: to ARC_REVENGE monsters outside the shockwave)
//   shadow: share of the damage dealt that heals the tower (attacks: share of maximum health healed per kill)
//   earth: kills deal this share of the hit around the corpse (thorns: seconds of thorns damage; revenge: radius factor)
Survivor.ELEMENT_EFFECTS = {
    fire: { attack: 0.3, thorns: 0.5, deflect: 0.5, revenge: 0.3 },
    frost: { attack: 1, thorns: 0.2, deflect: 1, revenge: 1.5 },
    storm: { attack: 0.4, thorns: 0.4, deflect: 0.4, revenge: 0.4 },
    shadow: { attack: 0.005, thorns: 0.03, deflect: 0.05, revenge: 0.05 },
    earth: { attack: 0.25, thorns: 1, deflect: 0.25, revenge: 1.25 },
};
Survivor.BURN_SECONDS = 3
Survivor.THORNS_BURN_SECONDS = 2
Survivor.ARC_JUMP = 50
Survivor.THORNS_ARC_JUMP = 60
Survivor.ARC_REVENGE = 2
Survivor.QUAKE_RADIUS = 25
Survivor.QUAKE_PUSH = 8
Survivor.CHILL_FACTOR = 0.7   // frost element: share of speed kept
Survivor.SLOW_FLOOR = 0.4     // slows stack (nova or chill times the frost aura) but never below this share of speed

// knockback slides instead of jumping: it slows down by FRICTION per second (about 95% of the way in 0.2 s) and moves
// a monster speed / FORCE_RESPONSE_BASE times its pixels, between _MIN and _MAX (bear 0.58, spider and wolf 1). Never
// above 1: wolves knocked further were held off the tower for good and filled the arena, so runs never ended.
Survivor.FORCE_RESPONSE_BASE = 24
Survivor.FORCE_RESPONSE_MIN = 0.5
Survivor.FORCE_RESPONSE_MAX = 1
// late monsters shrug crowd control off: from STEADY_FROM on, a new monster takes 1 / (1 + minutes past / STEADY_SPAN
// minutes) of every shove, pull and hold, so no stack of forces holds the pack for good
Survivor.STEADY_FROM = 720
Survivor.STEADY_SPAN = 240
Survivor.FRICTION = 15
Survivor.SLIDE_REST = 1          // px/s: a slower slide stops
Survivor.MAX_FORCE_SPEED = 600   // px/s
Survivor.MAXIMUM_FIELDS = 8      // open fields at once; a new one closes the oldest
// What abilities do to a monster's movement, applied only by rules/motion.ts (Motion.Apply(key, enemy, scale)). A new
// ability that moves, roots or slows monsters adds a preset here instead of moving them itself.
Survivor.FORCES = {
    cleave: { kind: "impulse", pixels: Survivor.CLEAVE_KNOCKBACK },      // survivors of a swing
    quake: { kind: "impulse", pixels: Survivor.QUAKE_PUSH },             // earth element on attacks
    phoenix: { kind: "impulse", pixels: Survivor.PHOENIX_PUSH },         // the rising tower's burst
    bramble: { kind: "hold", seconds: Survivor.BRAMBLE_ROOT, timer: "root", once: true },   // x thorns level (bramble path)
    nova: { kind: "slow", seconds: Survivor.NOVA_SLOW_SECONDS, factor: Survivor.NOVA_SLOW_FACTOR, timer: "slow" },
    icelance: { kind: "slow", seconds: 1, factor: Survivor.NOVA_SLOW_FACTOR, timer: "slow" },   // x the lance's slow
    chill: { kind: "slow", seconds: 1, factor: Survivor.CHILL_FACTOR, timer: "chill" },        // x the frost seconds
    void: { kind: "pull", speed: 80, radius: 90, seconds: 2 },          // shadow bolt's black hole
    shockwave: { kind: "ring", pixels: 26, radius: 1, seconds: 0.3 },   // x the cleave radius
    knockout: { kind: "impulse", pixels: Survivor.KNOCKOUT_PUSH, friction: 3, guard: Survivor.KNOCKOUT_GUARD },   // cleave - knockout: a long glide
    slip: { kind: "impulse", pixels: 20, friction: Survivor.ICED_FRICTION, guard: Survivor.ICED_GUARD },   // a projectile hit on an iced monster, along it
    dog: { kind: "impulse", pixels: 52 },                              // throwing axe - dog
    infinite: { kind: "impulse", pixels: 13 },                         // cleave - infinite's band
    drag: { kind: "toward", friction: 5.2 },                             // throwing axe - bouncy: to the last monster hit
    stun: { kind: "hold", seconds: Survivor.BIG_STUN, timer: "stun", guard: Survivor.BIG_GUARD },   // throwing knives - big
    glacier: { kind: "wall", radius: Survivor.GLACIER_RADIUS, seconds: 1.5, cap: 4 },   // ice lance - glacier
    wind: { kind: "vortex", radius: 50, seconds: 0.5, speed: 52, spin: 2.5, throw: 65, friction: 5, guard: Survivor.WIND_GUARD },   // knives - wind
    zero: { kind: "gradient", radius: 1, seconds: Infinity, edge: Survivor.ZERO_EDGE },   // frost nova - zero (x radius)
};
Survivor.FORCE_KEYS = ["cleave", "quake", "phoenix", "bramble", "nova", "icelance", "chill", "void", "shockwave",
    "knockout", "slip", "dog", "infinite", "drag", "stun", "glacier", "wind", "zero"];
Survivor.ARCANE_HOMING = 3
Survivor.ARCANE_REACH = 1.1

Survivor.FRENZY_FROM = 240     // seconds: from here monsters grow stronger every minute, so every run ends
Survivor.FRENZY_GROWTH = 2.5   // health and damage multiplier per minute of frenzy, until FRENZY_GENTLE_FROM
// from here the frenzy grows slowly, so long runs still tell players apart (difficulty only: the payout curve has its
// own constants)
Survivor.FRENZY_GENTLE_FROM = 360
Survivor.FRENZY_GENTLE_GROWTH = 1.05   // the best builds then last about 13 minutes (tools/survivor_sim.lua)

// A young tower meets frail monsters: through tower level EARLY_LEVELS the health factor is at most EARLY_HEALTH[level]
// (most level-1 abilities kill a spider with one hit), then the cap grows EARLY_RAMP per level until the time curve
// of Difficulty takes over (about level 7). Late runs never reach the cap.
Survivor.EARLY_HEALTH = [0.55, 0.55, 0.6, 0.65, 0.7];
Survivor.EARLY_LEVELS = Survivor.EARLY_HEALTH.length
Survivor.EARLY_RAMP = 3.3
