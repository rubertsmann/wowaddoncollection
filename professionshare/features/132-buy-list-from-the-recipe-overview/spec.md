# 132 Buy list from the recipe overview: spec

- Status: verifying
- Created: 2026-12-15
- Target version: 2.10.0 (UI + local setting `db.ui.buyListRecipes`; protocol and schema unchanged)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
From the Recipes tab, a selected recipe can be put on the same Auctionator buy list that orders use (feature 044/046):
either the **crafted item** itself, or the **reagents** for crafting it, in the quantity from the detail panel.

## Background: how the order buy list works today (044, 046)
- Orders tab row: action icon `buy` and right-click entry "Add to the Auctionator buy list" -> `showBuyDialog(orderID)`
  (`UI/Window.lua:1942`): order line, reagent list, "Subtract what I have", hint when the search runs, Add / Cancel.
- Add -> `addToBuyCollection(orderID)` (`UI/Window.lua:1880`): order id into `db.ui.buyListOrders[character]`,
  `BuyList.Build` (`Core/Data/BuyList.lua`) sums the reagents of every collected order, `AuctionatorBridge.Export`
  replaces the list "ProfessionShare buy list", then searches at once (AH open), waits for the next AH visit, or only
  waits in Shopping (setting). On failure: copy box with import text.
- The collection is cleared when the AH closes after its search ran (`UI.ClearBuyCollection`, `Core/Game/Events.lua`).
- The collection only knows **order ids**; a recipe from the overview is not an order, so it needs its own entry kind.

## Requirements
- R1: With Auctionator available and a recipe selected, the Recipes tab detail panel shows **two** buy buttons in the
  request row next to **Request**: **Buy crafted item** and **Buy reagents** (icons with tooltips). No recipe selected
  or no Auctionator: not shown, the row looks as today.
- R2: No right-click menu on the Recipes tab rows; the detail panel buttons are the only entry point.
- R3: Each button opens the buy dialog fixed to its mode (no choice inside): recipe name and quantity (from the detail
  panel quantity box), the list of what will be added, "Subtract what I have", the same hint line, Add / Cancel.
- R4: **Buy crafted item**: adds `produces` x quantity (one item per craft; the client gives no yield count) to the buy
  list. The button is disabled, tooltip says why, when the catalog has no `produces` for the recipe.
- R5: **Buy reagents**: adds every catalog reagent x count x quantity, same as an order of that recipe. The button is
  disabled, tooltip says why, when the recipe has no reagent data.
- R6: Recipe entries and collected orders form **one** Auctionator list: `BuyList.Build` sums orders and recipe entries
  per item; subtract mode and name cleaning apply to both.
- R7: Adding the same recipe in the same mode again adds to its quantity (capped at 99, like the order quantity);
  the other mode is a separate entry.
- R8: Recipe entries are saved per character (`db.ui.buyListRecipes[character]`) and cleared together with the
  collected orders after the auction house search ran; garbage entries in the saved table are dropped, never error.
- R9: Search / pending search / waiting / copy-box fallback behave exactly as for orders (same code path); the chat
  report counts orders and recipes ("Buy list: {orders} orders, {recipes} recipes, {n} items. ...").

## Non-goals
- No sub-reagents (bars stay bars, as in 044); the reagent cost tree (068) is not walked.
- No buy list from the Available tab, cooldown grid or order window.
- No yield (craft makes 2-5 items) correction; not known to the client API here.
- No management list of collected entries (removal happens by the AH visit, as today).
- Shift/Ctrl clicks on recipes belong to feature 131.

## Design
- Files touched:
  - `Core/Data/BuyList.lua` (changed): `Build(store, orderBoard, orderIDs, options, recipeEntries?)` also sums
    `recipeEntries` (`{ recipeID, qty, mode = "item"|"mats" }`); result gains `recipeCount` and `missingRecipeEntries`
    (no produces / no reagents). New pure helpers `RecipeEntryAdd(list, recipeID, mode, qty)` and
    `RecipeEntryPrune(list, store)` (drop malformed and unknown recipes). The existing order behaviour stays byte-equal.
  - `UI/Window.lua` (changed): `addToBuyCollection` generalised to `rebuildBuyList()` used by the order path and the new
    recipe path; `showBuyDialog` gets a recipe mode `(recipeID, mode, qty)` with the mode fixed by the caller; two detail panel
    icon buttons (shown with Auctionator and a selected recipe, enabled per data); `UI.ClearBuyCollection` also wipes
    the recipe entries.
  - `Locales/deDE.lua` (changed): new strings.
  - `tests/test_buy_list.lua` (changed) + layout check of the detail request row (no overlap with and without the
    button).
- Data shape change: new local UI setting `db.ui.buyListRecipes[character] = { { r = recipeID, q = qty, m = "item"|"mats" } }`.
  Local only, read defensively (like `buyListOrders`); no `Store.SCHEMA` bump.
- Message shape change: none; nothing is sent.
- Pure logic lives in: `Core/Data/BuyList.lua`; WoW calls only in `Core/Game/Api.lua` / `Core/Game/Auctionator.lua`
  (unchanged).

## Tasks
- [x] T1 (M): `BuyList.Build` recipe entries ("item" and "mats"), merged sums with orders, `recipeCount`,
  `missingRecipeEntries`; `RecipeEntryAdd` (merge + cap 99), `RecipeEntryPrune`. Verify: `tests/test_buy_list.lua`
  new cases (see RF1-RF4); old cases unchanged.
- [x] T2 (M): `UI/Window.lua` shared rebuild path for orders and recipes, saved recipe entries, clear after the AH
  visit, chat lines with recipe count. Verify: offline suite green; in-game step 3 and 5.
- [x] T3 (M): buy dialog recipe mode (fixed mode from the caller, preview list). Verify: in-game step 1-2.
- [x] T4 (S): two detail panel icon buttons (only with Auctionator and a selected recipe; disabled with tooltip reason
  when data is missing). Verify: layout test, in-game step 1 and 4.
- [x] T5 (S): German strings, README, CHANGELOG, docs/status.md, doc.md. Verify: `tests/test_locales` (or equivalent)
  green.
- [x] T6 (S): deploy, hand over the in-game checklist. Verify: deploy line in log.md.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: recipe without `produces` (old scan, enchant) -> **Buy crafted item** disabled with reason, Build counts it in
   `missingRecipeEntries`, no error. Pinned by: T1, T3
2. RF2: same reagent from an order and from a recipe entry -> one line with the summed amount, subtract applied once.
   Pinned by: T1
3. RF3: saved `buyListRecipes` holds garbage (string, negative qty, unknown mode, recipe gone from the catalog) ->
   pruned, list still built. Pinned by: T1
4. RF4: crafted item and one of its reagents are the same item id (rare, but e.g. transmutes) -> summed, not doubled
   names. Pinned by: T1
5. RF5: the detail panel request row with the two extra icons on the narrowest window width -> no overlap with note box /
   Request button. Pinned by: T4

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged, nothing is sent.
- [x] Stored data: no `Store.SCHEMA` change; new local `db.ui.buyListRecipes` read defensively and pruned (RF3).
- [x] Trust model: catalog reagent names come from peers -> already cleaned by `searchName`; item names from the client.
  Dialog text uses `Api.ItemName` / `Model.ItemListText` like the order dialog.
- [x] Localization: only recipe ids and quantities stored; labels through `Text`; list name unchanged.
- [x] Load order: no new file.
- [x] Packaging: no new file; nothing to change.
- [x] UI layout: two icon buttons with tooltips, no text; layout check for the request row with and without Auctionator (RF5).
- [x] 3D models: n/a, no model.
- [x] Tests: `tests/test_buy_list.lua` extended (RF1-RF4).
- [x] Docs: README, CHANGELOG, docs/status.md, doc.md (T5).

## Decisions (user answers and design choices, newest last)
- 2026-12-15: one Auctionator list for orders and recipes, not a second list (one search per AH visit, same clearing).
- 2026-12-15: crafted item counts one per craft; yield is unknown.

- 2026-12-15: user: only the detail panel, once a recipe is selected; no row right-click menu.
- 2026-12-15: user: two separate buttons (crafted item, reagents) instead of a choice; each opens the dialog fixed to
  its mode, so "Subtract what I have" and the hint stay as for orders.

## Open questions
- none
