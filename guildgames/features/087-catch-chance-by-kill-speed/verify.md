# 087 Catch chance by kill speed: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 373 passed (before the new tests; old chance tests by health)
Result after work:    `luajit tests/run.lua` -> 378 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | curve 90% to 1 s, 20% at 3 s, malus, floor | test_azecaught "the chance falls linearly ..." + "rarity subtracts points ..." | OFFLINE | 378 passed, 0 failed | pass | 2026-12-08 |
| R2 | health does not count | test_azecaught "the roll uses the time to the death, not the health ..." | OFFLINE | 378 passed, 0 failed | pass | 2026-12-08 |
| R3 | Steady Hand 1.5 s | test_item_batch "charm effects on catches ..." | OFFLINE | 378 passed, 0 failed | pass | 2026-12-08 |
| R4 | plain ring, live colour while armed, no ping | test_load icon style block | OFFLINE | 378 passed, 0 failed | pass | 2026-12-08 |
| R4 | the ring visibly fades in the client | in-game checklist 3 | IN-GAME | user report 2026-12-08: "did that and looked good" | pass | 2026-12-08 |
| R5 | escape line + journal fields | in game: a slipped catch | IN-GAME | user report 2026-12-08: "confirmed manually" | pass | 2026-12-08 |
| R6 | creature name in the catch line | test_load catch-line block | OFFLINE | 378 passed, 0 failed | pass | 2026-12-08 |
| R7 | traps, dev chance command | test_items trap rewards; test_load runs `/gg caught chance` | OFFLINE | 378 passed, 0 failed | pass | 2026-12-08 |
| RF1 | negative time | test_azecaught Chance(-1) | OFFLINE | 378 passed, 0 failed | pass | 2026-12-08 |
| RF2 | late death | test_azecaught "too late" case | OFFLINE | 378 passed, 0 failed | pass | 2026-12-08 |
| RF3 | no ping storm | test_load icon style (pings = 0) | OFFLINE | 378 passed, 0 failed | pass | 2026-12-08 |
| RF4 | hidden name | test_load catch-line block (case 2) | OFFLINE | 378 passed, 0 failed | pass | 2026-12-08 |

## In-game checklist (things only the user can do)
- [x] 1. Deploy (`python tools/pipeline/deploy.py guildgames`), `/reload`. Throw and kill within 1 s: `/gg caught log 5 roll` shows `elapsed` < 1 and `chance=0.9000` (normal NPC).
- [x] 2. Throw and kill after about 2.5 s: chance about 0.37; if it slips, the chat line says the seconds.
- [x] 3. Before the throw the ring is plain; after the throw it starts green and turns red toward the end.
- [x] 4. Equip Steady Hand, kill about 1.3 s after the throw: chance 0.9000.
- [x] 5. The catch line names the creature (no "?").

## Accepted gaps
- none
