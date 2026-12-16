# 135 Profession buttons below the recipe table: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 08:44 | PLAN | Feature created
- Did: scaffolded `features/135-profession-buttons-below-the-recipe-table/` from the templates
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

## 2026-12-16 09:09 | BUILD | T1-T4 footer with light, profession buttons and hint
- Did: `Core/View/RecipeTable.lua` FOOTER, PROFESSION_ICONS 20 px, TabBottomInset, FooterLayout, FilterBarLayout
  without icons; `UI/Window.lua` footer frame, professionSlot + UI.LayoutFooter, buttons re-anchored, hint "<- CLICK
  HERE" right of the buttons, tabs end TabBottomInset() above the bottom, builds button to the footer's right end;
  `UI/SyncStatusButton.lua` Attach(parent), SetShown re-lays the footer, tooltip above; deDE strings; new
  `tests/test_recipe_footer.lua`, filter bar test updated; README, CHANGELOG, docs/status.md, doc.md
- Result: built as planned
- Evidence: `luajit tests/run.lua` -> 656 passed, 0 failed
- Next: deploy and in-game check

## 2026-12-16 09:09 | DEVIATION | footer across the whole window
- Did: the footer spans every tab (tabs end 22 px higher) rather than a Recipes-only row; Attach(parent) leaves
  placement to the window; the maintainer builds button moved from the bottom-left corner to the footer's right end
- Result: spec.md Design and Decisions updated
- Evidence: spec.md
- Next: in-game check

## 2026-12-16 09:09 | VERIFY | deployed to the dev copy
- Did: `python tools/pipeline/deploy.py professionshare`
- Result: ProfessionShare-Dev: 94 files, 6 written, 0 removed (no TOC change in 135)
- Evidence: deploy output
- Next: user runs the verify.md in-game checklist (and 133's, 134's); then build 136 (filter bar: search first,
  profession multiselect)

## 2026-12-16 09:33 | DONE | User sign-off, released in 2.11.0
- Did: status done in spec.md and INDEX.md; sign-off note in verify.md
- Result: the user confirmed 133-137 in game ("looks good and better") and asked for the release
- Evidence: user message 2026-12-16; release commit and tag professionshare/v2.11.0
- Next: none; follow-ups go in a new feature or bug
