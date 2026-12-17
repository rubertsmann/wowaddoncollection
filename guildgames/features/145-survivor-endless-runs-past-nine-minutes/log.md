# 145 Survivor endless runs past nine minutes: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:07 | PLAN | Feature created
- Did: scaffolded `features/145-survivor-endless-runs-past-nine-minutes/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:11 | PLAN | Spec filled
- Did: goal, requirements, design (code read: files and lines named in spec.md), tasks, review focus, checklist
- Result: plan ready; split from one request of 10 GuildGames topics into features 139-148
- Evidence: spec.md, evidence/live-board-2026-12-16.txt
- Next: user answers the Open questions in spec.md, then T1

## 2026-12-17 16:06 | DECISION | Open question taken as proposed
- Did: the user asked to keep building the chain (validation at the end); the open target question is answered with the
  proposal: a strong build lasts about 12-15 minutes, a weak one still ends by 6-8 minutes
- Result: R4 targets fixed; the user can change them at the end-of-chain review
- Evidence: spec.md Decisions
- Next: T1

## 2026-12-17 16:06 | TEST | T1 headless measurement (R1)
- Did: new console tool `tools/survivor_sim.lua` (not shipped: tools/ is not in pipeline.json `ship`). It plays endless
  runs on fixed seeds with three bot builds: full (the end build from the start: nova 4, cleave, lightning, starfall,
  smite, knives 5, every passive maxed), half (every item at half level), weak (bolt start, random card). DEVIATION:
  the spec put the script under tests/; tools/ is where the other console tools live.
- Result: H1 confirmed and dominant. The full and half builds end at 9:15-9:54 (the live wall: 8:26-12:12, own 9:41).
  From minute 7 more than 120 monsters are alive (peak 421); in minutes 9 and 10 every point of tower damage comes from
  monsters past the draw pool (the player sees none of the attackers). Weak bot: 0:25-1:00, one 5:31.
  A first strong bot that picked damage weapons died at about 1:00 to 5:30; nova and cleave (slow, knockback) are what
  carries a run to the wall.
- Evidence: `luajit tools/survivor_sim.lua 8 1`:
  full build, 8 runs: mean 9:34, median 9:33; ends: 9:15 9:26 9:31 9:33 9:34 9:38 9:38 9:54
  minute 7: alive 116.9, past pool 6.1, contact damage 0.0
  minute 8: alive 189.2, past pool 69.2, contact damage 305.7, from past pool 273.2
  minute 9: alive 271.5, past pool 151.5, contact damage 3783.2, from past pool 3783.2
  minute 10: alive 346.0, past pool 226.0, contact damage 9559.7, from past pool 9559.7
  half build, 8 runs: mean 9:36, median 9:34 (same curve); weak build, 8 runs: mean 1:18, median 0:41
- Next: T2 alive cap and backlog in Core/Minigames/Survivor.lua, tests/test_survivor_cap.lua

## 2026-12-17 16:13 | BUILD | T2 alive cap and backlog, T3 draw pool from the cap
- Did: `Core/Minigames/Survivor.lua`: `MAXIMUM_ENEMIES` 120 and `MAXIMUM_BACKLOG` 1000; `step` counts due spawns into
  `run.backlog` and spawns while fewer than the cap are alive (unchanged random draws under the cap); `run.maxAlive`.
  `UI/SurvivorArena.lua`: the enemy pool is `Survivor.MAXIMUM_ENEMIES` (`SurvivorArena.MAXIMUM_DRAWN_ENEMIES`).
  New `tests/test_survivor_cap.lua` (cap, backlog drain after a bomb, capped counter, seed replay) and a games-ui test
  (120 alive -> 120 drawn).
- Result: cap alone moves the wall from 9:34 to 10:03 mean (full build); from minute 8 tower damage comes only from
  drawn monsters. The wall is now the health curve: past about 7:00 nothing dies.
- Evidence: sim `full build, 8 runs: mean 10:03, median 10:10; ends: 9:40 ... 10:21`, `most alive at once: 120`
- Next: T4 retune

## 2026-12-17 16:13 | BUILD | T4 retune after 6:00
- Did: tried the gentle frenzy at 1.25 (old), 1.18, 1.12, 1.1, 1.08, 1.05, 1.0 with the sim (full, half, and a build
  without nova/cleave). Chose `FRENZY_GENTLE_GROWTH = 1.05`; nothing before 6:00 changed. `tests/test_survivor.lua`
  frenzy values updated (7:00, 10:00), the 20:00 bound is now health > 1000x and damage > 100x (the real end is pinned
  by the full-build runs in test_survivor_cap).
- Result: full 12:21-13:34 (target 12-15), half 12:28-14:10, without slow/knockback 5:26-5:37 (ends by 6-8, unchanged).
  1.0 gave 15:34-17:49, 1.1 gave 11:02-13:11.
- Evidence: `luajit tools/survivor_sim.lua 10 1`: `full build, 10 runs: mean 12:55, median 12:56; ends: 12:21 12:25
  12:42 12:50 12:56 12:57 12:58 13:02 13:24 13:34`; mutation 1.25 -> test_survivor_cap 1 FAIL; no cap check -> 3 FAIL;
  draw pool 100 -> test_games_ui 1 FAIL; all restored
- Next: T5

## 2026-12-17 16:13 | BUILD | T5 run-end fields, docs; suite and deploy
- Did: run-end debug line adds `maxAlive`, `backlog` (`UI/SurvivorArena.lua` finish). README Survivor paragraph,
  CHANGELOG (balance note with the board remark), spec.md (status, tasks, design, decisions), INDEX verifying.
- Result: suite green, deployed (no TOC change: /reload is enough)
- Evidence: `luajit tests/run.lua` -> `745 passed, 0 failed`; `GuildGames-Dev: 121 files, 3 written, 0 removed`
- Next: see VERIFY

## 2026-12-17 16:13 | VERIFY | Offline rows filled
- Did: verify.md: R1-R4, RF1, RF2 OFFLINE; R5 and RF3 READ-ONLY; RF4 NOT-VERIFIED (in-game frame rate)
- Result: three in-game items left for the end-of-chain QA
- Evidence: verify.md
- Next: see DOC

## 2026-12-17 16:13 | DOC | doc.md written
- Did: doc.md (what, how, measurements table, limits, changelog line)
- Result: status verifying
- Evidence: doc.md, CHANGELOG.md Unreleased
- Next: in-game checklist (verify.md) at the end of the chain, then done; next feature 161 (build order 145 -> 161 -> 138)
