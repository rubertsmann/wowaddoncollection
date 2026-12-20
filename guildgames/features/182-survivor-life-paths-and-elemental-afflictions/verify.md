# 182 Survivor life paths and elemental afflictions: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 777 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 796 passed, 0 failed (2026-12-20)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | MaxHealth only place; gain healed | test_survivor_elements: "maximum health in one place..." | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| R2 | vitality scales with tower level | test_survivor_elements: "maximum health in one place; vitality grows..." | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| R3 | excludes mutual, Unlocked refuses | test_survivor_elements: "split paths exclude each other..." | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| R4 | heartwood | test_survivor_elements: maximum health test (heartwood x1.24) | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| R5 | colossus in might() | test_survivor_elements: "colossus turns maximum health into damage..." | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| R6 | undying fills overgrowth, safe time | test_survivor_elements: "undying rises safe for 2 / 2.5 / 3 s and fills overgrowth..." | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| R7 | phoenix blast + push | test_survivor_elements: undying test (phoenix burst, 40 px push) | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| R8 | eternal recharge | test_survivor_elements: undying test (two rises with eternal, one without; eternal after the rise) | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| R9 | overgrowth cap from max health | test_survivor_elements: colossus/overgrowth test; split paths test (offered with undying) | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| R10 | bramble root once | test_survivor_elements: "the bramble ring reaches 10 px a level and roots ... once"; test_survivor_abilities bramble tests | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| R11 | prompt levels 5 + every 8, paused | test_survivor_elements: "prompt levels 5, 13, 21; cards first..." | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| R12 | targets, natives, one each | test_survivor_elements: "targets are owned attacks, thorns, deflect and revenge..." | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| R13 | 3 elements, target list, Back | test_survivor_elements: prompt test (3 different, Back keeps them) | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| R14 | bank of one | test_survivor_elements: "a prompt with nothing free banks one..." | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| R15 | 24 modifiers, no push from strike back | test_survivor_elements: "every element on attacks, thorns, deflect and revenge; strike back never pushes" (numbers changed for frost and shadow on attacks, see log DEVIATION) | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| R16 | burn beside venom, drain via heal() | test_survivor_elements: "burn ticks beside venom..."; shadow drain goes through heal() | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| R17 | arena menus, HUD rings, no overlap | test_games_ui: "element menu: 1..8 ability tiles ... never overlap" and "element menu: element cards, ability tiles ..."; looks in game: checklist | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| R18 | run fields only, replay identical | test_survivor_elements: "the same seed and picks replay the same run with element menus" | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| R19 | balance before/after | tools/survivor_sim.lua 8 before/after (log TEST entry); test_survivor_balance, test_survivor_cap, test_survivor frenzy 600 runs | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| R20 | skills page + store | luajit tools/survivor_skills_page.lua + node tools/survivor_skills_page_check.js; artifact 1797722169-f346 | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| RF1 | no endless hold with every slow | test_survivor_elements: "every slow at once still lets monsters reach the wall"; frenzy test 600 runs all end | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| RF2 | two prompts / cards in one step | test_survivor_elements: "a step past two prompt levels opens two menus after the cards" | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| RF3 | 1 target, Back, give up while open | test_games_ui element menu test (Back, give up while open) | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| RF4 | colossus loops finite | test_survivor_cap full build 11-16 min; sim full mean 15:13 | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| RF5 | eternal/phoenix same step | test_survivor_elements: undying test (phoenix kill in the rise step counted once); test_survivor_abilities undying + level-up same step | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |
| RF6 | seeded replay | test_survivor_elements: replay test | OFFLINE | luajit tests/run.lua -> 796 passed, 0 failed | pass | 2026-12-20 |

## In-game checklist (things only the user can do)
- [ ] /gg -> Survivor, start a run with a small stake; at tower level 5 the element menu shows 3 element cards with their icons (no question marks)
- [ ] pick an element, the target grid lists only free abilities; Back returns to the same 3; pick a target: the HUD icon gets the element ring and tooltip
- [ ] German client: element cards, target tooltips and the new ability names fit (no "...", or full text in the tooltip)
- [ ] take vitality then heartwood: colossus never shows up again; undying + phoenix: the rise bursts and pushes
- [ ] icons exist in WoW Forever (else a coloured square): Spell_Nature_ResistNature (heartwood), Ability_Warrior_InnerRage (colossus), Spell_Fire_SealOfFire (phoenix), Spell_Nature_Reincarnation (eternal), Spell_Fire_Fire, Spell_Frost_FrostShock, Spell_Nature_Lightning, Spell_Shadow_ShadowWordPain, Spell_Nature_EarthBindTotem, Spell_Holy_MagicalSentry (elements), Interface\Buttons\UI-SpellbookIcon-PrevPage-Up (Back)
- [ ] element effects: burning monsters orange, rooted brown, storm zaps purple, earth quake rings brown, phoenix burst on rising

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
