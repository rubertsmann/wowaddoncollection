# 161 Survivor endless only with linear payout: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 758 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 769 passed, 0 failed (with feature 138)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | no targets, no dropdown, saved target ignored | test_survivor "no fixed targets ..."; test_games_ui "a survivor run locks the selector ..." (survivorTarget = 2 saved) | OFFLINE | 769 passed, 0 failed | pass | 2026-12-17 |
| R2 | curve 105% at 1:00 .. 150% at 10:00, floored | test_survivor "no fixed targets; the payout rises linearly ..." (0:59, 1:00, 1:11, 1:12, 4:37, 10:00, 25:00) | OFFLINE | 769 passed | pass | 2026-12-17 |
| R3 | run goes on after 10:00 at 150% | test_survivor "survivor payout: never ends by time ..." (capped event once, no milestone after) | OFFLINE | 769 passed | pass | 2026-12-17 |
| R4 | cash out from 1:00, fallen tower pays reached | test_survivor "before 1:00 the stake is lost; a fallen tower still pays"; test_games_ui (cashout button) | OFFLINE | 769 passed | pass | 2026-12-17 |
| R5 | reload pays the percent reached; old marks booked | test_survivor "never ends by time, raises the pending percent per whole percent" (2:23 = 111%, pct 130, factor 64/4, 151 rejected) | OFFLINE | 769 passed | pass | 2026-12-17 |
| R6 | record and protocol unchanged | same test: 150% play passes Games.Sanitize; test_daily_cap, test_wallet unchanged bounds | OFFLINE | 769 passed | pass | 2026-12-17 |
| R7 | frenzy decoupled (360) | test_survivor "survivor frenzy: steep until 6:00 ..." | OFFLINE | 769 passed | pass | 2026-12-17 |
| R8 | HUD: live percent, minute/10:00 effects, hint, no overlap | test_games_ui (percent text, hint names 10:00); look in game | NOT-VERIFIED | needs the in-game checklist | open | |
| RF1 | payout cap moves the frenzy | R7 row | OFFLINE | 769 passed | pass | 2026-12-17 |
| RF2 | reload between two percents rounds up | 2:23 pays 111% | OFFLINE | 769 passed | pass | 2026-12-17 |
| RF3 | a 1.13 peer sees a 150% play | net 0.5 x stake within maximumWinFactor 1 (Sanitize in the test) | OFFLINE | 769 passed | pass | 2026-12-17 |
| RF4 | saved survivorTarget = 2 | test_games_ui sets it before Build; nothing errors | OFFLINE | 769 passed | pass | 2026-12-17 |
| RF5 | odds change told to players | CHANGELOG line names 3:00 x1.15 vs old x1.4 | READ-ONLY | CHANGELOG.md | written | 2026-12-17 |

## In-game checklist (things only the user can do)
- [ ] `/reload`, Games > Survivor: no target dropdown; the stake row and the Start button sit right under the arena
      without overlapping; the hint reads "x1.05 at 1:00, +5% a minute up to x1.5 at 10:00. Cash out any time."
- [ ] Start a run with a small stake: the timer shows "0:12" with a grey "x1.05" next to it; at 1:00 the percent turns gold, a ring and
      a burst play, the button becomes Cash out.
- [ ] At 1:12 it shows x1.06. Cash out: the banner shows the percent and the time, the win is paid.
- [ ] Start again, `/reload` after 1:30: at login the run is booked at the percent reached (Recent runs).

## Accepted gaps
- none yet
