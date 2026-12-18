# 175 Item sources: drops, trainers and vendors: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> `688 passed, 0 failed`
Result after the tracking part: `luajit tests/run.lua` -> `703 passed, 0 failed`
Result after the integration (menu, panel, merge, fold tool, scraper): `luajit tests/run.lua` -> `716 passed, 0 failed`;
`python -m unittest discover -s tests` (tools/questlines) -> `Ran 46 tests ... OK`

All test names below are in `tests/test_item_sources.lua` unless another file is named.

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Shared right-click menu with "More info" | test_item_info_view.lua "item menu: More info everywhere, recipe entries only with a recipe (quest lines keep them greyed)"; "item menu: a recipe row means its crafted item, an item row its known recipe" | OFFLINE | 716 passed, 0 failed | pass (entries) | 2026-12-18 |
| R1 | (in game) right-click in every window | checklist step 6 | NOT-VERIFIED | needs the user | open | |
| R2 | Item info panel with source groups | "item sources merge: vendors, quest rewards and crafters online first"; "item sources merge: no Classic entry means no mismatch; nothing known at all is empty"; test_item_info_view.lua "item info: rows per group, badges and extra column, disagreements last, empty text"; "item info: badge, text and extra cells never overlap and stay inside the list" | OFFLINE | 716 passed, 0 failed | pass (rows, layout) | 2026-12-18 |
| R2 | (in game) the panel opens and reads well | checklist step 7 | NOT-VERIFIED | needs the user | open | |
| R3 | Scraped base dataset | tools/questlines/tests/test_items.py (6 parser and output tests, hand-written fixtures); test_item_sources_tool.lua "item sources tool: the list covers quest items, recipe items, products, reagents and looted items", "... a scrape replaces the Classic part and keeps the folded places", "... the shipped dataset reads and writes back unchanged"; dry run over the 107 cached real item pages (92 with drops, 12 crafted, 3 vendors, 3 world drops) written to the scratchpad and re-read byte-identical | OFFLINE | Ran 46 tests OK; 716 passed | pass (pipeline) | 2026-12-18 |
| R3 | (real run) the full scrape fills the shipped dataset | checklist step 9 (about 730 pages, bot checks in visible Chrome) | NOT-VERIFIED | needs the user at the screen | open | |
| R4 | My blue+ loot recorded with place, cap, prune | "place keys from instance, map cell, creature, and nothing"; "my loot is counted per place, below rare is ignored"; "caps cut the oldest places..."; "loot window slots give a loot line its creature once" | OFFLINE | 703 passed, 0 failed | pass (pure part) | 2026-12-18 |
| R4 | (in game) a real blue loot is recorded | checklist step 2 | NOT-VERIFIED | needs the user | open | |
| R5 | `lootp` shared, switch on by default, off with sharing off, allow-list | "privacy switch lootp is on by default"; "sync: protocol 3.5; a changed record reaches a peer once"; "sync: with the switch off no lrev..." | OFFLINE | 703 passed, 0 failed | pass | 2026-12-18 |
| R5 | (two members) the record reaches a guild member | checklist step 5 | NOT-VERIFIED | needs two members | open | |
| R6 | D / F badges and mismatch flags | "item sources merge: Classic drops matched with guild loot by creature or zone, badges, unmatched places flagged"; "item sources merge: a recipe's trainers on Forever against the Classic data"; "item sources merge: places folded into the shipped data count as seen on Forever, without a count" | OFFLINE | 716 passed, 0 failed | pass | 2026-12-18 |
| R7 | Tooltip line | "tooltip line only for looted items" (Drops in); the Classic-drop, World drop and Sold by forms in "item sources merge: Classic drops matched with guild loot ..." | OFFLINE | 716 passed, 0 failed | pass | 2026-12-18 |
| R7 | (in game) the line shows on a looted item | checklist step 4 | NOT-VERIFIED | needs the user | open | |
| R8 | Fold tool | test_item_sources_tool.lua "item sources tool: the fold keeps place keys only, the places seen most, and no names" | OFFLINE | 716 passed, 0 failed | pass | 2026-12-18 |
| R9 | Misc "Drops" mode | "Drops rows join the guild's records, top place first, search and empty state" (rows); the window part only in game | OFFLINE | 703 passed, 0 failed | pass (rows) | 2026-12-18 |
| R9 | (in game) the Drops table, columns, sort, detail text | checklist step 3 | NOT-VERIFIED | needs the user | open | |
| RF1 | Garbage / huge peer record is cleaned and capped | "a garbage or huge record is cleaned and capped"; "sync: an older HELLO without lrev, a bad lrev and a forged record" | OFFLINE | 703 passed, 0 failed | pass | 2026-12-18 |
| RF2 | Place hidden: recorded as unknown, no error | "my loot is counted per place..." (RING recorded at `u`); "place keys ..." (NaN, map without position) | OFFLINE | 703 passed, 0 failed | pass | 2026-12-18 |
| RF3 | One loot line counts once | "loot window slots give a loot line its creature once" (each line takes one slot; counting is per line) | OFFLINE | 703 passed, 0 failed | pass (pure part) | 2026-12-18 |
| RF4 | No source anywhere: no tooltip line, no error | "tooltip line only for looted items"; "Drops rows ... empty state"; "item sources merge: no Classic entry means no mismatch; nothing known at all is empty"; test_item_info_view.lua "item info: rows per group ..." ("No source known yet") | OFFLINE | 716 passed, 0 failed | pass | 2026-12-18 |
| RF5 | Sharing off: no lrev, WANTL unanswered, received records stay | "sync: with the switch off no lrev goes out and WANTL stays unanswered; peers are still read" | OFFLINE | 703 passed, 0 failed | pass | 2026-12-18 |
| RF6 | Mixed languages: ids on the wire, names from the viewer | "names fall back to ids, the local instance name and unknown place"; only ids in the record (Sanitize drops extra fields) | OFFLINE | 703 passed, 0 failed | pass | 2026-12-18 |
| R10 | Panel facts: holders, looters, orders, details, last change | test_item_facts.lua "item facts: holders join recipe item and quest item records ..."; "item facts: looters over all places ..."; "item facts: orders of the recipes that make the item ..."; "item info: details first, then sources, holders, looters, orders ..."; "item info: no sources but guild facts still list the facts ..." | OFFLINE | 721 passed, 0 failed | pass (data, rows) | 2026-12-18 |
| R10 | (in game) the new sections read well | checklist step 10 | NOT-VERIFIED | needs the user | open | |
| T1 | Probe: loot source and instance id readable? | checklist step 1 | NOT-VERIFIED | needs the user | open | |
| - | Schema 12 migration, persisted records re-validated, prune/reset/clean | "schema 12 adds the tables..."; "roster prune, peer reset and clean include the records" | OFFLINE | 703 passed, 0 failed | pass | 2026-12-18 |

## In-game checklist (things only the user can do)
Deployed 2026-12-18 09:36. **Restart the game** (a new file in the TOC; /reload is not enough). `/console scriptErrors 1`.
- [ ] 1. T1 probe: in a dungeon, kill a mob, open its loot window and type `/ps lootp`. Expected: `place: instance <id>
  (<dungeon name>)`, and one `loot slot:` line per item with `quality` and `npc <id>` (not `nil`). Repeat outside a
  dungeon: `place: instance nil ... map <id> at <x>, <y>`. Paste or screenshot both outputs.
- [ ] 2. Loot a blue (rare) item yourself (dungeon or world). Then `/ps lootp`: `my record rev ... with 1 items` and a
  line `<item> (<id>): i<id>:c<npc> x1` (or `m<map>:<x>:<y>...` outside). A green item looted afterwards does not appear.
  Opening a lockbox or clam with a blue item inside adds nothing.
- [ ] 3. Open the window, Misc Items, dropdown: "Drops" comes after "Keys". The item shows with Drops in, Seen 1,
  Looters 1, your name. Click the row: the text below lists the place with `(1)`. Search for the dungeon name: the row
  stays; search "zzz": the list is empty. Columns menu: "Last seen" can be
  switched on; headers sort.
- [ ] 4. Hover the item in your bags: one line "Drops in: <dungeon> (<creature>)". Options > Recipe drops: switch "Item
  tooltips show where the guild looted rare items" off: the line goes.
- [ ] 5. (two members, both on this build) Member B sees member A's looted item in B's Drops table after a minute.
  With A's switch Options > Privacy "Share where I loot rare items" off, A's next loot does not reach B.

Integration deployed 2026-12-18 09:59 (new files in the TOC again: **restart the game**).
- [ ] 6. Right-click (plain, no modifier) each of these: a recipe row (Recipes), a Misc row (e.g. Drops, Reputation item),
  the recipe title in the detail pane, a reagent line in the detail tree, an order row (its own menu: "More info" at
  the top), the order window's icon, a quest line item row and a quest reward icon (Quests flap). Each opens a menu
  with "More info" (greyed only where no item is known). Shift- and Ctrl-clicks still link / preview. The quest line
  menu still offers the order and buy list entries.
- [ ] 7. "More info" on the blue item you looted: a window "Where it comes from" with the item icon and link, a group
  "Drops" with the place, badge "F" and "x1" on the right. On a crafted item: "Learn the recipe" lines and "Crafted by"
  (online members green first). An item with nothing known: "No source known yet". Hover a line: tooltip with the
  badge meaning. Nothing overlaps, Escape closes it, it can be dragged.
- [ ] 8. The tooltip line from step 4 still shows, and the item tooltip of a recipe row now ends with "Right-click: more
  info".
- [ ] 9. (data, at the screen) from professionshare/: `luajit tools/item-sources.lua --list
  "<WTF>/SavedVariables/ProfessionShare.lua"`, then from tools/questlines: `python scrape.py items --browser` (solve bot
  checks in the Chrome window), then from professionshare/: `luajit tools/item-sources.lua --classic
  tools/questlines/out/items.sources.lua` and `luajit tools/item-sources.lua "<WTF>/SavedVariables/ProfessionShare.lua"`.
  Expected: the dataset file grows, `luajit tests/run.lua` stays green; after deploy + restart, items show "D" lines.
- [ ] 10. (restart the game: a new file in the TOC) "More info" on an item that you or a member hold, loot or ordered:
  the top line shows item level / required level / sell price; "Who has it" lists members with "Bags x1, Bank x2" and
  how old that is; "Looted by" lists looters with "x2  3h ago"; "Orders (n crafted)" lists "<who> ordered 2x, crafted
  by <crafter>: Done" with the time; the last line "Last updated: ...". Online members are green and whispered on
  click. Nothing overlaps; long lines show in full in the tooltip.

## Accepted gaps
- none yet
