# 130 Hearts history: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-15 07:53 | PLAN | Feature created
- Did: scaffolded `features/130-hearts-history/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-15 07:56 | PLAN | Planned, waits for 128
- Did: filled spec.md (goal, requirements, design outline, tasks)
- Result: status planned; split from 128 by the user
- Evidence: spec.md
- Next: start after the in-game QA of 128 (one feature at a time)

## 2026-12-15 09:15 | BUILD | T1-T4 ledger, rows, window, clicks
- Did: Core/Minigames/AzeCaught.lua (bookHearts in changeHearts, CleanHeartLedger, HeartLedger, sanitizeCompanion keeps hl); Core/View/Model.lua (HeartReasonText, HeartHistory); UI/HeartHistory.lua (new, TOC after PetView); UI/AzeCaughtPanel.lua (heart button); UI/PetView.lua (OnMouseUp + tooltip line); deDE; README; CHANGELOG; tests/test_heart_history.lua (5), test_load smoke
- Result: the layout test failed at 13 rows (list into the bottom note): 12 rows; then green
- Evidence: `680 passed, 1 failed` (test_heart_history:143 "the list and the note fit the window"), after the fix `luajit tests/run.lua` -> `681 passed, 0 failed`
- Next: in-game check

## 2026-12-15 09:20 | VERIFY | Deployed for the in-game check
- Did: `python tools/pipeline/deploy.py guildgames`
- Result: `GuildGames-Dev: 121 files, 1 written, 0 removed` (the TOC change was deployed at 09:1x: restart the game)
- Evidence: deploy output
- Next: user runs the in-game checklists of 128, 129 (from Wednesday) and 130

## 2026-12-15 10:20 | DEVIATION | Title without words, no bottom note
- Did: user: remove "Herzen von" from the title and the "last 50" note at the bottom. UI/HeartHistory.lua: title = name + hearts count (the heart icon says "hearts"); note removed; both locale keys removed; layout test now checks the list alone
- Result: green; deployed
- Evidence: `luajit tests/run.lua` -> `685 passed, 0 failed`
- Next: /reload, check the window

## 2026-12-15 10:15 | NOTE | Released in GuildGames 1.13.0
- Did: release commit c8107ab, tag guildgames/v1.13.0 pushed, dist zip built (reproducible), CurseForge file 10322455
- Result: user confirmed the in-game look and use of the Items tab before the release; the remaining in-game rows stay open
- Evidence: `luajit tests/run.lua` -> `686 passed, 0 failed`
- Next: in-game checks of verify.md on the live build, then status done
