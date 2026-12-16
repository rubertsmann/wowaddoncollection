# 136 Recipes filter bar: search first, profession multiselect

## What it does
The Recipes tab filter row starts with the search box (wider, "fulltext search" shown
inside the empty box; its tooltip says what is searched: name, reagent, slot or effect), followed by the profession, Category, Players and Show menus. The profession
menu is a checkbox menu: tick any number of professions; none ticked shows every profession. The button reads "All
professions", the ticked profession's name, or "Professions (n)".

## How to use it
Click the profession button, tick or untick professions (the menu stays open), "Show all" clears the ticks. Search,
Players and Show are kept while you change professions. A category no ticked profession makes any more is unticked.

## How it works
- Window state `windowState.professions` (set of canonical profession keys, `Names.ProfessionKey`) replaces the old
  index; `Model.LiveProfessions` drops ticks of professions nobody holds any more (then all).
- `RecipeFilterState.professions` filters `Model.BuildRecipeRows`, `RecipeCategories` (union; a category two
  professions share is one entry) and `RecipePlayerChoices`.
- `Model.ProfessionFilterLabel` builds the button text. Layout: `RecipeTable.FILTER_BAR`.
- Clients without menus: the button cycles all -> each single profession (right-click backwards).

## Limits
- The selection is not saved between sessions (window state, as before).
- The category menu keeps its item-group titles; it is not split per profession.

## Localization
"Professions ({n})" (deDE "Berufe ({n})"); profession names from `Names.Profession`.

## Verification
See [verify.md](verify.md).
