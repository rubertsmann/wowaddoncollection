# Pet view never closes option

Status: verifying | Since version: unreleased (target 1.14.0) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A minimal view option "Always open". On, a companion view always stays on screen: closing the full window by Escape or
its x brings the minimal view back where the window was. Escape, the map, the game menu, flight paths, death and
loading screens never closed the minimal view and still don't. Off (the default) everything works as before.

## How to use
- UI: Options > AddOns > GuildGames AZEcaught > Minimal view > "Always open: on/off" (tooltip explains).
- Commands: `/gg` and the minimap button still hide both views; the minimal view's switch icon still opens the full window.

## How it works
- Data (SavedVariables): `db.ui.petView.neverClose` (boolean, default false, read through `Model.PetViewSettings`);
  no schema bump.
- Messages: no change.
- Modules:
  - `UI/Window.lua`: `UI.NoteFullHidden` passes a `closed` callback to `UIHelpers.AfterHide`; when the hide was not a
    client close that reopens the full window, not the `/gg` fade and not a loading screen, it calls
    `UI.SetMode("minimal", left, top)` at the window's corner. `UI.CloseFull` is the window's x. `UI.SetMode` takes an
    optional spot.
  - `UI/AzeCaughtOptions.lua`: the toggle in the Minimal view section.
  - `Core/View/Model.lua`: the default and the clean value.

## Localization
Two labels and a two-line tooltip, enUS keys with deDE translations. Nothing is stored or sent as display text.

## Limits and known issues
- The option does not keep the full window open on Escape (non-goal).
- The minimal view is not a special frame, so Escape passes to the game menu; that is why Escape never closed it.

## Changelog line
- Minimal view option "Always open" (off by default): closing the full window brings the minimal view back.
