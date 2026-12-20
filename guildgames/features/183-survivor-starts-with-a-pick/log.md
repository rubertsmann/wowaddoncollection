# 183 Survivor starts with a pick: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-19 23:11 | PLAN | Feature created
- Did: scaffolded `features/183-survivor-starts-with-a-pick/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-19 23:12 | BUILD | T1-T3 done
- Did: Core/Minigames/Survivor.lua (empty start, first offer, attack guarantee), UI/SurvivorArena.lua (cards at start, first-pick title), Locales/deDE.lua, tests (boltRun helper in test_survivor/_abilities/_cap, start test, UI test), tests/survivor_bots.lua comment, tools/survivor_sim.lua, README.md, CHANGELOG.md
- Result: all tasks ticked
- Evidence: `luajit tests/run.lua` -> 778 passed, 0 failed
- Next: deploy and in-game checklist in verify.md

## 2026-12-19 23:14 | VERIFY | Deployed for the in-game check
- Did: `python tools/pipeline/deploy.py guildgames`
- Result: GuildGames-Dev: 123 files, 4 written, 0 removed; /reload is enough
- Evidence: deploy output
- Next: user runs the in-game checklist in verify.md, then commit

## 2026-12-20 01:50 | VERIFY | In-game play session (user)
- Did: user played Survivor in game with the deployed build (182 life paths and elements, 183 opening pick, 185 upgrade reach, frail early monsters)
- Result: user: "in general it works fine", a run lasted over 5 minutes; balance not judged yet ("still not sure about the balancing"). Single verify.md rows were not reported one by one
- Evidence: user report in chat, no screenshot
- Next: user decides whether the general pass closes the open verify.md rows (then status done) or names the balance points to tune
