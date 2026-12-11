# 125 Player filter in the Recipes tab: spec

- Status: verifying
- Created: 2026-12-11
- Target version: 2.9.0 (UI only; protocol and schema unchanged)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A "Players" checkbox menu in the Recipes tab filter bar, next to "Category", so the recipe overview shows only the
recipes that the checked guild members know.

## Requirements
- R1: The Recipes tab has a "Players" checkbox menu (same widget as the Category menu and the Professions mode
  "Players" menu): "Show all" first, then one checkbox per player with a recipe count, sorted by name.
- R2: The menu lists every player who knows at least one recipe in the current profession choice (and "Mine only"),
  with the number of those recipes. A checked player with 0 recipes there stays listed, so it can be unchecked.
- R3: Nothing checked = no player filter (today's behaviour). With players checked, a recipe row is shown when at least
  one checked player knows it, and its crafters (column, count, tooltip) list only the checked players.
- R4: The player filter combines with profession, Category, search text and "Mine only" (all must match). "Mine only"
  plus players that do not include me gives an empty list, not an error.
- R5: "Not learned" with players checked shows the recipes none of the checked players know, limited to the
  professions those players have (the same rule "Mine only" uses for my professions).
- R6: The button reads "Players" with nothing checked and "Players ({n})" with n checked, like "Category ({n})".
- R7: The Category menu counts follow the player filter (categories of the recipes the checked players know).
- R8: The filter is session only (like Category); changing the profession keeps the checked players.
- R9: Clients without the menu API get the cycle-button fallback: one player at a time, then everybody again.
- R10: The filter bar does not overlap at the minimum window width (780) beside 0 to 5 profession buttons, with the
  longest button texts in enUS and deDE. To make room the recipe count moves into the Name header ("Name (12)") and the
  profession dropdown shows only the profession ("All professions" for none).

## Non-goals
- No guild roster lookup: only players whose recipes are stored are offered (no online/offline state, no ranks).
- No saved filter across /reload or sessions.
- No player filter on the Orders, Mail or Misc Items tabs (Professions mode already has its own).
- No protocol, sync or stored-data change.

## Design
- Files touched:
  - `Core/View/Model.lua` (changed): `RecipeFilterState.players` (set of character keys, empty/nil = all). In
    `BuildRecipeRows` the crafter loop keeps a character only when `players` is empty or holds it (next to the
    `mineOnly` check). `addNotLearnedRows` limits the professions to those of the checked players (generalise the
    `mineOnly` "my professions" set to "the in-scope players' professions"). New `Model.RecipePlayerChoices(store,
    state)` -> `{ key, name, count }[]`: built from `BuildRecipeRows` with the same state minus `players`, `text`,
    `categories`, `notLearned`; checked players with 0 added; names through `Utility.ShortName` + escape; sorted like
    `ProfessionLevelChoices` (`byNameThenKey`). `RecipeCategories` passes `players` through (R7).
  - `Core/View/RecipeTable.lua` (changed): `FILTER_BAR` (width and gap per control), `PROFESSION_ICONS`, pure
    `FilterBarLayout(tabWidth, iconCount)` -> rects of the bar controls and my profession buttons, so the overlap test
    runs offline; `NameHeader()` / `shownCount` for the "Name (n)" header.
  - `UI/Window.lua` (changed): `windowState.players = {}`; `currentRecipeFilter` passes it; a `playerButton` checkbox
    menu after the Category menu with the cycle fallback; label update in `refreshRecipes`; every bar width from
    `RecipeTable.FILTER_BAR`; the bar count text is gone (`RecipeTable.shownCount` feeds the Name header); the profession
    dropdown reads the profession name or "All professions".
  - `Locales/deDE.lua`: new keys "Players ({n})", "Name ({n})", "All professions"; "Profession: {name}" removed (unused).
  - `tests/test_recipe_player_filter.lua` (new), registered in `tests/run.lua`.
- Data shape change: none (window state only).
- Message shape change: none.
- Pure logic lives in: Model (filter, choices) and RecipeTable (layout); WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (M): `players` in `BuildRecipeRows` (rows + crafters) and `RecipeCategories`. Verify: `test_recipe_player_filter` (one/two players, none checked, unknown key, with Mine only, with Category).
- [x] T2 (S): `players` in `addNotLearnedRows` (professions of the checked players). Verify: same test, Not learned cases.
- [x] T3 (S): `Model.RecipePlayerChoices`. Verify: same test (counts per profession, checked player with 0 kept, sort, escaped names).
- [x] T4 (S): `RecipeTable.FilterBarLayout` + overlap test at 780 beside 0-5 profession buttons with the longest enUS/deDE labels; Name header count. Verify: `test_recipe_table` filter bar and Name header cases.
- [x] T5 (M): Window: Players menu, fallback button, label, count text moved, state wiring. Verify: deploy, `/reload`, in-game steps in verify.md.
- [x] T6 (S): Locales key, README, CHANGELOG, docs/status.md, doc.md.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a checked player whose record is gone (left the guild, data reset) -> row filter ignores the stale key, menu still shows it with 0 so it can be unchecked, no Lua error. Pinned by: T1, T3
2. RF2: "Mine only" + checked players without me -> empty list and "0 recipes", no error. Pinned by: T1
3. RF3: "Not learned" + players -> uses only their professions; never shows recipes of professions none of them has. Pinned by: T2
4. RF4: a player name with "|" or colour codes from peer data -> escaped in the menu label. Pinned by: T3
5. RF5: minimum window width, German labels, 5 profession buttons -> bar controls do not overlap or clip. Pinned by: T4

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: `ns.PROTOCOL` decision: unchanged, reason: view-side filter over stored data only.
- [x] Stored data: `Store.SCHEMA` decision + migration: unchanged; the filter is session window state.
- [x] Trust model: peer data validated by allow-list; peer strings escaped before display: player names escaped in the menu (RF4); keys are compared, never displayed raw.
- [x] Localization: only IDs stored/sent; UI text through `ns.L`; notes limited in bytes (UTF-8 safe): new keys "Players ({n})", "Name ({n})", "All professions" in deDE (`test_locale_files`).
- [x] Load order: TOC updated, new file position justified: n/a, no new runtime file.
- [x] Packaging: `.pkgmeta` / `tools/pipeline.json` (`ship`, `embeds`, `dev.replace`) still include/exclude correctly: n/a, no new runtime file; the new test file sits under `tests/` (already excluded).
- [x] UI layout: no overlap (pure layout rects + overlap test for every state), icons first with tooltips (GuildGames: `docs/ui-rules.md`), or n/a: T4 layout rects + overlap test; the menu matches the existing Category/Show menus (text menus, as in that bar).
- [x] 3D models: n/a, no models.
- [x] Tests: new `tests/test_recipe_player_filter.lua`; adversarial: stale key, Mine only without me, Not learned scope, escaped names, empty store.
- [x] Docs: README (Recipes tab filters), CHANGELOG 2.9.0 line, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-11: Addon ProfessionShare, place: the Recipes tab (recipe overview); a filter by player (user answer).
- 2026-12-11: Multi-select checkbox menu, "at least one checked player knows it" (OR), like the Category menu and the Professions mode Players menu (one pattern for all filter menus).
- 2026-12-11: Crafters shown in a row narrow to the checked players, like "Mine only" narrows them to me (the column then answers "which of my picks can craft it").
- 2026-12-11: Session only, kept across profession changes (players span professions; categories reset because they differ per profession).
- 2026-12-11: ~~The recipe count moves to the hint line above the bar~~ superseded: the hint line's right end is under the Options button.
- 2026-12-11: The user said "implement it" without answering "Online now": built without it.
- 2026-12-11: Room for the menu (DEVIATION, see log): my profession buttons (up to 5) share the bar's row at the right, so
  the count moves into the Name header ("Name (12)"), the profession dropdown drops its "Profession:" prefix, and the
  widths shrink (profession 130, category 115, players 95, search 120, show 105).

## Open questions
- "Online now" quick pick in the Players menu: not built; a follow-up if wanted (needs: user).
- Seen in the simulator, not caused here: the pulsing "CLICK HERE ->" (all my professions at 0 recipes) overlaps the
  Show menu, as it did before this feature. Candidate bug (needs: user OK to open it).
