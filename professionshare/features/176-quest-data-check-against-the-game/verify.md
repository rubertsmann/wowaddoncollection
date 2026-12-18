# 176 Quest data check against the game: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 721 passed, 0 failed (2.13.0 release)
Result after work:    `luajit tests/run.lua` -> 730 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | quest screens recorded, tracked quests only | test_quest_check "only quests of the quest lines are recorded..." covers Record; reading the real screens (`Api.QuestScreen`) needs the game | OFFLINE (logic) / NOT-VERIFIED (client read) | suite line above | partly | 2026-12-18 |
| R2 | per-field merge, caps, oldest dropped | test_quest_check "...each screen sets its own fields", "...the record is capped" | OFFLINE | suite line above | pass | 2026-12-18 |
| R3 | conflicts and gaps per field | test_quest_check "giver and ender places...", "item counts, money and rewards", "a quest from an item..." | OFFLINE | suite line above | pass | 2026-12-18 |
| R4 | red question mark with tooltip | view: test "the quest row counts conflicts..."; the drawn mark needs the game (checklist 1) | OFFLINE (count) / IN-GAME (drawn, fake records) | user: "works as expected" (checklist 1) | pass | 2026-12-18 |
| R5 | panel like "More info" | rows: test "the panel lists data and game side by side..."; window needs the game (checklist 2) | OFFLINE (rows) / IN-GAME (window, fake records) | user: "works as expected" (checklist 2) | pass | 2026-12-18 |
| R6 | gaps fill places, rewards, money | test "the quest row counts conflicts, gaps fill places and rewards" | OFFLINE | suite line above | pass | 2026-12-18 |
| R7 | compared against the loaded data | Compare reads QuestLines each time (tests swap the dataset) | READ-ONLY | QuestCheck.Compare | reasoned | 2026-12-18 |
| R8 | nothing sent | no Sync/Communication code touches qseen | READ-ONLY | grep qseen: Store, QuestCheck, QuestLineView, DevProbe | reasoned | 2026-12-18 |
| RF1 | item-started quest | test "a quest from an item and a quest without places" | OFFLINE | | pass | 2026-12-18 |
| RF2 | partial lists not recorded | test "a list the client could not read whole keeps the earlier one" | OFFLINE | | pass | 2026-12-18 |
| RF3 | walking NPC / unknown zone name | test "giver and ender places..." (2.2 % apart, unknown zone) | OFFLINE | | pass | 2026-12-18 |
| RF4 | rewards in another order | test "only quests of the quest lines..." (rewards swapped, no conflict) | OFFLINE | | pass | 2026-12-18 |
| RF5 | broken saved data | test "broken saved data is repaired..." and the schema 12 migration test | OFFLINE | | pass | 2026-12-18 |

## In-game checklist (things only the user can do)
Restart the game first (two new files in the TOC).
- [x] 1. (user: "works as expected", 2026-12-18) `/psd fake qdiff` -> chat lists 3 quest ids. Open the Quests flap and the line: those quests (of your class and faction) show a red question mark left of the rewards; hovering says how many fields differ.
- [x] 2. (user: "works as expected", 2026-12-18) Click a red question mark -> the "Differences to the game" panel opens above the quest window: quest name and id at the top, per difference the field (yellow), "Data: ..." and "Seen in game: ..." (red) with the time on the right. Hovering a "Needs" row shows the item tooltip.
- [x] 3. (user: "works as expected", 2026-12-18) `/psd fake remove` -> the marks disappear (the panel, if open, shows "Not seen in the game yet.").
- [ ] 4. Real screens: talk to the giver of a quest of the line (open the offer, no need to accept), then `/reload` and check `ProfessionShare-Dev.lua` for `qseen` with that quest id, giver npc, zone and position. If the data matches, no mark appears.
- [ ] 5. `/console scriptErrors 1`: no Lua errors while opening quest offers, hand-ins and the panel.

## Accepted gaps
- none yet
