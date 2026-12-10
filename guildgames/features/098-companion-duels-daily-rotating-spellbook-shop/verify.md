# 098 Companion duels: daily rotating spellbook shop: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 506 passed, 0 failed (after 097)
Result after work:    `luajit tests/run.lua` -> 511 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | 4 offers per UTC day, rarities, legendary 1/7, same for everyone, no repeats | test_book_shop "same day same offers ...", "legendary about 1 in 7 ..." | OFFLINE | 511 passed | pass | 2026-12-10 |
| R2 | prices 100/300/800/2000, funds | test_book_shop "buy once per day ..." | OFFLINE | 511 passed | pass | 2026-12-10 |
| R3 | once per character per day, resets with the day | test_book_shop "buy once per day ..." | OFFLINE | 511 passed | pass | 2026-12-10 |
| R4 | Shop sections, 4 rows, countdown, status after a buy | test_load window flow (books section, buy, once a day); in-game steps 1-3 | OFFLINE (flow) / IN-GAME | 511 passed; user QA 2026-12-10 | pass | 2026-12-10 |
| R5 | legendary star until the Shop is opened that day | test_book_shop "the legendary badge ..."; in-game step 4 | OFFLINE | 511 passed (star look not reported) | pass offline | 2026-12-10 |
| R6 | clean UI: icons, Sold mark, clock, glow, star | test_load "spellbook shop does not overlap (items, books 0-4 offers, sold and unsold)"; in-game steps 2-4 | OFFLINE (rects) / IN-GAME | 511 passed; user QA 2026-12-10 | pass | 2026-12-10 |
| RF1 | buy after midnight on yesterday's card -> "The offer changed." | test_book_shop refusal "changed"; the view buys for `shownDay` and redraws at the new day | OFFLINE | 511 passed | pass | 2026-12-10 |
| RF2 | only known, not retired abilities offered | test_book_shop "... retired abilities are never offered" | OFFLINE | 511 passed | pass | 2026-12-10 |
| RF3 | yesterday's stored marks count as none; bad data dropped | test_book_shop "buy once per day ..." (sanitize) | OFFLINE | 511 passed | pass | 2026-12-10 |

## In-game checklist (things only the user can do)
Restart the game first (new files in the TOC), dev build.
- [x] 1. AZEcaught > Shop: "Items" / "Spellbooks" switch at the top with the pool beside it; Items is the old list.
- [x] 2. Spellbooks: clock with "New books in 5h 12m", 4 rows (ability icon in rarity border, element icon, name in rarity colour, element - rarity, price with coin); a warning sign on a book none of your companions can learn; tooltips; nothing overlaps (German too).
- [x] 3. Buy a book: the row shows the green tick (Sold), the status line "Bought Tome: ...", the Abilities tab glows; the book is in Abilities and Inventory; Buy again is not possible.
- [ ] 4. `/ggd books legendary`: the 4th row is a legendary; the gold star sits on the Shop tab (after a /reload or tab change) and on the Spellbooks switch; opening the Shop removes the tab star. `/ggd books 0` back to today.
- [ ] 5. `/ggd duel icons`: 0 missing (includes the book shop icons).

## Accepted gaps
- Checklist 4 (legendary star look) and 5 (`/ggd duel icons`): accepted open by the user on 2026-12-10 ("cleanup - works fine looks good"); offline tests cover the logic.
