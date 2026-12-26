// `npm run all`: everything a Survivor change needs before it is deployed. Writes the Lua, the web bundle and the skills
// page, then checks them: the web against the addon, the page without a browser, and the addon's whole test suite.
import { execFileSync } from "node:child_process";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const addon = resolve(here, "..", "..");
const steps = [
    [process.execPath, [resolve(here, "build.mjs")]],
    [process.execPath, [resolve(here, "golden.mjs")]],
    ["luajit", ["tools/survivor_skills_page.lua"]],
    [process.execPath, ["tools/survivor_skills_page_check.js"]],
    ["luajit", ["tests/run.lua"]],
];
for (const [command, parameters] of steps) {
    try {
        execFileSync(command, parameters, { cwd: addon, stdio: "inherit" });
    } catch (problem) {
        console.error(`stopped at ${parameters.join(" ")}: ${problem.message}`);
        process.exit(1);
    }
}
