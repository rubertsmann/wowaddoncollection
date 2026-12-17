# 168 Challenge close call kills: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:37 | PLAN | Feature created
- Did: scaffolded `features/168-challenge-close-call-kills/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:40 | PLAN | Spec written
- Did: split out of 149 (C7); spec.md with the entry, requirements, design, tasks and review focus; verify.md rows
- Result: plan only, no code
- Evidence: spec.md
- Next: 149 probe P2 first, then 149 T1, then T1

## 2026-12-16 12:10 | DECISION | Shorter name
- Did: task name shortened so it fits the 190 px name box: Text["Close call: 5 kills"]
- Result: spec.md updated; still plan only
- Evidence: user answer to the plan review (2026-12-16)
- Next: unchanged (see the previous entries)

## 2026-12-16 13:09 | DECISION | Built before probe P2
- Did: user asked to continue with the next task; built on `UnitHealth`/`UnitHealthMax` without running the probe
  (validation at the end of the chain)
- Result: a hidden health counts nothing; a failed P2 drops `closecall5` before 149 T12
- Evidence: spec.md Decisions
- Next: T1-T3

## 2026-12-16 13:09 | BUILD | T1-T3 health percent, lowHealth filter, entry closecall5
- Did: `Api.HealthPercent` (Core/Game/Api.lua); `healthPct` in `Tracker.OnKill` details (Core/Game/ChallengeTracker.lua);
  `filter.lowHealth` in `Challenges.Matches` and entry `closecall5` (50 AzeCoin, rare book, `from = Challenges.UNSCHEDULED`)
  (Core/Data/Challenges.lua); deDE lines; tests in test_challenges, test_challenge_tracker, test_load; rarity table
- Result: baseline 704 -> 706 passed
- Evidence: `luajit tests/run.lua` -> 706 passed, 0 failed
- Next: deploy, docs

## 2026-12-16 13:09 | VERIFY | Deployed
- Did: `python tools/pipeline/deploy.py guildgames`; verify.md filled; doc.md, CHANGELOG, README, INDEX
- Result: R1 (code), R2, R3, R4 (data), RF3 OFFLINE; RF1 READ-ONLY (accepted design); RF2 and the client answer wait for
  probe P2; text width in game
- Evidence: "GuildGames-Dev: 121 files, 5 written, 0 removed"; /reload is enough
- Next: in-game checks at the end of the chain (verify.md checklist), after probe P2; rotation lists and simulator shot
  with 149 T12
