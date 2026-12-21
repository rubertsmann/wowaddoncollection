# 192 Survivor shared physics for monsters: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> <N passed, 0 failed>
Result after work:    `luajit tests/run.lua` -> 849 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | motion.ts is the only writer of monster x/y; Apply/Open/Tick in both builds | tests/test_survivor_motion.lua (every preset named exists and is used) + `npm test` | OFFLINE | 849 passed, 0 failed | pass | 2026-12-21 |
| R2 | old movement (cleave/quake/phoenix push, nova slow, frost) behaves the same, push now a slide | test_survivor_motion.lua kinds tests; golden re-recorded once (edge clamp) | OFFLINE | 849 passed, 0 failed | pass | 2026-12-21 |
| R3 | at most 8 fields, oldest replaced, end after seconds, on undying and run end | test_survivor_motion.lua field tests; test_survivor_paths.lua void undying test | OFFLINE | 849 passed, 0 failed | pass | 2026-12-21 |
| R4 | clamps: contact ring, arena edge, never past a pull centre, speed cap | test_survivor_motion.lua clamp tests | OFFLINE | 849 passed, 0 failed | pass | 2026-12-21 |
| R5 | run-length bound with crowd control | "a crowd-control bot never holds the monsters off for good" (20 seeds) | OFFLINE | longest run 539 s < 1800 s; shockwave/bramble/frost nova pushes not built yet | pass (re-run when they land) | 2026-12-21 |
| R6 | Lua/JS parity | `npm test` | OFFLINE | within tolerance; same menus (100 walks) | pass | 2026-12-21 |
| R7 | 120 monsters at 30 steps/s in WoW, no frame drop | in-game run with a black hole open late in a run | IN-GAME | user: "works as expected" (189 D1-D7) | pass | 2026-12-21 |
| R8 | how to use it written down | docs/survivor-motion.md; skill guildgames-survivor-new-path "Physics" row | OFFLINE (doc) | files present | pass | 2026-12-21 |
| T6 | field cue in the Play tab and the WoW arena | browser check of the black hole; test_games_ui.lua "shadow bolt paths: imps, the black hole ..." | OFFLINE + browser | 31 passed (games_ui); screenshot in session | pass; in-game look IN-GAME (user, 189 D4-D5) | 2026-12-21 |

## In-game checklist (things only the user can do)
- [x] See 189 verify.md D4-D6: the black hole pulls by speed, never through the tower; no frame drop with many monsters.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
