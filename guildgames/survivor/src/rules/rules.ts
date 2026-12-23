// The Survivor simulation: stats, the run, offers, the element menu, combat and the fixed step. A line-for-line port of
// the hand-written Lua it replaced; the golden bot runs (tests/fixtures/survivor_golden.lua) hold the generated Lua to
// the exact same play. Public functions are called through the Survivor table (tests replace some of them).
import { Survivor } from "./data";
import { mod, clamp } from "./mathx";
import { Motion } from "./motion";
import { Status } from "./status";
import { Areas } from "./areas";
import { Chain } from "./chain";
import { Target } from "./target";
import { Units } from "./units";
import type { Run, Enemy, Imp, Projectile, Zone, SurvivorEvent, Choice, DefenseStats, WeaponStats, RangedWeapon, Hit,
    Unit } from "./types";

// The payout after `time` seconds, in percent of the stake: 0 before 1:00, then 105 rising by PAYOUT_STEP per minute,
// floored to a whole percent (a new percent every 12 s), capped at MAXIMUM_PERCENT from MAXIMUM_SECONDS on.
Survivor.PercentAt = (time) => {
    const at = time ?? 0;
    if (at < Survivor.PAYOUT_FROM) return 0;
    const rise = Math.floor(Survivor.PAYOUT_STEP * (at - Survivor.PAYOUT_FROM) / 60 + 1e-9);
    return Math.min(Survivor.MAXIMUM_PERCENT, Survivor.PAYOUT_FIRST + rise);
};

// ---------------------------------------------------------------- item stats (one place, also shown in the UI)

// The level of a split path: its ability's level while the run has taken that path, else 0.
Survivor.PathLevel = (run, key) => {
    const path = Survivor.PATH_BY_KEY[key];
    return run.paths !== undefined && run.paths[path.of] === key ? run.items[path.of] ?? 0 : 0;
};

// damage multiplier of "might", and of colossus (more damage the more maximum health the tower has)
function might(run: Run): number {
    const colossus = Survivor.PathLevel(run, "colossus") > 0 ? Survivor.COLOSSUS_DAMAGE * run.maxHp / 100 : 0;
    return 1 + 0.2 * (run.items.might ?? 0) + colossus;
}

// damage multiplier of an ability that took one of its paths
function pathDamage(run: Run, key: string): number {
    return run.paths !== undefined && run.paths[key] !== undefined ? Survivor.PATH_DAMAGE : 1;
}

// cooldown multiplier of "haste"
function haste(run: Run): number { return 0.88 ** (run.items.haste ?? 0); }

// radius multiplier of "reach" (cleave, nova, explosions, strikes)
function area(run: Run): number { return 1 + 0.15 * (run.items.reach ?? 0); }

// The tower's maximum health: vitality (VITALITY_HP a level, and VITALITY_GROWTH a level for every tower level reached;
// heartwood: HEARTWOOD_HP and HEARTWOOD_GROWTH instead; colossus keeps COLOSSUS_HEALTH of it). The only place it is
// computed; refreshHealth() applies it.
Survivor.MaxHealth = (run) => {
    const vitality = run.items.vitality ?? 0;
    const heartwood = Survivor.PathLevel(run, "heartwood") > 0;
    const perLevel = heartwood ? Survivor.HEARTWOOD_HP + Survivor.HEARTWOOD_GROWTH * (run.level - 1)
        : Survivor.VITALITY_HP + Survivor.VITALITY_GROWTH * (run.level - 1);
    const kept = Survivor.PathLevel(run, "colossus") > 0 ? Survivor.COLOSSUS_HEALTH : 1;
    return Survivor.BASE_HP + vitality * perLevel * kept;
};

// Raises the maximum health to Survivor.MaxHealth and heals what it gained (never shrinks it: tests and dev runs set a
// larger one; a fallen tower is not healed back).
function refreshHealth(run: Run): void {
    const maximum = Survivor.MaxHealth(run);
    if (maximum <= run.maxHp) return;
    if (run.hp > 0) run.hp = run.hp + maximum - run.maxHp;
    run.maxHp = maximum;
}

// Fills the barrier to its strength (on picking it or one of its paths); bulwark is then ready to block a whole hit.
function fillShield(run: Run): void {
    const defense = Survivor.DefenseStats(run);
    run.shield = defense.shield;
    run.shieldWhole = defense.bulwark ? true : undefined;
    run.shieldLong = undefined;
}

// One more bolt circles the tower; moveUnits spaces the ring evenly.
function addRingBolt(run: Run, stats: WeaponStats): void {
    Units.Add(run, { id: 0, kind: "ringbolt", x: 0, y: 0, angle: 0, radius: Survivor.RING_SIZE,
        damage: stats.damage, life: Infinity, timer: 0, hits: {}, left: stats.pierce ?? 0 });
}

// Puts every bolt of the ring in place at once (on picking the path, while the run is paused: so already spaced).
function fillRing(run: Run): void {
    const stats = Survivor.WeaponStats(run, "bolt")!;
    for (let bolt = Units.Count(run, "ringbolt") + 1; bolt <= stats.count!; bolt++) addRingBolt(run, stats);
    const count = Units.Count(run, "ringbolt");
    let ring = 0;
    for (const unit of run.units ?? []) {
        if (unit.kind === "ringbolt") {
            unit.angle = (run.ringPhase ?? 0) + 2 * Math.PI * ring / count;
            unit.x = Math.cos(unit.angle) * Survivor.RING_RADIUS * area(run);
            unit.y = Math.sin(unit.angle) * Survivor.RING_RADIUS * area(run);
            ring = ring + 1;
        }
    }
    run.cooldowns.bolt = stats.cooldown;
}

// The tower's defensive numbers from its items (one place, also shown in the UI).
Survivor.DefenseStats = (run) => {
    const items = run.items;
    const barrier = items.barrier ?? 0;
    const bulwark = Survivor.PathLevel(run, "bulwark") > 0;
    const retribution = Survivor.PathLevel(run, "retribution") > 0;
    const shield = barrier * (bulwark ? Survivor.BULWARK_SHIELD : 15);
    const laststand = items.laststand ?? 0;
    const frost = items.frostaura ?? 0;
    const elements = run.elements ?? {};
    const undying = items.undying ?? 0;
    const phoenix = Survivor.PathLevel(run, "phoenix");
    const eternal = Survivor.PathLevel(run, "eternal");
    const venom = Survivor.PathLevel(run, "venom");
    const bramble = Survivor.PathLevel(run, "bramble");
    const thorns = venom > 0 ? Survivor.VENOM_THORNS : bramble > 0 ? Survivor.BRAMBLE_THORNS : 1;
    return { armor: 0.85 ** (items.armor ?? 0), deflect: Math.min(0.6, 0.1 * (items.deflect ?? 0)),
        reflect: elements.deflect === "arcane" ? 3.5 : 3,
        thorns: 5 * (items.thorns ?? 0) * thorns * might(run) * pathDamage(run, "thorns"), shield: shield,
        shieldPause: (bulwark ? Survivor.BULWARK_PAUSE : Survivor.BARRIER_PAUSE) * haste(run),
        shieldRefill: (bulwark ? Survivor.BULWARK_REFILL : Survivor.BARRIER_REFILL) / haste(run),
        shieldBreakPause: (retribution ? Survivor.RETRIBUTION_PAUSE : bulwark ? Survivor.BULWARK_PAUSE
            : Survivor.BARRIER_PAUSE) * haste(run),
        bulwark: bulwark && shield > 0, shieldReflect: retribution ? Survivor.RETRIBUTION_REFLECT * might(run) * pathDamage(run, "barrier") : 0,
        leech: 0.6 * (items.leech ?? 0), venom: Survivor.VENOM_POISON * venom * might(run) * pathDamage(run, "thorns"),
        bramble: (Survivor.BRAMBLE_STEP * bramble + Survivor.TOWER_RADIUS) * area(run) - Survivor.TOWER_RADIUS
            + (elements.thorns === "arcane" ? 10 : 0),
        root: Survivor.BRAMBLE_ROOT * bramble,
        siphon: 0.04 * (items.siphon ?? 0),
        retribution: retribution ? shield * might(run) * pathDamage(run, "barrier") : 0,
        overgrowth: 0.1 * (items.overgrowth ?? 0) * run.maxHp, revenge: 12 * (items.revenge ?? 0) * might(run) * pathDamage(run, "revenge"),
        revengeThreshold: (elements.revenge === "arcane" ? 24 : Survivor.REVENGE_THRESHOLD) * haste(run),
        laststandTaken: 1 - 0.1 * laststand, laststandHealing: 1 + 0.5 * laststand,
        frostRadius: frost > 0 ? (45 + 5 * frost) * area(run) : 0, frostSlow: 0.08 * frost,
        undying: (Survivor.UNDYING_HEALTH[undying - 1] ?? 0) * (eternal > 0 ? Survivor.ETERNAL_HEALTH : 1),
        undyingSafe: phoenix > 0 ? 0 : Survivor.UNDYING_SECONDS[undying - 1] ?? 0,
        phoenix: Survivor.PHOENIX_SHARE * phoenix * run.maxHp * might(run) * pathDamage(run, "undying"),
        eternal: Survivor.ETERNAL_SECONDS[eternal - 1] ?? 0 };
};

// Heals the tower by `amount` (last stand makes it more below 40% health); what goes past full health fills the
// overgrowth shield up to its cap.
function heal(run: Run, amount: number, defense?: DefenseStats): void {
    if (amount <= 0 || run.hp <= 0) return;
    const stats = defense ?? Survivor.DefenseStats(run);
    if (run.hp < Survivor.LASTSTAND_HEALTH * run.maxHp) amount = amount * stats.laststandHealing;
    const room = run.maxHp - run.hp;
    if (amount <= room) { run.hp = run.hp + amount; return; }
    run.hp = run.maxHp;
    if (stats.overgrowth > 0) run.overgrowth = Math.min(stats.overgrowth, (run.overgrowth ?? 0) + amount - room);
}

// The current numbers of a weapon (undefined when not owned).
Survivor.WeaponStats = (run, key) => {
    const level = run.items[key] ?? 0;
    if (level <= 0) return undefined;
    const ranged = Survivor.RANGED[key];
    // the arcane element: attacks that are not projectiles reach further (projectiles home in instead)
    const focus = (run.elements !== undefined && run.elements[key] === "arcane") ? Survivor.ARCANE_REACH : 1;
    if (ranged !== undefined) {
        const stats = ranged.stats(level);
        stats.damage = stats.damage * might(run) * pathDamage(run, key);
        stats.cooldown = stats.cooldown * haste(run);
        stats.count = stats.count! + (run.items.volley ?? 0);   // volley: +1 missile, chain jump or strike
        if (ranged.fire === "projectile") {
            stats.pierce = (stats.pierce ?? 0) + (run.items.pierce ?? 0);   // penetration: +1 monster passed through
        }
        if (key === "shadow" && Survivor.PathLevel(run, "imps") > 0) stats.pierce = 0;   // the imp goes on, not the bolt
        if (key === "shadow" && Survivor.PathLevel(run, "void") > 0) {
            stats.cooldown = stats.cooldown * Survivor.VOID_COOLDOWN;
            stats.pierce = Math.max(0, stats.pierce! - Survivor.VOID_PIERCE);
        }
        if (stats.splash !== undefined) stats.splash = stats.splash * area(run);
        if (Survivor.PathLevel(run, "napalm") > 0 && key === "fireball") stats.splash = stats.splash! * Survivor.NAPALM_SPLASH;
        if (Survivor.PathLevel(run, "flamesnake") > 0 && key === "fireball") {
            stats.cooldown = stats.cooldown * Survivor.FLAMESNAKE_COOLDOWN;
            stats.splash = undefined;   // no explosion: the flame hits what it touches
        }
        if (key === "starfall" && Survivor.PathLevel(run, "prickly") > 0) {   // the star sticks in its target, no blast
            stats.prick = stats.damage * Survivor.PRICKLY_PRICK;
            stats.damage = stats.damage * Survivor.PRICKLY_HIT;
            stats.radius = undefined;
        } else if (key === "starfall" && Survivor.PathLevel(run, "highlight") > 0) {   // the star marks what it hits
            stats.mark = Survivor.HIGHLIGHT_MARK * level * might(run);
            stats.damage = stats.damage * Survivor.HIGHLIGHT_HIT;
        }
        const volley = run.items.volley ?? 0;
        if (key === "arrows" && Survivor.PathLevel(run, "rapid") > 0) {   // twice the volleys, half the hit
            stats.cooldown = stats.cooldown * Survivor.RAPID_COOLDOWN;
            stats.damage = stats.damage * Survivor.RAPID_HIT;
        } else if (key === "arrows" && Survivor.PathLevel(run, "needle") > 0) {   // half the hit, a bleed stack per hit
            stats.plain = stats.damage;
            stats.bleed = stats.damage * Survivor.NEEDLE_BLEED;
            stats.damage = stats.damage * Survivor.NEEDLE_HIT;
        } else if (key === "bolt" && Survivor.PathLevel(run, "volcano") > 0) {
            stats.plain = stats.damage;
            stats.damage = stats.damage * Survivor.VOLCANO_HIT;
        } else if (key === "bolt" && Survivor.PathLevel(run, "ring") > 0) {
            stats.cooldown = stats.cooldown * Survivor.RING_COOLDOWN;
        } else if (key === "lightning" && Survivor.PathLevel(run, "surge") > 0) {   // every monster, slowly
            stats.cooldown = stats.cooldown * Survivor.SURGE_COOLDOWN;
            stats.plain = stats.damage;
            stats.damage = stats.damage * Survivor.SURGE_SHARE;
        } else if (key === "axe" && Survivor.PathLevel(run, "bouncy") > 0) {
            stats.plain = stats.damage;
            stats.damage = stats.damage * Survivor.BOUNCY_SHARE;
        } else if (key === "smite" && Survivor.PathLevel(run, "banish") > 0) {   // one strike plus volley, no blast
            stats.cooldown = stats.cooldown * Survivor.BANISH_COOLDOWN;
            stats.count = 1 + volley;
            stats.radius = undefined;
        } else if (key === "smite" && Survivor.PathLevel(run, "scorch") > 0) {   // a weak strike that scorches, no blast
            stats.plain = stats.damage;
            stats.damage = stats.damage * Survivor.SCORCH_HIT;
            stats.radius = undefined;
        } else if (key === "icelance" && Survivor.PathLevel(run, "glacier") > 0) {
            stats.plain = stats.damage;
            stats.damage = stats.damage * Survivor.GLACIER_HIT;
        } else if (key === "icelance" && Survivor.PathLevel(run, "bite") > 0) {   // stops in the first monster
            stats.plain = stats.damage;
            stats.damage = stats.damage * Survivor.BITE_HIT;
            stats.pierce = 0;
        } else if (key === "knives" && Survivor.PathLevel(run, "big") > 0) {   // the level's knives in one, plus volley
            stats.plain = stats.damage;
            stats.damage = stats.damage * (stats.count! - volley) * Survivor.BIG_SHARE;
            stats.cooldown = stats.cooldown * Survivor.BIG_COOLDOWN;
            stats.count = 1 + volley;
            stats.pierce = Survivor.BIG_PIERCE + (run.items.pierce ?? 0);
        } else if (key === "knives" && Survivor.PathLevel(run, "wind") > 0) {
            stats.plain = stats.damage;
            stats.damage = stats.damage * Survivor.WIND_HIT;
        }
        if (stats.radius !== undefined) stats.radius = stats.radius * area(run) * focus;
        stats.shots = stats.count;
        return stats;
    } else if (key === "cleave") {
        const knockout = Survivor.PathLevel(run, "knockout") > 0;
        return { damage: (9 + 5 * (level - 1)) * might(run) * pathDamage(run, key),
            cooldown: 1.5 * 0.9 ** (level - 1) * haste(run) * (knockout ? Survivor.KNOCKOUT_COOLDOWN : 1),
            radius: (36 + 5 * level) * area(run) * focus,
            count: knockout ? Survivor.KNOCKOUT_BLOCKS + (run.items.volley ?? 0) : undefined };
    }
    return { damage: (5 + 4 * (level - 1)) * might(run) * pathDamage(run, key), cooldown: 4.5 * 0.9 ** (level - 1) * haste(run),
        radius: (70 + 10 * level) * area(run) * focus };
};

// ---------------------------------------------------------------- elements

// "attack" for an attack, else the passive's own key (the target type of the element lines)
Survivor.ElementTargetType = (key) => Survivor.ITEM_BY_KEY[key].kind === "active" ? "attack" : key;

// The menu tower level `level` earns after its level-up cards: "element", "path" or undefined (PROMPT_FIRST, then every
// PROMPT_EVERY levels, taking turns in PROMPT_ORDER).
Survivor.PromptKind = (level) => {
    if (level < Survivor.PROMPT_FIRST) return undefined;
    const steps = level - Survivor.PROMPT_FIRST;
    if (steps % Survivor.PROMPT_EVERY !== 0) return undefined;   // non-negative: level >= PROMPT_FIRST
    return Survivor.PROMPT_ORDER[(steps / Survivor.PROMPT_EVERY) % Survivor.PROMPT_ORDER.length];   // non-negative: whole steps
};

// ---------------------------------------------------------------- run

function experienceFor(level: number): number { return 3 + 2 * level; }

// A new run. It opens with the first cards to pick from.
Survivor.NewRun = (name, stake, randomFunction) => {
    const run: Run = { name: name, stake: stake, random: randomFunction, time: 0, hp: Survivor.BASE_HP,
        maxHp: Survivor.BASE_HP, level: 1, xp: 0, xpNext: experienceFor(1), kills: 0, items: {},
        cooldowns: {}, spirals: {}, enemies: [], projectiles: [], zones: [], spawnTimer: 0.5, nextID: 0,
        backlog: 0, maxAlive: 0, choices: undefined, pendingLevels: 0, finished: undefined, events: [], accumulator: 0,
        shield: 0, shieldPause: 0, overgrowth: 0, revengeCharge: 0, revengeCooldown: 0, invulnerable: 0,
        elements: {}, elementDue: 0, elementBank: 0, paths: {}, pathDue: 0 };
    run.choices = Survivor.Offer(run);   // the tower starts empty: the first pick happens before anything moves
    return run;
};

function emit(run: Run, event: SurvivorEvent): void { run.events[run.events.length] = event; }

// The frenzy multiplier at `time`: 1 until FRENZY_FROM, then FRENZY_GROWTH per minute, from FRENZY_GENTLE_FROM on
// FRENZY_GENTLE_GROWTH per minute (continuous).
Survivor.Frenzy = (time) => {
    if (time <= Survivor.FRENZY_FROM) return 1;
    const steepMinutes = (Math.min(time, Survivor.FRENZY_GENTLE_FROM) - Survivor.FRENZY_FROM) / 60;
    const gentleMinutes = Math.max(0, time - Survivor.FRENZY_GENTLE_FROM) / 60;
    return Survivor.FRENZY_GROWTH ** steepMinutes * Survivor.FRENZY_GENTLE_GROWTH ** gentleMinutes;
};

// seconds between spawns and enemy health factor at `time`
Survivor.Difficulty = (time) =>
    $multi(Math.max(0.16, 1.05 - time * 0.0065), (1 + time / 50 + (time / 70) ** 2.1) * Survivor.Frenzy(time));

// The health factor of a monster spawning now: the time curve, capped while the tower is young.
// The share of every shove, pull and hold a monster spawned at `time` takes (1 until STEADY_FROM).
Survivor.Steadiness = (time) => {
    return time <= Survivor.STEADY_FROM ? 1 : 1 / (1 + (time - Survivor.STEADY_FROM) / Survivor.STEADY_SPAN);
};

Survivor.HealthFactor = (run) => {
    const [, healthFactor] = Survivor.Difficulty(run.time);
    const level = Math.max(1, run.level ?? 1);
    const cap = Survivor.EARLY_HEALTH[Math.min(level, Survivor.EARLY_LEVELS) - 1]
        * Survivor.EARLY_RAMP ** Math.max(0, level - Survivor.EARLY_LEVELS);
    return Math.min(healthFactor, cap);
};

function spawn(run: Run): void {
    const random = run.random;
    let total = 0;
    const available: typeof Survivor.ENEMIES = [];
    for (const kind of Survivor.ENEMIES) {
        if (run.time >= kind.from) { total = total + kind.weight; available[available.length] = kind; }
    }
    let pick = random() * total;
    let chosen = available[0];
    for (const kind of available) {
        pick = pick - kind.weight;
        if (pick < 0) { chosen = kind; break; }
    }
    // a point on the arena's edge
    const w = Survivor.HALF_WIDTH, h = Survivor.HALF_HEIGHT;
    const along = random() * 2 * (w + h) * 2;
    let x: number, y: number;
    if (along < 2 * w) { x = -w + along; y = h; }
    else if (along < 2 * w + 2 * h) { x = w; y = h - (along - 2 * w); }
    else if (along < 4 * w + 2 * h) { x = w - (along - 2 * w - 2 * h); y = -h; }
    else { x = -w; y = -h + (along - 4 * w - 2 * h); }
    const healthFactor = Survivor.HealthFactor(run);
    run.nextID = run.nextID + 1;
    const hp = chosen.hp * healthFactor;
    run.enemies[run.enemies.length] = { id: run.nextID, kind: chosen.key, x: x, y: y, hp: hp, maxHp: hp,
        radius: chosen.radius, speed: chosen.speed * (0.9 + 0.2 * random()),
        damage: chosen.damage * (1 + run.time / 90) * Survivor.Frenzy(run.time), slow: 0, flash: 0 };
    const steady = Survivor.Steadiness(run.time);
    if (steady < 1) run.enemies[run.enemies.length - 1].steady = steady;
}

function distance(enemy: Enemy): number { return Math.sqrt(enemy.x * enemy.x + enemy.y * enemy.y); }

// the alive enemies sorted by distance to the tower (nearest first; ties by id, so the order is total)
function nearest(run: Run): Enemy[] {
    const sorted: Enemy[] = [];
    for (const enemy of run.enemies) if (enemy.hp > 0) sorted[sorted.length] = enemy;
    sorted.sort((left, right) => {
        const leftDistance = distance(left), rightDistance = distance(right);
        if (leftDistance !== rightDistance) return leftDistance < rightDistance ? -1 : 1;
        return left.id < right.id ? -1 : 1;
    });
    return sorted;
}

// The rest of a dead monster's poison jumps to the nearest living monster within VENOM_JUMP, once: a jumped poison
// never jumps again. It refreshes a poison already there (the longer time wins), never adds to it.
function poisonJump(run: Run, dead: Enemy): void {
    let target: Enemy | undefined, best = Survivor.VENOM_JUMP;
    for (const enemy of run.enemies) {
        if (enemy !== dead && enemy.hp > 0) {
            const gap = Math.sqrt((enemy.x - dead.x) ** 2 + (enemy.y - dead.y) ** 2) - enemy.radius;
            if (gap <= best && (target === undefined || gap < best || enemy.id < target.id)) { target = enemy; best = gap; }
        }
    }
    if (target === undefined) return;
    if ((target.poison ?? 0) <= dead.poison!) {
        target.poison = dead.poison; target.poisonDps = dead.poisonDps; target.jumped = true;
    }
    emit(run, { kind: "poisonjump", points: [[dead.x, dead.y], [target.x, target.y]] });
}

// Damage to `enemy` from `source` (undefined: a burn, arc, quake or other follow-up): a highlight mark makes it take more,
// except from starfall itself. Returns the damage dealt (at most the monster's health).
function hurtEnemy(run: Run, enemy: Enemy, damage: number, source?: string): number {
    if (enemy.hp <= 0) return 0;
    if ((enemy.mark ?? 0) > 0 && source !== "starfall") damage = damage * (1 + enemy.markBonus!);
    const dealt = Math.min(damage, enemy.hp);
    enemy.hp = enemy.hp - damage;
    enemy.flash = 0.12;
    if (enemy.hp <= 0) {
        run.kills = run.kills + 1;
        if ((run.items.leech ?? 0) > 0) heal(run, Survivor.DefenseStats(run).leech);
        run.xp = run.xp + Survivor.ENEMY_BY_KEY[enemy.kind].xp;
        emit(run, { kind: "kill", x: enemy.x, y: enemy.y, enemy: enemy.kind });
        if ((enemy.poison ?? 0) > 0 && enemy.jumped !== true) poisonJump(run, enemy);
    } else {
        emit(run, { kind: "hit", x: enemy.x, y: enemy.y });
    }
    return dealt;
}

// A Survivor Bomb: every living enemy dies at once (kills and experience count). Returns how many it killed.
Survivor.Bomb = (run) => {
    let killed = 0;
    for (const enemy of run.enemies) {
        if (enemy.hp > 0) {
            hurtEnemy(run, enemy, enemy.hp);
            killed = killed + 1;
        }
    }
    run.bombed = true;
    emit(run, { kind: "bomb" });
    return { killed: killed };
};

// How many abilities of each group the tower owns.
Survivor.GroupCounts = (run) => {
    const counts: { [kind: string]: number } = { active: 0, upgrade: 0, passive: 0 };
    for (const item of Survivor.ITEMS) {
        if ((run.items[item.key] ?? 0) > 0) counts[item.kind] = counts[item.kind] + 1;
    }
    return counts;
};

// True when an ability may be offered as new: attacks and passive effects always, an upgrade while the tower owns at
// least one ability it upgrades.
Survivor.Unlocked = (run, item) => {
    if (item.requires === undefined) return true;
    for (const key of item.requires) {
        if ((run.items[key] ?? 0) > 0) return true;
    }
    return false;
};

// a random 1-based index into a list of `size` (the same draws pick the same entries in Lua and JavaScript)
function draw(run: Run, size: number): number { return Math.min(size, 1 + Math.floor(run.random() * size)); }

// removes and returns the entry at 1-based `index`
function takeAt<T>(list: T[], index: number): T { return list.splice(index - 1, 1)[0]; }

// Up to OFFER_SIZE different abilities that can still level up, drawn at random: owned ones below their maximum, and new
// ones whose group has room and that are unlocked. While the tower owns no attack, at least one card is an attack (the
// last card makes room for one). A plain heal when nothing can level.
Survivor.Offer = (run) => {
    const open: string[] = [];
    const counts = Survivor.GroupCounts(run);
    for (const item of Survivor.ITEMS) {
        const level = run.items[item.key] ?? 0;
        const isNew = level === 0;
        const allowed = !isNew || (counts[item.kind] < Survivor.MAXIMUM[item.kind] && Survivor.Unlocked(run, item));
        if (level < item.maximum && allowed) open[open.length] = item.key;
    }
    const choices: Choice[] = [];
    let weaponShown = false;
    while (choices.length < Survivor.OFFER_SIZE && open.length > 0) {
        const key = takeAt(open, draw(run, open.length));
        choices[choices.length] = { key: key, level: (run.items[key] ?? 0) + 1 };
        weaponShown = weaponShown || Survivor.ITEM_BY_KEY[key].kind === "active";
    }
    if (counts.active === 0 && !weaponShown && choices.length > 0) {
        const weapons: string[] = [];
        for (const key of open) {
            if (Survivor.ITEM_BY_KEY[key].kind === "active") weapons[weapons.length] = key;
        }
        if (weapons.length > 0) {
            const key = weapons[draw(run, weapons.length) - 1];
            choices[choices.length - 1] = { key: key, level: 1 };
        }
    }
    if (choices.length === 0) choices[0] = { key: Survivor.HEAL.key, level: 0 };
    return choices;
};

// The owned abilities that can still take an element, in item order: attacks and offensive passives without one; with
// `element`, also without the attacks that already are that element.
Survivor.ElementTargets = (run, element) => {
    const natives = element !== undefined ? Survivor.ELEMENT_BY_KEY[element].natives : {};
    const targets: string[] = [];
    for (const key of Survivor.ELEMENT_TARGET_KEYS) {
        if ((run.items[key] ?? 0) > 0 && run.elements[key] === undefined && !natives[key]) targets[targets.length] = key;
    }
    return targets;
};

// Up to ELEMENT_OFFER different elements that have at least one free ability, drawn at random (run.random).
Survivor.ElementOffer = (run) => {
    const open: string[] = [];
    for (const element of Survivor.ELEMENTS) {
        if (Survivor.ElementTargets(run, element.key).length > 0) open[open.length] = element.key;
    }
    const offer: string[] = [];
    while (offer.length < Survivor.ELEMENT_OFFER && open.length > 0) {
        offer[offer.length] = takeAt(open, draw(run, open.length));
    }
    return offer;
};

function elementChoices(offer: string[]): Choice[] {
    const choices: Choice[] = [];
    for (const key of offer) choices[choices.length] = { key: key, level: 0, pick: "element" };
    return choices;
}

// The owned abilities that can still take a path, in item order (any level, D3: even level 1).
Survivor.PathAbilities = (run) => {
    const abilities: string[] = [];
    for (const item of Survivor.ITEMS) {
        if (item.paths !== undefined && (run.items[item.key] ?? 0) > 0 && run.paths[item.key] === undefined) {
            abilities[abilities.length] = item.key;
        }
    }
    return abilities;
};

function pathAbilityChoices(run: Run, abilities: string[]): Choice[] {
    const choices: Choice[] = [];
    for (const key of abilities) choices[choices.length] = { key: key, level: run.items[key]!, pick: "pathAbility" };
    return choices;
}

// Opens the menu a prompt level earned, when nothing else waits: run.choices then holds its cards. An element menu that
// finds no free ability is banked (at most ELEMENT_BANK) until one becomes free; a path menu without an ability to take
// a path is dropped (the "pathSkip" event shows it). Element menus come before path menus.
function openPrompt(run: Run): void {
    if (run.choices !== undefined || run.elementPrompt !== undefined || run.pathPrompt !== undefined
        || run.finished !== undefined || run.hp <= 0) return;
    if (run.elementDue + run.elementBank > 0) {
        const offer = Survivor.ElementOffer(run);
        if (offer.length > 0) {
            if (run.elementDue > 0) run.elementDue = run.elementDue - 1; else run.elementBank = run.elementBank - 1;
            run.elementPrompt = { offer: offer };
            run.choices = elementChoices(offer);
            return;
        }
        run.elementBank = Math.min(Survivor.ELEMENT_BANK, run.elementBank + run.elementDue);
        run.elementDue = 0;
    }
    while (run.pathDue > 0) {
        run.pathDue = run.pathDue - 1;
        const abilities = Survivor.PathAbilities(run);
        if (abilities.length > 0) {
            run.pathPrompt = { abilities: abilities };
            run.choices = pathAbilityChoices(run, abilities);
            return;
        }
        emit(run, { kind: "pathSkip" });
    }
}

// Back from the abilities of the element menu to the same element cards. Returns false when there is nothing to go
// back to.
Survivor.ElementBack = (run) => {
    const prompt = run.elementPrompt;
    if (prompt === undefined || prompt.element === undefined) return false;
    prompt.element = undefined;
    run.choices = elementChoices(prompt.offer);
    return true;
};

// Back from the paths of one ability to the abilities of the path menu. Returns false when there is nothing to go back
// to.
Survivor.PathBack = (run) => {
    const prompt = run.pathPrompt;
    if (prompt === undefined || prompt.ability === undefined) return false;
    prompt.ability = undefined;
    run.choices = pathAbilityChoices(run, prompt.abilities);
    return true;
};

// Sets the maximum health to Survivor.MaxHealth after a path changed it, lower too (a sidegrade may take health away);
// the health left is never more than the new maximum.
function resetHealth(run: Run): void {
    const maximum = Survivor.MaxHealth(run);
    if (maximum >= run.maxHp) { refreshHealth(run); return; }
    run.maxHp = maximum;
    run.hp = Math.min(run.hp, maximum);
}

// Takes one of the offered cards (1-based index into run.choices): a level-up item, an element (then its free abilities
// are offered), the ability that receives the chosen element, an ability of the path menu (then its paths are offered)
// or a path. Returns false when there is no such choice.
Survivor.Choose = (run, index) => {
    const choice = run.choices !== undefined ? run.choices[index - 1] : undefined;
    if (choice === undefined) return false;
    if (choice.pick === "element") {
        run.elementPrompt!.element = choice.key;
        const choices: Choice[] = [];
        run.choices = choices;
        for (const key of Survivor.ElementTargets(run, choice.key)) {
            choices[choices.length] = { key: key, level: run.items[key]!, pick: "target", element: choice.key };
        }
        return true;
    } else if (choice.pick === "target") {
        run.elements[choice.key] = choice.element;
        run.elementPrompt = undefined;
        run.choices = undefined;
        emit(run, { kind: "element", weapon: choice.key, element: choice.element });
        openPrompt(run);
        return true;
    } else if (choice.pick === "pathAbility") {
        run.pathPrompt!.ability = choice.key;
        const choices: Choice[] = [];
        run.choices = choices;
        for (const key of Survivor.ITEM_BY_KEY[choice.key].paths!) {
            choices[choices.length] = { key: key, level: choice.level, pick: "path" };
        }
        return true;
    } else if (choice.pick === "path") {
        const ability = Survivor.PATH_BY_KEY[choice.key].of;
        run.paths[ability] = choice.key;
        run.pathPrompt = undefined;
        run.choices = undefined;
        resetHealth(run);
        // eternal taken after the tower already rose: the recharge starts now
        if (choice.key === "eternal" && run.undyingReady === Infinity) run.undyingReady = Survivor.DefenseStats(run).eternal;
        if (ability === "barrier") fillShield(run);
        if (choice.key === "ring") fillRing(run);
        emit(run, { kind: "path", weapon: ability, path: choice.key });
        openPrompt(run);
        return true;
    }
    if (choice.key === Survivor.HEAL.key) {
        run.hp = Math.min(run.maxHp, run.hp + Survivor.HEAL_AMOUNT);
    } else {
        const item = Survivor.ITEM_BY_KEY[choice.key];
        run.items[choice.key] = Math.min(item.maximum, (run.items[choice.key] ?? 0) + 1);
        refreshHealth(run);
        if (choice.key === "barrier") fillShield(run);
    }
    run.choices = undefined;
    if (run.pendingLevels > 0) {
        run.pendingLevels = run.pendingLevels - 1;
        run.choices = Survivor.Offer(run);
    } else {
        openPrompt(run);   // the menu of a prompt level comes after its level-up cards
    }
    return true;
};

function length(x: number, y: number): number { return Math.sqrt(x * x + y * y); }

// Burns a monster for `dps` damage per second for `seconds` (fire element): refreshed, not stacked (the stronger burn
// and the longer time win). Burn ticks beside the poison.
function burn(enemy: Enemy, dps: number, seconds: number): void { Status.Apply(enemy, "burn", seconds, dps); }

// The storm element: `damage` jumps from `from` to the nearest other living monster within `jump` (a zap line when
// `quiet` is not set; thorns arc every tick and draw at most every 0.25 s per monster).
function arc(run: Run, from: Enemy, damage: number, jump: number, quiet: boolean): void {
    let target: Enemy | undefined = undefined;
    let best = jump;
    for (const enemy of run.enemies) {
        if (enemy !== from && enemy.hp > 0) {
            const gap = length(enemy.x - from.x, enemy.y - from.y);
            if (gap <= best) { target = enemy; best = gap; }
        }
    }
    if (target === undefined) return;
    const x = target.x, y = target.y;
    hurtEnemy(run, target, damage);
    if (!quiet || run.time >= (from.zapAt ?? 0)) {
        from.zapAt = run.time + 0.25;
        emit(run, { kind: "zap", points: [[from.x, from.y], [x, y]], element: "storm" });
    }
}

// The earth element: a kill shakes the ground around the corpse for `damage` (attacks also push QUAKE_PUSH px out).
function quake(run: Run, x: number, y: number, damage: number, pushes: boolean): void {
    const radius = Survivor.QUAKE_RADIUS;
    for (const enemy of run.enemies) {
        if (enemy.hp > 0 && length(enemy.x - x, enemy.y - y) <= radius + enemy.radius) {
            hurtEnemy(run, enemy, damage);
            if (pushes && enemy.hp > 0) Motion.Apply("quake", enemy);
        }
    }
    emit(run, { kind: "blast", x: x, y: y, radius: radius, element: "earth" });
}

// One hit of an ability on a monster (the Hit context, see types.ts): the damage, then the element the ability carries
// (run.elements[hit.source]) with the line for its target type. Strike back sources (thorns, deflect, revenge) never
// push. `hit.rate`: thorns damage per second (thorns hit in small ticks). `hit.as`: the target type of the element
// line when it is not the source's own (the prickly star pricks like thorns). A hit with a direction (a projectile's
// flight) shoves an iced monster along it. Returns the damage dealt (at most the monster's health).
function applyHit(run: Run, enemy: Enemy, damage: number, hit?: Hit): number {
    if (enemy.hp <= 0) return 0;
    const source = hit !== undefined ? hit.source : undefined;
    const rate = hit !== undefined ? hit.rate : undefined;
    const as = hit !== undefined ? hit.as : undefined;
    const x = enemy.x, y = enemy.y;
    const dealt = hurtEnemy(run, enemy, damage, source);
    if (hit !== undefined && hit.dx !== undefined && enemy.hp > 0 && (enemy.iced ?? 0) > 0) {
        Motion.Apply("slip", enemy, 1, hit.dx, hit.dy);
    }
    const element = source !== undefined && run.elements !== undefined ? run.elements[source] : undefined;
    if (element === undefined) return dealt;
    if (hit !== undefined && hit.size !== undefined) damage = hit.size;
    const kind = as ?? Survivor.ElementTargetType(source!);
    const effects = Survivor.ELEMENT_EFFECTS[element] as { [kind: string]: number } | undefined;
    const value = effects !== undefined ? effects[kind] : 0;
    if (element === "fire" && enemy.hp > 0) {
        if (kind === "thorns") burn(enemy, value * (rate ?? 0), Survivor.THORNS_BURN_SECONDS);
        else burn(enemy, value * damage / Survivor.BURN_SECONDS, Survivor.BURN_SECONDS);
    } else if (element === "frost" && enemy.hp > 0) {
        Motion.Apply("chill", enemy, value);   // never on top of the nova slow: the stronger slow wins
    } else if (element === "storm" && kind !== "revenge") {   // revenge chains outside its shockwave (moveEnemies)
        arc(run, enemy, value * damage, kind === "thorns" ? Survivor.THORNS_ARC_JUMP : Survivor.ARC_JUMP, kind === "thorns");
    } else if (element === "shadow") {   // attacks drain on kills (a share of maximum health), the rest from the damage
        if (kind !== "attack") heal(run, dealt * value); else if (enemy.hp <= 0) heal(run, value * run.maxHp);
    } else if (element === "earth" && kind !== "revenge" && enemy.hp <= 0) {   // revenge reaches further instead
        quake(run, x, y, kind === "thorns" ? value * (rate ?? 0) : value * damage, kind === "attack");
    }
    return dealt;
}

// Damages every monster within `radius` of (x, y) (an explosion or a strike from the sky). `source`: the ability whose
// element the hits carry (undefined: none).
function blast(run: Run, x: number, y: number, radius: number, damage: number, weapon: string, source?: string): void {
    const hit: Hit | undefined = source !== undefined ? { source: source } : undefined;
    for (const enemy of run.enemies) {
        if (enemy.hp > 0 && length(enemy.x - x, enemy.y - y) <= radius + enemy.radius) applyHit(run, enemy, damage, hit);
    }
    emit(run, { kind: "blast", x: x, y: y, radius: radius, weapon: weapon });
}

function launch(run: Run, key: string, spec: RangedWeapon, stats: WeaponStats, angle: number): void {
    if (key === "fireball" && Survivor.PathLevel(run, "flamesnake") > 0) {   // a wavy flame from the tower to the edge
        const speed = Survivor.FLAMESNAKE_SPEED;
        run.projectiles[run.projectiles.length] = { weapon: key, x: 0, y: 0, vx: Math.cos(angle) * speed,
            vy: Math.sin(angle) * speed, life: 10, maxLife: 10, damage: stats.damage * Survivor.FLAMESNAKE_SHARE,
            radius: Survivor.FLAMESNAKE_WIDTH * area(run), pierce: 0, hits: {},
            snake: { angle: angle, travelled: 0, segment: 0, trail: stats.damage * Survivor.FLAMESNAKE_TRAIL_SHARE } };
        return;
    }
    const projectile: Projectile = { weapon: key, x: 0, y: 0, vx: Math.cos(angle) * spec.speed!,
        vy: Math.sin(angle) * spec.speed!, life: spec.life!, maxLife: spec.life!, damage: stats.damage, radius: spec.radius!,
        pierce: stats.pierce ?? 0, hits: {}, splash: stats.splash, slow: spec.slow,
        homing: spec.homing ?? (run.elements[key] === "arcane" ? Survivor.ARCANE_HOMING : undefined), boomerang: spec.boomerang };
    run.projectiles[run.projectiles.length] = projectile;
    if (key === "arrows" && stats.bleed !== undefined) {
        projectile.bleed = stats.bleed;
        projectile.look = "needle";
    } else if (key === "arrows" && Survivor.PathLevel(run, "rapid") > 0) {
        projectile.look = "rapid";
    } else if (key === "icelance" && Survivor.PathLevel(run, "glacier") > 0) {
        projectile.slow = undefined;
        projectile.glacier = stats.plain! * Survivor.GLACIER_SHARE;
    } else if (key === "icelance" && Survivor.PathLevel(run, "bite") > 0) {
        projectile.bite = stats.plain! * Survivor.BITE_SHARE;
        projectile.biteCap = Survivor.BITE_FIRST + Survivor.BITE_STEP * (run.items.icelance ?? 1);
    } else if (key === "knives" && Survivor.PathLevel(run, "big") > 0) {
        projectile.radius = spec.radius! * Survivor.BIG_SIZE;
        projectile.stun = true;
        projectile.look = "big";
    } else if (key === "knives" && Survivor.PathLevel(run, "wind") > 0) {
        projectile.wind = true;
    } else if (key === "axe" && Survivor.PathLevel(run, "dog") > 0) {
        // the axe is a harmless bone; a dog runs the same flight a moment behind it and knocks what it touches
        projectile.harmless = true;
        projectile.look = "bone";
        run.projectiles[run.projectiles.length] = { weapon: key, x: 0, y: 0, vx: projectile.vx, vy: projectile.vy,
            life: spec.life!, maxLife: spec.life!, damage: stats.damage, radius: Survivor.DOG_SIZE, pierce: Infinity, hits: {},
            homing: projectile.homing, boomerang: spec.boomerang, delay: Survivor.DOG_DELAY, look: "dog", knock: "dog" };
    }
}

// A bouncy axe: flies at `target`, then hops from monster to monster (Bouncy, moveProjectiles).
function launchBouncy(run: Run, stats: WeaponStats, target: Enemy): void {
    const away = Math.max(1, distance(target));
    run.projectiles[run.projectiles.length] = { weapon: "axe", x: 0, y: 0, vx: target.x / away * Survivor.BOUNCY_SPEED,
        vy: target.y / away * Survivor.BOUNCY_SPEED, life: 10, maxLife: 10, damage: stats.damage, radius: 8, pierce: Infinity,
        hits: {}, look: "bouncy", bounce: { target: target.id, hops: 0, chain: [], back: false } };
}

function angleTo(enemy: Enemy): number { return Math.atan2(enemy.y, enemy.x); }

// Fires one volley of a ranged weapon. Returns false when it had nothing to aim at (it then fires next step).
function fireRanged(run: Run, key: string, stats: WeaponStats, targets: Enemy[]): boolean {
    const spec = Survivor.RANGED[key]!;
    if (targets.length === 0) return false;
    const count = stats.count!;
    if (key === "axe" && Survivor.PathLevel(run, "bouncy") > 0) {
        for (let index = 1; index <= count; index++) launchBouncy(run, stats, targets[(index - 1) % targets.length]);   // non-negative
    } else if (spec.fire === "projectile") {
        const aim = key === "knives" && Survivor.PathLevel(run, "big") > 0 ? "nearest" : spec.aim;
        if (aim === "spiral") {
            const base = run.spirals[key] ?? 0;
            for (let index = 1; index <= count; index++) launch(run, key, spec, stats, base + (index - 1) * 2 * Math.PI / count);
            run.spirals[key] = base + spec.step!;
        } else if (aim === "spread") {
            const centre = angleTo(targets[0]);
            for (let index = 1; index <= count; index++) {
                const offset = count === 1 ? 0 : ((index - 1) / (count - 1) - 0.5) * spec.spread!;
                launch(run, key, spec, stats, centre + offset);
            }
        } else {   // nearest: one projectile per monster, nearest first; more projectiles than monsters fan out a little
            for (let index = 1; index <= count; index++) {
                const round = Math.floor((index - 1) / targets.length);
                launch(run, key, spec, stats, angleTo(targets[(index - 1) % targets.length]) + round * 0.25);   // non-negative
            }
        }
    } else if (spec.fire === "chain" && Survivor.PathLevel(run, "surge") > 0) {   // every monster in the arena, once
        const points: number[][] = [];
        for (const enemy of targets) {
            if (enemy.hp > 0) {
                points[points.length] = [enemy.x, enemy.y];
                applyHit(run, enemy, stats.damage, { source: key, followup: true });
            }
        }
        emit(run, { kind: "surge", points: points, weapon: key });
    } else if (spec.fire === "chain") {
        let current = targets[0];
        const points: number[][] = [[0, 0]];
        const struck: { [id: number]: boolean | undefined } = {};
        for (let jump = 1; jump <= count; jump++) {
            struck[current.id] = true;
            points[points.length] = [current.x, current.y];
            applyHit(run, current, stats.damage, { source: key });
            let nextEnemy: Enemy | undefined = undefined;
            let best = spec.jump! * (run.elements[key] === "arcane" ? Survivor.ARCANE_REACH : 1);
            for (const enemy of run.enemies) {
                if (enemy.hp > 0 && !struck[enemy.id]) {
                    const gap = length(enemy.x - current.x, enemy.y - current.y);
                    if (gap <= best) { nextEnemy = enemy; best = gap; }
                }
            }
            if (nextEnemy === undefined) break;
            current = nextEnemy;
        }
        emit(run, { kind: "zap", points: points, weapon: key });
    } else if (key === "smite" && Survivor.PathLevel(run, "banish") > 0) {   // the toughest monsters die outright
        const toughest = Target.Toughest(run);
        const plain = Survivor.RANGED.smite!.stats(run.items.smite!).damage * might(run) * pathDamage(run, key);
        for (let strike = 1; strike <= Math.min(count, toughest.length); strike++) {
            const enemy = toughest[strike - 1];
            emit(run, { kind: "banish", x: enemy.x, y: enemy.y, radius: enemy.radius, weapon: key });
            applyHit(run, enemy, enemy.hp, { source: key, size: plain });
        }
    } else {   // strike: random monsters anywhere in the arena
        const pool: Enemy[] = [];
        const scorch = key === "smite" && Survivor.PathLevel(run, "scorch") > 0;
        for (const enemy of targets) if (!scorch || (enemy.scorch ?? 0) <= 0) pool[pool.length] = enemy;
        const scorched: Enemy[] = [];   // scorch: strikes prefer monsters not yet scorching
        if (scorch) for (const enemy of targets) if ((enemy.scorch ?? 0) > 0) scorched[scorched.length] = enemy;
        const strikes = Math.min(count, pool.length + scorched.length);
        for (let strike = 1; strike <= strikes; strike++) {
            const enemy = pool.length > 0 ? takeAt(pool, draw(run, pool.length)) : takeAt(scorched, draw(run, scorched.length));
            if (stats.prick !== undefined) {   // prickly: the star hits its target only and sticks in it
                applyHit(run, enemy, stats.damage, { source: key });
                emit(run, { kind: "blast", x: enemy.x, y: enemy.y, radius: enemy.radius, weapon: key });
                if (enemy.hp > 0) Status.Apply(enemy, "star", Survivor.PRICKLY_SECONDS, stats.prick);
            } else if (scorch) {   // scorch: the struck monster scorches until it dies
                applyHit(run, enemy, stats.damage, { source: key });
                emit(run, { kind: "blast", x: enemy.x, y: enemy.y, radius: enemy.radius, weapon: key });
                if (enemy.hp > 0) Status.Apply(enemy, "scorch", Infinity, stats.plain! * Survivor.SCORCH_SHARE);
            } else {
                blast(run, enemy.x, enemy.y, stats.radius!, stats.damage, key, key);
                if (stats.mark !== undefined) {   // highlight: everything the star hit is marked
                    for (const other of run.enemies) {
                        if (other.hp > 0 && length(other.x - enemy.x, other.y - enemy.y) <= stats.radius! + other.radius) {
                            Status.Apply(other, "mark", Survivor.HIGHLIGHT_SECONDS, stats.mark);
                        }
                    }
                }
            }
        }
    }
    emit(run, { kind: "shot", weapon: key });
    return true;
}

// Paths that never cast: their ability works every step instead (pathAuras).
function steady(run: Run, key: string): boolean {
    return (key === "cleave" && Survivor.PathLevel(run, "infinite") > 0) || (key === "nova" && Survivor.PathLevel(run, "zero") > 0)
        || (key === "lightning" && Survivor.PathLevel(run, "tesla") > 0) || (key === "arcane" && Survivor.PathLevel(run, "beam") > 0);
}

function fire(run: Run, stepSeconds: number): void {
    let targets: Enemy[] | undefined = undefined;
    for (const key of Survivor.WEAPON_KEYS) {
        const stats = Survivor.WeaponStats(run, key);
        if (stats !== undefined && !steady(run, key)) {
            run.cooldowns[key] = (run.cooldowns[key] ?? 0) - stepSeconds;
            if (run.cooldowns[key]! <= 0) {
                if (targets === undefined) targets = nearest(run);
                if (key === "bolt" && Survivor.PathLevel(run, "ring") > 0) {   // one more bolt joins the ring, up to count
                    if (Units.Count(run, "ringbolt") < stats.count!) {
                        addRingBolt(run, stats);
                        emit(run, { kind: "shot", weapon: key });
                    }
                    run.cooldowns[key] = stats.cooldown;
                } else if (key === "arcane" && Survivor.PathLevel(run, "blast") > 0) {   // a ring of force around the tower
                    const radius = (Survivor.BLAST_RADIUS + Survivor.BLAST_STEP * (run.items.arcane ?? 1)) * area(run);
                    emit(run, { kind: "arcaneblast", radius: radius, weapon: key });
                    blast(run, 0, 0, radius, stats.damage * (stats.count ?? 1) * Survivor.BLAST_SHARE, key, key);
                    run.cooldowns[key] = stats.cooldown;
                    targets = undefined;
                } else if (key === "cleave" && Survivor.PathLevel(run, "knockout") > 0) {   // blocks sweep the circle
                    let inReach = false;
                    for (const enemy of targets) if (enemy.hp > 0 && distance(enemy) - enemy.radius <= stats.radius!) inReach = true;
                    if (inReach) {
                        for (let block = 1; block <= stats.count!; block++) {
                            Units.Add(run, { id: 0, kind: "block", x: 0, y: 0, angle: 2 * Math.PI * (block - 1) / stats.count!,
                                radius: stats.radius!, damage: stats.damage * Survivor.KNOCKOUT_SHARE, life: Survivor.KNOCKOUT_LAP,
                                timer: 0, hits: {}, left: 0, slot: block });
                        }
                        emit(run, { kind: "knockout", radius: stats.radius, weapon: key });
                        run.cooldowns[key] = stats.cooldown;
                    }
                } else if (Survivor.RANGED[key] !== undefined) {
                    if (fireRanged(run, key, stats, targets)) {
                        run.cooldowns[key] = stats.cooldown;
                        targets = undefined;   // monsters may have died
                    }
                } else {
                    let hitAny = false;
                    for (const enemy of targets) {
                        const reach = distance(enemy) - enemy.radius;
                        if (enemy.hp > 0 && reach <= stats.radius!) {
                            hitAny = true;
                            if (key === "nova" && Survivor.PathLevel(run, "iced") > 0) {   // iced instead of slowed
                                Status.Apply(enemy, "iced", Survivor.ICED_SECONDS);
                            } else if (key === "nova") {
                                Motion.Apply("nova", enemy);
                            }
                            if (key === "cleave" && enemy.hp > stats.damage) {   // survivors are pushed back
                                Motion.Apply("cleave", enemy);
                            }
                            applyHit(run, enemy, stats.damage, { source: key });
                        }
                    }
                    // only swing when something is in reach; the nova always pulses on cooldown
                    if (hitAny || key === "nova") {
                        emit(run, { kind: key, radius: stats.radius });
                        run.cooldowns[key] = stats.cooldown;
                        targets = undefined;
                    }
                }
            }
        }
    }
}

// turns a projectile towards the nearest monster by at most `homing` x stepSeconds radians, keeping its speed
function steer(run: Run, projectile: Projectile, stepSeconds: number): void {
    let target: Enemy | undefined = undefined;
    let best = Infinity;
    for (const enemy of run.enemies) {
        if (enemy.hp > 0 && !projectile.hits[enemy.id]) {
            const gap = length(enemy.x - projectile.x, enemy.y - projectile.y);
            if (gap < best) { target = enemy; best = gap; }
        }
    }
    if (target === undefined) return;
    const speed = length(projectile.vx, projectile.vy);
    let heading = Math.atan2(projectile.vy, projectile.vx);
    const wanted = Math.atan2(target.y - projectile.y, target.x - projectile.x);
    const turn = mod(wanted - heading + Math.PI, 2 * Math.PI) - Math.PI;
    const maximum = projectile.homing! * stepSeconds;
    heading = heading + clamp(turn, -maximum, maximum);
    projectile.vx = Math.cos(heading) * speed;
    projectile.vy = Math.sin(heading) * speed;
}

// A shadow bolt killed `enemy` with a hit of `hit`: imps leaves an imp there; void counts the kill and opens a black hole
// on every VOID_KILLS-th, one at a time (kills made while it is open wait, at most one hole's worth).
function shadowKill(run: Run, enemy: Enemy, hit: number): void {
    if (Survivor.PathLevel(run, "imps") > 0) {
        if (run.imps === undefined) run.imps = [];
        if (run.imps.length >= Survivor.IMP_MAXIMUM) takeAt(run.imps, 1);
        run.nextImpID = (run.nextImpID ?? 0) + 1;
        run.imps[run.imps.length] = { id: run.nextImpID, x: enemy.x, y: enemy.y, damage: hit * Survivor.IMP_SHARE,
            radius: Survivor.IMP_RADIUS * area(run), life: Survivor.IMP_SECONDS };
        emit(run, { kind: "imp", x: enemy.x, y: enemy.y });
    } else if (Survivor.PathLevel(run, "void") > 0) {
        run.voidKills = Math.min(Survivor.VOID_KILLS, (run.voidKills ?? 0) + 1);
        for (const field of run.fields ?? []) if (field.key === "void") return;
        if (run.voidKills < Survivor.VOID_KILLS) return;
        run.voidKills = 0;
        const field = Motion.Open(run, "void", enemy.x, enemy.y, area(run));
        field.damage = hit * Survivor.VOID_SHARE;
        field.core = Survivor.VOID_CORE * area(run);
        field.tickIn = Survivor.VOID_TICK;
    }
}

// Imps run to the nearest monster and blow up on touching it; with no monster left they fade after IMP_SECONDS. Their
// blasts never make imps (only shadow bolt hits do).
function moveImps(run: Run, stepSeconds: number): void {
    if (run.imps === undefined || run.imps.length === 0) return;
    const kept: Imp[] = [];
    for (const imp of run.imps) {
        let target: Enemy | undefined = undefined;
        let best = Infinity;
        for (const enemy of run.enemies) {
            if (enemy.hp > 0) {
                const gap = length(enemy.x - imp.x, enemy.y - imp.y);
                if (gap < best) { target = enemy; best = gap; }
            }
        }
        let alive = true;
        if (target === undefined) {
            imp.life = imp.life - stepSeconds;
            alive = imp.life > 1e-9;
        } else {
            const touch = target.radius + Survivor.IMP_TOUCH;
            const travel = Math.min(Survivor.IMP_SPEED * stepSeconds, Math.max(0, best - touch));
            if (best > 0) {
                imp.x = imp.x + (target.x - imp.x) / best * travel;
                imp.y = imp.y + (target.y - imp.y) / best * travel;
            }
            if (best - travel <= touch + 1e-9) {
                blast(run, imp.x, imp.y, imp.radius, imp.damage, "imp", "shadow");
                alive = false;
            }
        }
        if (alive) kept[kept.length] = imp;
    }
    run.imps = kept;
}

// The cores of open black holes hurt every monster inside every VOID_TICK (up to the hole's seconds / VOID_TICK times).
function voidCores(run: Run, stepSeconds: number): void {
    for (const field of run.fields ?? []) {
        if (field.damage !== undefined) {
            field.tickIn = field.tickIn! - stepSeconds;
            if (field.tickIn <= 1e-9) {
                field.tickIn = field.tickIn + Survivor.VOID_TICK;
                for (const enemy of run.enemies) {
                    if (enemy.hp > 0 && length(enemy.x - field.x, enemy.y - field.y) <= field.core! + enemy.radius) {
                        applyHit(run, enemy, field.damage, { source: "shadow" });
                    }
                }
            }
        }
    }
}

// Starfall paths over time: highlight marks run out; a prickly star pricks every other monster within PRICKLY_REACH of
// its carrier (edge to edge) like thorns, carrying starfall's element on the thorns line, until it runs out or the
// carrier dies. A star never moves to another monster.
function starfallMarks(run: Run, stepSeconds: number): void {
    for (const enemy of run.enemies) {
        if ((enemy.mark ?? 0) > 0) Status.Tick(enemy, "mark", stepSeconds);
    }
    for (const carrier of run.enemies) {
        if ((carrier.star ?? 0) > 0 && carrier.hp > 0) {
            Status.Tick(carrier, "star", stepSeconds);
            const drawn = run.time >= (carrier.starAt ?? 0);
            let pricked = false;
            for (const enemy of run.enemies) {
                if (enemy !== carrier && enemy.hp > 0
                    && length(enemy.x - carrier.x, enemy.y - carrier.y) <= carrier.radius + Survivor.PRICKLY_REACH + enemy.radius) {
                    const x = enemy.x, y = enemy.y;
                    applyHit(run, enemy, carrier.starDps! * stepSeconds, { source: "starfall", rate: carrier.starDps, as: "thorns" });
                    if (drawn) emit(run, { kind: "prick", points: [[carrier.x, carrier.y], [x, y]] });
                    pricked = true;
                }
            }
            if (drawn && pricked) carrier.starAt = run.time + 0.25;
        }
    }
}

// Adds burning ground; at most `cap` of its kind stay alive (the oldest goes out first).
function addZone(run: Run, zone: Zone, cap: number): void {
    run.zones[run.zones.length] = zone;
    let alive = 0;
    for (const other of run.zones) if (other.kind === zone.kind) alive = alive + 1;
    if (alive <= cap) return;
    for (let index = 1; index <= run.zones.length; index++) {
        if (run.zones[index - 1].kind === zone.kind) { takeAt(run.zones, index); return; }
    }
}

// A flamesnake moves along its wave: forward along its angle, swaying to the sides, leaving a trail segment every
// FLAMESNAKE_SEGMENT px. Gone at the arena edge.
function moveSnake(run: Run, projectile: Projectile, stepSeconds: number): void {
    const snake = projectile.snake!;
    snake.travelled = snake.travelled + Survivor.FLAMESNAKE_SPEED * stepSeconds;
    const along = snake.travelled;
    const side = Survivor.FLAMESNAKE_SWAY * Math.sin(2 * Math.PI * along / Survivor.FLAMESNAKE_WAVE);
    const cos = Math.cos(snake.angle), sin = Math.sin(snake.angle);
    projectile.x = cos * along - sin * side;
    projectile.y = sin * along + cos * side;
    while (snake.travelled >= snake.segment + Survivor.FLAMESNAKE_SEGMENT) {
        snake.segment = snake.segment + Survivor.FLAMESNAKE_SEGMENT;
        addZone(run, { weapon: projectile.weapon, kind: "trail", x: projectile.x, y: projectile.y, radius: projectile.radius,
            damage: snake.trail, life: Survivor.FLAMESNAKE_SECONDS, maxLife: Survivor.FLAMESNAKE_SECONDS },
            Survivor.FLAMESNAKE_SEGMENTS);
    }
    if (Math.abs(projectile.x) > Survivor.HALF_WIDTH || Math.abs(projectile.y) > Survivor.HALF_HEIGHT) projectile.life = 0;
}

// Burning ground: each monster takes the damage of the first patch it stands in, at most every GROUND_TICK.
function burnGround(run: Run, stepSeconds: number): void {
    if (run.zones.length === 0) return;
    const kept: Zone[] = [];
    for (const zone of run.zones) {
        zone.life = zone.life - stepSeconds;
        if (zone.life > 0) kept[kept.length] = zone;
    }
    run.zones = kept;
    for (const enemy of run.enemies) {
        if (enemy.hp > 0 && (enemy.groundAt ?? 0) <= run.time) {
            for (const zone of kept) {
                if (length(enemy.x - zone.x, enemy.y - zone.y) <= zone.radius + enemy.radius) {
                    enemy.groundAt = run.time + Survivor.GROUND_TICK;
                    applyHit(run, enemy, zone.damage, { source: zone.weapon });
                    break;
                }
            }
        }
    }
}

// Counts a bolt kill on the volcano path; every VOLCANO_KILLS-th raises a volcano where the monster fell (at most
// VOLCANO_MAXIMUM stand; their own fireballs count nothing).
function volcanoKill(run: Run, enemy: Enemy, projectile: Projectile): void {
    run.volcanoKills = (run.volcanoKills ?? 0) + 1;
    if (run.volcanoKills < Survivor.VOLCANO_KILLS) return;
    run.volcanoKills = 0;
    if (Units.Count(run, "volcano") >= Survivor.VOLCANO_MAXIMUM) return;
    Units.Add(run, { id: 0, kind: "volcano", x: enemy.x, y: enemy.y, angle: Math.atan2(-enemy.y, -enemy.x), radius: 0,
        damage: projectile.damage * Survivor.VOLCANO_SHARE, life: Survivor.VOLCANO_SECONDS, timer: 0, hits: {}, left: 0 });
    emit(run, { kind: "volcano", x: enemy.x, y: enemy.y });
}

// What a projectile's path adds to its hit on `enemy` (after the damage): bleed, stun, a dog's shove, the glacier at
// the first hit, the bite's frost chain, the whirlwind.
function pathHit(run: Run, projectile: Projectile, enemy: Enemy, x: number, y: number): void {
    if (projectile.bleed !== undefined && enemy.hp > 0) Status.Apply(enemy, "bleed", Survivor.NEEDLE_SECONDS, projectile.bleed);
    if (projectile.stun === true && enemy.hp > 0) Motion.Apply("stun", enemy);
    if (projectile.knock !== undefined && enemy.hp > 0) Motion.Apply(projectile.knock, enemy, 1, projectile.vx, projectile.vy);
    if (projectile.glacier !== undefined) {   // a block of ice rises between the monster and the tower
        const away = Math.max(1, length(x, y));
        const offset = Math.min(away, Survivor.GLACIER_OFFSET * area(run));
        const field = Motion.Open(run, "glacier", x - x / away * offset, y - y / away * offset, area(run));
        for (const other of run.enemies) {
            if (other.hp > 0 && Areas.Circle(other, field.x, field.y, field.radius)) {
                applyHit(run, other, projectile.glacier, { source: projectile.weapon, followup: true });
            }
        }
        emit(run, { kind: "glacier", x: field.x, y: field.y, radius: field.radius });
        projectile.glacier = undefined;
    }
    if (projectile.bite !== undefined && enemy.hp > 0) {   // frost runs through every monster touching the bitten one
        const [reached, links] = Chain.Walk(run, enemy, { range: Survivor.BITE_TOUCH, edge: true, cap: projectile.biteCap });
        const points: number[][] = [];
        for (const link of links) points[points.length] = [link[0].x, link[0].y, link[1].x, link[1].y];
        for (let index = 2; index <= reached.length; index++) {
            const other = reached[index - 1];
            Motion.Apply("icelance", other, Survivor.RANGED.icelance!.slow);
            applyHit(run, other, projectile.bite, { source: projectile.weapon, followup: true });
        }
        if (links.length > 0) emit(run, { kind: "bite", points: points });
    }
    if (projectile.wind === true && projectile.followup !== true && Motion.Count(run, "wind") < Survivor.WIND_MAXIMUM) {
        Motion.Open(run, "wind", x, y, area(run));
        emit(run, { kind: "wind", x: x, y: y });
    }
}

// A bouncy axe: straight at its target, then on to the nearest monster it has not hit within BOUNCY_RANGE, up to
// BOUNCY_HOPS hits; turning back it drags every monster it hit to the last one, and is caught at the tower.
// Returns whether it still flies.
function moveBouncy(run: Run, projectile: Projectile, stepSeconds: number): boolean {
    const bounce = projectile.bounce!;
    let target = bounce.back ? undefined : Target.ByID(run, bounce.target);
    if (!bounce.back && target === undefined) {
        target = Target.Nearest(run, projectile.x, projectile.y, Survivor.BOUNCY_RANGE * area(run), projectile.hits);
        if (target === undefined) turnBack(run, projectile); else bounce.target = target.id;
    }
    const tx = target !== undefined ? target.x : 0, ty = target !== undefined ? target.y : 0;
    const gap = length(tx - projectile.x, ty - projectile.y);
    const travel = Survivor.BOUNCY_SPEED * stepSeconds;
    if (gap > 0) {
        projectile.vx = (tx - projectile.x) / gap * Survivor.BOUNCY_SPEED;
        projectile.vy = (ty - projectile.y) / gap * Survivor.BOUNCY_SPEED;
    }
    const move = Math.min(travel, gap);
    if (gap > 0) {
        projectile.x = projectile.x + (tx - projectile.x) / gap * move;
        projectile.y = projectile.y + (ty - projectile.y) / gap * move;
    }
    projectile.life = projectile.life - stepSeconds;
    if (target === undefined) return projectile.life > 0 && length(projectile.x, projectile.y) > Survivor.TOWER_RADIUS;
    if (length(target.x - projectile.x, target.y - projectile.y) <= target.radius + projectile.radius) {
        projectile.hits[target.id] = true;
        bounce.chain[bounce.chain.length] = target.id;
        bounce.hops = bounce.hops + 1;
        applyHit(run, target, projectile.damage, { source: "axe", dx: projectile.vx, dy: projectile.vy });
        const next = bounce.hops < Survivor.BOUNCY_HOPS
            ? Target.Nearest(run, projectile.x, projectile.y, Survivor.BOUNCY_RANGE * area(run), projectile.hits) : undefined;
        if (next === undefined) turnBack(run, projectile); else bounce.target = next.id;
    }
    return projectile.life > 0;
}

function turnBack(run: Run, projectile: Projectile): void {
    const bounce = projectile.bounce!;
    bounce.back = true;
    bounce.target = undefined;
    const last = Target.ByID(run, bounce.chain[bounce.chain.length - 1]);
    if (last === undefined) return;
    const points: number[][] = [];
    for (const id of bounce.chain) {
        const enemy = Target.ByID(run, id);
        if (enemy !== undefined && enemy !== last) {
            points[points.length] = [enemy.x, enemy.y, last.x, last.y];
            Motion.Toward("drag", enemy, last.x, last.y);
        }
    }
    if (points.length > 0) emit(run, { kind: "drag", points: points });
}

function moveProjectiles(run: Run, stepSeconds: number): void {
    const kept: Projectile[] = [];
    for (const projectile of run.projectiles) {
        if ((projectile.delay ?? 0) > 0) {   // waits at the tower
            projectile.delay = Math.max(0, projectile.delay! - stepSeconds);
            kept[kept.length] = projectile;
            continue;
        }
        if (projectile.bounce !== undefined) {
            if (moveBouncy(run, projectile, stepSeconds)) kept[kept.length] = projectile;
            continue;
        }
        if (projectile.homing !== undefined) steer(run, projectile, stepSeconds);
        if (projectile.boomerang !== undefined) {   // pulled back to the tower: flies out, slows, returns; caught there
            const away = length(projectile.x, projectile.y);
            if (away > 0) {
                projectile.vx = projectile.vx - projectile.x / away * projectile.boomerang * stepSeconds;
                projectile.vy = projectile.vy - projectile.y / away * projectile.boomerang * stepSeconds;
            }
            if (projectile.life < projectile.maxLife * 0.6 && away < Survivor.TOWER_RADIUS) projectile.life = 0;
        }
        if (projectile.snake !== undefined) {
            moveSnake(run, projectile, stepSeconds);
        } else {
            projectile.x = projectile.x + projectile.vx * stepSeconds;
            projectile.y = projectile.y + projectile.vy * stepSeconds;
        }
        projectile.life = projectile.life - stepSeconds;
        let alive = true;
        for (const enemy of run.enemies) {
            if (projectile.harmless === true) break;
            if (enemy.hp > 0 && !projectile.hits[enemy.id]) {
                const reach = enemy.radius + projectile.radius;
                const dx = enemy.x - projectile.x, dy = enemy.y - projectile.y;
                if (dx * dx + dy * dy <= reach * reach) {
                    projectile.hits[enemy.id] = true;
                    if (projectile.slow !== undefined) Motion.Apply("icelance", enemy, projectile.slow);
                    const x = enemy.x, y = enemy.y;
                    applyHit(run, enemy, projectile.damage, { source: projectile.weapon, dx: projectile.vx, dy: projectile.vy,
                        followup: projectile.followup });
                    pathHit(run, projectile, enemy, x, y);
                    if (projectile.weapon === "shadow" && enemy.hp <= 0) shadowKill(run, enemy, projectile.damage);
                    if (projectile.weapon === "bolt" && projectile.followup !== true && enemy.hp <= 0
                        && Survivor.PathLevel(run, "volcano") > 0) volcanoKill(run, enemy, projectile);
                    if (projectile.splash !== undefined) {
                        blast(run, projectile.x, projectile.y, projectile.splash, projectile.damage * 0.6, projectile.weapon,
                            projectile.weapon);
                        if (projectile.weapon === "fireball" && Survivor.PathLevel(run, "napalm") > 0) {
                            addZone(run, { weapon: projectile.weapon, kind: "napalm", x: projectile.x, y: projectile.y,
                                radius: projectile.splash, damage: projectile.damage * Survivor.NAPALM_SHARE,
                                life: Survivor.NAPALM_SECONDS, maxLife: Survivor.NAPALM_SECONDS }, Survivor.NAPALM_PATCHES);
                        }
                    }
                    if (projectile.snake !== undefined) continue;   // the flame passes through everything
                    projectile.pierce = projectile.pierce - 1;
                    if (projectile.pierce < 0) { alive = false; break; }
                }
            }
        }
        if (alive && projectile.life > 0) kept[kept.length] = projectile;
    }
    run.projectiles = kept;
}

// Thorns, deflect and the poison hit `enemy` for `damage`: a thorn hit poisons it on the venom path (refreshed, never
// added), siphon heals a share of what was dealt. `source`: whose element the hit carries (undefined: the poison tick).
function strikeBack(run: Run, enemy: Enemy, damage: number, defense: DefenseStats, source?: string): void {
    const dealt = applyHit(run, enemy, damage, source !== undefined
        ? { source: source, rate: source === "thorns" ? defense.thorns : undefined } : undefined);
    if (source === "thorns" && defense.venom > 0 && enemy.hp > 0) {
        Status.Apply(enemy, "poison", Survivor.VENOM_SECONDS, defense.venom);
        enemy.jumped = undefined;
    }
    if (defense.siphon > 0) heal(run, dealt * defense.siphon, defense);
}

// Retribution: each monster that hit the tower this step takes back its part of the `absorbed` damage, by the share of
// its hit; a gold spark is drawn to it at most every RETRIBUTION_SPARK seconds.
function reflectShield(run: Run, attackers: Enemy[], dealt: number[], absorbed: number, defense: DefenseStats): void {
    let total = 0;
    for (const amount of dealt) total = total + amount;
    if (total <= 0) return;
    const share = absorbed / total;
    for (let i = 0; i < attackers.length; i++) {
        const enemy = attackers[i];
        if (enemy.hp > 0) {
            if ((enemy.spark ?? 0) <= run.time) {
                enemy.spark = run.time + Survivor.RETRIBUTION_SPARK;
                emit(run, { kind: "shieldspark", points: [[0, 0], [enemy.x, enemy.y]] });
            }
            applyHit(run, enemy, dealt[i] * share * defense.shieldReflect);
        }
    }
}

// Retaliate: the monsters that hit the tower last, each once, newest last (at most RETALIATE_KEEP).
function remember(run: Run, enemy: Enemy): void {
    const list: number[] = [];
    for (const id of run.attackers ?? []) if (id !== enemy.id) list[list.length] = id;
    list[list.length] = enemy.id;
    while (list.length > Survivor.RETALIATE_KEEP) takeAt(list, 1);
    run.attackers = list;
}

// Retaliate: revenge's level plus one homing bolts fly at the monsters that hit the tower last (newest first; the
// nearest monsters when too few are left).
function retaliate(run: Run, strength: number): void {
    const targets: Enemy[] = [];
    const list = run.attackers ?? [];
    for (let index = list.length; index >= 1; index--) {
        const enemy = Target.ByID(run, list[index - 1]);
        if (enemy !== undefined) targets[targets.length] = enemy;
    }
    if (targets.length === 0) for (const enemy of nearest(run)) targets[targets.length] = enemy;
    if (targets.length === 0) return;
    const bolts = (run.items.revenge ?? 0) + 1;
    for (let bolt = 1; bolt <= bolts; bolt++) {
        const enemy = targets[(bolt - 1) % targets.length];   // non-negative
        const angle = Math.atan2(enemy.y, enemy.x);
        run.projectiles[run.projectiles.length] = { weapon: "revenge", x: 0, y: 0,
            vx: Math.cos(angle) * Survivor.RETALIATE_SPEED, vy: Math.sin(angle) * Survivor.RETALIATE_SPEED,
            life: Survivor.RETALIATE_LIFE, maxLife: Survivor.RETALIATE_LIFE, damage: strength * Survivor.RETALIATE_SHARE,
            radius: 6, pierce: 0, hits: {}, homing: Survivor.RETALIATE_HOMING, look: "retaliate" };
    }
    emit(run, { kind: "retaliate" });
}

function moveEnemies(run: Run, stepSeconds: number): boolean {
    const defense = Survivor.DefenseStats(run);
    let touching = false, incoming = 0;
    const kept: Enemy[] = [];
    const attackers: Enemy[] = [], dealt: number[] = [];   // retribution: who hit the tower this step, and how hard
    for (const enemy of run.enemies) {
        if (enemy.hp > 0) {
            enemy.flash = Math.max(0, enemy.flash - stepSeconds);
            Motion.Tick(enemy, stepSeconds);
            if ((enemy.poison ?? 0) > 0) {   // poison ticks
                Status.Tick(enemy, "poison", stepSeconds);
                strikeBack(run, enemy, enemy.poisonDps! * stepSeconds, defense);
            }
            if ((enemy.burn ?? 0) > 0 && enemy.hp > 0) {   // burn ticks beside the poison
                Status.Tick(enemy, "burn", stepSeconds);
                hurtEnemy(run, enemy, enemy.burnDps! * stepSeconds);
            }
            if ((enemy.bleed ?? 0) > 0 && enemy.hp > 0) {   // bleed: every stack bleeds
                const bleeding = Status.Get(enemy, "bleed");
                Status.Tick(enemy, "bleed", stepSeconds);
                hurtEnemy(run, enemy, bleeding * stepSeconds);
            }
            if ((enemy.scorch ?? 0) > 0 && enemy.hp > 0) {   // scorch: smite's hit in small ticks until it dies
                applyHit(run, enemy, enemy.scorchDps! * stepSeconds, { source: "smite", rate: enemy.scorchDps, as: "thorns" });
            }
            if ((enemy.iced ?? 0) > 0) Status.Tick(enemy, "iced", stepSeconds);
        }
        if (enemy.hp > 0) {
            Motion.Slide(enemy, stepSeconds);
            Motion.Fields(run, enemy, stepSeconds);
            const gap = distance(enemy);
            const contact = Survivor.TOWER_RADIUS + enemy.radius;
            if (gap > contact) {
                const inAura = defense.frostSlow > 0 && gap - enemy.radius <= Survivor.TOWER_RADIUS + defense.frostRadius;
                const factor = Motion.SpeedFactor(enemy, inAura ? defense.frostSlow : 0);
                const step = Motion.Walk(enemy, gap, contact, factor, stepSeconds);
                Motion.Fence(run, enemy);
                // bramble: thorns reach monsters before they touch; a monster entering the ring is rooted once
                if (defense.thorns > 0 && defense.bramble > 0 && gap - step - contact <= defense.bramble) {
                    if (defense.root > 0) Motion.Apply("bramble", enemy, Survivor.PathLevel(run, "bramble"));
                    strikeBack(run, enemy, defense.thorns * stepSeconds, defense, "thorns");
                }
            } else {
                touching = true;
                if (Survivor.PathLevel(run, "retaliate") > 0) remember(run, enemy);
                const damage = enemy.damage * defense.armor * stepSeconds;
                const deflected = damage * defense.deflect;
                incoming = incoming + damage - deflected;
                if (defense.shieldReflect > 0) { attackers[attackers.length] = enemy; dealt[dealt.length] = damage - deflected; }
                if (deflected > 0) strikeBack(run, enemy, deflected * defense.reflect, defense, "deflect");
                if (defense.thorns > 0 && enemy.hp > 0) {
                    strikeBack(run, enemy, defense.thorns * stepSeconds, defense, "thorns");
                }
            }
        }
        if (enemy.hp > 0) kept[kept.length] = enemy;
    }
    run.enemies = kept;
    if (run.invulnerable > 0) incoming = 0;
    if (incoming > 0 && run.hp < Survivor.LASTSTAND_HEALTH * run.maxHp) incoming = incoming * defense.laststandTaken;
    // the barrier takes the hit first, then the overgrowth shield, then health; the barrier refills after a pause
    // (bulwark: the hit that breaks a full shield is blocked whole; retribution: a share of what it absorbs goes back)
    let broke = false;
    if (incoming > 0) {
        const absorbed = Math.min(run.shield, incoming);
        let rest = incoming - absorbed;
        if (absorbed > 0 && absorbed === run.shield && defense.shield > 0) {
            emit(run, { kind: "shieldbreak" });
            broke = true;
            if (run.shieldWhole && rest > 0) {
                rest = 0;
                emit(run, { kind: "shieldblock" });
            }
            run.shieldWhole = undefined;
        }
        run.shield = run.shield - absorbed;
        const green = Math.min(run.overgrowth, rest);
        run.overgrowth = run.overgrowth - green;
        run.hp = run.hp - (rest - green);
        if (broke && defense.shieldBreakPause > defense.shieldPause) {
            run.shieldPause = defense.shieldBreakPause;
            run.shieldLong = true;
        } else if (run.shieldLong) {
            run.shieldPause = Math.max(run.shieldPause, defense.shieldPause);
        } else {
            run.shieldPause = defense.shieldPause;
        }
        if (defense.revenge > 0) run.revengeCharge = Math.min(defense.revengeThreshold, run.revengeCharge + incoming);
        if (absorbed > 0 && defense.shieldReflect > 0) reflectShield(run, attackers, dealt, absorbed, defense);
    } else {
        run.shieldPause = Math.max(0, run.shieldPause - stepSeconds);
        if (run.shieldPause === 0) {
            run.shieldLong = undefined;
            const full = run.shield >= defense.shield;
            run.shield = Math.min(defense.shield, run.shield + defense.shieldRefill * stepSeconds);
            if (defense.bulwark && !full && run.shield >= defense.shield) {
                run.shieldWhole = true;
                emit(run, { kind: "shieldfull" });
            }
        }
    }
    // blasts after the monster loop: what they kill is counted once and leaves the list next step
    if (broke && defense.retribution > 0) {
        blast(run, 0, 0, Survivor.RETRIBUTION_RADIUS * area(run), defense.retribution, "retribution");
    }
    run.revengeCooldown = Math.max(0, run.revengeCooldown - stepSeconds);
    if (defense.revenge > 0 && run.revengeCharge >= defense.revengeThreshold && run.revengeCooldown === 0) {
        run.revengeCharge = 0;
        run.revengeCooldown = Survivor.REVENGE_COOLDOWN;
        const element = run.elements.revenge;
        const radius = Survivor.REVENGE_RADIUS * area(run) * (element === "earth" ? Survivor.ELEMENT_EFFECTS.earth!.revenge : 1);
        let strength = defense.revenge;
        if (Survivor.PathLevel(run, "wrath") > 0) {   // the longer since the last strike, the harder
            strength = strength * Math.min(Survivor.WRATH_MAXIMUM, 1 + Survivor.WRATH_GROWTH * (run.time - (run.revengeAt ?? 0)));
        }
        run.revengeAt = run.time;
        if (Survivor.PathLevel(run, "retaliate") > 0) {
            retaliate(run, strength);
        } else {
            blast(run, 0, 0, radius, strength, "revenge", "revenge");
        }
        if (element === "storm" && Survivor.PathLevel(run, "retaliate") <= 0) {   // chains to the nearest monsters outside the shockwave
            let chained = 0;
            for (const enemy of nearest(run)) {
                if (chained >= Survivor.ARC_REVENGE) break;
                if (distance(enemy) - enemy.radius > radius) {
                    chained = chained + 1;
                    const x = enemy.x, y = enemy.y;
                    hurtEnemy(run, enemy, strength * Survivor.ELEMENT_EFFECTS.storm!.revenge);
                    emit(run, { kind: "zap", points: [[0, 0], [x, y]], element: "storm" });
                }
            }
        }
    }
    return touching;
}

// The units the tower left in the arena, one step: volcanoes spit fireballs, the ring's bolts circle the tower, the
// knockout blocks sweep their circle once. A unit never makes a unit; what its own shots kill counts nothing.
function moveUnits(run: Run, stepSeconds: number): void {
    if (run.units === undefined || run.units.length === 0) return;
    const reach = area(run);
    let rings = 0;
    for (const unit of run.units) if (unit.kind === "ringbolt") rings = rings + 1;
    run.ringPhase = (run.ringPhase ?? 0) + 2 * Math.PI / Survivor.RING_LAP * stepSeconds;
    const kept: Unit[] = [];
    let ring = 0;
    for (const unit of run.units) {
        let alive = true;
        if (unit.kind === "volcano") {
            unit.timer = unit.timer - stepSeconds;
            if (unit.timer <= 1e-9) {
                unit.timer = unit.timer + Survivor.VOLCANO_EVERY;
                unit.angle = unit.angle - Survivor.VOLCANO_TURN;
                const life = Survivor.VOLCANO_RANGE / Survivor.VOLCANO_SPEED;
                run.projectiles[run.projectiles.length] = { weapon: "bolt", x: unit.x, y: unit.y,
                    vx: Math.cos(unit.angle) * Survivor.VOLCANO_SPEED, vy: Math.sin(unit.angle) * Survivor.VOLCANO_SPEED,
                    life: life, maxLife: life, damage: unit.damage, radius: 6, pierce: 0, hits: {}, followup: true,
                    look: "fireball" };
            }
            unit.life = unit.life - stepSeconds;
            alive = unit.life > 1e-9;
        } else if (unit.kind === "ringbolt") {
            ring = ring + 1;
            unit.angle = run.ringPhase + 2 * Math.PI * (ring - 1) / rings;
            unit.x = Math.cos(unit.angle) * Survivor.RING_RADIUS * reach;
            unit.y = Math.sin(unit.angle) * Survivor.RING_RADIUS * reach;
            for (const enemy of run.enemies) {
                if (enemy.hp > 0 && unit.hits[enemy.id] !== true && Areas.Circle(enemy, unit.x, unit.y, unit.radius)) {
                    unit.hits[enemy.id] = true;
                    applyHit(run, enemy, unit.damage, { source: "bolt", dx: -unit.y, dy: unit.x });
                    unit.left = unit.left - 1;
                    if (unit.left < 0) { alive = false; break; }
                }
            }
        } else {   // block: sweeps from its angle a full circle in KNOCKOUT_LAP
            const sweep = 2 * Math.PI / Survivor.KNOCKOUT_LAP * Math.min(stepSeconds, unit.life);
            for (const enemy of run.enemies) {
                if (enemy.hp > 0 && unit.hits[enemy.id] !== true && distance(enemy) - enemy.radius <= unit.radius) {
                    const behind = mod(Math.atan2(enemy.y, enemy.x) - unit.angle, 2 * Math.PI);   // non-negative
                    if (behind <= sweep) {
                        unit.hits[enemy.id] = true;
                        applyHit(run, enemy, unit.damage, { source: "cleave" });
                        if (enemy.hp > 0) Motion.Apply("knockout", enemy);   // guarded: the blocks cannot hold the pack
                    }
                }
            }
            unit.angle = unit.angle + sweep;
            unit.x = Math.cos(unit.angle) * unit.radius;
            unit.y = Math.sin(unit.angle) * unit.radius;
            unit.life = unit.life - stepSeconds;
            alive = unit.life > 1e-9;
        }
        if (alive) kept[kept.length] = unit;
    }
    run.units = kept;
}

// Paths that work every step instead of casting: the endless 8 of cleave, the zero disc of the nova, the tesla field
// of chain lightning, the beams of arcane missiles. Each hits like thorns (small ticks at a steady rate).
function pathAuras(run: Run, stepSeconds: number): void {
    const volley = run.items.volley ?? 0;
    if (Survivor.PathLevel(run, "infinite") > 0) {
        const stats = Survivor.WeaponStats(run, "cleave")!;
        const lobe = stats.radius! * Survivor.INFINITE_LOBE, width = Survivor.INFINITE_WIDTH * area(run);
        const blade = run.blade ?? { lobe: lobe, width: width, phase: 0 };
        blade.lobe = lobe;
        blade.width = width;
        blade.phase = blade.phase + 2 * Math.PI / Survivor.INFINITE_LAP * stepSeconds;
        run.blade = blade;
        const points = Areas.Eight(lobe);
        const rate = Survivor.INFINITE_SHARE * stats.damage / stats.cooldown;
        for (const enemy of run.enemies) {
            if (enemy.hp > 0 && Areas.Band(enemy, points, width)) {
                applyHit(run, enemy, rate * stepSeconds, { source: "cleave", rate: rate, as: "thorns" });
                if (enemy.hp > 0 && run.time >= (enemy.pushAt ?? 0)) {
                    enemy.pushAt = run.time + Survivor.INFINITE_PUSH_EVERY;
                    Motion.Apply("infinite", enemy);
                }
            }
        }
    }
    if (Survivor.PathLevel(run, "zero") > 0) {
        const stats = Survivor.WeaponStats(run, "nova")!;
        let disc = undefined;
        for (const field of run.fields ?? []) if (field.key === "zero") disc = field;
        if (disc === undefined) disc = Motion.Open(run, "zero", 0, 0, stats.radius);
        disc.radius = stats.radius!;
        const [left, ticked] = Areas.Pulse(run.zeroTick, stepSeconds, Survivor.ZERO_TICK);
        run.zeroTick = left;
        if (ticked) {
            const rate = Survivor.ZERO_SHARE * stats.damage / stats.cooldown;
            for (const enemy of run.enemies) {
                if (enemy.hp > 0 && distance(enemy) - enemy.radius <= stats.radius!) {
                    applyHit(run, enemy, rate * Survivor.ZERO_TICK, { source: "nova", rate: rate, as: "thorns" });
                }
            }
        }
    }
    if (Survivor.PathLevel(run, "tesla") > 0) {
        const stats = Survivor.WeaponStats(run, "lightning")!;
        const period = Survivor.TESLA_TICK * haste(run);
        const [left, ticked] = Areas.Pulse(run.teslaTick, stepSeconds, period);
        run.teslaTick = left;
        if (ticked) {
            const rate = Survivor.TESLA_SHARE * stats.damage;
            const seen: { [id: number]: boolean | undefined } = {};
            const points: number[][] = [];
            const hit: Enemy[] = [];
            for (const start of nearest(run)) {
                if (start.hp > 0 && seen[start.id] !== true
                    && distance(start) - start.radius <= Survivor.TOWER_RADIUS + Survivor.TESLA_FIELD * area(run)) {
                    const [reached, links] = Chain.Walk(run, start, { range: Survivor.TESLA_JUMP * area(run),
                        fanout: 1 + volley, depth: Survivor.TESLA_DEPTH, seen: seen });
                    points[points.length] = [0, 0, start.x, start.y];
                    for (const link of links) points[points.length] = [link[0].x, link[0].y, link[1].x, link[1].y];
                    for (const enemy of reached) hit[hit.length] = enemy;
                }
            }
            for (const enemy of hit) applyHit(run, enemy, rate * period, { source: "lightning", rate: rate, as: "thorns" });
            if (points.length > 0) emit(run, { kind: "tesla", points: points });
        }
    }
    if (Survivor.PathLevel(run, "beam") > 0) {
        const stats = Survivor.WeaponStats(run, "arcane")!;
        const [aimLeft, retarget] = Areas.Pulse(run.beamAim, stepSeconds, Survivor.BEAM_RETARGET);
        run.beamAim = aimLeft;
        let beams = run.beams ?? [];
        let lost = false;
        for (const beam of beams) {
            const enemy = Target.ByID(run, beam.target);
            if (enemy === undefined) lost = true; else { beam.x = enemy.x; beam.y = enemy.y; }
        }
        if (retarget || lost) {
            beams = [];
            const farthest = Target.Farthest(run);
            for (let index = 1; index <= Math.min(1 + volley, farthest.length); index++) {
                const enemy = farthest[index - 1];
                beams[beams.length] = { target: enemy.id, x: enemy.x, y: enemy.y };
            }
        }
        run.beams = beams;
        const period = Survivor.BEAM_TICK * haste(run);
        const [left, ticked] = Areas.Pulse(run.beamTick, stepSeconds, period);
        run.beamTick = left;
        if (ticked && beams.length > 0) {
            const rate = Survivor.BEAM_SHARE * (stats.count ?? 1) * stats.damage / stats.cooldown;
            const width = Survivor.BEAM_WIDTH * area(run);
            for (const enemy of run.enemies) {
                let touched = false;
                for (const beam of beams) if (Areas.Segment(enemy, 0, 0, beam.x, beam.y, width)) touched = true;
                if (enemy.hp > 0 && touched) applyHit(run, enemy, rate * period, { source: "arcane", rate: rate, as: "thorns" });
            }
        }
    }
}

function step(run: Run, stepSeconds: number): void {
    run.time = run.time + stepSeconds;
    run.invulnerable = Math.max(0, run.invulnerable - stepSeconds);
    if ((run.undyingReady ?? 0) > 0 && run.undyingReady! < Infinity) {   // eternal: undying recharges
        run.undyingReady = Math.max(0, run.undyingReady! - stepSeconds);
    }
    // spawning
    run.spawnTimer = run.spawnTimer - stepSeconds;
    while (run.spawnTimer <= 0) {
        run.backlog = Math.min(Survivor.MAXIMUM_BACKLOG, run.backlog + 1);
        const [interval] = Survivor.Difficulty(run.time);
        run.spawnTimer = run.spawnTimer + interval;
    }
    while (run.backlog > 0 && run.enemies.length < Survivor.MAXIMUM_ENEMIES) {
        run.backlog = run.backlog - 1;
        spawn(run);
    }
    run.maxAlive = Math.max(run.maxAlive, run.enemies.length);
    fire(run, stepSeconds);
    moveProjectiles(run, stepSeconds);
    burnGround(run, stepSeconds);
    voidCores(run, stepSeconds);
    moveImps(run, stepSeconds);
    starfallMarks(run, stepSeconds);
    moveUnits(run, stepSeconds);
    pathAuras(run, stepSeconds);
    const wasHp = run.hp;
    Motion.Age(run, stepSeconds);
    if (moveEnemies(run, stepSeconds) && Math.floor(wasHp / 5) !== Math.floor(run.hp / 5)) emit(run, { kind: "hurt" });
    if ((run.items.regen ?? 0) > 0) heal(run, 0.8 * run.items.regen! * stepSeconds);
    // undying: the fallen tower rises again (once per run, with eternal again after a recharge), takes no damage for a
    // moment and fills the overgrowth shield; phoenix bursts around it and pushes the monsters back
    if (run.hp <= 0 && (run.undyingReady ?? 0) <= 0 && (run.items.undying ?? 0) > 0) {
        const defense = Survivor.DefenseStats(run);
        run.undyingReady = defense.eternal > 0 ? defense.eternal : Infinity;
        run.hp = run.maxHp * defense.undying;
        run.invulnerable = defense.undyingSafe;
        if (defense.overgrowth > 0) run.overgrowth = defense.overgrowth;
        emit(run, { kind: "revive" });
        run.zones = [];   // the burning ground goes out
        Motion.Clear(run);   // and every field closes
        run.imps = [];
        Units.Clear(run);   // the units go
        Status.Undying(run.enemies);   // and the stuck stars, the ice and the bleeding end
        if (defense.phoenix > 0) {
            const radius = Survivor.PHOENIX_RADIUS * area(run);
            blast(run, 0, 0, radius, defense.phoenix, "phoenix");
            for (const enemy of run.enemies) {
                if (enemy.hp > 0 && distance(enemy) - enemy.radius <= radius) Motion.Apply("phoenix", enemy);
            }
        }
    }
    // levels
    while (run.xp >= run.xpNext) {
        run.xp = run.xp - run.xpNext;
        run.level = run.level + 1;
        run.xpNext = experienceFor(run.level);
        refreshHealth(run);   // vitality grows with the tower level
        const prompt = Survivor.PromptKind(run.level);
        if (prompt === "element") run.elementDue = run.elementDue + 1;
        else if (prompt === "path") run.pathDue = run.pathDue + 1;
        if (run.choices !== undefined) run.pendingLevels = run.pendingLevels + 1; else run.choices = Survivor.Offer(run);
        emit(run, { kind: "levelup" });
    }
    openPrompt(run);
    // a new whole percent raises the payout (the addon also raises its pending mark: a reload pays what was reached);
    // every whole minute up to the cap is a milestone, the cap itself one more
    const pct = Survivor.PercentAt(run.time);
    if (pct > (run.reachedPercent ?? 0)) {
        run.reachedPercent = pct;
        if (Survivor.OnPercent !== undefined) Survivor.OnPercent(run, pct);
    }
    const lastMinute = Survivor.MAXIMUM_SECONDS / Survivor.MILESTONE_SECONDS;
    const minute = Math.min(lastMinute, Math.floor(run.time / Survivor.MILESTONE_SECONDS + 1e-9));
    if (minute > (run.minutesReached ?? 0)) {
        run.minutesReached = minute;
        const reached = Survivor.PercentAt(minute * Survivor.MILESTONE_SECONDS);
        emit(run, { kind: minute === lastMinute ? "capped" : "milestone", pct: reached });
    }
    // the end
    if (run.hp <= 0) {
        run.hp = 0;
        run.finished = "lost";
        Motion.Clear(run);
        run.imps = [];
        Units.Clear(run);
        emit(run, { kind: "lost" });
    }
}

// Advances the run by `elapsedSeconds` of real time in fixed steps. Nothing moves while a choice waits or after the end.
Survivor.Advance = (run, elapsedSeconds) => {
    run.accumulator = Math.min(run.accumulator + Math.max(0, elapsedSeconds ?? 0), 0.25);   // a hitch skips, not races
    while (run.accumulator >= Survivor.STEP && run.choices === undefined && run.finished === undefined) {
        run.accumulator = run.accumulator - Survivor.STEP;
        step(run, Survivor.STEP);
    }
    if (run.choices !== undefined || run.finished !== undefined) run.accumulator = 0;
};

// Takes (and clears) what happened since the last call.
Survivor.TakeEvents = (run) => {
    const events = run.events;
    run.events = [];
    return events;
};

Survivor.Motion = Motion;
// the shared building blocks, for the offline tests
Survivor.Blocks = { Status: Status, Areas: Areas, Chain: Chain, Target: Target, Units: Units };

export { Survivor };
