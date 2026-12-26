# 205 Main companion is the first in the party: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: 995 passed, 0 failed
Result after work: 997 passed, 0 failed (105 files), survivor balance 1 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Main = party place 1 | `test_companion_box` "the first of the party is the main companion" | OFFLINE | full suite | PASS | 2026-12-26 |
| R2 | The three games use it | `test_load` "every game with a companion plays with the first of the party" | OFFLINE | full suite | PASS | 2026-12-26 |
| R3 | A new main one is shown, also after a login | `test_companion_box` same test, `test_load` party view test | OFFLINE | full suite | PASS | 2026-12-26 |
| R4 | Paging does not change it | `test_companion_box` same test | OFFLINE | full suite | PASS | 2026-12-26 |
| R5 | Dot on place 1 | `test_load` party view test (dot); tooltips: LOOK | OFFLINE | full suite | PASS | 2026-12-26 |
| RF1 | Carousel on another companion | `test_load` games test | OFFLINE | full suite | PASS | 2026-12-26 |
| RF2 | The main one leaves, empty party | `test_companion_box` same test | OFFLINE | full suite | PASS | 2026-12-26 |
| LOOK | Dot, tooltips and models in the client | in-game checklist | NOT-VERIFIED | needs the user |  |  |

## In-game checklist (things only the user can do)
- [ ] 1. The gold dot is on place 1 and its tooltip says "Main companion". Drag another one there: the dot and the Companion view follow.
- [ ] 2. Page to another companion with the arrows, then /reload: the main companion is shown again.
- [ ] 3. Companion Dash shows the first of the party, also after paging the Companion view to another one.
- [ ] 4. Companion Surfer shows the first of the party.
- [ ] 5. Companion Survivor shows the first of the party on the tower.

## Accepted gaps
- none
