# 158 Campfire Kit rest item: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 747 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 758 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Catalog entry `campfireKit`, group `care`, new kind `rest`, price `100 * COIN`, name "Campfire Kit" ... | test_items catalog guard + price test, locale test | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R2 | `Items.EFFECTS.rest` calls `Innkeeper.RestParty(AzeCaught.Party())` (the same rule as the ... | test_more_items "the Campfire Kit rests the party like an innkeeper ..." | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R3 | Refused with `nothingToRest` when every party companion is at full health with all needs full; ... | test_more_items kit test: "rested" (reason name) and "busy" | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R4 | Used from the Shop/Inventory Use button; the chat line names the companions rested and a care burst ... | ShopView.Use: status line + chat line + the innkeeper sound; no burst | READ-ONLY | code read; in game NOT-VERIFIED | open | 2026-12-17 |
| R5 | The item is removed only on success. | test_more_items kit test: kept on both refusals | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF1 | Party all full | test_more_items kit test | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF2 | Used during a duel | test_more_items kit test: busy refuses, nothing changed | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF3 | Kit and the innkeeper must give the same result (one helper; a test compares both) | one helper: the effect calls `Innkeeper.RestParty` | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |

## In-game checklist (things only the user can do)
- [ ] With a wounded or fainted party member away from an inn: Inventory > Campfire Kit > Use: chat line, rings full, needs full.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
