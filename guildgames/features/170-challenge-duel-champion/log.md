# 170 Challenge duel champion: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:37 | PLAN | Feature created
- Did: scaffolded `features/170-challenge-duel-champion/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:40 | PLAN | Spec written
- Did: split out of 149 (C9); spec.md with the entry, requirements, design, tasks and review focus; verify.md rows
- Result: plan only, no code
- Evidence: spec.md
- Next: 149 T1 (start week on pool entries), then T1

## 2026-12-16 11:55 | DEVIATION | Review: dungeon duels solo only
- Did: R3 says dungeon boss duels count only when not grouped (the solo gate applies to every metric)
- Result: spec.md corrected; still plan only
- Evidence: plan review of 149 and 162-172 (2026-12-16)
- Next: unchanged (see the previous entry)

## 2026-12-16 12:10 | DECISION | Shorter name
- Did: task name shortened so it fits the 190 px name box: Text["Beat 10 NPCs in duels"]
- Result: spec.md updated; still plan only
- Evidence: user answer to the plan review (2026-12-16)
- Next: unchanged (see the previous entries)

## 2026-12-16 12:57 | BUILD | T1-T2 duelWins metric, duelled set, DUEL_CHANGED handler, entry
- Did: `Challenges.EMOTE_SETS` renamed `Challenges.NPC_SETS` with `duelWins = "duelled"` (`step.newInSet`), metric
  `duelWins` and entry `duels10` (`from = Challenges.UNSCHEDULED`) in `Core/Data/Challenges.lua`;
  `Tracker.OnDuelChanged` on `DUEL_CHANGED` (`Core/Game/ChallengeTracker.lua`); deDE; tests in test_challenges (1) and
  test_challenge_tracker (1); rarity table; CHANGELOG, README, doc.md; 162 spec/doc follow the rename
- Result: suite green; no week changes (unscheduled)
- Evidence: `luajit tests/run.lua` -> 702 passed, 0 failed (baseline 697, with 166 and 172)
- Next: deploy

## 2026-12-16 12:57 | VERIFY | Deployed
- Did: `python tools/pipeline/deploy.py guildgames` (166, 170 and 172 together)
- Result: in the dev copy; `/reload` is enough (no TOC change)
- Evidence: "GuildGames-Dev: 121 files, 5 written, 0 removed"
- Next: T3 rest (rotation lists, simulator shot) with 149 T12; T4 in game at the end of the chain (also a boss duel)
