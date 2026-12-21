# 191 Survivor live relation map in game and web: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 825 passed, 0 failed (after T1-T4)
Result after work:    `luajit tests/run.lua` -> 826 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Families, synergies, path links in TS | tests/test_survivor_relations.lua (family coverage, synergy keys) + generator counts | OFFLINE | "826 passed, 0 failed"; generator "35 abilities, 11 families, 6 elements" | pass | 2026-12-21 |
| R2 | Graph + LiveState model | tests/test_survivor_relations.lua (live-state cases, adds/drop edges) | OFFLINE | "826 passed, 0 failed" | pass | 2026-12-21 |
| R3 | WoW map button in card menu, overlay, closes on pick/Escape | tests/test_load.lua (button shown, Toggle, Choose hides) + in-game checklist | IN-GAME | user: "works ingame as expected" (2026-12-21) | pass | 2026-12-21 |
| R4 | Web map from the model, no pause on open | browser localhost:8765 | IN-GAME (browser) | clock 0:08 -> 0:09 with the map open; 95 links, flamesnake lights the drop link | pass | 2026-12-21 |
| R5 | Dots on lit links + flash per strike, both hosts | browser + in-game checklist | IN-GAME | browser: 6 pings in 2 s; user in-game confirmation | pass | 2026-12-21 |
| R6 | Overlay fits, no label overlap | tests/test_survivor_relations.lua overlay layout test (<= 520x560, nodes 6 apart, badges inside) | OFFLINE | "826 passed, 0 failed" | pass | 2026-12-21 |
| R7 | Lua vs JS LiveState equal | View.ParityLines adds LiveState per step; npm test (golden.mjs) vs tests/fixtures/survivor_menus.lua | OFFLINE | "the web build shows the same menus as the addon build (100 walks)"; walks take all 6 paths (flamesnake 259 steps) | pass | 2026-12-21 |
| RF1 | Pick while map open closes map, no OnUpdate left | tests/test_load.lua (Choose -> map hidden; OnUpdate is on the hidden frame) + in-game | IN-GAME | user confirmation | pass | 2026-12-21 |
| RF2 | Dropped upgrade link (pierce -> flamesnake) | test_survivor_relations (drop edge lit, req dark) + parity | OFFLINE | "826 passed, 0 failed" | pass | 2026-12-21 |
| RF3 | Pings/dots capped under load | code caps (60 dots, 300 ms per node), no load run | READ-ONLY | - | open | 2026-12-21 |
| RF4 | Ability without family fails a test | test_survivor_relations family coverage | OFFLINE | "826 passed, 0 failed" | pass | 2026-12-21 |
| RF5 | German labels at smallest scale | the WoW map has no labels (tooltip only); layout test; deDE title line | OFFLINE | "826 passed, 0 failed" | pass | 2026-12-21 |

## In-game checklist (things only the user can do)
- [x] Map button top right of each pick menu, no overlap with title/Back
- [x] Open: owned abilities lit with level badge and element ring, dots on lit links
- [x] Flamesnake: links into its bubble, pierce -> flamesnake red
- [x] Closes by X, Escape, button, pick; reopens in the next menu
- [x] Hover tooltips
- [ ] Late run with many monsters: map open, no stutter (RF3)

## Accepted gaps
- RF3: released with the late-run load check still open (user asked to release on 2026-12-21 after the in-game check).
