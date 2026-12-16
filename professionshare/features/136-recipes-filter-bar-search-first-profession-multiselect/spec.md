# 136 Recipes filter bar: search first, profession multiselect: spec

- Status: done
- Created: 2026-12-16
- Target version: 2.11.0 (UI only)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
In the Recipes tab filter bar the search box comes first (left), and the single-choice "All professions" dropdown
becomes a multiselect checkbox menu.

## Requirements
- R1: Filter bar order left to right: search, profession, category, players, show (`RecipeTable.FILTER_BAR`); the
  search hint is the box's placeholder text (and its tooltip), the box is wide enough for it in enUS and deDE; with
  135 the bar uses the full row width.
- R2: The profession menu is a checkbox menu (like Category / Players): any number of professions can be ticked;
  none ticked = all professions. The button reads "All professions", the one profession's name when one is ticked,
  or "Professions (n)" for several.
- R3: The recipe list shows the recipes of every ticked profession (`Model.BuildRecipeRows` with
  `state.professions` = set of canonical keys; nil/empty = all).
- R4: The category menu lists the categories of the ticked professions (union, one entry per category even when two
  professions make it, under the existing item-group titles). Ticked categories that no ticked profession has any
  more are dropped.
- R5: Changing the profession selection keeps search text, Players and Show; the menu stays open while ticking
  (checkbox menu behaviour). Ticked professions nobody holds any more drop out (`Model.LiveProfessions`).
- R6: `windowState.professionIndex` is replaced by `windowState.professions` (set); the fallback cycle button
  (client without menus) cycles "all -> each single profession".

## Non-goals
- No saved filter between sessions (the selection is window state, as today).
- No change to search semantics.

## Design
- Files touched:
  - `Core/View/RecipeTable.lua` (changed): `FILTER_BAR` = search 245, profession 130, category, players, show.
  - `Core/View/Model.lua` (changed): `RecipeFilterState.professions` (set) replaces `profession` in `BuildRecipeRows`,
    `RecipeCategories`, `RecipePlayerChoices`; new `Model.LiveProfessions(selection, choices)` and
    `Model.ProfessionFilterLabel(selection, choices)`.
  - `UI/Window.lua` (changed): `windowState.professions = {}` replaces `professionIndex`; search box first with the
    hint as placeholder (`Instructions`) and tooltip; profession menu `WowStyle1FilterDropdownTemplate` with
    "Show all" + `CreateCheckbox`; categories pruned on every profession change; cycle fallback.
  - `Locales/deDE.lua`: "Professions ({n})" = "Berufe ({n})".
  - Tests: new `tests/test_profession_multiselect.lua`; `test_recipe_table.lua` (order, fits); callers in
    test_core, test_categories, test_localization, test_recipe_player_filter moved to `professions`.
- Data shape change: none (window state only). Message shape change: none.

## Tasks
- [x] T1 (M): Model: `professions` set in `BuildRecipeRows` + `RecipeCategories` (union, profession tag per category)
  + tests. Verify: offline (none, one, two professions; unknown key; category of an unticked profession dropped).
- [x] T2 (S): filter bar reorder + layout test (search first, no overlap at minimum width). Verify: offline.
- [x] T3 (M): Window: checkbox profession menu, label, category menu grouping, replace `professionIndex` everywhere,
  fallback cycle button. Verify: in game, tick 2 professions, categories grouped, untick all = all.
- [x] T4 (S): docs. Verify: README/CHANGELOG/doc.md.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: Two professions share a category key (e.g. "Bag" from Tailoring and Leatherworking) -> one entry per
   profession group, ticking one filters only that profession's recipes, or one shared entry: decide in T1, test it.
   Pinned by: T1.
2. RF2: A ticked profession disappears (the last crafter left the guild) -> dropped from the selection, no empty list
   with a stale label. Pinned by: T1, T3.
3. RF3: Localized profession names (deDE peer data) map to the same canonical key -> one menu entry, not two.
   Pinned by: T1 (uses `Names.ProfessionKey`).
4. RF4: "Professions (n)" in German fits the button width; else truncate with tooltip. Pinned by: T2.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged.
- [x] Stored data: unchanged.
- [x] Trust model: n/a (profession keys already allow-listed by the store).
- [x] Localization: "Professions ({n})" added enUS/deDE; menu entries use `Names.Profession`.
- [x] Load order: unchanged.
- [x] Packaging: unchanged.
- [x] UI layout: `FilterBarLayout` rectangles + overlap test at minimum width; menu entries with tooltips unchanged.
- [x] 3D models: n/a.
- [x] Tests: Model multiselect tests, filter bar order test.
- [x] Docs: README, CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-16: "Multiselect combo box" = the client's checkbox menu dropdown (`WowStyle1FilterDropdownTemplate`, as
  Category and Players already use), not a new widget.
- 2026-12-16: Builds after 135, which frees the right end of the row.
- 2026-12-16 (RF1): a category two ticked professions share (belts from tailoring and leatherworking) is one entry;
  ticking it shows the matching recipes of every ticked profession. No profession titles in the category menu: the
  item-group titles stay, one more nesting level would make the long menu harder to scan.
- 2026-12-16: the search hint moved into the box (placeholder + tooltip): above the leftmost box it would touch the
  "Recipe drops" button at the window's top left (clean-UI rule: no overlap, even slightly).
- 2026-12-16: `state.profession` (single) removed, every caller migrated; liveness is the window's job
  (`Model.LiveProfessions`), so the Model filter stays exact.

## Open questions
- none
