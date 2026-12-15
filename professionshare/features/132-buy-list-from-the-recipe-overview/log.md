# 132 Buy list from the recipe overview: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-15 17:26 | PLAN | Feature created
- Did: scaffolded `features/132-buy-list-from-the-recipe-overview/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-15 17:27 | PLAN | Spec written
- Did: read 044 doc, `Core/Data/BuyList.lua`, `Core/Game/Auctionator.lua`, `UI/Window.lua` buy dialog/collection (1858-1996) and detail panel request row (1829-1855); filled spec.md (R1-R10, T1-T6, RF1-RF5)
- Result: plan ready; recipe entries become a second entry kind next to order ids in the same Auctionator list
- Evidence: spec.md
- Next: user answers the open questions in spec.md (row right-click menu wanted? remember the choice?), then T1 (tests first in `tests/test_buy_list.lua`)

## 2026-12-15 17:28 | DECISION | Entry point and buttons
- Did: user answered the open questions; spec.md R1-R5, design, T3/T4, RF1/RF5, decisions updated, R10 (remembered choice) removed
- Result: only the detail panel of a selected recipe; two buttons "Buy crafted item" and "Buy reagents", each opens the buy dialog fixed to its mode; no row right-click menu
- Evidence: spec.md Decisions
- Next: T1 (tests first in `tests/test_buy_list.lua`: recipe entries, merge with orders, prune garbage)

## 2026-12-15 17:45 | BUILD | T1-T4 recipe entries, buy icons, dialog
- Did: `Core/Data/BuyList.lua` Build takes recipe entries (item/mats), RecipeEntryAdd (cap 99), RecipeEntryPrune; `Core/View/Model.lua` RequestRowLayout + REQUEST_ROW_PANEL_WIDTH; `UI/Window.lua` two detail panel icons (Auctionator only, disabled with reason), UI.ShowRecipeBuyDialog, shared rebuildBuyList for orders and recipes, ClearBuyCollection wipes both, `db.ui.buyListRecipes[character]`; `tests/test_buy_list.lua` 7 new cases (RF1-RF5)
- Result: offline green; deployed
- Evidence: `luajit tests/run.lua` -> 647 passed, 0 failed (one earlier run showed 646/1 once, not reproduced in 6 reruns; name not captured)
- Next: docs and release 2.10.0 together with 131

## 2026-12-15 17:45 | DOC | T5-T6 docs, release 2.10.0
- Did: doc.md, verify.md, README, CHANGELOG 2.10.0, docs/status.md, RELEASE_NOTES, German strings; user asked to release 131 and 132 together
- Result: status verifying, released in 2.10.0
- Evidence: `deploy.py professionshare` -> "ProfessionShare-Dev: 91 files, 3 written, 0 removed" (2.10.0-dev)
- Next: user runs the in-game checklist in verify.md (game restart: the build also adds 131's files to the TOC)
