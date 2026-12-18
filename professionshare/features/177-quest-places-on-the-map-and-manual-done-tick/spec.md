# 177 Quest places on the map and manual done tick: spec

- Status: verifying
- Created: 2026-12-18
- Target version: 2.15.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
The quest line window shows the places of a quest on the world map with the game's map pin, and lets the player tick a
quest done or not done by hand when the game's answer is wrong.

## Requirements
- R1: Every "Starts at" / "Turn in at" row has a map icon. Click: the world map opens on the zone with the game's map
  pin on the place (tracked where the client can), and one chat line ("Map pin set: ..." or "On the map: ...").
  Without a position (or a quest started by an item) the icon is greyed out and its tooltip says no position is known.
- R2: The quest row has a map icon for the next place to go: the giver before the quest is taken, the ender while it is
  in the quest log (the giver when the data names no ender); none while the quest is done.
- R3: The data's zone (an area id) is turned into the world map by its name in this client (the zone map first, then
  the lowest id); a zone the world map does not know prints "The world map does not know this zone: ...".
- R4: A place the game showed somewhere else than the data (a QuestCheck "where" conflict) pins where the game showed
  it; a place only the game showed pins its uiMap and position.
- R5: Every quest row has a tick box: ticked = done. A click sets the opposite. When that equals the game's answer the
  override is removed; else it is stored (per character, this client only, never sent). A tick set by hand is orange;
  its tooltip says "Set by hand (the game says: ...)" and "Click: undo".
- R6: An override counts everywhere in the Quests tab (state icon, dimmed name, "x of y quests done", the line list's
  counts, the default open state, the next place). Dungeon and raid access keep the game's own answer.
- R7: An override remembers whether the game called the quest done; once the game's answer about done changes, it is
  dropped and the game decides again. An unknown game answer keeps it.
- R8: Stored `qdone[character][questID] = { d, g, t }`, sanitized on load, at most 1000 per character (oldest dropped),
  schema 14 (additive migration).

## Non-goals
- Several pins at once, a route for a whole line, pins for items or drops.
- Sharing progress with the guild; changing dungeon/raid access from a tick.
- A static area -> uiMap table in the scraper (the name match is enough for now).

## Design
- Files touched:
  - `Core/Data/QuestProgress.lua` (new): Effective, Set, SanitizePersisted.
  - `Core/Data/Store.lua` (changed): `qdone`, schema 14, migration [13], sanitize hook.
  - `Core/View/QuestLineView.lua` (changed): `Pin`, `PickMap`, `QuestState`; `Build`/`LineRows` use the override;
    place rows and quest rows carry `pin`; layout cells `check`, `map` (quest) and `map` (place).
  - `Core/Game/Api.lua` (changed): `Api.MapForArea` (map list from `C_Map.GetMapChildrenInfo` of 946/947, else a scan
    of ids 1..3000, once per session), `Api.ShowOnMap` (as GuildGames').
  - `UI/QuestLineWindow.lua` (changed): tick box, map buttons, `showPin`.
  - `UI/Window.lua` (changed): the Quests tab redraws on QUESTS_CHANGED.
  - `Locales/deDE.lua`, `ProfessionShare.toc`, `tests/run.lua`, `tests/test_quest_progress.lua` (new),
    `tests/test_load.lua` (window smoke check, stub `NumLines`).
- Data shape change: `qdone` (new top-level table, this client only).
- Message shape change: none.
- Pure logic lives in: QuestProgress, QuestLineView; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): QuestProgress module + Store schema 14. Verify: test_quest_progress (first three tests).
- [x] T2 (M): view: override in Build/LineRows, pins on places and quest rows, PickMap, layout cells. Verify:
  test_quest_progress (view tests), test_quest_lines overlap test.
- [x] T3 (S): Api.MapForArea, Api.ShowOnMap. Verify: test_load (no map in the stubs), in game.
- [x] T4 (M): window: tick box, map icons, tooltips, chat line; Quests tab refresh. Verify: test_load smoke, in game.
- [x] T5 (S): deDE strings, docs. Verify: test_locale_files.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: the quest log is still empty right after login (state "open" instead of "log") -> the override is kept (only
   the done answer is compared). Pinned by: T1 test "a tick by hand wins ..." (log/open/nil keep it).
2. RF2: the game later really says done (turned in) -> the override "done" ends; "not done" over a done quest ends when
   the game stops saying done. Pinned by: T1 tests.
3. RF3: a zone name that matches several maps (a city's dungeon map, a micro map) -> the zone map wins. Pinned by: T2
   PickMap test.
4. RF4: saved data with junk characters, quests or overrides equal to the game -> dropped on load. Pinned by: T1 test.
5. RF5: the new cells overlap the quest name or the rewards -> layout overlap test at every width. Pinned by:
   test_quest_lines "popup cells stay inside ...".

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (nothing is sent).
- [x] Stored data: `Store.SCHEMA` 14, migration [13] adds `qdone = {}`; sanitized on load; not in Clean/ResetPeerData (local).
- [x] Trust model: n/a: local data only; place texts already escaped by QuestLineView.
- [x] Localization: ids only stored; zone matched by the client's own names; new UI strings in deDE.
- [x] Load order: `Core\Data\QuestProgress.lua` after QuestCheck (both after Store, before the view).
- [x] Packaging: n/a: new file under Core/Data ships like the others.
- [x] UI layout: new cells in RowCells, covered by the overlap test; icons with tooltips.
- [x] 3D models: n/a.
- [x] Tests: `tests/test_quest_progress.lua` (7 tests), test_load smoke.
- [x] Docs: README, CHANGELOG (Unreleased), doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-18: map pin logic copied from GuildGames `Api.ShowOnMap` (user: "similar logic"); one pin at a time (the
  game allows one).
- 2026-12-18: area id -> uiMap by the zone name in this client, no shipped table (works in every language).
- 2026-12-18: the quest row also gets a map icon for the next place (proposed, user: "implement it").
- 2026-12-18: manual tick per character, local only, ends when the game's done answer changes (user: "implement it").
- 2026-12-18: a tick set by hand is shown orange instead of a separate hand icon (no room left in the row, clean UI).

## Open questions
- Does `C_Map.GetMapChildrenInfo(947, nil, true)` list the zones on this client, or does the id scan run? (needs: game)
