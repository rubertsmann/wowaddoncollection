# Games tab cleanups

Status: final | Since version: 1.16.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The house games lose their text buttons. You play by clicking icons: the coin's faces, the slot lever's knob, and one
start / give up icon in Survivor and both dash games. Coin flip and slots no longer have a daily win limit. Survivor no
longer shows the payout percent during a run, and the dash games show their stats on two lines.

## How to use
- Coin flip: click your portrait (heads) or the crown (tails) under the coin to bet on that side and flip; click the coin to flip again on the same side.
- Slots: click the red knob of the lever (Enter in the stake box also spins).
- Survivor / Survivor Dash: the start icon right of the stake; during a run it gives up (Survivor: cashes out from 1:00).
- Companion Dash: the start icon between the item toggles; during a run it gives up (the distance counts).

## How it works
- Data (SavedVariables): no schema change. `db.caught.casinoDay.n` now only holds `survivor` / `dash`; stored `coin` / `slots` entries get dropped on load without a repair warning (`Wallet.RETIRED_CAPS`).
- Messages: no change. The limit only affects local pool booking; records keep the real result.
- Modules: `Core/Data/Wallet.lua` (`DAILY_WIN_CAP` survivor + dash, `HasCap`, `BookCasino` pays uncapped games in full), `Core/View/Model.lua` (limit lines, stake warning, 2-line `BoardStatsLine`), `UI/GamesTab.lua` (face icons, coin click target), `UI/SlotMachine.lua` (knob), `UI/SurvivorArena.lua`, `UI/LaneRunnerView.lua`, `UI/RunnerView.lua`.

## Localization
New: "Pull the lever", "Click: spin with the stake below.", "Click: flip again on {side}.", "Click: bet on this side and flip.", "Best: {meters} m", "Today: {day}   Week: {week}", the new limit sentence, "Choose it beside the start icon of Companion Dash.". Removed: "Spin", the old one-line stats and the old limit sentence. deDE filled for all.

## Limits and known issues
- The Survivor hint before a run still explains the payout curve (rules, not a per-round win).
- In a Survivor Dash free run the stake row is hidden; the start icon keeps its place on that line.

## Changelog line
- See CHANGELOG.md "Unreleased" (5 lines).
- Player line (GuildGames ChangeLog.lua, at release): Coin flip and slots: no daily win limit; icons instead of buttons in every house game.
