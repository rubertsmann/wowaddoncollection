# 177 Quest places on the map and manual done tick: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-18 12:53 | PLAN | Feature created
- Did: scaffolded `features/177-quest-places-on-the-map-and-manual-done-tick/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-18 13:02 | PLAN | spec written from the agreed proposal
- Did: spec.md R1-R8, design, tasks, review focus, decisions (GuildGames map pin logic, name match, quest row pin,
  tick box per character)
- Result: user said "implement it"
- Evidence: spec.md
- Next: build T1-T5

## 2026-12-18 13:03 | BUILD | T1-T5 quest progress, pins, map, window
- Did: `Core/Data/QuestProgress.lua` (new), `Core/Data/Store.lua` (schema 14, qdone), `Core/View/QuestLineView.lua`
  (Pin, PickMap, QuestState, cells), `Core/Game/Api.lua` (MapForArea, ShowOnMap), `UI/QuestLineWindow.lua` (tick box,
  map buttons), `UI/Window.lua` (Quests tab redraws on QUESTS_CHANGED), deDE strings, TOC, tests/run.lua,
  `tests/test_quest_progress.lua` (7 tests), `tests/test_load.lua` (window smoke check; stub NumLines = 0)
- Result: offline green
- Evidence: `luajit tests/run.lua` -> 737 passed, 0 failed
- Next: docs, deploy

## 2026-12-18 13:03 | DEVIATION | manual tick shown orange, no hand icon
- Did: a tick set by hand is coloured orange (box and tick) with the tooltip lines, instead of a separate hand marker
- Result: spec R5 and Decisions updated
- Evidence: spec.md
- Next: deploy

## 2026-12-18 13:03 | DOC | doc.md, README, CHANGELOG (Unreleased), INDEX
- Did: doc.md written; README Quests paragraph; CHANGELOG `## Unreleased`; INDEX row verifying
- Result: docs match the code
- Evidence: files above
- Next: deploy, in-game checklist

## 2026-12-18 13:03 | VERIFY | offline green, deployed
- Did: `python tools/pipeline/deploy.py professionshare` (dev TOC regenerated with QuestProgress.lua)
- Result: offline rows OFFLINE; map, pin and tick look NOT-VERIFIED
- Evidence: `luajit tests/run.lua` -> 737 passed, 0 failed; deploy -> "ProfessionShare-Dev: 108 files, 2 written, 0 removed"
- Next: user: restart the game, verify.md in-game checklist 1-5

## 2026-12-18 13:11 | NOTE | released in 2.15.0
- Did: release b03c2fd, tag professionshare/v2.15.0 pushed; zip built and checked; CurseForge upload
- Result: shipped without an in-game check (user asked to release); verify.md checklist 1-5 still open
- Evidence: build --check "reproducible ... sha256 c0d490c6...7693"; CurseForge file id 10407729; tests 737 passed, 0 failed
- Next: user: restart the game, verify.md in-game checklist 1-5
