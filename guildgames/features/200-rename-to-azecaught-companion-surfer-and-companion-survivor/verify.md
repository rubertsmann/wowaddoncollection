# 200 Rename to AzeCaught Companion Surfer and Companion Survivor: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 929 passed, 0 failed
Result after work:    one process per file, 934 tests: 928 passed, 6 failed (global `time` missing when a file runs alone, old problem, see log); those 6 pass with `time` defined

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | see spec.md | test_names | OFFLINE | 5 passed, 0 failed | PASS | 2026-12-26 |
| R2 | see spec.md | test_names; README read | OFFLINE | 5 passed, 0 failed | PASS | 2026-12-26 |
| R3 | see spec.md | test_names, test_games_ui | OFFLINE | 5 and 33 passed | PASS | 2026-12-26 |
| R4 | see spec.md | test_names, test_daily_cap; skills page check | OFFLINE | survivor-skills.html OK | PASS | 2026-12-26 |
| R5 | see spec.md | test_load, test_addon: saved name, frames, binding ids unchanged | OFFLINE | 38 passed; 60 passed; in-game look open | PASS | 2026-12-26 |
| R6 | see spec.md | prefix, protocol and message shapes unchanged; sync tests | OFFLINE | suite green; not tried with two clients | PASS | 2026-12-26 |
| R7 | see spec.md | test_addon: /gg, /azecaught, /azecaughtdev | OFFLINE | 60 passed | PASS | 2026-12-26 |
| R8 | see spec.md | frame.name = addon.TITLE | READ-ONLY | in-game look needed |  |  |
| R9 | see spec.md | test_names first run on the old names | OFFLINE | 1 passed, 4 failed before the rename | PASS | 2026-12-26 |
| R10 | see spec.md | after the release (T13) | NOT-VERIFIED | needs release and the user's yes |  |  |
| RF1 | see spec.md | saved name GuildGamesDB pinned in test_names and test_addon | OFFLINE | passed | PASS | 2026-12-26 |
| RF2 | see spec.md | the locale test for missing and unused keys, test_names | OFFLINE | passed | PASS | 2026-12-26 |
| RF3 | see spec.md | test_names ids test, test_load binding test | OFFLINE | passed | PASS | 2026-12-26 |
| RF4 | see spec.md | professionshare suite, test_addon | OFFLINE | 772 passed | PASS | 2026-12-26 |
| RF5 | see spec.md | test_pipeline; GuildGames-Dev.toc | OFFLINE | `## Title: AzeCaught (dev)` | PASS | 2026-12-26 |
| RF6 | see spec.md | order of T13 | NOT-VERIFIED | after the release |  |  |

## In-game checklist (things only the user can do)
- [ ] Restart the game (the TOC changed). Addon list: "AzeCaught (dev)".
- [ ] `/ggd` and `/azecaughtdev` open the window; companions, AzeCoin and settings are still there.
- [ ] Hover the minimap button and every game button: AzeCaught, Companion Survivor, Companion Surfer.
- [ ] Options > AddOns: one page "AzeCaught (dev)". Key Bindings > AddOns: the header says AzeCaught, the rope key is still bound.
- [ ] Hover the money pool, then click it: names fit; hovering a cut-off history line shows all of it.
- [ ] Shop at an innkeeper (or `/ggd shop`) > Survivor Bomb: the text stays inside its row, the hover shows all of it.
- [ ] If you play in German: the same places once more.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
