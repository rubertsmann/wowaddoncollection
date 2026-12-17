# 159 Mystery Tome item: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 747 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 758 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Catalog entry `mysteryTome`, group `spellbooks`, listed in the Shop (not `unlisted`), new kind ... | test_items catalog guard + price test, locale test | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R2 | `Items.EFFECTS.bookBox` rolls the rarity by the weights, then a random non-boss, non-retired ... | test_more_items "the Mystery Tome rolls the rarity by its weights ..." | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R3 | The result shows: chat line with the book's name in its rarity colour and the existing rarity ... | ShopView.Use: chat + status line with the book name in its rarity colour; no sparkles | READ-ONLY | code read; in game NOT-VERIFIED | open | 2026-12-17 |
| R4 | Boss books and legendaries are never rolled. | test_more_items tome test: 200 rolls, never boss/legendary/retired | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R5 | Expected value stays below the price: 0.75*100 + 0.2*300 + 0.05*800 = 175 < 200 (a test pins the ... | test_more_items tome test: expected value 175 < 200 | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R6 | The random roll is local (`math.random`); nothing is sent. | `math.random` by default (injectable), nothing sent | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF1 | The book stack is full (if books have a stack) | test_more_items tome test: full stack -> "stack", tome kept | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF2 | A rarity list that is empty (all retired) | `Items.MysteryBook` falls back to common when a rarity list is empty | READ-ONLY | code read | open | 2026-12-17 |
| RF3 | Book group shows the tome among unlisted books without a teach button confusion | the tome is kind `bookBox` (not spellbook): a normal Use button in the inventory, listed in the Shop items list under Spellbooks | READ-ONLY | code read; in game NOT-VERIFIED | open | 2026-12-17 |

## In-game checklist (things only the user can do)
- [ ] Buy a tome, Use: a chat line names a book; it is in the inventory and can be taught in Abilities.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
