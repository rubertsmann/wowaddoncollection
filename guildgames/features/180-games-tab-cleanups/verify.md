# 180 Games tab cleanups: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 776 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 777 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Survivor shows no percent | test_games_ui "a survivor run locks the selector..." (`percentText` nil); look in game | OFFLINE (logic) + IN-GAME | 777 passed; in-game check confirmed by the user | pass | 2026-12-19 |
| R2 | Survivor start icon on the stake line | same test: icon anchored to the "!" slot; in-game look | OFFLINE (anchor) + IN-GAME | 777 passed; in-game check confirmed by the user | pass | 2026-12-19 |
| R3 | Slots: knob only, glow + tooltip | test_games_ui spin tests on `leverKnob`; `spinButton` nil | OFFLINE + IN-GAME | 777 passed; in-game check confirmed by the user | pass | 2026-12-19 |
| R4 | No daily limit on coin + slots | test_daily_cap "no limit on coin flip and slots..." | OFFLINE | 777 passed | pass | 2026-12-19 |
| R5 | Coin faces pick + flip, coin flips again | test_games_ui "the tab builds, a click on a pick icon..." and "the choice buttons are marked selected..." | OFFLINE + IN-GAME | 777 passed; in-game check confirmed by the user | pass | 2026-12-19 |
| R6 | Survivor Dash 2-line stats, no overlap | test_games_ui "both dash games start from an icon..." (text has 2 lines); overlap only in game | OFFLINE (text) + IN-GAME | 777 passed; in-game check confirmed by the user | pass | 2026-12-19 |
| R7 | Companion Dash icon + give up + 2 lines | same test (give up books the run, label "Run again") | OFFLINE + IN-GAME | 777 passed; in-game check confirmed by the user | pass | 2026-12-19 |
| R8 | Survivor Dash start/give up icon | same test (kind start -> giveup -> start) | OFFLINE + IN-GAME | 777 passed; in-game check confirmed by the user | pass | 2026-12-19 |
| RF1 | uncapped game pays in full, not 0 | test_daily_cap "no limit on coin flip and slots..." | OFFLINE | 777 passed | pass | 2026-12-19 |
| RF2 | stale coin/slots day keys dropped quietly | test_daily_cap "a new UTC day starts a new limit..." (`lifted` case) | OFFLINE | 777 passed | pass | 2026-12-19 |
| RF3 | face click while flying: one flip, pick unchanged | test_games_ui coin flip test | OFFLINE | 777 passed | pass | 2026-12-19 |
| RF4 | Survivor icon keeps its slot with "!" shown or hidden | anchored to the warning button (fixed 16 px slot, hidden or not) | IN-GAME | in-game check confirmed by the user | pass | 2026-12-19 |
| RF5 | German, free run: dash bottom rows fit | in-game checklist | IN-GAME | in-game check confirmed by the user | pass | 2026-12-19 |

## In-game checklist (things only the user can do)
Deployed to GuildGames-Dev; `/reload` is enough (no TOC change).
- [x] Coin flip: click the crown: the pick switches to tails and the coin flips; click the coin: it flips again on tails; clicks do nothing mid-flight. Hover each face and the coin: tooltips.
- [x] Coin flip: win a stake above 500 AzeCoin twice in a day: paid in full both times; the pool tooltip lists only Survivor and Survivor Dash under the daily limit.
- [x] Slots: there is no Drehen button; hover the red knob: gold glow + tooltip; click it: spins. Nothing overlaps below the cabinet.
- [x] Survivor: the start icon sits right of the stake ("!" slot) and does not touch the arena; during a run no x1.05 next to the timer and no "+x1.05" popup at 1:00 (the timer turns gold).
- [x] Survivor Dash (Überlebens-Sprint): the start icon is on the stake line, clear of the bet button; it turns into the red X during a run; the stats are 2 lines and the result below does not overlap (bet win, bet loss, free run).
- [x] Companion Dash (Begleiter-Sprint): the start icon sits between the two item toggles; during a run it is the red X and ends the run; the framed box shows 2 stats lines, divider, result without overlap.

## Accepted gaps
- none yet
