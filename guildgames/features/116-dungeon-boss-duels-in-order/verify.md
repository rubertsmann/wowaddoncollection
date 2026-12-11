# 116 Dungeon boss duels in order: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 626 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 632 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | order; open when all before are beaten; per character; never resets | test_dungeon_run "bosses open one after another; a win beats the open boss once; losses and gaps change nothing" | OFFLINE | 632 passed, 0 failed | pass | 2026-12-11 |
| R2 | Fight starts the duel of the open boss only | test_dungeon_dialogue "the ring's click opens the window; Fight starts the duel of the open boss only; leaving starts nothing" | OFFLINE | 632 passed, 0 failed | pass | 2026-12-11 |
| R2 | the duel starts in game | in-game checklist 1 | IN-GAME | user report 2026-12-11: "works as expected" (boss duel won with /ggd duel win) | pass | 2026-12-11 |
| R3 | boss last in its own team of its dungeon's trash, at its level | test_dungeon_run "the boss fights last in a team of its dungeon's trash ..." and "every shipped boss fights itself ..." | OFFLINE | 632 passed, 0 failed | pass | 2026-12-11 |
| R4 | boss +5, team +2 arena levels | test_dungeon_run team test (al = base + BOSS_BOOST / TEAM_BOOST) | OFFLINE | 632 passed, 0 failed | pass | 2026-12-11 |
| R5 | first win: boss coins, trophy, next boss opens; a loss changes nothing | test_dungeon_run "a dungeon boss pays the boss coins and its trophy ..." + order test | OFFLINE | 632 passed, 0 failed | pass | 2026-12-11 |
| R5 | the chat lines and the next boss in the ring after a win | UI/NpcDuelButton.lua FinishDungeon; in-game checklist 2 | IN-GAME | user report 2026-12-11: "works as expected" | pass | 2026-12-11 |
| R5 | a loss in game (checklist 3) | in-game checklist 3 | NOT-VERIFIED | needs the user | | |
| R6 | not in combat, not while a duel or game runs | Duels.StartNpc -> NpcDuels.Refusal (unchanged path); refusal printed (test_dungeon_dialogue "refused: busy") | OFFLINE | 632 passed, 0 failed | pass | 2026-12-11 |
| R7 | boss and team found in the library | test_dungeon_run (NoteTeam, NpcDuels.Finish learns the boss) | OFFLINE | 632 passed, 0 failed | pass | 2026-12-11 |
| T4 | a same-level trained team can win; no one-shots below the heavy hitters | test_dungeon_run "a trained team of the dungeon's level can beat Ragefire Chasm's first boss ..." (13 of 60 won at arena level 4) | OFFLINE | 632 passed, 0 failed | pass | 2026-12-11 |
| RF1 | a reload during the fight: no progress, no double reward | progress only in Finish at the duel's end; a session is not saved | READ-ONLY | Core/Minigames/DungeonRun.lua Finish | | |
| RF2 | a boss without model or fieldable type | test_dungeon_run "every shipped boss fights itself with at least one creature of its dungeon" | OFFLINE | 632 passed, 0 failed | pass | 2026-12-11 |
| RF3 | garbage progress sanitized, order intact | test_dungeon_run "stored progress is checked on load" + gap case | OFFLINE | 632 passed, 0 failed | pass | 2026-12-11 |
| RF4 | Fight twice | the second start is refused "busy" (Duels.Occupied); Finish pays once (Rewarded, beaten once) | OFFLINE | 632 passed, 0 failed | pass | 2026-12-11 |

## In-game checklist (things only the user can do)
- [x] 1. Game restart (new file in the TOC). In a dungeon: bubble -> ring -> next boss -> dialogue -> Fight: the duel
  view opens, the boss is the last creature of its team, its team are creatures of that dungeon.
- [x] 2. Win: chat "You won the trophy of ...", "You beat ...: coins and XP", "The way is open: next is ...", and the
  boss's line; reopen the ring: that boss green with a check, the next one glows.
- [ ] 3. Lose (or give up): "... won the duel." and the boss's line; the same boss stays next; Fight again works.
- [ ] 4. Fight while in combat or during another duel: a refusal line, no duel.

## Accepted gaps
- none
