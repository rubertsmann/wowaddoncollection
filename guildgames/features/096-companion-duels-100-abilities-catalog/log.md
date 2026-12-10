# 096 Companion duels: 100 abilities catalog: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-09 23:31 | PLAN | Feature created
- Did: scaffolded `features/096-companion-duels-100-abilities-catalog/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-10 00:19 | PLAN | Questions answered, spec written
- Did: asked the user 5 questions (cooldowns, elements, effect kinds, slots, rarity) and recorded the answers plus the 097 answer that a companion knows exactly 4 moves; filled spec.md and verify.md
- Result: planned; engine tasks T2-T10 open
- Evidence: user answers 2026-12-09
- Next: T1 catalog

## 2026-12-10 00:20 | BUILD | T1 catalog of 100 abilities
- Did: `features/096-companion-duels-100-abilities-catalog/catalog.lua` (8 elements, matchups for creature types 1-9, rarity budgets, 29 effect types with their fields, 100 abilities with id, name, element, rarity, power, accuracy, cooldown, effects, description); new `tests/test_duel_catalog.lua`
- Result: counts 40/30/20/10, every element has every rarity, every element is some type's weakness
- Evidence: `luajit tests/run.lua` -> 418 passed, 0 failed
- Next: user review of the catalog; then T2 (cooldowns, accuracy, matchups) after 091-094 ship

## 2026-12-10 12:00 | DECISION | Abilities bound to creature types (R9)
- Did: user asked that the caught type matters: most abilities open, some only for certain types. Added `learners` to 21 abilities (all 10 legendaries, 8 epics, 3 rares), `LEARNER_TYPES` and `LEARNER_LIMITS` to catalog.lua; new catalog test; R9, RF6, T7/T9 notes, trust model line in spec.md
- Result: 79 open, 21 bound; every type 1-9 and 15 has at least one legendary; critter, giant, aberration, mechanical have the fewest signatures (2-4)
- Evidence: `luajit tests/run.lua` -> 419 passed, 0 failed
- Next: user review of the bound list; then T2 after 091-094 ship

## 2026-12-10 00:36 | DECISION | Menu placement answered
- Did: recorded the user's placement answers; menus drawn in `097-companion-duels-spellbooks-from-weekly-tasks/evidence/ui-walkthrough.md`
- Result: spec.md requirements and Decisions updated
- Evidence: user answers 2026-12-10
- Next: unchanged (user review of the catalog; T2 after 091-094)

## 2026-12-10 13:00 | DECISION | Version, storage and wire check fixed
- Did: target 1.6.0; `mv` stays without schema bump (sanitized with the roster); wire check of `mv` beside Arena.SanitizeFighter; doc table from a dev script
- Result: no unknowns left
- Evidence: code read 2026-12-10 (Duel.lua, DuelMoves.lua, Arena.lua, Challenges.lua, Items.lua, ModelView.lua, Api.lua)
- Next: user review of the bound list; T2 after 091-094 ship

## 2026-12-10 14:00 | DECISION | Balance via DuelBot
- Did: R8 simulations use `DuelBot` (091 R11) for both sides
- Result: planned
- Evidence: user request 2026-12-10 (test mode without a second player, input detached from the network, control both sides)
- Next: user review of the bound list; T2 after 091-094 ship

## 2026-12-10 15:00 | DECISION | Clean UI: no overlap, icons first
- Did: R10 element icons and colours, animations derived from element and effects; T10 shows them; T11
- Result: planned; rules in `docs/ui-rules.md`
- Evidence: user messages 2026-12-10 ("make sure that ui doesnt overlap not even a little", "make clean ui a priority", icons instead of explaining text, particles and animations for abilities)
- Next: unchanged

## 2026-12-10 16:00 | DECISION | Learners as type names
- Did: catalog.lua: new `CREATURE_TYPES` (name -> id); `learners` of the 21 bound abilities, `LEARNER_TYPES` and `MATCHUPS` keys are names now; test checks names against `CREATURE_TYPES` and unique ids; R9, T6 and Decisions in spec.md
- Result: done; `luajit tests/run.lua`: 452 passed, 1 failed (test_load dev .toc vs GuildGames.toc, unrelated to this change)
- Evidence: user request 2026-12-10 ("could the learners be replaced with enums or named strings?" -> "ok do it")
- Next: unchanged

## 2026-12-10 12:01 | DECISION | Engine rules for the ability effects
- Did: turn start/end, switch reset, accuracy, chance per hit, damage order, field written into spec.md Decisions (from R3-R5 and the 094 plate's status shape)
- Result: no open questions; build starts at T6 (DuelAbilities data) with T2-T5 engine work
- Evidence: code read 2026-12-10 (Duel.lua, DuelMoves.lua, DuelModel.lua, DuelView.lua, DuelRemote.lua, AzeCaught.lua sanitizeCompanion)
- Next: T6 + T2: Core/Minigames/DuelAbilities.lua and cooldowns/accuracy/matchups in the engine

## 2026-12-10 12:18 | BUILD | T6 + T2-T5 abilities in the engine
- Did: new `Core/Minigames/DuelAbilities.lua` (catalog data with Text names, 100 icons, element info, learners -> ids, CanLearn/ValidMoves/CleanMoves/MovesOf/LearnableBy/RandomLoadout, one APPLY helper per effect, generic resolve and usable); `DuelMoves.lua` (status list helpers, Leave, Damage with matchup/field/bonus/guard/block/shield/pierce/wake/counter, HealPoints, base moves physical with power, fighter `mv` used when valid); `Duel.lua` (turn start: field, shield, dots, hot, stun/sleep skip, charge fire; turn end: cooldowns, silence, taunt; checksum covers cd, status, field, begun); TOCs and tests/run.lua load it; deDE: 210 strings; catalog test and view-model test read DuelAbilities; features catalog.lua removed (one source)
- Result: new tests/test_duel_abilities.lua (17 tests: cooldown, miss, matchups, every effect, RF2-RF6); block/guard/counter still end when the duelist acts (old block test kept)
- Evidence: `luajit tests/run.lua` -> 496 passed, 0 failed
- Next: T7 moves on the wire (DuelRemote), in saved data (sanitizeCompanion) and in my duel team (Duel.Team, Duels.MyFighters)

## 2026-12-10 15:10 | BUILD | T7 moves of a companion, T8 balance runs, T9 skill, T10/T11 battle view, dev commands
- Did: T7 `DuelRemote.SanitizeMoves` -> `DuelAbilities.ValidMoves` (exactly 4, learnable by `ty`), `sanitizeCompanion` repairs `mv`, `Duel.Team` and `Duels.MyFighters` carry `mv`, docs/protocol.md; T8 `DuelBot.Simulate`, bot skips moves that change nothing, new tests/test_duel_balance.lua, tests/run.lua `GG_TEST` file filter; T9 skill guildgames-new-move rewritten for abilities; T10/T11 DuelModel journal lines, status titles, refusal texts, plans (skip, wake, fieldEnd, hot, counter, sacrifice), DuelView status icons, field badge (layout rect "field", hud), rarity colour and stat line on cards, element info from DuelAbilities; DuelDev `moves`, `learn`, `icons`, bot seat random loadouts; tools/duel_abilities_doc.lua writes the doc table; CHANGELOG line; 49 more deDE strings
- Result: all offline rows pass; deployed
- Evidence: `luajit tests/run.lua` -> 499 passed, 0 failed; deploy "GuildGames-Dev: 93 files, 12 written, 0 removed"
- Next: user QA (verify.md in-game checklist, game restart needed)

## 2026-12-10 15:10 | DEVIATION | R8 balance rule and the open mirror goal
- Did: measured with `GG_TEST=balance DUEL_BALANCE=full`: base moves under bots 7.10 damaging turns per faint; common 7.13, rare 6.63, epic 6.61, legendary 3.74; 44 of 100 abilities win over 60% of their rarity's mirrors (damage beats utility; Ball Lightning 84%, Taunt 5%, Soul Sacrifice 3%). R8 rewritten: pace rule pinned (at least 3, at most 1.25 x base), the 60% goal reported, not pinned
- Result: spec R8, Decisions, Open questions updated; T8 left open
- Evidence: balance output above
- Next: user decides on the tuning pass at the QA stop

## 2026-12-10 15:10 | BLOCKED | In-game QA
- Needs: the user, after a game restart: verify.md in-game checklist steps 1-5; and an answer on the mirror balance
- Next: tick verify rows from the dev log and the user's report; then done or the tuning pass

## 2026-12-10 15:15 | VERIFY | In-game QA by the user
- Did: the user ran the full in-game checklist (moves, learn, icons, bot duel with abilities, statuses, field, cooldowns)
- Result: everything looked fine; verify.md R6-ui and R10 IN-GAME, checklist 1-5 ticked
- Evidence: user report 2026-12-10 "did the full test run - everything looked fine"
- Next: R8 mirror balance (60% goal) still needs the user's call: tuning pass, or accept and close 096 as done

## 2026-12-10 15:15 | DONE | 096 closed
- Did: user said "cleanup - continue with the next feature" after the QA run; R8 60% mirror goal recorded as accepted open, RF1 warning moved to 097; spec, doc, INDEX set to done
- Result: done, not committed
- Evidence: luajit tests/run.lua -> 499 passed, 0 failed
- Next: 097 spellbooks from weekly tasks
