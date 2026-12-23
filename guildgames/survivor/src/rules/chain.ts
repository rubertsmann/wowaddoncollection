// A chain that runs from monster to monster (Tesla's sub-jumps, Bite's frost, Bouncy's hops): breadth first from the
// start, each monster at most once (the chain's own list, so no loops), nearest first, in a fixed order.
import type { Enemy, Run } from "./types";

function length(x: number, y: number): number { return Math.sqrt(x * x + y * y); }

export interface ChainRule {
    range: number;        // px between two links
    edge?: boolean;       // measured edge to edge (touching) instead of centre to centre
    fanout?: number;      // links from each monster (undefined: every one in range)
    depth?: number;       // jumps from the start (undefined: no limit)
    cap?: number;         // monsters in the chain at most, the start included
    seen?: { [id: number]: boolean | undefined };   // monsters already taken (shared between chains of one pulse)
}

// The monsters the chain reaches from `start` (start first) and the links between them as [from, to] pairs.
function Walk(run: Run, start: Enemy, rule: ChainRule): LuaMultiReturn<[Enemy[], Enemy[][]]> {
    const seen = rule.seen ?? {};
    seen[start.id] = true;
    const reached: Enemy[] = [start], links: Enemy[][] = [];
    let wave: Enemy[] = [start], depth = 0;
    while (wave.length > 0 && (rule.depth === undefined || depth < rule.depth)) {
        depth = depth + 1;
        const next: Enemy[] = [];
        for (const from of wave) {
            const near: Enemy[] = [], gaps: { [id: number]: number } = {};
            for (const enemy of run.enemies) {
                if (enemy.hp > 0 && seen[enemy.id] !== true) {
                    let gap = length(enemy.x - from.x, enemy.y - from.y);
                    if (rule.edge === true) gap = gap - enemy.radius - from.radius;
                    if (gap <= rule.range) { near[near.length] = enemy; gaps[enemy.id] = gap; }
                }
            }
            near.sort((left, right) => {
                if (gaps[left.id] !== gaps[right.id]) return gaps[left.id] < gaps[right.id] ? -1 : 1;
                return left.id < right.id ? -1 : 1;
            });
            let taken = 0;
            for (const enemy of near) {
                if (rule.fanout !== undefined && taken >= rule.fanout) break;
                if (rule.cap !== undefined && reached.length >= rule.cap) break;
                seen[enemy.id] = true;
                taken = taken + 1;
                reached[reached.length] = enemy;
                links[links.length] = [from, enemy];
                next[next.length] = enemy;
            }
        }
        wave = next;
    }
    return $multi(reached, links);
}

export const Chain = { Walk };
