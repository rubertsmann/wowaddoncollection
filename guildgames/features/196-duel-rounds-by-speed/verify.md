# 196 Duel rounds by speed: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 960 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 984 passed, 1 failed (stale dev TOC, cleared by the deploy after it: test_load 42 passed, 0 failed)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | choice hidden until both are in; order by commitment | test_duel_session, test_duel_remote | OFFLINE | suite, see log | pass | 2026-12-26 |
| R2 | order groups, speed, tie roll equal on both clients | test_duel_rounds | OFFLINE | suite, see log | pass | 2026-12-26 |
| R3 | every move has a speed, shown on button and tooltip | test_duel_catalog, test_duel_rounds, test_duel_view_model | OFFLINE | suite, see log | pass | 2026-12-26 |
| R4 | fainted or forced out companion loses its turn; both replace | test_duel_rounds | OFFLINE | suite, see log | pass | 2026-12-26 |
| R5 | action not allowed any more: lost, no cooldown, item kept | test_duel_rounds | OFFLINE | suite, see log | pass | 2026-12-26 |
| R6 | stunned or charging side is not asked | test_duel_session | OFFLINE | suite, see log | pass | 2026-12-26 |
| R7 | view: has chosen, who acts first and why | test_duel_view_model, test_load (layout) | OFFLINE | suite, see log | pass | 2026-12-26 |
| R8 | bot never sees the other choice | test_duel_rounds | OFFLINE | suite, see log | pass | 2026-12-26 |
| R9 | one times out: loses; both: no winner | test_duel_session, test_duel_remote | OFFLINE | suite, see log | pass | 2026-12-26 |
| R10 | balance limits; +25% speed wins 55 to 65% | test_duel_balance | OFFLINE | suite, see log | pass | 2026-12-26 |
| R11 | DLvl with speed; level L = DLvl L; fallback | test_duel_level | OFFLINE | suite, see log | pass | 2026-12-26 |
| R12 | same number everywhere | test_duel_level, test_companion_box | OFFLINE | suite, see log | pass | 2026-12-26 |
| R13 | texts EN and DE | test_store_and_locale | OFFLINE | suite, see log | pass | 2026-12-26 |
| RF1 | slower side's block, Purity, counter | test_duel_rounds | OFFLINE | suite, see log | pass | 2026-12-26 |
| RF2 | control landing first costs exactly one turn | test_duel_rounds | OFFLINE | suite, see log | pass | 2026-12-26 |
| RF3 | crossing, overtaking, lost, repeated, paused messages | test_duel_remote, test_duel_pause | OFFLINE | suite, see log | pass | 2026-12-26 |
| RF4 | double faint, also as last companions | test_duel_rounds | OFFLINE | suite, see log | pass | 2026-12-26 |
| RF5 | modified client | test_duel_remote | OFFLINE | suite, see log | pass | 2026-12-26 |
| RF6 | two hits in a row are no one-shot | test_dungeon_run, test_duel_balance | OFFLINE | suite, see log | pass | 2026-12-26 |
| RF7 | no caller without speed | test_duel_level | OFFLINE | suite, see log | pass | 2026-12-26 |

## In-game checklist (things only the user can do)
- [ ] Stage 1: NPC duel: choose, both actions play in speed order; block against a faster NPC still halves the hit
- [ ] Stage 1: speed and move speed icons readable, nothing overlaps, tooltips explain the order
- [ ] Stage 2: two clients: "has chosen" appears without the action; both see the same order and result
- [ ] Stage 2: one side lets the time run out; combat pause while only one side has chosen
- [ ] Stage 3: a beast's DLvl is higher than before, an undead's lower; the same number on box, plate and team picker
- [ ] Stage 3: German client: DLvl, clock, block and item texts mention Tempo or the order

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
