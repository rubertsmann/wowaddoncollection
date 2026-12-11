# 119 Shipped dungeon boss data: spec

- Status: done
- Created: 2026-12-11
- Target version: next GuildGames minor
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | split from [114](../114-dungeon-duels-at-the-meeting-stone/spec.md); needed by 115-118, 120-122

## Goal
The addon ships, for every Classic dungeon, its bosses in fighting order with everything a duel and a ring need (NPC id, names EN/DE, level, rank, creature type, model id) and the dungeon's trash for boss teams, generated from the reviewed sources and never edited by hand.

## Background (what is known before this feature)
- 114 built the sources (dev): `tools/dungeon_roster.py` -> `114/evidence/roster.json` (Wowhead Classic: enemies per
  dungeon, levels, rank, type, model, EN/DE names) and `tools/encounter_db.py` -> `114/evidence/encounters.sqlite`
  (Wowpedia: bosses per InstanceID, NPC ids, abilities). The instance id the client gives inside (`GetInstanceInfo`)
  is Wowpedia's InstanceID (389, 229 checked in game).
- The shipped creature library already follows the same pattern (`tools/creature_library.lua` ->
  `Core/Data/CreatureData.lua`, generated, `DATA_VERSION`).

## Requirements
- R1 Boss list: per Classic dungeon the reviewed bosses in fighting order (`evidence/bosses.md`): npc id, and where
  the two sources disagree, which wins and why (e.g. Balnazzar 10812 / 10813).
- R2 Generator: `tools/dungeon_data.py` reads roster, encounter database and the boss list and writes
  `Core/Data/DungeonData.lua`: per dungeon key the instance id(s), names EN/DE, level range, bosses in order
  (npc, names EN/DE, level, rank, creature type id, model id), the dungeon's trash; `DATA_VERSION`.
- R3 Data guard (`tests/test_dungeon_data.lua`): every dungeon at least one boss, every boss can field (model + a
  fieldable type), ids unique, every `Dungeons.INSTANCES` key has data or is listed as without data.
- R4 Model ids: where Wowhead's model id is missing or doubtful, the `SetCreature(npcID)` probe decides whether a
  model id is needed at all.

## Non-goals
- UI, fights, moves, books (115-118, 120-122). Raids unless decided (Open questions).

## Design
- `tools/dungeon_data.py` (new, dev; holds the reviewed list `BOSSES`); `Core/Data/DungeonData.lua` (new, generated;
  TOC after `CreatureData.lua`); `Core/Minigames/Dungeons.lua` (accessors); `UI/DungeonDev.lua` (`models` probe);
  `tests/test_dungeon_data.lua` (new); `evidence/bosses.md` (generated report).
- Regenerate: `python -I tools/dungeon_data.py <roster.json> Core/Data/DungeonData.lua --cache <wowhead cache>
  --encounters ../114-.../evidence/encounters.sqlite --report features/119-.../evidence/bosses.md`.
- Data shape / messages: none (shipped constants only).
- Pure logic in `Core/Minigames/` or `Core/Data/`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): reviewed boss list (`BOSSES` + `NOTES` in `tools/dungeon_data.py`), report `evidence/bosses.md`.
  Verify: every id on the Wowhead zone list of its dungeon, 0 problems; Wowpedia rows cross-checked.
- [x] T2 (S): `/ggd dungeon models [key]` (dev): every boss by display id and by npc id alone. Verify: in game -> display id 172/172, npc id 25/172.
- [x] T3 (M): generator + `DungeonData.lua` + accessors (`Dungeons.Info/Bosses/Creature/Name/DataVersion`) + data
  guard `tests/test_dungeon_data.lua`. Verify: `luajit tests/run.lua` -> `614 passed, 0 failed`.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a boss without a model or a fieldable type would block the order in 116 -> the guard fails the build. T3.
2. RF2: the same NPC in two dungeons (Dire Maul wings, Scarlet Monastery wings) -> one entry per dungeon/wing, the
   ring order per wing. T1.
3. RF3: a German name missing -> enUS fallback in the data, never empty. T3.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [ ] Protocol: unchanged (local only), to confirm in build.
- [ ] Stored data: none (shipped constants).
- [x] Trust model: n/a: no peer data.
- [ ] Localization: only ids/keys stored; texts EN/DE through `Text[...]`; boss names from the shipped data per language.
- [ ] Load order: `Core/Data/DungeonData.lua` after `Core/Data/CreatureData.lua`.
- [ ] Packaging: no dev tool shipped; `features/` ignored; `tools/pipeline.json` `ship` unchanged.
- [ ] UI layout: n/a: no UI.
- [ ] 3D models: n/a: only model ids as data.
- [ ] Tests: listed in Tasks.
- [ ] Docs: README, CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-11: split from 114 (user: split the features further). (user)
- 2026-12-11: one boss list per instance id: wings that share one (Scarlet Monastery, Dire Maul, Lower/Upper
  Blackrock Spire) are one list in wing order, so the addon never needs to know the wing. (claude)
- 2026-12-11: group encounters become one boss: Ring of Law -> Gorosh the Dervish, The Seven -> Doom'rel, The Lost
  Dwarves -> Baelog; Balnazzar is 10813. Classic bosses without an encounter row are added (Atal'alarion, Obsidian
  Sentinel, Baron Aquanis, Mograine, the Stockade and Scholomance bosses, rares Ragglesnout and Bruegal). (claude)
- 2026-12-11: a "??" level (Wowhead 9999 or none) becomes the dungeon's strongest known boss level, marked `hl = 1`.
  Trash = normal and elite enemies of the dungeon with model, type and level. (claude)
- 2026-12-11: model ids stay required: every Wowhead Classic display id draws in this client, `SetCreature` with the
  npc id alone only for 25 of 172 bosses. (game)
- 2026-12-11: raids are not in the shipped data for now; the test lists them as without data. (claude, to confirm)
- 2026-12-11: confirmed: raids stay without data; their support is a separate later feature. (user, in 124)

## Open questions
- none (raids answered 2026-12-11 in 124: locked for now, own later feature)
