# Window stays open across reloads and loading screens

Status: draft | Since version: next GuildGames release | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The full GuildGames window that was open before a loading screen, `/reload` or logout opens again once the world has
loaded. A window you closed yourself (close button, Escape, `/gg`, minimap button, switch to the pet view) stays closed.
The minimal pet view already reopened after a reload; it is unchanged.

## How to use
- Nothing to do: leave the window open and zone, reload or log out.

## How it works
- Data (SavedVariables): `db.ui.windowOpen` = true while the full window is open (set when it opens, cleared when it hides).
  Hides between PLAYER_LEAVING_WORLD and PLAYER_ENTERING_WORLD (the client closing special frames, UI teardown) do not clear it.
- On PLAYER_ENTERING_WORLD (after login, `/reload` and every loading screen) `UI.OnWorldEntered` opens the full window
  if the flag is set, it is not already open and the pet view is not the chosen mode.
- Messages: no change. Schema: unchanged (optional key, missing = closed).
- Modules: `UI/Window.lua` (`UI.NoteFullHidden`, `UI.OnWorldLeft`, `UI.OnWorldEntered`, the frame's OnHide).

## Localization
No new text.

## Limits and known issues
- No option to turn it off (same as the pet view).

## Changelog line
- The full window stays open across loading screens, /reload and logout.
