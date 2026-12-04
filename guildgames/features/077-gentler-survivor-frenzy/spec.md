# 077 Gentler Survivor frenzy (and gentler late Dash runs): spec

- Status: verifying
- Created: 2026-12-05
- Target version: 1.2.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Long runs in Survivor, Survivor Dash and Companion Dash get harder much more slowly, so the guild boards (longest run
per game) separate good players instead of everyone hitting the same wall; AzeCoin payouts stay as they are.

## Requirements
- R1: Survivor: difficulty is unchanged up to 6:00 (the endless payout stops rising there: 130%); after 6:00 the frenzy
  grows x1.25 per minute instead of x2.5. Every run still ends (seeded simulation: every run finishes).
- R2: Survivor Dash: the course is unchanged up to 2000 m (the longest staked distance); after that the row gap shrinks
  from 20 m to 14 m over 2000..10000 m (was: 14 m already at 4000 m).
- R3: Companion Dash (no stake): the speed rises half as fast (top speed after 2:00 instead of 1:00).
- R4: The staked parts keep their odds: Survivor fixed targets (<= 3:00) and endless up to 6:00, Survivor Dash up to
  2000 m behave exactly as before (same numbers from the simulation functions).

## Non-goals
- No change to payouts, targets, daily limits or the boards themselves.
- No change to Survivor Dash speed (it is nearly at its cap by 2000 m already).

## Design
- `Core/Minigames/Survivor.lua`: `FRENZY_GENTLE_FROM` (= the minute the endless payout caps, from the payout constants),
  `FRENZY_GENTLE_GROWTH = 1.25`; `Survivor.Frenzy` multiplies the steep part up to that time and the gentle part after.
- `Core/Minigames/LaneRunner.lua`: `Gap(z)` piecewise: 26 -> 20 over 0..2000 m (same line as before), 20 -> 14 over
  2000..10000 m. Constants `GAP_START, GAP_STAKED, GAP_END`, `GAP_STAKED_METERS, GAP_END_METERS`.
- `Core/Minigames/Runner.lua`: `ACCELERATION` 6 -> 3.
- Data / message shape: none. Protocol and schema unchanged.

## Tasks
- [x] T1 (S): Survivor frenzy piecewise. Verify: test_survivor "survivor frenzy: ..." (values + every run ends).
- [x] T2 (S): Survivor Dash gap piecewise. Verify: test_lanerunner gap values at 0/2000/6000/10000/20000 m.
- [x] T3 (S): Companion Dash acceleration. Verify: test_runner (cap still reached by 1500 m; speed at 60 s).
- [ ] T4 (S): README, CHANGELOG, doc.md; deploy dev build. Verify: read; in-game by the user.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a staked run's odds shift by accident (frenzy before 6:00, gap before 2000 m) -> pinned by exact values in T1/T2 tests.
2. RF2: Survivor becomes endless (a build that never dies) -> T1 simulation, every run finishes under a time bound.
3. RF3: Head Start item (Companion Dash) uses the acceleration in its start-time formula -> still consistent (same constant).
4. RF4: mixed versions on one board for a while (old clients have the steeper curve) -> accepted, release notes ask everyone to update.

## Cross-cutting checklist (answer every line; "n/a" with a reason is fine)
- [x] Protocol: unchanged (each client simulates its own run; boards carry only the result).
- [x] Stored data: unchanged.
- [x] Trust model: n/a (board values are already bounded: seconds <= a day, meters <= 1 000 000).
- [x] Localization: no new text.
- [x] Load order: n/a.
- [x] Packaging: n/a.
- [x] Tests: test_survivor, test_lanerunner, test_runner.
- [x] Docs: README (Survivor frenzy line), CHANGELOG, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-05: user: "it shouldnt raise so heavy - as we now have the feature to compare ..." (the guild boards), then "same for the other games dash and surfer".
- 2026-12-05: keep everything that decides money unchanged (Survivor <= 6:00, Survivor Dash <= 2000 m); soften only the
  part where only the board counts. Companion Dash has no stake, so its whole ramp is halved.
- 2026-12-05: bot simulation (three fixed card strategies) is a floor, not a real player: real runs reached 7:07 and 7:30
  with the old curve while bots maxed at 5:40.

## Open questions
- Is x1.25 per minute after 6:00 the right feel? Tune after in-game runs (needs: user).
