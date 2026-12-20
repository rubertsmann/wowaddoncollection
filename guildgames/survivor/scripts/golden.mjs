// The web build against the addon build: plays the golden bot runs (tests/fixtures/survivor_golden.lua, recorded from
// the Lua rules) with the JS bundle and holds every minute against the Lua sample; then the menu walks
// (tests/fixtures/survivor_menus.lua) must give the same hashes.
//   node scripts/golden.mjs            per-bot table, exit 1 when a minute is out of tolerance
//   node scripts/golden.mjs --verbose  also every minute that differs at all
// Tolerance, per minute up to 10:00 while both runs are alive: kills and alive monsters within 5% (at least 2), level
// within 1, health within 10% of the maximum; a run that ends in one build ends in the other within 30 s.
// Exact equality is not required: the two hosts round sin/cos/atan2 and sort ties differently, and the run is chaotic.
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import vm from "node:vm";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const verbose = process.argv.includes("--verbose");

export function loadGame() {
    const context = {};
    vm.createContext(context);
    vm.runInContext(readFileSync(join(root, "build", "web", "survivor.js"), "utf8") + "\n;globalThis.SurvivorGame = SurvivorGame;", context);
    return context.SurvivorGame;
}

function fixtures() {
    const text = readFileSync(join(root, "..", "tests", "fixtures", "survivor_golden.lua"), "utf8");
    const runs = [];
    const blockPattern = /\{ bot = "([^"]+)", seed = (\d+), lines = \{([\s\S]*?)\} \}/g;
    for (const match of text.matchAll(blockPattern)) {
        const lines = [...match[3].matchAll(/"([^"]*)"/g)].map((line) => line[1]);
        runs.push({ bot: match[1], seed: Number(match[2]), lines });
    }
    return runs;
}

const within = (a, b, share, least) => Math.abs(a - b) <= Math.max(least, share * Math.max(Math.abs(a), Math.abs(b)));

const game = loadGame();
const runs = fixtures();
if (runs.length === 0) throw new Error("no golden runs found in tests/fixtures/survivor_golden.lua");
const perBot = {};
let failures = 0;
for (const { bot, seed, lines } of runs) {
    const lua = lines.map(game.Golden.parseLine);
    const js = game.Golden.samples(game.Survivor, bot, seed);
    const row = perBot[bot] ?? (perBot[bot] = { runs: 0, exactSamples: 0, samples: 0, minutes: 0, bad: 0, endLua: 0, endJs: 0 });
    row.runs += 1;
    row.endLua += lua[lua.length - 1].time;
    row.endJs += js[js.length - 1].time;
    const count = Math.min(lua.length, js.length);
    for (let index = 0; index < count; index++) {
        row.samples += 1;
        const a = lua[index], b = js[index];
        const fields = ["time", "hp", "maxHp", "level", "xp", "kills", "enemies", "projectiles", "backlog", "shield",
            "overgrowth", "enemyPrint", "shotPrint", "items", "elements"];
        if (fields.every((field) => a[field] === b[field]) && a.events.join() === b.events.join()) row.exactSamples += 1;
    }
    // every minute both runs reached
    for (let minute = 1; minute <= 10; minute++) {
        const index = minute * 60 / game.Golden.EVERY;
        const a = lua[index], b = js[index];
        if (!a || !b || a.hp <= 0 || b.hp <= 0) continue;
        row.minutes += 1;
        const problems = [];
        if (!within(a.kills, b.kills, 0.05, 2)) problems.push(`kills ${a.kills}/${b.kills}`);
        if (!within(a.enemies, b.enemies, 0.05, 2)) problems.push(`alive ${a.enemies}/${b.enemies}`);
        if (Math.abs(a.level - b.level) > 1) problems.push(`level ${a.level}/${b.level}`);
        if (Math.abs(a.hp - b.hp) > 0.1 * Math.max(a.maxHp, b.maxHp)) problems.push(`hp ${a.hp.toFixed(1)}/${b.hp.toFixed(1)}`);
        if (problems.length > 0) {
            row.bad += 1; failures += 1;
            console.log(`  ${bot} seed ${seed} minute ${minute} (lua/js): ${problems.join(", ")}`);
        } else if (verbose && (a.kills !== b.kills || a.enemies !== b.enemies || a.hp !== b.hp)) {
            console.log(`  ok ${bot} seed ${seed} minute ${minute}: kills ${a.kills}/${b.kills} alive ${a.enemies}/${b.enemies} hp ${a.hp.toFixed(1)}/${b.hp.toFixed(1)}`);
        }
    }
    const endA = lua[lua.length - 1], endB = js[js.length - 1];
    const endedA = endA.time < game.Golden.SECONDS, endedB = endB.time < game.Golden.SECONDS;
    if ((endedA || endedB) && Math.abs(endA.time - endB.time) > 30) {
        row.bad += 1; failures += 1;
        console.log(`  ${bot} seed ${seed}: the run ends at ${endA.time.toFixed(1)} s in Lua, ${endB.time.toFixed(1)} s in JS`);
    }
}
console.log("bot             runs  exact samples   minutes checked  out of tolerance  mean end lua / js");
for (const [bot, row] of Object.entries(perBot)) {
    console.log(`${bot.padEnd(15)} ${String(row.runs).padStart(4)}  ${`${row.exactSamples}/${row.samples}`.padStart(13)}   `
        + `${String(row.minutes).padStart(15)}  ${String(row.bad).padStart(16)}  `
        + `${(row.endLua / row.runs).toFixed(1)} / ${(row.endJs / row.runs).toFixed(1)} s`);
}
if (failures > 0) {
    console.error(`${failures} minute(s) out of tolerance: the web build plays differently from the addon`);
    process.exit(1);
}
console.log("the web build stays within tolerance of the addon build");

// The menus must be equal, not near: every menu walk of tests/fixtures/survivor_menus.lua (recorded from the Lua build
// by tools/survivor_menus.lua) gives the same hash in the web build.
const menuText = readFileSync(join(root, "..", "tests", "fixtures", "survivor_menus.lua"), "utf8");
const walks = [...menuText.matchAll(/\{ bot = "([^"]+)", seed = (\d+), steps = (\d+), hash = "([0-9a-f]+)" \}/g)];
if (walks.length === 0) throw new Error("no menu walks found in tests/fixtures/survivor_menus.lua");
let menuFailures = 0;
for (const [, bot, seed, steps, hash] of walks) {
    const lines = game.View.ParityLines(game.Bots.PICKS[bot], Number(seed));
    const got = game.View.Fnv(lines.join("\n"));
    if (got !== hash || lines.length !== Number(steps)) {
        menuFailures += 1;
        console.log(`  menus ${bot} seed ${seed}: lua ${hash} (${steps} steps), js ${got} (${lines.length} steps)`);
        if (verbose) console.log(lines.join("\n"));
    }
}
if (menuFailures > 0) {
    console.error(`${menuFailures} menu walk(s) differ: the web build shows other menus than the addon`);
    process.exit(1);
}
console.log(`the web build shows the same menus as the addon build (${walks.length} walks)`);
