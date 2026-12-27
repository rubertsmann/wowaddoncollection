# 201 New Forever dungeons and boss dialogue: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> green (see log)
Result after work:    `luajit tests/run.lua` -> 993 passed, 1 failed (an unknown step in one test command); fixed, then test_load 42 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | dungeons recognised and listed | logic: `test_forever_dungeons`; in the game: checks 12 to 20 | NOT-VERIFIED | instance ids and order come from Questie and guides |  |  |
| R2 | 18 legendaries for the last two | `test_forever_dungeons` "the last two bosses have an own move" | OFFLINE | 9 passed, 0 failed | pass | 2026-12-26 |
| R3 | existing skill for every other boss | `test_forever_dungeons`, `test_boss_skill` | OFFLINE | 9 passed, 0 failed; 5 passed, 0 failed | pass | 2026-12-26 |
| R4 | catch gives the right book | `test_forever_dungeons` (each move has its book), `test_boss_skill` (the catch gives it) | OFFLINE | 9 passed, 0 failed; 5 passed, 0 failed | pass | 2026-12-26 |
| R5 | own lines | `test_forever_dungeons` "every boss has its own lines"; the 25 outdoor bosses: `test_boss_skill`, `test_npc_dialogue` | OFFLINE | 9 passed, 0 failed | pass | 2026-12-26 |
| R6 | shipped bosses follow the rule (rows in 197) | `test_boss_skill` | OFFLINE | 5 passed, 0 failed | pass | 2026-12-26 |
| R7 | full teams of the dungeon's own creatures | `test_forever_dungeons` "every boss leads a team"; fitting models in the game: check 24 | NOT-VERIFIED | team size and origin pass offline; most models are stand-ins |  |  |
| R8 | Onyxia's Lair | `test_forever_dungeons` "Onyxia's Lair is open"; in the game: checks 22 and 23 | NOT-VERIFIED | listed, recognised and playable offline |  |  |
| R9 | Hyjal Summit | `test_forever_dungeons` "Hyjal Summit is open"; in the game: checks 25 and 26 | NOT-VERIFIED | offline: listed, recognised, 13 full and different teams, every creature used (11 passed, 0 failed); instance id 2981 printed by the client; the user confirmed the bubble inside the raid ("worked as expected"); order, fights and models not checked |  |  |
| RF1 | boss without any move | `test_boss_skill` | OFFLINE | suite | pass | 2026-12-26 |
| RF2 | full book stack | `test_boss_skill` "a full stack of it keeps the catch" | OFFLINE | 5 passed, 0 failed | pass | 2026-12-26 |
| RF3 | Tor'Rel and Izha'Rel | Tor'Rel is the only one of the two in the data; how Izha'Rel behaves: check 20 | NOT-VERIFIED |  |  |  |
| RF4 | absent summoned and rare bosses | `test_forever_dungeons` "a boss can be challenged whether or not it is there" | OFFLINE | 9 passed, 0 failed | pass | 2026-12-26 |
| RF5 | instance ids | checks 12 to 20 | NOT-VERIFIED |  |  |  |

## In-game checklist (things only the user can do)
- [ ] In each new Forever dungeon: `/ggd dungeon record on`, walk through it and point at or target every boss, then `/reload`. Expected: `/ggd dungeon record list` names each boss with id, level and display id.
- [ ] The dungeon browser with 28 dungeons and Onyxia's Lair: no icon, name or count touches another one, also when you drag the map to every edge. The nine new dungeons are listed by level.
- [ ] Hall of Thanes, anywhere: the ring shows 4 bosses with a fitting model (Magmatus is still a stand-in and may look wrong or miss), the chat names a move for each. Run the command again for every boss's own lines.
- [ ] Ruins of Lordaeron, anywhere: the ring shows 7 bosses with a fitting model (the Lordaeron Captain is still a stand-in and may look wrong or miss), the chat names a move for each. Run the command again for every boss's own lines.
- [ ] Excavation Site: Wetlands, anywhere: the ring shows 4 bosses with a fitting model (the Highland Horror is still a stand-in and may look wrong or miss), the chat names a move for each. Run the command again for every boss's own lines.
- [ ] City of Dalaran, anywhere: the ring shows 8 bosses with a fitting model, the chat names a move for each. Run the command again for every boss's own lines.
- [ ] The Drowned City, anywhere: the ring shows 9 bosses with a fitting model (the Primeval Elemental and Deathless Marrow are still stand-ins and may look wrong or miss), the chat names a move for each. Run the command again for every boss's own lines.
- [ ] Krol'dok Stronghold, anywhere: the ring shows 7 bosses with a fitting model, the chat names a move for each. Run the command again for every boss's own lines.
- [ ] Alcaz Prison, anywhere: the ring shows 5 bosses with a fitting model, the chat names a move for each. Run the command again for every boss's own lines.
- [ ] Blackmaw Hold, anywhere: the ring shows 12 bosses with a fitting model, the chat names a move for each. Run the command again for every boss's own lines.
- [ ] The Shaper's Terrace, anywhere: the ring shows 11 bosses with a fitting model, the chat names a move for each. Run the command again for every boss's own lines.
- [ ] Hall of Thanes, inside: the bubble appears and its ring has the dungeon's bosses in the order you meet them. Target every boss, then `/reload`.
- [ ] Ruins of Lordaeron, inside: the bubble appears and its ring has the dungeon's bosses in the order you meet them. Target every boss, then `/reload`. A boss that is not there in this run (Viktor is summoned, the Captain is rare) can still be challenged from the ring.
- [ ] Excavation Site: Wetlands, inside: the bubble appears and its ring has the dungeon's bosses in the order you meet them. Target every boss, then `/reload`.
- [ ] City of Dalaran, inside: the bubble appears and its ring has the dungeon's bosses in the order you meet them. Target every boss, then `/reload`.
- [ ] The Drowned City, inside: the bubble appears and its ring has the dungeon's bosses in the order you meet them. Target every boss, then `/reload`.
- [ ] Krol'dok Stronghold, inside: the bubble appears and its ring has the dungeon's bosses in the order you meet them. Target every boss, then `/reload`.
- [ ] Alcaz Prison, inside: the bubble appears and its ring has the dungeon's bosses in the order you meet them. Target every boss, then `/reload`.
- [ ] Blackmaw Hold, inside: the bubble appears and its ring has the dungeon's bosses in the order you meet them. Target every boss, then `/reload`.
- [ ] The Shaper's Terrace, inside: the bubble appears and its ring has the dungeon's bosses in the order you meet them. Target every boss, then `/reload`. Tor'Rel fights beside Izha'Rel there: only Tor'Rel is in the ring, and Izha'Rel opens no second boss duel.
- [ ] Catching a new boss: the first boss gives the book of its common skill, the last one the book of its own move (run the command again).
- [ ] Onyxia's Lair, anywhere: it is open in the dungeon browser (the other raids are locked), its ring shows Onyxia with her model, the chat names Deep Breath. Run the command again for her lines.
- [ ] Onyxia's Lair, inside: the bubble appears with Onyxia in its ring. Fight her: four dragonkin come first, she comes last.
- [ ] A boss duel in any new Forever dungeon: five fitting creatures of that dungeon come first, the boss comes last. No model is missing or far too large. Target the creatures you meet, then `/reload`.
- [ ] Hyjal Summit, anywhere: it is open in the dungeon browser, its ring shows 13 bosses with a fitting model that do not touch each other, the chat names a move for each. Run the command again for every boss's own lines.
- [ ] Hyjal Summit, inside: the bubble appears and its ring has the raid's bosses in the order you meet them. In a duel five creatures of the raid come first, the boss last. Target every boss and creature you meet, then close the game completely (only that saves what the client learned about them).

## Accepted gaps
- R1, RF3, RF5 (and the stand-in models): the user had 1.24.0 released on 2026-12-26 knowing that they were not checked in
  the game. They stay open; the feature stays `verifying`.
