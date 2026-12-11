# 114 Dungeon detection and encounter database: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 641 passed, 0 failed (before T5)
Result after work:    `luajit tests/run.lua` -> 637 passed, 0 failed (the 4 stone tests removed with the code)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | detection by instance id, none for hidden/unknown, no raise on secrets | test_dungeons "inside a known instance ...", "the client facts ... every value secret"; in game 229 and 389 | IN-GAME | evidence/stones.md (Blackrock Spire 229, Ragefire Chasm 389) | pass | 2026-12-11 |
| R2 | database from cache | tools/encounter_db.py rerun with the roster | OFFLINE | log 17:38: `1524 encounter rows, ... 203 instances` | pass | 2026-12-11 |
| R6 | instance ids confirmed by visits | 229, 389 read in game; the other 17 dungeons are Classic map ids, unconfirmed | NOT-VERIFIED | evidence/stones.md | open: a visit with `/ggd dungeon` per dungeon | 2026-12-11 |
| RF1 | wrong model ids | 119 data guard; `/ggd dungeon models` | OFFLINE | 119 verify | pass (see 119) | 2026-12-11 |
| RF2 | wrong boss list | 119 reviewed list | OFFLINE | 119 verify | pass (see 119) | 2026-12-11 |
| RF3 | stone floors | n/a: the stone code is removed (T5) | READ-ONLY | spec Decisions | n/a | 2026-12-11 |
| RF4-RF6 | moved to 115-117 | see their verify.md | - | - | moved | 2026-12-11 |

## In-game checklist (things only the user can do)
- [ ] 1. In each dungeon you visit: `/ggd dungeon` says "inside <key>; shipped bosses <n>" (n > 0); the bubble shows.
  Any dungeon where it says "inside nil": report its "instance ... id" line.

## Accepted gaps
- R6 for dungeons nobody visits: needs the user's acceptance.
