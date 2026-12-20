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
    chill?: number;
    zapAt?: number;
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
}

export interface Choice {
    key: string;
    level: number;
    pick?: "element" | "target";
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
    overgrowth: number;
    revengeCharge: number;
    revengeCooldown: number;
    invulnerable: number;
    elements: { [key: string]: string | undefined };
    elementDue: number;
    elementBank: number;
    elementPrompt?: { offer: string[]; element?: string };
    undyingReady?: number;
    reachedPercent?: number;
    minutesReached?: number;
    bombed?: boolean;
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
    excludes?: string[];
}

export interface WeaponStats {
    damage: number;
    cooldown: number;
    count?: number;
    shots?: number;
    pierce?: number;
    splash?: number;
    radius?: number;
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
    RETRIBUTION_RADIUS: number;
    REVENGE_THRESHOLD: number;
    REVENGE_RADIUS: number;
    REVENGE_COOLDOWN: number;
    LASTSTAND_HEALTH: number;
    UNDYING_SECONDS: number[];
    UNDYING_HEALTH: number[];
    VITALITY_HP: number;
    VITALITY_GROWTH: number;
    HEARTWOOD_SHARE: number;
    BRAMBLE_STEP: number;
    BRAMBLE_ROOT: number;
    PHOENIX_RADIUS: number;
    PHOENIX_PUSH: number;
    ETERNAL_SECONDS: number[];
    NOVA_SLOW_SECONDS: number;
    NOVA_SLOW_FACTOR: number;
    CLEAVE_KNOCKBACK: number;
    ELEMENT_FIRST: number;
    ELEMENT_EVERY: number;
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
    DefenseStats: (this: void, run: Run) => DefenseStats;
    WeaponStats: (this: void, run: Run, key: string) => WeaponStats | undefined;
    ElementTargetType: (this: void, key: string) => string;
    ElementDue: (this: void, level: number) => boolean;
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
