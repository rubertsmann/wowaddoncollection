# 173 Special quests (pre-BiS quest lines): log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-17 20:57 | PLAN | Feature created
- Did: scaffolded `features/173-special-quests-pre-bis-quest-lines/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-17 20:58 | PLAN | spec written from 10 answers
- Did: asked 10 planning questions (data, display, reuse), recorded them under spec.md "Decisions", wrote R1-R10, T1-T11, RF1-RF5
- Result: plan ready. The Wowhead guide markup is in the raw HTML (51 quest ids, 218 item ids), so a stdlib scraper is enough
- Evidence: curl of /classic/guide/dungeon-sets-1-2-quests-wow-classic, grep [quest=]/[item=] tags
- Next: user reviews spec.md and the two open questions, then T1 (guide fetch + class split)

## 2026-12-17 21:06 | DECISION | skill for the scraper, Wowhead fetching ok, one line per guide
- Did: user answered the two open questions (a skill that calls the Python script; fetching is fine). The real guide is split by part/step with class variants only on turn-in steps, so the data holds one line per guide with optional side/class per quest (spec Decisions, R4 and dataset shape updated)
- Result: spec matches the data as it is
- Evidence: spec.md Decisions 2026-12-17
- Next: T1

## 2026-12-17 21:06 | BUILD | T1 guide fetch + generic parser
- Did: tools/questlines/{wowhead.py,guide.py,scrape.py,sources.json,README.md,.gitignore}, tests/test_guide.py + hand-written fixture, skill .claude/skills/update-quest-lines/SKILL.md
- Result: dungeon_set2 parsed: 4 parts, 29 steps, 105 quests; Shaman/Horde gets 29 steps (8918, 8923, 8921, 8924, 8925, 8928, 8978, 8942, 8930, 8945-8950, 9015, 8957, 9032, 8961, 4x components, 8970, 4x, 4x, 8994-8996, 8998, 9011). One guide problem flagged: quest 8936 linked for Warlock and Rogue (Alliance), for T2 to settle from the quest pages
- Evidence: python -m unittest discover -s tests -> "Ran 12 tests ... OK"; python scrape.py guide -> "dungeon_set2: 4 parts, 29 steps, 105 quests, 1 problem(s)"
- Next: T2 quest pages (Mapper start/end coords + zone, icon-list required items, g_quests itemrewards, series/Requires) and item source kind

## 2026-12-17 21:15 | BUILD | T2 quest and item page parser (code done, live run blocked)
- Did: `tools/questlines/quest.py` (quest page -> giver/ender with kind npc|object|item, zone + coords from the page
  map, needed items + copper from the icon lists before "Description" minus "Provided item", reward/choice items,
  "Requires" quest ids; item page -> source kind). `wowhead.py`: `Blocked` on a bot challenge, never cached, pace 6 s.
  `scrape.py quests` -> `out/<key>.quests.json`, guide/page side check. Hand-written fixtures
  `tests/fixtures/quest_same_ender.html`, `quest_other_ender.html`, `item_page.html`; `tests/test_quest.py`.
  Skill and README updated.
- Result: real page of quest 8921 (fetched earlier, scratchpad) parses to giver npc 16014 zone 440 at 52.4/27.2,
  needs 16006 x1, 16203 x4, 13423 x10, 22338 x25, 40 gold, reward 22320, requires 8922/8923: matches the user's CSV.
- Evidence: `python -m unittest discover -s tests` -> "Ran 21 tests ... OK";
  `python scrape.py quests` -> "stopped, https://www.wowhead.com/classic/quest=8906: HTTP 202, 0 bytes (bot challenge);
  nothing cached" / "0/105 quest pages and 0 item pages done".
- Next: BLOCKED entry below.

## 2026-12-17 21:15 | BLOCKED | T2 live run: Wowhead bot challenge
- Did: one `scrape.py quests` attempt about ten minutes after the first challenge; still challenged.
- Result: T2 stays open until `scrape.py quests` completes. The item tab ids (`sold-by`, `dropped-by`, `created-by`, ...)
  are not yet confirmed on a real item page; the 8936 Rogue/Warlock question is open.
- Evidence: see the BUILD entry above.
- Next: the user decides how to get the 105 quest pages (retry later at 6 s pace, or another source); then finish T2
  (check item tab ids on a real page) and start T3 (chain order + Lua writer).

## 2026-12-17 21:31 | DECISION | Quests get their own side flap
- Did: user decided against the Misc Items dropdown mode (Q5); the quest lines get a new tab flap "Quests" on the main
  window's right edge, after Misc Items. Updated spec.md (R4, design, T10, Decisions), verify.md R4, the skill, README.
- Result: the popup, item rows, sharing and privacy are unchanged; only the entry point moved.
- Evidence: n/a (plan change).
- Next: finish the `scrape.py quests --browser` run (in progress, user solves bot checks in the Chrome window), then
  close T2 and start T3.

## 2026-12-17 21:35 | BUILD | T3 writer and checks ready, waiting for the quest page data
- Did: `tools/questlines/dataset.py` (new: chain check against the pages' "requires", place check, prerequisites outside the line, `class_view`, Lua writer `to_lua`); `scrape.py` commands `lua` (-> `Core/Data/QuestLineDataset.lua` + full report) and `show --key --class --side`; `tests/test_dataset.py` (incl. luajit loads the output); skill: `--browser`, playwright, `lua`, `show` steps, description says "Quests" tab.
- Result: chain order = guide order, the pages only check it (reported, never reordered). Dataset `sources` also carries "c" and "q".
- Evidence: `python -m unittest discover -s tests` -> "Ran 32 tests ... OK". Browser run `scrape.py quests --browser` paused at quest 8961 (~100 of 105 quest pages cached) on a bot check for the user to solve.
- Next: when the quests run ends: `scrape.py lua`, `scrape.py show --key dungeon_set2 --class SHAMAN --side H` against the user's CSV, settle 8936, tick T2 and T3.

## 2026-12-17 21:56 | BUILD | T2 done: all quest and item pages parsed
- Did: browser run finished (bot checks solved by the user in the Chrome window). Fixes from the real data, each with a test: item source tab is `created-by-spell` (was guessed `created-by`); quests without a "Start:" (offered automatically) keep `giver = nil`; a giver/ender without a map spot falls back to the quest's zone (category).
- Result: 106 quest pages (incl. 8935 after the correction), 107 needed items, all with a source (d 92, c 12, v 2, o 1).
- Evidence: `python scrape.py quests` -> "dungeon_set2: 106 quests, 107 needed items (0 without a known source), 0 problem(s)"; `python -m unittest discover -s tests` -> "Ran 38 tests ... OK".
- Next: T3 close-out (below).

## 2026-12-17 21:56 | BUILD | T3 done: QuestLineDataset.lua generated, Shaman line checked
- Did: `scrape.py lua` wrote `Core/Data/QuestLineDataset.lua` (26 KB); added after RecipeDataset in both TOCs and `tests/run.lua`; `tests/test_quest_line_dataset.lua` (records for every line quest, tokens, places). Settled 8936: `sources.json` correction ROGUE/A step 2.7 -> 8935, plus a generic reward-set check (see Decisions).
- Result: report 0 problems, 0 notes. Shaman/Horde (`scrape.py show --key dungeon_set2 --class SHAMAN --side H`): 16006, 16203, 13423 at 2.2 (quest 8921); 11371, 12810, 14342, 15407 at 3.4 (8947); 14344, 20520 at 3.7 (8950); 13512 at 4.8 (8994). 10 of the 11 CSV items match; 9061 (Goblin Rocket Fuel) is not a requirement of any line quest (it only appears in the tooltip data of the 8921 page).
- Evidence: `python scrape.py lua` -> "dungeon_set2: 106 quests, 0 problem(s), 0 note(s)"; `luajit tests/run.lua` -> "662 passed, 0 failed".
- Next: T4 (all classes: one guide holds all classes, so check `show` for a few class/side pairs and tick it), then T5 `Core/Data/QuestLines.lua`.

## 2026-12-17 21:57 | BUILD | T4 done: every class and side checked
- Did: `scrape.py show` for all 16 class/side pairs of dungeon_set2 (Paladin/H and Shaman/A do not exist). The one guide holds all classes, so `sources.json` has one line.
- Result: every pair gets a quest in all 29 steps; report 0 problems.
- Evidence: loop over `scrape.py show --key dungeon_set2 --class X --side Y` -> "empty=0" for all 16.
- Next: T5 `Core/Data/QuestLines.lua` (lookup per class/side, allow-list, crafter join with RecipeIndex) + `tests/test_quest_lines.lua`.

## 2026-12-17 21:58 | DEVIATION | R2: zone is an area id, order is the guide's
- Did: R2 in spec.md now says zone = area id (Wowhead's zone ids are AreaTable ids; the client names them, `C_Map.GetAreaInfo`, to confirm in T8) instead of uiMapID, and order = guide order checked against the pages' prerequisites (Decisions, 2026-12-17).
- Result: no map pin / waypoint from these ids without a uiMapID; the popup shows zone name + coords as text.
- Evidence: spec.md R2.
- Next: T5 entry below.

## 2026-12-17 21:58 | BUILD | T5 QuestLines pure module
- Did: `Core/Data/QuestLines.lua` (new; after RecipeIndex in both TOCs and tests/run.lua): `Lines`, `Get`, `Quest`, `SideOf`, `Steps(key, class, side)` (class quest replaces the open ones of a step), `Set`, `TrackedItems`/`IsTracked` (R7 allow-list, all needed items of all lines), `Source(item)` (RecipeIndex.FindByCraftedItem + Store.Crafters before the scraped kind), `Place(quest, giver|ender)` (quest zone fallback, ender = giver when nil). `tests/test_quest_lines.lua` (5 tests, incl. the shipped dataset tracks the Shaman CSV items).
- Result: green.
- Evidence: `luajit tests/run.lua` -> "667 passed, 0 failed".
- Next: T6 ownership record build/validate/merge (like Access) + Privacy `qitems` off by default + Store schema 11 with migration; adversarial record tests.

## 2026-12-17 22:06 | BUILD | T6 ownership record, privacy switch, schema 11
- Did: new `Core/Data/QuestItems.lua` (record Sanitize/Get/Put/SanitizePersisted/Update/Holders/Counts, only items QuestLines tracks); `Core/Data/Store.lua` schema 11 + migration 10 -> 11, `qitems` in all tables, Clean, ResetPeerData, SanitizePersisted, CanonicalizeStoredNames, Prune; `Core/Data/Privacy.lua` switch `qitems` default false + KIND_SWITCH; both TOCs and `tests/run.lua` load QuestItems.lua after QuestLines.lua; new `tests/test_quest_items.lua` (10 tests incl. adversarial entries, rejected records, entry flood, privacy default, migration, prune/reset/clean); `tests/test_box_jobs.lua` no longer pins schema 10.
- Result: T6 done. Spec design + Decisions updated (own module, skip-per-entry rule, schema 11).
- Evidence: `luajit tests/run.lua` -> "677 passed, 0 failed"
- Next: T7 Sync/Codec: HELLO `qrev` (only while `qitems` is shared), WANTQ/QITEMS as a record kind like access; tests for round trip, old peer without `qrev`, privacy off.

## 2026-12-17 22:08 | BUILD | T7 sync: qrev, WANTQ, QITEMS (protocol 3.4)
- Did: `Core/Base/Init.lua` PROTOCOL_MINOR 4 (and the test stub in `tests/run.lua`); `Core/Net/Sync.lua` record kind `qitems` (HELLO `qrev`, WANTQ, QITEMS; myRecord only while Privacy shares `qitems`), MESSAGE_KIND QITEMS -> "qitems", wire list in the header comment; `Core/Net/Communication.lua` WANTQ priority, QITEMS replaceable; 4 sync tests in `tests/test_quest_items.lua` (round trip once then only qrev, switch off: no qrev + WANTQ unanswered + peers still read, 3.3 HELLO without qrev and a bad qrev, record in another member's name refused).
- Result: T7 done. `docs/protocol.md` is left for T11.
- Evidence: `luajit tests/run.lua` -> "681 passed, 0 failed"
- Next: T8 `Api.ScanQuestItems` (bags always, bank while open) + `QuestItems.Update` + announce, `Api.QuestState`, events throttled (RF5), `/ps qitems` dump; then deploy.

## 2026-12-17 22:11 | BUILD | T8 game side: scan, quest state, names, /ps qitems
- Did: `Core/Game/Api.lua` ScanQuestItems (bags always, bank while open, tracked ids only) + questItemStatistics, QuestState (done/log/open/nil: IsQuestFlaggedCompleted, then the log by GetLogIndexForQuestID / GetQuestLogIndexByID / GetQuestLogTitle), QuestName (C_QuestLog title APIs, then the hidden tooltip on "quest:ID"), AreaName (C_Map.GetAreaInfo), CreatureName (hidden tooltip on a creature unit link); `Core/Game/Events.lua` quest item scan in the debounced item scan, QUEST_ITEMS_CHANGED -> RequestHelloSoon, `/ps qitems [scan]`; `UI/Alerts.lua` Privacy checkbox `qitems` + 2 German strings in `Locales/deDE.lua`.
- Result: built and deployed. Which name APIs this client answers is not known yet (in-game check).
- Evidence: `luajit tests/run.lua` -> "681 passed, 0 failed"; `python tools/pipeline/deploy.py professionshare` -> "ProfessionShare-Dev: 97 files, 26 written, 0 removed"
- Next: user runs `/ps qitems` and `/ps qitems scan` in game (needs a game restart: new files in the TOC). Then T9 Model rows + view, shaped by which names the client gives.

## 2026-12-17 22:16 | VERIFY | T8 first in-game run, read from SavedVariables
- Did: read the dev copy's SavedVariables (written 22:14) after the user ran the check.
- Result: load at 22:13:28 migrated to schema 11 with no error; no "quest item scan failed" entry; `ui.privacy` has no `qitems` value (reads as the default, off); `qitems` table empty (no record of mine: no tracked item held, or `/ps qitems scan` not run with one in the bags); no bank window opened since the deploy. The chat output of `/ps qitems` (quest, zone and NPC names) is not saved to disk.
- Evidence: SavedVariables ProfessionShare-Dev.lua, log lines "2026-12-17 22:13:28 INFORMATION [store.load] saved data was migrated :: schema=11".
- Next: the user pastes the `/ps qitems` chat output (the names decide T9), then the scan and bank steps with a tracked item.

## 2026-12-17 22:20 | DEVIATION | line title in the dataset, view in its own module
- Did: `tools/questlines/sources.json` line title {enUS, deDE}; `dataset.py` writes `title = { ... }` (enUS required, `_lua_string` escaping) and `scrape.py lua` passes it in; `tests/test_dataset.py` title line + refusal test; regenerated `Core/Data/QuestLineDataset.lua` (from cache, no fetch); `tests/test_quest_line_dataset.lua` checks titles. Spec design + Decisions updated.
- Result: a new line still needs no Lua edit (R10); the view lives in `Core/View/QuestLineView.lua`.
- Evidence: `python -m unittest discover -s tests` -> "Ran 39 tests ... OK"; `python scrape.py lua` -> "dungeon_set2: 106 quests, 0 problem(s), 0 note(s)".
- Next: T9 entry below.

## 2026-12-17 22:20 | BUILD | T9 quest line view (pure)
- Did: new `Core/View/QuestLineView.lua` (Title, QuestName, SourceText, PlaceText, LineRows, Build) after Model in both TOCs and `tests/run.lua`; 9 German strings in `Locales/deDE.lua`; 4 view tests in `tests/test_quest_lines.lua` (row order and open/closed by state, toggles, holders without me + crafters, line rows + search + title fallback).
- Result: green. User skipped the name probe (no line items held); the view falls back to ids where the client gives no name.
- Evidence: `luajit tests/run.lua` -> "685 passed, 0 failed"
- Next: T10 "Quests" flap in `UI/Window.lua` tabDefinitions after "available", line list, `UI/QuestLineWindow.lua` popup with collapsible headers; layout overlap test.

## 2026-12-17 22:26 | BUILD | T10 Quests tab and quest line window
- Did: `Core/View/QuestLineView.lua` LAYOUT/RowCells/Stack/DetailsText + item rows carry recipe ids; `UI/QuestLineWindow.lua` (new, after ChangeLogWindow in both TOCs): class and faction pickers (menu dropdowns, cycle buttons as fallback), progress text, pooled rows per kind placed by the pure layout, collapsible headers, state/role/source/reward icons with tooltips, item click opens the recipe in the Recipes tab, redraw debounced on DATA_CHANGED/ITEM_INFO/QUESTS_CHANGED; `UI/Window.lua` tab "quests" after "available" (search box, line rows, privacy hint, opens the window); `Core/Game/Api.lua` PlayerClass/PlayerFaction; `Core/Game/Events.lua` QUEST_LOG_UPDATE/QUEST_TURNED_IN/QUEST_DATA_LOAD_RESULT -> QUESTS_CHANGED; 25 German strings; `tests/test_side_tabs.lua` counts the 7th tab; 2 tests (cell overlap at 4 widths, details text).
- Result: green offline and deployed. Window drawing is not covered offline (test_load only runs the top level). Note: `Locales/deDE.lua` already had a duplicate key "{n} offers" before this work (not touched).
- Evidence: `luajit tests/run.lua` -> "687 passed, 0 failed"; `python tools/pipeline/deploy.py professionshare` -> "ProfessionShare-Dev: 99 files, 8 written, 0 removed"
- Next: user restarts the game (new TOC files) and runs the T10 checklist in verify.md with screenshots; then T11 docs.

## 2026-12-17 22:30 | VERIFY | T10 window checked in game
- Did: user restarted the game and ran the T10 checklist (Quests flap, line list, window, headers, item rows, tooltips/click, pickers).
- Result: user report "looks good". R4, R5, R6 set to IN-GAME on that report; no screenshots in evidence/.
- Evidence: user message 2026-12-17 22:30
- Next: T11 docs (README, CHANGELOG, docs/status.md, docs/protocol.md 3.4/schema 11, doc.md, tools/questlines/README.md); MULTI-CLIENT qitems sync check; review-professionshare before done.

## 2026-12-17 22:34 | BUILD | T12 item right-click menu (order, buy list)
- Did: user asked for right-click options on items. `UI/Window.lua` new `UI.CreateOrder(recipeID, quantity, note)` (request icon now uses it; quantity clamped 1..99); `Core/View/QuestLineView.lua` `ItemMenu(itemRow, withAuctionator)` (recipe, missing count, entries); `UI/QuestLineWindow.lua` plain right-click on an item row or icon opens the menu (Create order, divider, buy crafted item / reagents with Auctionator; greyed out without a recipe), tooltip hint; 5 German strings; 1 test.
- Result: green offline, deployed (`/reload` is enough, no TOC change).
- Evidence: `luajit tests/run.lua` -> "688 passed, 0 failed"; deploy -> "ProfessionShare-Dev: 99 files, 4 written, 0 removed"
- Next: user checks the right-click menu in game (verify.md checklist); then T11 docs, verify.md catch-up, packaging check, review-professionshare.

## 2026-12-17 22:42 | DOC | T11 docs and release 2.12.0 (beta)
- Did: README (Quests section, tab list), CHANGELOG 2.12.0, RELEASE_NOTES, Core/Data/ChangeLog.lua entry, docs/protocol.md section 25, docs/status.md, doc.md; TOC + Init.lua 2.12.0; status verifying (user: "we are going into the beta for this feature - commit push release").
- Result: released as beta; in-game item scan, right-click menu and two-member sync still open.
- Evidence: luajit tests/run.lua -> "688 passed, 0 failed"; python -m unittest -> "Ran 39 tests ... OK"; deploy "ProfessionShare-Dev: 99 files, 4 written, 0 removed" (dev TOC 2.12.0-dev).
- Next: user's beta QA in game (verify.md checklist: right-click menu, holding items, privacy switch, two members); verify.md catch-up R1/R2/RF1 to OFFLINE; review-professionshare.

## 2026-12-18 06:13 | VERIFY | scraper rows after the 2.12.0 beta release
- Did: verify.md R1, R2, RF1 set to OFFLINE with the named scraper tests; result line 688 passed; INDEX.md 173 hash set to 40234aa (CurseForge beta file 10393598).
- Result: open rows are R10 (second guide), RF3 refresh and RF5 throttle in game, R7/R9 with two real clients, and the unticked in-game checklist items (qitems, bank, privacy box, screenshots).
- Evidence: `python -m unittest discover -s tests` -> Ran 39 tests OK
- Next: user beta QA in game (checklist in verify.md + right-click menu), then a review-professionshare run before `done`.
