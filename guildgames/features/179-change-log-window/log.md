# 179 Change log window: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-18 16:14 | PLAN | Feature created
- Did: scaffolded `features/179-change-log-window/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-18 16:19 | BUILD | T1-T3 data, window, button
- Did: `Core/Data/ChangeLog.lua` (46 versions), `UI/ChangeLogWindow.lua`, `UI/Window.lua` bottom row (`creatures`,
  `changelog` rects, `UI.LayoutRect`, "?" button), TOCs, tests/run.lua, tests/test_change_log.lua, test_load numbers,
  deDE "Change log"
- Result: suite green; a wrong newest version makes test_change_log fail (checked by a temporary edit)
- Evidence: `luajit tests/run.lua` -> 776 passed, 0 failed; mutation run -> 773 passed, 3 failed
- Next: deploy, docs, release 1.15.0
