# Buy list from the recipe overview

Status: built, in-game checks open | Since version: 2.10.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
With Auctionator installed, the Recipes tab detail panel of a selected recipe has two buy icons next to **Request**:
one puts the **crafted item** on the Auctionator buy list, the other the **reagents** to craft it, each times the
quantity in the box. It is the same buy list the order actions fill (feature 044/046): one Auctionator list, searched
at the next auction house visit.

## How to use
- UI: Recipes tab -> select a recipe -> set the quantity -> coin icon (**Buy the crafted item with Auctionator**) or
  cloth icon (**Buy the reagents with Auctionator**) -> the buy dialog shows what is added, **Subtract what I have**,
  when the search runs and what is collected so far -> **Add**.
- An icon is greyed out, with the reason in its tooltip, when the recipe makes no item (enchant, old scan) or has no
  reagent data yet.
- Adding the same recipe the same way again adds to its quantity (up to 99).
- After the auction house search ran, the collected orders and recipes start fresh, as before.
- Commands: none.

## How it works
- Data (SavedVariables): `db.ui.buyListRecipes[character] = { { r = recipeID, q = quantity, m = "item"|"mats" } }`,
  next to `db.ui.buyListOrders`. Local only, pruned on every rebuild (malformed entries, recipes no longer in the
  catalog). No schema change.
- Messages: no change; nothing is sent.
- Modules: `Core/Data/BuyList.lua` (`Build` sums orders and recipe entries per item; `RecipeEntryAdd`,
  `RecipeEntryPrune`), `Core/View/Model.lua` (`RequestRowLayout`: the request row with and without the icons; the note
  box gives up 30 px), `UI/Window.lua` (icons, `UI.ShowRecipeBuyDialog`, one `rebuildBuyList` for orders and recipes).
- The crafted item is counted one per craft (`produces` of the catalog); the client gives no yield count.

## Localization
Labels through `Text` (German in `Locales/deDE.lua`); item names from the client; only ids and quantities are stored.

## Limits and known issues
- No sub-reagents (bars are bought as bars), as for orders.
- Crafts that make more than one item still count one item per craft.
- Not checked in the game yet (verify.md).

## Changelog line
- Recipes tab (with Auctionator): two icons in the detail panel put the crafted item or its reagents on the Auctionator
  buy list (feature 132).
