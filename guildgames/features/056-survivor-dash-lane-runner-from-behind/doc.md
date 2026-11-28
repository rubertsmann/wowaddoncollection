# Survivor Dash (lane runner from behind)

Status: in-progress (built, waiting for the in-game check) | Since version: unreleased (protocol 1.10) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A third-person endless runner for your active companion on a three-lane track: switch lanes, jump low barriers, roll
under high ones, run up ramps onto train roofs and dodge oncoming trains. Coins pay into the money pool under their own
daily limit; an optional bet on a target distance pays a percent of the stake. Every guild member runs the same course
on a server day; the best distances go to a guild board.

## How to use
- UI: `/gg` (dev: `/ggd`), Games, the last icon of the game switch ("Survivor Dash"). Without an active companion the
  panel is locked.
- Below the play area: the target button (click to cycle: free run, 500 m 110%, 1000 m 125%, 2000 m 150%), the stake
  (only with a target), Start (Give up during a run), the best distance and today's gold, the last result.
- Keys while a run is open: A/D or Left/Right lanes, W/Up/Space jump, S/Down roll (in the air: fast fall, then roll).
  Clicks: left or right third of the play area switch lanes, the middle jumps (top half) or rolls (bottom half).
- Rules: a head-on hit (train front, barrier) ends the run; hitting a train from the side is a stumble (back to your
  lane, slower, Hogger chases you for 8 s): a second stumble in that window ends the run. Oncoming trains from 500 m.
- Commands: none of its own.

## How it works
- Modules: `Core/Minigames/LaneRunner.lua` (pure: course generator, physics, collisions, coins, stake, stats, guild
  section, projection), `UI/LaneRunnerView.lua` (panel, strip track, objects as textures by depth, runner and chaser as
  `UI/ModelView.lua` views, trains/ramps/barriers as game models in a `ModelView.NewScene` prop scene, HUD, input),
  `UI/Helpers.lua` (`SetKeyboard`, `PropagateKeys`, `HandKeysToGameInCombat`,
  shared with Companion Dash).
- Course: rows (barriers, trains with ramps, an oncoming train) from a seed alone (`LaneRunner.DailySeed(now)`), at
  least one passable lane per row, gaps shrinking from 26 m to 14 m over 4 km. Hills and the curve are drawn only.
- Data (SavedVariables): `db.lanes = { day, paid, b, n, weeks, recent = { d, g, t } }` (`paid`, `g` in copper),
  `db.ui.dashPending = { name, c, t, ti }` while a staked run is open, `db.ui.dashTarget`, `db.ui.lastDashStakeCopper`.
- Messages: two optional record sections (protocol 1.10): `lanes` (distances, like `runner`) and `dash` (staked runs, a
  casino section like `tower`); see `docs/protocol.md`. Older peers drop both and keep the record.
- Money: coins 10s each, paid at the end of a run as ledger kind `lanes`, at most 50g a day; a staked run is stored as
  game `dash` through `Games.RecordPlay` (the casino daily win limit applies); the pending stake is off the pool and
  blocks the coin flip and the slots until the run ends.

## Localization
All UI text through `addon.Text` (enUS keys, deDE translations: "Überlebens-Sprint"). Only numbers are stored and sent.

## Limits and known issues
- Trains (Deeprun Tram cars), ramps (wooden stairs), low barriers (an inn bench) and high barriers (a Zul'Gurub force
  field, else an iron gate, between two gateposts) are game models; until a model is drawn, or if it never loads, they
  are drawn as flat textures. Coins stay icons. Model swaps: the `guildgames-prop-models` skill.
- Dev: `/ggd lane props` shows the candidate models, `/ggd lane flat` switches the obstacles to textures.
- The pool tooltip still says "Survivor stake in play" for a pending Survivor Dash stake too.
- The lane probe `/ggd lane` (dev build only) is still there (task C14).

## Changelog line
- New game: Survivor Dash, a three-lane runner seen from behind with your companion; one course per server day, coins
  under their own 50g daily limit, optional bets on 500/1000/2000 m (protocol 1.10).
