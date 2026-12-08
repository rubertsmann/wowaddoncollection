# 088 Perfect circle weekly task: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 378 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 398 passed, 0 failed (also after the 25 yd minimum)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | pool entry, W50-W52 unchanged, W53 has circle | test_challenges rotation | OFFLINE | `challenges: rotation takes 4 weekly in series and wraps` (W53 = circle bugs20 beasts50 multikill) | pass | 2026-12-08 |
| R2 | start and refusals | tracker tests + in-game | OFFLINE | `tracker: a circle is refused outside its week, grouped, mounted, indoors and during the run`; in-game open | pass | 2026-12-08 |
| R3 | phase 1 not scored, indicator | test_circle + in-game | OFFLINE | `circle: phase 1 shows the distance and when the minimum is reached`; display look in-game open | pass | 2026-12-08 |
| R4 | scoring begins at first sideways step | test_circle | OFFLINE | `circle: the walk out to a big circle is not scored`, `a sideways step inside the minimum radius ...` | pass | 2026-12-08 |
| R5 | score formula | test_circle | OFFLINE | `circle: a perfect circle scores about 100%`, `an ellipse scores lower` | pass | 2026-12-08 |
| R6 | 360° and minimum radius | test_circle | OFFLINE | `circle: a half circle or back and forth is no circle`, `a loop smaller than the minimum radius`, `clockwise ...` | pass | 2026-12-08 |
| R7 | Stop and time limit | tracker tests + in-game | OFFLINE | `tracker: a circle attempt after its countdown scores ...` (Stop), `a circle ends by itself after its time` | pass | 2026-12-08 |
| R8 | aborts | test_circle + tracker tests | OFFLINE | `circle: aborts on another map ...`, `tracker: a group, a loading screen, a mount or a teleport aborts ...` | pass | 2026-12-08 |
| R9 | value encoding and tie-break | test_circle | OFFLINE | `circle: value encoding, decoding and the tie-break` | pass | 2026-12-08 |
| R10 | best only rises, published, ranked | test_challenges | OFFLINE | `challenges: a circle attempt keeps the best value only; grouped and readonly store nothing` | pass | 2026-12-08 |
| R11 | 0.1 s ticker only during an attempt | tracker tests | OFFLINE | `tracker: a circle attempt after its countdown scores ...` (one 0.1 s ticker, cancelled) | pass | 2026-12-08 |
| R12 | live display | challenges ui tests + sim + in-game | OFFLINE | `challenges ui: the circle display names ...`; sim [circle-row-and-display.webp](evidence/circle-row-and-display.webp), 0 Lua errors; in-game open | pass | 2026-12-08 |
| RF1 | standing still | test_circle | OFFLINE | `circle: standing still at the right distance changes nothing` | pass | 2026-12-08 |
| RF2 | walk-out not scored | test_circle | OFFLINE | `circle: the walk out to a big circle is not scored` | pass | 2026-12-08 |
| RF3 | arc / back-and-forth | test_circle | OFFLINE | `circle: a half circle or back and forth is no circle` | pass | 2026-12-08 |
| RF4 | aborts cancel the ticker | tracker tests | OFFLINE | `tracker: a group, a loading screen, a mount or a teleport aborts ...` (circle nil, nothing stored) | pass | 2026-12-08 |
| RF5 | keyboard circle vs mouse circle | in-game, then design | IN-GAME | user report 2026-12-08: small circles too easy; minimum raised to 25 yd, so the ~2.2 yd keyboard circle cannot score | pass | 2026-12-08 |
| T6 | in-game checklist below | user in game (dev copy, `/ggd ch circle`) | IN-GAME | user report 2026-12-08: "did that and looked good" (with the 2 yd minimum) | pass | 2026-12-08 |
| R6b | 25 yd minimum in game | walk out (display shows x / 25.0 yd), one loop -> score; a loop under 25 yd -> "no circle" | IN-GAME | user report 2026-12-08: "looks good" | pass | 2026-12-08 |

## In-game checklist (things only the user can do)
- [x] In a W53 week (or after `/ggd ch circle`), outdoors solo: Start circle, walk out past 2 yd (indicator green), circle once, Stop -> a score with radius.
- [x] Walk out to ~10 yd, circle with the mouse twice -> score shown, the walk-out did not lower it.
- [x] Keyboard circle: walk out ~2.2 yd, turn 90°, hold forward + turn for one loop -> note the score next to the mouse circle's (RF5).
- [x] Half circle then Stop -> "no circle".
- [x] Mount mid-attempt -> aborted, nothing stored.
- [x] Let the 60 s run out -> the attempt ends and scores.

- [x] With the 25 yd minimum: walk out to 25 yd (display green), one mouse loop -> a score; a smaller loop -> "no circle".

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
