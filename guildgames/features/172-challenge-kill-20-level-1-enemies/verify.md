# 172 Challenge kill 20 level 1 enemies: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 697 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 702 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Kill filter `level = N`: exact level, not hidden; unknown or hidden never counts | test_challenges "level 1 kills only: level 2, ?? and an unknown level do not; ..."; the level reaches the kill: test_challenge_tracker "a kill carries the level the enemy showed ..." (164) | OFFLINE | 702 passed, 0 failed | pass | 2026-12-16 |
| R2 | Critters count only if a critter kill reaches the kill list (probe P5) | 149 probe P5 / in-game check | NOT-VERIFIED | needs the probe or T3 in game | open | 2026-12-16 |
| R3 | Reaching 20 pays 30 AzeCoin once; no spellbook | test_challenges "level 1 kills only: ... 20 pay 30 AzeCoin and no book" | OFFLINE | 702 passed, 0 failed | pass | 2026-12-16 |
| R4 | entry appended with a start week, pools valid, text fits | "pools are valid", test_store_and_locale; text width in game | OFFLINE (width NOT-VERIFIED) | 702 passed, 0 failed | pass; width open | 2026-12-16 |
| RF1 | a critter I hit never reaches "fought me" | 149 probe P5 / in-game check; the description says "enemies" either way | NOT-VERIFIED |  | open | 2026-12-16 |
| RF2 | a high-level character kills level 1 enemies in one hit | in-game check (does a one-hit kill reach the kill list) | NOT-VERIFIED |  | open | 2026-12-16 |
| RF3 | the name is long | text width in game (EN "Kill 20 level 1 enemies", DE "Besiege 20 Gegner der Stufe 1") | NOT-VERIFIED |  | open | 2026-12-16 |

## In-game checklist (things only the user can do)
- [ ] `/ggd ch add lvl1kill20`, kill a level 1 enemy that fought you: 1/20. Kill a level 2 enemy: no change.
- [ ] Kill a level 1 enemy in one hit with a high-level character: note whether it counts (RF2).
- [ ] Kill a critter: note whether it counts (R2/RF1).
- [ ] The task row shows name and progress without "..." (EN and DE).

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
