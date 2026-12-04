# 073 Trainers table: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 510 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 518 passed, 0 failed (after B012)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | rows per trainer and profession from found records + dataset, columns | test_trainers_table "one row per trainer and profession ...", "the shipped dataset's trainers ..." | OFFLINE | suite 517 passed | pass | 2026-12-04 |
| R1 | the mode shows and draws in game | in-game checklist 1 | IN-GAME | user: "works fine" (2026-12-04) | pass | 2026-12-04 |
| R2 | profession from the index; unknown entries merged into the trainer's profession, "?" only without one | tests "an entry the index does not know counts for the trainer's one profession ..." and "a trainer of whom only unknown entries are known keeps a ? row" (B012) | OFFLINE | suite 518 passed | pass | 2026-12-04 |
| R3 | every column sorts, default profession A-Z | test "the Misc mode, its columns and default sort" | OFFLINE | suite 517 passed | pass | 2026-12-04 |
| R4 | profession multiselect, stale keys, search | test "profession filter, stale keys ignored, search ..." (logic); menu in-game checklist 2 | OFFLINE (logic) / IN-GAME (menu) | suite 517 passed; user: "works fine" (2026-12-04) | pass | 2026-12-04 |
| R5 | recipes on select and in the tooltip, by skill then name | test "recipes of a row sorted by skill then name ..." (order); display in-game checklist 3 | OFFLINE (order) / IN-GAME (display) | suite 517 passed; user: "works fine" (2026-12-04) | pass | 2026-12-04 |
| R6 | npc and finder names escaped; mine marked | test "peer npc names are escaped ..." and "... first finder" (mine) | OFFLINE | suite 517 passed | pass | 2026-12-04 |
| R7 | Found by = earliest; dataset trainer empty | tests "... first finder", "the shipped dataset's trainers ..." | OFFLINE | suite 517 passed | pass | 2026-12-04 |
| RF1 | one trainer, two finders -> one row | test "... recipes of every finder merged, first finder" | OFFLINE | suite 517 passed | pass | 2026-12-04 |
| RF2 | unknown entry beside a known profession: one row (was two: moved to bug B012) | the B012 tests | OFFLINE | suite 518 passed | pass | 2026-12-04 |
| RF3 | escaped npc name | test "peer npc names are escaped ..." | OFFLINE | suite 517 passed | pass | 2026-12-04 |
| RF4 | no place -> "#id", empty Where | test "peer npc names are escaped, a trainer without a place shows its id" | OFFLINE | suite 517 passed | pass | 2026-12-04 |
| RF5 | stale profession filter ignored | test "profession filter, stale keys ignored ..." | OFFLINE | suite 517 passed | pass | 2026-12-04 |

## In-game checklist (things only the user can do)
- [x] 1. Open a profession trainer's window once (any trainer), then `/psd` -> Misc Items -> "Trainers": a row for that
      trainer with profession, zone and coordinates, recipe count, skill range, you as Found by (green).
- [x] 2. "Professions" menu lists the professions with trainer counts; checking one filters; "Show all" clears. Switching
      to "Professions" or "Reputation" mode hides this menu.
- [x] 3. Select the row: the recipes with skill under the table; hover: the list in the tooltip (at most 20 + "+n more").

## Accepted gaps
- none (the in-game rows rest on the user's report "works fine" after the B012 fix, 2026-12-04)
