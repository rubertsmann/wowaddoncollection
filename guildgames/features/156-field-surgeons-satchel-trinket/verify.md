# 156 Field Surgeons Satchel trinket: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 747 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 758 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Catalog entry `surgeonSatchel`, group `trinkets`, kind `trinket`, `trinket = "fastMend"`, `stack = ... | test_items catalog guard (trinket kinds) + price test, locale test | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R2 | While worn (`Items.TrinketActive("fastMend")`), `Wounds.Pct` uses `Wounds.REGEN_PER_HOUR * 2` for ... | test_more_items "the Satchel doubles the recovery ..." (`Wounds.RegenPerHour` 25 -> 50) | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R3 | The rate changes from the moment the trinket is put on or taken off: recovery already earned is ... | test_more_items satchel test: settled before it goes on and before it comes off | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R4 | Wounds state text ("+{n}%/h", `Core/View/Model.lua:777`) shows the real rate. | READ-ONLY: `Core/View/Model.lua` reads `Wounds.RegenPerHour()` for "+{n}%/h" | READ-ONLY | code read; in game NOT-VERIFIED | open | 2026-12-17 |
| R5 | Only one trinket is worn: the Satchel and the Sleeping Bed exclude each other (existing slot). | the one trinket slot (`Items.Wear`), unchanged; test_items Sleeping Bed slot test | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF1 | Wearing the satchel must not apply the double rate to the hours before it was worn (settle first) | test_more_items satchel test: 35 after the first hour | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF2 | A companion with a critical need recovers nothing, satchel or not | test_more_items satchel test: hunger 1 stops it | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF3 | Selling/losing the satchel (count 0) | test_more_items satchel test: count 0 -> 25 | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |

## In-game checklist (things only the user can do)
- [ ] Buy and wear the satchel, look at a wounded companion's state text: "+50%/h"; after 12 minutes about +10%.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
