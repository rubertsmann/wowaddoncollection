# 173 Special quests (pre-BiS quest lines): spec

- Status: verifying
- Created: 2026-12-17
- Target version: 2.12.0 (protocol 3.4 additive, schema 11)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Players can open any shipped quest line (first: Dungeon Set 1 -> 2 / "0.5" for every class, starting with Shaman), step
through its quests with giver/turn-in location and the required items, and see who in the guild can craft or already
holds each item.

## Requirements
- R1: A Python scraper (`tools/questlines/`) reads a config of guide URLs and turns every configured guide into
  one generic data file, `Core/Data/QuestLineDataset.lua` (generated, never hand-edited). The same parser handles every
  guide, and the addon code has no branch for any one guide.
- R2: For every quest the data holds: quest id, order in the line (the guide's order, checked against the pages'
  prerequisites), giver NPC id + zone (area id, the client names it) + x/y, the turn-in NPC + location when it differs from the giver, required
  items (id, qty), reward items (ids). Only ids and numbers: no display names (names come from the client).
- R3: An item's source is decided in the addon by joining with the recipe data (RecipeIndex/RecipeDataset): craftable
  if a known recipe makes it, with the profession. Otherwise the scraped Wowhead source kind (drop/vendor/other).
- R4: The main window gets a new tab flap "Quests" on its right edge (after Misc Items). It lists one row per quest line
  (e.g. "Dungeon Set 2 / Tier 0.5"), with a search filter. The popup shows the steps for my class and faction by
  default, with a class/faction picker to view another one (one data line per guide, see Decisions).
- R5: Clicking a row opens a popup with a single scroll list of collapsible quest headers, in chain order. Each header
  shows step number, quest name and my state (done / in log / open). The body shows the giver (and turn-in if it
  differs) with zone + coords, then the item rows.
- R6: An item row shows icon, required qty, my count (bags + bank), source, the guild members who can craft it (from
  the shared recipe data, with the same click actions as the Recipes tab, 131) and the members who hold it, with counts.
- R7: Each member shares an ownership record with the counts of only the item ids that appear in the shipped quest
  lines. It works like Access: authored only by the owner, replaced by the newer `rev`, its revision rides in HELLO, and
  it is pulled only after a change.
- R8: Ownership sharing is a new privacy switch `qitems` that is OFF by default, even when main sharing is on (074).
  Until it is on, my counts are not sent, and other members' counts are still shown.
- R9: Peers without 173 are unaffected: the new HELLO field and messages are additive (protocol 3.4). Old clients
  ignore them. New clients accept a missing field.
- R10: Adding a quest line means one entry in `tools/questlines/sources.json` plus a scraper run. No Lua change.

## Non-goals
- No quest automation, quest tracking arrow or TomTom waypoint (TomTom was not chosen in Q7).
- No sharing of quest progress between members (only item counts, Q9).
- No ownership counts for items outside the shipped quest lines.
- The scraper does not run in game or at build time. Its output is committed.

## Design
### Data pipeline (Python, dev-only, not shipped)
- `tools/questlines/sources.json` (new): `[{ "key": "dungeon_set2_shaman", "title": {"enUS": "...", "deDE": "..."},
  "url": "https://www.wowhead.com/classic/guide/dungeon-sets-1-2-quests-wow-classic", "section": "shaman",
  "extraQuests": [] }]`. The title (`{enUS, deDE, ...}`) is the only display text. The writer copies it into the
  dataset line, so a new line needs no Lua edit (R10).
- `tools/questlines/scrape.py` (new), stdlib only, with a file cache under `tools/questlines/.cache/` (gitignored) and
  polite pacing:
  1. Guide page: the raw HTML holds the guide markup (`[quest=ID]`, `[item=ID]` tags, class headings). Checked
     2026-12-17: 51 quest ids and 218 item ids are in the raw HTML, so no headless browser is needed. Split by
     heading, then take the section's quest ids in order.
  2. Each quest page (`/classic/quest=ID`): start/end NPC ids, mapper coords, zone, required items + qty, reward items,
     the previous/next quest ids (from the page's embedded JSON/markup).
  3. Each item page: the source kind (created by spell / drop / vendor). Used only as a fallback for R3.
  4. Order: a topological sort over prev/next within the line, with ties broken by guide order.
  5. Writes `Core/Data/QuestLineDataset.lua` (sorted, stable output, so diffs stay small), plus `report.md` for the
     run (unresolved quests, missing coords).
- `tools/questlines/test_scrape.py` (new): parser tests against saved HTML fixtures (no network).

### Addon (Lua)
- `Core/Data/QuestLineDataset.lua` (new, generated): `QuestLineDataset.lines = { { key, parts = { { steps = { {
  quests = { { id, side = "A"|"H"|nil, class = "SHAMAN"|nil } } } } } }, sets = { [CLASS] = {itemID...} } } }` and
  `QuestLineDataset.quests = { [questID] = { side, zone, giver = {npc|object|item, zone, x, y}|nil, ender = {...}|nil,
  need = { {item, qty} }, money, reward = {item...}, choice = {item...} } }` (giver nil: offered automatically; a place
  without zone falls back to the quest's `zone`), `QuestLineDataset.sources = { [itemID] = "c"|"v"|"d"|"o"|"q" }`
  (fallback when no recipe makes it; "c" = created by a spell, a profession or combining parts).
  A step's quests that fit the viewer (side nil or mine, class nil or mine; a class-limited one wins) are all needed.
- `Core/Data/QuestLines.lua` (new, pure): looks up lines, the item id set (R7 allow-list), the source join with
  RecipeIndex (R3).
- `Core/Data/QuestItems.lua` (new, pure): the ownership record build/validate/merge (like Access):
  `{ name, rev, items = { [itemID] = { bag = n, bank = n } } }`, `Update(me, scan, now)`, `Sanitize`, `Put`,
  `Holders(itemID)`. Loaded after QuestLines.
- `Core/Game/Api.lua` (changed): `Api.ScanQuestItems()` (counts in bags always, bank while open, for the allow-listed
  ids), `Api.QuestState(id)` (done / in log / open), `Api.QuestName`, `Api.AreaName` (C_Map.GetAreaInfo),
  `Api.CreatureName` (hidden tooltip on a creature link). Names are nil until the client knows them.
- `UI/Alerts.lua` (changed): the Privacy checkbox "Share how many quest line items I hold" (off by default).
- `Core/Game/Events.lua` (changed): the quest item scan rides on the debounced item scan (BAG_UPDATE_DELAYED, bank
  opened). `rev` is bumped only on a real change, then QUEST_ITEMS_CHANGED requests a HELLO. `/ps qitems [scan]`.
- `Core/Net/Sync.lua` + `Codec.lua` (changed): HELLO field `qrev`, messages WANTQ / QITEMS (additive, protocol 3.4).
- `Core/Data/Privacy.lua` (changed): switch `qitems`, default false (the first switch that is off by default),
  `KIND_SWITCH.qitems`.
- `Core/Data/Store.lua` (changed): `db.qitems[name]`, schema 11, migration that adds an empty table.
- `Core/View/QuestLineView.lua` (new, pure, after Model): `LineRows(viewer, search, lookups)` for the tab list,
  `Build(key, viewer, lookups, toggled)` for the popup (quest headers with label, name, state, open, reward, money,
  needs/ready; under an open one its giver/ender place rows and item rows with need, have, source, crafters, holders
  without me), `PlaceText`, `SourceText`, `Title`. Client answers come in through `lookups`; missing names fall back
  to "Quest <id>", "item:<id>", "Zone <id>".
- `UI/QuestLineWindow.lua` (new): the popup, a scroll list with collapsible headers, reusing ColumnTable/ItemText.
- `UI/Window.lua` (changed): tab "quests" in `tabDefinitions` (after "available"), its flap icon and the line list.
- `Locales/*.lua`: UI strings and the quest line titles.

## Tasks
- [x] T1 (M): Scraper step 1: fetch + cache the guide, split by class heading, take ordered quest ids. Verify: `test_scrape.py` on a saved fixture (Shaman ids match the guide).
- [x] T2 (L): Scraper step 2: quest pages (giver/ender NPC, coords, zone, need/reward, prev/next) and item source kind. Verify: fixtures for 3 quests incl. one with a different ender.
- [x] T3 (M): Chain ordering + Lua writer + `report.md`. Generate the Shaman line first and check it by hand against your CSV (16006, 16203, 13423, 11371, 12810, 14342, 15407, 14344, 20520, 13512, 9061). Verify: generated file loads in `luajit tests/run.lua`.
- [x] T4 (S): Run all classes from `sources.json`. Verify: report lists 0 unresolved quests, or each gap is explained.
- [x] T5 (M): `QuestLines.lua` pure module: lookup, allow-list, source join with recipes. Verify: `tests/test_quest_lines.lua`.
- [x] T6 (M): Ownership record build/validate/merge + Privacy `qitems` (off by default) + Store schema 11. Verify: tests incl. adversarial records.
- [x] T7 (M): Sync/Codec: `qrev` in HELLO, WANTQ/QITEMS. Verify: test_sync round trip, old-peer HELLO without `qrev`.
- [x] T8 (M): Api scan + quest state + events. Verify: in game `/ps qitems` dump.
- [x] T9 (M): Model rows + view (pure). Verify: `tests/test_quest_lines.lua` view cases.
- [x] T10 (L): "Quests" tab flap + line list + popup with collapsible headers, crafter and holder lists, click actions. Verify: layout overlap test + in-game screenshots.
- [x] T12 (S): Item row right-click menu: "Create order" and, with Auctionator, "Add to buy list: crafted item / reagents", each for the missing count (need - have, 1..99), greyed out without a recipe. Verify: test_quest_lines.lua "the item menu…" + in game.
- [x] T11 (S): Docs: README, CHANGELOG, status, doc.md, `tools/questlines/README.md` ("how to add a quest line").

## Review Focus (failure modes a happy-path test would miss)
1. RF1: Wowhead changes its markup, or a quest page has no coords -> the scraper reports the quest in `report.md` and writes the quest without location. It never silently drops a quest. Pinned by: T2, T3.
2. RF2: Peer sends a QITEMS record with item ids outside the allow-list, negative or huge counts, or a long name -> those entries are dropped and the rest of the record is kept (079 tolerance). Pinned by: T6.
3. RF3: Item or quest not in the client cache (no name yet) -> the row shows `item:ID` and refreshes on GET_ITEM_INFO_RECEIVED. It never shows a blank row. Pinned by: T9, T10.
4. RF4: Privacy `qitems` off -> no HELLO `qrev` and WANTQ for me unanswered, but peer records still shown. Pinned by: T6, T7.
5. RF5: Bag scan storm (BAG_UPDATE spam while looting) -> throttled, `rev` bumped only on a changed count, at most one announce per throttle window. Pinned by: T8.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: additive 3.4 (`PROTOCOL_MINOR` 4; HELLO `qrev`, WANTQ, QITEMS as a LibGuildSync record kind). Old peers ignore unknown kinds (stay-compatible rule: no major bump).
- [x] Stored data: `Store.SCHEMA` 11, migration adds `db.qitems = {}`. The privacy switch needs no migration: a missing value reads as its default, false.
- [x] Trust model: QITEMS validated against the shipped allow-list, bad counts skipped, the owner must equal the sender (record-kind engine).
- [ ] Localization: dataset holds ids only. Quest line titles + UI text in `Locales/*`. NPC/zone names from the client when available, otherwise ids/coords.
- [x] Load order: `QuestLineDataset.lua` after RecipeDataset, `QuestLines.lua` + `QuestItems.lua` after RecipeIndex, `QuestLineView.lua` after Model, `UI/QuestLineWindow.lua` after ChangeLogWindow (before Window, which only calls it at click time); both TOCs and tests/run.lua.
- [ ] Packaging: `tools/questlines/` and `.cache/` excluded (`.pkgmeta`, pipeline `ship`). Dataset shipped.
- [x] UI layout: popup rows built from pure layout rects (`QuestLineView.RowCells`, `Stack`) with an overlap test at every width; long crafter/holder lists cut to 4 names + "+n more", the full lists in the tooltip. Icons with tooltips for source, state, role and rewards.
- [ ] 3D models: n/a, no models.
- [ ] Tests: `tests/test_quest_lines.lua` (pure), sync cases in the existing sync test, `tools/questlines/test_scrape.py`.
- [ ] Docs: README, CHANGELOG, docs/status.md, doc.md, tools/questlines/README.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-17: Q1 scope: all guides and all classes into one reusable data format with one implementation, and no code
  that is specific to one guide. Shaman is the first line checked in game.
- 2026-12-17: Q2 quest data: giver NPC + zone + coords, turn-in NPC if different, objectives/prereq order, required + reward items.
- 2026-12-17: Q3 item source: join with our recipe data, Wowhead source kind as fallback.
- 2026-12-17: Q4 language: ids only, names from the client.
- 2026-12-17: Q5 placement: new entry "Special quests" in the Misc Items dropdown, like Keys.
- 2026-12-17: Q6 popup: one scroll list with collapsible quest headers.
- 2026-12-17: Q7 item rows: who can craft it, who holds it (bags/bank), my own progress. No map pin.
- 2026-12-17: Q8 sources: a config file of guide URLs (`tools/questlines/sources.json`).
- 2026-12-17: Q9 ownership: only item ids listed in quest lines, own record pulled after a change (Access pattern).
- 2026-12-17: Q10 privacy: new switch, off by default (074 pattern).

- 2026-12-17: the scraper runs through a project skill, `.claude/skills/update-quest-lines` (user). Fetching
  Wowhead with a cache and pacing is fine (user).
- 2026-12-17: one data line per guide, not per class. The guide is split into parts and steps, not into classes, and
  only the turn-in steps have class variants (a "Show All Class Quests" table). Each quest carries an optional side
  and class, and the addon picks the fitting ones. A step may hold several quests that are all needed (Part 4
  "components"). Found in T1 on the real guide.
- 2026-12-17: Wowhead answers scripted quest page requests with an AWS WAF bot challenge (HTTP 202, empty body) after
  a few requests. The scraper does not work around it: the fetcher stops at the first challenge, caches nothing for
  it, paces 6 s, and a later run resumes from the cache. Questie's database was considered as another source and
  dropped: its license says to treat its data as "all rights reserved" when in doubt, so it is not for a shipped addon.
- 2026-12-17 (supersedes Q5): placement is a new side flap / main window tab "Quests", not a mode in the Misc Items
  dropdown (user).
- 2026-12-17: the class of a quest comes from the guide only; quest pages carry no class for the quest itself. Item
  source kind priority is crafted > vendor > drop > object > quest, read from the item page's list tabs.

- 2026-12-17: guide mistakes are fixed by a generic `corrections` list per line in `sources.json` (part, step, class,
  side, id), never by code or by hand-editing the Lua file. The report flags a class quest that rewards another class's
  set items. First use: the guide links 8936 (Warlock) for Rogue/Alliance at step 2.7; the Rogue quest is 8935 (its
  page rewards 22002/22006, Rogue set).
- 2026-12-17: chain order is the guide's part/step order; the quest pages' "requires" only check it (reported, never
  reordered).

- 2026-12-17: stored data is schema 11 (additive: `qitems[name]`, migration 10 -> 11 adds the empty table). The record
  lives in its own module `Core/Data/QuestItems.lua`, not in QuestLines.lua. A peer record is only rejected whole
  when its owner, rev or item map is bad. Every bad entry inside (untracked id, unknown place, count < 1 or > 100000)
  is skipped and the rest kept (RF2). My own counts are capped at 100000. The wire stays protocol 3.4 additive (T7).

- 2026-12-17: a line's title goes from `sources.json` into the generated dataset (`title = { [locale] = text }`, enUS
  required), not into the locale files: otherwise a new line would need a Lua edit (R10). It is the only display text
  in the dataset. The view picks the UI language, then English, then the key.
- 2026-12-17: the popup view is its own pure module `Core/View/QuestLineView.lua` instead of part of Model.lua.
- 2026-12-17: no in-game name results yet (the user holds no line items and did not paste `/ps qitems`). The view
  works without any name: quest, item and zone fall back to their ids, an unknown NPC is left out of the place text.

- 2026-12-17: R6 "the same click actions as the Recipes tab": a click on a craftable item row opens the Recipes tab
  on that recipe, where the crafter list and its actions (whisper, request) already are. Shift/Ctrl clicks link or
  preview the item. Holders are listed in the row and the tooltip, with no click action.
- 2026-12-17: the class/faction picker offers every class and both factions. A pair with no quests shows an empty
  text instead of being left out.
- 2026-12-17 (user): item rows get a right-click menu: Create order, Add to buy list (crafted item, reagents). Quantity is the missing count; recipes have no yield data, so one craft = one item. Order creation moved into `UI.CreateOrder` (shared with the Recipes tab request icon); the buy entries reuse `UI.ShowRecipeBuyDialog` and show only with Auctionator, like the order menu.

## Open questions
- none
