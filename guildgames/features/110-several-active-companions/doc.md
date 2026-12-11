# Several active companions

Status: done | Since version: 1.6.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Up to 6 caught companions can be active at the same time. Each one lives on its own: needs, sleep, hearts, streaks,
training and death. The big Companion view shows them as a carousel. The minimal view shows them either as a
carousel (one circle, the default) or as one circle per companion. A red badge on the carousel warns when a companion
you are not looking at needs care.

## How to use
- Collection > Caught: select a companion and press **Activate** (no confirm, nothing is lost) or **Rest** (asks first
  only while it trains, because the training is cancelled). At 6 active, Activate is greyed out; its tooltip says
  to rest one first.
- Companion view: previous/next arrows beside the model and one dot per active companion. A click on a dot shows
  that companion. Gold dot = shown, red pulsing = needs care, grey = the others.
- Minimal view: Options > AddOns > GuildGames AZEcaught, two layout icons: **carousel** (one circle with arrows in its
  bottom corners) or **one circle each** (every circle moved on its own and keeps its spot).
- Care, care items and training always act on the companion of the circle or page you used. Care items used from
  the shop or bags go to the shown companion.
- Games that play with one companion (arena, Companion Dash, Lane Runner, Survivor) use the shown one. The duel team
  pick starts with the active companions, in carousel order.
- `/gg caught state` lists the active companions.

## How it works
- Data (`Store.Character().caught`): `activeIDs` (ordered uids, at most `AzeCaught.MAXIMUM_ACTIVE` = 6) and `shownID`.
  `active`/`activeID` stay as a mirror of the shown companion, so an older client still finds one.
  `caught.arena.trainings[uid] = { stat, done }`; `arena.training` mirrors the shown one's training. Old data moves
  over on load; damaged entries are dropped.
- UI settings: `db.ui.petView.layout = "carousel" | "circles"`, `db.ui.petView.circles[uid] = { left, top }`.
- Messages: no change. My guild record's `c` is the active companion with the highest TLevel (a tie goes to the
  earlier activated one); the weekly peak is the highest level among the active ones.
- Modules: `Core/Minigames/AzeCaught.lua` (active list, Activate/Rest/SetShown/CycleShown, per-companion Tick and
  care), `Core/Minigames/Arena.lua` (one training per uid), `Core/View/Model.lua` (CarouselState, circle positions),
  `UI/PetView.lua` (circles and the minimal carousel), `UI/AzeCaughtPanel.lua` (big view carousel, Activate/Rest),
  `UI/AzeCaughtOptions.lua` (layout icons), `Core/Game/Catcher.lua` (reminders and deaths per companion).

## Localization
New strings in `Locales/deDE.lua` (Activate, Rest, "{n} of {max} active", carousel and layout tooltips). Only uids
are stored and sent.

## Limits and known issues
- No "care for all" and no reordering of the carousel.
- A new catch becomes active only when none is active.
- Two trainings at once and circle positions across a /reload were checked offline only.

## Changelog line
- New: several active companions (up to 6), a carousel in the Companion view, and a minimal view as a carousel or
  one circle each.
