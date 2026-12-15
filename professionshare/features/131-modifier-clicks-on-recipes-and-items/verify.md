# 131 Modifier clicks on recipes and items: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> not recorded (suite green at fbda4fd per last release)
Result after work:    `luajit tests/run.lua` -> 640 passed, 0 failed (2026-12-15 17:33)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | one decision helper, handled -> plain action skipped | test_click_action (12 cases); call sites READ-ONLY | OFFLINE | 640 passed, 0 failed | pass (logic) | 2026-12-15 |
| R2 | Shift+Left with open chat -> link inserted (S1-S9) | in-game steps 1-8 | NOT-VERIFIED | needs user | | |
| R3 | Shift+Left, no chat, AH search shown -> plain name in box | test "chat-link modifier links into an open chat box first", "search text is the plain name"; in-game step 9 | NOT-VERIFIED | logic OFFLINE; client box needs user | | |
| R4 | Ctrl+Left/Right on equippable -> Dressing Room, else plain | tests "dressing-room modifier ..."; in-game step 10 | NOT-VERIFIED | logic OFFLINE; client needs user | | |
| R5 | plain clicks unchanged | in-game step 11 | NOT-VERIFIED | needs user | | |
| R6 | uncached item -> "[Name]" inserted, no error | Model.ChatText fallback; in-game step 12 | READ-ONLY | | | |
| R7 | MailCompose bag hook never fires from our windows | READ-ONLY: our code never calls HandleModifiedItemClick | READ-ONLY | grep HandleModifiedItemClick: only MailCompose hook | | |
| R8 | tooltip hint line | in-game step 13 | NOT-VERIFIED | needs user | | |
| R9 | Shift on player name -> name into chat, else /who | tests "player name ...", "/who query ..."; in-game step 14 | NOT-VERIFIED | logic OFFLINE; client needs user | | |
| RF1 | uncached item | = R6 | READ-ONLY | | | |
| RF2 | MailCompose open + Shift on our reagent | in-game step 15 | NOT-VERIFIED | | | |
| RF3 | peer text with escape codes never reaches chat/AH box | SearchText strips codes (test), ChatText uses ChatSafe | OFFLINE | test "search text is the plain name" | pass | 2026-12-15 |
| RF4 | plain icon click still whispers | in-game step 11 | NOT-VERIFIED | | | |
| RF5 | plain right-click on a recipe icon does nothing new | in-game step 11 | NOT-VERIFIED | | | |

## In-game checklist (things only the user can do)
Setup: game restart (two new files in the TOC), `/console scriptErrors 1`, `/ps`.
- [ ] 1. Recipes tab: press Enter (chat open), Shift-click a recipe icon -> recipe link in chat; Shift-click the recipe name -> same.
- [ ] 2. Detail panel: Shift-click the big icon/title -> recipe link; Shift-click a reagent line -> item link.
- [ ] 3. Orders tab: Shift-click an order's icon and its row text -> recipe link (no row select, no whisper).
- [ ] 4. Available tab, Offers / Keys / Found recipes: Shift-click icon or row -> item / recipe link.
- [ ] 5. Order window (chat icon of an order): Shift-click the recipe icon top left -> link.
- [ ] 6. Mailbox, order mail compose: Shift-click an item line -> link, the line is NOT put into / taken out of the mail.
- [ ] 7. Lockbox panel at the mailbox (if turned on): Shift-click a lockbox icon -> link, selection unchanged.
- [ ] 8. Cooldown grid: Shift-click a tile -> craft link, no whisper.
- [ ] 9. Auction House Browse tab open, chat closed: Shift-click a recipe and a reagent -> name in the AH search box (press Search yourself).
- [ ] 10. Ctrl-click (left and right) a recipe that makes armour/weapon and a reagent line of such an item -> Dressing Room opens; Ctrl-click on cloth/potion -> normal click.
- [ ] 11. Without modifiers: recipe icon whispers a crafter, row selects, reagent +/- works, order right-click menu opens; plain right-click on a recipe icon does nothing.
- [ ] 12. A never-seen item (fresh login): Shift-click its reagent line -> "[Name]" or link, no Lua error.
- [ ] 13. Hover recipe icon / reagent line / offer: last grey line "Shift-click: link" (plus "Ctrl-click: preview" for wearables).
- [ ] 14. Detail panel crafter line: Shift-click with chat open -> name inserted; chat closed -> /who result for that player.
- [ ] 15. Mail compose open AND Recipes window open: Shift-click a reagent in the Recipes window -> chat link only, nothing added to "Items to send".

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
