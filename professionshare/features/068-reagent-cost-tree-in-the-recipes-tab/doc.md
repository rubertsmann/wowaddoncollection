# Reagent cost tree in the Recipes tab

Status: built, in-game check open | Since version: unreleased | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The Reagents list of the Recipes tab's detail panel works like the mail compose window. A reagent that a known recipe
makes has a **+**: it shows that recipe's reagents indented under it (Steel Bar -> Iron Bar + Coal -> Iron Ore), so you
can see and choose whether to buy a reagent or craft it. With Auctionator every line shows what it costs you, and the
panel sums your choice.

## How to use
- Recipes tab > select a recipe. The quantity in the Request box (bottom left) sets how many crafts are counted.
- Each line: name and have/need (bags and bank; green all, yellow part, grey none). **+** opens a line, **-** folds it
  and everything under it. Open lines are kept per recipe until you log out or reload.
- With Auctionator:
  - right column: what the missing part costs (missing x price); an opened line shows the sum of its lines in blue.
  - hover: the item tooltip plus "Buy: X" and "From its reagents: Y", the two ways side by side.
  - under the list, stacked icon rows (hover one for what it means): coins = to buy for the chosen way ("+n ?" when n
    lines have no price), bag = the reagents' auction value, the item's icon = the crafted item's value, green + /
    red - = item minus reagents.
- Recipes table: the columns "AH price" (crafted item, Auctionator) and "Vendor price"; switch them off in the options
  like the other columns.
- Lines under a reagent you already hold in full are grey: they show what crafting it would cost but are not counted.

## How it works
- `Core/View/Model.lua` `Model.ReagentTree(store, recipeID, quantity, opened, options)`: lines and totals; the held
  count is used once over all lines (first line first); a broken-down line covers what it is missing (its full need
  when nothing is missing, then its lines are `covered`). Same recipe choice (`Model.RecipeForItem`, my own recipes
  first) and loop guard (max 6 levels, no item twice on a path) as the compose window.
- `UI/Window.lua`: a scroll area of pooled lines (`MailPanel.CreateScrollArea`), the cost icon rows under it;
  `UI.ToggleReagentLine(recipeID, key)` opens/folds, `UI.SelectRecipe`, `UI.ReagentTreeShown` (what was drawn).
- Prices: `Api.AuctionPrice` (Auctionator's last scan), only when `Api.HasAuctionPrices()`.
- Data: none stored (open lines in the window state). Messages: none.

## Localization
New strings in `Locales/deDE.lua`: the cost row titles and tooltips ("To buy", "Reagent value", "Item value",
"Difference" and one explanation each), "Buy: {value}", "From its reagents: {value}", "From its reagents: no price for
every part", "You hold the item above in full: not counted in To buy.", the column titles "AH price" and "Vendor
price". Item names come from the client, escaped.

## Limits and known issues
- One item per craft is assumed (as in the compose window): recipes that make several items overstate the cost.
- Only recipes in the guild catalog can be broken down; only Auctionator prices, as fresh as its last scan.
- The reagent area shows 5 lines, more scroll.
- With the two price columns the table needs more width; a narrow window scrolls the table sideways.

## Changelog line
- Reagent costs in the Recipes tab: + / - breaks reagents down, Auctionator cost per line, icon rows for to buy,
  reagent value, item value and difference; AH price and vendor price columns in the table.
