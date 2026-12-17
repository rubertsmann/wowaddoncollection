# 157 Heart Locket trinket: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 747 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 758 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Catalog entry `heartLocket`, group `trinkets`, kind `trinket`, `trinket = "heartGuard"`, `stack = ... | test_items catalog guard + price test, locale test | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R2 | In `loseHeartsToNeglect` (`Core/Minigames/AzeCaught.lua:2077`): while worn, the first loss of a ... | test_more_items "the Heart Locket keeps the first neglect heart ..." | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R3 | A blocked loss is written to the heart history (reason `locket`, delta 0 or a marked row) so the ... | test_more_items locket test: ledger row r = heartLocket, d = 0; the history row shows the item name | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R4 | The per-companion day mark is stored (`companion.locketDay`, a UTC day number) and sanitised on ... | test_more_items locket test: `locketDay` set, garbage dropped on load | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| R5 | Hearts gained (medallion, care) are not touched. | READ-ONLY: the guard is only in `loseHeartsToNeglect`; gains go through `changeHearts` unchanged | READ-ONLY | code read | open | 2026-12-17 |
| RF1 | Loss of 2 hearts in one tick (long offline neglect): only one is blocked | test_more_items locket test: 2 losses, 1 kept | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF2 | Garbage `locketDay` in SavedVariables (string, huge) | test_more_items locket test: locketDay "x" dropped | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |
| RF3 | Day boundary in UTC, not local time, so the result matches the weekly tasks | test_more_items locket test: `Wallet.DayOf` (UTC days), next day keeps again | OFFLINE | 758 passed, 0 failed | pass | 2026-12-17 |

## In-game checklist (things only the user can do)
- [ ] Wear the locket, let a companion's need go critical until a heart is lost: the hearts history shows a "Heart Locket" row with 0 and the heart count is unchanged for the first loss of the day.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
