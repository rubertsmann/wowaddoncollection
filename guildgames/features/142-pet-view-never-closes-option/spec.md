# 142 Pet view never closes option: spec

- Status: verifying
- Created: 2026-12-16
- Target version: 1.14.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A pet view option "Always open": the minimal pet view stays on screen and is never closed by Escape or by the client,
only by the player's own close action.

## Requirements
- R1: Options > Pet view gets a toggle "Close: never" / "Close: Escape" (`db.ui.petView.neverClose`, default off).
- R2: On: Escape does not close the pet view (Escape goes on to the game menu as usual); the world map, the game menu,
  the flight map, death and loading screens do not close it either.
- R3: On: the pet view still hides only by the player's choice: its switch to the full window, `/gg` toggle, turning
  the option off. "Hide in combat" stays its own option and still works (it hides, it does not close).
- R4: On and the full window is closed (Escape or button): the pet view comes back (it never stays closed).
- R5: Off: today's behaviour (feature 111 rules for map and death).

## Non-goals
- Keeping the full window open on Escape. Changing the pet view's layout.

## Design
- Found while building: the pet view frame (`<prefix>PetView`) was never in `UISpecialFrames`; only the full window
  is (`UI/Window.lua`). So Escape, map, menu and death already leave the pet view alone (R2 holds today, pinned by a
  test). What the player lost was the view itself: in the full window (e.g. after `/gg caught`), Escape or the x left
  nothing on screen.
- `UI/Window.lua` (changed): `UI.NoteFullHidden` gets a `closed` callback for `UIHelpers.AfterHide`: option on, not a
  client close that reopens the full window (map, menu, taxi, death), not during the closing fade (`/gg`), not while
  the world is left -> `UI.SetMode("minimal", left, top)` at the window's top-left corner. `UI.SetMode` takes an
  optional spot. New `UI.CloseFull` for the window's x: option on -> the pet view, else `UI.Toggle` as before.
- `UI/PetView.lua`, `UI/AzeCaughtOptions.lua` (changed): setting + toggle "Always open: on/off" (pet view section,
  row of lock and combat, x 440, width 150) with a tooltip.
- `Core/View/Model.lua`: `PET_VIEW_DEFAULTS.neverClose = false`; `PetViewSettings` gets `neverClose`.
- Data shape: one new key, default off. Message shape: none.

## Tasks
- [x] T1 (S): setting + toggle. Verify: test_load smoke.
- [x] T2 (M): R4 the pet view comes back after the full window's Escape / x; R2 pinned (the pet view is never a special
  frame). Verify: test_load (always open block), in-game: Escape, M, death, loading screen with option on/off.
- [x] T3 (S): README, CHANGELOG. Verify: suite green.

## Review Focus
1. RF1: toggling the option or the mode many times -> the pet view's name is never in `UISpecialFrames`; the full
   window's entry is untouched (no list edits at all). Pinned by: T2
2. RF2: option on, in combat with "hide in combat" -> hidden in combat, back after combat. Pinned by: T2
3. RF3: option on, Escape -> game menu opens (the key is not swallowed). Pinned by: T2 (in-game)

## Cross-cutting checklist
- [x] Protocol: unchanged.
- [x] Stored data: `db.ui.petView.neverClose`, default off; no schema bump.
- [x] Trust model: n/a.
- [x] Localization: two labels + tooltip (two lines) EN/DE.
- [x] Load order: unchanged.
- [x] Packaging: unchanged.
- [x] UI layout: one new button in the pet view section (141 layout test).
- [x] 3D models: n/a.
- [x] Tests: tests/test_load.lua (the window and pet view are built there with the stub frames).
- [x] Docs: README, CHANGELOG, doc.md.

## Decisions
- 2026-12-16: "pet view" = the minimal companion window (PetView.lua). Assumption, see Open questions.

- 2026-12-16: built on the assumptions (pet view = minimal view, default off); the user asked to build the chain and
  validate at the end. Both stay open for the user's in-game run.
- 2026-12-16: no `UISpecialFrames` edits: the pet view was never in the list (see Design). The work is R4.
- 2026-12-16: turning the option off does not hide the pet view; it only ends R4 (R3 read as "the protections end").
- 2026-12-16: label "Always open: on/off" (short, like "In combat: hidden"); the details are in the tooltip.

## Open questions
- Is "pet view" the minimal companion window (assumed) or the companion page of the full window? (needs: user, at QA)
- Default off (built) or on? (needs: user, at QA)
