# 070 Recipe sources in the detail panel and drop sources: spec

- Status: verifying
- Created: 2026-12-03
- Target version: 2.2.0 (protocol 3.2, additive; schema unchanged)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Every selected recipe shows where it is learned (trainer, vendor, recipe item, and new: where its recipe item drops) in
its own subsection of the Recipes detail panel, and the guild learns drop places by looting normally.

## Requirements
- R1: The detail panel shows a "Learn it from" subsection for every selected recipe that has sources (learned or not),
  under the crafters; a recipe without sources shows no empty section. "Nobody in the guild knows this recipe." stays
  for not learned recipes.
- R2: The sources are listed one per line: trainer / vendor name and place, recipe item, drop ("Drops from {name}
  (place)"), learned elsewhere. More lines than fit: "+{n} more" with all of them in the tooltip of that line.
- R3: Looting a recipe item (a creature corpse, an object such as a chest, or fishing) records a drop fact: recipe,
  item, source (creature id, object id, or fishing), place and time, once per recipe and source.
- R4: Drop facts are shared with the guild like the other found facts and listed in Misc Items "Found recipes".
- R5: A 2.1.0 peer still accepts the records of a 2.2.0 finder (its trainer / vendor / item facts); it only does not
  see the drops.
- R6: Drop facts are validated by allow-list on receipt; the source name from another client is escaped on display.

## Non-goals
- Drop rates, which mobs drop it how often, or tracking every loot (only recipe items, only new facts).
- World-object names in other languages (the finder's name is shown, as for npcs).
- Quest rewards (they stay "learned elsewhere").

## Design
- Files touched:
  - `Core/Data/Discovery.lua` (changed): drop facts in a separate record field `d` = `{ ["<recipeID>:<itemID>:<c|o|f>:<id>"] =
    { at, m?, x?, y?, n?, loc? } }` (`c` creature id, `o` object id, `f` fishing with id 0); Sanitize / IsKnown /
    Record / Sources / PruneCovered learn `d`; at most 200 drop facts per record.
  - `Core/Game/Api.lua` (changed): `Api.LootRecipeItems()` reads the open loot window (GetNumLootItems,
    GetLootSlotLink, GetLootSourceInfo -> GUID -> creature / object id), and the unit name for a creature.
  - `Core/Game/DiscoveryReaders.lua` (changed): LOOT_OPENED reader; recipe item -> recipe with the existing matching.
  - `Core/View/Model.lua` (changed): `SourceText` for drops; `RecipeSourceLines` gives drops; FoundRecipeRows lists them.
  - `UI/Window.lua` (changed): the detail panel's sources subsection for every recipe; crafter lines move up when fewer.
  - `tools/recipe-dataset.lua` (changed): merges drops into the dataset (`d:<itemID>:<c|o|f>:<id>`).
  - `Locales/*.lua`, `docs/protocol.md` section 23, README, CHANGELOG.
- Data shape change: `found[name].d` (new optional field, no migration).
- Message shape change: `FOUND.found.d` (additive). A 2.1.0 Sanitize builds a clean copy of `name, rev, f, p` and drops
  `d`, so it keeps the rest of the record (checked in `Discovery.Sanitize`, R5).
- Pure logic lives in: Discovery, Model; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (M): Discovery: drop keys, Sanitize/limits, IsKnown, Record, Sources, PruneCovered. Verify: tests/test_recipe_drop_sources.lua
- [x] T2 (S): 2.1.0 compatibility: a record with `d` passes the 2.1.0 Sanitize shape (f/p kept). Verify: test
- [x] T3 (M): Api.LootRecipeItems + LOOT_OPENED reader (creature, object, fishing). Verify: tests/test_load.lua with fakes; in game loot
- [x] T4 (S): Model SourceText / RecipeSourceLines / FoundRecipeRows for drops. Verify: test
- [x] T5 (M): detail panel sources subsection for every recipe. Verify: in game, Recipes tab, select a learned recipe
- [x] T6 (S): dataset tool merges drops. Verify: tests/test_recipe_dataset.lua
- [x] T7 (S): protocol.md, locales, README, CHANGELOG, doc.md. Verify: tests/test_locales.lua

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a 2.1.0 peer receives a record with `d` -> keeps f and p, no error. Pinned by: T2
2. RF2: garbage `d` (bad key, 10000 entries, name with `|`) -> the whole record rejected, nothing shown. Pinned by: T1
3. RF3: loot from a player-made container / a mail / a vendor buyback (no creature/object GUID) -> no fact. Pinned by: T3
4. RF4: a looted item that matches several recipes or none -> no fact. Pinned by: T3
5. RF5: a recipe with 15 sources -> the panel shows a few lines and "+n more", nothing overlaps the Request controls. Pinned by: T5

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: `ns.PROTOCOL` additive 3.1 -> 3.2 (new optional field; older peers drop it in their clean copy).
- [x] Stored data: `Store.SCHEMA` unchanged; `found[name].d` optional, re-validated on load.
- [x] Trust model: `d` allow-listed in Discovery.Sanitize; `n` safe name, escaped in Model.
- [x] Localization: only ids sent; `n`/`loc` as for npcs; new strings in deDE.
- [x] Load order: no new file.
- [x] Packaging: no new file; features/ stays ignored.
- [x] Tests: tests/test_recipe_drop_sources.lua (new), test_load (loot reader), test_recipe_dataset (drops).
- [x] Docs: README, CHANGELOG, RELEASE_NOTES, docs/protocol.md section 23, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-03: drops in a separate field `d`, not a new kind in `f`: a 2.1.0 ParseKey rejects an unknown kind and with it
  the whole record (Discovery.Sanitize), so a new kind would hide every 2.2.0 finder's facts from 2.1.0 peers.

- 2026-12-04: the user asked to build and release it ("release the other thing and cleanup release and commit push").
- 2026-12-04: Recipes table AH price sort report: no cause found in the code (numeric sort, tested); the user said to
  leave it ("then ignore it").

## Open questions
- none
