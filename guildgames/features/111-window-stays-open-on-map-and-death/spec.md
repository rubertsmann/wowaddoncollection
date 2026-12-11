# 111 Window stays open on map and death: spec

- Status: verifying
- Created: 2026-12-11
- Target version: 1.6.0 or later (unreleased)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
The GuildGames window is no longer closed by the client when the player opens the world map or dies. Escape still
closes it.

## Requirements
- R1: Opening the world map (M, the minimap, a quest link) while the full window is open leaves it open, or brings
  it back in the same moment without a visible fade, at the same place and on the same view.
- R2: Dying (PLAYER_DEAD, the release dialog) while the full window is open leaves it open, the same way.
- R3: Escape still closes the full window, also while the player is dead. Closing it with Escape, /gg, the x or the
  minimap button still counts as closed (`windowOpen` cleared).
- R4: The minimal pet view is checked for the same two cases. It is not in UISpecialFrames, so it is expected to stay
  open already; verify it and keep it that way.
- R5: Combat and protected frames: nothing in the fix calls a protected function or taints the world map or the
  death dialog.
- R6: The duel battle view (`UI/DuelView.lua:467`, also in UISpecialFrames) stays open when the world map opens
  during a duel, the same way as R1. On death nothing is needed: the duel is cancelled anyway.
- R7: The full window also stays open when the game menu is opened from the micro menu button, and when a flight
  master's flight map (taxi map) opens. Pressing Escape still closes the window first (the client then does not open
  the game menu), as today.

## Non-goals
- The pet view's own "hide in combat" option stays as it is.
- Loading screens and /reload are already handled (`UI.OnWorldLeft` / `UI.OnWorldEntered`). No change there.
- The duel team pick, the duel prompt and the NPC dialogue window keep closing on map and death.
- The battle view on death: the duel is cancelled, so it may close as today.

## Design
- Cause (from code, to be confirmed in game; the game menu and the flight map are not confirmed at all yet): `UI/Window.lua:577` puts the window in `UISpecialFrames`. The client's
  `CloseAllWindows` / `CloseSpecialWindows` hides every frame in that list. Opening a full-screen panel (the world
  map) and the death handling in UIParent call it, and so does Escape.
- Chosen approach (B, keeps Escape exactly as the client does it): the window stays in UISpecialFrames. A hide that
  happens in the same frame as the world map's OnShow or PLAYER_DEAD counts as "closed by the client". It is
  re-opened on the next frame, without a fade, and `windowOpen` is kept. This uses the existing `UI.leavingWorld`
  idea (`UI.NoteFullHidden`):
  - `Window.lua`: record `UI.clientCloseAt = GetTime()` from `HookScript("OnShow")` on `WorldMapFrame`,
    `GameMenuFrame` and `TaxiFrame` (each only when the frame exists) and from the `PLAYER_DEAD` event, in the same
    frame as the close. Escape is told apart because the client opens the game menu only when Escape closed nothing,
    so a hide in the same frame as GameMenuFrame's OnShow was not Escape.
  - `UI.NoteFullHidden`: when `clientCloseAt == GetTime()`, keep `windowOpen` and re-open via `C_Timer.After(0)`.
  - The same mark and re-open as a small helper (`UIHelpers.KeepOpenOnMap(frame, isWanted)`), used by the window
    (map and death) and by the battle view (map only, wanted while a duel session runs).
  - Pure part: `Model.ClientClosed(hideTime, markTime)` (a time-equality decision), unit tested.
- Rejected approach (A): take the window out of UISpecialFrames and handle Escape with `OnKeyDown` +
  `SetPropagateKeyboardInput`. It changes keyboard input for the whole session, and propagation may be restricted in
  combat on this client. Kept as the fallback if B fails in the probe.
- Probe first (T1): the dev build logs who hid the window (map, death, Escape) with `debugstack` in the OnHide. This
  confirms the cause and the frame order on this client before T2 is written.
- Message and data shape: none.

## Tasks
- [x] T1 (S): probe: journal line on window OnHide with the reason (map / game menu / taxi shown this frame,
  PLAYER_DEAD this frame, else) in the dev build. Verify: in game: open the map, die, open the game menu by the micro
  button, talk to a flight master, press Escape; read the journal lines. If one of these does not close the window
  at all, its row is "already fine". Record the facts in
  docs/api-findings.md.
- [x] T2 (S): the fix (approach B) in `UI/Window.lua` + `Model.ClientClosed`. Verify: test_window "map show keeps it
  open", "death keeps it open", "Escape closes it", "Escape while dead closes it".
- [x] T2a (S): game menu and flight map (R7) with the same marks. Verify: test "game menu show keeps it open",
  "taxi show keeps it open", "Escape that opens no menu closes it"; in game: both cases.
- [x] T2b (S): the battle view uses the helper for the map (R6). Verify: test "map during a duel keeps the battle
  view", "map after the duel ended does not bring it back"; in game: open the map mid-duel.
- [ ] T3 (S): pet view check for map and death (R4). Verify: in game.
- [x] T4 (S): docs: CHANGELOG, doc.md, verify.md, api-findings.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: the player presses Escape while dead (the death dialog is up) -> the window closes and stays closed. It does
   not re-open, because the death mark was in an earlier frame. Pinned by: T2.
2. RF2: the map opens during combat -> the re-open calls no protected function (our frame is not protected), and the
   map is not tainted (HookScript only, no Show/Hide on Blizzard frames). Pinned by: T1, T2 in game.
3. RF3: the map opens while the window is fading out after /gg -> it stays closed (`UI.closing`). Pinned by: T2.
4. RF4: the window re-opens over the full-screen map -> strata MEDIUM is under the map, so it waits behind it and is
   there when the map closes. No fight over who is on top. Pinned by: T1 screenshot.
5. RF5: the duel ends (or is cancelled) in the same frame the map opens -> the battle view does not come back.
   Pinned by: T2b.
6. RF6: Escape with nothing else open: the window closes, and the game menu does not open in the same press (the
   client's own rule). A second Escape opens the menu, and the window does not come back. Pinned by: T2a.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged, no message involved.
- [x] Stored data: unchanged, `windowOpen` already exists.
- [x] Trust model: n/a, no peer data.
- [x] Localization: n/a, no new text.
- [x] Load order: unchanged.
- [x] Packaging: n/a.
- [x] UI layout: n/a, nothing moves.
- [x] 3D models: n/a.
- [x] Tests: add to `tests/test_load.lua` (window section) or a new `tests/test_window_close.lua`. Cases: map, death,
  Escape, Escape while dead, closing fade.
- [x] Docs: CHANGELOG, doc.md, docs/api-findings.md (which client paths close UISpecialFrames).

## Decisions (user answers and design choices, newest last)
- 2026-12-11 user: the GuildGames window must not close when the map opens or the player dies. Plan only for now.
- 2026-12-11 claude: approach B (keep UISpecialFrames, re-open after a client close), so Escape behaves exactly as
  before; approach A is the fallback.

- 2026-12-11 user: the duel battle view also stays open when the map opens; death does not matter (the duel is
  cancelled anyway).
- 2026-12-11 user: the window also survives the game menu (opened from the micro menu) and the flight map. Other
  full-screen panels stay out of scope.

## Open questions
- The battle view has DIALOG strata, which may be drawn above the world map. Check in the probe whether it shows on
  top of the open map; if it does, it waits hidden until the map closes. (needs: game)
