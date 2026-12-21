// Rebuilds on every save while iterating (Ctrl+C stops):
//   src/**/*.ts                                   -> npm run build (Core/Minigames/Survivor.lua + build/web/survivor.js)
//   then, and on a change to the page's own inputs -> luajit tools/survivor_skills_page.lua (docs/survivor-skills.html)
// The game copy is not touched here: keep `python tools/pipeline/deploy.py guildgames --watch` running beside it (it picks
// up the rewritten Survivor.lua), then /reload. Serve the page with e.g. `python -m http.server 8765` in guildgames/docs.
import { spawnSync } from "node:child_process";
import { existsSync, watch } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const addon = resolve(root, "..");
// the page reads these besides the build output (its template, generator and the arena's ability texts)
const pageInputs = new Set(["tools/survivor_skills_page.lua", "tools/survivor_skills_page.html", "UI/SurvivorArena.lua"]);

function luajit() {
    const local = process.env.LOCALAPPDATA && join(process.env.LOCALAPPDATA, "Programs", "LuaJIT", "bin", "luajit.exe");
    return local && existsSync(local) ? local : "luajit";
}

function run(label, command, args, cwd) {
    const started = Date.now();
    const result = spawnSync(command, args, { cwd, stdio: "inherit" });
    const stamp = new Date().toTimeString().slice(0, 8);
    if (result.status === 0) console.log(`[${stamp}] ${label} ok (${Date.now() - started} ms)`);
    else console.error(`[${stamp}] ${label} FAILED${result.error ? ": " + result.error.message : ""}`);
    return result.status === 0;
}

let pending = null; // "build" (rules + page) or "page" (page only)
let timer = null;

function schedule(kind) {
    if (pending !== "build") pending = kind;
    clearTimeout(timer);
    timer = setTimeout(() => {
        const job = pending;
        pending = null;
        if (job === "build" && !run("build", process.execPath, [join(root, "scripts", "build.mjs")], root)) return;
        run("skills page", luajit(), ["tools/survivor_skills_page.lua"], addon);
    }, 250);
}

watch(join(root, "src"), { recursive: true }, (_, file) => {
    if (file && file.endsWith(".ts")) schedule("build");
});
for (const folder of ["tools", "UI"]) {
    watch(join(addon, folder), (_, file) => {
        if (file && pageInputs.has(folder + "/" + file)) schedule("page");
    });
}

console.log("watching survivor/src and the skills page inputs (Ctrl+C stops)");
schedule("build");
