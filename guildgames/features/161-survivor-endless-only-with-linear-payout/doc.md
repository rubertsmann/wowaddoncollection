# Survivor endless only with linear payout

Status: verifying | Since version: unreleased (target 1.14.0) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Every Survivor run is endless. The payout rises with the time survived: nothing before 1:00, then 105% of the stake
at 1:00, +5% a minute in whole percent steps (a new percent every 12 s) up to 150% at 10:00. After 10:00 the payout
stays at 150% and the run goes on for the guild board until the tower falls or the player cashes out.

## How to use
- UI: Games > Survivor. Set the stake, press Start. The timer shows the time and the live percent next to it (grey
  105% until 1:00, then gold). From 1:00 the Give up button is Cash out. Every whole minute until 10:00 shows a ring
  and a burst, 10:00 a bigger one. The hint line under the arena says the rule.
- Commands: none.

## How it works
- Curve: `Survivor.PercentAt(time)` (`PAYOUT_FROM = 60`, `PAYOUT_FIRST = 105`, `PAYOUT_STEP = 5`,
  `MAXIMUM_PERCENT = 150`, `MAXIMUM_SECONDS = 600`); `Survivor.Percent(run)`, `Net`, `WinNet` as before.
- Data (SavedVariables): `survivorPending` keeps its shape; `pct` is raised per whole percent (upper bound 150, was
  130). Old marks (`pct` 105..130, or `factor`) are still booked. `ui.survivorTarget` is no longer read.
- Messages: no change. A play is a full loss or a win of 1 AzeCoin .. 0.5 x stake, inside the validation of every
  peer (`Games.KINDS.survivor.maximumWinFactor = 1`), so 1.13 peers accept the new plays.
- Difficulty: `FRENZY_GENTLE_FROM = 360` is its own constant (no longer derived from the payout cap).
- Modules: `Core/Minigames/Survivor.lua` (curve, run, pending), `UI/SurvivorArena.lua` (no dropdown, live percent,
  capped effect, hint), `Locales/deDE.lua`.

## Localization
One new hint line (enUS key, deDE translation); five target strings removed. Percent texts via `Model.PercentText`.

## Limits and known issues
- Before 1:00 the stake is lost (a partial refund would need a protocol change).
- Odds changed: a 3:00 run now pays 115% (the old 3:00 bet paid 140%); a 10:00 run pays 150% (old endless cap 130%).

## How it was verified
See [verify.md](verify.md): offline suite; in-game run to 1:00 and cash out still open.

## Changelog line
Survivor: every run is endless and pays by the time survived, x1.05 at 1:00 rising to x1.5 at 10:00.
