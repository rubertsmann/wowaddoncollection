# 202 Party order from the library: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: 934 passed, 0 failed
Result after work: 935 passed, 0 failed (balance test in its own run)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence | Result | Date |
|---|---|---|---|---|---|---|
| R1 | No Caught section, Seen is the default | `test_load` TOC test, `test_azecaught` Seen rows | OFFLINE | full suite: 935 passed, 0 failed | PASS | 2026-12-26 |
| R2 | Box symbol button opens and closes the party view | `test_load` "the party view from the library orders only", TOC test (click, bar overlap) | OFFLINE | full suite: 935 passed, 0 failed | PASS | 2026-12-26 |
| R3 | Only the upper part, no overlap | `test_companion_box` layout (all modes), party view test | OFFLINE | full suite: 935 passed, 0 failed | PASS | 2026-12-26 |
| R4 | Drop swaps two places, both views | `test_companion_box` "reorder swaps two places", `test_load` "the party view from the library orders only" | OFFLINE | full suite: 935 passed, 0 failed | PASS | 2026-12-26 |
| R5 | No box move, no release | `test_companion_box` party view test, `test_load` "the party view from the library orders only" | OFFLINE | full suite: 935 passed, 0 failed | PASS | 2026-12-26 |
| R6 | Menu: Rename and Details only | `test_load` "the party view from the library orders only" | OFFLINE | full suite: 935 passed, 0 failed | PASS | 2026-12-26 |
| R7 | Refusals and close rules (combat, NPC dialog) | `test_load` "the party view from the library orders only"; duel: existing box test, same guard | OFFLINE | full suite: 935 passed, 0 failed | PASS | 2026-12-26 |
| R8 | Full box unchanged | `test_load` "the companion box opens at the innkeeper" | OFFLINE | full suite: 935 passed, 0 failed | PASS | 2026-12-26 |
| R9 | Look into the box, read-only | `test_load` "the party view from the library orders only", layout test | OFFLINE | full suite: 935 passed, 0 failed | PASS | 2026-12-26 |
| RF1 | Mode change leaves nothing over | `test_load` "the party view from the library orders only" | OFFLINE | full suite: 935 passed, 0 failed | PASS | 2026-12-26 |
| RF2 | Drop where ring or gate would be | `test_companion_box` party view test | OFFLINE | full suite: 935 passed, 0 failed | PASS | 2026-12-26 |
| RF3 | Combat during a drag | `test_load` "the party view from the library orders only" | OFFLINE | full suite: 935 passed, 0 failed | PASS | 2026-12-26 |
| RF4 | Carousel follows a move (a new first one is shown since 205) | `test_companion_box` reorder, `test_load` "the party view from the library orders only" | OFFLINE | full suite: 935 passed, 0 failed | PASS | 2026-12-26 |
| RF5 | Open release question or menu at a mode change | `test_load` "the party view from the library orders only" | OFFLINE | full suite: 935 passed, 0 failed | PASS | 2026-12-26 |
| LOOK | How it looks and drags in the client (texts fit, portraits, belt stays put) | in-game checklist | NOT-VERIFIED | needs the user |  |  |

## In-game checklist (things only the user can do)
- [ ] 1. Library tab: box symbol first in the row, then Seen and Duels. Click: only the belt with the party shows.
- [ ] 2. Drag the last companion onto place 1: the two swap; the carousel follows and shows the new first one (its main companion, feature 205).
- [ ] 3. Drop a companion outside the sockets: it snaps back. Right click: only Rename and Details.
- [ ] 4. Spyglass: the box shows below, the belt does not move. Drag a boxed one: refused with a chat line. Spyglass again: hidden.
- [ ] 5. Get into combat with it open: it closes. Click the symbol in combat: refused with a chat line.
- [ ] 6. At an innkeeper open the box: ring, sort and release gate are there and work, a drop on a party member swaps.
- [ ] 7. German client: tooltips, title and the hint under the list fit.

## Accepted gaps
- none
