# 195 Boss signature moves: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.

Baseline before work: `luajit tests/run.lua` -> 882 passed, 0 failed
Result after work: 887 passed, 0 failed (run in parts: 2 balance + 760 others + 125 survivor)

| ID | Requirement / Review Focus | How verified | Level | Evidence | Result | Date |
|---|---|---|---|---|---|---|
| R1, R2 | 20 own moves, no twins | test_boss_signatures "each names a shipped boss ..." | OFFLINE | 887 passed | pass | 2026-12-26 |
| R3 | spin per hit, none when reduced | test_boss_signatures "Whirlwind spins ..." (the plan) | OFFLINE | 887 passed | pass | 2026-12-26 |
| R3 | the model really turns | `/ggd duel`, see below | NOT-VERIFIED | needs the user | | |
| R4, RF1, RF2 | revive once, the end wins | test_boss_signatures "Resurrection hits ..." | OFFLINE | 887 passed | pass | 2026-12-26 |
| R5, RF4 | old books and moves | test_boss_signatures "a move learned or a book kept ..." | OFFLINE | 887 passed | pass | 2026-12-26 |
| R6 | 25-75% each | test_duel_balance, `DUEL_BALANCE=full`: 38-70%, 40 fights per move | OFFLINE | 887 passed | pass | 2026-12-26 |
| R7 | overrides applied | `tools/boss_move_data.py --check` | OFFLINE | is current | pass | 2026-12-26 |
| RF3 | facing restored | syncActors after each action | READ-ONLY | UI/DuelView.lua | reasoned | 2026-12-26 |

## In-game checklist (dev copy, after `/reload`)
- [ ] 1. `/ggd dungeon moves scarlet`: Herod "Finishing Blow" (since 197 only the last two bosses keep an own move), Whitemane "Resurrection".
- [ ] 2. `/ggd duel book boss3975` (Whirlwind: nothing gives this book any more, owned ones still teach); teach it to a humanoid; use it in
  `/ggd duel bot`: the companion turns once per hit and faces the right way afterwards.
- [ ] 3. The same with Whitemane's book: after a companion fainted it returns with 35% health, only once.
- [ ] 4. The tooltips of a few signature moves fit their window; all icons draw.

## Accepted gaps
- none yet
