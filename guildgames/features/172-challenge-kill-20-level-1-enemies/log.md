# 172 Challenge kill 20 level 1 enemies: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:37 | PLAN | Feature created
- Did: scaffolded `features/172-challenge-kill-20-level-1-enemies/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:40 | PLAN | Spec written
- Did: split out of 149 (C11); spec.md with the entry, requirements, design, tasks and review focus; verify.md rows
- Result: plan only, no code
- Evidence: spec.md
- Next: 149 probe P5 first, then 149 T1, then T1

## 2026-12-16 12:10 | DECISION | Shorter name
- Did: task name shortened so it fits the 190 px name box: Text["Kill 20 level 1 enemies"]; Text["Back to the cradle: level 1 enemies that fought you."]
- Result: spec.md updated; still plan only
- Evidence: user answer to the plan review (2026-12-16)
- Next: unchanged (see the previous entries)

## 2026-12-16 12:10 | DECISION | No level minimum
- Did: user accepts that fresh characters can finish it; no level gate
- Result: spec.md updated; still plan only
- Evidence: user answer to the plan review (2026-12-16)
- Next: unchanged (see the previous entries)

## 2026-12-16 12:57 | DECISION | Built before probe P5
- Did: built on the existing kill path; the description "level 1 enemies that fought you" holds whatever P5 shows
- Result: R2/RF1/RF2 stay NOT-VERIFIED until the probe or the in-game check
- Evidence: user "continue with the next 3 features" (probe question still open)
- Next: T1

## 2026-12-16 12:57 | BUILD | T1 level filter, entry
- Did: kill filter `level` in `Challenges.Matches` and entry `lvl1kill20` (`from = Challenges.UNSCHEDULED`) in
  `Core/Data/Challenges.lua`; deDE; test in test_challenges (1); CHANGELOG, README, doc.md
- Result: suite green; no week changes (unscheduled)
- Evidence: `luajit tests/run.lua` -> 702 passed, 0 failed (baseline 697, with 166 and 170)
- Next: deploy

## 2026-12-16 12:57 | VERIFY | Deployed
- Did: `python tools/pipeline/deploy.py guildgames` (166, 170 and 172 together)
- Result: in the dev copy; `/reload` is enough (no TOC change)
- Evidence: "GuildGames-Dev: 121 files, 5 written, 0 removed"
- Next: T2 rest (rotation lists, simulator shot) with 149 T12; T3 in game at the end of the chain (critter, one-hit kill)
