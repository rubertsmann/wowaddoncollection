# 193 Survivor shared effect building blocks: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> <N passed, 0 failed>
Result after work:    `luajit tests/run.lua` -> 880 passed, 0 failed (2026-12-21 18:54)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R-status | status rules strongest / replace / refresh / stack, undying clears | test_survivor_blocks | OFFLINE | survivor_blocks 10 passed, 0 failed | pass | 2026-12-21 |
| R-areas | circle, segment, lying 8, band; a pulse ticks at once, then at its rate for any step | test_survivor_blocks | OFFLINE | same run | pass | 2026-12-21 |
| R-chain | walk order, fanout, depth, cap, edge, shared seen | test_survivor_blocks | OFFLINE | same run | pass | 2026-12-21 |
| R-target | fixed order, ties by id | test_survivor_blocks | OFFLINE | same run | pass | 2026-12-21 |
| R-units | ids, count, clear, ids never reused | test_survivor_blocks | OFFLINE | same run | pass | 2026-12-21 |
| R-motion | toward, wall, vortex, gradient, guards, steadiness | test_survivor_motion | OFFLINE | survivor_motion 19 passed, 0 failed | pass | 2026-12-21 |
| R-same | the plain game does not move | goldens: first difference at sample 39 (first path menu) | OFFLINE | survivor_golden re-recorded from level 9 | pass | 2026-12-21 |
| RF-spawn | a follow-up hit never counts a kill toward a spawn | test_survivor_paths "kills by a volcano's fireballs, an imp's blast or a hole's core ..." and "shadow void: the core hits 4 times ..." | OFFLINE | survivor_paths 38 passed, 0 failed | pass | 2026-12-26 |
| R-web | Play tab draws the block shapes | Chrome, local copy | READ-ONLY | Claude saw the Zero disc, no console errors | pass | 2026-12-21 |

## In-game checklist (things only the user can do)
- [ ] Covered by feature 189 verify.md P1-P10 (the blocks have no cue of their own).

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
