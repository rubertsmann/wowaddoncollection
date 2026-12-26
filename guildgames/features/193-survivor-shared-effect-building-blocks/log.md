# 193 Survivor shared effect building blocks: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-21 15:14 | PLAN | Feature created
- Did: scaffolded `features/193-survivor-shared-effect-building-blocks/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-21 15:15 | PLAN | Shared building blocks for the planned 189 paths
- Did: read the eleven planned 189 designs side by side with rules.ts, motion.ts and types.ts; wrote spec.md (R1-R10, T1-T9, RF1-RF5, Q1-Q3)
- Result: plan only, no code. Blocks: status store, damage areas + pulse, chain walk, friendly units, targeting, motion additions, hit context, cue table
- Evidence: features/193-survivor-shared-effect-building-blocks/spec.md
- Next: user answers Q1-Q3; then T1 (hit context) with goldens unchanged

## 2026-12-21 15:25 | DECISION | Q1-Q3 answered
- Did: recorded the answers in spec.md Decisions; added the `iced` status row; motion reads `iced` for friction (no ice field); 189 T4 Iced rewritten to the per-monster status; 189 Decisions notes 193 comes first
- Result: no open questions; plan only, no code
- Evidence: features/193-survivor-shared-effect-building-blocks/spec.md, features/189-survivor-paths-for-ten-abilities/spec.md
- Next: when the user says build: T1 (hit context), goldens must stay unchanged

## 2026-12-21 15:33 | NOTE | checkpoint commit before the break
- Did: committed the 193 plan, the 189 plan updates and the unfinished Starfall paths (prickly, highlight) as they are; tagged guildgames/plan-193 and pushed
- Result: offline suite 859 passed, 5 failed (golden runs, recorded menus, 3 Starfall path tests); all from the unfinished Starfall work
- Evidence: luajit tests/run.lua
- Next: when the user says build: finish or revert Starfall, then 193 T1-T9 (stop after T9), then the 189 paths on top

## 2026-12-21 15:45 | DEVIATION | build starts; storage keeps today's field names
- Did: status in-progress (spec.md, INDEX.md). The user asked to build 193 and all planned 189 paths in one go and to leave the tests for the end
- Result: deviation from R1/R2/R6 storage: the modules keep the existing fields (`enemy.burn`/`burnDps`, `poison`, `star`, `mark`, `run.zones`, `run.imps`) and name them in the `Survivor.STATUSES` rows instead of moving them into `enemy.status` / `run.areas`; new units go to `run.units`. Why: no reader in play.ts, SurvivorArena.lua or the 40+ tests has to change, and the goldens stay byte-identical by construction. The API (Status.Apply/Get/Tick/Clear, Areas, Chain.Walk, Units, Target, Hit) is as planned
- Evidence: n/a (tests deferred by the user to the end of the build)
- Next: T1-T7 in the TS source, compile check with npm run build only

## 2026-12-21 18:57 | BUILD | T1-T9 shared blocks
- Did: survivor/src/rules/status.ts, areas.ts, chain.ts, target.ts, units.ts; motion.ts kinds toward, wall, vortex, gradient; every 189 path built on them
- Result: build and type check clean; all planned paths use the blocks
- Evidence: npx tsc --noEmit -p . (no output); npm run build -> wrote Core/Minigames/Survivor.lua
- Next: tests

## 2026-12-21 18:57 | DEVIATION | tests, storage, guards, steadiness
- Did: (1) block tests in one file, tests/test_survivor_blocks.lua, not one per module; (2) moveUnits stays in rules.ts; (3) a `guard` per force preset (enemy.guards[key], counted down in Motion.Tick, also on the vortex catch) so stun/iced/knockout/wind take the same monster again only after a few seconds; (4) Survivor.Blocks exposed for the offline tests; (5) steadiness: monsters spawned after STEADY_FROM 900 s take force, holds and walls scaled by 1/(1+(t-900)/240); (6) walls shrink with it (Fence uses enemy.steady)
- Result: spec updated; balance tests pass with crowd-control builds
- Evidence: test_survivor_motion 19 passed, 0 failed
- Next: full suite

## 2026-12-21 18:57 | TEST | full suite
- Did: tests/test_survivor_blocks.lua (10), new motion tests (guard, vortex catch, toward, steadiness); the pulse test checks the first tick at once, then the rate (a fresh pulse ticks at once, so 10 s hold 21 ticks at step 0.05)
- Result: green; not covered: a follow-up hit never counts a kill toward a spawn (no own test, verify.md RF-spawn)
- Evidence: luajit tests/run.lua -> 880 passed, 0 failed; npm test -> within tolerance, same menus (100 walks)
- Next: docs

## 2026-12-21 18:57 | DOC | blocks guide
- Did: docs/survivor-blocks.md (new), docs/survivor-motion.md (new kinds, guards, steadiness), verify.md rows, browser check of the Play tab (local copy, no console errors)
- Result: T8 done; status stays verifying until the user's in-game run (189 verify.md P1-P10)
- Evidence: survivor-skills.html OK: 31 abilities, 18 split paths, 27 menus checked
- Next: user in game with 189 verify.md P1-P10; add the RF-spawn test

## 2026-12-24 00:10 | NOTE | released in GuildGames 1.22.0
- Did: release on the user's request; status verifying
- Result: in-game checks still open
- Evidence: tag guildgames/v1.22.0
- Next: user runs 189 verify.md P1-P10 in game

## 2026-12-26 18:56 | TEST | spawns by follow-up kills
- Did: test in `tests/test_survivor_paths.lua`: a volcano's fireballs and an imp's blast kill, no new volcano or imp is counted or made
- Result: RF-spawn is OFFLINE now
- Evidence: test_survivor_paths: 38 passed, 0 failed
- Next: the user plays the paths (`/ggd testblocks`)
