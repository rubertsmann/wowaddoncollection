# 166 Challenge swim 500 yards: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 697 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 702 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | `Api.MovementState()` tells `swimming` (swimming, not mounted, not dead/ghost) next to `onFoot`; unreadable is no swimming | test_load "challenge reads (group, position, movement, npc id, guild chat) survive secrets and missing functions" (swimming, mounted in water, secret) | OFFLINE | 702 passed, 0 failed | pass | 2026-12-16 |
| R2 | Swim samples count with the foot sampler's rules, in their own carry | test_challenge_tracker "swimming counts its own yards; walking, a teleport and swimming in place do not"; test_challenges "swimming counts its own yards apart from walking; ..." | OFFLINE | 702 passed, 0 failed | pass | 2026-12-16 |
| R3 | Reaching 500 pays 30 AzeCoin once. | test_challenges "swimming counts its own yards apart from walking; 500 pay 30 AzeCoin and no book" | OFFLINE | 702 passed, 0 failed | pass | 2026-12-16 |
| R4 | entry appended with a start week, pools valid, text fits | "pools are valid", test_store_and_locale; text width in game | OFFLINE (width NOT-VERIFIED) | 702 passed, 0 failed | pass; width open | 2026-12-16 |
| RF1 | swimming in place against a wall | test_challenge_tracker "swimming counts its own yards; ..." (5 s in place: no yards) | OFFLINE | 702 passed, 0 failed | pass | 2026-12-16 |
| RF2 | water walking / levitating over water (not swimming) | `IsSwimming()` false there is assumed from the client; test_load covers the flag false -> no swimming | READ-ONLY | Api.MovementState | open (in game) | 2026-12-16 |
| RF3 | a teleport while swimming | test_challenge_tracker "swimming counts its own yards; ..." (40 yd jump dropped, loading screen) | OFFLINE | 702 passed, 0 failed | pass | 2026-12-16 |

## In-game checklist (things only the user can do)
- [ ] `/ggd ch add swim500`, swim about 50 yards: about 50/500. Walk on the shore: no change.
- [ ] Mounted in the water (a swimming mount or a ground mount): no change.
- [ ] Water walking or levitating over water, if a character can: no change (RF2).
- [ ] The task row shows name and progress without "..." (EN and DE).

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
