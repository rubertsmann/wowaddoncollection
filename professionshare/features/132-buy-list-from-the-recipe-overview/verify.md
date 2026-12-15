# 132 Buy list from the recipe overview: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 640 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 647 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | two icons in the request row, only with Auctionator and a selected recipe | in-game steps 1, 6 | NOT-VERIFIED | needs user | | |
| R2 | no row right-click menu | READ-ONLY: no menu added to recipe rows | READ-ONLY | | | |
| R3 | each icon opens the dialog fixed to its mode | in-game step 2-3 | NOT-VERIFIED | needs user | | |
| R4 | crafted item x quantity; disabled without `produces` | test "recipe entries add the crafted item or the reagents ..."; "... without produces or reagents are reported"; in-game step 4 | OFFLINE | 647 passed, 0 failed | pass (logic) | 2026-12-15 |
| R5 | reagents x count x quantity; disabled without reagents | same tests; in-game step 4 | OFFLINE | 647 passed, 0 failed | pass (logic) | 2026-12-15 |
| R6 | one list with the orders, summed per item | test "recipe entries add ... summed with the orders", "subtract mode applies once ..." | OFFLINE | 647 passed, 0 failed | pass | 2026-12-15 |
| R7 | same recipe + mode adds up, cap 99, per mode | test "adding a recipe entry again adds its quantity up to 99, per mode" | OFFLINE | 647 passed, 0 failed | pass | 2026-12-15 |
| R8 | saved per character, cleared after the AH search, garbage dropped | test "garbage recipe entries are pruned ..."; clear: in-game step 5 | NOT-VERIFIED | prune OFFLINE; clear needs user | | |
| R9 | search / pending / copy fallback as for orders, chat counts recipes | shared `rebuildBuyList`; in-game step 3, 5 | NOT-VERIFIED | needs user | | |
| RF1 | no `produces` | = R4 | OFFLINE | | pass | 2026-12-15 |
| RF2 | same reagent from order and recipe | test "subtract mode applies once ..." | OFFLINE | | pass | 2026-12-15 |
| RF3 | garbage in `buyListRecipes` | test "garbage recipe entries are pruned ..." | OFFLINE | | pass | 2026-12-15 |
| RF4 | crafted item is also a reagent | test "a crafted item that is also a reagent is one summed line" | OFFLINE | | pass | 2026-12-15 |
| RF5 | request row fits, no overlap | test "the detail request row stays inside the panel ..." (layout rects); look in step 1 | OFFLINE | | pass (layout) | 2026-12-15 |

## In-game checklist (things only the user can do)
Setup: `/reload` is enough for 132 (no TOC change from it; 131 in the same build needs a restart), Auctionator on, `/ps`.
- [ ] 1. Recipes tab, select a crafted recipe: coin and cloth icons right of **Request**, nothing overlaps, note box a bit shorter.
- [ ] 2. Quantity 3, coin icon -> dialog "Buy the crafted item with Auctionator", "3x <recipe>", the item x3, Add -> chat line with orders/recipes count.
- [ ] 3. Cloth icon -> dialog lists the reagents x3; Add -> the same Auctionator list now has item + reagents (and any collected orders).
- [ ] 4. Select an enchant: coin icon greyed, tooltip says it makes no item; a recipe without reagent data: cloth icon greyed.
- [ ] 5. Open the auction house: Shopping searches everything; close it: collected orders and recipes are cleared (next add starts fresh).
- [ ] 6. Without Auctionator (disable it): no icons, request row as before.

## Accepted gaps
- none yet
