# 135 Profession buttons below the recipe table: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 654 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 656 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | footer row below the table | test_recipe_footer "the tabs end above it..."; in-game step 1 | OFFLINE (layout) / NOT-VERIFIED (look) | 656 passed | layout ok | 2026-12-16 |
| R2 | sync light bottom-left, tooltip/click/shift-click, hide setting | in-game steps 1, 4, 5 | NOT-VERIFIED | | | |
| R3 | buttons right of the light, 20 px, same actions | test_recipe_footer "light, buttons and hint never overlap"; in-game step 2 | OFFLINE (layout) / NOT-VERIFIED (actions) | 656 passed | | 2026-12-16 |
| R4 | "<- CLICK HERE" right of the buttons, never over table/detail | test_recipe_footer (hint fits); in-game step 3 | OFFLINE (layout) / NOT-VERIFIED (look) | 656 passed | | 2026-12-16 |
| R5 | filter bar without profession icons | test_recipe_table "the filter bar fits the narrowest window" | OFFLINE | 656 passed | pass | 2026-12-16 |
| R6 | nothing overlaps at minimum size with 5 buttons and the light | test_recipe_footer; in-game step 6 | OFFLINE (layout) / NOT-VERIFIED (look) | 656 passed | | 2026-12-16 |
| RF1 | secure buttons only moved out of combat | SecureDock anchor function; slot is a plain frame; in-game step 2 (combat) | READ-ONLY | UI/Window.lua createProfessionButton | | 2026-12-16 |
| RF2 | light hidden -> buttons start at the left end | test_recipe_footer (icon1.left = 0); in-game step 5 | OFFLINE (layout) / NOT-VERIFIED (live toggle) | 656 passed | | 2026-12-16 |
| RF3 | 0 professions -> light only, no hint | test_recipe_footer (no hint without buttons) | OFFLINE | 656 passed | pass | 2026-12-16 |
| RF4 | "123" count readable on 20 px | in-game step 2 | NOT-VERIFIED | | | |
| RF5 | table keeps rows at minimum height | test_recipe_footer (>= 10 rows) | OFFLINE | 656 passed | pass | 2026-12-16 |

## In-game checklist (things only the user can do)
Deployed to the dev copy; `/reload` is enough if the game was restarted after 134 (else restart), then `/psd`.
- [ ] 1. Every tab: the round sync light sits at the window's bottom left, below the tab content, nothing overlaps it.
- [ ] 2. Recipes tab: your profession buttons (smaller, 20 px) sit right of the light below the table; the recipe count
      on each is readable; a click opens that profession; in combat they vanish and come back after combat.
- [ ] 3. A character with every profession at 0 (or a fresh one): "<- CLICK HERE" pulses right of the buttons, below
      the table, not over the detail panel.
- [ ] 4. Hover the light: the tooltip opens above it; click opens the Debug tab; shift-click prints `/ps comm`.
- [ ] 5. Options > Sync: hide the sync light -> the profession buttons move to the bottom-left corner; show it -> they
      move back right of it.
- [ ] 6. Shrink the window to its minimum: the filter row, the footer and the resize grip do not overlap; other tabs
      (Orders, Mail, Misc Items, Feedback) still show their bottom content.

## Accepted gaps
- none

## Sign-off
The user looked at 133-137 together in game on 2026-12-16 ("looks good and better") and released them in 2.11.0. Rows still marked NOT-VERIFIED or READ-ONLY above were not checked one by one; the user accepted them with that sign-off.
