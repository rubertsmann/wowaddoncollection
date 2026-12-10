# 100 Creature library: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 511 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 517 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | shipped file from live + dev data, game data only | test_creature_library "the shipped file loads ...", "... holds game data only ..."; generator run | OFFLINE | 517 passed; generator: 115 + 108 seen -> 200 creatures | pass | 2026-12-10 |
| R2 | fail-proof: broken entries alone, order-independent, version, no look = never fielded | test_creature_library "broken entries are dropped alone ..." | OFFLINE | 517 passed | pass | 2026-12-10 |
| R3 | learned part from every found NPC, language and class | test_creature_library "learned part ...", "a found NPC is learned ..."; in-game step 3 | OFFLINE / IN-GAME | 517 passed; user QA 2026-12-10 | pass | 2026-12-10 |
| R4 | queries Get/All/Pool/Pick, sorted | test_creature_library (all) | OFFLINE | 517 passed | pass | 2026-12-10 |
| R5 | fighter: same inputs same fighter, legal moves, engine takes it | test_creature_library "a fighter is the same ..." | OFFLINE | 517 passed | pass | 2026-12-10 |
| R6 | dev command | in-game steps 1-2 | IN-GAME | user QA 2026-12-10 ("everything looks fine") | pass | 2026-12-10 |
| RF1 | content update changes a creature: file stays, learned records new values | "learned part ..." (widens levels, fills gaps) | OFFLINE | 517 passed | pass | 2026-12-10 |
| RF2 | gone npc id stays a valid fighter | "a fighter is the same ..." (fighters need only data) | OFFLINE | 517 passed | pass | 2026-12-10 |
| RF3 | same npc in two languages: one entry, names per language | "broken entries ..." (Name), "learned part ..." | OFFLINE | 517 passed | pass | 2026-12-10 |
| RF4 | broken saved data dropped field by field | "learned part ..." (SanitizePersisted) | OFFLINE | 517 passed | pass | 2026-12-10 |
| RF5 | no display or type: known, never fielded | "broken entries ..." | OFFLINE | 517 passed | pass | 2026-12-10 |

## In-game checklist (things only the user can do)
Restart the game first (new files in the TOC), dev build.
- [x] 1. `/ggd creatures`: "shipped data version 1: 200 creatures (0 dropped as broken), 191 can be fielded; learned on this account: 0", then the lines by type and by level.
- [x] 2. `/ggd creatures 5300`: the shipped entry (level 44, display 3210, German name) and a fighter line with 4 moves.
- [x] 3. Target or fight a few creatures, then `/ggd creatures` again: the learned count grows; `/ggd creatures <their npc id>` shows a learned entry with class (WARRIOR, PALADIN, ...) and deDE name. After a /reload I can read `creatures.learned` from the dev saved data.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
