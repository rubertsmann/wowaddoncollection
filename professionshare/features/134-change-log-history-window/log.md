# 134 Change log history window: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 08:44 | PLAN | Feature created
- Did: scaffolded `features/134-change-log-history-window/` from the templates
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

## 2026-12-16 09:00 | NOTE | 133 in-game check still open
- Did: user said "continue with the next implementation" without a 133 QA result
- Result: 133 stays verifying; 134 built on top of it
- Evidence: chat
- Next: T1

## 2026-12-16 09:00 | BUILD | T1-T5 data, rows, window, flap, release step
- Did: `Core/Data/ChangeLog.lua` (50 entries 2.10.0..0.1.0, 1-4 lines each, + `ChangeLog.Rows`); `UI/ChangeLogWindow.lua`;
  `UI/Window.lua` SIDE_ACTIONS + `changelog` book flap; both TOCs and `tests/run.lua`; deDE "Change log" + tooltip line;
  `tests/test_change_log.lua` (4 tests); `.claude/skills/release/SKILL.md` step 3; README, CHANGELOG (Unreleased),
  docs/status.md, verify.md, doc.md
- Result: built. DEVIATION (spec updated): `Rows` lives in the data file instead of a Core/View module; the window uses
  `MailPanel.CreateScrollArea` instead of the main window's list helper; no extra Close button (the frame's X)
- Evidence: `luajit tests/run.lua` -> 654 passed, 0 failed
- Next: in-game check

## 2026-12-16 09:00 | VERIFY | deployed for the in-game check
- Did: `python tools/pipeline/deploy.py professionshare`
- Result: "ProfessionShare-Dev: 94 files, 6 written, 0 removed"; new files, game restart needed
- Evidence: deploy output
- Next: user runs the verify.md in-game checklist (and 133's); then build 135 (profession buttons below the table)

## 2026-12-16 09:33 | DONE | User sign-off, released in 2.11.0
- Did: status done in spec.md and INDEX.md; sign-off note in verify.md
- Result: the user confirmed 133-137 in game ("looks good and better") and asked for the release
- Evidence: user message 2026-12-16; release commit and tag professionshare/v2.11.0
- Next: none; follow-ups go in a new feature or bug
