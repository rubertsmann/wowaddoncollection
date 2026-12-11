# 125 Player filter in the Recipes tab: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 616 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 628 passed, 0 failed

Simulator (wow-ui-sim, not the game): `tools/wow-sim.ps1 -Addon professionshare -Mode shot -Lua <evidence/sim-players.lua>`
-> 0 Lua error(s) in ProfessionShare; [sim-players.png](evidence/sim-players.png), bar crop [sim-players-bar.png](evidence/sim-players-bar.png).
The simulator renders Blizzard's UI with stand-in data; it is a layout/load check, not IN-GAME evidence.

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Players checkbox menu, Show all, counts, sorted | `test_recipe_player_filter` "menu choices count the recipes in scope, sorted by name"; menu drawn in the game | OFFLINE (model) / NOT-VERIFIED (menu) | suite 628/0; in-game step 1 | model pass | 2026-12-11 |
| R2 | players in scope, checked player with 0 kept | "menu choices count ..." + "a checked player with no recipe in scope stays in the menu with 0" | OFFLINE | suite 628/0 | pass | 2026-12-11 |
| R3 | rows a checked player knows, crafters narrowed | "rows a checked player knows, crafters narrowed"; "nothing checked shows every recipe" | OFFLINE | suite 628/0; sim: Players (1) -> 3 rows | pass | 2026-12-11 |
| R4 | combines with profession, Category, search, Mine only | "combines with profession, Category and search"; "Mine only without me ... empty list" | OFFLINE | suite 628/0 | pass | 2026-12-11 |
| R5 | Not learned uses the checked players' professions | "Not learned uses the professions of the checked players" | OFFLINE | suite 628/0 | pass | 2026-12-11 |
| R6 | "Players" / "Players ({n})" label | code in `refreshRecipes`; sim shows "Players (1)" | READ-ONLY + sim | sim-players-bar.png | needs game | 2026-12-11 |
| R7 | Category counts follow the players | "Category counts follow the checked players" | OFFLINE | suite 628/0 | pass | 2026-12-11 |
| R8 | session only, kept across profession change | `chooseProfession` resets only `categories`; window state is not saved | READ-ONLY | UI/Window.lua chooseProfession | needs game | 2026-12-11 |
| R9 | cycle-button fallback without menus | code path only (the Forever client has menus) | READ-ONLY | UI/Window.lua playerButton fallback | not run | 2026-12-11 |
| R10 | no overlap at 780 px, 0-5 profession buttons, enUS/deDE | `test_recipe_table` "the filter bar fits the narrowest window beside every number of profession buttons" (5.5 px/char estimate) + sim at 780 px | OFFLINE (estimate) / NOT-VERIFIED (real fonts) | suite 628/0; sim-players-bar.png | pass offline | 2026-12-11 |
| RF1 | stale checked key | "a checked player whose record is gone is ignored"; "... stays in the menu with 0" | OFFLINE | suite 628/0 | pass | 2026-12-11 |
| RF2 | Mine only without me | "Mine only without me among the checked players is an empty list" | OFFLINE | suite 628/0 | pass | 2026-12-11 |
| RF3 | Not learned scope | "Not learned uses the professions of the checked players" | OFFLINE | suite 628/0 | pass | 2026-12-11 |
| RF4 | escaped peer names | "menu ignores search, Category and Not learned, and escapes peer names" | OFFLINE | suite 628/0 | pass | 2026-12-11 |
| RF5 | min width, German, 5 buttons | as R10 | OFFLINE (estimate) | suite 628/0 | pass offline | 2026-12-11 |

## In-game checklist (things only the user can do)
- [ ] 1. `python tools/pipeline/deploy.py professionshare` (repo root), `/reload`, `/console scriptErrors 1`, `/ps`, Recipes tab.
      Expected: bar reads "All professions | Category | Players | search | Show", my profession buttons at the right, nothing overlapping; the Name header reads "Name (<count>)".
- [ ] 2. Players menu: "Show all" then one line per member with a count. Tick one member: button "Players (1)", only their recipes, the Crafters/tooltip list only them. Tick a second: recipes of either.
- [ ] 3. Pick a profession in the first dropdown: Players menu counts change, the ticked players stay ticked.
- [ ] 4. Show > Mine only with a ticked member who is not you: empty list, "Name (0)", no Lua error. Untick Mine only.
- [ ] 5. Show > Not learned with one member ticked: greyed rows only in that member's professions.
- [ ] 6. Shrink the window to its minimum width (grip at the bottom right), also with `/ps locale deDE` + `/reload`: no button text cut off or overlapping ("Lederverarbeitung", "Kategorie (12)", "Spieler (2)", "Anzeigen (2)"). Screenshot welcome.

## Accepted gaps
- (none yet)
