// Seeded randomness and the balance bots of tests/survivor_bots.lua, for the browser bench and the JS golden check.
// The pick rules and the seed formula match the Lua file, so a bot on a seed plays the same run in both.
import type { Run } from "../rules/types";

// The Lua generator `seed = (seed * 1103515245 + 12345) % 2147483648`: Lua's float `%` is a - floor(a / b) * b, which
// rounds differently from JS `%` once the product passes 2^53, so it is written out.
export function seeded(seed: number): () => number {
    return () => {
        const value = seed * 1103515245 + 12345;
        seed = value - Math.floor(value / 2147483648) * 2147483648;
        return seed / 2147483648;
    };
}

// The seed a bot run starts from (the same in tests/survivor_bots.lua and tests/survivor_golden_run.lua).
export function runSeed(seed: number): number {
    return seed * 7919 + 13;
}

export type Pick = (run: Run) => number;   // the 1-based index of the card to take

// A pick rule from a priority list: the offered card whose key comes first; unlisted keys last, in offer order.
function byPriority(list: string[]): Pick {
    const rank: Record<string, number> = {};
    list.forEach((key, index) => { rank[key] = index + 1; });
    return (run) => {
        let best = 1;
        let bestRank = Infinity;
        run.choices!.forEach((choice, index) => {
            const value = rank[choice.key] ?? 1000 + index + 1;
            if (value < bestRank) { best = index + 1; bestRank = value; }
        });
        return best;
    };
}

const ATTACKS = ["nova", "cleave", "lightning", "starfall", "smite", "knives", "fireball", "axe", "arcane", "shadow",
    "arrows", "icelance", "bolt"];
const WEAPON_FIRST = [...ATTACKS, "might", "haste", "reach", "volley", "pierce", "armor", "regen", "barrier", "vitality",
    "leech", "deflect", "thorns"];
const PASSIVE_FIRST = ["thorns", "barrier", "deflect", "armor", "regen", "revenge", "frostaura", "undying", "laststand",
    "leech", "vitality", "venom", "bramble", "bulwark", "retribution", "siphon", "overgrowth", "might", "reach", "haste",
    ...ATTACKS];

export const BOT_ORDER = ["first", "last", "second", "weapon-first", "passive-first"];
export const PICKS: Record<string, Pick> = {
    first: () => 1,
    last: (run) => run.choices!.length,
    second: (run) => Math.min(2, run.choices!.length),
    "weapon-first": byPriority(WEAPON_FIRST),
    "passive-first": byPriority(PASSIVE_FIRST),
};
