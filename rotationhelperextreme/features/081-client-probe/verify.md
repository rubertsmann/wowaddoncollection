# 081 Client probe: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 5 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 18 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | probe runs, samples per second and on events | in-game run, 67 s | IN-GAME | SavedVariables runs[1]: idle:world 107 samples, combat:world 9 | pass | 2026-12-06 |
| R2 | counts per context and check | "tally: counts per context and check, contexts switch mid-run"; api tests | OFFLINE | 18 passed, 0 failed | pass | 2026-12-06 |
| R3 | casts logged with id/name/context | round-2 run | IN-GAME | 39 casts, 29 in combat:world with plain ids (SavedVariables runs[3]) | pass | 2026-12-06 |
| R4 | single-button assistant recorded | in-game run | IN-GAME | present (GetActionSpell, GetNextCastSpell, GetRotationSpells, IsAvailable), available false, rotation empty | pass | 2026-12-06 |
| R5 | drop box reads spell id from cursor | in-game: 4 spells dragged from the spellbook onto `/shhd probe drop` | IN-GAME | SavedVariables RotationHelperExtreme-Dev.lua: drops 17364 Sturmschlag, 10526 Totem der Flammenzunge, 10431 Blitzschlagschild, 425336 Zorn des Scharfsehers; cursor shape `spell,<slot>,spell,<spellId>` | pass | 2026-12-06 |
| R6 | report + last 3 runs kept | "tally: keeps the newest MAX_RUNS runs and MAX_DROPS drops"; "tally: report ..." | OFFLINE | 18 passed, 0 failed | pass | 2026-12-06 |
| R7 | never raises | api tests: all secret / all missing / all raising; `tools/wow-sim.ps1 -Lua probe-sim.lua` | OFFLINE | sim: 0 Lua error(s) in RotationHelperExtreme | pass | 2026-12-06 |
| RF1 | secret never compared/indexed | "api: every value secret -> counted as secret, nothing raises" (secret raises on index/compare/arith) | OFFLINE | 18 passed, 0 failed | pass | 2026-12-06 |
| RF2 | missing API -> missing | "api: no client APIs at all -> counted as missing, nothing raises" | OFFLINE | 18 passed, 0 failed | pass | 2026-12-06 |
| RF3 | secret cast id | "api: every value secret ..." (Api.Cast) | OFFLINE | 18 passed, 0 failed | pass | 2026-12-06 |
| RF4 | combat/loading screen mid-run | round-2 run: 6 combat starts/ends | IN-GAME | combat_flags L1 A1 R1 x197, L0 A1 R1 x1; idle L0 A0 R0 x151; no handler errors | pass (no loading screen tested) | 2026-12-06 |
| RF5 | bounded SavedVariables | "tally: at most MAX_CASTS ...", "tally: seen auras ...", "tally: keeps the newest ..." | OFFLINE | 18 passed, 0 failed | pass | 2026-12-06 |

## In-game checklist (things only the user can do)
- [x] Restart the game (new files in the TOC), `/console scriptErrors 1`.
- [x] `/shhd probe drop`, drag Windfury Totem, Thunder Shield, Zorn des Scharfsehers, Storm Surge, Earth Shock from the spellbook onto the box: each line shows an id and name.
- [x] `/shhd probe 300`: 20 s idle with buffs up, then an open-world fight casting all five spells, then `/shhd probe stop`.
- [ ] Same again in a dungeon (`/shhd probe 600`).
- [x] `/reload` (writes the SavedVariables), then tell Claude; it reads `RotationHelperExtremeDevDB` from disk.

## Accepted gaps
- Dungeon run (`/shhd probe 600` in an instance): not done yet; open-world results are enough to design 082. Pending user acceptance.
