# Window stays open on map and death

Status: verifying | Since version: 1.6.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The GuildGames window no longer disappears when you open the world map, the game menu or a flight map, or when you
die. It is there again at the same spot and on the same view. Escape, `/gg`, the x and the minimap button still close
it. The duel battle view also comes back after the world map while the duel runs.

## How to use
Nothing to do. `/gg caught log 20 window.hidden` lists each hide: which window, what closed it (map, menu, taxi,
death or player) and whether it was opened again.

## How it works
- The window stays in `UISpecialFrames`, so Escape works exactly as before. The client also hides those frames when
  a full-screen panel opens or the player dies.
- `UI/Helpers.lua`: `HookScript("OnShow")` on `WorldMapFrame`, `GameMenuFrame`, `TaxiFrame`, `FlightMapFrame` and the
  `PLAYER_DEAD` event leave a mark with `GetTime()`. `UIHelpers.AfterHide` decides one frame after a hide:
  `Model.ClientClosed(hideTime, mark)` is the mark's reason when both times are the same frame.
- `UI/Window.lua` `UI.NoteFullHidden`: a client close opens the window again without a fade and keeps `windowOpen`;
  not during the closing fade or in the pet view mode. `UI/DuelView.lua`: the map brings the battle view back while
  the duel runs, otherwise the old give-up confirm or close.
- Data and messages: no change.

## Localization
No new text.

## Limits and known issues
- Other full-screen panels (talents, spellbook, ...) still close the window.
- A map opened in combat is not checked in game yet (taint).

## Changelog line
- Fixed: the window stays open when the world map, the game menu or a flight map opens, or when you die.
