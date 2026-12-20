// The golden sample lines of tests/survivor_golden_run.lua, for the JS build: one line every EVERY seconds with every
// number of the run state the rules change, so the JS run can be held against the Lua fixtures.
import type { Run, SurvivorModule } from "../rules/types";
import { PICKS, runSeed, seeded } from "./bots";

export const SECONDS = 600;
export const EVERY = 2;

const EVENT_KINDS = ["shot", "hit", "kill", "cleave", "nova", "blast", "zap", "hurt", "shieldbreak", "levelup",
    "milestone", "capped", "revive", "lost", "element", "bomb"];

export interface Sample {
    time: number; hp: number; maxHp: number; level: number; xp: number; kills: number; enemies: number;
    projectiles: number; backlog: number; shield: number; overgrowth: number; enemyPrint: number; shotPrint: number;
    items: string; elements: string;
    events: number[];
}

function owned(Survivor: SurvivorModule, run: Run): [string, string] {
    const items: string[] = [];
    const elements: string[] = [];
    for (const item of Survivor.ITEMS) {
        const level = run.items[item.key];
        if (level !== undefined && level > 0) items.push(item.key + "=" + level);
        if (run.elements[item.key] !== undefined) elements.push(item.key + "=" + run.elements[item.key]);
    }
    return [items.join(","), elements.join(",")];
}

// a sum over the monsters and projectiles that moves with every position, health and id
function fingerprint(run: Run): [number, number] {
    let enemies = 0;
    let shots = 0;
    run.enemies.forEach((enemy, index) => { enemies = enemies + (index + 1) * (enemy.x + 3 * enemy.y + 7 * enemy.hp) + enemy.id; });
    run.projectiles.forEach((projectile, index) => {
        shots = shots + (index + 1) * (projectile.x + 3 * projectile.y + 7 * projectile.life);
    });
    return [enemies, shots];
}

// The samples of one bot on one seed (the same loop as Golden.Lines in Lua).
export function samples(Survivor: SurvivorModule, bot: string, seed: number): Sample[] {
    const pick = PICKS[bot];
    const run = Survivor.NewRun("Bot", 0, seeded(runSeed(seed)));
    const counts: Record<string, number> = {};
    const out: Sample[] = [];
    let nextSample = 0;
    for (;;) {
        while (run.choices !== undefined) {
            if (!Survivor.Choose(run, pick(run))) throw new Error("a bot pick was refused");
        }
        for (const event of Survivor.TakeEvents(run)) counts[event.kind] = (counts[event.kind] ?? 0) + 1;
        if (run.time >= nextSample - 1e-9 || run.finished !== undefined) {
            const [items, elements] = owned(Survivor, run);
            const [enemyPrint, shotPrint] = fingerprint(run);
            out.push({ time: run.time, hp: run.hp, maxHp: run.maxHp, level: run.level, xp: run.xp, kills: run.kills,
                enemies: run.enemies.length, projectiles: run.projectiles.length, backlog: run.backlog,
                shield: run.shield, overgrowth: run.overgrowth, enemyPrint, shotPrint, items, elements,
                events: EVENT_KINDS.map((kind) => counts[kind] ?? 0) });
            nextSample += EVERY;
        }
        if (run.finished !== undefined || run.time >= SECONDS) break;
        Survivor.Advance(run, Survivor.STEP);
    }
    return out;
}

// A fixture line ("time|hp|maxHp|level|xp|kills|enemies|projectiles|backlog|shield|overgrowth|fp|fp|items|elements|events")
// as a Sample.
export function parseLine(line: string): Sample {
    const parts = line.split("|");
    const n = (index: number) => Number(parts[index]);
    return { time: n(0), hp: n(1), maxHp: n(2), level: n(3), xp: n(4), kills: n(5), enemies: n(6), projectiles: n(7),
        backlog: n(8), shield: n(9), overgrowth: n(10), enemyPrint: n(11), shotPrint: n(12), items: parts[13], elements: parts[14],
        events: parts[15].split(" ").map(Number) };
}
