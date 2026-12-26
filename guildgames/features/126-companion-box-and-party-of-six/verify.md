# 126 Companion box and party of six: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> all passed (1.10.0 suite)
Result after work:    `luajit tests/run.lua` -> 658 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence | Result | Date |
|---|---|---|---|---|---|---|
| R1 | party = active list, box frozen | test_companion_box "a box companion fills a free socket…", "reorder… storing… refusals" | OFFLINE | 658 passed, 0 failed | pass | 2026-12-13 |
| R2 | no migration, one-time hint | test_companion_box "the introduction runs once per character, with the counts"; load test `Introduce` once | OFFLINE | 658 passed, 0 failed | pass | 2026-12-13 |
| R3 | opens only at innkeeper, refusals, closes | test_load "the companion box opens at the innkeeper, refuses in a duel… closes with the dialog" | OFFLINE (stubs) | 658 passed, 0 failed | pass; in-game feel open | 2026-12-13 |
| R4 | ring of 3D portraits, sockets, pages | test_companion_box "the window layout has no overlap…"; test_model_view | OFFLINE (layout) | 658 passed, 0 failed | in-game look NOT-VERIFIED | 2026-12-13 |
| R5 | drag and drop swap/store/reorder | test_companion_box "dropping on a party member swaps them…", "drop targets and what a drop does"; test_load box test | OFFLINE | 658 passed, 0 failed | drag feel NOT-VERIFIED | 2026-12-13 |
| R6 | release gate + menu with confirm | test_load box test (AskRelease, Cancel, ConfirmRelease) | OFFLINE (stubs) | 658 passed, 0 failed | pass | 2026-12-13 |
| R7 | sort toggle saved | test_companion_box "the sorts… are stable; NextBoxSort cycles" | OFFLINE | 658 passed, 0 failed | pass | 2026-12-13 |
| R8 | Caught list read-only, markers | test_load (panel builds without buttons), comment/locale tests | OFFLINE (stubs) | 658 passed, 0 failed | look NOT-VERIFIED | 2026-12-13 |
| R9 | party-only views | test_azecaught_multi, test_load pick prompt test, test_companion_box rest test | OFFLINE | 658 passed, 0 failed | pass | 2026-12-13 |
| R10 | catch/restore into party or box | test_companion_box "a full party sends a catch and a restore code into the box"; test_azecaught_multi "a new catch joins the party while it has room…" | OFFLINE | 658 passed, 0 failed | pass | 2026-12-13 |
| R11 | innkeeper heal fills needs, party only | test_companion_box "the innkeeper's rest heals the party and fills every need; the box is not touched" | OFFLINE | 658 passed, 0 failed | pass | 2026-12-13 |
| R12 | guild record/protocol unchanged | no message change; existing roster/protocol tests | OFFLINE | 658 passed, 0 failed | pass | 2026-12-13 |
| R13 | UI rules, pure layout | test_companion_box layout overlap test | OFFLINE | 658 passed, 0 failed | particles NOT-VERIFIED | 2026-12-13 |
| R14 | auto team, noparty | test_load "my pick prompt sends the party at once…"; test_companion_box "an NPC duel without a party is refused noparty" | OFFLINE | 658 passed, 0 failed | guild duel vs 1.10 client MULTI-CLIENT open | 2026-12-13 |
| RF1 | training stops on swap, tooltip warns | test_companion_box swap test, tooltip test | OFFLINE | 658 passed, 0 failed | pass | 2026-12-13 |
| RF2 | shown one boxed -> next shown | test_companion_box swap/store tests | OFFLINE | 658 passed, 0 failed | pet view in game NOT-VERIFIED | 2026-12-13 |
| RF3 | close mid-drag | test_load box test (GOSSIP_CLOSED closes) | OFFLINE (stubs) | 658 passed, 0 failed | in game NOT-VERIFIED | 2026-12-13 |
| RF4 | 200+ box, stable sort | layout test (many pages), sort test | OFFLINE | 658 passed, 0 failed | pass | 2026-12-13 |
| RF5 | full party + dungeon boss catch -> box | R10 rule shared by DungeonCatch | READ-ONLY | - | NOT-VERIFIED | |
| RF6 | downgrade sees same shape | no stored shape change | READ-ONLY | - | NOT-VERIFIED | |
| RF7 | guild duel against 1.10 client | needs two clients | NOT-VERIFIED | - | needs a second guild member | |

## In-game checklist (things only the user can do)
- [ ] /reload after deploy: one chat hint "the box opens at an innkeeper" with party/box counts, once only.
- [ ] Innkeeper: the box tab shows under the rest tab; a click opens the box: 6 sockets on top, ring below, all icons drawn (sort, page arrows, gate).
- [ ] Drag box -> empty socket (joins), box -> full socket (swap), socket -> socket (order), socket -> ring (store); an invalid drop shakes; the ghost follows the cursor.
- [ ] Right-click a portrait: Release (confirm, burst), Rename, Details. Drop on the gate asks first.
- [ ] Walk away / close the gossip mid-drag: the box closes, nothing moves.
- [ ] Rest tab heal: party health and all four needs at 100 %, box companions unchanged.
- [ ] NPC duel: no pick window, the party fights in order; empty party -> refusal line pointing to the innkeeper.
- [ ] Library tab: there is no Caught list (replaced by the box symbol in 202); a click on the symbol shows the party, and nothing can be released there.
- [ ] German client: every new string translated, nothing cut off.

## Accepted gaps
- none yet
