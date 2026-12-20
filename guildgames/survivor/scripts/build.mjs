// Builds the Survivor rules from the TypeScript source:
//   Lua -> ../Core/Minigames/Survivor.lua (committed; the addon loads it)
//   JS  -> build/web/survivor.js (an IIFE for the web page, global SurvivorGame)
// --check: builds both and fails when the committed Lua differs from what the source gives (the freshness check).
import { execFileSync } from "node:child_process";
import { readFileSync, writeFileSync, mkdirSync, existsSync, readdirSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { build } from "esbuild";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const addonLua = resolve(root, "..", "Core", "Minigames", "Survivor.lua");
const check = process.argv.includes("--check");

// FNV-1a over the bytes of a string (the checksum in the generated header)
function fnv(text) {
    let hash = 0x811c9dc5;
    for (const byte of Buffer.from(text, "utf8")) {
        hash ^= byte;
        hash = Math.imul(hash, 0x01000193) >>> 0;
    }
    return hash.toString(16).padStart(8, "0");
}

const HEADER = [
    "-- GENERATED from guildgames/survivor (TypeScript): do not edit. Change src/rules/*.ts or src/view/*.ts, then run",
    "-- `npm run build` in guildgames/survivor. checksum %CHECKSUM% source %SOURCE%",
    "--",
    "-- Survivor (third game): the whole simulation (rules only), so it runs and is balanced offline, in the addon and in",
    "-- the web page. UI/SurvivorArena.lua draws a run; Core/Minigames/SurvivorBetting.lua books its stake.",
    "local addonName, addon = ...",
    "",
].join("\n");

// every .ts file under src/, sorted by its path (forward slashes, from src/)
function sourceFiles(folder = join(root, "src"), prefix = "") {
    const files = [];
    for (const entry of readdirSync(folder, { withFileTypes: true })) {
        if (entry.isDirectory()) files.push(...sourceFiles(join(folder, entry.name), prefix + entry.name + "/"));
        else if (entry.name.endsWith(".ts")) files.push(prefix + entry.name);
    }
    return files.sort();
}

// the checksum of the sources the Lua comes from: src/rules/, src/view/ and the Lua entry (tests/test_survivor_generated.lua
// computes the same)
function sourceChecksum() {
    const luaSources = sourceFiles().filter((file) => file.startsWith("rules/") || file.startsWith("view/") || file === "host/lua-entry.ts");
    return fnv(luaSources.map((file) =>
        file + "\n" + readFileSync(join(root, "src", file), "utf8").replace(/\r\n/g, "\n") + "\n").join(""));
}

function buildLua() {
    const tstl = join(root, "node_modules", "typescript-to-lua", "dist", "tstl.js");
    execFileSync(process.execPath, [tstl, "-p", join(root, "tsconfig.json")], { cwd: root, stdio: "inherit" });
    // the bundle falls back to a global require for unknown modules: the game has none (and every module is bundled)
    const body = readFileSync(join(root, "build", "lua", "Survivor.lua"), "utf8").replace(/\r\n/g, "\n").replace(/^\n+/, "")
        .replace("local ____originalRequire = require\n", "local ____originalRequire = nil\n");
    if (body.includes("= require\n")) throw new Error("the bundle still reads the global require");
    return HEADER.replace("%CHECKSUM%", fnv(body)).replace("%SOURCE%", sourceChecksum()) + body;
}

async function buildWeb() {
    // esbuild does not type-check: tsc does, with the DOM types the Play tab needs
    const tsc = join(root, "node_modules", "typescript", "bin", "tsc");
    execFileSync(process.execPath, [tsc, "-p", join(root, "tsconfig.web.json")], { cwd: root, stdio: "inherit" });
    mkdirSync(join(root, "build", "web"), { recursive: true });
    await build({
        entryPoints: [join(root, "src", "host", "web-entry.ts")],
        bundle: true, format: "iife", globalName: "SurvivorGame", target: "es2020",
        outfile: join(root, "build", "web", "survivor.js"),
        // the source checksum lets the skills page generator refuse a bundle older than the committed Lua
        banner: { js: `// GENERATED from guildgames/survivor (TypeScript): source ${sourceChecksum()}\nvar $multi = (...values) => values;` },
        logLevel: "warning",
    });
}

// Lua `%` floors and JS `%` keeps the sign, so the rules use mathx.mod; a raw `%` is allowed only on a line that says
// "non-negative" (both builds agree when no operand is negative).
function lintModulo() {
    const problems = [];
    for (const file of readdirSync(join(root, "src", "rules"))) {
        if (file === "mathx.ts") continue;
        readFileSync(join(root, "src", "rules", file), "utf8").split(/\r?\n/).forEach((line, index) => {
            const code = line.replace(/\/\/.*$/, "").replace(/"[^"]*"/g, '""');
            if (code.includes("%") && !line.includes("non-negative")) problems.push(`src/rules/${file}:${index + 1}: ${line.trim()}`);
        });
    }
    if (problems.length > 0) {
        throw new Error("raw % in the rules (use mod() from mathx, or mark the line non-negative):\n" + problems.join("\n"));
    }
}

lintModulo();
const lua = buildLua();
if (existsSync(join(root, "src", "host", "web-entry.ts"))) await buildWeb();
if (check) {
    const committed = existsSync(addonLua) ? readFileSync(addonLua, "utf8").replace(/\r\n/g, "\n") : "";
    if (committed !== lua) {
        console.error("Core/Minigames/Survivor.lua is stale: run `npm run build` in guildgames/survivor");
        process.exit(1);
    }
    console.log("Survivor.lua is fresh");
} else {
    writeFileSync(addonLua, lua);
    console.log("wrote " + addonLua);
}
