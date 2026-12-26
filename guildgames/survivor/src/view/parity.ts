// The menu parity walk: both hosts (the generated Lua and the JS bundle) run it on the same seeds and bot picks and must
// give the same text. It never advances the clock (the two hosts round sin/cos differently, so a played run drifts);
// it only picks cards, forces element and path menus every few picks and steps Back, which uses nothing but the seeded
// draws. tests/fixtures/survivor_menus.lua holds the FNV-1a of each walk (recorded by tools/survivor_menus.lua).
import { Hud } from "./hud";
import { Survivor } from "../rules/rules";
import type { Run } from "../rules/types";
import { mod } from "../rules/mathx";
import { BuildMenu, MenuLayout } from "./menus";
import { BuildGraph, LiveState } from "./relations";

export const PARITY_STEPS = 40;

function numberText(value: number): string {
    return Math.floor(value) === value ? "" + value : value.toFixed(4);
}

// `value` as text with sorted keys, undefined fields left out (Lua has no such fields) and an empty table as {}
export function Canonical(value: unknown): string {
    if (value === undefined || value === null) return "nil";
    if (typeof value === "number") return numberText(value);
    if (typeof value === "boolean") return value ? "true" : "false";
    if (typeof value === "string") return "\"" + value + "\"";
    const table = value as { [key: string]: unknown };
    const keys = Object.keys(table);
    if (keys.length === 0) return "{}";
    if (Array.isArray(value)) {
        const parts: string[] = [];
        for (const entry of value as unknown[]) parts[parts.length] = Canonical(entry);
        return "[" + parts.join(",") + "]";
    }
    keys.sort();
    const parts: string[] = [];
    for (const key of keys) {
        if (table[key] !== undefined) parts[parts.length] = key + "=" + Canonical(table[key]);
    }
    return "{" + parts.join(",") + "}";
}

// FNV-1a over the character codes of `text` (ASCII here), as eight hex digits (the same as fnv() in
// scripts/build.mjs); Lua 5.1 has no bit operators, so the xor and the multiply modulo 2^32 are done in exact doubles
export function Fnv(text: string): string {
    let hash = 2166136261;
    for (let index = 0; index < text.length; index++) {
        const low = mod(hash, 256);
        hash = hash - low + xorByte(low, mod(text.charCodeAt(index), 256));
        // hash * 16777619 (2^24 + 403) modulo 2^32
        hash = mod(hash * 403 + mod(hash, 256) * 16777216, 4294967296);
    }
    const digits = "0123456789abcdef";
    let out = "";
    for (let place = 7; place >= 0; place--) {
        const digit = mod(Math.floor(hash / 16 ** place), 16);
        out = out + digits.substring(digit, digit + 1);
    }
    return out;
}

// the xor of two bytes
function xorByte(a: number, b: number): number {
    let result = 0;
    let bit = 1;
    for (let place = 0; place < 8; place++) {
        if (mod(Math.floor(a / bit), 2) !== mod(Math.floor(b / bit), 2)) result = result + bit;
        bit = bit * 2;
    }
    return result;
}

function seeded(seed: number): () => number {
    let state = seed;
    return () => {
        state = mod(state * 1103515245 + 12345, 2147483648);
        return state / 2147483648;
    };
}

// The menu texts of one walk: per step the menu view, its layout in the WoW arena (290 x 200, HUD rows from 141) and
// the relation map of the run (which nodes are owned, open or levelled, which links are lit).
export function ParityLines(pick: (this: void, run: Run) => number, seed: number): string[] {
    const run = Survivor.NewRun("Bot", 0, seeded(seed * 7919 + 13));
    const graph = BuildGraph(true);
    const lines: string[] = [];
    for (let step = 1; step <= PARITY_STEPS; step++) {
        if (run.choices === undefined) {
            run.choices = Survivor.Offer(run);
        }
        const view = BuildMenu(run)!;
        lines[lines.length] = step + " " + Canonical(view) + " " + Canonical(MenuLayout(view, 290, 200, 141)) + " "
            + Canonical(LiveState(graph, run.items, run.paths, run.elements)) + " " + Canonical(Hud(run));
        if (view.kind === "target" && step % 4 === 0) {
            Survivor.ElementBack(run);
        } else if (view.kind === "path" && step % 4 === 1) {
            Survivor.PathBack(run);
        } else {
            if (view.kind === "item" && step % 3 === 0) run.elementDue = run.elementDue + 1;
            if (view.kind === "item" && step % 5 === 0) run.pathDue = run.pathDue + 1;
            Survivor.Choose(run, pick(run));
        }
    }
    return lines;
}
