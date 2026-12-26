# 127 Auto-consume care items and energy drink: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 657 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 663 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | used before critical, no streak/heart loss | test_auto_care "a need about to turn critical uses an owned item" | OFFLINE | 663 passed, 0 failed | pass | 2026-12-14 |
| R2 | one item per need, catalog order, Feast for both | test_auto_care "one Feast fills hunger and thirst" | OFFLINE | same run | pass | 2026-12-14 |
| R3 | none / asleep / no such need / read-only | test_auto_care "nothing for a sleeping companion..." | OFFLINE | same run | pass | 2026-12-14 |
| R4 | care stack 100, sanitizer | test_auto_care "care items stack to 100"; test_items catalog guard | OFFLINE | same run | pass | 2026-12-14 |
| R5 | Energy Drink | test_auto_care "an Energy Drink keeps the companion awake"; test_items prices | OFFLINE | same run | pass | 2026-12-14 |
| R6 | chat line + panel burst | in-game checklist 2 | NOT-VERIFIED | needs the user in game | | |
| RF1 | Feast for both needs | R2 test | OFFLINE | same run | pass | 2026-12-14 |
| RF2 | asleep: nothing used | R3 test | OFFLINE | same run | pass | 2026-12-14 |
| RF3 | undead: no Feast for thirst | R3 test | OFFLINE | same run | pass | 2026-12-14 |
| RF4 | drink before the Sleeping Bed | R5 test | OFFLINE | same run | pass | 2026-12-14 |
| RF5 | two companions, one item | test_auto_care "two companions low, one item" | OFFLINE | same run | pass | 2026-12-14 |

## In-game checklist (things only the user can do)
- [ ] 1. `/reload`, Shop at an innkeeper (or `/ggd shop`) > Care: the Energy Drink shows with a drink icon (not a question mark), price 1 AzeCoin.
- [ ] 2. Own a Squeaky Toy; let an active companion's affection fall toward critical (or wait): at the critical
      line a chat line "<name> used Squeaky Toy." appears, the bar jumps to full, the panel shows a pink burst.
- [ ] 3. Buy care items up to 100: the 101st is refused ("stack").

## Accepted gaps
- none
