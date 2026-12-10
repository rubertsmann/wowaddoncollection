# 090 Companion duels: rules engine and modular moves: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 398 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 415 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | see spec.md | test_duel "new duel builds full-health duelists..." | OFFLINE | 350 health for vit 100, four base moves | pass | 2026-12-09 |
| R2 | see spec.md | "new duel...", "the faster first duelist starts..." | OFFLINE | turn order by spd, tie a | pass | 2026-12-09 |
| R3 | see spec.md | "illegal actions are refused...", "switching uses the turn..." | OFFLINE | 8 refusal codes, state unchanged (item effects themselves: 095) | pass | 2026-12-09 |
| R4 | see spec.md | "a faint needs a free replacement...", "the last faint wins, forfeit..." | OFFLINE | replace phase, ko, forfeit | pass | 2026-12-09 |
| R5 | see spec.md | "the same seed and turn give the same rolls", "two engines fed the same actions..." | OFFLINE | checksums equal every step | pass | 2026-12-09 |
| R6 | see spec.md | "move registry guard" | OFFLINE | guard + duplicate/bad id refused + type moveset hook | pass | 2026-12-09 |
| R7 | see spec.md | "attack damage...", "block cuts...", "block is not allowed twice", "stages clamp..." | OFFLINE | 85-100, blocked 22-25, repeat, limit | pass | 2026-12-09 |
| R8 | see spec.md | "the turn limit goes to the higher health share" | OFFLINE | why = turns, winner a | pass | 2026-12-09 |
| R9 | see spec.md | "balance, equal duelists faint after 3 to 5 hits" (DUEL_BALANCE=1 prints it) | OFFLINE | hits per faint 4.27 | pass | 2026-12-09 |
| R10 | see spec.md | skill dry run: throwaway move `bite` + type moveset + locale + test added by the skill alone, then reverted | OFFLINE | 416 passed, 0 failed with it; 415 passed after revert | pass | 2026-12-09 |
| RF1 | see spec.md | "switching uses the turn..." (no block carried) | OFFLINE | blocked = nil after switch | pass | 2026-12-09 |
| RF2 | see spec.md | "both sides out at once is a draw" | OFFLINE | winner draw | pass | 2026-12-09 |
| RF3 | see spec.md | "attack damage..." extreme stats 1e6 vs 1 | OFFLINE | integer, >= 1, <= health | pass | 2026-12-09 |
| RF4 | see spec.md | "two engines fed the same actions..."; engine iterates with ipairs/fixed key lists only | OFFLINE | equal checksums | pass | 2026-12-09 |
| RF5 | see spec.md | "a failing move leaves the state unchanged" | OFFLINE | reason move, checksum unchanged | pass | 2026-12-09 |

## In-game checklist (things only the user can do)
- [x] With 094 (user QA 2026-12-10 11:39, "works fine"): the move icons show (Ability_Warrior_DefensiveStance is new to the addon; the others are already used).

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
