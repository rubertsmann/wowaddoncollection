# 183 Survivor starts with a pick: verification

Baseline before work: `luajit tests/run.lua` -> 777 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 778 passed, 0 failed

| ID | Requirement / Review Focus | How verified | Level | Evidence | Result | Date |
|---|---|---|---|---|---|---|
| R1 | no starting ability | test_survivor "survivor start: ..." | OFFLINE | 778 passed | pass | 2026-12-19 |
| R2 | cards at start, run waits | same + test_games_ui survivor run test | OFFLINE | 778 passed | pass | 2026-12-19 |
| R3 | attack guaranteed while none owned | same (200 seeds first offer, 100 seeds after a passive) | OFFLINE | 778 passed | pass | 2026-12-19 |
| R4 | normal draw once an attack is owned | Offer code path; existing offer tests | READ-ONLY | Core/Minigames/Survivor.lua | pass | 2026-12-19 |
| R5 | first-pick title | test_games_ui survivor run test | OFFLINE | 778 passed | pass | 2026-12-19 |
| RF1 | passive first, attack still offered | test_survivor "survivor start: ..." | OFFLINE | 778 passed | pass | 2026-12-19 |
| RF2 | balance still in bounds | test_survivor_balance | OFFLINE | 778 passed | pass | 2026-12-19 |
| RF3 | reload during first pick | unchanged pending path | READ-ONLY | | | |

## In-game checklist
Deployed to GuildGames-Dev; `/reload` is enough.
- [ ] Survivor: press start: the cards appear at once titled "Wähle deinen ersten Gegenstand", at least one is an attack, the timer stays at 0:00 and no monster walks in until you pick.
- [ ] Pick a passive first: the next level-up still offers an attack (needs thorns or similar to get a kill).
- [ ] The tower has no fire bolt unless you pick it.
