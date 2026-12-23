// Which monsters an ability aims at: nearest to a point, farthest from the tower, toughest. Every list is in a fixed
// order (ties by id) so Lua and JavaScript pick the same monsters.
import type { Enemy, Run } from "./types";

function length(x: number, y: number): number { return Math.sqrt(x * x + y * y); }

// The living monster nearest to (x, y) within `range` (centre to centre) that `skip` does not hold, or undefined.
function Nearest(run: Run, x: number, y: number, range: number, skip?: { [id: number]: boolean | undefined }): Enemy | undefined {
    let target: Enemy | undefined = undefined, best = range;
    for (const enemy of run.enemies) {
        if (enemy.hp > 0 && (skip === undefined || skip[enemy.id] !== true)) {
            const gap = length(enemy.x - x, enemy.y - y);
            if (gap <= best && (target === undefined || gap < best || enemy.id < target.id)) {
                target = enemy;
                best = gap;
            }
        }
    }
    return target;
}

// The living monsters sorted by `score` (highest first; ties by id).
function ranked(run: Run, score: (enemy: Enemy) => number): Enemy[] {
    const list: Enemy[] = [];
    for (const enemy of run.enemies) if (enemy.hp > 0) list[list.length] = enemy;
    list.sort((left, right) => {
        const a = score(left), b = score(right);
        if (a !== b) return a > b ? -1 : 1;
        return left.id < right.id ? -1 : 1;
    });
    return list;
}

// The living monsters, farthest from the tower first.
function Farthest(run: Run): Enemy[] { return ranked(run, (enemy) => length(enemy.x, enemy.y)); }

// The living monsters, most health first.
function Toughest(run: Run): Enemy[] { return ranked(run, (enemy) => enemy.hp); }

// The living monster with this id, or undefined.
function ByID(run: Run, id: number | undefined): Enemy | undefined {
    if (id === undefined) return undefined;
    for (const enemy of run.enemies) if (enemy.id === id && enemy.hp > 0) return enemy;
    return undefined;
}

export const Target = { Nearest, Farthest, Toughest, ByID };
