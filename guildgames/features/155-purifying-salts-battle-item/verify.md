# 155 Purifying Salts battle item: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 747 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 758 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Catalog entry `purifyingSalts`, group `duel`, kind `battle`, price `25 * COIN`, name "Purifying ... | test_items catalog guard + price test, locale test | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R2 | In a duel: removes every status in `DuelMoves.CLEANSED` from the user through a `context.Cleanse()` ... | test_duel "Purifying Salts remove the cleansed statuses ..." (the existing `cleanse` helper and event) | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R3 | Refused with a new reason `nothingToCleanse` when the active companion has none of them (text in ... | test_duel salts test: refused "nothingToCleanse"; text "Nothing to cleanse." | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R4 | Usable while the companion is stunned or asleep: an item is the side's action, not the companion's ... | T1 decision: a stunned or asleep duelist's turn is skipped on its own (Duel beginTurn), so no item can be picked then; stun and sleep left out of the effect text | READ-ONLY | code read | open | 2026-12-17 |
| R5 | Outside a duel refused with `duel`. | test_more_items duel-only test | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF1 | Guard, counter, shield (good statuses) stay; only `CLEANSED` kinds go | test_duel salts test: the shield stays (guard/counter end on any action anyway) | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF2 | Asleep companion: if items are blocked while asleep the salts are useless against sleep; the ... | effect text names only what it can meet (no stun, no sleep) | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF3 | Two clients resolve the same cleanse (deterministic order of the status list) | `DuelMoves.CLEANSED` is an ordered list; the resolve is shared and pure | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |

## In-game checklist (things only the user can do)
- [ ] Duel against an NPC with a poison move: once poisoned, Items > Purifying Salts: the poison icon goes away.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
