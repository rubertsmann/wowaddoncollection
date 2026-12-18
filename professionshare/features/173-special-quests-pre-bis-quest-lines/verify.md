# 173 Special quests (pre-BiS quest lines): verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> <N passed, 0 failed>
Result after work:    `luajit tests/run.lua` -> 688 passed, 0 failed (release 2.12.0, 40234aa)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Scraper turns every sources.json guide into QuestLineDataset.lua, one generic parser | test_guide.GuideParseTest (all), test_guide.SourcesTest, test_dataset.LuaTest "loads_in_lua", "output_is_stable", "shapes"; real run on the Tier 0.5 guide wrote the shipped dataset | OFFLINE | `python -m unittest discover -s tests` (tools/questlines) -> Ran 39 tests OK | pass (one guide only, see R10) | 2026-12-18 |
| R2 | Per quest: order, giver/ender NPC + zone + coords, need/reward items, ids only | test_quest.QuestPageTest "same_giver_and_ender", "item_start_and_other_ender", "point_without_map_spot_keeps_zone", "needs_skip_provided_and_rewards", "requires_lists_alternatives"; test_dataset.LuaTest "shapes" | OFFLINE | `python -m unittest discover -s tests` (tools/questlines) -> Ran 39 tests OK | pass | 2026-12-18 |
| R3 | Item source: recipe join, Wowhead fallback | test_quest_lines.lua "a known recipe makes an item crafted, with its crafters; else the scraped kind" | OFFLINE | `luajit tests/run.lua` -> 681 passed, 0 failed | pass (UI display open: T10) | 2026-12-17 |
| R4 | 'Quests' tab flap, one row per line, class/faction picker | in game (T10 checklist); flap layout: test_side_tabs.lua "every tab count … fits at the minimum window height" (7 tabs) | IN-GAME | offline part: `luajit tests/run.lua` -> 687 passed, 0 failed; in game: user report "looks good" after the T10 checklist (no screenshot) | pass | 2026-12-17 |
| R5 | Popup: scroll list, collapsible quest headers, my state, giver/turn-in location | test_quest_lines.lua "quest line view: headers in order…", "toggles open…", "popup cells … never overlap" + in game | IN-GAME | offline part: `luajit tests/run.lua` -> 687 passed, 0 failed; in game: user report "looks good" after the T10 checklist (no screenshot) | pass | 2026-12-17 |
| R6 | Item row: qty, my count, source, crafters, holders | test_quest_lines.lua "holders leave me out, crafters come from the recipe data", "the item details name crafters and holders" + in game | IN-GAME | offline part: `luajit tests/run.lua` -> 687 passed, 0 failed; in game: user report "looks good" after the T10 checklist (no screenshot) | pass | 2026-12-17 |
| R7 | Ownership record (allow-listed items), Access pattern | test_quest_items.lua: scan builds my record, newer rev wins, sync round trip once then only qrev | OFFLINE | `luajit tests/run.lua` -> 681 passed, 0 failed | pass offline; two real clients still open (MULTI-CLIENT) | 2026-12-17 |
| R8 | Privacy switch qitems off by default | test_quest_items.lua "privacy switch qitems is off by default, also while sharing" | OFFLINE | `luajit tests/run.lua` -> 681 passed, 0 failed | pass | 2026-12-17 |
| R9 | Old peers unaffected (additive 3.4) | test_quest_items.lua "an older peer's HELLO without qrev and a bad qrev are tolerated" | OFFLINE | `luajit tests/run.lua` -> 681 passed, 0 failed | pass offline; mixed-version clients still open | 2026-12-17 |
| R10 | New line = sources.json entry + scraper run, no Lua change | second guide run (T4) | NOT-VERIFIED |  |  |  |
| RF1 | Markup change / missing coords reported, never dropped | test_guide "page_without_markup_raises", "unknown_section_names_the_headings", "correction_for_a_missing_step_raises"; test_dataset.ChecksTest "missing_page_and_giver_without_zone_are_reported", "quest_without_giver_is_written_without_one"; test_quest "wrong_id_or_blocked_page_raises" | OFFLINE | `python -m unittest discover -s tests` (tools/questlines) -> Ran 39 tests OK | pass | 2026-12-18 |
| RF2 | Bad QITEMS entries dropped, rest kept | test_quest_items.lua "bad entries of a peer record are skipped and the rest is kept", "…rejected whole", "a flood of entries…", "…in another member's name is not stored" | OFFLINE | `luajit tests/run.lua` -> 681 passed, 0 failed | pass | 2026-12-17 |
| RF3 | Uncached item/quest shows id, refreshes | test_quest_lines.lua "headers in order…" ("Quest 11", "item:22338", "Zone 139"); the window redraws on ITEM_INFO / QUESTS_CHANGED (READ-ONLY) | NOT-VERIFIED | offline part: `luajit tests/run.lua` -> 687 passed, 0 failed | fallback OFFLINE, refresh in-game open | 2026-12-17 |
| RF4 | qitems off: nothing of mine sent, peers still shown | test_quest_items.lua "with the switch off no qrev goes out and WANTQ stays unanswered; peers are still read" | OFFLINE | `luajit tests/run.lua` -> 681 passed, 0 failed | pass (display of peers: T10) | 2026-12-17 |
| RF5 | Bag scan storm throttled, rev only on change | test_quest_items.lua "…bumps rev only on a change"; the scan rides on the existing debounced item scan (READ-ONLY for the throttle) | NOT-VERIFIED | rev rule OFFLINE (`luajit tests/run.lua` -> 681 passed, 0 failed); throttle needs the in-game loot check | partial | 2026-12-17 |

## In-game checklist (things only the user can do)
- [ ] Restart the game (new files in the TOC), then `/ps qitems`. Expected: "107 items tracked…", your bag line, "record rev …", and one line per quest line with your class/faction, the first quest's name, state, zone and giver name. Paste the output; a `nil` name tells which client API is missing.
- [ ] With a quest line item in your bags (e.g. Stonescale Oil 13423), `/ps qitems scan`. Expected: "scan: updated" the first time, "unchanged" on a repeat.
- [ ] Open the bank, `/ps qitems`. Expected: "bank read: yes" and a bank line.
- [ ] Settings, Privacy: the new checkbox "Share how many quest line items I hold" is unticked.
- [x] Main window: a "Quests" flap (map icon) sits below Misc Items; no flap overlaps another. The tab lists "Dungeon Set 2 (Tier 0.5)" with "x/29 quests, n items"; the search box filters it; the hint says your counts are not shared.
- [x] Click the line: a window opens beside the main window, titled with the line, with your class and faction in the two pickers and "x of 29 quests done".
- [x] The list: one header per quest (step number like 1.1, state icon, name or "Quest <id>", items ready like 0/3, reward icons). Done quests are closed; a click opens or closes a header. Nothing overlaps or is cut off mid-word over a neighbour.
- [x] An open quest shows "Starts at …" / "Turn in at …" lines (NPC name if the game knows it, zone, coordinates), then item rows: icon, name, "have / need", a source icon (tooltip says Crafted/Vendor/Drop…), and a grey line "Can craft: …" / "Held by: …" or "Nobody in the guild crafts or holds it."
- [x] Hover an item: the item tooltip plus how it is got, crafters with skill, holders with bags/bank. Click a craftable one (e.g. Stonescale Oil): the Recipes tab opens on that recipe.
- [x] Switch the class picker (e.g. Warrior) and faction picker: the steps change; a pair without quests shows the empty text.
- [ ] Screenshots of the tab and the popup (open and closed headers) into `evidence/`.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
