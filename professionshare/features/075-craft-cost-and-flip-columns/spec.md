# 075 Craft cost and flip columns: spec

- Status: verifying
- Created: 2026-12-04
- Target version: 2.5.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
The Recipes table shows, per recipe and for one craft, what the mats cost at the auction house, what they cost when
every mat is bought or crafted from lower-level mats (whichever is cheaper), and the flip difference to the crafted
item's AH price for both.

## Requirements
- R1: New column "Craft cost": sum of `count x matPrice(reagent)` over the recipe's own reagents, for one craft.
  `matPrice` = Auctionator AH price, else Auctionator's vendor price; blank when one reagent has neither.
- R2: New column "Best cost": sum of `count x bestCost(reagent)`, where
  `bestCost(item) = min(AH price, vendor price, cheapest recipe that makes the item: sum count x bestCost(its reagents))`,
  recursive down to the lowest mats. Unknown prices are skipped in the min; blank only when no way has a price.
- R3: New column "Flip": crafted item's AH price - Craft cost. New column "Best flip": crafted item's AH price - Best cost.
  Raw difference (no 5% AH cut). Blank when either side is blank. Shown green with "+" when > 0, red with "-" when < 0.
- R4: Bags, bank and any held count are never used in these four values (pure market prices).
- R5: The four columns sort as numbers (blank rows last, as the existing AH price column) and can be switched off one by
  one in the column menu like the other optional columns.
- R9: A global option "Craft prices in the Recipes table" (settings page, "Recipe list" section above the column
  checkboxes, shown only when Auctionator's price API is there; account-wide `ui.craftPrices`). Off, or Auctionator not loaded: nothing is calculated, and the four columns
  are not in the table and not in the column menu. A saved sort on one of them falls back to the default sort.
  Switching the option redraws the table at once. Default: on (see Open questions).
- R6: Loops (A made from B, B made from A) and deep chains end: an item never appears twice on its own path, the
  breakdown stops after 6 levels (`COMPOSE_MAX_DEPTH`); at the stop the item counts with its buy price only.
- R7: Performance: one table refresh asks Auctionator at most once per distinct item (AH and vendor each), and
  `bestCost` is worked out once per item per refresh (cache), whatever the number of recipes using it.
- R8: "Not learned" rows get the four values as well (same row filler).

## Non-goals
- Held items (bags/bank): the detail panel's reagent tree keeps doing that.
- The 5% AH cut, deposit, crafting time.
- Recipes that make several items per craft: one item per craft is assumed (as in the cost tree), so their flip is understated.
- A tooltip that explains the chosen buy/craft path per mat (possible follow-up; the detail panel's tree shows it by hand).
- Restricting "Best cost" to recipes this character knows: every recipe in the guild catalog may be used (see Decisions).

## Design
- Files touched:
  - `Core/View/Model.lua` (changed): new `Model.CraftCosts(store, matPrice)` -> `{ plain = fun(recipeID), best = fun(recipeID) }`
    with per-item caches (bestCost, in-progress marks for loops, price cache). `RecipeLookups` gets `matPrice`
    (`fun(itemID): ah, vendor`). `BuildRecipeRows` makes one calculator per call; `fillItemColumns` sets
    `craftCost`, `bestCost`, `flip`, `bestFlip` on the row.
  - `Core/Game/Api.lua` (changed): `Api.VendorPrice(itemID)` (Auctionator `GetVendorPriceByItemID`, pcall, same range checks
    as `Api.AuctionPrice`).
  - `Core/View/RecipeTable.lua` (changed): four numeric columns `craftCost`, `bestCost`, `flip`, `bestFlip`, marked
    `available = RecipeTable.CraftPricesOn`; `RecipeTable.CraftPricesOn(ui)` / `SetCraftPrices(ui, on)` (setting on and
    Auctionator prices available; the Auctionator check is injectable for tests).
  - `Core/View/ColumnTable.lua` (changed): optional column field `available(ui)`; an unavailable column is not shown,
    not offered in the column menu (`columnTable.MenuKeys(ui)`), and not used as sort key.
  - `UI/Alerts.lua` (changed): the checkbox in the "Recipe list" section; the column checkboxes of unavailable columns
    are hidden; the sort cycle skips them; on change the Recipes table is redrawn.
  - `Core/View/Model.lua` also gets `Model.SignedMoneyText` (green +/red -), used by the flip cells and the detail
    panel's difference row (it replaces the inline code there).
  - `UI/Window.lua` (changed): `matPrice` lookup; cells via `MoneyText`, flip coloured with sign.
  - `Locales/deDE.lua` (changed): four column titles, option label and tooltip.
- Verified in Auctionator's source (installed copy): `GetAuctionPriceByItemID` = `Auctionator.Database:GetPrice(tostring(id))`,
  `GetVendorPriceByItemID` = `AUCTIONATOR_VENDOR_PRICE_CACHE[tostring(id)]` (filled when a merchant is opened). Both are table reads.
- Data shape change: none. Message shape change: none.
- Pure logic lives in: `Core/View/Model.lua`; WoW / Auctionator calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): `Api.VendorPrice` with range checks. Verify: `tests/test_auction_price.lua` new cases (missing API, error, garbage values).
- [x] T2 (M): `Model.CraftCosts` plain + best with caches and loop/depth guard. Verify: `tests/test_craft_costs.lua`.
- [x] T3 (S): Row fields in `BuildRecipeRows` / `fillItemColumns`, incl. not-learned rows. Verify: `tests/test_craft_costs.lua` row cases.
- [x] T4 (S): Four columns in `RecipeTable.lua`, sort with blanks and negatives. Verify: column/sort test cases.
- [x] T4b (S): `available` in ColumnTable (shown, menu, sort fallback) + `CraftPricesOn`, option checkbox in
  `UI/Alerts.lua`; `BuildRecipeRows` gets no `matPrice` when off. Verify: column table test cases (off -> hidden, not in
  menu, sort fallback; on -> shown), test that no price is asked when off.
- [x] T5 (S): `UI/Window.lua` cells (money text, coloured sign) + `deDE.lua` titles. Verify: `tests/test_load.lua`, locale key test; in game.
- [x] T6 (S): Performance case: 3000 synthetic recipes sharing mats, count price calls <= distinct items. Verify: test.
- [x] T7 (S): README, CHANGELOG, docs/status.md, doc.md. Verify: read.
- [ ] T8: In-game check with Auctionator (user). Verify: screenshot of the table sorted by Best flip.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: Loop A<-B<-A or a recipe that uses its own product -> terminates, no stack overflow, finite value. Pinned by: T2
2. RF2: Peer-synced catalog with a huge or fractional reagent count -> no overflow / nonsense; counts outside 1..1000 or
   non-integers make that recipe unusable for the breakdown and the plain cost blank. Pinned by: T2
3. RF3: A cached bestCost from inside a loop (cut short) reused at the top -> documented order-dependence; never cheaper
   than a real way to get the item. Pinned by: T2
4. RF4: Auctionator missing, old (no `GetVendorPriceByItemID`) or erroring -> columns empty, no Lua error. Pinned by: T1, T5
6. RF6: Option off with a saved sort on "Best flip" or a saved `recipeColumns.bestFlip = true` -> default sort, column
   absent, no price calls. Pinned by: T4b
5. RF5: Sorting with nil and negative values -> blanks last in both directions, negatives below zero. Pinned by: T4

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: `ns.PROTOCOL` decision: unchanged, reason: local display only, nothing sent.
- [x] Stored data: `Store.SCHEMA` decision + migration: unchanged; new local key `ui.craftPrices` (boolean, validated,
  default on); column visibility uses the existing `ui.recipeColumns` table, new keys default to shown.
- [x] Trust model: reagent ids/counts come from the synced catalog: counts range-checked (RF2); names not shown in these cells.
- [x] Localization: four titles and the option text through `addon.Text`, deDE added; money text by `Model.MoneyText`.
- [x] Load order: no new file.
- [x] Packaging: no new file; `.pkgmeta` unchanged.
- [x] Tests: new `tests/test_craft_costs.lua` (loops, depth, unpriced, vendor fallback, cheapest of several recipes,
  held count ignored, call counts), additions to `tests/test_auction_price.lua`.
- [x] Docs: README, CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-04: Four columns: craft cost, best (optimized) cost, flip, best flip (user request).
- 2026-12-04: Best cost is worked out from the lower-level mats, never with held amounts (user).
- 2026-12-04: Flip is the raw difference, no 5% AH cut (user).
- 2026-12-04: Mats without AH price fall back to Auctionator's vendor price (user).
- 2026-12-04: Columns shown by default, empty without Auctionator (user).
- 2026-12-04: Best cost may use any recipe in the guild catalog that makes the mat, cheapest wins; buy price is
  min(AH, vendor) there (assumption by claude: "best price" over every known way; user did not choose mine-only).

- 2026-12-04: Global option gates the calculation and the columns (user, mid-planning message).
- 2026-12-04: User said "implement it" without answering the open questions: option on by default, Best cost from the
  whole guild catalog (as planned).
- 2026-12-04: The option sits in the "Recipe list" section next to the column checkboxes, not in the Auctionator
  section (that section only shows when Auctionator's shopping list API is there and talks about the buy list).

## Open questions
- none (defaults above; the user can still change them)
- Should Best cost use only recipes this character knows instead of the whole guild catalog? (needs: user; default above)
