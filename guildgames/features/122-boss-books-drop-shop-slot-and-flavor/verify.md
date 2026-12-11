# 122 Boss books: drop, shop slot and flavor: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 639 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 641 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | first win drops the boss's book once | test_dungeon_catch "boss books: the first win drops the boss's book once ..." | OFFLINE | 641 passed, 0 failed | pass | 2026-12-11 |
| R2 | slot 4 catalog legendary, slot 8 boss book, never mixed | test_book_shop "on a legendary day slot 8 offers a boss book ..." (700 days) | OFFLINE | 641 passed, 0 failed | pass | 2026-12-11 |
| R3 | flavor line EN/DE with shipped names | test_dungeon_catch (Flavor EN, DE, fallback); tooltips READ-ONLY | OFFLINE | 641 passed, 0 failed | pass (tooltips in game open) | 2026-12-11 |
| RF1 | slots 1-4 unchanged | test_book_shop "slots 1-4 offer what the four-book shop offered ..." | OFFLINE | 641 passed, 0 failed | pass | 2026-12-11 |
| RF2 | missing name -> fallback | Flavor test with a lost boss | OFFLINE | 641 passed, 0 failed | pass | 2026-12-11 |
| RF3 | older build loads a boss book id | Items.SanitizePersisted drops unknown ids | READ-ONLY | Core/Minigames/Items.lua SanitizePersisted | reasoned | 2026-12-11 |

## In-game checklist (things only the user can do)
- [ ] 1. Win a boss for the first time (`/ggd dungeon reset ragefire`, `/ggd dungeon talk ragefire 1`, Fight,
  `/ggd duel win`): chat "Oggleflint dropped a book: Tome: Oggleflint's Onslaught."; the book is in the bags.
- [ ] 2. Its tooltip (bags, Abilities) ends with "Learned from Oggleflint in Ragefire Chasm." (German client:
  "Erlernt von Flintauge in Der Flammenschlund" or the shipped German name).
- [ ] 3. A legendary shop day (`/ggd books legendary` previews the next one; `/ggd books 0` back): slot 4 a catalog legendary,
  slot 8 a boss book with the flavor line; buying it works (gold sparkles and a ring on its icon).

## Accepted gaps
- none yet
