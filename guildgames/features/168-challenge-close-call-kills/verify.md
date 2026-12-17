# 168 Challenge close call kills: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 704 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 706 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Kill details carry my health percent at the kill (`Api.HealthPercent("player")`, nil when secret or missing) | test_challenge_tracker "a kill carries my health percent at the kill; ..."; test_load "challenge reads ..." (secret, missing, maximum 0); that the client shows health in combat: 149 probe P2 | OFFLINE (client answer NOT-VERIFIED) | 706 passed, 0 failed | pass; P2 open | 2026-12-16 |
| R2 | Filter `lowHealth = N`: below N and above 0 counts; nil never | test_challenges "close call kills count below 25% health only; ..." (20, 24.9 count; 25, 30, 0, nil, garbage do not) | OFFLINE | 706 passed, 0 failed | pass | 2026-12-16 |
| R3 | Reaching 5 pays 50 AzeCoin and a rare spellbook once | test_challenges "... 5 pay 50 AzeCoin and a rare book"; "the same book for everyone in a week, by rarity" | OFFLINE | 706 passed, 0 failed | pass | 2026-12-16 |
| R4 | entry appended with a start week, pools valid, text fits | "pools are valid", test_store_and_locale; text width in game | OFFLINE (width NOT-VERIFIED) | 706 passed, 0 failed | pass; width open | 2026-12-16 |
| RF1 | a heal between the death and the noted kill | accepted: the health at the moment the kill is noted counts (doc.md limits) | READ-ONLY | Tracker.OnKill reads health when called | accepted design | 2026-12-16 |
| RF2 | health is secret in combat on this client | test_load (secret -> nil -> counts nothing); the client answer: 149 probe P2 | NOT-VERIFIED | | open | 2026-12-16 |
| RF3 | a killing blow by a DoT while I am already dead | test_challenges (0% counts nothing) | OFFLINE | 706 passed, 0 failed | pass | 2026-12-16 |

## In-game checklist (things only the user can do)
- [ ] `/ggd ch add closecall5`; let an enemy bring you below 25%, then kill it: 1/5. Kill one at full health: no change.
- [ ] The task row shows name and progress without "..." (EN and DE).

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
