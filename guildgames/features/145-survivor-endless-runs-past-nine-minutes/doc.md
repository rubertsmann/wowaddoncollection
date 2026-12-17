# Survivor endless runs past nine minutes

Status: verifying | Since version: 1.14.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Survivor no longer loses runs to monsters the player cannot see. At most 120 monsters are alive at once, and the arena
draws all 120; further spawns wait at the edge until a place frees up. Monsters still grow stronger every minute, but
after 6:00 (where the endless payout stops rising) only x1.05 a minute instead of x1.25, so the best builds now last
about 13 minutes instead of hitting a wall at about 9:30.

## How to use
- UI: Games tab, Survivor, any target (endless shows the change; the fixed targets end before 6:00 and play as before).
- Dev: `luajit tools/survivor_sim.lua [runs] [first seed]` (from the guildgames folder) prints run lengths and, per
  minute, alive monsters, monsters past the draw pool and the tower damage they did.

## How it works
- Data (SavedVariables): no change (runs are not saved mid-run; the board keeps seconds survived).
- Messages: no change.
- Modules: `Core/Minigames/Survivor.lua`: `MAXIMUM_ENEMIES` 120, `MAXIMUM_BACKLOG` 1000; each step counts due spawns
  into `run.backlog` and lets them in while fewer than the cap are alive (same random draws as before while under the
  cap); `run.maxAlive`; `FRENZY_GENTLE_GROWTH` 1.05. `UI/SurvivorArena.lua`: the enemy pool size is the cap; the run-end
  debug line adds `maxAlive` and `backlog`.

## Measurements (tools/survivor_sim.lua, 10 seeds)
| | before | cap only | cap + retune |
|---|---|---|---|
| end build (nova, cleave, lightning, starfall, smite, knives, passives maxed) | 9:15-9:54 | 9:40-10:21 | 12:21-13:34 |
| same without nova and cleave | 5:26-5:37 | - | 5:26-5:37 |
| most alive at once | 421 | 120 | 120 |
| tower damage from undrawn monsters, minutes 9-10 | all of it | none | none |

## Localization
No strings.

## Limits and known issues
- A spawn that waits enters with the health of the moment it enters (the run keeps getting harder).
- After a Survivor Bomb the backlog walks in one step after the dead are cleared.
- Bots that pick cards from the start die early (0:25-5:31); the late tuning is measured with ready-made end builds.

## Changelog line
- Survivor: at most 120 monsters are alive and all of them are drawn (no more hits from unseen monsters); after 6:00
  monsters grow x1.05 a minute instead of x1.25, so strong builds last about 13 minutes. Payouts unchanged; runs on
  this week's board before the update were shorter.
