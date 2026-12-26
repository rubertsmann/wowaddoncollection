# 118 Dungeon boss moves: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 637 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 639 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | at most one move per boss, original version | `tools/boss_move_data.py` (one line per shipped boss); selection.md | OFFLINE | `172 boss moves; kinds: ...` | pass | 2026-12-11 |
| R2 | existing vocabulary, element and learner fit the boss | test_duel_catalog "stats stay in bounds ... vocabulary" over all 272 | OFFLINE | 639 passed, 0 failed | pass | 2026-12-11 |
| R3 | one legendary move per boss, bound to its type, `boss`/`dungeon` | test_duel_catalog "one legendary boss move per shipped dungeon boss ..." | OFFLINE | 639 passed, 0 failed | pass | 2026-12-11 |
| R4 | own names EN/DE | names built from kind nouns + short boss names; unique, <= 40 chars (same test); DE keys (locale test) | OFFLINE | 639 passed, 0 failed | pass | 2026-12-11 |
| R5 | catalog and balance tests pass | test_duel_balance "every boss move kind holds its own ..." (25-75%; full report 33-65%) | OFFLINE | `GG_TEST=duel_balance DUEL_BALANCE=full` | pass | 2026-12-11 |
| RF1 | not stronger than the same tier | same balance test | OFFLINE | 639 passed, 0 failed | pass | 2026-12-11 |
| RF2 | older build meets a boss move id | CleanMoves turns an unknown id into a base move; Items.SanitizePersisted drops an unknown book | READ-ONLY | DuelAbilities.CleanMoves, Items.SanitizePersisted | reasoned | 2026-12-11 |
| RF3 | no wiki text shipped | names = short boss name + own noun; descriptions per kind, own text | OFFLINE | Core/Data/BossMoveData.lua has no ability text | pass | 2026-12-11 |
| RF4 | not in the shop's legendary pool | test_duel_catalog (OfRarity, LearnableBy without boss moves) | OFFLINE | 639 passed, 0 failed | pass | 2026-12-11 |

## In-game checklist (things only the user can do)
- [ ] 1. `/ggd dungeon moves ragefire`: four lines; Oggleflint "Headbutt" and Taragaman "Searing Claw" from the catalog, Jergosh
  "Curse of Weakness" and Bazzalan "Envenomed Blade" as own moves (since 197).
- [ ] 2. `/ggd dungeon book ragefire 3`, then teach the book to a **humanoid** companion (Abilities): it learns
  "Curse of Weakness"; a non-humanoid is refused.
- [ ] 3. Use the move in a duel (`/ggd duel bot`): it does what its tooltip says, the icon looks right; German client:
  "Fluch der Schwäche".
- [ ] 4. A boss duel (`/ggd dungeon talk ragefire 1`, Fight): Oggleflint uses Headbutt.

## Accepted gaps
- none yet
