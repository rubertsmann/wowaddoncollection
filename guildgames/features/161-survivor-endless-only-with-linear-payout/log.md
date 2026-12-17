# 161 Survivor endless only with linear payout: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:35 | PLAN | Feature created
- Did: scaffolded `features/161-survivor-endless-only-with-linear-payout/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:40 | PLAN | Spec filled
- Did: read `Core/Minigames/Survivor.lua` (targets, endless curve, pending, frenzy), `Core/Data/Games.lua:154-227` (play validation), `UI/SurvivorArena.lua` (target dropdown, hint, stake range); filled spec.md (R1-R8, T1-T4, RF1-RF5)
- Result: plan ready: 105% at 1:00 + 5% per minute to 150% at 10:00, run continues; stake lost before 1:00 so the record validation and protocol stay as they are; FRENZY_GENTLE_FROM must be decoupled from the payout cap
- Evidence: spec.md; `Games.lua:227` rejects partial losses
- Next: user answers Q1 (top percent at 10:00) or accepts 150%; build after feature 145

## 2026-12-17 21:30 | BUILD | T1-T4 curve, no targets, UI, docs
- Did: `Core/Minigames/Survivor.lua` (PercentAt + PAYOUT_* constants, MAXIMUM_PERCENT 150 at 10:00, TARGETS/ENDLESS/Target removed, NewRun/Begin without target, pending pct per whole percent, milestone per minute + capped, FRENZY_GENTLE_FROM = 360 literal); `UI/SurvivorArena.lua` (dropdown removed, stake/start/result moved up 28 px, live percent next to the timer, capped effect, one-line hint); `Locales/deDE.lua` (5 target strings out, hint in); tests test_survivor, test_games_ui, test_daily_cap, test_item_batch, test_wallet, test_survivor_cap; tools/survivor_sim.lua; README, CHANGELOG, doc.md
- Result: built with feature 138 as one block (user: "next big block of feature as one"); Q1 at its default 150%
- Evidence: `luajit tests/run.lua` -> 769 passed, 0 failed
- Next: deploy, then the user runs the verify.md in-game checklist

## 2026-12-17 21:32 | BLOCKED | Deployed, in-game check needs the user
- Did: `python tools/pipeline/deploy.py guildgames`
- Result: dev copy updated, no TOC change (/reload is enough)
- Evidence: "GuildGames-Dev: 121 files, 4 written, 0 removed"
- Next: user runs the verify.md in-game checklist
