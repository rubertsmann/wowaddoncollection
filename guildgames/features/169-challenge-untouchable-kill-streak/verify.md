# 169 Challenge untouchable kill streak: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 706 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 709 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Every counted kill (any enemy that fought me, solo) raises the current streak by 1 | test_challenges "the kill streak grows per kill, ..." (3 kills -> 3, capped at the maximum) | OFFLINE | 709 passed, 0 failed | pass | 2026-12-16 |
| R2 | Dying (`PLAYER_DEAD`) or joining a group sets the current streak to 0 | test_challenges (EndStreak -> 0, best stays); test_challenge_tracker "dying or joining a group ends the kill streak" (PLAYER_DEAD, GROUP_ROSTER_UPDATE grouped; solo update keeps it); that the client fires PLAYER_DEAD: 149 probe P3 | OFFLINE (client event NOT-VERIFIED) | 709 passed, 0 failed | pass; P3 open | 2026-12-16 |
| R3 | The current streak is saved in the week (`streakNow`), so a /reload or a logout keeps it | test_challenges (SanitizePersisted keeps `streakNow`, drops garbage; the next kill continues) | OFFLINE | 709 passed, 0 failed | pass | 2026-12-16 |
| R4 | Feign death does not end the streak (probe P3). | 149 probe P3 (UnitIsFeignDeath on PLAYER_DEAD) | NOT-VERIFIED |  | open | 2026-12-16 |
| R5 | entry appended with a start week, pools valid, text fits | "pools are valid", test_store_and_locale; text width in game | OFFLINE (width NOT-VERIFIED) | 709 passed, 0 failed | pass; width open | 2026-12-16 |
| RF1 | a /reload in the middle of a streak | test_challenges (reload mid-streak continues: 3 -> 4) | OFFLINE | 709 passed, 0 failed | pass | 2026-12-16 |
| RF2 | a grouped kill | test_challenges (grouped kill: no change); tracker test (group join -> 0) | OFFLINE | 709 passed, 0 failed | pass | 2026-12-16 |
| RF3 | a hunter's feign death fires `PLAYER_DEAD`? | 149 probe P3 | NOT-VERIFIED |  | open | 2026-12-16 |
| RF4 | a streak running over Monday | test_challenges "a kill streak over Monday ..." (new week 1, old best final; a run kill raises it once) | OFFLINE | 709 passed, 0 failed | pass | 2026-12-16 |

## In-game checklist (things only the user can do)
- [ ] `/ggd ch add untouch`; 3 kills, /reload, 1 kill: 4. Die, 1 kill: still 4 (current 1).
- [ ] Join a group and leave it, 1 kill: still 4 (the streak started again).
- [ ] Hunter: feign death keeps the streak (probe P3).
- [ ] The task row shows name and progress without "..." (EN and DE).

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
