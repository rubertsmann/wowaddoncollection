# 146 Survivor Dash obstacles drawn in time: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:07 | PLAN | Feature created
- Did: scaffolded `features/146-survivor-dash-obstacles-drawn-in-time/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:11 | PLAN | Spec filled
- Did: goal, requirements, design (code read: files and lines named in spec.md), tasks, review focus, checklist
- Result: plan ready; split from one request of 10 GuildGames topics into features 139-148
- Evidence: spec.md
- Next: T1 once the user has seen the plan

## 2026-12-17 22:07 | BUILD | T1-T3 counters, prefetch band, pool warm-up, pool 48
- Did: `UI/ModelView.lua` SceneWarm/scene.Warm (a scene's own actor drawn?); `UI/LaneRunnerView.lua` drawProps puts
  pieces up to VISIBLE_DEPTH + 40 m with alpha 0 until every piece in view is drawn (texture stand-in until then;
  also fixes a car/gatepost missing when the pool was empty), warmPool for free scenes, stats + journal at run end,
  PROP_SCENES 36 -> 48; `UI/DevProbe.lua` `/ggd lane stats`; offline test in tests/test_games_ui.lua
- Result: scripted runs at top speed (4.8 m cars): with 36 scenes peak 24-36 (cap reached); with 48 peak 35, late 0,
  pool empty 0. First try had late 2 at a run's start (rows already in view): fixed by warmPool
- Evidence: `luajit tests/run.lua` -> 770 passed, 0 failed; `lane prefetch: peak 35 scenes`
- Next: T4 docs, deploy, in-game checks

## 2026-12-17 22:07 | DOC | T4 CHANGELOG, doc.md, verify.md; status verifying
- Did: CHANGELOG Unreleased line, doc.md, verify.md rows, INDEX + spec status verifying
- Result: R2-R4, RF1, RF3 OFFLINE; R1, R5 and the hidden-scene load need the client
- Evidence: verify.md
- Next: deploy, then the in-game checklist in verify.md (`/ggd lane stats` after a run past 1000 m)

## 2026-12-17 22:09 | BLOCKED | in-game checks
- Did: `python tools/pipeline/deploy.py guildgames` -> GuildGames-Dev: 121 files, 3 written, 0 removed (no TOC change)
- Result: deployed; `/reload` is enough
- Evidence: deploy output
- Next: user runs the in-game checklist in verify.md and pastes `/ggd lane stats`; then R1/R5/H-hidden rows

## 2026-12-17 22:31 | VERIFY | first in-game run; pool 48 -> 64
- Did: read the run-end journal line from SavedVariables (GuildGames-Dev.lua); the same file reports the tram car's
  box 18.4 x 11.4 x 17.4 (fitted 3.4 m, not the 4.8 m the test assumed); test switched to that box, pool raised to 64
- Result: in game (478 m): late 0, lateFrames 0, poolEmpty 0, peak 32 of 48, prefetched 8 -> R1, H-hidden IN-GAME.
  Offline with the real box at top speed: peak 47 (48 would be at its limit) -> PROP_SCENES 64
- Evidence: `a run's obstacle models :: late=0 lateFrames=0 meters=478 peak=32 poolEmpty=0 prefetched=8 scenes=48`;
  `luajit tests/run.lua` -> 770 passed, 0 failed, `lane prefetch: peak 47 scenes`
- Next: redeployed; a longer run (past 1000 m) with `/ggd lane stats`, and the R5 frame-rate look
