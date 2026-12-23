// Statuses on a monster (burn, poison, star, mark, bleed, scorch, iced): how a new one meets one already running, how
// they run out and which end when the tower rises again. Every status keeps its numbers in the monster's own fields,
// named by its row of Survivor.STATUSES, so the hosts read them as before. The damage a status deals stays with the
// rules (rules.ts ticks it), this module only keeps the books.
import { Survivor } from "./data";
import type { Enemy } from "./types";

type Fields = { [key: string]: number | undefined };
function fields(enemy: Enemy): Fields { return enemy as unknown as Fields; }

// Puts the status `key` on a monster for `seconds` with `power` (damage per second, a share, ...), by its row's rule:
//   strongest: the stronger power and the longer time win (a running status is never added to)
//   replace: both are set anew
//   refresh: the longer time wins (no power)
//   stack: one more stack (a fresh status starts at one), the time starts again for all, the power is the newest
function Apply(enemy: Enemy, key: string, seconds: number, power?: number): void {
    const row = Survivor.STATUSES[key];
    const own = fields(enemy);
    const running = (own[row.time] ?? 0) > 0;
    if (row.rule === "strongest") {
        if (row.power !== undefined) own[row.power] = running ? Math.max(own[row.power] ?? 0, power!) : power;
        own[row.time] = Math.max(own[row.time] ?? 0, seconds);
    } else if (row.rule === "replace") {
        own[row.time] = seconds;
        if (row.power !== undefined) own[row.power] = power;
    } else if (row.rule === "refresh") {
        own[row.time] = Math.max(own[row.time] ?? 0, seconds);
    } else {
        own[row.stacks!] = (running ? own[row.stacks!] ?? 0 : 0) + 1;
        own[row.time] = seconds;
        if (row.power !== undefined) own[row.power] = power;
    }
}

// Seconds left of the status (0 when it is not running).
function Left(enemy: Enemy, key: string): number { return fields(enemy)[Survivor.STATUSES[key].time] ?? 0; }

// Its power while it runs (x its stacks for a stacking status), else 0.
function Get(enemy: Enemy, key: string): number {
    const row = Survivor.STATUSES[key];
    const own = fields(enemy);
    if ((own[row.time] ?? 0) <= 0 || row.power === undefined) return 0;
    return (own[row.power] ?? 0) * (row.stacks !== undefined ? own[row.stacks] ?? 0 : 1);
}

// Counts the status down one step; a stacking status loses all its stacks when it runs out.
function Tick(enemy: Enemy, key: string, stepSeconds: number): void {
    const row = Survivor.STATUSES[key];
    const own = fields(enemy);
    own[row.time] = Math.max(0, own[row.time]! - stepSeconds);
    if (row.stacks !== undefined && own[row.time] === 0) own[row.stacks] = 0;
}

// The tower rises again: every status whose row says `undying` ends on every monster (in STATUS_ORDER).
function Undying(enemies: Enemy[]): void {
    for (const key of Survivor.STATUS_ORDER) {
        const row = Survivor.STATUSES[key];
        if (row.undying === true) {
            for (const enemy of enemies) {
                fields(enemy)[row.time] = undefined;
                if (row.stacks !== undefined) fields(enemy)[row.stacks] = undefined;
            }
        }
    }
}

export const Status = { Apply, Left, Get, Tick, Undying };
