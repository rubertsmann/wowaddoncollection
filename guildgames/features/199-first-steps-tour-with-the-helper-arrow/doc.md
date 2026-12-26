# First steps tour with the helper arrow

Status: built, in-game check open | Since version: next release | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A red arrow leads new players through the addon: the companion, every tab of AZEcaught, every game, the leaderboard and
the window itself, each with a short note. Later, things that show up for the first time get one tip each.

## How to use
- New players: it starts by itself a few seconds after the login. Next and Back open each place, the cross ends it.
- Everyone: `/gg tour`, or Options > AddOns > GuildGames AZEcaught > **Show the tour**. `/gg tour off` ends tour and tips.

## How it works
- Data: `db.ui.tour = { step, tips }`, for the account. No step yet = decided at the first look after the login.
- Messages: no change.
- Modules: `Core/View/Tour.lua` (steps, tips, layout, placement), `UI/TourArrow.lua` (finds and draws),
  `UI/HelperArrow.lua` (the arrow, also used by the arena guide and the rope arrow).
- A new tab or game needs a step in `Tour.STEPS`; `tests/test_tour.lua` fails without one. A step that points at
  something else than a tab or a game button needs an entry in `FULL_TARGETS` in `UI/TourArrow.lua`.

## Localization
All texts in English and German. Nothing is sent.

## Limits and known issues
- It waits in combat, dungeons, raids, running games and duels. Tips for the catch items, dungeon bubbles and duel
  buttons follow the thing they explain.
- A tip counts as seen after its tick, or after 8 seconds on the screen.

## Changelog line
- First steps tour: a red arrow shows new players every part of the addon with short notes (`/gg tour` for everyone).
