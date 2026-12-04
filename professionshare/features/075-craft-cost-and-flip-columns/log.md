# 075 Craft cost and flip columns: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-04 21:45 | PLAN | Feature created
- Did: scaffolded `features/075-craft-cost-and-flip-columns/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-04 21:54 | PLAN | Spec written
- Did: spec.md filled: R1-R9, design, tasks T1-T8 (+T4b), Review Focus RF1-RF6, cross-cutting checklist; checked
  Auctionator's installed source: GetAuctionPriceByItemID and GetVendorPriceByItemID are plain table reads
- Result: plan ready for the user's review
- Evidence: spec.md
- Next: user confirms the plan and answers the open questions (option default on/off; Best cost from guild or own recipes), then T1

## 2026-12-04 21:54 | DECISION | User answers
- Did: recorded in spec.md Decisions: four columns; best cost from lower-level mats without held amounts; raw flip
  (no AH cut); vendor price fallback; columns shown by default; later message: one global option gates the
  calculation and the columns (R9)
- Result: open: option default for a fresh install; guild catalog vs own recipes for Best cost (assumed guild)
- Evidence: chat answers 2026-12-04
- Next: wait for the user's go, then T1 (Api.VendorPrice)

## 2026-12-04 22:03 | DECISION | Open questions closed by "implement it"
- Did: option on by default; Best cost may use any guild catalog recipe (as planned); recorded in spec.md
- Result: no open questions
- Evidence: chat 2026-12-04
- Next: T1

## 2026-12-04 22:03 | BUILD | T1-T7 craft costs, columns, option, docs
- Did: Api.VendorPrice (Core/Game/Api.lua); Model.CraftCosts, pricedReagents, row fields craftCost/bestCost/flip/bestFlip,
  Model.SignedMoneyText (Core/View/Model.lua); ColumnTable vailable + Available/MenuKeys, SortKeys(ui), sort fallback
  (Core/View/ColumnTable.lua); four columns + CraftPricesOn/CraftPricesSetting/SetCraftPrices (Core/View/RecipeTable.lua);
  option checkbox, hidden column checkboxes, sort cycle (UI/Alerts.lua); craftPriceLookups + cells (UI/Window.lua);
  deDE strings; tests/test_craft_costs.lua, tests/test_auction_price.lua, OPTIONAL_KEYS 11 in tests/test_access_model.lua;
  README, CHANGELOG (Unreleased), docs/status.md, doc.md, verify.md
- Result: green; a test caught SetCraftPrices never storing false ((not on) and false or nil), fixed
- Evidence: `luajit tests/run.lua` -> 543 passed, 0 failed (baseline 529); `tools/wow-sim.ps1 -Addon professionshare`
  -> 0 Lua error(s) in ProfessionShare (no Auctionator in the simulator: the columns path is not drawn there)
- Next: user runs the in-game checklist in verify.md (deploy, Auctionator scan, screenshot sorted by Best flip, option
  off/on, without Auctionator). Separate: UI/Alerts.lua "Search the buy list" option has the same and/or bug -> bug-workflow
