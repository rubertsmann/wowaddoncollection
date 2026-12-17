# 164 Challenge giant slayer: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> <N passed, 0 failed>
Result after work:    `luajit tests/run.lua` -> 694 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Kill details carry the enemy level and hidden flag (as read when it fought me) and my leve | test_challenge_tracker "a kill carries the level the enemy showed while it fought me, and my level at the kill" (Catcher.NoteUnit -> foughtLevel -> CheckKill fires level/hidden; OnKill adds myLevel) | OFFLINE | 694 passed, 0 failed | pass | 2026-12-16 |
| R2 | Kill filter `levelAbove = N`: counts when enemy level - my level >= N, or when the enemy l | test_challenges "level above: +3 and ?? count, +2 and an unknown level do not; ..." | OFFLINE | 694 passed, 0 failed | pass | 2026-12-16 |
| R3 | Reaching 5 pays 60 AzeCoin and an epic spellbook once. | test_challenges "level above: +3 and ?? count, +2 and an unknown level do not; ..." (+60 AzeCoin, epic book); "the same book for everyone" | OFFLINE | 694 passed, 0 failed | pass | 2026-12-16 |
| R4 | entry appended with a start week, pools valid, text fits | "pools are valid", test_store_and_locale; text width in game | OFFLINE (width NOT-VERIFIED) | 694 passed, 0 failed | pass; width open | 2026-12-16 |
| RF1 | I level up during the fight | test_challenge_tracker "a kill carries the level the enemy showed while it fought me, and my level at the kill" (level 23 at the pull, I reach 21 before the kill: no count) | OFFLINE | 694 passed, 0 failed | pass | 2026-12-16 |
| RF2 | an enemy first seen through a nameplate with its level secret | test_challenge_tracker "a kill carries the level the enemy showed while it fought me, and my level at the kill" (level never read: no count, no error; learned at a later sighting: counts) | OFFLINE | 694 passed, 0 failed | pass | 2026-12-16 |
| RF3 | a world boss with "??" counts even when its real level is +2 | test_challenges "level above: +3 and ?? count, +2 and an unknown level do not; ..." (hidden with level 22 counts) | OFFLINE | 694 passed, 0 failed | pass | 2026-12-16 |

## In-game checklist (things only the user can do)
- [ ] `/ggd ch add upkill5`, kill an enemy 3 levels above you: 1/5. Kill one 2 above: no change.
- [ ] A "??" enemy (skull) counts.
- [ ] The task row shows name and progress without "..." (EN and DE).

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
