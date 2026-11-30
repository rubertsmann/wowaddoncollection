# 064 Auctionator prices in mail compose: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 452 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 456 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Auctionator price source, nothing without it | tests/test_auction_price.lua (2 cases); the installed Auctionator 357 (Forever TOC 16001) has `Auctionator.API.v1.GetAuctionPriceByItemID(callerID, itemID)` (read from its files) | OFFLINE | 456 passed | pass; IN-GAME: user confirmed the prices in game ("Ingame it makes sense") | 2026-11-30 |
| R2 | value per stack | "mail compose: prices value each stack and sum the mail ..."; emulator with a stand-in Auctionator | OFFLINE | 456 passed; evidence/sim-prices.png | pass | 2026-11-30 |
| R3 | summary, lines without price | same test (mailValue 900, unpriced 2); emulator "Mail: 114g 30s" = sum of the Items to send lines | OFFLINE | 456 passed; evidence/sim-prices.png | pass | 2026-11-30 |
| R4 | money format | "mail compose: money reads 12g 30s 5c without zero units" | OFFLINE | 456 passed | pass; coin colours in game open (the simulator draws one colour per string) | 2026-11-30 |
| RF1 | Auctionator missing / API changed / error | "auction price: an error, a bad answer or no Auctionator give no price" | OFFLINE | 456 passed | pass | 2026-11-30 |
| RF2 | capped line valued by what goes in | value = count in the mail x price (ComposeView after the bag cap) | OFFLINE | 456 passed | pass | 2026-11-30 |
| RF3 | huge values | money test 987654321012 copper exact | OFFLINE | 456 passed | pass | 2026-11-30 |

## In-game checklist (things only the user can do)
- [x] With Auctionator (after an AH scan): Create mail shows a value on each line and "Mail: ..." at the bottom right. (user, 2026-11-30: "Ingame it makes sense")
- [ ] Without Auctionator (disabled): no values, no summary, no error.

## Accepted gaps
- none yet
