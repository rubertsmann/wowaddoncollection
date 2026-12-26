# 113 Sleeping bed trinket: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` not run separately; this feature adds 6 tests (5 in test_sleeping_bed, 1 in test_items)
Result after work:    `luajit tests/run.lua` -> 601 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | trinket kind, group, own slot, Put on / Take off | test_items "the Sleeping Bed is bought once, worn in its own slot beside the charm..."; catalog guard | OFFLINE | 601 passed, 0 failed | pass | 2026-12-11 |
| R1 | inventory shows the slot and Put on / Take off | in-game checklist 1 | NOT-VERIFIED | needs user | | |
| R2 | entry, 700 AzeCoin, texts translated | test_items price test, catalog guard | OFFLINE | 601 passed, 0 failed | pass | 2026-12-11 |
| R2 | icon exists in WoW Forever | in-game checklist 1 | NOT-VERIFIED | needs user | | |
| R3 | critical energy -> sleep, no hearts/streak/cost | test_sleeping_bed "worn, a companion whose energy turns critical sleeps..." | OFFLINE | 601 passed, 0 failed | pass | 2026-12-11 |
| R4 | never during training, duel, read-only; acts after | test_sleeping_bed "never stops a training or a duel..." | OFFLINE | 601 passed, 0 failed | pass | 2026-12-11 |
| R5 | once per critical stretch; per companion | test_sleeping_bed "a woken companion stays awake...", "several active companions..." | OFFLINE | 601 passed, 0 failed | pass | 2026-12-11 |
| R6 | chat line, sleep burst on the panel | in-game checklist 2 | NOT-VERIFIED | needs user | | |
| R7 | slot sanitized on load; bedDone kept | test_sleeping_bed "the trinket slot is sanitized on load..."; reload part of "a woken companion..." | OFFLINE | 601 passed, 0 failed | pass | 2026-12-11 |
| RF1 | woken companion not put back to sleep | test_sleeping_bed "a woken companion stays awake..." | OFFLINE | 601 passed, 0 failed | pass | 2026-12-11 |
| RF2 | training not cancelled | test_sleeping_bed "never stops a training or a duel..." | OFFLINE | 601 passed, 0 failed | pass | 2026-12-11 |
| RF3 | 3 active, 2 critical | test_sleeping_bed "several active companions..." | OFFLINE | 601 passed, 0 failed | pass | 2026-12-11 |
| RF4 | stale/foreign slot ids dropped | test_sleeping_bed "the trinket slot is sanitized on load..." | OFFLINE | 601 passed, 0 failed | pass | 2026-12-11 |
| RF5 | ok straight to critical/empty in one tick | test_sleeping_bed "worn, ..." (energy 5 and 0 from ok) | OFFLINE | 601 passed, 0 failed | pass | 2026-12-11 |

## In-game checklist (things only the user can do)
- [ ] 1. `/ggd caught give 800` (or have 700 AzeCoin), Shop at an innkeeper
  (or `/ggd shop`) > Trinkets > buy Sleeping Bed. Inventory: group "Trinkets" shows
  "Nothing worn (one slot)", the row has the bag icon (not a question mark) and "Put on". Click it: header "Worn: Sleeping
  Bed", row "(worn)", button "Take off". The charm slot is unchanged. No text overlaps.
- [ ] 2. With the bed worn and the Companion view open: `/ggd caught need energy 10` (the shown companion). Within a
  second: chat "<name> lies down on the Sleeping Bed.", the purple burst and the sleep pose, "Asleep, wakes in 1 h" under
  the model, hearts unchanged.
- [ ] 3. Click Wake on it: it stays awake (no second chat line) while its energy is critical. Then
  `/ggd caught need energy 90`, `/ggd caught need energy 10`: it lies down again.
- [ ] 4. Take the bed off, `/ggd caught need energy 10` on an awake companion: nothing happens.

## Accepted gaps
- none
