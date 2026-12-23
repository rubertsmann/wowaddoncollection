// Everything that moves a monster: its walk to the tower and every force an ability puts on it (knockback, roots,
// slows, pulling and pushing fields). The only module that writes a monster's x / y (tests/test_survivor_motion.lua
// holds the other rules files to that). An ability never moves monsters itself: it names a preset of Survivor.FORCES
// and calls Motion.Apply (one monster) or Motion.Open (a field at a point).
import { Survivor } from "./data";
import type { Enemy, Field, Force, Run } from "./types";

// the timer field on the monster that a hold or slow preset counts down
type Timer = "root" | "slow" | "chill" | "stun";
function timer(enemy: Enemy, name: Timer): number { return (enemy as unknown as { [key: string]: number | undefined })[name] ?? 0; }
function setTimer(enemy: Enemy, name: Timer, seconds: number): void {
    (enemy as unknown as { [key: string]: number })[name] = seconds;
}

// How far forces move a monster: slow monsters (bears) take weaker knockback and weaker pulls, none more than a preset;
// late monsters (enemy.steady, see Survivor.Steadiness) take less again.
function Response(enemy: Enemy): number {
    const own = Math.min(Survivor.FORCE_RESPONSE_MAX, Math.max(Survivor.FORCE_RESPONSE_MIN, enemy.speed / Survivor.FORCE_RESPONSE_BASE));
    return enemy.steady !== undefined ? own * enemy.steady : own;
}

// The friction a monster's slide slows down by: its preset's (FRICTION when none), at most ICED_FRICTION while iced.
function friction(enemy: Enemy): number {
    const own = enemy.friction ?? Survivor.FRICTION;
    if ((enemy.iced ?? 0) > 0) return Math.min(own, Survivor.ICED_FRICTION);
    return own;
}

// Kicks a monster along (dx, dy) (any length; nothing when both are 0): it slides about `pixels` x its response and
// slows down through its friction (`slip`: the preset's, else FRICTION). The kick adds to a slide already running.
function push(enemy: Enemy, dx: number, dy: number, pixels: number, slip?: number): void {
    const away = Math.max(1, Math.sqrt(dx * dx + dy * dy));
    if (slip !== undefined) enemy.friction = slip;
    const keep = Math.exp(-friction(enemy) * Survivor.STEP);
    // the steps of one slide sum to exactly the distance: speed x STEP x (1 + keep + keep^2 + ...)
    const speed = pixels * Response(enemy) * (1 - keep) / Survivor.STEP;
    enemy.vx = (enemy.vx ?? 0) + dx / away * speed;
    enemy.vy = (enemy.vy ?? 0) + dy / away * speed;
}

// Kicks a monster away from the point (x, y) (towards it when `pixels` is negative); see `push`.
function knock(enemy: Enemy, x: number, y: number, pixels: number, slip?: number): void {
    push(enemy, enemy.x - x, enemy.y - y, pixels, slip);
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
// seconds an element gives, ... A hold with `once` takes each monster only once per run; a preset with a `guard` takes
// it again only `guard` seconds later. An impulse goes away from the
// tower, or along (dx, dy) when given (the flight of the projectile that hit).
function Apply(key: string, enemy: Enemy, scale?: number, dx?: number, dy?: number): void {
    const force: Force = Survivor.FORCES[key];
    const size = scale ?? 1;
    if (force.guard !== undefined) {   // a guarded preset takes a monster again only after its guard ran out
        if (enemy.guards === undefined) enemy.guards = {};
        if ((enemy.guards[key] ?? 0) > 0) return;
        enemy.guards[key] = force.guard;
    }
    if (force.kind === "impulse") {
        if (dx !== undefined && dy !== undefined) push(enemy, dx, dy, force.pixels! * size, force.friction);
        else knock(enemy, 0, 0, force.pixels! * size, force.friction);
    } else if (force.kind === "hold") {
        if (force.once === true) {
            if (enemy.rooted === true) return;
            enemy.rooted = true;
        }
        setTimer(enemy, force.timer as Timer, force.seconds! * size * (enemy.steady ?? 1));
    } else if (force.kind === "slow") {
        const name = force.timer as Timer;
        setTimer(enemy, name, Math.max(timer(enemy, name), force.seconds! * size));
    }
}

// Drags a monster to the point (x, y) with the "toward" preset `key`: it slides there and stops on the point (placed
// like every force, so never inside the tower).
function Toward(key: string, enemy: Enemy, x: number, y: number): void {
    const force: Force = Survivor.FORCES[key];
    const dx = x - enemy.x, dy = y - enemy.y;
    const apart = Math.sqrt(dx * dx + dy * dy);
    if (apart < 1) return;
    enemy.vx = 0;
    enemy.vy = 0;
    enemy.friction = force.friction;
    const keep = Math.exp(-friction(enemy) * Survivor.STEP);
    // twice the distance: the slide is still fast when it reaches the point, where it stops
    const speed = 2 * apart * (1 - keep) / Survivor.STEP;
    enemy.vx = dx / apart * speed;
    enemy.vy = dy / apart * speed;
    enemy.stopX = x;
    enemy.stopY = y;
}

function closeField(run: Run, field: Field): void {
    if (field.kind === "vortex") {
        // the swirl throws what it holds on along the swirl
        const force = Survivor.FORCES[field.key];
        for (const enemy of run.enemies) {
            if (enemy.caught === field.id) {
                enemy.caught = undefined;
                if (enemy.hp > 0) {
                    const dx = enemy.x - field.x, dy = enemy.y - field.y;
                    push(enemy, -dy, dx, force.throw!, force.friction);
                    enemy.thrown = true;
                }
            }
        }
    }
    run.events[run.events.length] = { kind: "fieldend", field: field.key, x: field.x, y: field.y, radius: field.radius };
}

// How many fields of the preset `key` are open.
function Count(run: Run, key: string): number {
    let count = 0;
    for (const field of run.fields ?? []) if (field.key === key) count = count + 1;
    return count;
}

// Closes the oldest field the test lets go; true when one closed.
function closeOldest(run: Run, fields: Field[], test: (field: Field) => boolean): boolean {
    for (let index = 0; index < fields.length; index++) {
        if (test(fields[index])) {
            closeField(run, fields[index]);
            fields.splice(index, 1);
            return true;
        }
    }
    return false;
}

// Opens the field preset `key` (pull, push or ring) at (x, y) for its seconds; `scale` multiplies its radius. At most
// MAXIMUM_FIELDS at once: the oldest closes. Emits a "field" event (and "fieldend" when it closes).
function Open(run: Run, key: string, x: number, y: number, scale?: number): Field {
    const force: Force = Survivor.FORCES[key];
    const fields = run.fields ?? [];
    run.fields = fields;
    if (force.cap !== undefined && Count(run, key) >= force.cap) closeOldest(run, fields, (field) => field.key === key);
    if (fields.length >= Survivor.MAXIMUM_FIELDS) {
        // a field that lasts the whole run (a skill's own, such as the zero disc) is never the one that closes
        closeOldest(run, fields, (field) => field.seconds !== Infinity);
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

// The radius a field reaches now: a ring's edge runs out to its radius over its seconds, a wall shrinks over its
// seconds, the others are full at once.
function Reach(field: Field): number {
    if (field.kind === "wall") return field.radius * Math.max(0, field.life / field.seconds);
    if (field.kind !== "ring") return field.radius;
    return field.radius * Math.min(1, 1 - field.life / field.seconds);
}

// Moves a monster by every field it is in, for one step: a pull draws it towards the centre (never past it), a push
// drives it out, a ring's passing edge kicks it once. Speeds and kicks go by the monster's response.
// A vortex swirls what it catches around its centre and draws it in; a gradient sets the share of speed it walks with
// this step (enemy.gradient, read by SpeedFactor). Walls are kept by Fence, after the walk.
function Fields(run: Run, enemy: Enemy, stepSeconds: number): void {
    if (enemy.gradient !== undefined) enemy.gradient = undefined;
    if (run.fields === undefined || run.fields.length === 0) return;
    for (const field of run.fields) {
        const force = Survivor.FORCES[field.key];
        const dx = enemy.x - field.x, dy = enemy.y - field.y;
        const apart = Math.sqrt(dx * dx + dy * dy);
        if (field.kind === "wall") {
            // Fence
        } else if (field.kind === "vortex") {
            const caught = enemy.caught === field.id;
            const guarded = force.guard !== undefined && (enemy.guards?.[field.key] ?? 0) > 0;
            if (caught || (enemy.caught === undefined && enemy.thrown !== true && !guarded && apart <= field.radius + enemy.radius)) {
                if (!caught && force.guard !== undefined) {
                    if (enemy.guards === undefined) enemy.guards = {};
                    enemy.guards[field.key] = force.guard;
                }
                enemy.caught = field.id;
                enemy.vx = 0;
                enemy.vy = 0;
                const angle = Math.atan2(dy, dx) + force.spin! * stepSeconds;
                const near = Math.max(0, apart - force.speed! * Response(enemy) * stepSeconds);
                place(enemy, field.x + Math.cos(angle) * near, field.y + Math.sin(angle) * near);
            }
        } else if (field.kind === "gradient") {
            const reach = Reach(field);
            if (apart <= reach) {
                const factor = Survivor.SLOW_FLOOR + (force.edge! - Survivor.SLOW_FLOOR) * apart / Math.max(1, reach);
                enemy.gradient = Math.min(enemy.gradient ?? 1, factor);
            }
        } else if (apart <= Reach(field) + enemy.radius) {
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

// Keeps a monster out of every wall: one that stands inside after its walk or slide is put on the wall's edge, on the
// side it stands. Walls block monsters, never the tower's own shots.
function Fence(run: Run, enemy: Enemy): void {
    if (run.fields === undefined || run.fields.length === 0) return;
    for (const field of run.fields) {
        if (field.kind === "wall") {
            const dx = enemy.x - field.x, dy = enemy.y - field.y;
            // a late monster (enemy.steady) meets a smaller wall
            const apart = Math.sqrt(dx * dx + dy * dy), edge = Reach(field) * (enemy.steady ?? 1) + enemy.radius;
            if (apart < edge && apart > 0.001) place(enemy, field.x + dx / apart * edge, field.y + dy / apart * edge);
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
    if (enemy.stun !== undefined) enemy.stun = Math.max(0, enemy.stun - stepSeconds);
    if (enemy.guards !== undefined) {
        for (const key of Survivor.FORCE_KEYS) {
            const left = enemy.guards[key];
            if (left !== undefined) enemy.guards[key] = left > stepSeconds ? left - stepSeconds : undefined;
        }
    }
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
    if (enemy.gradient !== undefined) factor = Math.max(Survivor.SLOW_FLOOR, factor * enemy.gradient);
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
    if (enemy.stopX !== undefined && enemy.stopY !== undefined) {
        // a drag ends on its point
        const sx = enemy.stopX - enemy.x, sy = enemy.stopY - enemy.y;
        if (sx * vx + sy * vy <= 0 || sx * sx + sy * sy <= (vx * vx + vy * vy) * stepSeconds * stepSeconds) {
            place(enemy, enemy.stopX, enemy.stopY);
            enemy.stopX = undefined;
            enemy.stopY = undefined;
            enemy.friction = undefined;
            enemy.vx = 0;
            enemy.vy = 0;
            return;
        }
    }
    place(enemy, enemy.x + vx * stepSeconds, enemy.y + vy * stepSeconds);
    const keep = Math.exp(-friction(enemy) * stepSeconds);
    vx = vx * keep;
    vy = vy * keep;
    if (vx * vx + vy * vy < Survivor.SLIDE_REST * Survivor.SLIDE_REST) {
        vx = 0;
        vy = 0;
        if (enemy.friction !== undefined) enemy.friction = undefined;
        if (enemy.thrown !== undefined) enemy.thrown = undefined;
        if (enemy.stopX !== undefined) { enemy.stopX = undefined; enemy.stopY = undefined; }
    }
    enemy.vx = vx;
    enemy.vy = vy;
}

export const Motion = { Apply, Open, Age, Reach, Fields, Fence, Clear, Count, Tick, SpeedFactor, Walk, Slide, Response,
    Toward };
