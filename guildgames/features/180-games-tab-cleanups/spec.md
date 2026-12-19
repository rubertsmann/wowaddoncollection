# 180 Games tab cleanups: spec

- Status: done
- Created: 2026-12-19
- Target version: 1.16.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Cut text buttons and clutter from the Games tab: icon-only play controls, no percent popups in Survivor, no daily win
limit on coin flip and slots, and bottom rows on both dash games that never overlap.

## Requirements
- R1 Survivor (tower): the run shows no payout percent: the HUD percent text and the "+N%" float text at each
  minute milestone / the 10:00 cap are gone. The ring, burst, sound and progress line stay.
- R2 Survivor: the start / give up / cash out icon sits on the same line as the "Stake" row, right of the "!"
  warning slot, and never overlaps it. The result text moves up into the freed space.
- R3 Slots: the "Spin" button is gone. The lever knob is the only click that spins, and it gets a hover highlight
  and tooltip so you can tell it is clickable. Enter in the stake box still spins.
- R4 Slots and coin flip have no daily win limit: a win always pays in full. `Wallet.DAILY_WIN_CAP` keeps Survivor
  and Survivor Dash (500 each). The pool tooltip, the stake "!" warning and the daily limit text mention only the
  games that still have a limit.
- R5 Coin flip: the "Heads", "Tails" and "Flip" buttons are gone. Two round face icons (heads = your portrait,
  tails = crown) sit under the coin. Clicking a face picks that side and flips right away. Clicking the coin flips
  again with the last pick. Each face has a tooltip.
- R6 Survivor Dash (Überlebens-Sprint) bottom row: the stats are on 2 lines ("Best: N m" / "Today: #  Week: #")
  and the result text starts below them, with no overlap in any state (idle, running, after a bet win or loss).
- R7 Companion Dash (Begleiter-Sprint) bottom row: the same 2-line stats inside its framed box. "Start / Run again"
  becomes the shared start icon (the one Survivor uses, `Widgets.CreateIconButton`), and during a run it is a give up
  icon that ends the run where it is (the distance is booked). The item toggles stay to its left and right.
- R8 Survivor Dash: "Start / Give up / Run again" also becomes that icon (start while idle, give up while running),
  so both dash games look the same.

## Non-goals
- No change to payouts, odds, stake ranges or the boards. Survivor's percent stays in the stake "!" tooltip; the
  end-of-run result shows the paid AzeCoin (see Q3).
- No change to the daily limits of Survivor and Survivor Dash.

## Design
- `UI/SurvivorArena.lua` (changed): drop `percentText` from `buildHud` / `drawHud`, drop the FloatText labels in
  the milestone / capped events, anchor `startButton` `LEFT` to `stake.warningButton` `RIGHT`, move `resultText` up.
- `UI/SlotMachine.lua` (changed): remove `spinButton` and every reference to it in SetBusy/refresh, add a knob
  highlight and tooltip, move result / stake up.
- `UI/GamesTab.lua` (changed): `buildCoinPanel` swaps the 3 buttons for 2 face icon buttons (round mask, the
  existing `refreshPortrait` texture for heads, the crown for tails) and makes `coinHolder` a click target that
  flips. `SetBusy` disables faces and coin while flipping. `selectPick` paints the selected face.
- `Core/Data/Wallet.lua` (changed): `DAILY_WIN_CAP = { survivor, dash }`. `BookCasino` pays a game without a cap in
  full (today `Cap()==0` would pay nothing, so this guard is required). `SanitizePersisted` drops stored coin/slots
  day entries silently (no "repaired" warning for them).
- `Core/View/Model.lua` (changed): `PoolTooltip` / `StakeWarning` / the cap lines skip games without a cap.
  `BoardStatsLine` returns 2 lines.
- `Core/Game/Catcher.lua:1273` (changed): the dev dump skips games without a cap.
- `UI/LaneRunnerView.lua`, `UI/RunnerView.lua` (changed): start icon, 2-line stats, layout offsets.
- `Locales/*.lua`: new keys: "Best: {meters} m", "Today: {day}   Week: {week}", face tooltips, knob tooltip.
  The daily limit sentence names only Survivor and Survivor Dash. Old keys that are no longer used get removed.
- Data shape change: none. `casinoDay.n` keeps only survivor/dash keys; old coin/slots keys get dropped on load.
- Message shape change: none.
- Pure logic lives in: Wallet, Model, plus layout rects for the overlap tests. WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): Wallet: limit only on survivor/dash, full pay for uncapped games, sanitize drops old keys. Verify: `tests/test_daily_cap.lua` (coin/slots win of 2000 pays 2000, no "cap" entry; survivor still capped; old coin key dropped without a repair flag)
- [x] T2 (S): Model texts: pool tooltip / stake warning / limit sentence skip uncapped games; 2-line `BoardStatsLine`. Verify: `tests/test_games_model.lua`
- [x] T3 (S): Survivor: no percent in HUD or float text; start icon inline with the stake row. Verify: `tests/test_games_ui.lua` layout rects (icon right of "!", no overlap); in game
- [x] T4 (S): Slots: no Spin button, knob highlight + tooltip. Verify: `tests/test_slots.lua` / UI test that no `spinButton` exists; in game
- [x] T5 (M): Coin flip: face icons pick+flip, coin click flips, busy lock. Verify: `tests/test_coinflip.lua` / `test_games_ui.lua` (click face -> pick set + flip started; second click while busy ignored); in game
- [x] T6 (S): Survivor Dash: 2-line stats, start icon, offsets. Verify: `tests/test_lanerunner.lua` layout; in game
- [x] T7 (S): Companion Dash: 2-line stats in the box, start icon between item toggles. Verify: `tests/test_runner.lua`; in game
- [x] T8 (S): Locales (enUS/deDE + others), README, CHANGELOG, ChangeLog.lua entry at release. Verify: locale check test

## Review Focus (failure modes a happy-path test would miss)
1. RF1: `Wallet.Cap("coin")` now 0 -> `WinRemaining` 0 -> a coin win pays nothing. Must pay in full. Pinned by: T1
2. RF2: a saved `casinoDay.n.coin` from today, loaded after the update -> dropped, no error, no journal repair warning. Pinned by: T1
3. RF3: double click on a face while the coin is in the air -> one flip only, the stake is booked once. Pinned by: T5
4. RF4: Survivor stake row with "!" shown vs hidden -> the start icon keeps a fixed slot (no jump, no overlap). Pinned by: T3
5. RF5: Survivor Dash in free run (stake row hidden) and German text (longer) -> 2 stats lines still fit in AREA_WIDTH and clear of the result. Pinned by: T6

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged. The limit is local pool booking; records keep the real result.
- [x] Stored data: no schema bump. Stale coin/slots keys in `casinoDay` get dropped by `SanitizePersisted`.
- [x] Trust model: n/a, no peer data touched.
- [x] Localization: new strings go through `Text[...]`, enUS + deDE filled, unused keys removed.
- [x] Load order: n/a, no new files.
- [x] Packaging: n/a, no new files.
- [x] UI layout: overlap tests for the Survivor stake row + icon, the coin face row, both dash bottom rows; icons with tooltips (`docs/ui-rules.md`).
- [x] 3D models: n/a (the coin's heads face reuses the existing portrait texture).
- [x] Tests: extend test_daily_cap, test_games_model, test_games_ui, test_lanerunner, test_runner.
- [x] Docs: README (no limit on coin/slots, icon controls), CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-19: the user asked for one grouped feature for 6 small Games tab cleanups.
- 2026-12-19: "remove the daily limit ... same for coins" = slots and coin flip only; Survivor and Survivor Dash keep theirs (assumption, see open questions).
- 2026-12-19: "Survivor sprint" is ambiguous (German shows Survivor Dash as "Überlebens-Sprint", Companion Dash as "Begleiter-Sprint"). Both dash games share the stats line, so both get the 2-line stats and the start icon (R6-R8).

- 2026-12-19: the user said "implement": Q1-Q3 take the recommended answers (face icons pick and flip; limit lifted for coin + slots only; the result shows the paid AzeCoin, no percent).
- 2026-12-19: the Survivor hint before a run still explains the payout curve (rules text, not a per-round win).
- 2026-12-19: Companion Dash had no give up; "start stop" as one icon adds it (R7).

## Open questions
- none
