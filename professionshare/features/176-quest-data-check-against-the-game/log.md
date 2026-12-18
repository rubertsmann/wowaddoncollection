# 176 Quest data check against the game: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-18 11:11 | PLAN | Feature created
- Did: scaffolded `features/176-quest-data-check-against-the-game/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-18 11:12 | PLAN | Spec written
- Did: filled spec.md: R1-R8, T1-T7, RF1-RF5, the cross-cutting checklist, and decisions from the user's answer (local records, gap filling, a red question mark that opens a panel like "More info")
- Result: the plan is ready for review; schema 13 additive, protocol unchanged
- Evidence: spec.md
- Next: the user reviews the spec and answers Q1 (/ps qexport); then build T1-T3 test-first

## 2026-12-18 12:05 | DECISION | No qcheck/qexport; a temporary fake helper
- Did: user answered: red question mark, a click opens a panel like "More info"; instead of /ps qcheck or /ps qexport, "just add a temporary helper function that just marks a few random quest and items with a fake diff"
- Result: spec decisions and T8 updated; Q1 closed
- Evidence: spec.md Decisions
- Next: build T1-T8

## 2026-12-18 12:05 | BUILD | T1-T8 quest data check
- Did: Core/Data/QuestCheck.lua (new: Record, Compare, ConflictCount, SanitizePersisted); Core/Data/Store.lua schema 13 + qseen + migration 12->13; Core/Game/Api.lua Api.QuestScreen; Core/Game/Events.lua QUEST_DETAIL/PROGRESS/COMPLETE hooks; Core/View/QuestLineView.lua (mark cell, conflicts on quest rows, gap filling, SeenPlaceText, CheckRows); UI/QuestCheckWindow.lua (new panel); UI/QuestLineWindow.lua (red mark, tooltips, "(seen in game)"); UI/DevProbe.lua /psd fake qdiff [n] + remove; deDE strings; TOC and tests/run.lua; tests/test_quest_check.lua (9 tests)
- Result: offline suite green; deployed (TOC change: game restart needed)
- Evidence: luajit tests/run.lua -> 730 passed, 0 failed; deploy.py -> ProfessionShare-Dev: 107 files, 10 written, 0 removed
- Next: user runs verify.md in-game checklist 1-5 after a game restart

## 2026-12-18 12:05 | DEVIATION | Two fixes outside the feature
- Did: Core/Game/Events.lua had QUEST_TURNED_IN defined twice (the attunement scan's handler replaced the Quests redraw): merged into one. tools/item-sources.lua: the usage comment named tools/questlines/out/items.sources.lua, a gitignored output missing on this machine, so the comment audit failed; reworded. tests/test_item_sources.lua pinned schema 12: now follows Store.SCHEMA
- Result: suite green
- Evidence: 730 passed, 0 failed
- Next: in-game checklist

## 2026-12-18 12:11 | VERIFY | Fake differences checked in game
- Did: user ran /psd fake qdiff, the red marks, the panel and /psd fake remove
- Result: user: "works as expected"; checklist 1-3 ticked, R4/R5 IN-GAME with made-up records. Real quest screens (checklist 4) and the script error check (5) are still open, so the status stays verifying
- Evidence: user message
- Next: release 2.14.0; afterwards open a real quest line quest at an NPC and check qseen (checklist 4)

## 2026-12-18 12:12 | NOTE | Released in 2.14.0
- Did: release commit 2059823, tag professionshare/v2.14.0 pushed, zip built and checked, CurseForge upload
- Result: CurseForge file 10406866 (in review)
- Evidence: build.py --check: reproducible, 107 files, sha256 563850a6dee094717bfcd4c1dfeba2e714386d94868f060ceec2ccb4dfd3af41
- Next: open a real quest line quest at an NPC, /reload, check qseen in ProfessionShare-Dev.lua (verify.md checklist 4), and watch for script errors (5)
