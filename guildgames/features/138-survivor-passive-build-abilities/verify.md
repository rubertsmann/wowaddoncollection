# 138 Survivor passive build abilities: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 758 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 769 passed, 0 failed (with feature 161)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | three groups, existing items regrouped | test_survivor "survivor groups: at most five ..." (13 / 11 / 11) | OFFLINE | 769 passed | pass | 2026-12-17 |
| R2 | caps 5 / 5 / 5, full group offers owned only | same test | OFFLINE | 769 passed | pass | 2026-12-17 |
| R3 | every upgrade gated, nothing else | test_survivor "every upgrade is gated by what it upgrades, nothing else is" | OFFLINE | 769 passed | pass | 2026-12-17 |
| R4 | heal fallback adds no item | test_survivor "the heal fallback heals 25 and adds no ability" | OFFLINE | 769 passed | pass | 2026-12-17 |
| R5 | ten abilities do what the table says | test_survivor_abilities (6 standoff tests) | OFFLINE | 769 passed | pass (revenge without push: DEVIATION) | 2026-12-17 |
| R6 | undying once, with level-up and two lethal hits | test_survivor_abilities "undying raises the tower once per run ..." | OFFLINE | 769 passed | pass | 2026-12-17 |
| R7 | balance: runs end, return +5 at most, passive-first parity | test_survivor_balance (40 seeds); evidence/baseline.txt, evidence/after.txt (200 seeds) | OFFLINE | longest 18:37; best return 0.999 -> 0.947 | partial: parity NOT met (passive-first median 0:32 vs 1:19), spec Q1 | 2026-12-17 |
| R8 | HUD three rows, card corner + slots | test_games_ui "survivor shows three rows ..."; look in game | NOT-VERIFIED | layout needs the in-game look | open | |
| R9 | effects | code read; in game | NOT-VERIFIED | needs the in-game checklist | open | |
| R10 | replay | test_survivor_abilities "the same seed and picks replay ..." | OFFLINE | 769 passed | pass | 2026-12-17 |
| RF1 | vitality fallback breaks the cap | R4 row | OFFLINE | 769 passed | pass | 2026-12-17 |
| RF2 | undying with pending level-ups / two hits | R6 row | OFFLINE | 769 passed | pass | 2026-12-17 |
| RF3 | blasts during the enemy loop | blasts run after the loop (code); retribution/revenge tests count one blast | OFFLINE | 769 passed | pass | 2026-12-17 |
| RF4 | a tower outlives the frenzy | test_survivor_balance (every run ends); found and fixed: revenge push lock (DEVIATION) | OFFLINE | 769 passed | pass | 2026-12-17 |
| RF5 | empty or duplicate cards | test_survivor heal test, 60 random mixed builds | OFFLINE | 769 passed | pass | 2026-12-17 |

## In-game checklist (things only the user can do)
- [ ] `/reload`, Games > Survivor, free run (stake 0). Level-up cards: a coloured corner top left (hover: Attack /
      Upgrade / Passive effect) and "2/5"-style slots top right on new abilities; nothing overlaps the card text.
- [ ] Icons show as pictures (not a colour square): Venom spikes, Bramble ring, Siphon, Bulwark, Retribution,
      Overgrowth, Revenge, Last stand, Frost aura, Undying, and the Heal card.
- [ ] Take thorns, then venom and bramble when offered: monsters near the tower tint green, the thorns aura is wider.
- [ ] Take barrier, then retribution: when the barrier breaks a gold-white ring blasts around the tower.
- [ ] Take frost aura: a faint blue disc around the tower. Take revenge: red rings around the tower when it is hit.
- [ ] Take undying and let the tower fall: a gold ring, a burst and a gold flash, the tower is back.
- [ ] HUD: attacks bottom row, passive effects above, upgrades on top, at most 5 each, clear of the level text.

## Accepted gaps
- none yet
