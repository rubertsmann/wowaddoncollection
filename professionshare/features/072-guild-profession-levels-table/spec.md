# 072 Guild profession levels table: spec

- Status: done
- Created: 2026-12-04
- Target version: next minor after 2.2.0 (UI only; protocol and schema unchanged)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A "Professions" mode in the Misc Items tab lists every known guild member's professions with their skill level, filterable
by player and profession (multiselect) and sortable by every column, so you can see who has how much of what.

## Requirements
- R1: The Misc Items mode dropdown has a "Professions" mode; it shows one row per stored character and profession
  (`db.chars[*].professions`), with the columns Player, Profession, Skill (rank), Max, Recipes (count of known recipes),
  Level (character level, optional, hidden by default).
- R2: Every column header sorts the table (ascending / descending, as the other Misc modes); the default sort is Skill
  descending. Sort and shown columns are remembered per mode in `db.ui` like the other modes.
- R3: A "Players" multiselect dropdown (checkbox per known player, "Show all" resets) and a "Professions" multiselect
  dropdown (checkbox per profession present in the data) filter the rows; nothing checked in a dropdown means no filter
  on that dimension. Both filters combine (AND). The choice lasts for the session (window state, not saved).
- R4: The search box of the tab also filters this mode (words in any order over player and profession name).
- R5: Player names (peer data) are escaped before display; profession names come from `Names.Profession` (viewer's
  language, as the other tables).
- R6: My own rows are marked (`*`, as in the other modes); the count text shows the number of rows.
- R7: Clients without menu dropdowns get cycle buttons (one player / one profession at a time), as the faction filter does.

## Non-goals
- No new data is collected or sent; a member whose ranks are unknown shows 0.
- No grid/pivot view (player x profession matrix); sorting by Profession then Skill answers "who has how much of what".
- Filters are not saved across sessions.

## Design
- Files touched:
  - `Core/View/Model.lua` (changed): `Model.BuildProfessionLevelRows(store, state)` and `Model.ProfessionLevelChoices(store)`
    (players and professions present, sorted by name).
  - `Core/View/MiscTables.lua` (changed): mode `"professions"` and its `ColumnTable` (settings keys `professionLevelColumns`,
    `professionLevelSort`).
  - `UI/Window.lua` (changed): two filter dropdowns in `buildAvailableTab`, a row filler, wiring in `refreshOffers`,
    detail and empty texts.
  - `Locales/*.lua` (changed): new strings.
  - `tests/test_profession_levels.lua` (new), registered in `tests/run.lua`.
- Data shape change: none (`db.ui` gains two keys through the existing ColumnTable settings).
- Message shape change: none.
- Pure logic lives in: Model, MiscTables; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (M): Model rows + choices with filters and search, tests first. Verify: `tests/test_profession_levels.lua`
- [x] T2 (S): MiscTables mode and column table. Verify: test in the same file (mode, columns, default sort)
- [x] T3 (M): Window: dropdowns, row filler, refresh wiring, texts. Verify: offline load test + in-game
- [x] T4 (S): Locales (enUS keys, deDE). Verify: locale tests in the suite
- [x] T5 (S): Docs (doc.md, README, CHANGELOG, docs/status.md). Verify: read

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a peer name with `|` codes -> shown escaped. Pinned by: T1 test
2. RF2: a filtered player or profession that no longer exists (record pruned) -> the filter does not hide everything
   forever: stale keys are ignored when no row matches them. Pinned by: T1 test
3. RF3: the same profession stored under a name key in one language and a skill-line id -> one profession choice
   (canonical key via `Names.ProfessionKey`). Pinned by: T1 test
4. RF4: a character record without professions or with rank nil -> no error, rank shown 0. Pinned by: T1 test
5. RF5: switching modes hides the filter dropdowns of the other modes. Pinned by: T3 in-game

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged, reason: reads stored data only.
- [x] Stored data: `Store.SCHEMA` unchanged; two new `db.ui` keys, optional, default when missing.
- [x] Trust model: player names escaped; ranks already sanitized by `Store` on receive (SafeInteger 0..1000).
- [x] Localization: only keys stored; labels through `addon.Text`.
- [x] Load order: no new file.
- [x] Packaging: no new shipped file; tests excluded as before.
- [x] Tests: `tests/test_profession_levels.lua` with escape, stale filter, canonical key, missing rank cases.
- [x] Docs: README, CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-04: a new Misc mode instead of a separate tab (the user asked for it "under misc"; every Misc mode is a mode of one table).
- 2026-12-04: two multiselect dropdowns (Players, Professions) instead of one mixed list (a guild has many players; two
  short lists read better). Empty selection = everything.
- 2026-12-04: the user called it a mini feature and asked to build it; plan written and built in one go (no separate plan review).

## Open questions
- none
