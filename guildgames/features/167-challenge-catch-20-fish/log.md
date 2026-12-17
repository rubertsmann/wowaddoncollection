# 167 Challenge catch 20 fish: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:37 | PLAN | Feature created
- Did: scaffolded `features/167-challenge-catch-20-fish/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:40 | PLAN | Spec written
- Did: split out of 149 (C6); spec.md with the entry, requirements, design, tasks and review focus; verify.md rows
- Result: plan only, no code
- Evidence: spec.md
- Next: 149 probe P1 first, then 149 T1, then T1

## 2026-12-16 13:04 | DECISION | Built before probe P1
- Did: built on the assumed `IsFishingLoot()`; a missing or secret answer counts nothing
- Result: RF1 and the client answer in R1 stay NOT-VERIFIED until the probe; a failed P1 drops the task before T12
- Evidence: user "continue with the next task" (validation at the end of the chain)
- Next: T1

## 2026-12-16 13:04 | BUILD | T1-T4 fishing read, metric, loot handler, entry
- Did: `Api.IsFishingLoot` (Core/Game/Api.lua); metric `fish` with `FISH_GAP` and `session.lastFish` (cleared with the
  run and the week reset) and entry `fish20` (`from = Challenges.UNSCHEDULED`) in Core/Data/Challenges.lua;
  `LOOT_OPENED` -> `Tracker.OnLoot` (Core/Game/ChallengeTracker.lua); deDE; tests in test_challenges (1),
  test_challenge_tracker (1), test_load (fishing read checks); CHANGELOG, README, doc.md
- Result: suite green; no week changes (unscheduled)
- Evidence: `luajit tests/run.lua` -> 704 passed, 0 failed (baseline 702)
- Next: deploy

## 2026-12-16 13:04 | VERIFY | Deployed
- Did: `python tools/pipeline/deploy.py guildgames`
- Result: in the dev copy; `/reload` is enough (no TOC change)
- Evidence: "GuildGames-Dev: 121 files, 5 written, 0 removed"
- Next: T4 rest (rotation lists, simulator shot) with 149 T12; probe P1 and T5 in game at the end of the chain
