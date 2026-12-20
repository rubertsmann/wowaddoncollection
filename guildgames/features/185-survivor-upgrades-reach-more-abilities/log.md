# 185 Survivor upgrades reach more abilities: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-19 23:26 | PLAN | Feature created
- Did: scaffolded `features/185-survivor-upgrades-reach-more-abilities/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-19 23:26 | BUILD | T1-T2 volley, reach and haste on more abilities
- Did: Core/Minigames/Survivor.lua (RANGED/HASTENED lists, thorns in AREAS, volley count for every ranged weapon, DefenseStats barrier/thorns ring/revengeThreshold), UI/SurvivorArena.lua + Locales/deDE.lua texts, tests in test_survivor.lua and test_survivor_abilities.lua, README, CHANGELOG.
- Result: all offline checks green.
- Evidence: `luajit tests/run.lua` -> `780 passed, 0 failed`
- Next: deploy, user checks in game, then commit together with 183 when confirmed.

## 2026-12-19 23:28 | VERIFY | deployed for the in-game check
- Did: `python tools/pipeline/deploy.py guildgames`
- Result: deployed; /reload is enough (no TOC change). The copy also holds the other session's uncommitted 184 work.
- Evidence: `GuildGames-Dev: 123 files, 11 written, 0 removed`
- Next: user checks the "Feel" row in verify.md in game, then commit with 183.

## 2026-12-20 01:50 | VERIFY | In-game play session (user)
- Did: user played Survivor in game with the deployed build (182 life paths and elements, 183 opening pick, 185 upgrade reach, frail early monsters)
- Result: user: "in general it works fine", a run lasted over 5 minutes; balance not judged yet ("still not sure about the balancing"). Single verify.md rows were not reported one by one
- Evidence: user report in chat, no screenshot
- Next: user decides whether the general pass closes the open verify.md rows (then status done) or names the balance points to tune
