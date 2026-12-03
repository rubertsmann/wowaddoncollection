# 068 Reagent cost tree in the Recipes tab: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 473 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 481 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | lines for the quantity, have/need | test_reagent_tree "the recipe's reagents for the quantity" | OFFLINE | 480 passed | pass | 2026-12-03 |
| R2 | + / - breakdown, my recipe preferred | test_reagent_tree "an opened line shows its reagents"; test_load (UI.ToggleReagentLine opens and folds) | OFFLINE | 480 passed | pass | 2026-12-03 |
| R3 | held count used once | test_reagent_tree "what I hold is used once" | OFFLINE | 480 passed | pass | 2026-12-03 |
| R4 | price per line, Buy vs From its reagents | test_reagent_tree "prices per line and the totals"; the tooltip text | OFFLINE (model) / NOT-VERIFIED (tooltip, in game) | 480 passed | pass (model) | 2026-12-03 |
| R5 | cost icon rows | test_reagent_tree "prices per line and the totals", "missing prices are counted"; test_load (rows buy + reagents with Auctionator, none without); icons and tooltips in game | OFFLINE (values) / NOT-VERIFIED (look) | 481 passed | pass (values) | 2026-12-03 |
| R6 | covered lines not counted | test_reagent_tree "lines under a reagent held in full" | OFFLINE | 480 passed | pass | 2026-12-03 |
| R7 | without Auctionator | test_reagent_tree (no priceOf: priced false); test_load "no cost line without Auctionator" | OFFLINE | 480 passed | pass | 2026-12-03 |
| R8 | open lines kept per recipe | window state `reagentsOpened[recipeID]` | READ-ONLY | UI/Window.lua | - | 2026-12-03 |
| R9 | scrolls, crafter list keeps its place | layout | NOT-VERIFIED | needs the game | - | |
| R10 | AH and vendor price columns | test_recipe_table "the crafted item's auction and vendor price"; column lists in test_recipe_table / test_access_model | OFFLINE | 481 passed | pass | 2026-12-03 |
| RF1 | cycle ends | test_reagent_tree "a cycle ends" | OFFLINE | 480 passed | pass | 2026-12-03 |
| RF2 | same item on two lines | test_reagent_tree "used once" | OFFLINE | 480 passed | pass | 2026-12-03 |
| RF3 | unknown recipe | test_reagent_tree "an unknown recipe has no lines" | OFFLINE | 480 passed | pass | 2026-12-03 |
| RF4 | quantity empty / 0 | test_reagent_tree (0 and "x" count as 1); `requestQuantity()` | OFFLINE (model) | 480 passed | pass | 2026-12-03 |
| RF5 | names escaped | test_reagent_tree "names are escaped" | OFFLINE | 480 passed | pass | 2026-12-03 |

## In-game checklist (things only the user can do)
- [ ] `/reload`, Recipes tab, select a recipe whose reagent is crafted (e.g. a Steel Bar recipe): **+** next to the
  bar opens Iron Bar and Coal indented under it; **-** folds them; switching recipes and back keeps them open.
- [ ] Type 5 in the Request quantity box: the needs multiply by 5 immediately.
- [ ] With Auctionator (after a scan): prices at the right, hover a line shows "Buy" and, when open, "From its
  reagents". Under the list the icon rows stack: coins (to buy, changes when you open/fold a line), bag (reagents),
  the item's icon (item value), green + / red - (difference); each row's hover explains it.
- [ ] Recipes table: "AH price" and "Vendor price" columns show money, sort on a header click, and can be switched off
  in the options like the other columns.
- [ ] A recipe with many reagents opened deep: the list scrolls and does not overlap "Who can craft it".
- [ ] Without Auctionator: no prices, no cost lines, the tree still works.

## Accepted gaps
- none yet
