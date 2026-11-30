# 055 Click path gaps: spec

- Status: verifying
- Created: 2026-11-28
- Target version: next
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Every notification leads to a place in the window where the player can act on it, and every help text describes the
current controls.

## Requirements
- R1: Recipe-drop alerts (drops I can learn) are no longer cleared by opening the window. While any exist, the main
  window shows a "Recipe drops (n)" button in its top bar: hover lists the drops (item, looter, age), click opens a menu
  with one "Whisper <looter>" entry per drop and "Clear". Clear empties the alerts and the minimap letter icon.
- R2: An order with unread chat for me is always listed on the Orders tab, whatever the filter and "Show finished".
- R3: Opening the window from the minimap button while orders/chat/mail news is unseen (count > 0) shows the Orders tab.
- R4: The Mail tab's empty-queue status and the options page's Auctionator hint describe the row icons / right-click
  menu, not "ticked" orders (enUS + deDE).
- R5: The order window has an action row (I'll craft it, Withdraw, Mark done, Cancel order, Mail the reagents, Mail the
  item, Whisper) with the same enabled rules as the order row; the "Who knows the recipe" names whisper on click.

## Non-goals
- No persistent storage of drop alerts across /reload (they stay session memory as before).
- No Craft button in the order window (it needs a secure button; it stays in the Orders top bar).

## Design
- `Core/View/Model.lua` (changed): `Model.OrderRow(store, orderBoard, order, myName, chatSeen)` builds one OrderRow
  (extracted from BuildOrderRows); BuildOrderRows lists closed orders too and keeps a row when the filter passes OR
  `unreadChat > 0`. The drops button reads `RecipeDrops.alerts` directly.
- `Core/Game/Drops.lua` (changed): no clearing on WINDOW_OPENED; new `Drops.ClearAlerts()` (alerts + minimap notice +
  DATA_CHANGED "drops").
- `UI/Window.lua` (changed): drops button + menu in the top bar; `UI.Toggle` selects "orders" on open when
  `noticeState.count > 0`; `UI.RunOrderAction`, `UI.Whisper`, `UI.OrderContactWhisper` exported for the order window;
  stale text reworded.
- `UI/OrderWindow.lua` (changed): icon action row next to the tab buttons, crafter buttons under the overview text.
- `UI/Alerts.lua` (changed): reworded Auctionator hint.
- `Locales/deDE.lua` (changed): new / reworded strings.
- Data shape change: none. Message shape change: none.

## Tasks
- [x] T1 (S): Model.OrderRow + unread-chat rows always listed. Verify: new test in `tests/test_order_chat.lua`.
- [x] T2 (S): Drops: no clearing on window open, Drops.ClearAlerts. Verify: `test_load` drop block updated.
- [x] T3 (M): Window drops button + menu; Toggle opens Orders on news. Verify: `test_load` builds and toggles.
- [x] T4 (M): Order window action row + crafter whisper. Verify: `test_load` opens the window and runs an action.
- [x] T5 (S): Reworded texts enUS/deDE. Verify: `test_locale_files`.
- [ ] T6 (S): in game: each path once. Verify: user.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a finished order with unread chat under filter "can" -> listed; once read and filtered out -> gone. Pinned by: T1
2. RF2: the drop menu's looter name is peer text -> escaped in labels; whisper target is the raw canonical name. Pinned by: T3 (read-only)
3. RF3: an action in the order window on an order that became closed meanwhile -> button disabled after refresh, Orders method refuses anyway. Pinned by: T4
4. RF4: client without MenuUtil -> drops button left-click whispers the newest looter, right-click clears. Pinned by: T3 (read-only)

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged, no message change.
- [x] Stored data: `Store.SCHEMA` unchanged; nothing new stored.
- [x] Trust model: looter names / order fields are peer text: escaped for display (Utility.Escape / Model rows), raw only as whisper target.
- [x] Localization: new strings through Text, deDE added.
- [x] Load order: no new files.
- [x] Packaging: no new files.
- [x] Tests: test_order_chat (RF1), test_load (window paths).
- [x] Docs: CHANGELOG Unreleased, doc.md, docs/status.md.

## Decisions (user answers and design choices, newest last)
- 2026-11-28: user: "all seem fitting implement in one feature" (the five gaps of the click-path review).
- 2026-11-28: drop alerts get a top-bar button instead of a new Misc Items mode (smallest change that keeps them actionable).
- 2026-11-28: R3 only on opening from the minimap / slash toggle, not when switching tabs.

## Open questions
- none
