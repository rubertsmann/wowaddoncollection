// Everything that moves a monster: its walk to the tower and every force an ability puts on it (knockback, roots,
// slows, pulling and pushing fields). The only module that writes a monster's x / y (tests/test_survivor_motion.lua
// holds the other rules files to that). An ability never moves monsters itself: it names a preset of Survivor.FORCES
// and calls Motion.Apply (one monster) or Motion.Open (a field at a point).
import { Survivor } from "./data";
import type { Enemy, Field, Force, Run } from "./types";

// the timer field on the monster that a hold or slow preset counts down
type Timer = "root" | "slow" | "chill";
function timer(enemy: Enemy, name: Timer): number { return (enemy as unknown as { [key: string]: number | undefined })[name] ?? 0; }
function setTimer(enemy: Enemy, name: Timer, seconds: number): void {
    (enemy as unknown as { [key: string]: number })[name] = seconds;
}

// How far forces move a monster: slow monsters (bears) take weaker knockback and weaker pulls, none more than a preset.
function Response(enemy: Enemy): number {
    return Math.min(Survivor.FORCE_RESPONSE_MAX, Math.max(Survivor.FORCE_RESPONSE_MIN, enemy.speed / Survivor.FORCE_RESPONSE_BASE));
}

// Kicks a monster away from the point (x, y) (towards it when `pixels` is negative): it slides about `pixels` x its
// response and slows down through FRICTION. The kick adds to a slide already running.
function knock(enemy: Enemy, x: number, y: number, pixels: number): void {
    const dx = enemy.x - x, dy = enemy.y - y;
    const away = Math.max(1, Math.sqrt(dx * dx + dy * dy));
    const keep = Math.exp(-Survivor.FRICTION * Survivor.STEP);
    // the steps of one slide sum to exactly the distance: speed x STEP x (1 + keep + keep^2 + ...)
    const speed = pixels * Response(enemy) * (1 - keep) / Survivor.STEP;
    enemy.vx = (enemy.vx ?? 0) + dx / away * speed;
    enemy.vy = (enemy.vy ?? 0) + dy / away * speed;
}

// Puts (x, y) where a monster may stand: outside the tower's contact ring, and no further out past the arena edge than
// it stood before (monsters come in from outside the arena).
function place(enemy: Enemy, x: number, y: number): void {
    if (Math.abs(x) > Survivor.HALF_WIDTH && Math.abs(x) > Math.abs(enemy.x)) {
        x = (x < 0 ? -1 : 1) * Math.max(Survivor.HALF_WIDTH, Math.abs(enemy.x));
    }
    if (Math.abs(y) > Survivor.HALF_HEIGHT && Math.abs(y) > Math.abs(enemy.y)) {
        y = (y < 0 ? -1 : 1) * Math.max(Survivor.HALF_HEIGHT, Math.abs(enemy.y));
    }
    const gap = Math.sqrt(x * x + y * y), contact = Survivor.TOWER_RADIUS + enemy.radius;
    if (gap < contact) {
        const scale = contact / Math.max(gap, 0.001);
        x = x * scale;
        y = y * scale;
    }
    enemy.x = x;
    enemy.y = y;
}

// Puts the preset `key` of Survivor.FORCES on `enemy`; `scale` multiplies its size (pixels or seconds): a level, the
// seconds an element gives, ... A hold with `once` takes each monster only once per run.
function Apply(key: string, enemy: Enemy, scale?: number): void {
    const force: Force = Survivor.FORCES[key];
    const size = scale ?? 1;
    if (force.kind === "impulse") {
        knock(enemy, 0, 0, force.pixels! * size);
    } else if (force.kind === "hold") {
        if (force.once === true) {
            if (enemy.rooted === true) return;
            enemy.rooted = true;
        }
        setTimer(enemy, force.timer as Timer, force.seconds! * size);
    } else if (force.kind === "slow") {
        const name = force.timer as Timer;
        setTimer(enemy, name, Math.max(timer(enemy, name), force.seconds! * size));
    }
}

function closeField(run: Run, field: Field): void {
    run.events[run.events.length] = { kind: "fieldend", field: field.key, x: field.x, y: field.y, radius: field.radius };
}

// Opens the field preset `key` (pull, push or ring) at (x, y) for its seconds; `scale` multiplies its radius. At most
// MAXIMUM_FIELDS at once: the oldest closes. Emits a "field" event (and "fieldend" when it closes).
function Open(run: Run, key: string, x: number, y: number, scale?: number): Field {
    const force: Force = Survivor.FORCES[key];
    const fields = run.fields ?? [];
    run.fields = fields;
    if (fields.length >= Survivor.MAXIMUM_FIELDS) {
        closeField(run, fields[0]);
        fields.splice(0, 1);
    }
    run.nextFieldID = (run.nextFieldID ?? 0) + 1;
    const field: Field = { id: run.nextFieldID, key, kind: force.kind, x, y, radius: force.radius! * (scale ?? 1),
        life: force.seconds!, seconds: force.seconds!, hits: {} };
    fields[fields.length] = field;
    run.events[run.events.length] = { kind: "field", field: key, x, y, radius: field.radius };
    return field;
}

// Ages the fields one step; an ended field closes.
function Age(run: Run, stepSeconds: number): void {
    if (run.fields === undefined || run.fields.length === 0) return;
    const kept: Field[] = [];
    for (const field of run.fields) {
        field.life = field.life - stepSeconds;
        if (field.life > 1e-9) kept[kept.length] = field; else closeField(run, field);
    }
    run.fields = kept;
}

// The radius a field reaches now: a ring's edge runs out to its radius over its seconds, the others are full at once.
function Reach(field: Field): number {
    if (field.kind !== "ring") return field.radius;
    return field.radius * Math.min(1, 1 - field.life / field.seconds);
}

// Moves a monster by every field it is in, for one step: a pull draws it towards the centre (never past it), a push
// drives it out, a ring's passing edge kicks it once. Speeds and kicks go by the monster's response.
function Fields(run: Run, enemy: Enemy, stepSeconds: number): void {
    if (run.fields === undefined || run.fields.length === 0) return;
    for (const field of run.fields) {
        const force = Survivor.FORCES[field.key];
        const dx = enemy.x - field.x, dy = enemy.y - field.y;
        const apart = Math.sqrt(dx * dx + dy * dy);
        if (apart <= Reach(field) + enemy.radius) {
            if (field.kind === "ring") {
                if (field.hits[enemy.id] !== true) {
                    field.hits[enemy.id] = true;
                    knock(enemy, field.x, field.y, force.pixels!);
                }
            } else if (apart > 0) {
                const step = force.speed! * Response(enemy) * stepSeconds;
                const along = field.kind === "pull" ? -Math.min(step, apart) : step;
                place(enemy, enemy.x + dx / apart * along, enemy.y + dy / apart * along);
            }
        }
    }
}

// Closes every field: the tower rises again, or the run is over. Slides run out by themselves.
function Clear(run: Run): void {
    for (const field of run.fields ?? []) closeField(run, field);
    run.fields = [];
}

// Counts the hold and slow timers down.
function Tick(enemy: Enemy, stepSeconds: number): void {
    enemy.slow = Math.max(0, enemy.slow - stepSeconds);
    enemy.root = Math.max(0, (enemy.root ?? 0) - stepSeconds);
    enemy.chill = Math.max(0, (enemy.chill ?? 0) - stepSeconds);
}

// The share of its speed a monster walks with: 0 while held; else the strongest running slow; inside the frost aura
// (`aura`: its share taken off) the slows multiply, but never below SLOW_FLOOR.
function SpeedFactor(enemy: Enemy, aura: number): number {
    let factor = 1;
    for (const key of Survivor.FORCE_KEYS) {
        const force = Survivor.FORCES[key];
        if ((force.kind === "hold" || force.kind === "slow") && timer(enemy, force.timer as Timer) > 0) {
            if (force.kind === "hold") return 0;
            factor = Math.min(factor, force.factor!);
        }
    }
    if (aura > 0) factor = Math.max(Survivor.SLOW_FLOOR, factor * (1 - aura));
    return factor;
}

// Walks a monster `gap` px from the tower towards it for one step at `factor` of its speed, never past `contact`.
// Returns the pixels walked.
function Walk(enemy: Enemy, gap: number, contact: number, factor: number, stepSeconds: number): number {
    const step = Math.min(enemy.speed * stepSeconds * factor, gap - contact);
    const x = enemy.x - enemy.x / gap * step, y = enemy.y - enemy.y / gap * step;
    enemy.x = x;
    enemy.y = y;
    return step;
}

// Moves a sliding monster one step and slows the slide down: placed like every force (see `place`), never faster than
// MAX_FORCE_SPEED; a slide slower than SLIDE_REST stops.
function Slide(enemy: Enemy, stepSeconds: number): void {
    let vx = enemy.vx ?? 0, vy = enemy.vy ?? 0;
    if (vx === 0 && vy === 0) return;
    const fast = Math.sqrt(vx * vx + vy * vy);
    if (fast > Survivor.MAX_FORCE_SPEED) { vx = vx / fast * Survivor.MAX_FORCE_SPEED; vy = vy / fast * Survivor.MAX_FORCE_SPEED; }
    place(enemy, enemy.x + vx * stepSeconds, enemy.y + vy * stepSeconds);
    const keep = Math.exp(-Survivor.FRICTION * stepSeconds);
    vx = vx * keep;
    vy = vy * keep;
    if (vx * vx + vy * vy < Survivor.SLIDE_REST * Survivor.SLIDE_REST) { vx = 0; vy = 0; }
    enemy.vx = vx;
    enemy.vy = vy;
}

export const Motion = { Apply, Open, Age, Reach, Fields, Clear, Tick, SpeedFactor, Walk, Slide, Response };
