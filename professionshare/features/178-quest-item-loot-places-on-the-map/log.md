# 178 Quest item loot places on the map: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-18 14:21 | PLAN | Feature created
- Did: scaffolded `features/178-quest-item-loot-places-on-the-map/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-18 14:22 | PLAN | spec written
- Did: spec.md: R1-R5, RF1-RF5, design (quest items ride in the observed drops record), tasks T1-T4
- Result: no protocol or schema change needed; the place keys are already normalized
- Evidence: spec.md
- Next: T1-T2 pure logic with tests

## 2026-12-18 14:24 | BUILD | T1-T4 built, tests, deploy
- Did: `Core/Data/ItemSources.lua` (Counted, PlacePin, LatestPin, drop line pins), `Core/Game/Drops.lua` (Counted),
  `Core/View/QuestLineView.lua` (item `lootPin`, `map` cell, details end before it), `Core/View/ItemInfoView.lua`
  (`map` cell), `UI/QuestLineWindow.lua` (item row map button; NewMapButton/FillMapButton shared, tooltip time),
  `UI/ItemInfoWindow.lua` (row map buttons), `Locales/deDE.lua` (4 strings), `tests/test_quest_item_places.lua` (new),
  `tests/test_item_info_view.lua` (map cell in the order), README, CHANGELOG Unreleased, doc.md, verify.md
- Result: all green; deployed (no TOC change, /reload is enough)
- Evidence: `luajit tests/run.lua` -> 741 passed, 0 failed; deploy: ProfessionShare-Dev: 108 files, 7 written, 0 removed
- Next: user runs verify.md in-game checklist 1-4 after /reload

## 2026-12-18 14:32 | NOTE | released in 2.16.0
- Did: release commit fee0888, tag professionshare/v2.16.0 pushed, zip built, CurseForge upload
- Result: ProfessionShare-2.16.0.zip (108 files, sha256 3660a967...39a0, reproducible); CurseForge file 10410005
- Evidence: `luajit tests/run.lua` -> 741 passed, 0 failed
- Next: user runs verify.md in-game checklist 1-4 (game restart for the TOC version)
