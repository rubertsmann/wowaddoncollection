# 150 Greater Healing Draught battle item: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 742 passed, 3 failed (only the three expected item lists, updated in this feature)
Result after work:    `luajit tests/run.lua` -> 747 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Catalog entry `greaterDraught`, group `duel`, kind `battle`, `wound = "heal"`, price `50 * COIN`, ... | test_items catalog guard + price test (`greaterDraught = 50`), locale test | OFFLINE | 747 passed, 0 failed | pass | 2026-12-17 |
| R2 | In a duel it heals the active companion by `DuelMoves.GREATER_DRAUGHT_SHARE` (0.65) of its maximum, ... | test_duel "Greater Healing Draught heals 65% ..." | OFFLINE | 747 passed, 0 failed | pass | 2026-12-17 |
| R3 | Outside a duel it heals a wounded companion by 65% from Abilities > Items; refusals as ... | test_healing_items "a greater draught heals 65% up to full ..." | OFFLINE | 747 passed, 0 failed | pass | 2026-12-17 |
| R4 | It shows as an icon with its count in the Abilities view's Items tab, next to the Healing Draught. | test_load Items tab ids list (layout + overlap check); icon `INV_Potion_53` look needs the game | OFFLINE | 747 passed, 0 failed; icon NOT-VERIFIED in game | pass | 2026-12-17 |
| R5 | It counts toward `Duel.ITEMS_PER_FIGHT` and leaves the inventory only when the duel applied the ... | test_duel RF3 part; inventory removal is the shared battle-item path tested with the Healing Draught (test_items "duel use") | OFFLINE | 747 passed, 0 failed | pass | 2026-12-17 |
| RF1 | Outside heal on a fainted companion | test_healing_items greater draught test: "fainted", item kept | OFFLINE | 747 passed, 0 failed | pass | 2026-12-17 |
| RF2 | Healing Draught still heals 35% after the share refactor | test_healing_items greater draught test: draught 40 -> 75 | OFFLINE | 747 passed, 0 failed | pass | 2026-12-17 |
| RF3 | Duel at the 3-item limit | test_duel greater draught test: fourth item "items" | OFFLINE | 747 passed, 0 failed | pass | 2026-12-17 |

## In-game checklist (things only the user can do)
- [ ] Buy one in the Shop (at an innkeeper, or `/ggd shop`), start an NPC duel, Items > Greater Healing Draught: the active companion heals 65% (number over the bar).
- [ ] After a lost NPC duel (wounded, not fainted): Abilities > Items, click it: the health ring goes up 65%.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
