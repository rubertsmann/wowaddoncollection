# 104 Boss NPC duels: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 00:08 | PLAN | Feature created
- Did: scaffolded `features/104-boss-npc-duels/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 00:08 | PLAN | Spec filled
- Did: wrote spec.md from the NPC duel walkthrough and the user's answers (tiers, boosts, boss lead, data gathering, boss level, reward x2 + trophy)
- Result: 10 requirements, 9 tasks, 5 review focus items; no open questions
- Evidence: n/a (design only, no code)
- Next: wait for 103 to be built (rarity values and duel level), then T1 (hidden-level flag and dialog stats) once the user gives the go

## 2026-12-11 00:20 | DECISION | Second question round answered
- Did: boss = world boss rank only ("??" changes level, not tier); class-themed boss moves (T4a); trophy shelf in the Collection (R8a, T6a); free rematches
- Result: spec.md R1, R4, R6, R8, R8a, design, tasks, RF1 and decisions updated; no open questions
- Evidence: n/a (design only)
- Next: build 103 first, then 104 from T1, once the user gives the go

## 2026-12-11 01:01 | BUILD | T1-T5, T4a, T8 pure logic and tests
- Did: `Core/Game/Api.lua` UnitSnapshot `hiddenLevel`, DialogNpc `hidden` + `stats`; `Core/Game/Catcher.lua` and `AzeCaught.lua` pass `hidden` to the library; `NpcDuels.lua` Clean (hidden, allow-listed stats), Tier, FightLevel, BOOST, BOSS_LEVEL, CLASS_ELEMENTS, Team per tier with boss lead, RewardCoins (x2), Trophies/HasTrophy/Shelf, trophy sanitize; `CreatureLibrary.lua` hl in Learn/Sanitize/SanitizePersisted, MergeLevels/Merge; `CreatureCollect.lua` uses Merge, IsNews knows bounds, hl stored; `tools/creature_library.lua` merges hl; `DuelAbilities.ThemedLoadout`; AzeCaught.Reset clears trophies
- Result: normal teams unchanged (old tests green); new tests/test_boss_duels.lua (12 tests) and a hl test + generator fixture in test_creature_collect
- Evidence: `luajit tests/run.lua` -> 548 passed, 0 failed
- Next: T6 UI (tooltip, inventory trophies, Duels mark, boss lead model), T6a shelf, T7 locales and /ggd

## 2026-12-11 01:01 | DEVIATION | trophy storage and balance reference
- Did: trophy is `caught.trophies` not an Items.CATALOG kind (bosses only known at runtime); R10 balance against even spread
- Result: spec Design and Decisions updated; worst-spread one-shot (beast elite, boss team, level 60/100) logged as the 103 type-weight gap
- Evidence: probe run: level 60 worst spread worldboss tier min 1 hit (beast elite atk 213 al 11); even spread min 2 hits at 10/60/100
- Next: raise with the user at the QA stop

## 2026-12-11 01:09 | BUILD | T6, T6a, T7 UI, locales, dev command
- Did: `UI/NpcDuelButton.lua` tooltip tier/boost/lead/trophy lines, RewardCoins, trophy chat line; `UI/ShopView.lua` inventory "Boss trophies" group (no Use, tooltip); `UI/AzeCaughtPanel.lua` Duels row trophy mark + tooltip line, trophy shelf (`Panel.ShelfLayout`, `RefreshShelf`, `ToggleShelf`, PetView.Portrait grid, pages of 20, icon button under the list); `UI/Window.lua` icon kind `trophy`; `UI/DuelDev.lua` /ggd npcduel prints tier, fight level, lead, class, reward, AL and classification, takes a classification argument and the target's look and stats; deDE strings
- Result: the boss lead shows its own model through the existing plate (fighter disp)
- Evidence: `luajit tests/run.lua` -> 549 passed, 0 failed (new test_load "boss duel tooltip, trophy shelf layout and the inventory's trophies")
- Next: docs, deploy, in-game QA

## 2026-12-11 01:09 | DOC | README, CHANGELOG, protocol, doc.md, verify.md
- Did: README bullet, CHANGELOG Unreleased (1.6.0) two lines, docs/protocol.md `hl` note, doc.md, verify.md rows; spec status verifying, INDEX row verifying
- Result: R1-R7, R10, RF1-RF5 OFFLINE; R8, R8a, R9 need the in-game look
- Evidence: `python tools/pipeline/deploy.py guildgames` -> GuildGames-Dev: 102 files, 14 written, 0 removed
- Next: see BLOCKED

## 2026-12-11 01:09 | BLOCKED | in-game QA by the user
- Did: nothing more; nothing committed (not asked)
- Result: waiting for the user's QA run (verify.md in-game checklist) and the answer on the worst-spread one-shot (type-weight gap, also open from 103)
- Evidence: n/a
- Next: user runs the in-game checklist after /reload; then fix findings, mark R8/R8a/R9, set done, commit when asked

## 2026-12-11 04:17 | TEST | the boss duel UI run on the stub client
- Did: new test_load "boss duel UI runs: duel button, boss duel start and end, inventory trophy, Duels row, trophy shelf": Duel button Update on a gossip frame (found count, hl bound), tooltip, Duels.StartNpc of a boss (lead first), the DUEL_CHANGED end (trophy kept, chat line), inventory trophy row and tooltip, Duels row tooltip, shelf open/hover/close and pages (32 bosses), /ggd npcduel with a classification
- Result: every new UI path runs without an error; only the in-game look (models, sizes, colours) is left for the user
- Evidence: `luajit tests/run.lua` -> 550 passed, 0 failed
- Next: user's in-game QA (verify.md checklist); balance answer; commit when asked

## 2026-12-11 09:33 | VERIFY | in-game check by the user
- Did: user ran the in-game checks: "It worked as expected"; R8, R8a, R9 set to IN-GAME in verify.md.
- Result: one change asked: the world boss fights last in its team, not first.
- Evidence: user message in chat.
- Next: move the boss to the last team slot.

## 2026-12-11 09:33 | DEVIATION | world boss fights last in its team
- Did: `Core/Minigames/NpcDuels.lua` `Team` appends the boss after the other five (its npc kept out of the elite pick);
  tooltip line "Fights last in its own team." (`UI/NpcDuelButton.lua` checks the last slot, deDE updated);
  `/ggd npcduel` reports "boss fights last"; tests, CHANGELOG, doc.md and spec R4 updated.
- Result: suite green, deployed.
- Evidence: `luajit tests/run.lua` -> "550 passed, 0 failed"; deploy "GuildGames-Dev: 102 files, 4 written, 0 removed".
- Next: user /reload and a quick look that the boss now comes in last; then set 104 done and commit when asked.
