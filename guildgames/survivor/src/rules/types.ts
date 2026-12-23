// The shapes of a Survivor run and of the module table (the API the addon and the web call).

export interface Enemy {
    id: number;
    kind: string;
    x: number;
    y: number;
    hp: number;
    maxHp: number;
    radius: number;
    speed: number;
    damage: number;
    slow: number;
    flash: number;
    poison?: number;
    poisonDps?: number;
    burn?: number;
    burnDps?: number;
    root?: number;
    rooted?: boolean;
    steady?: number;    // share of forces it takes (late monsters, Survivor.Steadiness)
    jumped?: boolean;   // its poison came from a dead monster: it never jumps again
    spark?: number;     // seconds until the next retribution spark to it is drawn
    chill?: number;
    vx?: number;            // slide velocity from knockback, px/s (rules/motion.ts)
    vy?: number;
    zapAt?: number;
    groundAt?: number;
    star?: number;          // prickly: seconds left of the star stuck in it
    starDps?: number;       // prickly: damage per second the star pricks its neighbours with
    starAt?: number;        // prickly: run time of the next drawn prick spark from it
    mark?: number;          // highlight: seconds left of the mark
    markBonus?: number;     // highlight: share of extra damage taken while marked
    bleed?: number;         // needle: seconds left of the bleed (every new stack refreshes it)
    bleedDps?: number;      // needle: damage per second of one stack
    bleedStacks?: number;
    scorch?: number;        // smite - scorch: seconds left (until death)
    scorchDps?: number;
    iced?: number;          // frost nova - iced: seconds left; projectile hits shove it, slides glide further
    guards?: { [key: string]: number | undefined };   // force presets it cannot take yet: seconds left
    stun?: number;          // seconds of the stun hold (rules/motion.ts)
    friction?: number;      // friction of the running slide, when not FRICTION (the preset that kicked it last)
    stopX?: number;         // a pull towards a point ends there (rules/motion.ts "toward")
    stopY?: number;
    gradient?: number;      // share of speed a gradient field leaves it this step
    caught?: number;        // id of the vortex field swirling it
    thrown?: boolean;       // its slide comes from a vortex throw: no vortex catches it until it stops
    pushAt?: number;        // run time of the next small push the infinite band may give it
}

// One hit of an ability on a monster (applyHit): whose it is and how its element applies.
//   source: the ability whose element the hit carries (undefined: none)
//   rate: damage per second of a thorn-like tick (the element's thorns line is sized from it)
//   as: the element line to use when it is not the source's own ("thorns" for thorn-like ticks)
//   dx, dy: the direction the hit came along (a projectile's flight)
//   followup: a hit that came out of another hit or a unit: it never spawns anything (no volcano count, no imp)
//   size: the damage the element is sized from when it is not the damage dealt (a banish kill)
export interface Hit {
    source?: string;
    rate?: number;
    as?: string;
    dx?: number;
    dy?: number;
    followup?: boolean;
    size?: number;
}

// A row of Survivor.STATUSES: a status on a monster, kept in the monster's own fields.
//   time / power / stacks: the field names of the seconds left, the strength and the stack count
//   rule: strongest (the stronger power and the longer time win), replace (both set), refresh (time only, the longer
//     wins), stack (one more stack, the time starts again for all)
//   undying: cleared when the tower rises again
export interface StatusRow {
    time: string;
    power?: string;
    stacks?: string;
    rule: string;
    undying?: boolean;
}

// A friendly unit (rules/units.ts): moves by itself and hits monsters by its contact rule.
export interface Unit {
    id: number;
    kind: string;      // "volcano", "ringbolt", "block"
    x: number;
    y: number;
    angle: number;     // orbit: angle around the tower now; volcano: direction of the next fireball
    radius: number;    // orbit: distance from the tower
    damage: number;
    life: number;      // seconds left
    timer: number;     // seconds to its next action (volcano: next fireball)
    hits: { [enemy: number]: boolean | undefined };
    left: number;      // ring bolt: hits left before it is gone
    slot?: number;     // ring bolt: its place in the ring
    swept?: number;    // block: radians swept so far (one full circle, then gone)
}

export interface Projectile {
    weapon: string;
    x: number;
    y: number;
    vx: number;
    vy: number;
    life: number;
    maxLife: number;
    damage: number;
    radius: number;
    pierce: number;
    hits: { [id: number]: boolean | undefined };
    splash?: number;
    slow?: number;
    homing?: number;
    boomerang?: number;
    snake?: { angle: number; travelled: number; segment: number; trail: number };   // a flamesnake: wavy path, no explosion
    followup?: boolean;   // its hits spawn nothing (a volcano's fireball)
    look?: string;        // what the hosts draw when it is not the weapon's own picture ("bone", "dog", "needle", ...)
    bleed?: number;       // needle: bleed damage per second per stack it adds
    delay?: number;       // seconds before it starts to fly (the dog behind its bone)
    harmless?: boolean;   // touches nothing (the bone)
    stun?: boolean;       // big knife: stuns what it hits
    glacier?: number;     // ice lance - glacier: damage of the ice block it forms at its first hit
    bite?: number;        // ice lance - bite: damage to each monster of the chain from its hit
    biteCap?: number;
    wind?: boolean;       // knives - wind: a hit opens a whirlwind
    knock?: string;       // a FORCES impulse each hit puts on the monster
    bounce?: { target?: number; hops: number; chain: number[]; back: boolean };   // axe - bouncy
}

// Burning ground (fireball paths): hurts monsters inside at most every GROUND_TICK; never spawns anything.
export interface Zone {
    weapon: string;
    kind: string;   // "napalm" or "trail"
    x: number;
    y: number;
    radius: number;
    damage: number;
    life: number;
    maxLife: number;
}

// An open field (rules/motion.ts): a preset of Survivor.FORCES placed at a point.
export interface Field {
    id: number;
    key: string;      // its FORCES preset
    kind: string;
    x: number;
    y: number;
    radius: number;
    life: number;     // seconds left
    seconds: number;
    hits: { [enemy: number]: boolean };   // ring: monsters already kicked
    damage?: number;  // a field that hurts (the skill's, never read by Motion): damage per tick in `core` px
    core?: number;
    tickIn?: number;  // seconds to its next tick
}

// A beam of arcane missiles - beam: from the tower to its target, chosen again every BEAM_RETARGET.
export interface Beam {
    target: number;   // monster id
    x: number;        // the far end now
    y: number;
}

// A shadow bolt imp: runs to the nearest monster and blows up on contact.
export interface Imp {
    id: number;
    x: number;
    y: number;
    damage: number;
    radius: number;   // blast
    life: number;     // seconds left without a monster to run to
}

export interface SurvivorEvent {
    kind: string;
    weapon?: string;
    element?: string;
    points?: number[][];
    pct?: number;
    x?: number;
    y?: number;
    radius?: number;
    enemy?: string;
    path?: string;
    field?: string;   // "field" / "fieldend": the FORCES preset
}

export interface Choice {
    key: string;
    level: number;
    pick?: "element" | "target" | "pathAbility" | "path";
    element?: string;
}

export type Levels = { [key: string]: number | undefined };

export interface Run {
    name: string;
    stake: number;
    random: (this: void) => number;
    time: number;
    hp: number;
    maxHp: number;
    level: number;
    xp: number;
    xpNext: number;
    kills: number;
    items: Levels;
    cooldowns: { [key: string]: number | undefined };
    spirals: { [key: string]: number | undefined };
    enemies: Enemy[];
    projectiles: Projectile[];
    zones: Zone[];
    fields?: Field[];
    imps?: Imp[];
    units?: Unit[];
    nextUnitID?: number;
    volcanoKills?: number;   // fire bolt kills toward the next volcano
    ringPhase?: number;      // fire bolt - ring: angle of slot 1
    beams?: Beam[];
    beamTick?: number;       // seconds to the next beam tick
    beamAim?: number;        // seconds to the next choice of beam targets
    teslaTick?: number;
    zeroTick?: number;
    blade?: { lobe: number; width: number; phase: number };   // cleave - infinite: the 8 now
    revengeAt?: number;      // run time of the last revenge strike (wrath)
    attackers?: number[];    // ids of the last distinct monsters that hit the tower, newest first (retaliate)
    nextImpID?: number;
    voidKills?: number;   // shadow bolt kills toward the next black hole
    nextFieldID?: number;
    spawnTimer: number;
    nextID: number;
    backlog: number;
    maxAlive: number;
    choices: Choice[] | undefined;
    pendingLevels: number;
    finished: string | undefined;
    events: SurvivorEvent[];
    accumulator: number;
    shield: number;
    shieldPause: number;
    shieldLong?: boolean;    // retribution: the wait after a break is running (a hit never shortens it)
    shieldWhole?: boolean;   // bulwark: the shield is full and will block the hit that breaks it whole
    overgrowth: number;
    revengeCharge: number;
    revengeCooldown: number;
    invulnerable: number;
    elements: { [key: string]: string | undefined };
    elementDue: number;
    elementBank: number;
    elementPrompt?: { offer: string[]; element?: string };
    paths: { [key: string]: string | undefined };
    pathDue: number;
    pathPrompt?: { abilities: string[]; ability?: string };
    undyingReady?: number;
    reachedPercent?: number;
    minutesReached?: number;
    bombed?: boolean;
}

// A preset of Survivor.FORCES: what an ability does to a monster's movement (rules/motion.ts applies it).
//   impulse: moves the monster `pixels` away from the tower (towards it when negative)
//   hold: no walking for `seconds` (a root), counted in the monster's `timer` field; `once`: once per monster and run
//   slow: `factor` of its walking speed for `seconds`, counted in `timer`; the strongest running slow wins
//   pull / push: a field of `radius` px for `seconds` that moves every monster inside `speed` px/s towards its centre
//     (never past it) or away from it
//   ring: a field whose edge runs out to `radius` px over `seconds` and kicks each monster it passes `pixels` away once
//   toward: an impulse towards a point that stops there (Motion.Toward)
//   wall: a field walkers do not enter (monsters inside when it opened walk out); it shrinks as it runs out
//   vortex: a field that swirls the monsters it catches around its centre and pulls them in, then throws each one
//     `throw` px along the swirl when it closes
//   gradient: a field around its centre that slows walkers from `edge` at its edge to SLOW_FLOOR at the centre
export interface Force {
    kind: string;
    pixels?: number;
    speed?: number;
    radius?: number;
    seconds?: number;
    factor?: number;
    timer?: string;
    once?: boolean;
    guard?: number;      // seconds after it takes the preset that a monster cannot take it again
    friction?: number;   // impulse / toward: friction of the slide it starts, instead of FRICTION
    cap?: number;        // fields: at most this many of the preset open, a new one closes the oldest
    throw?: number;      // vortex: pixels of the throw when it closes
    spin?: number;       // vortex: radians per second of the swirl
    edge?: number;       // gradient: share of speed kept at its edge (SLOW_FLOOR at the tower)
}

export interface EnemyKind {
    key: string;
    hp: number;
    speed: number;
    damage: number;
    radius: number;
    xp: number;
    from: number;
    weight: number;
    icon: string;
    color: number[];
}

export interface Item {
    key: string;
    kind: string;
    maximum: number;
    icon: string;
    color: number[];
    requires?: string[];
    paths?: string[];
}

// a split path of an ability: once taken (path menu), the ability plays differently for the rest of the run
export interface Path {
    key: string;
    of: string;
}

export interface WeaponStats {
    damage: number;
    cooldown: number;
    count?: number;
    shots?: number;
    pierce?: number;
    splash?: number;
    radius?: number;
    prick?: number;     // starfall - prickly: damage per second of the stuck star
    mark?: number;      // starfall - highlight: share of extra damage a marked monster takes
    bleed?: number;     // arrows - needle: bleed per second per stack
    plain?: number;     // the hit before the path changed it
}

export interface RangedWeapon {
    fire: "projectile" | "chain" | "strike";
    aim?: "nearest" | "spread" | "spiral";
    speed?: number;
    life?: number;
    radius?: number;
    size?: number;
    spread?: number;
    step?: number;
    homing?: number;
    slow?: number;
    boomerang?: number;
    jump?: number;
    stats: (this: void, level: number) => WeaponStats;
}

export interface DefenseStats {
    armor: number;
    deflect: number;
    reflect: number;
    thorns: number;
    shield: number;
    shieldPause: number;
    shieldRefill: number;
    shieldBreakPause: number;
    bulwark: boolean;
    shieldReflect: number;
    leech: number;
    venom: number;
    bramble: number;
    root: number;
    siphon: number;
    retribution: number;
    overgrowth: number;
    revenge: number;
    revengeThreshold: number;
    laststandTaken: number;
    laststandHealing: number;
    frostRadius: number;
    frostSlow: number;
    undying: number;
    undyingSafe: number;
    phoenix: number;
    eternal: number;
}

export interface Element {
    key: string;
    icon: string;
    color: number[];
    natives: { [key: string]: boolean | undefined };
}

export type ElementEffects = { attack: number; thorns: number; deflect: number; revenge: number };

export interface SurvivorModule {
    STEP: number;
    HALF_WIDTH: number;
    HALF_HEIGHT: number;
    TOWER_RADIUS: number;
    BASE_HP: number;
    MAXIMUM_ENEMIES: number;
    MAXIMUM_BACKLOG: number;
    MILESTONE_SECONDS: number;
    PAYOUT_FROM: number;
    PAYOUT_FIRST: number;
    PAYOUT_STEP: number;
    MAXIMUM_PERCENT: number;
    MAXIMUM_SECONDS: number;
    ENEMIES: EnemyKind[];
    ENEMY_BY_KEY: { [key: string]: EnemyKind };
    ITEMS: Item[];
    MAXIMUM: { [kind: string]: number };
    GROUPS: string[];
    GROUP_ICONS: { [kind: string]: string };
    OFFER_SIZE: number;
    HEAL_AMOUNT: number;
    ITEM_BY_KEY: { [key: string]: Item };
    ICONS: string[];
    WEAPON_KEYS: string[];
    HEAL: Item;
    TOWER_ICON: string;
    RANGED: { [key: string]: RangedWeapon | undefined };
    BARRIER_PAUSE: number;
    BARRIER_REFILL: number;
    VENOM_SECONDS: number;
    VENOM_THORNS: number;
    VENOM_POISON: number;
    VENOM_JUMP: number;
    BRAMBLE_THORNS: number;
    BULWARK_SHIELD: number;
    BULWARK_PAUSE: number;
    BULWARK_REFILL: number;
    RETRIBUTION_REFLECT: number;
    RETRIBUTION_PAUSE: number;
    RETRIBUTION_SPARK: number;
    RETRIBUTION_RADIUS: number;
    REVENGE_THRESHOLD: number;
    REVENGE_RADIUS: number;
    REVENGE_COOLDOWN: number;
    LASTSTAND_HEALTH: number;
    UNDYING_SECONDS: number[];
    UNDYING_HEALTH: number[];
    VITALITY_HP: number;
    VITALITY_GROWTH: number;
    HEARTWOOD_HP: number;
    HEARTWOOD_GROWTH: number;
    BRAMBLE_STEP: number;
    BRAMBLE_ROOT: number;
    PHOENIX_RADIUS: number;
    PATH_DAMAGE: number;
    PHOENIX_PUSH: number;
    COLOSSUS_HEALTH: number;
    COLOSSUS_DAMAGE: number;
    PHOENIX_SHARE: number;
    ETERNAL_SECONDS: number[];
    ETERNAL_HEALTH: number;
    NAPALM_SPLASH: number;
    NAPALM_SECONDS: number;
    NAPALM_SHARE: number;
    NAPALM_PATCHES: number;
    FLAMESNAKE_SHARE: number;
    FLAMESNAKE_COOLDOWN: number;
    FLAMESNAKE_SPEED: number;
    FLAMESNAKE_SWAY: number;
    FLAMESNAKE_WAVE: number;
    FLAMESNAKE_WIDTH: number;
    FLAMESNAKE_SEGMENT: number;
    FLAMESNAKE_SEGMENTS: number;
    FLAMESNAKE_SECONDS: number;
    FLAMESNAKE_TRAIL_SHARE: number;
    GROUND_TICK: number;
    IMP_SPEED: number;
    IMP_SHARE: number;
    IMP_RADIUS: number;
    IMP_TOUCH: number;
    IMP_SECONDS: number;
    IMP_MAXIMUM: number;
    PRICKLY_HIT: number;
    PRICKLY_PRICK: number;
    PRICKLY_SECONDS: number;
    PRICKLY_REACH: number;
    HIGHLIGHT_HIT: number;
    HIGHLIGHT_MARK: number;
    HIGHLIGHT_SECONDS: number;
    VOID_KILLS: number;
    VOID_CORE: number;
    VOID_SHARE: number;
    VOID_TICK: number;
    VOID_COOLDOWN: number;
    VOID_PIERCE: number;
    RAPID_COOLDOWN: number;
    RAPID_HIT: number;
    NEEDLE_HIT: number;
    NEEDLE_BLEED: number;
    NEEDLE_SECONDS: number;
    VOLCANO_HIT: number;
    VOLCANO_KILLS: number;
    VOLCANO_SECONDS: number;
    VOLCANO_EVERY: number;
    VOLCANO_TURN: number;
    VOLCANO_RANGE: number;
    VOLCANO_SPEED: number;
    VOLCANO_SHARE: number;
    VOLCANO_MAXIMUM: number;
    RING_RADIUS: number;
    RING_COOLDOWN: number;
    RING_LAP: number;
    RING_SIZE: number;
    INFINITE_LOBE: number;
    INFINITE_WIDTH: number;
    INFINITE_SHARE: number;
    INFINITE_PUSH_EVERY: number;
    INFINITE_LAP: number;
    KNOCKOUT_BLOCKS: number;
    KNOCKOUT_SHARE: number;
    KNOCKOUT_COOLDOWN: number;
    KNOCKOUT_LAP: number;
    KNOCKOUT_PUSH: number;
    KNOCKOUT_GUARD: number;
    ZERO_EDGE: number;
    ZERO_SHARE: number;
    ZERO_TICK: number;
    ICED_SECONDS: number;
    ICED_FRICTION: number;
    ICED_GUARD: number;
    TESLA_FIELD: number;
    TESLA_TICK: number;
    TESLA_SHARE: number;
    TESLA_JUMP: number;
    TESLA_DEPTH: number;
    SURGE_COOLDOWN: number;
    SURGE_SHARE: number;
    DOG_DELAY: number;
    DOG_SIZE: number;
    BOUNCY_SHARE: number;
    BOUNCY_HOPS: number;
    BOUNCY_RANGE: number;
    BOUNCY_SPEED: number;
    WRATH_GROWTH: number;
    WRATH_MAXIMUM: number;
    RETALIATE_SHARE: number;
    RETALIATE_SPEED: number;
    RETALIATE_LIFE: number;
    RETALIATE_HOMING: number;
    RETALIATE_KEEP: number;
    BANISH_COOLDOWN: number;
    SCORCH_HIT: number;
    SCORCH_SHARE: number;
    GLACIER_HIT: number;
    GLACIER_RADIUS: number;
    GLACIER_OFFSET: number;
    GLACIER_SHARE: number;
    BITE_HIT: number;
    BITE_TOUCH: number;
    BITE_FIRST: number;
    BITE_STEP: number;
    BITE_SHARE: number;
    BIG_SHARE: number;
    BIG_COOLDOWN: number;
    BIG_SIZE: number;
    BIG_PIERCE: number;
    BIG_STUN: number;
    BIG_GUARD: number;
    WIND_HIT: number;
    WIND_MAXIMUM: number;
    WIND_GUARD: number;
    BLAST_SHARE: number;
    BLAST_RADIUS: number;
    BLAST_STEP: number;
    BEAM_SHARE: number;
    BEAM_TICK: number;
    BEAM_WIDTH: number;
    BEAM_RETARGET: number;
    STATUSES: { [key: string]: StatusRow };
    STATUS_ORDER: string[];
    PATHS: Path[];
    PATH_BY_KEY: { [key: string]: Path };
    NOVA_SLOW_SECONDS: number;
    NOVA_SLOW_FACTOR: number;
    CLEAVE_KNOCKBACK: number;
    PROMPT_FIRST: number;
    PROMPT_EVERY: number;
    PROMPT_ORDER: string[];
    ELEMENT_OFFER: number;
    ELEMENT_BANK: number;
    ELEMENT_PASSIVES: string[];
    ELEMENTS: Element[];
    ELEMENT_BY_KEY: { [key: string]: Element };
    ELEMENT_TARGET_KEYS: string[];
    ELEMENT_EFFECTS: { [element: string]: ElementEffects | undefined };
    BURN_SECONDS: number;
    THORNS_BURN_SECONDS: number;
    ARC_JUMP: number;
    THORNS_ARC_JUMP: number;
    ARC_REVENGE: number;
    QUAKE_RADIUS: number;
    QUAKE_PUSH: number;
    CHILL_FACTOR: number;
    FORCES: { [key: string]: Force };
    FORCE_RESPONSE_BASE: number;
    FORCE_RESPONSE_MIN: number;
    FORCE_RESPONSE_MAX: number;
    STEADY_FROM: number;
    STEADY_SPAN: number;
    FRICTION: number;
    SLIDE_REST: number;
    MAX_FORCE_SPEED: number;
    MAXIMUM_FIELDS: number;
    FORCE_KEYS: string[];
    SLOW_FLOOR: number;
    ARCANE_HOMING: number;
    ARCANE_REACH: number;
    FRENZY_FROM: number;
    FRENZY_GROWTH: number;
    FRENZY_GENTLE_FROM: number;
    FRENZY_GENTLE_GROWTH: number;
    EARLY_HEALTH: number[];
    EARLY_LEVELS: number;
    EARLY_RAMP: number;

    PercentAt: (this: void, time: number | undefined) => number;
    MaxHealth: (this: void, run: Run) => number;
    Motion: {
        Apply: (this: void, key: string, enemy: Enemy, scale?: number, dx?: number, dy?: number) => void;
        Toward: (this: void, key: string, enemy: Enemy, x: number, y: number) => void;
        Fence: (this: void, run: Run, enemy: Enemy) => void;
        Count: (this: void, run: Run, key: string) => number;
        Open: (this: void, run: Run, key: string, x: number, y: number, scale?: number) => Field;
        Age: (this: void, run: Run, stepSeconds: number) => void;
        Reach: (this: void, field: Field) => number;
        Fields: (this: void, run: Run, enemy: Enemy, stepSeconds: number) => void;
        Clear: (this: void, run: Run) => void;
        Tick: (this: void, enemy: Enemy, stepSeconds: number) => void;
        SpeedFactor: (this: void, enemy: Enemy, aura: number) => number;
        Walk: (this: void, enemy: Enemy, gap: number, contact: number, factor: number, stepSeconds: number) => number;
        Slide: (this: void, enemy: Enemy, stepSeconds: number) => void;
        Response: (this: void, enemy: Enemy) => number;
    };
    Blocks: {
        Status: typeof import("./status").Status;
        Areas: typeof import("./areas").Areas;
        Chain: typeof import("./chain").Chain;
        Target: typeof import("./target").Target;
        Units: typeof import("./units").Units;
    };
    DefenseStats: (this: void, run: Run) => DefenseStats;
    WeaponStats: (this: void, run: Run, key: string) => WeaponStats | undefined;
    ElementTargetType: (this: void, key: string) => string;
    PromptKind: (this: void, level: number) => string | undefined;
    PathLevel: (this: void, run: Run, path: string) => number;
    PathAbilities: (this: void, run: Run) => string[];
    PathBack: (this: void, run: Run) => boolean;
    NewRun: (this: void, name: string, stake: number, randomFunction: (this: void) => number) => Run;
    Frenzy: (this: void, time: number) => number;
    Steadiness: (this: void, time: number) => number;
    Difficulty: (this: void, time: number) => LuaMultiReturn<[number, number]>;
    HealthFactor: (this: void, run: Run) => number;
    Bomb: (this: void, run: Run) => { killed: number };
    GroupCounts: (this: void, run: Run) => { [kind: string]: number };
    Unlocked: (this: void, run: Run, item: Item) => boolean;
    Offer: (this: void, run: Run) => Choice[];
    ElementTargets: (this: void, run: Run, element?: string) => string[];
    ElementOffer: (this: void, run: Run) => string[];
    ElementBack: (this: void, run: Run) => boolean;
    Choose: (this: void, run: Run, index: number) => boolean;
    Advance: (this: void, run: Run, elapsedSeconds: number | undefined) => void;
    TakeEvents: (this: void, run: Run) => SurvivorEvent[];
    // set by the host: called when the run reaches a new whole payout percent (the addon keeps its pending mark)
    OnPercent?: (this: void, run: Run, pct: number) => void;
}
