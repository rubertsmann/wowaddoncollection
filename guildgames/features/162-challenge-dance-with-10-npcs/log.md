# 162 Challenge dance with 10 NPCs: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:37 | PLAN | Feature created
- Did: scaffolded `features/162-challenge-dance-with-10-npcs/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:40 | PLAN | Spec written
- Did: split out of 149 (C1); spec.md with the entry, requirements, design, tasks and review focus; verify.md rows
- Result: plan only, no code
- Evidence: spec.md
- Next: 149 T1 (start week on pool entries), then T1

## 2026-12-16 12:05 | BUILD | T1-T3 dance metric, tracker, entry
- Did: `Core/Data/Challenges.lua`: `METRICS.dance`, `Challenges.EMOTE_SETS` (kiss -> kissed, dance -> danced) as the one
  rule for new week, `Week` repair, `cleanWeek`, `ResetWeek`, `scopeStep` (`step.newEmote`) and `nextValue`; entry
  `dance10` appended to WEEKLY with `from = Challenges.UNSCHEDULED`. `Core/Game/ChallengeTracker.lua`: `OnEmote` maps
  KISS/DANCE to their metric. deDE text, CHANGELOG "Unreleased", README challenge paragraph and `/ggd ch emote` line.
  Tests: test_challenges (dance count + pay, reload/repair, cap, book list), test_challenge_tracker (DANCE)
- Result: suite green; kiss tests unchanged and green; rotation unchanged (entry unscheduled)
- Evidence: `luajit tests/run.lua` -> 691 passed, 0 failed (baseline 687); deploy -> GuildGames-Dev: 121 files, 4 written
- Next: T4 in-game (verify.md checklist) at the end of the chain; release Monday with 149 T12

## 2026-12-16 12:05 | DEVIATION | German text
- Did: deDE uses the kiss task's words ("NPCs", "tippe /dance") instead of "NSCs" / "/tanzen"
- Result: spec.md entry and Decisions updated
- Evidence: Locales/deDE.lua
- Next: as above

## 2026-12-16 12:57 | NOTE | NPC set table renamed
- Did: `Challenges.EMOTE_SETS` is now `Challenges.NPC_SETS` (170 adds `duelWins = "duelled"`); `step.newEmote` is
  `step.newInSet`; spec.md and doc.md follow
- Result: no behaviour change for kiss and dance
- Evidence: `luajit tests/run.lua` -> 702 passed, 0 failed
- Next: unchanged (in game at the end of the chain)
