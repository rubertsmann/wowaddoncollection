# 170 Challenge duel champion: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 697 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 702 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | A companion duel against an NPC that ends with my side as winner counts +1; each NPC id once a week | test_challenge_tracker "a won NPC duel counts once; a loss, a draw, an abort and a player duel do not"; test_challenges "a won duel counts each NPC once; ..." | OFFLINE | 702 passed, 0 failed | pass | 2026-12-16 |
| R2 | A loss, a draw, an end without a winner, a player duel and an aborted duel count nothing | test_challenge_tracker "a won NPC duel counts once; ..." (loss, draw, no winner, no npc) | OFFLINE | 702 passed, 0 failed | pass | 2026-12-16 |
| R3 | Dungeon boss duels count like any NPC duel, only solo | grouped: test_challenge_tracker (grouped win: nothing); boss duels start through `Duels.StartNpc` (UI/DungeonDialogue.lua) with `session.npc` | OFFLINE (boss path READ-ONLY) | 702 passed, 0 failed | pass; boss in game | 2026-12-16 |
| R4 | The duelled set is per week, saved and sanitized like `talked` | test_challenges "a won duel counts each NPC once; ... the set survives a reload" (reload, garbage, old save, dev reset) | OFFLINE | 702 passed, 0 failed | pass | 2026-12-16 |
| R5 | Reaching 10 pays 40 AzeCoin and a common spellbook once. | test_challenges "a won duel counts each NPC once; 10 pay 40 AzeCoin and a common book; ..."; "the same book for everyone" | OFFLINE | 702 passed, 0 failed | pass | 2026-12-16 |
| R6 | entry appended with a start week, pools valid, text fits | "pools are valid", test_store_and_locale; text width in game | OFFLINE (width NOT-VERIFIED) | 702 passed, 0 failed | pass; width open | 2026-12-16 |
| RF1 | `DUEL_CHANGED` fires several times for one ended session | test_challenge_tracker "a won NPC duel counts once; ..." (same session fired twice) | OFFLINE | 702 passed, 0 failed | pass | 2026-12-16 |
| RF2 | a player duel (a guildmate's alt) | test_challenge_tracker "a won NPC duel counts once; ..." (no `session.npc`) | OFFLINE | 702 passed, 0 failed | pass | 2026-12-16 |
| RF3 | the winner is a side my input does not play | test_challenge_tracker "a won NPC duel counts once; ..." (empty `mySides`) | OFFLINE | 702 passed, 0 failed | pass | 2026-12-16 |

## In-game checklist (things only the user can do)
- [ ] `/ggd ch add duels10`, win a duel against an NPC: 1/10. Win again against the same NPC: no change. Lose to another: no change.
- [ ] Enter combat during a duel (it ends without a winner): no change.
- [ ] The task row shows name and progress without "..." (EN and DE).

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
