# 178 Quest item loot places on the map: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 737 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 741 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | quest items counted whatever quality | test_quest_item_places "quest line items count whatever their quality" | OFFLINE | 741 passed, 0 failed | pass | 2026-12-18 |
| R1 | real loot line of a white quest item | in-game checklist 1 | NOT-VERIFIED | needs the user | | |
| R2 | normalized place, shared like drops | same test (key m1451:42:22); sync unchanged (test_item_sources) | OFFLINE | 741 passed | pass | 2026-12-18 |
| R3 | item row pin = newest loot with a position | "the latest pin is the newest loot with a map position", "item row and More info carry pins" | OFFLINE | 741 passed | pass | 2026-12-18 |
| R4 | More info lines carry pins, icon in its own cell | "item row and More info carry pins", "map cell sits between text and count" | OFFLINE | 741 passed | pass | 2026-12-18 |
| R4 | click pins the world map | in-game checklist 2, 3 | NOT-VERIFIED | needs the user | | |
| R5 | no icon without a position | instance place without pin in the merge test | OFFLINE | 741 passed | pass | 2026-12-18 |
| RF1 | unknown quality quest item counts | Counted(SAMPLE, nil) | OFFLINE | 741 passed | pass | 2026-12-18 |
| RF2 | white non-quest item not counted | Counted(GREY, 1) == false, NoteSlots skips it | OFFLINE | 741 passed | pass | 2026-12-18 |
| RF3 | newest is an instance -> pin the newest with position | LatestPin with i509 newer | OFFLINE | 741 passed | pass | 2026-12-18 |
| RF4 | shipped places never "latest" | LatestPin(FANG) with dataset f only | OFFLINE | 741 passed | pass | 2026-12-18 |
| RF5 | no overlap | test_quest_lines popup cells test (item map cell), test_item_info_view cells test | OFFLINE | 741 passed | pass | 2026-12-18 |

## In-game checklist (things only the user can do)
- [ ] 1. `/console scriptErrors 1`. Loot a quest line item (e.g. the Silithus sample) from a creature. `/ps lootp` lists it
  with a place `m<map>:<x>:<y>`.
- [ ] 2. Quests > the line > open the quest: the item row has a map icon under its source icon; hover shows "Last looted
  here", the place and the time; click opens the world map with the pin and prints "Map pin set: ...".
- [ ] 3. Right-click the item > More info: the Drops line "Silithus x, y" has a map icon left of the count; click pins it.
  Nothing overlaps.
- [ ] 4. An item row of a crafted or sold item without loot shows no map icon; a drop item nobody looted shows a greyed
  one with "Nobody in the guild has looted it outside an instance yet."

## Accepted gaps
- none
