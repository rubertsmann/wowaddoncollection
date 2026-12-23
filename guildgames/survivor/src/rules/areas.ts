// Shapes that hurt (rules.ts deals the damage): whether a monster touches a circle, a ring, a line segment or the band
// along a lying 8, and the pulse that makes a steady area tick at a fixed rate. Pure geometry, no state of its own.
import type { Enemy } from "./types";

function length(x: number, y: number): number { return Math.sqrt(x * x + y * y); }

// The monster touches the circle of `radius` around (x, y).
function Circle(enemy: Enemy, x: number, y: number, radius: number): boolean {
    return length(enemy.x - x, enemy.y - y) <= radius + enemy.radius;
}

// The monster's distance to the segment (ax, ay) - (bx, by), centre to line.
function SegmentGap(enemy: Enemy, ax: number, ay: number, bx: number, by: number): number {
    const dx = bx - ax, dy = by - ay;
    const span = dx * dx + dy * dy;
    let along = span > 0 ? ((enemy.x - ax) * dx + (enemy.y - ay) * dy) / span : 0;
    along = Math.max(0, Math.min(1, along));
    return length(enemy.x - (ax + dx * along), enemy.y - (ay + dy * along));
}

// The monster touches the band `width` px wide along the segment.
function Segment(enemy: Enemy, ax: number, ay: number, bx: number, by: number, width: number): boolean {
    return SegmentGap(enemy, ax, ay, bx, by) <= width / 2 + enemy.radius;
}

const EIGHT_POINTS = 32;

// The point at `t` (radians, one lap per 2 pi) on the lying 8 around the tower whose lobes reach `lobe` px to each side.
function EightAt(lobe: number, t: number): number[] {
    const sin = Math.sin(t), cos = Math.cos(t);
    const scale = 1 + sin * sin;
    return [lobe * cos / scale, lobe * sin * cos / scale];
}

// The lying 8 as a closed line of EIGHT_POINTS points (build it once a step, test every monster against it).
function Eight(lobe: number): number[][] {
    const points: number[][] = [];
    for (let index = 0; index < EIGHT_POINTS; index++) points[points.length] = EightAt(lobe, 2 * Math.PI * index / EIGHT_POINTS);
    return points;
}

// The monster touches the band `width` px wide along the closed line `points`.
function Band(enemy: Enemy, points: number[][], width: number): boolean {
    for (let index = 0; index < points.length; index++) {
        const a = points[index], b = points[index + 1 < points.length ? index + 1 : 0];
        if (SegmentGap(enemy, a[0], a[1], b[0], b[1]) <= width / 2 + enemy.radius) return true;
    }
    return false;
}

// A steady area's pulse: counts `left` (seconds to the next tick) down one step and returns the new value and whether
// it ticked (then it starts again at `every`).
function Pulse(left: number | undefined, stepSeconds: number, every: number): LuaMultiReturn<[number, boolean]> {
    const next = (left ?? 0) - stepSeconds;
    if (next <= 1e-9) return $multi(next + every, true);
    return $multi(next, false);
}

export const Areas = { Circle, Segment, SegmentGap, Eight, EightAt, Band, Pulse };
