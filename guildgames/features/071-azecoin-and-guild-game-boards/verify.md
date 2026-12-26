# 071 AzeCoin and guild game boards: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 296 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 306 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence | Result | Date |
|---|---|---|---|---|---|---|
| R1 | AzeCoin everywhere, no visible gold | test_games "AzeCoin", test_games_ui (one box, "2 AzeCoin"), test_store_and_locale (deDE keys); in-game look | OFFLINE (logic) / NOT-VERIFIED (screens) | 306 passed | partial | 2026-12-04 |
| R2 | six boards fed by their games | test_runner, test_lanerunner, test_survivor, test_slots, test_boards (streak), test_azecaught (tlevel) | OFFLINE | 306 passed | pass | 2026-12-04 |
| R3 | free plays count | test_daily_cap (free play on boards), test_boards streak (free flips) | OFFLINE | 306 passed | pass | 2026-12-04 |
| R4 | day + week periods, UI switch | test_boards period keys; test_games_ui "Today and This week" | OFFLINE | 306 passed | pass | 2026-12-04 |
| R5 | top 3 paid once per period | test_boards "an ended period pays the podium once" | OFFLINE | 306 passed | pass | 2026-12-04 |
| R6 | rewards 60/40/25, 300/200/120, ties | test_boards ranking + payout | OFFLINE | 306 passed | pass | 2026-12-04 |
| R7 | per-game daily win limit 500 | test_daily_cap, test_lanerunner "casino daily win limit", test_games_ui pool hover | OFFLINE | 306 passed | pass | 2026-12-04 |
| R8 | no per-play pay | test_runner, test_lanerunner "pay no AzeCoin" | OFFLINE | 306 passed | pass | 2026-12-04 |
| R9 | 1 gold = 1 AzeCoin, part coin cut once | test_wallet NormalizeCoins | OFFLINE | 306 passed | pass | 2026-12-04 |
| R10 | prices x0.25, Final Trap 2500 | test_items price table | OFFLINE | 306 passed | pass | 2026-12-04 |
| R11 | arena lower stake, refund once | test_arena_pot "challenger offers more", "equal wagers", "both fighters stake the lower wager", fighters and guild settle | OFFLINE | 306 passed | pass | 2026-12-04 |
| RF1 | midnight mid-run -> end day | test_boards "the run's end time picks the day" | OFFLINE | 306 passed | pass | 2026-12-04 |
| RF2 | missed periods paid once, no double after /reload | test_boards "after days offline", payout reload check (found + fixed a bug) | OFFLINE | 306 passed | pass | 2026-12-04 |
| RF3 | forged board values dropped | test_boards "a forged peer section" | OFFLINE | 306 passed | pass | 2026-12-04 |
| RF4 | odd balances at upgrade | test_wallet NormalizeCoins (pending stake waits) | OFFLINE | 306 passed | pass | 2026-12-04 |
| RF5 | different views rank differently | documented limit (doc.md, protocol.md) | READ-ONLY | - | accepted design | 2026-12-04 |
| RF6 | refund once, same pot on both clients | test_arena_pot A>B across /reload; two simulated clients settle the same pot | OFFLINE | 306 passed | pass | 2026-12-04 |
| T8 | UI looks right in game | in-game checklist below | NOT-VERIFIED | - | open | |

## In-game checklist (things only the user can do)
- [ ] `/console scriptErrors 1`, `/reload`: no Lua error; the pool shows "N AzeCoin" (old gold value, whole number).
- [ ] Coin flip: one stake box with the coin icon; win 3 times in a row -> Coin flip board "Today" shows 3; "This week" too.
- [ ] Slots, Survivor, Companion Dash, Survivor Dash: a free play (stake 0) puts a value on that game's board.
- [ ] Hover the pool: one daily limit line per game (coin, slots, Survivor, Survivor Dash).
- [ ] Shop at an innkeeper (or `/ggd shop`): Final Trap 2500, Magic Trap 125; buying works.
- [ ] Arena with a second member: challenge with 100, accept with 50 -> chat line "both stake the lower wager, 50 AzeCoin; 50 AzeCoin came back"; the pot shows 50 vs 50.
- [ ] Next day (after 00:10 UTC): a chat line for each daily podium place; `/ggd caught week` settles at once in the dev build.

## Accepted gaps
- RF5: by design (each client pays itself by the records it holds), as the old weekly TLevel payout.
