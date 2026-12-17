# 139 Challenge Start buttons follow the run state: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:07 | PLAN | Feature created
- Did: scaffolded `features/139-challenge-start-buttons-follow-the-run-state/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:11 | PLAN | Spec filled
- Did: goal, requirements, design (code read: files and lines named in spec.md), tasks, review focus, checklist
- Result: plan ready; split from one request of 10 GuildGames topics into features 139-148
- Evidence: spec.md
- Next: T1 once the user has seen the plan

## 2026-12-16 13:40 | BUILD | T1-T3 start states, view, circle Stop
- Did: `Core/View/Model.lua` Model.ChallengeStartState + CircleStartState; `UI/ChallengesView.lua` View.StartState, View.CircleState, applyButton (SetText keeps the layout size, tooltip on both buttons), CHALLENGE_COUNTDOWN listener, View.UpdateTicker (1 s, only during a run while visible), panel OnShow/OnHide hooks, circle button Start/Stop; `Locales/deDE.lua` 4 strings; tests/test_challenge_start_state.lua (8), 4 tests in tests/test_challenges_ui.lua
- Result: every state from the run's facts; order running > done > grouped > countdown > circle > ready
- Evidence: `luajit tests/run.lua` -> 727 passed, 0 failed (baseline 715)
- Next: deploy, docs

## 2026-12-16 13:46 | VERIFY | Offline rows filled, deployed
- Did: verify.md rows R1-R6, RF1-RF5 OFFLINE; `python tools/pipeline/deploy.py guildgames`
- Result: GuildGames-Dev: 121 files, 4 written, 0 removed; `/reload` is enough (no TOC change)
- Evidence: deploy output above; suite 727 passed
- Next: T4 docs

## 2026-12-16 13:48 | DOC | README, CHANGELOG, doc.md
- Did: README (active run button states, circle row Stop), CHANGELOG Unreleased line, doc.md, spec.md design notes + decisions, INDEX verifying
- Result: status verifying
- Evidence: files above
- Next: in-game checklist in verify.md at the end of the feature chain (user QA run), then done

## 2026-12-16 13:52 | BUILD | Tooltips hooked, not set
- Did: `UI/ChallengesView.lua`: both buttons' tooltip handlers via HookScript (SetScript replaced the flat button's hover paint)
- Result: hover highlight kept, reason tooltip added
- Evidence: `luajit tests/run.lua` -> 727 passed, 0 failed; deploy: GuildGames-Dev: 121 files, 2 written, 0 removed
- Next: in-game checklist in verify.md at the end of the feature chain (user QA run), then done
