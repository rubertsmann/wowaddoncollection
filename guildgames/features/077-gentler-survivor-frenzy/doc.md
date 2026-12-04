# Gentler Survivor frenzy (and gentler late Dash runs)

Status: verifying | Since version: next GuildGames release | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Long runs get harder much more slowly, so the guild boards (longest run per game) separate good players. Everything
that decides AzeCoin is unchanged.

| Game | Unchanged part (money) | After it |
|---|---|---|
| Survivor | up to 6:00 (frenzy x2.5 per minute from 4:00; endless payout caps at 130% at 6:00) | frenzy x1.25 per minute (was x2.5) |
| Survivor Dash | up to 2000 m (row gap 26 -> 20 m, the longest staked distance) | gap 20 -> 14 m over 2000..10000 m (was 14 m at 4000 m) |
| Companion Dash | no stake | speed +3/s instead of +6/s: top speed after 2:00 instead of 1:00 |

## How it works
- `Survivor.Frenzy` (`Core/Minigames/Survivor.lua`): steep part until `FRENZY_GENTLE_FROM` (360 s, derived from the payout
  constants), `FRENZY_GENTLE_GROWTH` per minute after. Every run still ends: at 20:00 monster health and damage are
  more than 1000x the start.
- `LaneRunner.Gap` (`Core/Minigames/LaneRunner.lua`): piecewise linear, `GAP_STAKED_METERS` = the longest target.
- `Runner.ACCELERATION` (`Core/Minigames/Runner.lua`) 6 -> 3; the Head Start item uses the same constant.
- No data, message, protocol or schema change.

## Limits and known issues
- While guild members still run the old version, their long runs face the steeper curve on the same board.
- x1.25 is a first value; tune after real runs.

## Changelog line
- Gentler long runs in Survivor, Survivor Dash and Companion Dash; payouts unchanged.
