# 190 Survivor shared menus and cards for game and web: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 815 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 820 passed, 0 failed (old layout cases folded into test_survivor_menus)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | One MenuView model in TS, in both builds | test_survivor_menus + golden.mjs | OFFLINE | `npm test` -> "the web build shows the same menus as the addon build (100 walks)" | pass | 2026-12-20 |
| R2 | Same card face (name, icon, pips, rim) | test_games_ui (rim, pips, lines) + page check + browser look | OFFLINE | test_games_ui group/heal case; page check "27 menus checked"; WoW look pending | pass offline | 2026-12-20 |
| R3 | WoW titles everywhere | test_survivor_menus title keys + page check title regex | OFFLINE | page check: every "you" menu title is an addon title | pass | 2026-12-20 |
| R4 | Cards on every step, two rows when needed | test_games_ui "ten skill cards wrap to two rows and hide the HUD rows while open" | OFFLINE | 820 passed | pass offline; in-game look open | 2026-12-20 |
| R5 | Text box above cards, no GameTooltip | test_games_ui text box empty/filled on OnEnter/cleared on OnLeave; browser focus | OFFLINE | 820 passed; browser: box fills, cards stay | pass offline; in-game hover open | 2026-12-20 |
| R6 | Play tab = game view + bench; #game hides bench by CSS | page check: one seed's menus are equal HTML in #play and #game | OFFLINE | "Play = #game" | pass | 2026-12-20 |
| R7 | One icon table, both images present | test_survivor_menus icon case | OFFLINE | 820 passed | pass | 2026-12-20 |
| R8 | Lua vs JS menu views equal | npm test (golden.mjs) 20 seeds x 5 bots | OFFLINE | "100 walks" | pass | 2026-12-20 |
| R9 | build/deploy refuse stale or failing TS | build.py on a hand-edited view source exits 1 | OFFLINE | exit=1, "Core/Minigames/Survivor.lua is stale"; pipeline test_failing_prebuild_stops_build_and_deploy | pass | 2026-12-20 |
| RF1 | 8 cards fit the arena in two rows | test_survivor_menus layout 1..10 cards x 4 kinds; test_games_ui 10-card case | OFFLINE | 820 passed | pass | 2026-12-20 |
| RF2 | Long German path name on a card | in-game, deDE client | NOT-VERIFIED | needs the user: a deDE client, open the path menu with vitality | open | 2026-12-20 |
| RF3 | Text box clears on new offer/Back | test_games_ui (box cleared after pick); page check | OFFLINE | 820 passed | pass offline | 2026-12-20 |
| RF4 | Touch hold reads, tap picks | browser on a phone | NOT-VERIFIED | needs the user: hold a card on a phone in #game, then tap | open | 2026-12-20 |
| RF5 | Missing icon/text key fails the build | test_survivor_menus (icons, MENU_KEYS, deDE keys) | OFFLINE | 820 passed | pass | 2026-12-20 |

## In-game checklist (things only the user can do)
Deployed to the dev copy (GuildGames-Dev); `/reload` is enough.
- [ ] `/gg` -> Survivor, start a run: the first menu says "Pick your first item" and shows picture cards (name, icon in a group-coloured ring, pips); no GameTooltip on hover, the text box above the cards fills on hover and empties on leave.
- [ ] While a menu is open the timer and the bomb button are hidden; after the pick they are back.
- [ ] Level 5 element menu: orbs, then ability cards with element rings; Back returns to the orbs.
- [ ] Level 9 path menu: ability cards, then the two path cards; the picked ability is named "Ability - Path".
- [ ] With 6+ cards on offer (many owned skills), two rows, nothing overlaps the HUD.
- [ ] deDE client: the longest path name fits its card (RF2).
- [ ] Phone, skills page `#game`: holding a card shows its text, the release does not pick; a tap picks (RF4).

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
