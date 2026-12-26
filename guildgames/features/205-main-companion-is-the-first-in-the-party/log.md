# 205 Main companion is the first in the party: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-26 21:25 | PLAN | Feature created
- Did: scaffolded `features/205-main-companion-is-the-first-in-the-party/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-26 21:45 | BUILD | T1 to T4, released with 1.23.0
- Did: `AzeCaught.Main()`, a new first one is shown, the three games use it, dot and tooltips, German, README, CHANGELOG, test commands
- Result: green; the version bump to 1.23.0 follows on the user's release request
- Evidence: 105 jobs, 997 passed, 0 failed; balance 1 passed, 0 failed; `test_commands.py`: 349 checks, 0 problems
- Next: user runs the in-game checklist (`/ggd testmain 1` to `5`)
