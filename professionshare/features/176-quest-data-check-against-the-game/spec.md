# 176 Quest data check against the game: spec

- Status: verifying
- Created: 2026-12-18
- Target version: 2.14.0 (schema 13 additive, protocol unchanged)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
When the player talks to a quest giver or ender of a tracked quest line quest, the addon records what the game shows.
The Quests window then marks the quest with a red question mark wherever that differs from the shipped (scraped) data.
A click on the mark opens a panel that lists the data next to what was seen.

## Requirements
- R1: On the quest detail, progress and reward screens of a quest that the quest line data knows, the addon records
  what the game shows:
  - the quest id;
  - the NPC or object the player talks to (giver on the detail screen, ender on the progress and reward screens);
  - the player's zone and position;
  - the required items and counts, and the required money (progress screen);
  - the fixed and the choice reward items (detail and reward screens);
  - the time.
  Quests outside the quest line data are not recorded.
- R2: The records are kept per account and do not expire. Each screen overwrites only the fields it shows, so the newest
  sight of a field wins. The record is capped: at most 50 items per list and at most 400 quests (the dataset has about
  60), with the oldest dropped first.
- R3: A pure comparison lists, per quest, the fields where the record and the data disagree (conflicts). Fields the data
  lacks but the record has are listed separately (gaps). The comparison covers:
  - giver and ender id;
  - giver and ender place: same zone, and at most 3 map percent apart;
  - each required item count: missing, extra or different;
  - required money;
  - fixed rewards and choice rewards (as sets).
  A field missing from the record is never a conflict.
- R4: A quest row in the Quests window shows a red question mark when its comparison has at least one conflict. The
  mark's tooltip says how many fields differ and "Click: show the differences".
- R5: A click on the mark opens a quest check panel built like the "More info" item panel. It has the quest name and
  id as a heading and one row per conflict: the field, "Data: <value>", "Seen in game: <value>" and when it was seen.
  Gaps follow under their own heading. Items in the rows show their names and item tooltips. A whisper or link action
  is not needed.
- R6: Gaps fill the window: where the data has no giver or ender place, no rewards or no money, the quest row and its
  place rows show what was seen, marked as seen in game. Seen values never replace values the data has.
- R7: The comparison always runs against the data that is loaded now. When a later release fixes the data, the
  question mark goes away without any action.
- R8: Nothing of this is sent to other guild members.

## Non-goals
- No guild sharing of the records (R8). Possible later as an additive 3.x minor.
- No change to the shipped dataset from in game. Wrong data is fixed in `sources.json` and shipped in a release.
- No check of quests outside the quest line data, and no check of quest text, objectives text or the quest level.
- No check of the class or faction a quest is for.
- No `/ps qcheck` or `/ps qexport` command for now (user: a temporary dev helper instead).

## Design
- **Files touched:**
  - `Core/Game/Api.lua` (changed): `Api.QuestScreen(kind)` reads the open quest frame:
    - `GetQuestID`;
    - the GUID of `npc` parsed to `{npc=id}` or `{object=id}`, nil for an item-started quest;
    - `Api.PlayerPlace()` plus the zone (see the zone note below);
    - on the progress screen: `GetNumQuestItems`, `GetQuestItemLink("required", i)` with its count from
      `GetQuestItemInfo`, and `GetQuestMoneyToGet`;
    - on the detail and reward screens: `GetNumQuestRewards`, `GetNumQuestChoices` and `GetQuestItemLink("reward"|"choice", i)`.
    Every call goes through `tryCall`, and the function returns nil when no quest id can be read.
  - `Core/Game/Events.lua` (changed): `QUEST_DETAIL` (giver), `QUEST_PROGRESS` (ender, needs) and `QUEST_COMPLETE`
    (ender, rewards) call `Api.QuestScreen` and `QuestCheck.Record`, then fire `QUESTS_CHANGED`.
  - `Core/Data/QuestCheck.lua` (new, pure): `Record(db, screen, now)` (validation, merge per field, caps),
    `Compare(questID, record)` returns `{conflicts = {...}, gaps = {...}}`, `Conflicts(questID)` for the row mark, and
    `Seen(questID)`.
  - `Core/Data/Store.lua` (changed): schema 13, `qseen = {}` with a migration 12 -> 13 that adds the empty table.
    It is a local table: the peer reset and pruning paths leave it alone, and it is never sent.
  - `Core/View/QuestLineView.lua` (changed):
    - `Build` puts `check = { conflicts = n }` on quest rows and uses seen gaps for place rows (with `seen = true`);
    - a new `mark` cell in the quest row layout sits between `ready` and the rewards, and the overlap test covers it;
    - `QuestLineView.CheckRows(questID, lookups)` gives the panel rows (pure).
  - `UI/QuestCheckWindow.lua` (new): the panel, modelled on `UI/ItemInfoWindow.lua`. It reuses the same frame setup:
    FULLSCREEN_DIALOG strata, Hide at build, and placement when the frame has no points.
  - `UI/QuestLineWindow.lua` (changed): the mark texture or button in the quest row, its tooltip and its click.
  - `Locales/deDE.lua`, `ProfessionShare.toc`, `tests/run.lua`: the new strings and files.
- **Zone note:** the data has AreaTable zone ids and Wowhead map percent. The client gives a uiMap id. The zones are
  compared by name in the player's client: `Api.AreaName(data zone)` against the uiMap name from `C_Map.GetMapInfo`.
  The record stores the uiMap id and the zone name it saw. When either name is unknown, the place is not compared;
  then only the id is.
- **Data shape change:** `db.qseen[questID] = { t = time, giver = { npc|object = id, map = uiMapID, zone = name, x, y, t },
  ender = { same }, need = { { itemID, count } }, money = copper, reward = { itemID }, choice = { itemID } }`.
  Ids are integers, x/y are numbers from 0 to 100 and the zone name is at most 64 bytes. Every field is optional.
- **Message shape change:** none.
- Pure logic lives in `QuestCheck` and `QuestLineView`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): Store schema 13 with `qseen` and the 12 -> 13 migration. Verify: test_store migration case and the
  schema history line.
- [x] T2 (M): `QuestCheck.Record`: tracked quests only, merge per field, validation, caps. Verify: `tests/test_quest_check.lua`.
- [x] T3 (M): `QuestCheck.Compare`: conflicts and gaps per field, place tolerance, zone by name, sets for rewards.
  Verify: `tests/test_quest_check.lua` (one case per field, plus equal data giving no conflict).
- [x] T4 (M): `Api.QuestScreen` and the three event hooks. Verify: in game.
- [x] T5 (M): QuestLineView: the mark cell in the layout, `check` on quest rows, seen gaps in place rows, `CheckRows`.
  Verify: the overlap test with the new cell and view tests.
- [x] T6 (M): `UI/QuestCheckWindow.lua` and the mark in `UI/QuestLineWindow.lua`, with tooltip and click. Verify: in game.
- [x] T7 (S): deDE strings, README, CHANGELOG, doc.md. Verify: test_locale_files, test_comments.
- [x] T8 (S): temporary dev helper `/psd fake qdiff [n]` (dev build only, UI/DevProbe.lua): made-up records with
  differences on n random quests of my class and faction (default 3); `/psd fake remove` deletes them, and a real quest
  screen replaces them. Verify: in game.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: A quest started from an item or with no `npc` unit -> the giver id stays unknown, the position is still
   recorded, and nothing is flagged for the id. Pinned by: T3.
2. RF2: The client returns item info late (a nil link on the first screen) -> that item is skipped, not recorded as
   "no rewards". An empty list counts as seen only when the count API said 0. Pinned by: T2.
3. RF3: An NPC that walks around, or a giver in a city sub-zone -> the 3 percent tolerance plus the zone-name
   comparison; an unknown zone name means no place conflict. Pinned by: T3.
4. RF4: A choice reward screen that lists the fixed rewards in another order -> rewards are compared as sets. Pinned by: T3.
5. RF5: Saved data that is broken or too big (a hand-edited SavedVariables file, a future version) -> Record and
   Compare skip bad entries and never error; the caps hold. Pinned by: T2.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged, because nothing is sent (R8).
- [x] Stored data: `Store.SCHEMA` 12 -> 13, additive `qseen`. Older addon versions ignore the table.
- [x] Trust model: there is no peer data. The local record is still validated (RF5), and the zone name from the
  client is shown escaped (`||`).
- [x] Localization: ids and numbers are stored. The zone name is stored only to compare it in the same client, and it
  is shown as data. UI text goes through `Text[...]` with deDE entries.
- [x] Load order: `Core/Data/QuestCheck.lua` goes after `QuestItems.lua`, and `UI/QuestCheckWindow.lua` goes before
  `UI/QuestLineWindow.lua`. `tests/run.lua` gets the same order.
- [x] Packaging: no change. The new files are under the shipped folders.
- [x] UI layout: the mark gets its own cell in `RowCells("quest")`, and the overlap test covers every width from the
  minimum up. It is an icon with a tooltip.
- [x] 3D models: n/a, no models.
- [x] Tests: new `tests/test_quest_check.lua` (RF1-RF5). The view and layout tests are extended.
- [x] Docs: README (Quests tab), CHANGELOG, docs/status.md and doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-18: records are kept locally, and the comparison and gap filling show in the Quests window (user: "1. sounds
  good 2. sounds good").
- 2026-12-18: a conflict shows as a red question mark on the quest row. A click opens a panel with the conflicting data,
  similar to the "More info" item panel (user).
- 2026-12-18: no guild sharing for now, because one wrong or tampered record would change what everyone sees.
- 2026-12-18: a "new version" of a quest's data is a release with fixed data from `sources.json`. The game never
  writes to the dataset (R7).

- 2026-12-18: no `/ps qcheck` / `/ps qexport` for now. To see the marks and the panel without real differences, a
  temporary dev helper (`/psd fake qdiff`) writes made-up records (user: "just add a temporary helper function that
  just marks a few random quest and items with a fake diff"). Records carry `fake = true`, so `remove` finds them.

## Open questions
- none
