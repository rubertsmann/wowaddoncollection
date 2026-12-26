# 204 Test commands for every open check: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-26 19:11 | PLAN | Feature created
- Did: scaffolded `features/204-test-commands-for-every-open-check/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-26 19:12 | BUILD | T1 to T4: list, commands, corrected checks
- Did: tools/test_commands.txt and .py, UI/TestChecks.lua, UI/TestList.lua, docs/test-commands.md, three tests in tests/test_load.lua. Reworded open checks that no longer fit the game in 059, 066, 071, 078, 098, 113, 118, 122, 123, 126, 127, 128, 140, 141, 142, 150, 195, 199, 200.
- Result: every open check has a command.
- Evidence: python tools/test_commands.py (0 problems); the suite result follows in the next entry
- Next: whole suite, deploy, game restart, then /ggd tests

## 2026-12-26 19:20 | TEST | whole suite and deploy
- Did: whole suite on a copy, then python tools/pipeline/deploy.py guildgames.
- Result: green; the one failure was the stale GuildGames-Dev.toc, which the deploy cleared.
- Evidence: 984 passed, 1 failed; Survivor balance 1 passed, 0 failed; after the deploy test_load 42 passed, 0 failed; "GuildGames-Dev: 140 files, 28 written"; test_commands.py --check: 327 checks, 81 groups, 0 problems
- Next: restart the game (new files), then /ggd next until every check has a result
