# 186 Survivor TypeScript single source with web and addon export: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 797 passed, 0 failed (tag guildgames-survivor-pre-ts = 9e598cc)
Result after work:    `luajit tests/run.lua` -> <N passed, 0 failed>

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | see spec.md | rules only in survivor/src; tests/test_survivor_generated.lua holds the Lua to it | OFFLINE | suite | pass | 2026-12-26 |
| R2 | see spec.md | tests/test_survivor_golden.lua replays tests/fixtures/survivor_golden.lua (recorded from the baseline Lua) against the generated Survivor.lua | OFFLINE | `luajit tests/run.lua` -> 800 passed, 0 failed | pass | 2026-12-20 |
| R3 | see spec.md | tools/survivor_skills_page_check.js plays a run taking card 1 of every menu (element menus included); then Chrome: cards by click, element menu, Back, target, Bomb, Give up, end screen | OFFLINE | check -> "you 18 s lv 3"; Chrome run (log.md 11:06 VERIFY), no console errors | pass (browser looked at, not a level of its own) | 2026-12-20 |
| R4 | see spec.md | Chrome: seed, Same seed again twice, x1/x4/x16/x64, pause, bot switched mid-menu, log filters, per-minute table; page check runs every bot | OFFLINE | Same seed again: 11:12, level 68, 3347 kills both times; check -> one line per bot | pass | 2026-12-20 |
| R5 | see spec.md | Chrome: owned nodes lit with levels and element rings, links with moving dots, pings | READ-ONLY | Chrome: 17 nodes lit, 10 moving dots (log.md 11:06 VERIFY); the headless check has no svg, so no offline test | looked at in Chrome | 2026-12-20 |
| R6 | see spec.md | `npm test` (scripts/golden.mjs) runs the golden seeds through the web bundle | OFFLINE | "the web build stays within tolerance of the addon build"; 0 samples out of tolerance | pass | 2026-12-20 |
| R7 | see spec.md | `npm run all` steps, each run on its own | READ-ONLY | build, golden, page + check, suite each run on 2026-12-26; not yet as one command | steps pass | 2026-12-26 |
| R8 | see spec.md | baseline tag + branch | READ-ONLY | `git tag -l guildgames-survivor-pre-ts` -> present (9e598cc); work on branch survivor-ts | in place | 2026-12-20 |
| R9 | see spec.md | prebuild in tools/pipeline.json; `survivor/` not in `ship` | OFFLINE | tests/test_survivor_generated.lua; deploy output "prebuild" | pass | 2026-12-26 |
| R10 | see spec.md | suite loads the generated Lua under 5.1; 30-minute sim measured in log.md (T11) | OFFLINE | frame time in game: checklist | offline pass | 2026-12-26 |
| RF1 | see spec.md | tests/test_survivor*.lua call Choose and OrbPose with 1-based indexes | OFFLINE | suite | pass | 2026-12-26 |
| RF2 | see spec.md | build refuses a raw % in the rules | OFFLINE | npm run build | pass | 2026-12-26 |
| RF3 | see spec.md | golden replay + menu walks equal on both sides | OFFLINE | npm test | pass | 2026-12-26 |
| RF4 | see spec.md | golden replay + menu walks equal on both sides | OFFLINE | npm test | pass | 2026-12-26 |
| RF5 | see spec.md | generated Lua loads under LuaJIT 5.1; in game since 1.17.0 | OFFLINE | suite | pass | 2026-12-26 |
| RF6 | see spec.md | tests/test_survivor_generated.lua; prebuild | OFFLINE | suite | pass | 2026-12-26 |

## In-game checklist (things only the user can do)
- [ ] T13: after deploy + game restart: start a free Survivor run, first pick, level up, element menu, Bomb, Give up; no Lua error, looks and feels as before
- [ ] T13: a staked run: payout booked as before, /reload mid-run books the reached percent

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
