# 171 Challenge bunny hop run: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:37 | PLAN | Feature created
- Did: scaffolded `features/171-challenge-bunny-hop-run/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:40 | PLAN | Spec written
- Did: split out of 149 (C10); spec.md with the entry, requirements, design, tasks and review focus; verify.md rows
- Result: plan only, no code
- Evidence: spec.md
- Next: 149 probe P4 first, then 149 T1, then T1

## 2026-12-16 12:10 | DECISION | Kept as a fun run
- Did: user accepts that holding keys reaches a near-maximum score
- Result: spec.md updated; still plan only
- Evidence: user answer to the plan review (2026-12-16)
- Next: unchanged (see the previous entries)

## 2026-12-16 13:21 | DECISION | Built before probe P4
- Did: user asked for the next 4 features; built on a hook on `JumpOrAscendStart` without running the probe
  (validation at the end of the chain)
- Result: a missing or silent hook counts nothing; a failed P4 drops `rush_hop` before 149 T12
- Evidence: spec.md Decisions
- Next: T1-T4

## 2026-12-16 13:21 | BUILD | T1-T4 jump hook, jumps metric, tracker, entry rush_hop
- Did: `Api.HookJump` (Core/Game/Api.lua); metric `jumps`, `HOP_YARDS`, `session.sinceJump` fed by footDistance notes,
  cleared on run start and ResetWeek; entry `rush_hop` (run, `from = Challenges.UNSCHEDULED`) (Core/Data/Challenges.lua);
  `Tracker.OnJump` and the hook at login (Core/Game/ChallengeTracker.lua); deDE lines; tests in test_load,
  test_challenges, test_challenge_tracker
- Result: baseline 709 -> 711 passed
- Evidence: `luajit tests/run.lua` -> 711 passed, 0 failed
- Next: a way to try the run in game before its week

## 2026-12-16 13:21 | DEVIATION | Dev command add takes a run id
- Did: `/ggd ch add <runID>` makes the run this week's run and clears the week's used run (refused while a run is on)
  (UI/ChallengeDev.lua); test_challenge_dev updated; README dev line
- Result: the bunny hop can be tried in game before its week; spec.md Decisions updated
- Evidence: `luajit tests/run.lua` -> 711 passed, 0 failed
- Next: deploy, docs

## 2026-12-16 13:21 | VERIFY | Deployed
- Did: `python tools/pipeline/deploy.py guildgames`; verify.md filled; doc.md, CHANGELOG, README, INDEX
- Result: R2-R4, RF1, RF3 OFFLINE; R1 OFFLINE in code, the client hook waits for probe P4; RF2 waits for probe P4; text
  width in game
- Evidence: "GuildGames-Dev: 121 files, 6 written, 0 removed"; /reload is enough
- Next: in-game checks at the end of the chain (verify.md checklist), after probe P4; rotation lists and simulator shot
  with 149 T12
