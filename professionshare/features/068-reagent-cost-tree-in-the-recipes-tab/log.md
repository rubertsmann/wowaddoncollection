# 068 Reagent cost tree in the Recipes tab: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-03 17:18 | PLAN | Feature created
- Did: scaffolded `features/068-reagent-cost-tree-in-the-recipes-tab/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-03 17:22 | PLAN | Spec written
- Did: spec.md filled (R1-R9, RF1-RF5, T1-T3); decisions: totals as defined in R4-R6, a separate pure function instead of reusing the compose entries
- Result: plan ready; built without further questions (the user asked for the change directly)
- Evidence: spec.md
- Next: T1

## 2026-12-03 17:26 | BUILD | T1 T2 Model.ReagentTree and the detail panel
- Did: `Core/View/Model.lua` Model.ReagentTree; `tests/test_reagent_tree.lua` (7 tests); `UI/Window.lua` reagent scroll list with +/-, prices, tooltip, cost lines, quantity refresh, UI.ToggleReagentLine / UI.SelectRecipe / UI.ReagentTreeShown; `tests/test_load.lua` drives the panel (open, fold, cost line with and without Auctionator)
- Result: green; a first test used recipe id 2, which a later buy-list check in test_load also uses: moved to id 97
- Evidence: `luajit tests/run.lua` -> 480 passed, 0 failed
- Next: T3

## 2026-12-03 17:30 | DOC | T3 locale and docs
- Did: deDE strings; README, CHANGELOG (Unreleased), docs/status.md, doc.md, verify.md
- Result: every row OFFLINE except R8 (READ-ONLY) and R9/R4 tooltip (in game)
- Evidence: `luajit tests/run.lua` -> 480 passed, 0 failed
- Next: user runs the in-game checklist in verify.md; then done

## 2026-12-03 17:58 | DEVIATION | Cost summary as icon rows; price columns in the table
- Did: user asked for less text and stacked icons under the list: the two text lines became four icon rows (coins to buy, bag reagents, item icon item value, +/- difference) with the meaning in each row's tooltip; the list shrinks to 5 lines; `tree.produces` for the item icon. User asked for table columns with the Auctionator price and the price, not the reagent cost: "AH price" and "Vendor price" columns (`RecipeTable`, `Api.ItemDetails` 4th return, `Model.BuildRecipeRows`). spec R5 rewritten, R10 added
- Result: green; the pinned column lists in test_recipe_table / test_access_model updated, layout test at 900 px (the name keeps its minimum at 700 with the two new columns)
- Evidence: `luajit tests/run.lua` -> 481 passed, 0 failed
- Next: user runs the in-game checklist in verify.md (icon rows, price columns)

## 2026-12-03 17:39 | NOTE | Correction: time of the entry above
- Did: the DEVIATION entry above is headed 17:58; it was written at 17:38 (the time was not taken from the system)
- Result: history corrected by this entry
- Evidence: `date` -> 2026-12-03 17:38
- Next: user runs the in-game checklist in verify.md (icon rows, price columns)

## 2026-12-03 18:15 | DOC | status after release
- Did: doc.md says released in 2.0.0
- Result: status stays verifying until the in-game check
- Evidence: professionshare CHANGELOG "## 2.0.0"
- Next: the in-game checklist in verify.md
