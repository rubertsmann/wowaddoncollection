# 136 Recipes filter bar: search first, profession multiselect: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 656 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 661 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | search first, hint fits, row fits | "recipe table: the filter bar fits the narrowest window" | OFFLINE | 661 passed | pass (look: in-game step 1) | 2026-12-16 |
| R2 | checkbox menu, label all / name / count | "profession multiselect: the button reads all, the one name, or the count"; menu itself: in-game step 2 | OFFLINE (label) / NOT-VERIFIED (menu) | 661 passed | label pass | 2026-12-16 |
| R3 | rows of every ticked profession | "profession multiselect: none ticked is all, one is that one, two are both" | OFFLINE | 661 passed | pass | 2026-12-16 |
| R4 | category union, stale categories dropped | "...categories are the union, a shared category counts both professions"; pruning: in-game step 4 | OFFLINE (union) / NOT-VERIFIED (prune) | 661 passed | union pass | 2026-12-16 |
| R5 | search, Players, Show kept; menu stays open | in-game step 3 | NOT-VERIFIED | | | |
| R6 | professionIndex gone; cycle fallback | grep: no `professionIndex` in UI/Core View; fallback needs a client without menus | READ-ONLY | `grep professionIndex UI Core/View` -> none | | 2026-12-16 |
| RF1 | shared category | "...a shared category counts both professions" | OFFLINE | 661 passed | pass | 2026-12-16 |
| RF2 | ticked profession disappears | "...a profession nobody holds any more drops out of the selection" | OFFLINE | 661 passed | pass | 2026-12-16 |
| RF3 | deDE/enUS peers, one entry | "...a German and an English peer give one menu entry per profession" | OFFLINE | 661 passed | pass | 2026-12-16 |
| RF4 | "Berufe (n)" fits | filter bar fit test (deDE, n = 11) | OFFLINE | 661 passed | pass | 2026-12-16 |

## In-game checklist (things only the user can do)
- [ ] 1. `/reload`, `/ps`, Recipes tab: the search box is first at the left, reads "fulltext search" in grey while empty (hover: "search name, reagent, slot or
      effect"), nothing overlaps (also with "Recipe drops" shown), smallest window size too.
- [ ] 2. Click "All professions": a checkbox list with "Show all" on top; tick two professions -> button reads
      "Professions (2)", the table shows recipes of both; tick only one -> its name.
- [ ] 3. Type a search word and tick a player, then tick/untick professions: the menu stays open, search and Players stay.
- [ ] 4. Tick a category only one profession has, then untick that profession: the category drops (Category button
      count goes down), the table does not go empty.
- [ ] 5. "Show all" in the profession menu -> "All professions", every recipe back.

## Accepted gaps
- none yet

## Sign-off
The user looked at 133-137 together in game on 2026-12-16 ("looks good and better") and released them in 2.11.0. Rows still marked NOT-VERIFIED or READ-ONLY above were not checked one by one; the user accepted them with that sign-off.
