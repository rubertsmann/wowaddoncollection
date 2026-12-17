# 164 Challenge giant slayer: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:37 | PLAN | Feature created
- Did: scaffolded `features/164-challenge-giant-slayer/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:40 | PLAN | Spec written
- Did: split out of 149 (C3); spec.md with the entry, requirements, design, tasks and review focus; verify.md rows
- Result: plan only, no code
- Evidence: spec.md
- Next: 149 T1 (start week on pool entries), then T1

## 2026-12-16 11:55 | DEVIATION | Review: level side table
- Did: level/hidden go into a side table `Catcher.foughtLevel` instead of changing the value shape of `Catcher.fought`
- Result: spec.md corrected; still plan only
- Evidence: plan review of 149 and 162-172 (2026-12-16)
- Next: unchanged (see the previous entry)

## 2026-12-16 12:10 | DECISION | Shorter name
- Did: task name shortened so it fits the 190 px name box: Text["Giant slayer: 5 kills"]
- Result: spec.md updated; still plan only
- Evidence: user answer to the plan review (2026-12-16)
- Next: unchanged (see the previous entries)

## 2026-12-16 12:40 | BUILD | T1-T3 level details, levelAbove filter, entry
- Did: `Catcher.foughtLevel` side table and `ENEMY_KILLED` level/hidden arguments (`Core/Game/Catcher.lua`); `OnKill`
  level/hidden/myLevel details (`Core/Game/ChallengeTracker.lua`); `levelAbove` in `Challenges.Matches` and entry
  `upkill5` (`from = Challenges.UNSCHEDULED`) in `Core/Data/Challenges.lua`; deDE; tests in `tests/test_challenges.lua`
  and `tests/test_challenge_tracker.lua`; CHANGELOG, README, doc.md
- Result: suite green; no week changes (unscheduled)
- Evidence: `luajit tests/run.lua` -> 694 passed, 0 failed (baseline 692)
- Next: T4 rest (rotation lists, simulator shot) with 149 T12; T5 in game at the end of the chain

## 2026-12-16 12:53 | VERIFY | Deployed
- Did: `python tools/pipeline/deploy.py guildgames` (163, 164 and 165 together)
- Result: in the dev copy; `/reload` is enough (no TOC change)
- Evidence: "GuildGames-Dev: 121 files, 5 written, 0 removed"
- Next: in-game check at the end of the chain; rotation lists and simulator shot with 149 T12
