# 202 Party order from the library: spec

- Status: verifying
- Created: 2026-12-26
- Target version: next minor (unreleased)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | builds on [126 companion box](../126-companion-box-and-party-of-six/spec.md)

"Bank" = the companion box (`UI/CompanionBox.lua`). "Library tab" = the Collection tab (book icon) of the AzeCaught panel.

## Goal
The player changes the order of the party anywhere, from the library tab, with the same drag and drop as in the
companion box, and can look at the boxed companions there, but moves them between party and box only at an innkeeper.

## Requirements
- R1: The library tab has no "Caught (n)" section any more. It keeps "Seen" and "Duels"; "Seen" is the default. A saved
  `caughtSection = "caught"` opens "Seen".
- R2: In Caught's place, first in the row, is an icon button with the box symbol (`INV_Box_01`, the innkeeper tab's
  icon). Tooltip: title "Your party", then "{party} in the party, {box} in the box. Drag to change the order." A click
  opens the party view, a second click closes it. An empty party opens with empty sockets.
- R3: The party view is the upper part of the companion box: header (icon, title "Your party", fold button, close) and
  the belt with the count and the six sockets. No ring, box portraits, centre/release gate, sort or page buttons. The
  window is only as high as that part.
- R4: Dragging a party portrait onto another one swaps the two (1-2-3-4, 4 onto 1 gives 4-2-3-1), here and in the box at
  the innkeeper. Onto a free socket: it becomes the last one, the others close up. Any other drop snaps back with the shake.
- R5: The party view cannot move a companion into or out of the box and cannot release one: not by drag, not by the
  right-click menu, not by calling `CompanionBox.Drop` / `Toggle` / `AskRelease` while it is open.
- R6: The right-click menu away from an innkeeper has only Rename and Details.
- R7: Same limits as the box: refused in a duel and in combat, closed when either starts, closed by Escape and Close.
  Closing some NPC's dialog does not close it. Opening the box at an innkeeper while it is open turns it into the full box.
- R8: The full box at the innkeeper looks and works as before, except for the swap of R4.
- R9: The fold button (spyglass) in the party view shows the box below the belt, with sort and pages, to look at; a second
  click hides it. The belt stays in place. R5 holds: picking up a boxed companion is refused with a chat line that points
  to an innkeeper; hovering it says the same.

## Non-goals
- No swapping with the box outside an innkeeper; that rule of 126 stays.
- No new way to choose the shown companion (carousel arrows and dots stay).

## Design
One window with three modes, not a second window: `CompanionBox.state.mode = "box"` (innkeeper) `| "party"` (library,
folded) `| "look"` (library, the box shown below). Sockets, ghost, menu,
tooltips and drag code are shared, and a second window would need six more 3D portraits.

- `Core/View/Model.lua` (changed)
  - `Model.CompanionBoxLayout(boxCount, page, mode)`: mode "party" returns icon, title, close, belt, partyCount and
    sockets at the same places, `height = Model.BOX_PARTY_HEIGHT` (120: the belt ends at 112), `slots = {}`, no ring,
    centre, sort or page rects, no `cx/cy/radius`. "look" is the full layout with the fold button beside close.
  - `Model.CompanionBoxDrop`: without a centre in the layout only sockets answer.
  - `Model.CompanionBoxAction(from, drop, partyCount, fromSlot, isOrderOnly)`: away from an innkeeper only "order" or nil.
  - `Model.BuildRosterRows`, `Model.BOX_BADGE` and the caught list are removed with their only user;
    `BuildCollectionSections` became `BuildSeenRows`. `FAINTED_BADGE` stays (TeamDialog uses it).
- `Core/Minigames/AzeCaught.lua` (changed): `ReorderParty` swaps on an occupied place.
- `UI/CompanionBox.lua` (changed)
  - `Open(mode)` (default "box"), `Toggle` stays the menu move; new `ToggleParty()` for the library button, `ToggleFold()`
    for party <-> look, `CanExchange()` = mode "box".
  - `setMode()` ends a drag, the menu and the release question, then sets height, title and visible parts. The window hangs
    by its top, so folding does not move the belt.
  - `Refresh`, `showGate`, `UpdateDrag`, `EndDrag` (burst position uses `layout.height`) handle the missing ring and centre.
  - `Drop`, `Toggle`, `AskRelease`, `StartDrag` refuse box moves and releases outside mode "box" (R5).
  - `OpenMenu`: hides move and release outside mode "box"; menu height and row places from the visible rows.
  - The tooltip's "Its training stops when it goes into the box" line shows only in box mode.
  - `Close("gossip")` does nothing outside mode "box".
- `UI/AzeCaughtPanel.lua` (changed)
  - `COLLECTION_SECTIONS = { "seen", "duels" }`; `SelectSection`, the restore in `Build`, `RefreshView`, `SelectRow` and
    `fillCollectionRow` without the caught branches. The row health bar, `previewUid`/`selectedUid` and the "Only caught
    NPCs can be your companion." line are removed.
  - New pure `Panel.CollectionBarLayout()`: party button 22 wide at x 4, Seen and Duels 86 wide, dungeons button 22;
    4 px gaps. Used by the build and an overlap test.
  - Hint line below the list: the box icon changes the order; swap and release at an innkeeper.
- `Core/Game/Catcher.lua` (changed): `/ggd caught look` and `unname` use the shown companion (they read `selectedUid`).
- `Core/View/Tour.lua`, `UI/TourArrow.lua` (changed): new text for the "collection" step (it says "every creature you
  caught"); one new one-time tip at the party button. No new tour step.
- Texts that send players to the collection to pick a companion ("... pick it in the collection.", two of them) are
  already wrong since 126 and would now point at nothing: reworded.
- `Locales/deDE.lua`: new and changed strings.
- Data shape change: none. `caughtSection` only loses a value.
- Message shape change: none.

## Tasks
- [x] T1 (S): swap in `ReorderParty`; party and look modes in layout, drop and action. Verify: `test_companion_box` reorder, layout and
  party view tests
- [x] T2 (M): `CompanionBox` modes, guards, menu, close rules. Verify: `test_load` "the party view from the library
  orders only ...", the existing box load test unchanged
- [x] T3 (M): library bar: Caught out, party button in, default and restored section, hint. Verify: `test_load` collection
  tests, new overlap test of `CollectionBarLayout`
- [x] T4 (S): remove dead code and update its tests (`test_roster`, `test_nickname`, `test_duel_level`, `test_azecaught`,
  `test_load`); a rule still in use keeps a test at its new place. Verify: suite green, no unused names
- [x] T5 (S): tour text and tip, reworded hints, German. Verify: `test_tour`, locale tests
- [x] T6 (S): README (Collection, companion box), CHANGELOG, doc.md. Verify: `test_comments`
- [ ] T7 (S): deploy, in-game check. Verify: checklist in verify.md

## Review Focus (failure modes a happy-path test would miss)
1. RF1: party view opened after the full box -> no ring, page button or box model is left over, and the other way round
   everything is back. Pinned by: T2
2. RF2: a drag dropped where the ring or release gate would be -> nothing happens, no error from the missing centre.
   Pinned by: T1, T2
3. RF3: combat or a duel starts during a drag -> window closes, ghost gone, order unchanged. Pinned by: T2
4. RF4: the shown companion is moved -> it stays the shown one unless place 1 changes hands (205: the new main companion is shown), and carousel, pet view and duel order follow. Pinned by: T2
5. RF5: a confirm dialog or menu open in the box when the mode changes -> closed, no release possible from the party
   view. Pinned by: T2

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged, the party order is not sent on its own (duels already send the team in party order)
- [x] Stored data: schema unchanged, no migration; the old value "caught" falls back to "seen"
- [x] Trust model: n/a, no peer data; own nicknames stay escaped
- [x] Localization: all texts through `Text`, German in T5
- [x] Load order: no new files, TOC unchanged (`/reload` is enough)
- [x] Packaging: unchanged
- [x] UI layout: both layouts are pure functions with overlap tests; icon with tooltip instead of a text button
- [x] 3D models: the box's existing `PetView.Portrait` sockets, no new model frames
- [x] Tests: `test_companion_box.lua` and `test_load.lua` extended
- [x] Docs: T6

## Decisions (user answers and design choices, newest last)
- 2026-12-26: Caught section out, box symbol in its place, click opens only the upper part; order can be changed there,
  moves between box and party cannot. (user)
- 2026-12-26: one window with a party mode instead of a second window. (design)
- 2026-12-26: no release in the party view: the gate is in the lower part, and releasing cannot be undone. (design)
- 2026-12-26: the lead fighter (party place 1) can now be changed anywhere outside a duel or combat, also between two
  bosses of a dungeon. Replaces 126's "only at the innkeeper". (follows from the request)

- 2026-12-26: a drop on an occupied place swaps the two; done in both views so one gesture has one meaning. (user: "swap
  them"; both views: design)
- 2026-12-26: boxed companions can be looked at from the library, moved only at an innkeeper. (user)
- 2026-12-26: the box symbol still opens only the upper part; a fold button shows the rest. (design)
- 2026-12-26: the box button is never greyed: with an empty party the box is still worth a look. (design)

## Open questions
- none
