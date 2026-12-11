# 118 Dungeon boss moves: spec

- Status: verifying
- Created: 2026-12-11
- Target version: next GuildGames minor (with 114-117)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | split from [114](../114-dungeon-duels-at-the-meeting-stone/spec.md)

## Goal
New companion duel abilities and their spellbooks, derived from the abilities the dungeon bosses have on the wiki (114 database), so beating or catching a boss can teach a move that feels like that boss.

## Background (what is known before this feature)
- 114 `evidence/encounters.sqlite` table `abilities` (boss, source page, section, name, description, kind).
  The section and source page tell versions apart (e.g. Molten Core "Ragnaros (tactics)" vs Firelands).
- 096 abilities catalog (`Core/Minigames/DuelAbilities.lua`), 097 spellbooks, 098 daily book shop (`BookShop`).
- The `guildgames-new-move` skill: how a move is added, which effect types exist, balance tests.

## Requirements
- R1 Selection: per Classic dungeon boss pick at most one ability (original version only, not later expansions),
  reviewed in `evidence/selection.md`: boss, wiki ability, the duel move it becomes.
- R2 Moves: each becomes a duel ability through the new-move skill (effect types that exist; a new effect type only
  with its own decision), element and allowed creature types fitting the boss, balanced like the catalog.
- R3 One move per Classic dungeon boss (about 150), every one **legendary** (bound to the boss's creature type,
  legendary power budget), marked with its boss (`boss = <npc id>`, `dungeon = <key>`). Books, drop, shop slot and
  flavor text: 122.
- R4 Names: the move names are our own text EN/DE, never copied names or descriptions: "<boss>'s <kind noun>"
  ("Oggleflint's Onslaught", DE "Ansturm von Flintauge").
- R5 Tests: catalog guard and balance tests pass with the new moves.

## Non-goals
- Copying boss mechanics literally (positioning, raid mechanics). Abilities of non-Classic bosses.

## Design
- `tools/boss_moves.py` (dev): encounter database -> `evidence/selection.md` / `selection.json` (one proposal per
  boss: original-version ability mapped onto the effect vocabulary, element).
- `tools/boss_move_data.py` (dev, new) -> `Core/Data/BossMoveData.lua` (generated, TOC before DuelAbilities): per
  shipped boss (172) npc, dungeon, creature type, kind, element, short name EN/DE. The kind comes from the proposal's
  first effect (lifesteal -> drain, dot -> blight, stun -> hammer, ...); a boss without one gets a kind by its type.
  `--check` tells a stale file.
- `Core/Minigames/DuelAbilities.lua`: `BOSS_KINDS` (17 templates modeled on the tested legendaries and epics: smash,
  drain, blight (burn/poison/bleed/decay by element), hammer, slumber, hush, renewal, warcry, curse, flurry, doom,
  bulwark, dominion, rally, fury, terror, sunder); each boss move is appended to `LIST` as id `boss<npc>`, legendary,
  bound to the boss's creature type, `boss`, `dungeon`, `kind`; its book registers like every ability.
  `DuelAbilities.BossMove(npc)`. `OfRarity` (shop, rewards) and `LearnableBy` (random and themed loadouts) leave boss
  moves out; teaching by book works through `CanLearn`. Creature type 10 gets the name `unspecified` (4 bosses).
- `Core/Minigames/DungeonRun.lua`: the dungeon boss fights with its own boss move first.
- Books, drop, shop and flavor: 122.
- Data shape: new ability ids `boss<npc>` and book ids `tomeBoss<npc>`; older builds turn an unknown move into a base
  move and drop an unknown book (Items.SanitizePersisted), no error.
- Books, drop, shop and flavor: 122.
- Data shape: new ability ids and book item ids; older builds drop unknown ids (check).
- Pure logic in `Core/Minigames/`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): list the candidate abilities per Classic boss from the database: `tools/boss_moves.py` ->
  `evidence/selection.md`. Verify: log 17:05 (161 bosses, 151 proposals, 10 hand picks).
- [x] T2 (M): map them to duel effects (the user's goal: finish without stopping; decided by claude, see Decisions).
- [x] T3 (M): add the moves, balance tests (`test_duel_catalog` boss test, `test_duel_balance` boss kinds).
- [ ] T4 (S): docs, DE (done); dev `/ggd dungeon moves|book`; in game (with 122): a boss move learned and used.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a move stronger than the catalog's same-tier moves -> balance test. T3.
2. RF2: an older build meets a new ability id on a companion -> dropped/ignored, no error. T3.
3. RF3: wiki text copied into the addon -> names/descriptions are our own. T2.
4. RF4: ~150 new legendaries must not enter the shop's old legendary pool (slot 4) -> 122 splits the pools. T3.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged: a move id is wire data, and duels already need the same addon version.
- [x] Stored data: no new keys; older builds: unknown move -> base move, unknown book dropped.
- [x] Trust model: n/a: no peer data.
- [x] Localization: 21 nouns/format + 19 descriptions EN/DE; short boss names per language in the generated data.
- [x] Load order: `Core\Data\BossMoveData.lua` before `Core\Minigames\DuelAbilities.lua` (TOC and tests/run.lua).
- [x] Packaging: tools/ not shipped; the data file ships with Core/.
- [x] UI layout: n/a: the existing ability and book views show them (names up to 40 characters, tested).
- [x] 3D models: n/a.
- [x] Tests: test_duel_catalog (boss moves), test_duel_balance (boss kinds), test_dungeon_run, test_dungeons (dev).
- [x] Docs: README, CHANGELOG, doc.md (table by `luajit tools/duel_abilities_doc.lua --boss`).

## Decisions (user answers and design choices, newest last)
- 2026-12-11: new ability books derived from the bosses' abilities on the wiki sub pages. (user)
- 2026-12-11: one book per boss, dropped by the boss on the first win. (user)
- 2026-12-11: the boss abilities are also available as legendary books (user). Read as: every boss move is
  legendary, and its book is also sold in the shop's legendary slot. (claude; to confirm)
- 2026-12-11: flavor text saying where each move came from. (user) One template EN/DE plus shipped names. (claude)
- 2026-12-11: boss moves use only the existing effect vocabulary unless a decision adds a type. (claude)
- 2026-12-11: shop answer: "double the amount of books in the shop" (123); boss books take slot 8 (122). (user)
- 2026-12-11: books, drop, shop slot and flavor moved to 122 (user: split the features further). (user)

- 2026-12-11: the user's goal "continue till all features are implemented": T2 decided without the review round:
  the kinds above, own names "<boss>'s <noun>", one move per **shipped** boss (172, not the wiki's 161 list).
  (claude)
- 2026-12-11: boss moves stay out of the rarity pools and random loadouts (else 172 legendaries flood the shop's
  legendary slot and every NPC team); 122 gives them their own shop slot and the drop. (claude)
- 2026-12-11: balance: every kind wins 33-65% against the 10 catalog legendaries (bulwark got a hit and a 40%
  shield, flurry 2-4 hits, blight power 80 after the first report). (claude)
- 2026-12-11: a dungeon boss fights with its own move; to keep the difficulty the user tested in 1.8.0 (13 of 60
  for a trained team), the boss boost goes 5 -> 3 (11 of 60). DEVIATION from 116's "+5" (user), see 116 log. (claude)

## Open questions
- none (the kinds repeat across bosses by design: 17 kinds, each with the boss's element and name).
