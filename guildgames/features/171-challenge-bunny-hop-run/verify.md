# 171 Challenge bunny hop run: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 709 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 711 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | A jump (a hook on `JumpOrAscendStart`) counts +1 during my running run when I am on foot a | test_challenges "a bunny hop counts a jump after 3 yards on foot, only during its run"; test_challenge_tracker "a jump during a bunny hop run counts after 3 yards on foot" (hook -> OnJump -> run score); that the hook fires: 149 probe P4 | OFFLINE (client hook NOT-VERIFIED) | 711 passed, 0 failed | pass; P4 open | 2026-12-16 |
| R2 | Jumping in place, while mounted, while swimming or outside a run counts nothing. | test_challenges (in place, not on foot, grouped, before and after the run: no count); tracker test (not on foot) | OFFLINE | 711 passed, 0 failed | pass | 2026-12-16 |
| R3 | The yards between jumps come from the foot sampler (same rules) | test_challenges (yards from footDistance notes, fractions add up, the first jump of a run needs its own 3 yards); tracker test (yards from the 0.5 s sampler) | OFFLINE | 711 passed, 0 failed | pass | 2026-12-16 |
| R4 | The run pays the run podium (`RUN_REWARDS`) like the other runs. | "pools are valid" (three podium rewards); "best-of and run podiums paid once after the week ended" (any run entry) | OFFLINE | 711 passed, 0 failed | pass | 2026-12-16 |
| R5 | entry appended with a start week, pools valid, text fits | "pools are valid", test_store_and_locale; text width in game | OFFLINE (width NOT-VERIFIED) | 711 passed, 0 failed | pass; width open | 2026-12-16 |
| RF1 | holding space on the spot | test_challenges (two jumps in place after a counted one: no change) | OFFLINE | 711 passed, 0 failed | pass | 2026-12-16 |
| RF2 | the hook does not fire on this client (protected jump) | test_load (missing function or refused hook -> false, no error); the client answer: 149 probe P4 | NOT-VERIFIED |  | open | 2026-12-16 |
| RF3 | running and jumping every 2 yards | test_challenges (2 yards, then 1 more: every second jump counts) | OFFLINE | 711 passed, 0 failed | pass | 2026-12-16 |

## In-game checklist (things only the user can do)
- [ ] `/ggd ch add rush_hop`, `/ggd ch run short 60`, start the run on the panel: hops while running forward count,
  jumps in place do not, jumps while mounted do not.
- [ ] The run row shows name and score without "..." (EN and DE).
- [ ] Start Bunny hop, run and jump: the score rises. Jump in place: no change.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
