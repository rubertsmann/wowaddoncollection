# 180 Games tab cleanups: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-19 22:04 | PLAN | Feature created
- Did: scaffolded `features/180-games-tab-cleanups/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-19 22:04 | PLAN | Spec filled
- Did: wrote spec.md (R1-R8, T1-T8, RF1-RF5) after reading UI/SurvivorArena.lua, UI/SlotMachine.lua, UI/GamesTab.lua, UI/LaneRunnerView.lua, UI/RunnerView.lua, Core/Data/Wallet.lua, Core/View/Model.lua
- Result: plan ready; 3 open questions (coin control, which daily limits go, percent in result)
- Evidence: spec.md
- Next: user answers Q1-Q3 or accepts the recommendations, then T1 (Wallet)

## 2026-12-19 22:30 | DECISION | Open questions answered by "implement"
- Did: took the recommended answers for Q1-Q3 (face icons pick + flip; limit lifted for coin + slots only; result shows paid AzeCoin). Added a give up to Companion Dash ("start stop" icon).
- Result: spec.md Decisions updated
- Evidence: user message "implement"
- Next: build

## 2026-12-19 22:30 | BUILD | T1-T8 done
- Did: Core/Data/Wallet.lua (cap only survivor/dash, HasCap, uncapped pays in full, RETIRED_CAPS), Core/View/Model.lua (limit lines, StakeWarning skips uncapped, 2-line BoardStatsLine), UI/SurvivorArena.lua (no percent, icon on stake line), UI/SlotMachine.lua (no Spin, knob glow + tooltip), UI/GamesTab.lua (face icons + coin click), UI/LaneRunnerView.lua + UI/RunnerView.lua (start/give up icon, 2-line stats), Locales/deDE.lua, tests (daily_cap, games_ui, load), README.md, CHANGELOG.md
- Result: all tasks ticked
- Evidence: `luajit tests/run.lua` -> 777 passed, 0 failed (baseline 776)
- Next: deploy + in-game checklist

## 2026-12-19 22:30 | VERIFY | Deployed for the in-game check
- Did: `python tools/pipeline/deploy.py guildgames`
- Result: GuildGames-Dev: 123 files, 10 written, 0 removed; /reload is enough (no TOC change)
- Evidence: deploy output
- Next: user runs the in-game checklist in verify.md; then mark rows IN-GAME and release as 1.16.0

## 2026-12-19 22:45 | DONE | In-game check confirmed
- Did: the user confirmed the in-game checklist ("cleanup commit confirm"); verify.md rows set to IN-GAME, status done
- Result: feature done, unreleased (ships with the next GuildGames release, 1.16.0)
- Evidence: user message in chat, 2026-12-19
- Next: release skill (version bump, ChangeLog.lua player line from doc.md, INDEX version + hash)
