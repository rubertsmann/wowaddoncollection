# 121 Dungeon boss dialogue: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 622 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 626 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | generic DUNGEON lines or own lines; name, player, level, dungeon filled | test_dungeon_dialogue "generic lines fill name, player, level and the dungeon; every variant is filled; own lines win", "a boss is a dialogue NPC ..." | OFFLINE | `GG_TEST=dungeon_dialogue` -> 4 passed, 0 failed | pass | 2026-12-11 |
| R1 | the window shows the boss portrait, name and pages in game | in-game checklist 1-2 | IN-GAME | user report 2026-12-11: "full dialogue worked" | pass | 2026-12-11 |
| R2 | Fight starts the duel (stand-in line until 116); leave starts nothing | test_dungeon_dialogue "the ring's click opens the window; Fight starts the duel or says it comes later; leaving starts nothing"; test_dungeon_ring click row | OFFLINE | 626 passed, 0 failed | pass | 2026-12-11 |
| R2 | Fight line in game; leave / Escape / combat start nothing | in-game checklist 3 | IN-GAME | user report 2026-12-11: "1. worked" | pass | 2026-12-11 |
| R3 | a line after the duel, won / lost, own or generic | test_dungeon_dialogue (DungeonAfterLine, SayAfter) | OFFLINE | 626 passed, 0 failed | pass (caller is 116) | 2026-12-11 |
| R4 | data check passes; chrome DE; lines English | test_npc_dialogue "the shipped data file has no problems", test_dungeon_dialogue Check row | OFFLINE | 626 passed, 0 failed | pass | 2026-12-11 |
| RF1 | no raw placeholder: {team}/{count} rejected in dungeon lines, {dungeon} rejected outside dungeon bosses | test_dungeon_dialogue "Check wants the DUNGEON section and allows {dungeon} only for dungeon bosses" | OFFLINE | 626 passed, 0 failed | pass | 2026-12-11 |
| RF2 | a page cut off | the 200-character page limit of NpcDialogue.Check; German client in game (checklist 4) | IN-GAME | user report 2026-12-11: "fit in a german client" | pass | 2026-12-11 |

## In-game checklist (things only the user can do)
- [x] 1. In a dungeon (e.g. Ragefire Chasm or Blackrock Spire), open the ring from the bubble, click the glowing next boss:
  the ring closes, the dialogue window shows the boss's portrait and name, the dungeon's name in the text, no `{...}`.
- [x] 2. Page through with the arrow; the last page shows "> Stand aside, or fall!" and "> Not yet. I will be back.".
- [x] 3. Fight: a chat line "<boss> is next. The boss duels come in a later version." Leave / Escape / X: nothing in chat.
- [x] 4. German client: the window fits, the boss and dungeon names are German (the lines stay English).

## Accepted gaps
- none
