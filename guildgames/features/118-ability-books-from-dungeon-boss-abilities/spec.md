# 118 Dungeon boss moves: spec

- Status: in-progress (T1 proposals generated; review with the user next)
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
- R4 Names: the move names are our own text EN/DE inspired by the ability, never copied descriptions.
- R5 Tests: catalog guard and balance tests pass with the new moves.

## Non-goals
- Copying boss mechanics literally (positioning, raid mechanics). Abilities of non-Classic bosses.

## Design
- `tools/boss_moves.py` (dev): encounter database -> `evidence/selection.md` / `selection.json` (one proposal per
  boss: original-version ability, effects from the existing vocabulary, element, learners, flavor), reviewed by hand.
- `Core/Minigames/DuelAbilities.lua` (changed): the boss moves as legendary entries with `boss = <npc id>` and
  `dungeon = <key>`; the catalog test's legendary count changes on purpose (10 -> 10 + boss moves), the rule "every
  learner type keeps a legendary" still holds.
- Books, drop, shop and flavor: 122.
- Data shape: new ability ids and book item ids; older builds drop unknown ids (check).
- Pure logic in `Core/Minigames/`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): list the candidate abilities per Classic boss from the database: `tools/boss_moves.py` ->
  `evidence/selection.md`. Verify: log 17:05 (161 bosses, 151 proposals, 10 hand picks).
- [ ] T2 (M): pick and map them to duel effects with the user (new-move skill).
- [ ] T3 (M): add the moves, balance tests.
- [ ] T4 (S): docs, DE; in game (with 122): a boss move learned and used in a duel.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a move stronger than the catalog's same-tier moves -> balance test. T3.
2. RF2: an older build meets a new ability id on a companion -> dropped/ignored, no error. T3.
3. RF3: wiki text copied into the addon -> names/descriptions are our own. T2.
4. RF4: ~150 new legendaries must not enter the shop's old legendary pool (slot 4) -> 122 splits the pools. T3.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [ ] Protocol: unchanged (local only), to confirm in build.
- [ ] Stored data: see Design "Data shape"; older builds must drop unknown keys (check the `SanitizePersisted` in use).
- [x] Trust model: n/a: no peer data.
- [ ] Localization: only ids/keys stored; texts EN/DE through `Text[...]`; boss names from the shipped data per language.
- [ ] Load order: new files placed after the modules they use (named in Design).
- [ ] Packaging: no dev tool shipped; `features/` ignored; `tools/pipeline.json` `ship` unchanged.
- [ ] UI layout: `docs/ui-rules.md` (no overlap, icons first with tooltips, particles for actions), overlap test.
- [ ] 3D models: through `UI/ModelView.lua` / `PetView.Portrait`.
- [ ] Tests: listed in Tasks.
- [ ] Docs: README, CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-11: new ability books derived from the bosses' abilities on the wiki sub pages. (user)
- 2026-12-11: one book per boss, dropped by the boss on the first win. (user)
- 2026-12-11: the boss abilities are also available as legendary books (user). Read as: every boss move is
  legendary, and its book is also sold in the shop's legendary slot. (claude; to confirm)
- 2026-12-11: flavor text saying where each move came from. (user) One template EN/DE plus shipped names. (claude)
- 2026-12-11: boss moves use only the existing effect vocabulary unless a decision adds a type. (claude)
- 2026-12-11: shop answer: "double the amount of books in the shop" (123); boss books take slot 8 (122). (user)
- 2026-12-11: books, drop, shop slot and flavor moved to 122 (user: split the features further). (user)

## Open questions
- ~150 moves: many bosses will share an effect shape; how far may moves repeat effects with other numbers/elements
  before the catalog feels bloated? (claude proposes in T2 with the selection table)
- 10 bosses without an original ability on the wiki (Arugal, Rhahk'zor, Ghamoo-ra, ...): hand-picked moves. (T2)
