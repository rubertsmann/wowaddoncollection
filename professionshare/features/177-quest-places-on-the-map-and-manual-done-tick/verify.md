# 177 Quest places on the map and manual done tick: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 730 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 737 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | place rows: map icon, pin, chat line, greyed without position | pins: test_quest_progress "places carry their map pin"; map/pin itself: checklist 1 | OFFLINE (pins) / NOT-VERIFIED (map) | 737 passed | partly | 2026-12-18 |
| R2 | quest row: next place | test_quest_progress "places carry their map pin ..." | OFFLINE | 737 passed | pass | 2026-12-18 |
| R3 | zone -> world map by name | PickMap: test "the world map of a zone is picked by name"; the map list on this client: checklist 1 | OFFLINE / NOT-VERIFIED | 737 passed | partly | 2026-12-18 |
| R4 | moved place pins where the game showed it | test "a place the game showed elsewhere pins ..." | OFFLINE | 737 passed | pass | 2026-12-18 |
| R5 | tick box, override stored or removed, orange + tooltip | Set: tests "a tick by hand ...", "not done by hand ..."; look: checklist 2 | OFFLINE / NOT-VERIFIED | 737 passed | partly | 2026-12-18 |
| R6 | override counts in the Quests tab | test "a tick by hand counts in the popup and the Quests tab" | OFFLINE | 737 passed | pass | 2026-12-18 |
| R7 | override ends when the game's done answer changes | test "a tick by hand wins ... ends when the game changes" | OFFLINE | 737 passed | pass | 2026-12-18 |
| R8 | stored shape, sanitize, cap, schema 14 | test "broken saved data is repaired ..." | OFFLINE | 737 passed | pass | 2026-12-18 |
| RF1 | empty quest log after login keeps the tick | same test (log/nil keep it) | OFFLINE | 737 passed | pass | 2026-12-18 |
| RF2 | real progress ends the tick | same tests | OFFLINE | 737 passed | pass | 2026-12-18 |
| RF3 | zone map wins over other maps of the name | PickMap test | OFFLINE | 737 passed | pass | 2026-12-18 |
| RF4 | junk saved data dropped | sanitize test | OFFLINE | 737 passed | pass | 2026-12-18 |
| RF5 | no overlap of the new cells | test_quest_lines "popup cells stay inside their row and never overlap" | OFFLINE | 737 passed | pass | 2026-12-18 |

## In-game checklist (things only the user can do)
Game restart needed (new file in the TOC). `/console scriptErrors 1`.
- [ ] 1. `/ps` > Quests > open a line, open a quest: the "Starts at" row has a map icon at the right. Click it: the world
  map opens on that zone with the game's map pin at the NPC, and chat says "Map pin set: ...". A place without a
  position shows a greyed icon whose tooltip says no position is known. German client: the same.
- [ ] 2. The quest row's map icon (left of the rewards / red question mark): tooltip "Next: get the quest" (not taken)
  or "Next: turn it in" (in your log); click pins that place. A done quest shows no map icon.
- [ ] 3. Tick box at the left of a quest that is not done: click it. It turns orange and ticked, the name dims, the
  window's "x of y quests done" and the Quests tab's count go up; tooltip "Set by hand (the game says: not done)".
  `/reload`: still ticked. Click again: back to the game's answer (white, unticked).
- [ ] 4. A quest the game says is done: untick it: orange, unticked, counts go down.
- [ ] 5. No overlap in the quest rows (tick box, state icon, step, name, ready count, map icon, question mark, rewards),
  German too; no Lua errors.

## Accepted gaps
- none
