# 154 Throwing Caltrops battle item: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 747 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 758 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Catalog entry `caltrops`, group `duel`, kind `battle`, price `25 * COIN`, name "Throwing Caltrops" ... | test_items catalog guard + price test, locale test | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R2 | In a duel: `context.Damage(40, { element = "physical" })` with the user's attack against the ... | test_duel "Throwing Caltrops hit with power 40, halved by a block" (85..100 with equal stats; block halves) | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R3 | Usable whenever the duel lets the side act (no extra refusal beyond the shared ones). | no `usable`: only the shared refusals apply (test_duel caltrops test uses it on turn 1) | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R4 | Outside a duel refused with `duel`. | test_more_items duel-only test | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R5 | Counts toward `Duel.ITEMS_PER_FIGHT`. | shared battle-item path | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF1 | The hit faints the opponent's last duelist | test_duel caltrops test: last duelist at 5 hp -> winner a | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF2 | Counter status on the target | READ-ONLY: the hit goes through `context.Damage`, which answers a counter for every hit (moves and items alike) | READ-ONLY | code read | open | 2026-12-17 |
| RF3 | Balance: power 40 > base Attack 28 but costs an item slot; 3 caltrops = 75 AzeCoin | decision (spec): power 40, 3 per fight = 75 AzeCoin | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |

## In-game checklist (things only the user can do)
- [ ] Duel, Items > Throwing Caltrops: the opponent takes a hit with the physical animation.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
