# 100 Creature library: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-10 16:16 | PLAN | Feature created
- Did: scaffolded `features/100-creature-library/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-10 16:19 | PLAN | spec written
- Did: spec.md (requirements, design, tasks, review focus); user answers recorded under Decisions
- Result: plan ready for the user's look
- Evidence: features/100-creature-library/spec.md
- Next: user confirms the plan; 100 T1 probe first (needs a game run)

## 2026-12-10 16:21 | BUILD | T1 probe command
- Did: `/ggd creatures probe` in `UI/DuelDev.lua` (pet journal species 1-4000, encounter journal, mount journal, C_CreatureInfo functions, creature hyperlink tooltips for 4 npc ids, client build); census of the live and dev saved data (scratch script): 200 different creatures, 191 with a display id, 194 with a creature type, names in German and English
- Result: offline green, deployed
- Evidence: `luajit tests/run.lua` -> 511 passed, 0 failed
- Next: BLOCKED on the user: /reload, run `/ggd creatures probe`, paste the chat lines; then T2

## 2026-12-10 16:24 | BUILD | T1 probe extended: model by npc id, live creatures
- Did: user: start with what the client API and live creatures give. `/ggd creatures probe` also loads models by npc id alone (seen and unseen ids, then npc 1-500 timed: the candidate for a scan by npc id, with `Catcher.CreatureDisplay`); new `/ggd creatures live`: one line per unit (target, mouseover, focus, dialog npc, nameplates: npc id, name, level, classification, type, family, sex, health, reaction, display by unit and by npc id, map), the target's full dump to the journal and its secret checks
- Result: offline green, deployed
- Evidence: `luajit tests/run.lua` -> 511 passed, 0 failed
- Next: BLOCKED on the user: /reload; `/ggd creatures probe` anywhere; `/ggd creatures live` once among creatures with a target, once in a town with an NPC dialog open; paste the chat lines

## 2026-12-10 16:30 | TEST | Live creature read (5 targets in the Badlands, read from the dev journal)
- Did: read the `creatures.live` target dumps of the user's run from the dev SavedVariables; the probe and live lines now also go to the journal (no copying from chat)
- Result: readable for an NPC: npc id (GUID), name, level and effective level, classification, creature type (name + id), family (name + id), sex, power type, class (WARRIOR/PALADIN: melee or caster), reaction / attackable / enemy, dead, zone and map. Hidden: health, maximum health, power (always "secret"); strength, agility, stamina, armor, attack power, damage, attack speed are 0 out of combat and "secret" in combat; resistances 0; race and faction nil. No list API answered "all creatures" (pending: the probe's lines)
- Evidence: GuildGames-Dev.lua journal 16:28:35-16:29:32 (npc 2735, 2718, 2734)
- Next: BLOCKED on the user: /reload, `/ggd creatures probe` (lines go to the journal; I read them from disk after the next /reload or logout)

## 2026-12-10 16:36 | DECISION | Library from real player data; collection moves to 102
- Did: user: no list API, so the library comes from live player data into a static file, fail-proof between content updates; a maintainer button collects every client's library in the dev build (new feature 102); the first version starts from the maintainer's dev and live data. spec.md: R2 (API scan) replaced by load checks, R3 records language and class, T3 now load checks, design and RF updated; the probe lines are no longer needed
- Result: plan updated
- Evidence: features/100-creature-library/spec.md, features/102-creature-library-collection-from-the-guild/spec.md
- Next: T2 generator and static file from both SavedVariables files

## 2026-12-10 16:45 | BUILD | T2-T6 generator, data file, library, learned part, fighter, dev command
- Did: new `tools/creature_library.lua` (reads both SavedVariables files, merges per npc id, guesses the language per entry, writes game data only); generated `Core/Data/CreatureData.lua` (data version 1: 200 creatures, 191 fieldable, 11 English names); new `Core/Minigames/CreatureLibrary.lua` (load checks, Get/All/Pool/Pick/Name/Fighter, learned part Learn/SanitizePersisted); `AzeCaught.NoteFound` notes into the learned part; `Api.UnitStats` reads the class token (not kept in the seen list); `Catcher` sets the client language; `Store.SanitizePersisted` checks `db.creatures`; TOCs, tests/run.lua; `/ggd creatures [stats] | <npc id>`; new tests/test_creature_library.lua (6)
- Result: offline green
- Evidence: `luajit tests/run.lua` -> 517 passed, 0 failed
- Next: deploy (TOC change: game restart), user in-game checklist 1-3

## 2026-12-10 16:48 | VERIFY | In-game QA by the user
- Did: user ran the checklist; one finding outside this feature (the Abilities view showed "creature type unknown") became bug B019 and is fixed
- Result: checklist 1-3 pass
- Evidence: user report 2026-12-10 "besides that everything looks fine"
- Next: none

## 2026-12-10 16:48 | DONE | 100 closed
- Did: spec, doc, INDEX set to done
- Result: done, not committed
- Evidence: luajit tests/run.lua -> 518 passed, 0 failed
- Next: 102 (the collect button) next, by the user's question; then 101
