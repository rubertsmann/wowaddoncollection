# 073 Trainers table: spec

- Status: done
- Created: 2026-12-04
- Target version: next minor after 2.2.0 (UI only; protocol and schema unchanged)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A "Trainers" mode in the Misc Items tab lists every known profession trainer (found by guild members, plus any the
shipped dataset names) with the profession it teaches, where it stands and what it teaches, sortable and filterable by
profession.

## Requirements
- R1: The Misc Items mode dropdown has a "Trainers" mode with one row per trainer npc and profession, built from the
  trainer facts (`"<recipe>:t:<npc>"`) of every found record (`db.found`) and the `t:<npc>` sources of the shipped
  dataset. Columns: Trainer (name), Profession, Where (zone and coordinates), Recipes (count taught as known here),
  Skill (lowest-highest skill to learn), Found by, When (optional, hidden by default).
- R2: The profession of a trainer row comes from its recipes (`RecipeIndex` skill line -> profession); an entry the
  index does not know (e.g. a skill rank) counts for the trainer's one known profession; only a trainer with no known
  profession (or several) shows a "?" row. Nothing is dropped. (Changed by bug B012.)
- R3: Every column sorts (as the other Misc modes); default: Profession A-Z (ties by trainer name). Sort and columns are
  saved per mode in `db.ui`.
- R4: A "Professions" multiselect checkbox menu filters the rows (nothing checked = all, "Show all" clears, stale keys
  ignored); the search box matches trainer, profession and place.
- R5: Selecting a row shows the recipes the trainer teaches (by skill, then name) under the table; the row tooltip shows
  trainer, profession, place and the recipes (at most 20 lines, then "+n more").
- R6: Npc names and finder names (peer data) are escaped; trainers found by me are marked.
- R7: Found by = the member who recorded the trainer first (earliest fact); a dataset-only trainer shows an empty Found by.

## Non-goals
- No static list of every trainer in the game (user decision 2026-12-04: found trainers only).
- No new data recorded or sent; only the trainer facts the discovery feature (069) already records.
- No map pins / waypoints.

## Design
- Files touched:
  - `Core/View/Model.lua` (changed): `Model.BuildTrainerRows(store, state, mapNameFunction)`, `Model.TrainerProfessionChoices(store)`.
  - `Core/View/MiscTables.lua` (changed): mode `"trainers"` and its `ColumnTable` (`trainerColumns`, `trainerSort`).
  - `UI/Window.lua` (changed): the Professions filter menu (the 072 filter helper takes a choices function now), row
    filler with tooltip, detail and empty texts, refresh wiring.
  - `Locales/deDE.lua` (changed): new strings.
  - `tests/test_trainers_table.lua` (new).
- Data shape change: none (`db.ui` gains two optional keys through ColumnTable).
- Message shape change: none.
- Pure logic lives in: Model, MiscTables, Discovery (read only).

## Tasks
- [x] T1 (M): Model rows and choices, tests first. Verify: `tests/test_trainers_table.lua`
- [x] T2 (S): MiscTables mode. Verify: test in the same file
- [x] T3 (M): Window menu, filler, tooltip, detail, wiring. Verify: suite (load test) + in game
- [x] T4 (S): deDE strings. Verify: `test_locale_files`
- [x] T5 (S): docs. Verify: read

## Review Focus (failure modes a happy-path test would miss)
1. RF1: the same trainer recorded by two members (different recipes, since only new facts are recorded) -> one row with
   all recipes, Found by = earliest. Pinned by: T1 test
2. RF2: a trainer offering an entry unknown to the index -> still one row (merged into its profession); a trainer with
   only unknown entries -> a "?" row. Pinned by: T1 tests (B012)
3. RF3: an npc name with `|` codes from a peer -> escaped. Pinned by: T1 test
4. RF4: a trainer without a place (no `p` entry, not in the dataset) -> name "#<npcID>", empty Where, no error. Pinned by: T1 test
5. RF5: a filter on a profession no trainer has any more -> ignored, not an empty table. Pinned by: T1 test

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged, reason: reads stored found records only.
- [x] Stored data: `Store.SCHEMA` unchanged; two optional `db.ui` keys.
- [x] Trust model: found records are already sanitized on receipt (`Discovery.Sanitize`); npc and finder names escaped here.
- [x] Localization: labels through `addon.Text`; npc names as the finder's client showed them (as the Found recipes mode).
- [x] Load order: no new file.
- [x] Packaging: no new shipped file.
- [x] Tests: `tests/test_trainers_table.lua` (RF1-RF5).
- [x] Docs: README, CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-04: found trainers only, no static list of all trainers (user, answer to the scope question).
- 2026-12-04: a Misc Items mode like 072, with a Professions checkbox menu ("for which profession").
- 2026-12-04: the Professions menu counts trainers per profession, not recipes ("Leatherworking (3)" = three trainers).
- 2026-12-04: dataset trainers (`t:` sources) are included too, so a future dataset with trainers shows them without code changes.

## Open questions
- none
