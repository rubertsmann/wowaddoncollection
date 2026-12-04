# 075 Craft cost and flip columns: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 529 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 543 passed, 0 failed

Tests below are in `tests/test_craft_costs.lua` unless named otherwise.

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Craft cost: AH, else vendor; blank when a mat has no price | "craft cost is the recipe's mats for one craft at their AH price, else their vendor price" | OFFLINE | 543 passed | pass | 2026-12-04 |
| R2 | Best cost: cheapest of buy (AH, vendor) and every recipe, recursive | "best cost crafts a mat ... down to the lowest level", "best cost uses the cheapest buy price and the cheapest of several recipes" | OFFLINE | 543 passed | pass | 2026-12-04 |
| R3 | Flip / Best flip raw, blank without item price, sign colour | "flips are blank without an item price and negative ...", "signed money text ..." | OFFLINE | 543 passed | pass | 2026-12-04 |
| R3b | Cells drawn with colour in the table | in game | NOT-VERIFIED | needs the user's screenshot | | |
| R4 | Held items never counted | "what I hold is never counted" (a held-count lookup that errors) | OFFLINE | 543 passed | pass | 2026-12-04 |
| R5 | Numeric sort, blanks last, columns switchable one by one | "rows sort by flip with negatives below zero and blanks last", option test (SetColumn flip false) | OFFLINE | 543 passed | pass | 2026-12-04 |
| R6 | Loops and depth end | "loops and a recipe that uses its own item end with the buy price", "the breakdown stops after six levels" | OFFLINE | 543 passed | pass | 2026-12-04 |
| R7 | One price call per item, fast | "each item's price is asked once per calculator ..." (3000 recipes with a 50-item loop, < 0.5 s) | OFFLINE | 543 passed | pass | 2026-12-04 |
| R8 | Not-learned rows get the values | same `fillItemColumns` call with `costs` in `addNotLearnedRows` | READ-ONLY | Core/View/Model.lua addNotLearnedRows | | 2026-12-04 |
| R9 | Option gates calculation and columns; sort fallback | "craft price option: off or without Auctionator ..."; "without a price source nothing is worked out" | OFFLINE | 543 passed | pass | 2026-12-04 |
| R9b | Settings checkbox, column checkboxes hidden/shown, table redraws | in game | NOT-VERIFIED | needs the user | | |
| RF1 | Loop / own-item recipe terminates | loop test | OFFLINE | 543 passed | pass | 2026-12-04 |
| RF2 | Bad reagent counts (0, 1.5, 5000, "2", -1, no id) | "a bad reagent count makes the recipe unusable" | OFFLINE | 543 passed | pass | 2026-12-04 |
| RF3 | Cut-short cache never below a real way | by construction: every cached value is a buy price or a sum of cached values of real recipes | READ-ONLY | Model.CraftCosts comment | | 2026-12-04 |
| RF4 | Auctionator missing/old/erroring | test_auction_price.lua "vendor price: ..."; option test without Api | OFFLINE | 543 passed | pass | 2026-12-04 |
| RF5 | Sorting with nil and negatives | sort test | OFFLINE | 543 passed | pass | 2026-12-04 |
| RF6 | Option off with saved sort/column on Best flip | option test | OFFLINE | 543 passed | pass | 2026-12-04 |

## In-game checklist (things only the user can do)
- [ ] `powershell tools/deploy.ps1`, `/reload`, Auctionator loaded with a recent scan. Recipes tab: the columns Craft cost,
  Best cost, Flip, Best flip are there; Flip/Best flip green with + or red with -. Screenshot sorted by Best flip.
- [ ] Pick a recipe with a craftable mat (e.g. Steel Bar from Iron Bar + Coal): Best cost <= Craft cost; open the mat
  with + in the detail panel and compare the sum.
- [ ] `/ps options` > Recipe list: "Craft prices in the Recipes table" off -> the four columns leave the table and their
  checkboxes disappear; on -> back. `/reload` keeps the choice.
- [ ] Without Auctionator (disable it): no option, no columns, no Lua error (`/console scriptErrors 1`).
- [ ] Large catalog: no noticeable pause when switching to the Recipes tab or sorting.

## Accepted gaps
- none yet
