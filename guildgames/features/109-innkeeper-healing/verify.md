# 109 Innkeeper healing: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 568 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 573 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Innkeeper recognised by the binder icon 132052 | test_innkeeper "the hearthstone option marks an innkeeper"; test_load "innkeeper tab at the dialog" (stub `C_GossipInfo`); the icon itself is IN-GAME from feature 107 | OFFLINE | 573 passed, 0 failed | pass | 2026-12-11 |
| R2 | Tab on the right edge, tooltip with counts, hides on close, only with companions | test_load (no companions: none; vendor: none; GOSSIP_CLOSED hides; tooltip counts; layout); in-game checklist | IN-GAME | user report "works as expected" | pass | 2026-12-11 |
| R3 | Click opens the dialogue window; hurt/fainted: pages + heal/leave; well: one reply | test_innkeeper conversations; test_load (click opens, replies, the well conversation) | OFFLINE | same run | pass | 2026-12-11 |
| R4 | Heal: full health, chat line, sound, particles | test_load (everyone at 100, chat line with the count, a burst per step); sound only in game | OFFLINE | same run | pass | 2026-12-11 |
| R4b | Parade: dead pose, then up; at most 1 s each, at most 6; skip | test_innkeeper parade order and cap; test_load (timers, close, skip); in-game checklist | IN-GAME | user report "works as expected" | pass | 2026-12-11 |
| R5 | Generic conversation; the NPC duel dialogue unchanged | test_load NPC dialogue tests and the boss duel UI test still pass; the new test opens /ggd npcdialog through the conversation | OFFLINE | same run | pass | 2026-12-11 |
| R6 | INNKEEPER data section, checked | test_innkeeper "own lines win ... the data check covers it"; test_npc_dialogue shipped-data check | OFFLINE | same run | pass | 2026-12-11 |
| R7 | Free; fainted revived | test_load (a fainted companion back at 100, no coins involved) | OFFLINE | same run | pass | 2026-12-11 |
| R8 | `/ggd innheal [wound]` | test_load | OFFLINE | same run | pass | 2026-12-11 |
| R9 | Offline tests | tests/test_innkeeper.lua (4 tests) + 1 test_load test | OFFLINE | same run | pass | 2026-12-11 |
| RF1 | Dialog straight into the vendor window: no tab | READ-ONLY: only GOSSIP_SHOW shows the tab | READ-ONLY | code | - | 2026-12-11 |
| RF2 | Gossip closes while the healing dialogue is open | READ-ONLY: the window is independent of GossipFrame; Heal needs no dialog | READ-ONLY | code | - | 2026-12-11 |
| RF3 | GetOptions nil, secret or throwing | test_load (an erroring GetOptions: no tab, no error); `Api.GossipOptions` passes every value through NotSecret | OFFLINE | same run | pass | 2026-12-11 |
| RF4 | Reskinned or moved GossipFrame | the tab is anchored to the dialog and placed from its live width | READ-ONLY | code | - | 2026-12-11 |
| RF5 | Healing during a duel refused | test_load ("Finish the duel first.") | OFFLINE | same run | pass | 2026-12-11 |
| RF6 | Model without cheer or death pose | `ModelView.Pick` falls back to standing; the timers step regardless | READ-ONLY | code | - | 2026-12-11 |
| RF7 | Window closed mid-parade | test_load (skip, then the old timers touch nothing) | OFFLINE | same run | pass | 2026-12-11 |

## In-game checklist (things only the user can do)
Restart the game first (two new files). `/console scriptErrors 1`.
- [x] `/ggd wounds random`, then talk to an innkeeper: a green rest tab on the right edge of the dialog, below its close button, touching nothing; its tooltip says "Rest your companions" and how many are wounded and fainted.
- [x] Talk to a vendor or flight master who is not an innkeeper: no tab.
- [x] Click the tab: the dialogue window shows the innkeeper's portrait and name and talks about your fainted companion; on the last page "Please, tend to my companions." and "Not now, thank you.".
- [x] "Not now": the window closes, the companions stay wounded.
- [x] Open it again, heal: the chat line "{innkeeper}: your companions are rested (n).", a sound; each healed companion lies in the portrait, then gets up (cheers) with green sparkles, about 1 s each; the window closes after the last. All health bars and the ring are gone.
- [x] `/ggd innheal wound`, heal, click the window during the parade: it closes at once.
- [x] `/ggd innheal` with everyone healthy: a "well rested" page with only "Thank you, goodbye.".

## Accepted gaps
- none yet
