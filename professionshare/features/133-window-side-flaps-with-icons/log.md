# 133 Window side flaps with icons: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 08:44 | PLAN | Feature created
- Did: scaffolded `features/133-window-side-flaps-with-icons/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 08:52 | PLAN | spec written (split 133-137 from one UI request)
- Did: filled spec.md (goal, requirements, design, tasks, review focus, checklist); one user request split into
  133 side flaps, 134 change log, 135 profession buttons footer, 136 filter bar, 137 request icon
- Result: status planned; build order 133 -> 134 -> 135 -> 136 -> 137, stop after each for the user's QA run
- Evidence: spec.md
- Next: wait for the user's go / answers to the open questions in spec.md, then T1

## 2026-12-16 09:05 | DECISION | user answered the open questions
- Did: recorded the answers in spec.md Decisions (profession buttons + hint confirmed, sync light bottom-left on every
  tab, change log English only from local CHANGELOG.md, icons as proposed, minimap hammer icon added to 133)
- Result: no open questions left
- Evidence: spec.md
- Next: build in order 133 -> 134 -> 135 -> 136 -> 137

## 2026-12-16 08:55 | BUILD | T1-T6 side flaps, Options gear, hammer minimap icon
- Did: `UI/SideTabs.lua` (new flap helper; both TOCs after `UI/SyncStatusButton.lua`), `UI/MailTabs.lua` ported onto it;
  `Core/View/RecipeTable.lua` SIDE_TABS + SideTabLayout; `UI/Window.lua` tab flaps with icons + tooltip lines,
  Options gear action flap, Orders badge, clamp insets, content top 58 -> 36, minimap DEFAULT_ICON INV_Hammer_20;
  deDE tooltip lines, "Orders ({n})" removed; `tests/test_side_tabs.lua` (3 tests)
- Result: built; content top is 36 not 30 (DEVIATION from the spec text, spec updated: the search hints above the
  filter bars need room below the title); Orders icon INV_Crate_01 (spec updated)
- Evidence: `luajit tests/run.lua` -> 650 passed, 0 failed
- Next: in-game check (verify.md checklist)

## 2026-12-16 08:55 | VERIFY | deployed for the in-game check
- Did: `python tools/pipeline/deploy.py professionshare`; README, CHANGELOG (Unreleased), docs/status.md, verify.md, doc.md
- Result: "ProfessionShare-Dev: 92 files, 6 written, 0 removed"; TOC changed, game restart needed
- Evidence: deploy output above
- Next: user runs the verify.md in-game checklist; then build 134 (change log window)

## 2026-12-16 09:33 | DONE | User sign-off, released in 2.11.0
- Did: status done in spec.md and INDEX.md; sign-off note in verify.md
- Result: the user confirmed 133-137 in game ("looks good and better") and asked for the release
- Evidence: user message 2026-12-16; release commit and tag professionshare/v2.11.0
- Next: none; follow-ups go in a new feature or bug
