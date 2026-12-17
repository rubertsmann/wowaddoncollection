# 152 Rallying Horn battle item: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 747 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 758 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Catalog entry `rallyingHorn`, group `duel`, kind `battle` (no `wound`), price `30 * COIN`, name ... | test_items catalog guard + price test, locale test | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R2 | In a duel: `context.Boost("self", "atk", 2)` with the `boost` event (existing animation plan). | test_duel "Rallying Horn and Stoneskin Flask raise a stage by 2" | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R3 | Refused with a new reason `maxStage` when the active companion's attack is already at ... | test_duel horn/flask test: refused "limit" at the limit (existing reason and text "Already at +3.") | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R4 | Outside a duel: refused with `duel` (it is not a heal/revive item), and it is not in the Abilities ... | test_more_items "the duel-only battle items are refused outside a duel and are not on the Items tab" | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R5 | Counts toward `Duel.ITEMS_PER_FIGHT`. | shared battle-item path (test_duel "three battle items per side") | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF1 | At limit-1 the horn gives +1 and is still used (not refused); the event says st = 1 | test_duel horn test: limit-1 gives st = 1 | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF2 | Inventory Use button for a non-wound battle item | test_more_items duel-only test: Use refused "duel", kept | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF3 | Three horns in one fight then a fourth | test_duel "three battle items per side" (the limit is item-independent) | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |

## In-game checklist (things only the user can do)
- [ ] Duel, Items > Rallying Horn: the attack arrow shows +2; the next Attack hits harder.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
