# 196 Duel rounds by speed: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-26 08:48 | PLAN | Feature created
- Did: scaffolded `features/196-duel-rounds-by-speed/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-26 08:50 | PLAN | tempo checked, spec written
- Did: read Duel, DuelSession, DuelRemote; measured the worth of speed with bot fights.
- Result: speed only decides turn 1; moves have no speed. spec.md written, no code changed.
- Evidence: speed x1.01 and x2.00: 58.9% (1v1), 52.1% (3v3) of 1500 fights each
- Next: the user answers the open questions, after the in-game check of 195.

## 2026-12-26 15:10 | PLAN | Secret rounds confirmed; DLvl and explanations added
- Did: read engine, session, messages, bot, view model, DLvl callers and all duel texts. spec.md extended (13 requirements, 11 tasks in 3 stages, 7 review points, text table), verify.md rows filled. No code changed.
- Result: picks are locked by a hash, then opened; order switch, item, protection, moves by speed; DLvl = (2 attack + 2 defense + speed) / 5 as a start. Correction to the first plan: durations stay in own turns, since each companion has one turn a round.
- Evidence: planning only, no test result to report (a whole suite run was started as a baseline and had not finished)
- Next: the user answers the two open questions (weight of speed in the DLvl, 196 before 197 stage 2); then T1. Run the suite for the baseline first.

## 2026-12-26 16:58 | BUILD | T1 to T11: rounds, hidden choices, view, balance, level, texts
- Did: Duel, DuelSession, DuelRemote, DuelBot, DuelMoves, DuelAbilities, DuelBossMoves, DuelModel, DuelView, Arena.DuelLevel, new Core/Base/Sha256.lua and tests (test_duel_rounds, test_sha256); README, protocol 2.6, CHANGELOG, doc of 103, skills new-move and new-item.
- Result: all tasks built. Speed is worth 67% (first target 55 to 65%), logged as a deviation in spec.md. Two boss moves tuned: 11518 80% -> 70%, 14324 24% -> 42%.
- Evidence: 2000 bot fights per stat; boss moves 200 fights each
- Next: full suite, deploy, then the in-game checklist (game restart: new file)

## 2026-12-26 17:18 | BUILD | Bulwark weakened
- Did: Core/Minigames/DuelAbilities.lua: the Bulwark barrier absorbs 30% instead of 40% (text EN + DE).
- Result: tests/test_duel_balance.lua 4 passed, 0 failed (before: Lorgus Jett's Bulwark won 78%).
- Evidence: full suite before this change: 978 passed, 2 failed (Bulwark, stale GuildGames-Dev.toc).
- Next: full suite again, deploy, replace @@SUITE@@ in verify.md, then /ggd testrounds and the test command list.

## 2026-12-26 19:20 | TEST | whole suite and deploy
- Did: whole suite on a copy, then python tools/pipeline/deploy.py guildgames.
- Result: green; the one failure was the stale GuildGames-Dev.toc, which the deploy cleared.
- Evidence: 984 passed, 1 failed; Survivor balance 1 passed, 0 failed; after the deploy test_load 42 passed, 0 failed; "GuildGames-Dev: 140 files, 28 written"; test_commands.py --check: 327 checks, 81 groups, 0 problems
- Next: restart the game (new files), then /ggd next until every check has a result
