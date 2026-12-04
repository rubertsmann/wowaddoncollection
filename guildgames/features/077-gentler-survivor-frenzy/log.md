# 077 Gentler Survivor frenzy: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-05 00:22 | PLAN | Feature created
- Did: scaffolded `features/077-gentler-survivor-frenzy/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-05 00:26 | BUILD | T1-T4 gentler curves, tests, docs
- Did: `Core/Minigames/Survivor.lua` (Frenzy piecewise, FRENZY_GENTLE_FROM/GROWTH), `Core/Minigames/LaneRunner.lua` (Gap piecewise), `Core/Minigames/Runner.lua` (ACCELERATION 3); tests in test_survivor, test_lanerunner, test_runner; README, CHANGELOG, doc.md, verify.md
- Result: payouts' parts unchanged by exact values; bot simulation (old curve max 340 s) never reaches 6:00, so the end of long runs is pinned by the curve (x1000 at 20:00)
- Evidence: `luajit tests/run.lua` -> 306 passed, 0 failed (first run: FAIL "the gentle part is reached: the longest run lasted 342.9 s", the assertion was wrong for bots and was replaced)
- Next: deploy the dev build, user plays long runs (verify.md in-game checklist); commit on request
