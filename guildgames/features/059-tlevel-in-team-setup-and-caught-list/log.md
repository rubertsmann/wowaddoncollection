# 059 TLevel in team setup and caught list: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-11-29 13:33 | PLAN | Feature created
- Did: scaffolded `features/059-tlevel-in-team-setup-and-caught-list/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-11-29 13:36 | BUILD | T1-T3 TLevel in team roster and caught list
- Did: `Core/View/Model.lua` roster row `tlevel`; `UI/AzeCaughtPanel.lua` caught row `A<n> [icon]<TLevel>`; `UI/TeamDialog.lua` roster row `Lv<n> TLevel <n> stats` (ability dropped, FitText); assertion in `tests/test_nickname.lua`
- Result: spec, verify, doc filled; status verifying
- Evidence: `luajit tests/run.lua` -> 281 passed, 0 failed
- Next: user runs the two in-game checks in verify.md; then set done (and ask whether the fight cards should show the TLevel too)
