# 153 Stoneskin Flask battle item: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 747 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 758 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Catalog entry `stoneskinFlask`, group `duel`, kind `battle`, price `30 * COIN`, name "Stoneskin ... | test_items catalog guard + price test, locale test | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R2 | In a duel: `context.Boost("self", "def", 2)`. | test_duel "Rallying Horn and Stoneskin Flask ..." | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R3 | Refused with `maxStage` (from 152) at the defense stage limit. | test_duel horn/flask test: refused "limit" at the defense limit | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R4 | Outside a duel refused with `duel`; not in the Abilities Items tab. | test_more_items duel-only test | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R5 | Counts toward `Duel.ITEMS_PER_FIGHT`. | shared battle-item path | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF1 | A negative defense stage (lowered by the opponent) | test_duel flask test: -2 -> 0 | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF2 | Built before 152: the `maxStage` reason must exist; build 152 first or add it here | one shared helper (`stageUsable`) with the existing `limit` reason | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |

## In-game checklist (things only the user can do)
- [ ] Duel, Items > Stoneskin Flask: the defense arrow shows +2; the opponent's next hit is smaller.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
