// What the arena shows around the fight, as numbers both hosts draw: bars as fractions, the clock, the owned abilities
// in item order and the tower's defenses. No text besides the clock, no pixels.
import { Survivor } from "../rules/rules";
import { mod } from "../rules/mathx";
import type { Run } from "../rules/types";

export interface HudItem {
    key: string;
    kind: string;      // "active", "upgrade" or "passive": its row
    index: number;     // its place in the row, from 1
    level: number;
    element?: string;
}

export interface HudView {
    clock: string;
    paid: boolean;       // the time already pays
    minute: number;      // 0..1 towards the next full minute, 1 at the cap
    health: number;      // 0..1
    experience: number;  // 0..1 towards the next level
    level: number;
    items: HudItem[];
    barrier: number;     // 0..1 of the shield left (0 without one)
    overgrowth: number;  // 0..1 of the overgrowth shield left
    thorns: boolean;
    bramble: number;     // how far the bramble ring reaches past the tower
    frost: number;       // the frost aura's radius around the tower's centre, 0 without one
}

const share = (value: number, whole: number): number => whole > 0 ? Math.max(0, Math.min(1, value / whole)) : 0;

// seconds as "m:ss"
export function Clock(this: void, seconds: number): string {
    const whole = Math.max(0, Math.floor(seconds));
    const rest = mod(whole, 60);
    return `${Math.floor(whole / 60)}:${rest < 10 ? "0" : ""}${rest}`;
}

export function Hud(this: void, run: Run): HudView {
    const defense = Survivor.DefenseStats(run);
    const items: HudItem[] = [];
    const placed: { [kind: string]: number } = {};
    for (const item of Survivor.ITEMS) {
        const level = run.items[item.key] ?? 0;
        if (level > 0) {
            const index = (placed[item.kind] ?? 0) + 1;
            placed[item.kind] = index;
            const owned: HudItem = { key: item.key, kind: item.kind, index, level };
            const element = run.elements[item.key];
            if (element !== undefined) owned.element = element;   // no key without one: both hosts list the same keys
            items[items.length] = owned;
        }
    }
    const minute = Survivor.MILESTONE_SECONDS;
    return {
        clock: Clock(run.time),
        paid: Survivor.PercentAt(run.time) > 0,
        minute: run.time >= Survivor.MAXIMUM_SECONDS ? 1 : mod(run.time, minute) / minute,
        health: share(run.hp, run.maxHp),
        experience: share(run.xp, run.xpNext),
        level: run.level,
        items,
        barrier: share(run.shield, defense.shield),
        overgrowth: share(run.overgrowth ?? 0, defense.overgrowth),
        thorns: (run.items.thorns ?? 0) > 0,
        bramble: defense.bramble,
        frost: defense.frostRadius > 0 ? Survivor.TOWER_RADIUS + defense.frostRadius : 0,
    };
}
