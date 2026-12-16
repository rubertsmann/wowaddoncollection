# 137 Request icon in the recipe detail panel: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 08:44 | PLAN | Feature created
- Did: scaffolded `features/137-request-icon-in-the-recipe-detail-panel/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 08:52 | PLAN | spec written (split 133-137 from one UI request)
- Did: filled spec.md (goal, requirements, design, tasks, review focus, checklist); one user request split into
  133 side flaps, 134 change log, 135 profession buttons footer, 136 filter bar, 137 request icon
- Result: status planned; build order 133 -> 134 -> 135 -> 136 -> 137, stop after each for the user's QA run
- Evidence: spec.md
- Next: wait for the user's go / answers to the open questions in spec.md, then T1

## 2026-12-16 09:26 | BUILD | T1 layout from the right edge, T2 icon button
- Did: `Core/View/Model.lua` RequestRowLayout: icons (22 px) from the panel's right edge, note box takes the rest
  (222 / 166 px); `tests/test_buy_list.lua` request row test extended (icon size, edge margin, note width, request
  next to the buy icons); `UI/Window.lua` requestButton is a crate icon button (highlight, motion scripts while
  disabled, tooltip with quantity and reason, greyed when nobody knows the recipe), placed by refreshDetail;
  `Locales/deDE.lua` one tooltip line
- Result: suite green; deployed
- Evidence: `luajit tests/run.lua` -> 661 passed, 0 failed; deploy -> "ProfessionShare-Dev: 94 files, 4 written, 0 removed"
- Next: T3 docs

## 2026-12-16 09:28 | DOC | T3 docs, status verifying
- Did: spec (R1/R4 wording, design, decisions: crate icon, sharing does not disable), verify.md rows and 4-step
  checklist, doc.md, README, CHANGELOG, docs/status.md, INDEX (verifying)
- Result: build complete; in-game rows open
- Evidence: verify.md
- Next: user runs the verify.md in-game checklist (and 133-136's); after that the 133-137 chain is ready for a release
  when the user asks

## 2026-12-16 09:33 | DONE | User sign-off, released in 2.11.0
- Did: status done in spec.md and INDEX.md; sign-off note in verify.md
- Result: the user confirmed 133-137 in game ("looks good and better") and asked for the release
- Evidence: user message 2026-12-16; release commit and tag professionshare/v2.11.0
- Next: none; follow-ups go in a new feature or bug
