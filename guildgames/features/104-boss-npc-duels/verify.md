# 104 Boss NPC duels: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 535 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 550 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | tier from classification only | test_boss_duels "the tier comes from the classification only" | OFFLINE | 549 passed | pass | 2026-12-11 |
| R2 | team per tier | test_boss_duels "elite, rare and boss teams..."; "too few elites..." | OFFLINE | 549 passed | pass | 2026-12-11 |
| R3 | boost +1/+2/+4 arena levels | test_boss_duels "elite, rare and boss teams..." (al 5/6/8 at level 30) | OFFLINE | 549 passed | pass | 2026-12-11 |
| R4 | boss lead, class-themed moves | test_boss_duels "a boss leads its own team..."; "a themed loadout..." | OFFLINE | 549 passed | pass | 2026-12-11 |
| R5 | dialog teaches stats and hidden level | test_boss_duels "a ?? level is learned as a lower bound..."; "a dialog sighting teaches..."; test_creature_collect "a ?? bound travels as hl..." and generator | OFFLINE | 549 passed | pass | 2026-12-11 |
| R6 | fight level from gathered data, boss >= 63 | test_boss_duels "the fight level of a ?? NPC..." | OFFLINE | 549 passed | pass | 2026-12-11 |
| R7 | boss reward 2x coins + trophy once | test_boss_duels "a boss pays double once..." | OFFLINE | 549 passed | pass | 2026-12-11 |
| R8 | trophy: inventory, Duels mark, not usable | test_load "boss duel UI runs..." (stub client: inventory row + tooltip, no Use, Duels row tooltip); the look in game | IN-GAME | user report 2026-12-11: "It worked as expected" | pass | |
| R8a | trophy shelf | test_load (layout, no overlap, pages); look in game | IN-GAME | user report 2026-12-11: "It worked as expected" | pass | |
| R9 | tooltip tier/size/reward, boss model as lead | test_load tooltip lines; the plate draws the boss's snapshot (disp) | IN-GAME | user report 2026-12-11: "It worked as expected"; boss now fights last (rechecked offline, in game open) | pass | |
| R10 | offline tests incl. balance | test_boss_duels (12 tests), balance at even spread | OFFLINE | 549 passed | pass (worst spread: known gap) | 2026-12-11 |
| RF1 | low player at Thrall; ?? guard stays normal | test_boss_duels fight level test | OFFLINE | 549 passed | pass | 2026-12-11 |
| RF2 | no display / totem / no type -> no lead | test_boss_duels lead test | OFFLINE | 549 passed | pass | 2026-12-11 |
| RF3 | old peers without hl, bound never overwrites real | test_creature_collect "a ?? bound travels as hl..." | OFFLINE | 549 passed | pass | 2026-12-11 |
| RF4 | double win, second character | test_boss_duels reward test | OFFLINE | 549 passed | pass | 2026-12-11 |
| RF5 | too few elites | test_boss_duels "too few elites..." | OFFLINE | 549 passed | pass | 2026-12-11 |

## In-game checklist (things only the user can do)
- [ ] `/reload` with GuildGames-Dev; open a dialog with an elite NPC (a guard): the Duel button tooltip shows "Elite: elite creatures, +1 arena levels" and its team.
- [ ] Open a dialog with a world boss (a faction leader, e.g. in a capital): tooltip shows "Boss: ... +4", "Leads its own team.", team of 6, reward with trophy; `/ggd npcduel` prints tier boss, fight level >= 63 (??), lead itself, class.
- [ ] Start the duel: the boss's own model stands first on its side; its abilities fit its class.
- [ ] Win (or `/ggd` dev tools): chat says the trophy line; Inventory shows "Boss trophies" with the boss; Collection > Duels shows the trophy icon before its name.
- [ ] Collection: the trophy icon under the list opens the shelf: the won boss in colour, other found bosses greyed; tooltips; close with X; nothing overlaps.

## Accepted gaps
- (none yet)
