# 137 Request icon in the recipe detail panel: spec

- Status: done
- Created: 2026-12-16
- Target version: 2.11.0 (UI only)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
The text button **Request** ("Anfragen") in the Recipes tab detail panel becomes an icon button that never overlaps
the quantity box, the note box or the Auctionator buy icons (132).

## Requirements
- R1: The request control is a 22 px square icon button (the Orders flap's crate icon) with the tooltip "Request" + one
  line ("Post an order for {qty}x this recipe to the guild") and, when disabled (nobody in the guild knows the recipe),
  the reason in red; the icon is then greyed.
- R2: The request row (quantity, note, request icon, buy-item icon, buy-mats icon) is placed only from
  `Model.RequestRowLayout(withBuyButtons)` rectangles; with and without Auctionator nothing overlaps and every control
  keeps >= 2 px to its neighbour and >= 4 px to the panel edge (`REQUEST_ROW_PANEL_WIDTH`).
- R3: The note box gets the width the text button freed (as far as the layout allows).
- R4: Click behaviour unchanged: creates the order, clears the boxes, switches to Orders, prints "Requested ...";
  sharing not accepted yet still opens the sharing question first.

## Non-goals
- No change to orders, quantities or the buy icons' behaviour.

## Design
- Files touched:
  - `Core/View/Model.lua` (changed): `RequestRowLayout` places the icons (request, buy item, buy mats; 22 px, 6 px
    apart) from the panel's right edge (4 px margin) and gives the note box everything between them (8 px gap) and
    the quantity box: 222 px without the buy icons, 166 px with them (was 130 / 100).
  - `UI/Window.lua` (changed): `detailPanel.requestButton` is a Button with an icon texture built like the buy icons
    (highlight, `SetMotionScriptsWhileDisabled`, tooltip with reason); `refreshDetail` places it from the layout.
  - `tests/test_*` for `RequestRowLayout` (exists from 132): update + overlap assertions for both states.
  - `Locales/deDE.lua`: tooltip line.
- Data shape change: none. Message shape change: none.

## Tasks
- [x] T1 (S): `RequestRowLayout` with the icon rect; overlap test for with/without buy icons. Verify: offline.
- [x] T2 (S): icon button + tooltip + disabled reason; placement from the layout. Verify: in game with and without
  Auctionator, German client.
- [x] T3 (S): docs. Verify: README/CHANGELOG/doc.md.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: Auctionator not loaded -> buy icons hidden, request icon and note box fill the row, no gap/overlap. Pinned by: T1.
2. RF2: Disabled state (nobody knows the recipe) -> icon greyed (desaturated), tooltip still shows (disabled buttons
   get no OnEnter unless `SetMotionScriptsWhileDisabled(true)`). Pinned by: T2.
3. RF3: Sharing not accepted yet -> click opens the sharing question as before (`UI.RequireSharing`). Pinned by: T2.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged.
- [x] Stored data: unchanged.
- [x] Trust model: n/a.
- [x] Localization: tooltip lines enUS/deDE; "Request"/"Anfragen" kept as tooltip title.
- [x] Load order: unchanged.
- [x] Packaging: unchanged.
- [x] UI layout: `RequestRowLayout` rectangles + overlap test in both states; icon with tooltip.
- [x] 3D models: n/a.
- [x] Tests: `RequestRowLayout` overlap test (both states).
- [x] Docs: README, CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-16: "on the recipe list replace the Anfragen button" = the Request button of the Recipes tab detail panel
  (the only Request button there; the rows have none).
- 2026-12-16: icon = the Orders flap's crate (`INV_Crate_01`): a request makes an order, and the same picture ties the
  two together. The sharing state does not disable the icon (a click asks for sharing, as the button did), so only
  "nobody knows it" is a disabled reason. Enter in the note box never requested; nothing to keep there.

## Open questions
- none
