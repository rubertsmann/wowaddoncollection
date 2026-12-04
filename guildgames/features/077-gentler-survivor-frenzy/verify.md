# 077 Gentler Survivor frenzy: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.

Baseline before work: `luajit tests/run.lua` -> 304 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 306 passed, 0 failed

| ID | Requirement / Review Focus | How verified | Level | Evidence | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Survivor gentle after 6:00, runs end | test_survivor "survivor frenzy: steep until the payout caps at 6:00, gentle after; ..." (Frenzy 4:00/5:00/6:00/7:00/10:00, 600 bot runs end <= 30:00, x1000 at 20:00) | OFFLINE | 306 passed, 0 failed | pass | 2026-12-05 |
| R2 | Survivor Dash gap | test_lanerunner "lanes: the row gap shrinks as before up to the longest staked distance, slowly after" | OFFLINE | 306 passed, 0 failed | pass | 2026-12-05 |
| R3 | Companion Dash ramp halved | test_runner "runner: the speed rises to its cap over two minutes"; "a careful player survives 1500 m" still reaches the cap | OFFLINE | 306 passed, 0 failed | pass | 2026-12-05 |
| R4 | staked parts unchanged | exact values up to 6:00 and 2000 m in the tests above; GAP_STAKED_METERS = longest target | OFFLINE | 306 passed, 0 failed | pass | 2026-12-05 |
| RF1 | odds shift by accident | = R4 | OFFLINE | | pass | 2026-12-05 |
| RF2 | Survivor endless build | = R1 (curve bound; bots never pass 6:00) | OFFLINE | | pass | 2026-12-05 |
| RF3 | Head Start formula | same constant in Runner.New | READ-ONLY | Core/Minigames/Runner.lua | | 2026-12-05 |
| RF4 | mixed versions on a board | accepted, release notes ask to update | READ-ONLY | | | 2026-12-05 |
| - | feel in game | long endless Survivor run past 6:00, Dash runs | NOT-VERIFIED | needs the user | | |

## In-game checklist (things only the user can do)
- [ ] Survivor endless past 6:00: the tower no longer collapses within seconds; the run still ends at some point.
- [ ] Survivor Dash past 2000 m and Companion Dash: speed-up feels gentler.

## Accepted gaps
- none
