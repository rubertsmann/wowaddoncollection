# Player filter in the Recipes tab

Status: verifying | Since version: 2.9.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The Recipes tab has a **Players** menu next to **Category**. Tick one or more guild members to see only the recipes
they know; the crafters of each row then list only the ticked members. Nothing ticked shows everybody, as before.

## How to use
- UI: `/ps` -> Recipes -> **Players** -> tick members ("Show all" clears). The button shows how many are ticked.
- It combines with the profession dropdown, Category, the search box and Show > Mine only / Not learned. With
  Not learned, the greyed rows are the recipes none of the ticked members know, in their professions.
- The recipe count is now in the Name column header ("Name (12)"); the profession dropdown shows just the profession
  ("All professions" for none).
- Commands: none.

## How it works
- Data (SavedVariables): none; the ticked players are window state for the session.
- Messages: no change.
- Modules: `Core/View/Model.lua` (`RecipeFilterState.players`, `BuildRecipeRows`, Not learned scope,
  `RecipePlayerChoices`), `Core/View/RecipeTable.lua` (filter bar widths and `FilterBarLayout`, `NameHeader`),
  `UI/Window.lua` (menu, labels).
- A ticked member whose data is gone is ignored by the filter (only such members ticked = no filter) and stays in the
  menu with 0, so it can be unticked.

## Localization
New strings "Players ({n})", "Name ({n})", "All professions" (deDE: "Spieler ({n})", "Name ({n})", "Alle Berufe").
Player names come from guild data and are escaped in the menu. Nothing is sent.

## Limits and known issues
- Only members with stored recipe data are offered; no online state or guild rank.
- Not saved across `/reload`.
- Not caused here: the pulsing "CLICK HERE ->" (your professions have no stored recipes yet) overlaps the Show menu.

## Changelog line
- Recipes tab: a **Players** menu filters the recipes by the guild members who know them; the recipe count moved into the Name header.
