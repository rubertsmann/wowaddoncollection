# 110 Several active companions: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 10:43 | PLAN | Feature created
- Did: scaffolded `features/110-several-active-companions/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 10:43 | PLAN | Spec written (plan only)
- Did: filled spec.md: R1-R13, design (activeIDs/shownID with `active`/`activeID` kept as a mirror, PetCircle factory, big-view carousel, guild `cs` additive 2.5), T1-T8, RF1-RF6
- Result: plan ready; the user asked for a plan only, no code
- Evidence: features/110-several-active-companions/spec.md
- Next: user answers the open questions in spec.md (active limit, trainings, default layout, shared shown page), then T1

## 2026-12-11 10:58 | DECISION | Open questions answered
- Did: user answers recorded in spec.md: at most 6 active; one training per companion (arena `trainings` per uid, migration from `training`, mirror for 1.5.x); carousel default; one shared shown companion
- Result: spec has no open questions; T3 grew to M
- Evidence: spec.md Decisions
- Next: wait for the user's go, then T1 (data model, tests first in tests/test_azecaught_multi.lua)

## 2026-12-11 11:12 | DECISION | Ten plan questions answered
- Did: recorded the user's answers: same decay speed, refuse at the limit, peak = highest level, no care-all, badge for a non-shown companion in need (R15), activation order (R14), each circle moved on its own (R16), guild sees only the highest-TLevel active companion (R11 rewritten: no `cs`, no protocol change), duel pick preselects the active ones (R9)
- Result: spec updated; protocol line now "unchanged"; T4 reworked
- Evidence: spec.md Decisions
- Next: wait for the user's go, then T1 (data model, tests first in tests/test_azecaught_multi.lua)
