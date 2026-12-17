# 166 Challenge swim 500 yards: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:37 | PLAN | Feature created
- Did: scaffolded `features/166-challenge-swim-500-yards/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:40 | PLAN | Spec written
- Did: split out of 149 (C5); spec.md with the entry, requirements, design, tasks and review focus; verify.md rows
- Result: plan only, no code
- Evidence: spec.md
- Next: 149 T1 (start week on pool entries), then T1

## 2026-12-16 12:57 | BUILD | T1-T2 swimming flag, swim sampler, entry
- Did: `Api.MovementState` returns `swimming` (`Core/Game/Api.lua`); metric `swimDistance` with its own carry and entry
  `swim500` (`from = Challenges.UNSCHEDULED`) in `Core/Data/Challenges.lua`; second sampler `Tracker.swim` in
  `Tracker.Sample` (`Core/Game/ChallengeTracker.lua`); deDE; tests in test_load (swimming flag), test_challenges (1),
  test_challenge_tracker (1); CHANGELOG, README, doc.md
- Result: suite green; no week changes (unscheduled)
- Evidence: `luajit tests/run.lua` -> 702 passed, 0 failed (baseline 697, with 170 and 172)
- Next: deploy

## 2026-12-16 12:57 | VERIFY | Deployed
- Did: `python tools/pipeline/deploy.py guildgames` (166, 170 and 172 together)
- Result: in the dev copy; `/reload` is enough (no TOC change)
- Evidence: "GuildGames-Dev: 121 files, 5 written, 0 removed"
- Next: T3 rest (rotation lists, simulator shot) with 149 T12; T4 in game at the end of the chain (RF2 water walking)
