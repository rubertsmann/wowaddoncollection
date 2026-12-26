# 059 TLevel in team setup and caught list: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> not run separately (suite green at 0.18.0 release)
Result after work:    `luajit tests/run.lua` -> 281 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Team roster row shows TLevel, not ability | in-game check 1 | NOT-VERIFIED | needs user | | |
| R2 | Caught row shows TLevel, not NPC level | in-game check 2 | NOT-VERIFIED | needs user | | |
| R3 | Row TLevel = CompanionLevel | test_nickname "roster rows: the nickname is the name, ..." | OFFLINE | 281 passed, 0 failed | pass | 2026-11-29 |
| RF1 | Roster text fits 130 px (also deDE) | in-game check 1 | NOT-VERIFIED | needs user | | |
| RF2 | Caught text fits 60 px | in-game check 2 | NOT-VERIFIED | needs user | | |

## In-game checklist (things only the user can do)
- [ ] 1. `/reload`, open a team fight request (Fights view, challenge a member): each roster row reads `Lv<n> TLevel <n> a/d/s/v`, no ability, nothing cut off.
- [ ] 2. Companion box: hover a companion: the tooltip has a DLvl, a TLevel and an arena level line (the TLevel is the same number as in the guild panel); nothing cut off. (The Caught list this check was written for is gone since 202.)

## Accepted gaps
- none
