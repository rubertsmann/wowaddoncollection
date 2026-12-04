# Craft cost and flip columns

Status: in-game check open | Since version: 2.5.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
With Auctionator, the Recipes table shows four more columns for one craft of each recipe: **Craft cost** (the mats at
their AH price), **Best cost** (each mat bought or crafted from its own mats, whichever is cheaper, as deep as the guild's
recipes go), **Flip** and **Best flip** (the crafted item's AH price minus each cost). What you hold is never counted.

## How to use
- `/ps options` > Recipe list > "Craft prices in the Recipes table" (on by default; only there when Auctionator is
  loaded). Off: nothing is worked out and the four columns are gone from the table and the column checkboxes.
- Click a column title to sort, e.g. Best flip highest first. Each column can be switched off on its own.
- Flip is green with + (profit) or red with - (loss); blank when the item or a mat has no price.

## How it works
- Prices: `Api.AuctionPrice` (Auctionator `GetAuctionPriceByItemID`) and `Api.VendorPrice` (`GetVendorPriceByItemID`,
  what a merchant asks, stored by Auctionator when a merchant window showed the item). Both are table reads.
- `Model.CraftCosts(store, matPrice)` (`Core/View/Model.lua`), one per table refresh:
  - craft cost = sum of count x (AH price, else vendor price) over the recipe's own reagents;
  - bestItem(item) = min(AH, vendor, every guild catalog recipe making it: sum of count x bestItem(its reagents));
  - an item already being worked out higher up (loop, own item) or 6 levels deep counts with its buy price only;
  - every price asked once, every bestItem worked out once per refresh (cache).
- Reagent counts from the synced catalog must be whole numbers 1..1000, else the recipe gives no cost.
- `Model.BuildRecipeRows` sets `craftCost`, `bestCost`, `flip`, `bestFlip` when the lookups have `matPrice`; `UI/Window.lua`
  passes it only when `RecipeTable.CraftPricesOn(ui)`.
- Columns: `Core/View/RecipeTable.lua`, gated by the new `available` field of `Core/View/ColumnTable.lua` (not shown,
  not in the column checkboxes, not a sort key; a saved sort on one falls back to the default).
- Data: `ui.craftPrices = false` when switched off (nil = on). Messages: none.

## Localization
New strings in `Locales/deDE.lua`: "Craft cost", "Best cost", "Flip", "Best flip", the option label and its tooltip.

## Limits and known issues
- One item per craft is assumed: recipes that make several items show a flip that is too low.
- No 5% AH cut and no deposit in the flip.
- Best cost may use any guild member's recipe, not only yours.
- A best cost cached from a path cut short by a loop or the depth limit can be higher than the true best (never lower).
- Vendor prices only for items Auctionator has seen at a merchant; prices as fresh as its last scan.

## Changelog line
- Craft cost, Best cost, Flip and Best flip columns in the Recipes table (Auctionator), behind the option "Craft prices
  in the Recipes table".
