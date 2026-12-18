# 178 Quest item loot places on the map: spec

- Status: verifying
- Created: 2026-12-18
- Target version: 2.16.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Where a quest line item was looted is recorded like an observed drop, the quest line's item row gets a map icon for
the newest loot place, and the More info panel lists every loot place as a normalized location with its own map icon.

## Requirements
- R1: An item the shipped quest lines ask for (QuestLines.IsTracked) that I loot myself is counted at its place in my
  observed drops record, whatever its quality (white and grey quest items included). Loot from an item opened in the
  bags still does not count. Rare or better items count as before.
- R2: The place is the normalized one of observed drops: instance id inside a dungeon, else uiMap + x/y rounded to a
  whole percent, plus the creature when the loot window tells it. Shared with the guild like any observed drop (the
  same "lootp" record, privacy switch and sync), so a guild member's loot shows too.
- R3: The quest line's item row has a map icon under its source icon. It pins the place of the NEWEST loot of that
  item (mine or the guild's) that has a map position; greyed out with "No position known for this place." when there
  is none (never looted, or only inside an instance).
- R4: More info: every drop line seen on Forever (badge F or D+F) carries the newest matching map position; the line
  shows the place as "Zone x, y" and a map icon left of the count column. Click: world map with the game's pin, one
  chat line, as the quest places (177).
- R5: Lines without a map position (Classic data only, instance places, unknown place) show no map icon.

## Non-goals
- Pins for the Classic data's drop zones (no coordinates in the dataset).
- A separate record type or message for quest items; the loot count history beyond what observed drops keep (8 places
  per item, 250 items per record).

## Design
- Files touched:
  - `Core/Data/ItemSources.lua` (changed): `Counted(itemID, quality)` (rare or better, or a quest line item);
    `Record` and `NoteSlots` use it; `PlacePin(placeRow, lookups)`, `LatestPin(itemID, lookups)`; drop lines carry `pin`.
  - `Core/Game/Drops.lua` (changed): the loot hook asks `Counted` instead of the quality alone.
  - `Core/View/QuestLineView.lua` (changed): item rows carry `pin` (LatestPin); item layout gets a `map` cell under the
    source cell, the details line ends before it.
  - `Core/View/ItemInfoView.lua` (changed): `Cells` gets a `map` cell between text and extra.
  - `UI/QuestLineWindow.lua` (changed): item row map button; `QuestLineWindow.CreateMapButton`/`FillMapButton` shared.
  - `UI/ItemInfoWindow.lua` (changed): map button on rows whose line has a pin.
  - `Locales/deDE.lua`, tests.
- Data shape change: none (the same lootp record; quest items are just more item ids in it).
- Message shape change: none. Older peers take the entries as they are (Sanitize checks ids and place keys only).
- Pure logic lives in: ItemSources, QuestLineView, ItemInfoView; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): `ItemSources.Counted`, Record/NoteSlots/Drops use it. Verify: test_quest_item_places.
- [x] T2 (S): `PlacePin`, `LatestPin`, pins on drop lines. Verify: test_quest_item_places.
- [x] T3 (M): view cells (quest item row map cell, More info map cell) + window buttons. Verify: overlap tests,
  test_load smoke, in game.
- [x] T4 (S): deDE strings, docs. Verify: test_locale_files.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a white quest item with no loot window slot (quality from the item cache) -> still counted. Pinned by: T1.
2. RF2: a white item that is not a quest line item -> not counted. Pinned by: T1.
3. RF3: newest place is inside an instance, an older one outside -> the button pins the newest place WITH a map
   position. Pinned by: T2.
4. RF4: shipped `f` places (folded, no time) are never picked as "latest". Pinned by: T2.
5. RF5: the new cells overlap nothing at any width. Pinned by: T3.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged; no new field, only more item ids in the lootp record.
- [x] Stored data: `Store.SCHEMA` unchanged; same record shape.
- [x] Trust model: peer records go through ItemSources.Sanitize as before; pins built from parsed numeric keys only.
- [x] Localization: only ids and place keys stored/sent; map/zone names from the viewer's client.
- [x] Load order: no new file.
- [x] Packaging: no new file.
- [x] UI layout: new cells in RowCells/Cells, covered by the existing overlap tests plus new ones.
- [x] 3D models: n/a.
- [x] Tests: `tests/test_quest_item_places.lua` (new).
- [x] Docs: README, CHANGELOG, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-18: quest items ride in the observed drops record instead of a new record (no protocol or schema change;
  the place keys are already normalized to a whole percent).
- 2026-12-18: the quest line button uses only the newest loot place with a map position (user: "only use the latest
  info for the button"); More info lists all places, each with its link.

## Open questions
- Do quest items picked from objects (not creatures) reach the loot line hook on this client? (needs: game)
