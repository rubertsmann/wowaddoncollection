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
export interface Force {
    kind: string;
    pixels?: number;
    speed?: number;
    radius?: number;
    seconds?: number;
    factor?: number;
    timer?: string;
    once?: boolean;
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
        Apply: (this: void, key: string, enemy: Enemy, scale?: number) => void;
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
    DefenseStats: (this: void, run: Run) => DefenseStats;
    WeaponStats: (this: void, run: Run, key: string) => WeaponStats | undefined;
    ElementTargetType: (this: void, key: string) => string;
    PromptKind: (this: void, level: number) => string | undefined;
    PathLevel: (this: void, run: Run, path: string) => number;
    PathAbilities: (this: void, run: Run) => string[];
    PathBack: (this: void, run: Run) => boolean;
    NewRun: (this: void, name: string, stake: number, randomFunction: (this: void) => number) => Run;
    Frenzy: (this: void, time: number) => number;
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
