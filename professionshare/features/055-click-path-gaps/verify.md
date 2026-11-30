# 055 Click path gaps: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 423 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 424 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Drop alerts survive the window opening; button lists them, Clear empties | `test_load` "load: all TOC files ..." (WINDOW_OPENED keeps 1 alert, DropsButtonShown true, Drops.ClearAlerts -> 0 and hidden); menu/tooltip look in game | OFFLINE (logic) / NOT-VERIFIED (look, menu) | 424 passed | pass offline | 2026-11-28 |
| R2 | Unread chat order always listed | `test_order_chat` "order rows: an order with unread chat is listed whatever the filter and finished state (RF1)" | OFFLINE | 424 passed | pass | 2026-11-28 |
| R3 | Minimap open with news -> Orders tab | `UI.Toggle` code path; `test_load` only proves it does not error (stub frames always count as shown) | READ-ONLY | UI/Window.lua `UI.Toggle` | needs game | 2026-11-28 |
| R4 | No "ticked" texts; deDE complete | `test_locale_files` (every used key translated, every deDE key used) | OFFLINE | 424 passed | pass | 2026-11-28 |
| R5 | Order window action row + crafter whisper | `test_load`: withdraw, claim, whisper through `OrderWindow.RunAction`; rules from `Model.OrderRow` (same as the rows); look in game | OFFLINE (logic) / NOT-VERIFIED (look, icon of Whisper) | 424 passed | pass offline | 2026-11-28 |
| RF1 | Finished + filtered order with unread chat listed; hidden once read | `test_order_chat` RF1 test | OFFLINE | 424 passed | pass | 2026-11-28 |
| RF2 | Looter name escaped in labels, raw name as whisper target | `dropAlertLabels` escapes item and name; `whisperLooter` uses `alert.from` | READ-ONLY | UI/Window.lua | pass (reasoned) | 2026-11-28 |
| RF3 | Action on an order closed meanwhile | `Model.OrderRow` flags (OFFLINE, RF1 test: canDone/canCancel false on a done order); Orders methods refuse closed orders | OFFLINE | 424 passed | pass | 2026-11-28 |
| RF4 | No MenuUtil: left click whispers newest, right click clears | fallback branch in the drops button | READ-ONLY | UI/Window.lua | Forever has MenuUtil | 2026-11-28 |

## In-game checklist (things only the user can do)
- [ ] `/reload`, `/console scriptErrors 1`. Dev build: Debug tab > Dev tools > a fake incoming recipe drop (or wait for a real one). Window closed: minimap letter shows. Open the window: top left **Recipe drops (1)**; hover lists item, looter, age; click -> menu "Whisper <name>: <item>" opens a whisper with the item link; **Clear** hides the button and the minimap letter.
- [ ] Fake order chat on a finished order (`/psd fake order`, claim, mark done, then a message from the fake requester): Orders tab with filter "I can craft" and "Show finished" off still lists it with the chat count.
- [ ] Window closed, something new on the board (badge number): click the minimap button -> the window opens on **Orders**.
- [ ] Mail tab with an empty queue: the status line names the bag and letter icons. Settings > Auctionator section: names the coin icon.
- [ ] Order window (chat icon of a row): seven icons right of the tabs, greyed out where the row's are; Withdraw / I'll craft it change the status at once; the speech bubble whispers the requester (or a crafter); crafter names in Overview highlight on hover and whisper on click (your own name is grey and does nothing).

## Accepted gaps
- none yet
