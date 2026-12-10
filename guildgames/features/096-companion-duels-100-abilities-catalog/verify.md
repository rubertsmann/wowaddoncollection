# 096 Companion duels: 100 abilities catalog: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 478 passed, 0 failed (after 095)
Result after work:    `luajit tests/run.lua` -> 499 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | 100 abilities, shape, counts | test_duel_catalog (4 tests on `DuelAbilities.LIST`, every entry a registered move with an icon) | OFFLINE | 499 passed | pass | 2026-12-10 |
| R2 | matchups x0.75 / x1.5, base moves physical | test_duel_abilities "weak and resisted damage by creature type; base moves are physical" | OFFLINE | 499 passed | pass | 2026-12-10 |
| R3 | cooldowns in own turns | test_duel_abilities "a cooldown of N blocks the move for the next N own turns" | OFFLINE | 499 passed | pass | 2026-12-10 |
| R4 | accuracy, miss event, base moves never miss | test_duel_abilities "a roll above accuracy misses ..." | OFFLINE | 499 passed | pass | 2026-12-10 |
| R5 | one helper and event per effect, checksum, switch reset | test_duel_abilities (13 effect tests), "the checksum covers cooldowns, statuses and the field" | OFFLINE | 499 passed | pass | 2026-12-10 |
| R6 | 4 moves per companion, menu shows them, `mv` on the wire | test_duel_abilities "wire moves need exactly 4 ...", "saved moves are repaired ..."; test_duel_remote team parse | OFFLINE | 499 passed | pass (Abilities view is 097) | 2026-12-10 |
| R6-ui | the 4 learned moves in the battle menu | in-game steps 1, 3 below | IN-GAME | user QA report 2026-12-10 ("full test run, everything looked fine") | pass | 2026-12-10 |
| R7 | shipped module with Text names, deDE | test_store_and_locale (every key translated), test_duel_catalog | OFFLINE | 499 passed | pass | 2026-12-10 |
| R8 | balance | test_duel_balance (pace per rarity); test_duel (3-5 hits per faint); mirror table via DUEL_BALANCE=full | OFFLINE (pace) / NOT-VERIFIED (60% mirrors) | common 7.13, rare 6.63, epic 6.61, legendary 3.74 damaging turns per faint (base 7.10); 44 abilities above 60% | partly | 2026-12-10 |
| R9 | learners | test_duel_catalog learners test; ValidMoves/CleanMoves tests | OFFLINE | 499 passed | pass (Teach is 097) | 2026-12-10 |
| R10 | element icons and colours, rarity colour, animations from element/effects | test_duel_view_model "every event and effect has a plan", "every ability event has its own journal line ..."; in-game step 2-4 | OFFLINE (plans) / IN-GAME (look) | 499 passed; user QA report 2026-12-10 | pass | 2026-12-10 |
| RF1 | no damaging move left -> turn limit ends it | engine: TURN_LIMIT unchanged; warning is 097 | READ-ONLY | Duel.lua endTurn turn limit | open (097) | 2026-12-10 |
| RF2 | a dot tick does not wake a sleeper | test "sleep skips until hit; a damage over time tick does not wake it ..." | OFFLINE | 499 passed | pass | 2026-12-10 |
| RF3 | counter vs counter, lifesteal at full, recoil draw | tests "counter returns a share ...", "multi hit ... lifesteal at full health ...", "recoil that faints the user ... is a draw" | OFFLINE | 499 passed | pass | 2026-12-10 |
| RF4 | force switch with nobody left | test "force switch brings a random living member in; nothing when none is left" | OFFLINE | 499 passed | pass | 2026-12-10 |
| RF5 | same statuses on both clients | test "the checksum covers ..." (6 random-loadout bot fights on two engines) | OFFLINE | 499 passed | pass | 2026-12-10 |
| RF6 | critter with Dragonfire dropped on the wire; saved one repaired | test_duel_remote team parse; test "saved moves are repaired on load ..." | OFFLINE | 499 passed | pass | 2026-12-10 |

## In-game checklist (things only the user can do)
Restart the game first (a new file in the TOC), dev build.
- [x] 1. `/ggd duel moves`, then `/ggd duel learn 1 random` (and a second companion): the list shows 4 abilities each; `/reload` and `/ggd duel moves` again: still there.
- [x] 2. `/ggd duel icons`: "N icons checked, 0 missing" (or the list of missing ones to replace).
- [x] 3. `/ggd duel bot`, pick those companions: Fight shows the 4 abilities (name in rarity colour, element icon, tooltip with element, rarity, power, accuracy, cooldown); after using one with a cooldown the clock badge counts down and the card is greyed with "Not ready yet."
- [x] 4. During the fight: statuses as icons on the plates (burn, stun, shield, ...) with tooltips; a skipped turn shows stars or "z"; a field ability shows the element badge between the plates; misses show "misses" in the journal; nothing overlaps.
- [x] 5. A fight with abilities runs to its end without a Lua error (`/console scriptErrors 1`).

## Accepted gaps
- R8 (60% mirror goal): accepted open by the user on 2026-12-10 ("cleanup - continue with the next feature" after the QA stop that raised it); the pace part is OFFLINE. A tuning pass can follow once spellbooks (097/098) put abilities into real fights.
- RF1 (warning when no damaging move is left): moved to 097 (Abilities view); the turn limit already ends such a fight.
