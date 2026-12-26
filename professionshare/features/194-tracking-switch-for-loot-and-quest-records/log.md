# 194 Tracking switch for loot and quest records: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-25 06:19 | PLAN | Feature created
- Did: scaffolded `features/194-tracking-switch-for-loot-and-quest-records/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-25 06:22 | BUILD | T1-T4 switch, gates, option, docs
- Did: Privacy.Tracking/Tracks, gates in Drops, Events and Sync, option section and hints, German texts, tests/test_tracking_switch.lua, docs
- Result: everything of `lootp`, `qitems` and `qseen` is off unless the option is on; no protocol or schema change
- Evidence: all test files in 8 parallel parts: 770 passed, 0 failed (before: 762)
- Next: deploy the dev copy, then the in-game checklist in verify.md (user)
