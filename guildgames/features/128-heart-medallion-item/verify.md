# 128 Heart Medallion item: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 663 passed, 0 failed (668 minus the 5 new tests)
Result after work:    `luajit tests/run.lua` -> 668 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | shop entry, price, icon, EN/DE | test_heart_medallion "the shop entry"; test_items catalog guard + price table | OFFLINE | 668 passed, 0 failed | pass | 2026-12-15 |
| R1 | icon exists in WoW Forever | in-game step 1 | NOT-VERIFIED | needs user | | |
| R2 | +1 heart on the shown one, journal reason, others unchanged | "a use gives the shown companion +1 heart..." | OFFLINE | 668 passed, 0 failed | pass | 2026-12-15 |
| R3 | refusals none/readonly/maximum keep it; asleep ok | "refused and kept without a companion..." | OFFLINE | 668 passed, 0 failed | pass | 2026-12-15 |
| R4 | 2 per UTC day, 3rd `daily`, next day 0, rewards not counted | "2 bought per day..." (fails with the check removed: `667 passed, 1 failed`) | OFFLINE | 668 passed, 0 failed | pass | 2026-12-15 |
| R5 | "Left today" in the Shop row, Buy greyed, refusal text | in-game steps 2-3 | NOT-VERIFIED | needs user | | |
| R6 | counter stored + sanitized | "a corrupt daily counter is repaired..." | OFFLINE | 668 passed, 0 failed | pass | 2026-12-15 |
| R7 | published record refreshes after use | `ShopView.Use` calls `Catcher.PublishSoon(false)` | READ-ONLY | UI/ShopView.lua | | |
| RF1 | midnight / yesterday's counter | "2 bought per day..." (nextDay - 1 / nextDay) | OFFLINE | 668 passed, 0 failed | pass | 2026-12-15 |
| RF2 | corrupt `bought` never blocks | "a corrupt daily counter..." (live garbage, then buy) | OFFLINE | 668 passed, 0 failed | pass | 2026-12-15 |
| RF3 | refused use: kept, no heart line | "refused and kept..." | OFFLINE | 668 passed, 0 failed | pass | 2026-12-15 |
| RF4 | Give unaffected by the daily count | "2 bought per day..." | OFFLINE | 668 passed, 0 failed | pass | 2026-12-15 |
| RF5 | several active: only the shown one | "a use gives the shown companion..." | OFFLINE | 668 passed, 0 failed | pass | 2026-12-15 |

## In-game checklist (things only the user can do)
Deployed 2026-12-15 07:59 (`GuildGames-Dev: 120 files, 5 written`); `/reload` is enough (no TOC change).
- [ ] 1. Shop at an innkeeper (or `/ggd shop`) > Care: the **Heart Medallion** row shows an icon (not a question mark), price 200, and "Left today: 2 of 2".
- [ ] 2. Buy two (`/ggd give 500` first if needed): the line counts down to 0 of 2, the Buy button turns grey; a 3rd
      click (if it reacts) says "You bought the most for today. More tomorrow."
- [ ] 3. Inventory > Care > Heart Medallion > Use: green "Used Heart Medallion.", the shown companion's heart tooltip is
      one higher; `/gg caught log 5 hearts` shows `reason=heartMedallion delta=1`.
- [ ] 4. Switch the shown companion (carousel) and use the second one: only that companion goes up.

## Accepted gaps
- none
