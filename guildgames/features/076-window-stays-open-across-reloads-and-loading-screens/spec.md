# 076 Window stays open across reloads and loading screens: spec

- Status: verifying
- Created: 2026-12-05
- Target version: next GuildGames release (UI only)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
The full GuildGames window that was open before a loading screen, `/reload` or logout is open again when the world has loaded.

## Requirements
- R1: The full window open when the world is left (loading screen, `/reload`, logout) opens again on the next PLAYER_ENTERING_WORLD.
- R2: The full window closed by the player (close/toggle, Escape, minimap button, switch to the pet view) stays closed after a loading screen or reload.
- R3: A hide by the client while the world is being left (UISpecialFrames closing, UI teardown) does not count as "closed by the player".
- R4: The minimal pet view keeps working as before: reopens at login/reload when it was open (existing), and is not doubled by the full window reopening.
- R5: A failure while reopening never breaks loading (logged through `Log.Protected`).

## Non-goals
- No new option to turn this off (the pet view's reopen has none either).
- Does not restore which game/tab was selected beyond what is already saved (`ui` selected game).

## Design
- Files touched: `UI/Window.lua` (changed): saved flag `db.ui.windowOpen` (true or nil); set in `showFull`, cleared by the
  frame's OnHide unless the world is being left; an event frame for PLAYER_LEAVING_WORLD / PLAYER_ENTERING_WORLD.
  Handlers as `UI.NoteFullHidden`, `UI.OnWorldLeft`, `UI.OnWorldEntered` so the load test can drive them.
- Data shape change: new optional key `db.ui.windowOpen` (boolean). No schema bump: unknown/missing reads as closed.
- Message shape change: none.
- Pure logic: trivial flag handling stays in Window.lua; tested through the stubbed load test (tests/test_load.lua).

## Tasks
- [x] T1 (S): flag + OnHide + world events in `UI/Window.lua`. Verify: tests/test_load.lua "load: all TOC files run in order ..." (window reopen block).
- [x] T2 (S): CHANGELOG Unreleased line, README note, doc.md. Verify: read.
- [ ] T3 (S): deploy to the dev build; in-game check by the user. Verify: IN-GAME.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: the client hides the window during the loading screen (UISpecialFrames) -> flag kept, reopens. Pinned by: T1 test.
2. RF2: player closes with Escape (direct `Hide`, not `hideFull`) -> flag cleared. Pinned by: T1 test.
3. RF3: pet view was open in minimal mode -> PEW does not also open the full window. Pinned by: T1 test.
4. RF4: window already open at PEW (no hide happened) -> no second fade-in / no flicker. Pinned by: T1 test (fullShown guard).

## Cross-cutting checklist (answer every line; "n/a" with a reason is fine)
- [x] Protocol: unchanged (UI only).
- [x] Stored data: `Store.SCHEMA` unchanged; new optional `db.ui.windowOpen`, missing = closed, no migration.
- [x] Trust model: n/a, no peer data.
- [x] Localization: n/a, no new text.
- [x] Load order: n/a, no new file.
- [x] Packaging: n/a, no new file.
- [x] Tests: test_load.lua case (open -> leave -> client hide -> enter reopens; Escape close stays closed; minimal mode untouched).
- [x] Docs: CHANGELOG, README, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-05: user: "keep the open / close status when the addon is loaded e.g. when moving through loading zones".
- 2026-12-05: reopen on PLAYER_ENTERING_WORLD (fires after login, after `/reload` and after every loading screen), hides
  between PLAYER_LEAVING_WORLD and PLAYER_ENTERING_WORLD do not clear the flag (covers the client closing special frames
  and logout teardown).

## Open questions
- none
