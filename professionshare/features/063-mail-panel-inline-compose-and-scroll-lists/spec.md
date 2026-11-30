# 063 Mail panel inline compose and scroll lists: spec

- Status: verifying
- Created: 2026-11-30
- Target version: next minor (with 062)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
The mailbox order panel keeps one fixed size: the filters are one multiselect dropdown, the mail list scrolls, and the
compose view opens as an overlay inside the panel instead of a second window.

## Requirements
- R1: The five filter checkboxes become one multiselect dropdown ("Show: ..."), same keys and stored setting
  (`db.ui.mailPanelFilter`). Clients without menu dropdowns get a button that cycles default / everything.
- R2: The mail list has a fixed height and scrolls (mouse wheel and scroll bar); every row is reachable in the panel
  (no "n more on the Mail tab" cut-off).
- R3: "Create mail" opens the compose view as an overlay inside the panel (covers the list, same panel size); a back
  button returns to the list. No separate window.
- R4: In the compose view Mats and Crafted share one scroll area of fixed height; "Items to send" has its own fixed
  height scroll area and is always shown; hint and the Create/Send button stay below at a fixed place.
- R5: Behaviour of compose (selection, tree, shift-click, Create Mail / Send) unchanged.
- R6: Collapsing the panel hides the overlay too.

## Non-goals
- Changes to the Mail tab of the main window.
- New filter keys.

## Design
- `UI/MailPanel.lua` (changed): filter dropdown (`WowStyle1FilterDropdownTemplate`, checkbox menu), rows in a
  `UIPanelScrollFrameTemplate` scroll area with pooled rows, fixed panel height; `MailPanel.CreateScrollArea(parent,
  width, height)` helper shared with the compose view; `MailPanel.Frame()` unchanged.
- `UI/MailCompose.lua` (changed): the frame is a child overlay of the panel (opaque background, above the rows,
  mouse enabled), back button, two scroll areas.
- `Locales/deDE.lua`: new / removed strings.
- Data shape change: none. Message shape change: none. Pure logic: unchanged (`Model.MailPanelFilter` etc.).

## Tasks
- [x] T1 (M): MailPanel: dropdown, scroll list, fixed height. Verify: emulator screenshot, 0 Lua errors.
- [x] T2 (M): MailCompose as overlay with two scroll areas and back button. Verify: emulator screenshot (Corruption,
  everything expanded), 0 Lua errors.
- [x] T3 (S): strings, docs (061 doc, README, CHANGELOG). Verify: locale test, read.

## Review Focus
1. RF1: overlay open, mail sent -> overlay closes, list shows the row greyed. Pinned by: T2 (emulator send).
2. RF2: list scrolled down, rows disappear (filter change) -> scroll offset clamped, no blank list. Pinned by: T1.
3. RF3: mailbox closed while the overlay is open -> both hide, next visit shows the list. Pinned by: T2.
4. RF4: clicks on the overlay do not reach the rows under it. Pinned by: T2 (mouse enabled, higher level).

## Cross-cutting checklist
- [x] Protocol: unchanged.
- [x] Stored data: unchanged (same `mailPanelFilter`, `mailPanelCollapsed`).
- [x] Trust model: unchanged; names escaped as before.
- [x] Localization: new strings in deDE, stale ones removed (locale test).
- [x] Load order: unchanged (MailCompose after MailPanel).
- [x] Packaging: no new file.
- [x] Tests: suite stays green (UI only; layout verified in the emulator).
- [x] Docs: 061 doc.md, README, CHANGELOG.

## Decisions
- 2026-11-30: compose as inline overlay in the panel; filters as multiselect dropdown; list, Mats/Crafted and Items to
  send in fixed-height scroll areas, Items to send always visible. (user)

## Open questions
- none
