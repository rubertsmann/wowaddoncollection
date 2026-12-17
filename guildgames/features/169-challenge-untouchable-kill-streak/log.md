# 169 Challenge untouchable kill streak: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:37 | PLAN | Feature created
- Did: scaffolded `features/169-challenge-untouchable-kill-streak/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:40 | PLAN | Spec written
- Did: split out of 149 (C8); spec.md with the entry, requirements, design, tasks and review focus; verify.md rows
- Result: plan only, no code
- Evidence: spec.md
- Next: 149 probe P3 first, then 149 T1, then T1

## 2026-12-16 11:55 | DEVIATION | Review: streak inside the kill step
- Did: the streak is counted in the `kills` step of `scopeStep` instead of a second `Note("streak")` per kill
- Result: spec.md corrected; still plan only
- Evidence: plan review of 149 and 162-172 (2026-12-16)
- Next: unchanged (see the previous entry)

## 2026-12-16 12:10 | DECISION | Shorter name
- Did: task name shortened so it fits the 190 px name box: name = Text["Longest kill streak"]
- Result: spec.md updated; still plan only
- Evidence: user answer to the plan review (2026-12-16)
- Next: unchanged (see the previous entries)

## 2026-12-16 13:17 | DECISION | Built before probe P3
- Did: user asked for the next 4 features; built on `PLAYER_DEAD` without running the probe (validation at the end of
  the chain)
- Result: a failed P3 changes the doc (feign death) or drops `untouch` before 149 T12
- Evidence: spec.md Decisions
- Next: T1-T3

## 2026-12-16 13:17 | BUILD | T1-T3 streak metric, death and group hooks, entry untouch
- Did: metric `streak`, `week.streakNow` raised in the week's `kills` step, sanitized on load, cleared by ResetWeek;
  `Challenges.EndStreak`; entry `untouch` (best-of, `from = Challenges.UNSCHEDULED`) (Core/Data/Challenges.lua);
  `PLAYER_DEAD` -> `Tracker.OnDeath`, `OnGroupChanged` ends the streak (Core/Game/ChallengeTracker.lua); deDE lines;
  tests in test_challenges (2) and test_challenge_tracker (1)
- Result: baseline 706 -> 709 passed
- Evidence: `luajit tests/run.lua` -> 709 passed, 0 failed
- Next: deploy, docs

## 2026-12-16 13:17 | VERIFY | Deployed
- Did: `python tools/pipeline/deploy.py guildgames`; verify.md filled; doc.md, CHANGELOG, README, INDEX
- Result: R1, R3, RF1, RF2, RF4 OFFLINE; R2 OFFLINE in code, the client event waits for probe P3; R4 and RF3 wait for
  probe P3; text width in game
- Evidence: "GuildGames-Dev: 121 files, 4 written, 0 removed"; /reload is enough
- Next: in-game checks at the end of the chain (verify.md checklist), after probe P3; rotation lists and simulator shot
  with 149 T12
