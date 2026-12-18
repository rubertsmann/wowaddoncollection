# 175 Item sources: drops, trainers and vendors: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-18 09:08 | PLAN | Feature created
- Did: scaffolded `features/175-item-sources-drops-trainers-and-vendors/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-18 09:20 | PLAN | spec written from the user's four answers
- Did: filled spec.md (R1-R8, T1-T11, RF1-RF6, checklist). Decisions: the scrape covers the addon's items; all of my own blue+ loot is tracked; sharing is on and can be turned off; a panel plus a tooltip line.
- Result: plan ready. Protocol 3.5 additive (record kind lootp), schema 12.
- Evidence: spec.md Decisions
- Next: the user reviews the plan; T1 probe in game (loot source readable?), then T2.

## 2026-12-18 09:24 | DECISION | Misc mode "Drops" like Keys
- Did: added R9 and T12 to spec.md. The user asked for a dropdown subsection like Keys, for the trackable blue+ drops and "collections".
- Result: the Drops table is planned. "Collections" is unclear and logged as Q6.
- Evidence: spec.md R9, Q6
- Next: the user answers Q6 and reviews the plan; T1 probe in game, then T2.

## 2026-12-18 09:36 | DECISION | implement the tracking part first; Q6 assumed (a)
- Did: the user asked to implement the feature ("track blue+ status"). Q6 assumed (a): "collections" = the Drops table.
  Build order: T2, T3, T4, T12 and the observed-drops half of T9 first, deployed for the in-game check; T5-T8, T10 later.
- Result: spec.md Decisions updated (place key `u`, container loot skipped, caps, `lootNames`, tooltip setting `sources`).
- Evidence: spec.md Decisions 2026-12-18
- Next: build T2.

## 2026-12-18 09:36 | BUILD | T2 T3 T4 T12 T9(part) observed drops, sync, Drops table, tooltip line
- Did:
  - `Core/Data/ItemSources.lua` (new, pure): place keys, quality from link colour, Record (rare+ only, caps, prune),
    Sanitize allow-list, Put/Get, SanitizePersisted, loot window slots (NoteSlots/TakeSlot), DropRows, PlaceText,
    TooltipLine, Counts.
  - `Core/Data/Store.lua`: SCHEMA 12, `lootp` + local `lootNames`, migration 11 -> 12, clean, peer reset, roster prune,
    canonical names. `Core/Data/Privacy.lua`: switch `lootp` (on by default).
  - `Core/Net/Sync.lua`: record kind `lootp` (HELLO `lrev`, WANTL / LOOTP); `Core/Net/Communication.lua` queues;
    `Core/Base/Init.lua` PROTOCOL_MINOR 5.
  - `Core/Game/Api.lua`: LootPlace, LootSlots, ItemQuality, InstanceName. `Core/Game/Drops.lua`: LOOT_OPENED notes the
    rare slots; CHAT_MSG_LOOT "self" lines are counted (containers skipped); tooltip line `Drops.AddSourceLine`.
    `Core/Data/RecipeDrops.lua`: setting `sources`.
  - `Core/View/MiscTables.lua` + `UI/Window.lua`: Misc mode "Drops" after Keys (`dropColumns`, `dropSort`), detail
    text lists every place. `UI/Alerts.lua`: privacy check "Share where I loot rare items", tooltip check.
  - `Core/Game/Events.lua`: `/ps lootp` (the T1 probe and my record). TOC, tests/run.lua, deDE strings.
  - `tests/test_item_sources.lua` (16 tests); `tests/test_quest_items.lua` schema asserts no longer pin 11.
- Result: built; offline suite green.
- Evidence: `luajit tests/run.lua` -> `703 passed, 0 failed` (baseline before work: `688 passed, 0 failed`)
- Next: deploy, docs, hand over the in-game checklist (verify.md).

## 2026-12-18 09:36 | DOC | protocol section 26, CHANGELOG, README
- Did: `docs/protocol.md` section 26 (observed drops), `CHANGELOG.md` "Unreleased (2.13.0)", README Misc Items "Drops".
- Result: shared docs describe the tracking part; doc.md waits for the whole feature.
- Evidence: the files
- Next: in-game checks.

## 2026-12-18 09:36 | BLOCKED | in-game checks need the user
- Did: `python tools/pipeline/deploy.py professionshare` -> `ProfessionShare-Dev: 100 files, 15 written, 0 removed`
  (Dev TOC regenerated: a new file, so a game RESTART is needed, not /reload).
- Result: waiting for the user's in-game run (verify.md checklist), including the T1 probe (`/ps lootp` with a loot
  window open, inside a dungeon and outside).
- Evidence: deploy output above
- Next: the user runs the verify.md checklist; then T5 (scraper items mode), T6 merge, T7 menu, T8 panel, T10 fold tool.

## 2026-12-18 09:59 | BUILD | T6 merge, T7 menu, T8 panel, T9 tooltip, T10 fold tool, T5 scraper items mode
- Did: `Core/Data/ItemSourceDataset.lua` (generated stub, format in its header); `Core/Data/ItemSources.lua` Merge
  (drops, vendors, recipe, quests, crafters; D/F/D+F; mismatches), new TooltipLine (guild places, uncovered Classic
  drops, World drop, Sold by), folded `f` places in Places; `Core/View/ItemInfoView.lua` (menu entries, rows, cells);
  `UI/ItemMenu.lua`, `UI/ItemInfoWindow.lua`; right-click wired in `UI/Table.lua` (rows take RightButtonUp,
  `Table.ItemMenuClick`, icon right-click), `UI/Window.lua` (recipe and misc rows, detail title, reagent lines, order
  menu "More info", order rows keep their own menu), `UI/OrderWindow.lua` (icon), `UI/QuestLineWindow.lua` (item menu on
  the shared helper, reward icons); `UI/ItemClicks.lua` tooltip hint; `Core/Game/Drops.lua` lookups (zone names,
  cached creature names with a retry); `tools/item-sources.lua` (--list, --classic, fold); `tools/questlines/items.py`
  + `scrape.py items`; TOC, tests/run.lua, deDE strings.
- Result: built; spec deviations recorded (buy list is Auctionator's; no coords on Wowhead item pages).
- Evidence: `luajit tests/run.lua` -> `716 passed, 0 failed`; `python -m unittest discover -s tests` -> `Ran 46 tests
  in 0.027s` `OK`; `luajit tools/item-sources.lua --list` -> `wrote tools/questlines/out/items.list.txt: 187 items, 654
  recipe spells`; dry run over the 107 cached item pages -> 106 items into a scratch dataset, re-written byte-identical.
- Next: deploy and in-game checks.

## 2026-12-18 09:59 | DOC | README, CHANGELOG, status, doc.md, update-quest-lines skill
- Did: README "More info" bullet; CHANGELOG Unreleased "More info" and dataset lines; docs/status.md; doc.md filled;
  `.claude/skills/update-quest-lines/SKILL.md` section "Item sources" (list, scrape, write).
- Result: docs describe the built feature.
- Evidence: the files
- Next: in-game run.

## 2026-12-18 09:59 | BLOCKED | in-game checks and the first real scrape need the user
- Did: `python tools/pipeline/deploy.py professionshare` -> `ProfessionShare-Dev: 104 files, 3 written, 0 removed`
  (new files since the last game start: RESTART the game).
- Result: waiting for verify.md checklist steps 1-9 (T1 probe, loot, Drops table, tooltip, two members, right-click
  menus, panel, tooltip hint, the real scrape at the screen).
- Evidence: deploy output above
- Next: the user runs the checklist; failures go to bugs/; after the real scrape, re-run the suite and redeploy.

## 2026-12-18 10:05 | BUILD | item info panel drawn behind the quest line window
- Did: user reported "More info" opens nothing; SavedVariables log shows `[ui.itemInfo] the item info panel opened :: itemID=16666 (repeated 3 times)`, so the panel was shown but drawn behind the quest line window (both DIALOG strata, same level). UI/ItemInfoWindow.lua: strata FULLSCREEN_DIALOG, SetToplevel, Raise on every Show.
- Result: 716 passed, 0 failed; deployed "ProfessionShare-Dev: 104 files, 2 written, 0 removed" (no TOC change: /reload is enough).
- Evidence: luajit tests/run.lua -> 716 passed, 0 failed
- Next: user retries checklist step 7 from the Quests flap and the main window.

## 2026-12-18 10:06 | DEVIATION | correction: the panel was unanchored, not hidden behind a window
- Did: the 10:05 strata change did not help (user: still nothing opens). Real cause: a new frame counts as shown, so the first ItemInfoWindow.Show skipped the placement and the frame had no anchor (never drawn, yet "opened" was logged). UI/ItemInfoWindow.lua: Hide() at the end of build; Show also places the frame when it has no anchor. The strata change stays.
- Result: 716 passed, 0 failed; deployed (no TOC change: /reload is enough).
- Evidence: luajit tests/run.lua -> 716 passed, 0 failed
- Next: user retries checklist step 7.

## 2026-12-18 10:16 | BUILD | T13 panel facts: who has it, looted by, orders, item line, last updated
- Did: user asked for who crafted it / who has it / last seen / location / last updated / history in the panel. New pure Core/Data/ItemFacts.lua (holders from offers + qitems, looters from lootp, orders of the recipes that make the item via ItemSources.RecipesMaking, newest change); ItemInfoView.Rows(merged, facts, timeAgo) with detail/fact/updated rows; UI/ItemInfoWindow.lua wider (460x480), person lines green when online and whispered on click, fact tooltips; 10 deDE strings; TOC + tests/run.lua list ItemFacts; spec R10/T13 + decision; verify R10 rows + step 10.
- Result: 721 passed, 0 failed; deployed (ProfessionShare-Dev.toc regenerated: new TOC file, game restart needed).
- Evidence: luajit tests/run.lua -> 721 passed, 0 failed
- Next: user runs checklist step 10 (and the open steps 1-9).

## 2026-12-18 10:36 | NOTE | released in 2.13.0
- Did: release 2.13.0 (b095b41, tag professionshare/v2.13.0), zip professionshare/dist/ProfessionShare-2.13.0.zip, CurseForge file 10405501; feature status verifying.
- Result: shipped with the shipped item dataset still empty (no scrape yet); in-game checklist steps 1-10 open.
- Evidence: luajit tests/run.lua -> 721 passed, 0 failed; python -m unittest -> Ran 46 tests OK; build --check "reproducible ... sha256 f08825ad53f6a5e5dc08e2b3d0602c878bdd2c0fd3e35a2caad235b9990460a2"
- Next: user runs verify.md steps 1-10; first real scrape (step 9) for a later release.
