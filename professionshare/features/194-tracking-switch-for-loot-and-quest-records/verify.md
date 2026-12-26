# 194 Tracking switch for loot and quest records: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 762 passed, 0 failed
Result after work: all test files, run in 8 parallel parts -> 770 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | off by default | test_tracking_switch "off by default", test_load | OFFLINE | 770 passed | ok | 2026-12-25 |
| R2 | nothing read or stored | test_tracking_switch "game events read and store nothing" | OFFLINE | 770 passed | ok | 2026-12-25 |
| R3 | no sync either way | test_tracking_switch "neither announced nor sent", "neither asked for nor stored" | OFFLINE | 770 passed | ok | 2026-12-25 |
| R4 | tooltip line gone | test_tracking_switch "item tooltips" | OFFLINE | 770 passed | ok | 2026-12-25 |
| R4 | hints and options page look right | checklist 1 and 2 | NOT-VERIFIED | needs the game | | |
| R5 | records kept, recipe drops work | test_tracking_switch, test_load | OFFLINE | 770 passed | ok | 2026-12-25 |
| R6 | on: as before | test_tracking_switch "both on", "same events are recorded", test_item_sources, test_quest_items | OFFLINE | 770 passed | ok | 2026-12-25 |
| RF1 | open pull ends | test_tracking_switch "the pull ends" | OFFLINE | 770 passed | ok | 2026-12-25 |
| RF2 | passing record not stored | test_tracking_switch "neither asked for nor stored" | OFFLINE | 770 passed | ok | 2026-12-25 |
| RF3 | recipe drops keep working | test_tracking_switch "recipe drop lines stay", test_load | OFFLINE | 770 passed | ok | 2026-12-25 |

## In-game checklist (things only the user can do)
- [ ] 1. `/reload`, `/ps options`: "Loot and quest tracking" is off, the two switches under Privacy and the tooltip switch
  under Recipe drops that belong to it are grey, no text overlaps.
- [ ] 2. The Quests tab and Misc Items > Drops say that tracking is off.
- [ ] 3. Loot a blue item or quest line item and talk to a quest NPC: no error; `/ps lootp` shows the same rev before and after.
- [ ] 4. Switch it on, loot again: `/ps lootp` shows a new rev.

## Accepted gaps
- none
