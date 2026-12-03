# 068 Reagent cost tree in the Recipes tab: spec

- Status: verifying
- Created: 2026-12-03
- Target version: next minor after 2.0.0 (UI only)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
The Reagents list of the Recipes tab's detail panel works like the mail compose window: each reagent can be broken
down into what it is made from (+ / -), shows have/need, and with Auctionator shows what it costs, so a player can
decide per reagent whether to buy it or craft it from its own reagents.

## Requirements
- R1: The detail panel lists the recipe's reagents for the quantity in the Request box (default 1), each with icon,
  name and have/need (bags and bank), coloured like the compose window.
- R2: A reagent that a recipe in the guild catalog makes has a **+**; it shows that recipe's reagents indented under
  it, covering what the line is missing (its full need when nothing is missing). **-** folds the lines away again.
  Recipes I know are preferred, else the lowest id (same rule as the compose window). At most 6 levels, no item twice
  on one path.
- R3: What I hold is counted once over all lines: the first line of an item takes what it needs, the next one sees the
  rest.
- R4: With Auctionator, each line shows at the right what it costs to buy what is missing (missing x price); a broken-
  down line shows the sum of its lines instead. Its tooltip names both ("Buy: X", "From its reagents: Y") so the
  cheaper way can be chosen.
- R5: Below the list, with Auctionator: a vertical stack of icon rows, little text, the explanation in each row's
  tooltip: coins = to buy (sum over the lines that are not broken down, missing x price; "+n ?" when n have no price),
  bag = the recipe's reagents at the auction house, the crafted item's icon = the item's value, a green + / red -
  icon = item value minus reagent value. Rows without a value are left out.
- R6: Lines below a reagent I already hold in full are shown (to see the cost of crafting it) but are not counted in
  "To buy".
- R7: Without Auctionator the tree, have/need and the +/- work; no prices and no cost line are shown.
- R8: The open lines are kept per recipe for the session (switching recipes and back keeps them); changing the
  quantity keeps them.
- R9: More lines than fit scroll inside the reagent area (5 lines); the crafter list keeps its place.
- R10: The Recipes table has two more columns, on by default and switchable like the others: "AH price" (the crafted
  item's Auctionator price, empty without Auctionator) and "Vendor price" (what a vendor pays for it). Both sort as
  numbers. No column for the computed reagent cost.

## Non-goals
- Yield per craft (recipes that make several items): one item per craft is assumed, as in the compose window.
- Vendor prices, TSM, or any price source other than Auctionator.
- Saving the choices across sessions or sending them to anyone.

## Design
- Files touched:
  - `Core/View/Model.lua` (changed): `Model.ReagentTree(store, recipeID, quantity, opened, options)` builds the lines
    and totals; reuses `producerIndex`, `Model.RecipeForItem`, `inPath`, `COMPOSE_MAX_DEPTH`, `Model.MoneyText`,
    `Model.ComposeCountText`.
  - `UI/Window.lua` (changed): the 8 fixed reagent lines become a scroll area (`MailPanel.CreateScrollArea`) of pooled
    tree lines with +/-; the cost summary under it; the quantity box refreshes the panel. `UI.ToggleReagentLine`,
    `UI.SelectRecipe`, `UI.ReagentTreeShown` (the button and the window test use them).
  - `Core/View/RecipeTable.lua`, `Core/Game/Api.lua` (`Api.ItemDetails` also returns the vendor price),
    `Model.BuildRecipeRows` (`auctionPrice`, `vendorPrice` row fields): the two table columns (R10).
  - `Locales/deDE.lua`: new strings.
  - `tests/test_reagent_tree.lua` (new).
- Data shape change: none (open lines live in the window state only).
- Message shape change: none.
- Pure logic lives in: `Model.ReagentTree`; WoW calls (`Api.ItemCount`, `Api.AuctionPrice`) are passed in.

## Tasks
- [x] T1 (M): `Model.ReagentTree` + tests (tree, pool, covered lines, prices, totals, loop guard). Verify: test_reagent_tree.
- [x] T2 (M): Window detail panel: scroll area, +/- lines, prices, tooltip, summary, quantity refresh. Verify: test_load builds the window; in game.
- [x] T3 (S): Locale strings, docs (README, CHANGELOG, status, doc.md). Verify: locale tests.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a recipe whose reagent is made from its own product (cycle) -> no endless tree, no "+" below the loop. Pinned by: T1.
2. RF2: the same item on two lines (Coal under Steel and on its own) -> held count used once (R3). Pinned by: T1.
3. RF3: a recipe with no reagents known / no catalog entry -> "reagents unknown" text, no error. Pinned by: T1, T2.
4. RF4: quantity box empty or 0 -> treated as 1. Pinned by: T2.
5. RF5: item names from the catalog/peers are escaped before display. Pinned by: T1.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged, UI only.
- [x] Stored data: unchanged, no schema change (open lines in window state).
- [x] Trust model: names escaped (`Utility.Escape`); counts from the validated catalog only.
- [x] Localization: new UI strings through `Text[]` with deDE entries; nothing stored or sent.
- [x] Load order: no new file in the TOC; `MailPanel.CreateScrollArea` is only called when the window is built (after load).
- [x] Packaging: no new shipped file.
- [x] Tests: `tests/test_reagent_tree.lua`: cycle, shared item, covered lines, unpriced, no catalog.
- [x] Docs: README, CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-03: The user asked for the Recipes tab reagents to get "the same data / cost view or similar" as the mail
  compose window, to decide which reagents and Auctionator calculation. Built without further questions; the totals
  ("To buy" over the chosen lines, reagent value vs item value) are my choice, written in R4-R6.
- 2026-12-03: A separate pure function instead of reusing `ComposeEntries/ComposeExpand`: the compose lines carry mail
  selection state, and a cost view needs "missing" per line with the held count used once over the whole tree.

- 2026-12-03: User: "less text in the bottom menue more icons that display the differences and stack in vertically"
  -> R5 rewritten as icon rows; the list shrinks to 5 lines to make room.
- 2026-12-03: User: "add new table columns for auctionator price and price but not the calculated reagenzien price"
  -> R10. Read "price" as the vendor price (the only other per-item price the client has); easy to drop if meant otherwise.

## Open questions
- none
