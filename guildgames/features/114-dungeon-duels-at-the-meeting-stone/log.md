# 114 Dungeon duels at the meeting stone: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 16:05 | PLAN | Feature created
- Did: scaffolded `features/114-dungeon-duels-at-the-meeting-stone/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 16:20 | PLAN | data sources checked, spec drafted
- Did: read 086 (shelved dungeon catch, `evidence/probe.md`), 101/104 (NPC and boss duels). Checked Wowhead Classic
  as the data source: zone pages list each dungeon's NPCs (id, level range, classification, type), `classic/de/` the
  deDE names, NPC pages the model id. Wrote `tools/dungeon_roster.py` (dev) and ran it on Ragefire Chasm. Read the
  wiki's meeting stone list. Drafted spec.md.
- Result: Ragefire Chasm: 11 enemies, the 4 real bosses (Oggleflint, Jergosh, Bazzalan, Taragaman, level 16 elite),
  deDE "Taragaman der Hungerleider" = the client's encounter name; model ids 4 of 5 equal to client-gathered ones.
  The wiki gives no stone coordinates, and Classic stones cannot be clicked -> stone by position. The full run was
  refused by Wowhead (HTTP 403) after 4 dungeons (~100 pages); the tool now caches pages, waits 3 s and backs off.
  The boss heuristic (fixed level above the trash) only works for Ragefire (Deadmines/Wailing/Shadowfang: 1 guess
  each) -> bosses become a reviewed list (T1).
- Evidence: `python -I tools/dungeon_roster.py ... 2437` -> `ragefire: 11 enemies, 4 boss guesses`; full run log:
  `deadmines: 25 enemies, 1 boss guesses` ... `HTTP Error 403: Forbidden`
- Next: the slow full run finishes in the background (`evidence/roster.json`); the user answers the open questions
  (run shape, level, which stones/raids, stone data run).

## 2026-12-11 16:32 | DECISION | user answers: pick a boss, catch view, own level, start with Ragefire
- Did: asked four questions; recorded the answers in spec.md "Decisions", rewrote R3-R7, T1-T8 and the Review Focus.
- Result: pick one boss (no trash run), after a win a chance to catch it in a view; dungeon's own level; creatures show
  in the library; stones: start with Ragefire Chasm, gather data, then decide.
- Evidence: spec.md Decisions 2026-12-11 (user)
- Next: wait for the full roster run; T1 boss list review; ask the catch-chance rule; then T2 (stone recorder and probes).

## 2026-12-11 16:24 | NOTE | correction: the two entries above carry guessed times
- Did: the entries "16:20 data sources checked" and "16:32 user answers" were written with guessed times; the system
  clock said 16:24 when this entry was written. Their order is right; their times are not.
- Result: from here on every time comes from the system clock.
- Evidence: `date "+%Y-%m-%d %H:%M"` -> `2026-12-11 16:24`
- Next: see the next entry.

## 2026-12-11 16:24 | BUILD | T2a helper: which dungeon am I in, can the meeting stone be used
- Did: (user asked for "a helper to identify if we can use the collection stone, or which dungeon we are in")
  `Core/Minigames/Dungeons.lua` (new, pure), `Core/Game/Api.lua` (`InstanceInfo`, `DungeonEntrances`, `ZoneTexts`,
  `DungeonFacts`), `UI/DungeonDev.lua` (new, dev only: `/ggd dungeon`, `stone <key>`, `hover`), both TOCs,
  `tests/run.lua` (pure file list), `tests/test_dungeons.lua` (new, 7 tests: inside by instance id incl. hidden id,
  nearest stone per continent and uiMap, the usable rule, stone point, client facts with secret values, entrance pins
  with hidden parts and a raising API, the dev command on a stub client). Instance ids: Ragefire 389 read in game,
  the rest are the Classic map ids, unconfirmed. `STONES` is empty until stones are recorded.
- Result: dev copy deployed (4 files written). `GG_TEST=load` alone fails 3 (before this change 5): an order
  dependency (`time` is set by an earlier test file), not this change; the full run is clean.
- Evidence: `luajit tests/run.lua` -> `608 passed, 0 failed`; `GG_TEST=dungeons` -> `7 passed, 0 failed`
- Next: the user restarts the game (new TOC files) and runs T3: inside Ragefire Chasm `/ggd dungeon`; at its meeting
  stone `/ggd dungeon`, `/ggd dungeon hover` (hover the stone), `/ggd dungeon stone ragefire`; then /reload so the
  journal reaches SavedVariables; I read it and fill `Dungeons.STONES`.

## 2026-12-11 16:30 | VERIFY | T3 first data run: Blackrock Spire stone recorded, inside id 229
- Did: the user ran `/ggd dungeon`, `/ggd dungeon hover` and `/ggd dungeon stone blackrockspire` at the Blackrock
  Mountain meeting stone, and `/ggd dungeon` inside Blackrock Spire. I read the journal into `evidence/stones.md` and
  `docs/api-findings.md`, shipped the point in `Dungeons.STONES`, and added a test for it.
- Result: inside: id 229 -> `inside blackrockspire` (the helper is right; 2 of 26 ids confirmed). Outside: the stone
  point recorded; no entrance pins on this client (API present, 0 pins); the stone's tooltip names its dungeon
  ("Versammlungsstein" / "Blackrockspitze", localized, no object id). Dev copy deployed (1 file written).
- Evidence: GuildGames-Dev.lua journal 16:25:55-16:28:41; `luajit tests/run.lua` -> `609 passed, 0 failed`
- Next: in game at the stone `/ggd dungeon` should now say `stone blackrockspire at <n> yd; usable true` (after /reload);
  more stones as the user passes them; then the user decides how to proceed (spec Open questions: catch chance).

## 2026-12-11 16:39 | BUILD | encounter database crawler (Wowpedia DungeonEncounterID + linked pages)
- Did: (user: build a small database from the DungeonEncounterID page and its deep links; only rows without a patch)
  `tools/encounter_db.py` (new, dev): reads the page through wowpedia's MediaWiki API (the page itself and wiki.gg
  refuse plain fetches with 403), parses both tables (ID, Name, Map, InstanceID, Patch), keeps rows without a patch
  value (`--all-patches` keeps all), reads the linked boss pages (Npcbox: rank, race, creature type, gender, faction,
  level text, status; NPC ids from every `Elinks-NPC*` template, the id whose `locN` names the map, else the lowest;
  a "<boss> (Classic)" page is preferred when the boss page points to it) and map pages (Infobox instance), 50 pages
  per request, cached. Fallback for a boss without any id: the Wowhead Classic roster by exact name (`--roster`).
  Writes `evidence/encounters.sqlite` (tables encounters, bosses, instances) and `evidence/encounters.json`.
- Result: 1524 rows (Retail 1066, Classic 458), 225 kept, 217 boss pages, 194 with an npc id (183 wiki, 11 from a
  Classic page), 23 without (Ragnaros, Nefarian, The Seven, Ring of Law, ... : the wiki has no id there), 32 instances.
  Checks: Lower Blackrock Spire (InstanceID 229, the id `/ggd dungeon` printed) has 9 bosses, all with ids.
  The rows' **encounter ids are not this client's**: Taragaman fired ENCOUNTER_START 2733 here, the wiki's Classic
  table says 431. The **InstanceID matches** (389, 229).
  The "no patch" rule drops reworked dungeons entirely: Ragefire Chasm, Deadmines, Shadowfang Keep, Blackfathom Deeps,
  Razorfen Downs (Classic table only, patch 2.5.1), Onyxia, Naxxramas (1.13.2); Stockade is in neither table.
  Review items: Balnazzar takes 10812 (Grand Crusader Dathrohan, his first form), 10813 is Balnazzar.
- Evidence: `python -I tools/encounter_db.py ...` -> `1524 encounter rows, 225 kept, 217 boss pages (194 with an npc
  id), 32 instances; ids from {'wiki': 183, 'none': 23, 'wiki classic page': 11}`
- Next: the user decides whether the Classic table's rows (patch 1.13.2 / 2.5.1, vanilla instances) are kept for
  the dropped dungeons; rerun with `--roster evidence/roster.json` when the Wowhead run has finished.

## 2026-12-11 16:45 | BUILD | encounter database: all patches, abilities, numeric levels, Wowhead levels
- Did: (user: "build the database also for the other patch notes; also take the boss abilities, levels and types
  from the lower pages") `tools/encounter_db.py`: keeps every row (`original` = no patch value; `--original-only`
  keeps the old behaviour); one template parser; abilities (`{{abilities|Name|Description|type=}}`) with the
  heading path they stand under and the page they came from; for a boss page without abilities every
  "<boss> (... tactics)" page it names (also inside `{{For}}` hatnotes); numeric level from the Npcbox (number,
  range, "??" -> skull, "<Instance>+k" -> the instance's highest level + k, zones read once); with `--roster` the
  exact Wowhead Classic level, rank, type and model. Fixed: a heading without text raised. `tools/dungeon_roster.py`:
  an NPC without a level crashed the boss guess (resumed from its page cache, running in the background).
- Result: 1524 rows kept, 1069 boss pages: 848 with an npc id, 580 with a level, 814 with abilities (8751 abilities),
  203 instances. Checks: Taragaman 16, Highlord Omokk 61 ("Lower Blackrock Spire"), Ironaya 53 ("Uldaman+1"),
  Rattlegore 11622 / 43 from "Rattlegore (Classic)"; Ragnaros: 7 Molten Core abilities ("Ragnaros (tactics)") apart
  from 49 Firelands ones (`source_page`). Ragnaros has no npc id or level on the wiki: wait for `--roster`.
  Size: `encounters.sqlite` 2.7 MB, `encounters.json` 4.3 MB (both regenerate from the tool and its cache).
- Evidence: `python -I tools/encounter_db.py ...` -> `1524 encounter rows, 1524 kept, 1069 boss pages: 848 with an
  npc id, 580 with a level, 814 with abilities (8751 abilities); 203 instances`
- Next: see the next entry.

## 2026-12-11 16:45 | DECISION | new approach inside the dungeon; split into 114-118
- Did: (user) entry is a passive listener inside the dungeon (instance id), a glowing draggable bubble in the lower
  middle, a click shows all bosses round with an animation; bosses one after another, each after the previous;
  a dialogue like the NPC bosses before a fight; after a win a catch window with a rope symbol and an animation;
  dungeon bosses a bit stronger than normal; new ability books from the bosses' wiki abilities; "split it into several
  features". Rescoped 114 to "Dungeon data and detection" (spec rewritten: goal, R1-R6, design, tasks; decisions kept
  and extended; INDEX title); created 115 bubble and boss ring, 116 boss duels in order, 117 catch after the win, 118
  ability books, each with its spec. The meeting stone route is superseded; its code goes when 115 is built (T5).
- Result: five specs; open questions now live in the feature they belong to.
- Evidence: features/INDEX.md rows 114-118
- Next: when the Wowhead run finishes, rerun `tools/encounter_db.py ... --roster evidence/roster.json`; T1 boss list
  review; then T4b generator. The user answers the open questions of 116/117/118.

## 2026-12-11 17:16 | DECISION | split further (user: "check again if the features can be split even more")
- Did: moved parts into new features: 114 -> 119 (shipped boss data: boss list, generator, guard, SetCreature
  probe); 115 -> 120 (boss ring); 116 -> 121 (boss dialogue); 118 -> 122 (books: drop, shop slot, flavor). The
  shop doubling is 123. spec.md trimmed (goal, requirements, design, tasks, decisions); INDEX titles updated. The
  user: after this split the features stay as they are.
- Result: this spec covers only its own part; the moved requirements live in the new feature.
- Evidence: features/INDEX.md rows 114-123
- Next: as before for the remaining part (see spec.md tasks).

## 2026-12-11 17:38 | BUILD | T4c roster finished, encounter database rerun with it
- Did: the Wowhead run finished (all 19 dungeons and 7 raids; `evidence/roster.json`, 307 KB); reran
  `tools/encounter_db.py ... --roster evidence/roster.json`.
- Result: 1524 rows, 1069 boss pages: 858 with an npc id (was 848), 618 with a level (was 580), 814 with abilities.
  Onyxia's Lair has 0 enemies on Wowhead's zone list (raids are not shipped for now, see 119).
- Evidence: `1524 encounter rows, 1524 kept, 1069 boss pages: 858 with an npc id, 618 with a level, 814 with abilities (8751 abilities); 203 instances`
- Next: 118 reruns `tools/boss_moves.py` on 119's boss list when it is built.

## 2026-12-11 19:45 | BUILD | T5 meeting stone code removed
- Did: (the user's goal: finish every remaining feature) removed `STONE_RANGE`, `STONES`, `NearestStone`, `Where`,
  `CanUseStone`, `StonePoint` (Core/Minigames/Dungeons.lua), `/ggd dungeon stone` and the stone line of
  `/ggd dungeon` (now "inside <key>; shipped bosses <n>", UI/DungeonDev.lua), the Api comment, the 4 stone tests
  (tests/test_dungeons.lua).
- Result: offline suite green; 114 verifying: R6 (instance ids of unvisited dungeons) needs visits.
- Evidence: `luajit tests/run.lua` -> 637 passed, 0 failed
- Next: in-game checklist in verify.md (final test run).
