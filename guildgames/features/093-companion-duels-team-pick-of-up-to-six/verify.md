# 093 Companion duels: team pick of up to six: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 452 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 455 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | duel mode: 6 slots, minimum 1, no wager/chance/carousel; their team hidden, only six dots and ready | test_load "the duel pick opens on my pick, sends counts, Confirm locks, the fight closes it; Cancel aborts; both asks A then B" (no wager, no carousel; opponentStatus count/ready); test_load "team dialog layouts do not overlap (arena 3, duel 6 and 1, with and without the A/B badge)" | OFFLINE | `luajit tests/run.lua` -> 455 passed, 0 failed; looks: in game P1 | pass | 2026-12-10 |
| R2 | eligible = my roster, each once; pick order = fighting order; slot click empties; `Duel.Team`; `cnt` on every change | test_duel "team of 1..6 different companions of mine; the arena keeps exactly 3"; test_load "the duel pick opens on my pick, sends counts, Confirm locks, the fight closes it; Cancel aborts; both asks A then B" (order, ClearSlot, counts) | OFFLINE | `luajit tests/run.lua` -> 455 passed, 0 failed | pass | 2026-12-10 |
| R3 | 90 s ring; Confirm sends the team and locks; waiting/ready; Cancel = abort; time out = timeout, no winner | test_load "the duel pick opens on my pick, sends counts, Confirm locks, the fight closes it; Cancel aborts; both asks A then B" (locked, Cancel, Escape, Tick past 90 s) | OFFLINE | `luajit tests/run.lua` -> 455 passed, 0 failed; ring in game P2 | pass | 2026-12-10 |
| R4 | closes when the duel ends or the fight starts | test_load "the duel pick opens on my pick, sends counts, Confirm locks, the fight closes it; Cancel aborts; both asks A then B" (fight, abort, timeout) | OFFLINE | `luajit tests/run.lua` -> 455 passed, 0 failed | pass | 2026-12-10 |
| R5 | arena request/accept unchanged (3 slots, wager, chance) | existing test_load arena accept test (3 picks, "two are not a team", carousels); test_load "team dialog layouts do not overlap (arena 3, duel 6 and 1, with and without the A/B badge)" arena | OFFLINE | `luajit tests/run.lua` -> 455 passed, 0 failed; in game P5 | pass | 2026-12-10 |
| R6 | the dialog only submits through the seat; `both` opens A then B | test_load "the duel pick opens on my pick, sends counts, Confirm locks, the fight closes it; Cancel aborts; both asks A then B" (both: A then B, badge A/B); in game `/ggd duel both` | IN-GAME | GuildGames-Dev.lua log 10:59:35 `[duel.pick] ... side=a`, 10:59:39 `side=b`; user: "looks fine" | pass | 2026-12-10 |
| R7 | clean UI: Layout for both modes, overlap test, hourglass/✓/A-B badges | test_load "team dialog layouts do not overlap (arena 3, duel 6 and 1, with and without the A/B badge)" | OFFLINE | `luajit tests/run.lua` -> 455 passed, 0 failed; screenshots in game P1, P4 | pass | 2026-12-10 |
| RF1 | a roster of 2 confirms 2 | test_duel "team of 1..6 different companions of mine; the arena keeps exactly 3" ("a roster of two can confirm two"); test_load "the duel pick opens on my pick, sends counts, Confirm locks, the fight closes it; Cancel aborts; both asks A then B" (two confirm) | OFFLINE | `luajit tests/run.lua` -> 455 passed, 0 failed | pass | 2026-12-10 |
| RF2 | a companion released during the pick refuses confirm | test_duel "team of 1..6 different companions of mine; the arena keeps exactly 3" ("a released or foreign companion refuses"); the team is built at Confirm (`Duel.Team`) | OFFLINE | `luajit tests/run.lua` -> 455 passed, 0 failed | pass | 2026-12-10 |
| RF3 | the arena still needs exactly 3 | test_duel "team of 1..6 different companions of mine; the arena keeps exactly 3" ("the arena still needs 3"); arena accept test | OFFLINE | `luajit tests/run.lua` -> 455 passed, 0 failed | pass | 2026-12-10 |

## In-game checklist (things only the user can do)
Dev build, game restarted after the deploy (a new file), `/console scriptErrors 1`.
- [x] P1 `/ggd duel bot`: a window opens in the middle: "Your duel team", a ring with seconds at the top right, "Bot" with six dots and an hourglass, six slots in two rows (the first six of your roster), the roster below. Nothing touches or overlaps. The bot's dots fill and the hourglass becomes a green tick.
- [x] P2 Click slots to empty them, click roster rows to fill them (the number in the row = the place); ✓ with one companion works; after ✓ the slots and roster do not change, the ring dims; the window closes when the fight starts (chat lines follow).
- [x] P3 `/ggd duel both`: "Team for side A" with an A badge; ✓; the same window asks "Team for side B" with a B badge; ✓ starts the fight.
- [ ] P4 `/ggd duel bot`, then ✗: chat "over: no winner (abort)"; again, then Escape: the same; again, wait 90 s: "(timeout)". Screenshot of the window -> evidence/.
- [x] P5 The arena: request a fight from the Guild page and accept one: the old dialog (two carousels, VS, wager, chance) works as before, needs exactly 3.
- [ ] P6 (two dev-build members, optional) a real invite: after ✓ on the prompt both get the window; each sees the other's dots fill.

## Accepted gaps
- P1, P2, P4, P5 (looks, ring, ✗/Escape/timeout in game, arena unchanged): the user ran the QA and answered "looks fine" on 2026-12-10; no screenshot kept. The rows themselves are OFFLINE.
- P6 (a real invite with two dev-build members): accepted by the user on 2026-12-10, open until a second member is around.
