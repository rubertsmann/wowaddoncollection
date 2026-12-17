# 161 Survivor endless only with linear payout: spec

- Status: verifying
- Created: 2026-12-16
- Target version: 1.14.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Every Survivor run is endless: no fixed time to bet on, the payout rises linearly with the time survived up to a cap at
10:00, and the run goes on after that (for the guild board) until the tower falls or the player cashes out.

## Background (code as it is today)
- `Core/Minigames/Survivor.lua`: four fixed targets (`TARGETS`: 1:00 105%, 1:30 110%, 2:00 120%, 3:00 140%) plus
  endless (`ENDLESS`, index 5): 105% at 1:00, +5% per whole minute, capped at 130% at 6:00 (`ENDLESS_MAXIMUM_PERCENT`).
- `Core/Data/Games.lua:227`: peers accept a survivor play only as a full loss (`n = -c`) or a win that nets
  `1 .. 1 x stake` (`maximumWinFactor = 1`, `minimumWinNet = 1`). A partial loss is rejected by every peer.
- `Survivor.FRENZY_GENTLE_FROM` is computed from `ENDLESS_MAXIMUM_PERCENT` (`Survivor.lua:385`): moving the payout cap
  would silently move the steep frenzy to 10:00 (x2.5 per minute until then: no one would reach it).
- `UI/SurvivorArena.lua`: target dropdown (`buildTargetDropdown`, `targetLabel`, `selectTarget`, saved setting
  `survivorTarget`), the hint line, the timer "0:42 / 1:30", the stake row's payout range callback.
- Live boards (feature 145 evidence): guild bests run from 0:52 to 12:12; long runs end between 8:26 and 12:12, so a
  10:00 cap is reachable for strong builds.

## Requirements
- R1: No fixed targets: `Survivor.TARGETS`, the target dropdown and the `survivorTarget` setting are gone; every run
  (staked or free) is endless. An old saved `survivorTarget` value is ignored.
- R2: Payout curve: before 1:00 the stake is lost; from 1:00 the payout is `105% + 5% x (t - 1:00) / 1:00`, floored to
  a whole percent (so 105% at 1:00, 110% at 2:00, ... 150% at 10:00), capped at `MAXIMUM_PERCENT = 150` from 10:00 on.
  The win net stays `Survivor.WinNet` (whole AzeCoin, at least 1).
- R3: The run continues after 10:00 with the payout frozen at 150%; the guild board still counts the seconds.
- R4: Cash out any time from 1:00 (the Give up button turns into Cash out, as in endless today); falling after 1:00
  pays the percent reached, as today.
- R5: A /reload or logout mid-run pays the percent already reached: the pending mark's `pct` is raised whenever the
  whole percent rises (not only per minute). Old pending marks (`pct` 105..130, or old `factor`) are still booked.
- R6: Record and protocol unchanged: a play is still a full loss or a win of 1 .. 0.5 x stake, so `Games.lua`
  validation, the money pool and the daily win limit need no change and old peers accept the new plays.
- R7: Difficulty is decoupled from the payout: `FRENZY_GENTLE_FROM` stays 6:00 (a constant, no longer derived from
  the payout cap) unless feature 145 retunes it; a test pins it.
- R8: HUD and texts: the timer shows the time only; a small live percent next to it (gold once 1:00 is reached); a
  ring + burst every whole minute until 10:00 (today's milestone effect) and one bigger effect at 10:00; the hint
  says the rule in one short line. No overlap (ui-rules), enUS + deDE.

## Non-goals
- No change to the stake limits, the daily win limit, the board rewards or Survivor Dash (it keeps its targets).
- No partial refunds before 1:00 (that would need a protocol bump: R6).
- Difficulty and the enemy cap belong to feature 145.

## Design
- `Core/Minigames/Survivor.lua` (changed): remove `TARGETS`/`ENDLESS_INDEX`/`Target`; `Survivor.Percent(time)` with
  `PAYOUT_FROM = 60`, `PAYOUT_FIRST = 105`, `PAYOUT_STEP = 5` (per minute), `MAXIMUM_PERCENT = 150`,
  `MAXIMUM_SECONDS = 600`; `NewRun`/`Begin` lose the target argument; `step` raises `reachedPercent` and the pending
  mark per whole percent and emits `milestone` per whole minute up to 10:00 plus `capped` at 10:00;
  `FRENZY_GENTLE_FROM = 360` as a literal.
- `UI/SurvivorArena.lua` (changed): drop the dropdown and its menu; layout moves the stake row up (overlap test);
  timer + live percent; stake row payout range callback returns 105..150.
- `Locales/enUS.lua`, `Locales/deDE.lua`: drop the target strings, add the new hint and labels.
- `tests/test_survivor.lua` (changed): curve values, reload booking, old pending marks, run past 10:00.
- Data shape: no stored change (`survivorPending.pct` keeps its shape, upper bound 130 -> 150). Message shape: none.

## Tasks
- [x] T1 (S): payout curve + constants, `FRENZY_GENTLE_FROM` pinned. Verify: test curve at 0:59, 1:00, 1:11, 1:12,
  5:30, 10:00, 25:00; frenzy unchanged.
- [x] T2 (M): remove targets from `NewRun`/`Begin`/`Settle`/`ResolvePending`; pending pct per whole percent.
  Verify: tests reload at 4:37 pays 122%, old marks (pct 130, factor 8) still booked, before 1:00 lost.
- [x] T3 (M): UI: no dropdown, timer + live percent, minute and 10:00 effects, hint line, stake row range.
  Verify: test_load overlap test; in-game by the user.
- [x] T4 (S): README (Survivor section), CHANGELOG, doc.md; deploy. Verify: read; in-game run to 1:00 and cash out.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: the payout cap moves the frenzy (derived constant) -> R7 test pins 360. Pinned by: T1
2. RF2: a reload between two whole percents pays a percent the player never reached (rounding up) -> floor, test at
   1:11 (105%) and 1:12 (106%). Pinned by: T1/T2
3. RF3: a peer still on 1.13.x sees a 150% play -> net 0.5 x stake <= maximumWinFactor 1, accepted. Pinned by: T2
   (Sanitize test with a 150% entry).
4. RF4: a saved `survivorTarget = 2` or a challenge/journal line that names a target -> ignored, nothing errors.
   Pinned by: T2/T3.
5. RF5: odds: a player who bet 3:00 at 140% now gets 115% at 3:00 -> written in CHANGELOG and the release notes.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (R6): same play shape and bounds.
- [x] Stored data: no schema change; `survivorPending.pct` bound widened; `ui.survivorTarget` left unread.
- [x] Trust model: unchanged; peers validate plays as before.
- [x] Localization: target strings removed (5 deDE keys), one hint line added in deDE (enUS = key).
- [x] Load order: n/a, no new files.
- [x] Packaging: n/a.
- [x] UI layout: dropdown removed, stake row -208, start -234, result -278 (each 28 px up); live percent right of the timer.
- [x] 3D models: n/a.
- [x] Tests: test_survivor (RF1-RF4), test_games_ui (no dropdown, saved target ignored, live percent).
- [x] Docs: README, CHANGELOG, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-16: user (while planning feature 138): "remove the 'ill last bet' completely and make every run technically
  endless and give rewards linearly with a upper limit of 10 minutes - the game still continues".
- 2026-12-16: "linearly" = 105% at 1:00 rising 5% per minute (in whole percent steps, every 12 s) to 150% at 10:00:
  the same slope as endless today, only the cap moves from 6:00/130% to 10:00/150%. Before 1:00 the stake is lost,
  because a partial loss would break the record validation of every peer (R6).
- 2026-12-16: separate feature from 138 (abilities): it changes betting for every player and must not wait for or hide
  in the ability balance.
- 2026-12-16: order: 145 (enemy cap, difficulty) -> 161 (payout) -> 138 (abilities): 138's balance bots measure on the
  final difficulty and payout curve.

- 2026-12-17: user: "next big block of feature as one" (161 + 138 built together, no stop between them). Q1 taken at
  its default: 150% at 10:00 (open to change: `Survivor.MAXIMUM_PERCENT`, the record allows up to 200%).
- 2026-12-17: DEVIATION: `Survivor.PercentAt(time)` is the curve, `Survivor.Percent(run)` stays (the run's percent);
  `NewRun(name, stake, random)` and `Begin(name, stake, now, random)` lose the target argument; milestones count whole
  minutes on their own (`run.minutesReached`), so a float step never skips one; the cap is one `capped` event.
- 2026-12-17: DEVIATION: T2's example "reload at 4:37 pays 122%" was a slip: 4:37 is 105 + floor(217 / 12) = 123%
  (pinned in the curve test); the rounding-down case is pinned at 2:23 = 111%.
- 2026-12-17: before 1:00 the live percent shows the first payout (105%) in grey, gold once reached. Item icons of the
  last run are hidden while the hint line shows (it runs across their rows).

## Open questions
- none (Q1 taken at the default 150%; see Decisions)
