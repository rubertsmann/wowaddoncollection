# 114 Dungeon detection and encounter database: spec

- Status: in-progress (helper and crawlers built; generator and boss review open)
- Created: 2026-12-11 (rescoped 2026-12-11: the dungeon features are split into 115-118)
- Target version: next GuildGames minor (with 115-118)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | follow-ups: [115](../115-dungeon-bubble-and-boss-ring/spec.md)
  [116](../116-dungeon-boss-duels-in-order/spec.md) [117](../117-catch-a-dungeon-boss-after-the-win/spec.md)
  [118](../118-ability-books-from-dungeon-boss-abilities/spec.md)
- Folder name kept from the first scope (meeting stones) so the paths in log.md stay valid.

## Goal
The addon knows which dungeon the player is in (from the instance id the client still shows inside), and the dev
tools build the dungeon boss database (Wowhead Classic roster, Wowpedia encounters, abilities) that 119 turns into
shipped data.

## Background (what is known before this feature)
- 086 (shelved): in an instance every creature read (GUID, name, type, health, tooltip) is secret; level, rank,
  the instance id are readable. So the bosses must come from shipped data.
- In game (2026-12-11, `/ggd dungeon`): `GetInstanceInfo` 8th value inside = 229 Blackrock Spire, 389 Ragefire
  Chasm; these are Wowpedia's **InstanceID** column. ENCOUNTER_START ids differ on this client (Taragaman 2733 here,
  the wiki's Classic table 431), so encounter ids are not used.
- Sources (dev tools, not shipped): `tools/dungeon_roster.py` (Wowhead Classic: every enemy per dungeon with level,
  rank, type, model id, EN/DE names) and `tools/encounter_db.py` (Wowpedia DungeonEncounterID + boss and instance
  pages: bosses per instance, NPC ids, rank, creature type, level, abilities by section/version).
- Meeting stones: no coordinates anywhere, cannot be clicked; one recorded (Blackrock Spire). Superseded by the
  dungeon bubble (115, inside the dungeon).

## Requirements
- R1 Detection: `Dungeons.Inside(Api.DungeonFacts())` names the dungeon from the instance id; a hidden or unknown id
  gives none; never raises with secret values. (built, T2a)
- R2 Database (dev): `evidence/encounters.sqlite` from `tools/encounter_db.py` (all patch rows, `original` marks the
  rows without a patch value) and `evidence/roster.json` from `tools/dungeon_roster.py`; both regenerate from cache.
- R3 (moved to 119: boss list, shipped data, data guard.)
- R6 Instance ids: confirm the remaining ids by a visit where possible (`/ggd dungeon`); until then they stay marked
  unconfirmed in `evidence/stones.md`.

## Non-goals
- Shipped boss data (119), UI, fights, catching, moves, books (115-118, 120-122). Reading creatures inside.

## Design
- Built: `Core/Minigames/Dungeons.lua`, `Core/Game/Api.lua` (`InstanceInfo`, `DungeonEntrances`, `ZoneTexts`,
  `DungeonFacts`), `UI/DungeonDev.lua` (dev), `tests/test_dungeons.lua`, `tools/dungeon_roster.py`,
  `tools/encounter_db.py`.
- The stone part of `Dungeons.lua` (`STONES`, `NearestStone`, `CanUseStone`, `StonePoint`, `/ggd dungeon stone`) is
  removed once 115 is built and nothing uses it (one helper per job).
- Data shape / messages: none (shipped constants only).

## Tasks
- [x] T0 (S): Wowhead Classic roster tool. Verify: Ragefire pilot matches the probe (log).
- [x] T2a (S): where-am-I helper and `/ggd dungeon`. Verify: `tests/test_dungeons.lua`; in game 229 (log 16:30).
- [x] T3a (S): first data run in game: Blackrock Spire inside (229) and its stone. Verify: `evidence/stones.md`.
- [x] T4a (M): `tools/encounter_db.py` encounter database (all patches, abilities, levels, NPC ids). Verify: log.
- [x] T4c (S): rerun `tools/encounter_db.py --roster evidence/roster.json` when the Wowhead run is done.
- [ ] T5 (S): drop the stone code when 115 is built. Verify: tests.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a wrong or missing model id from Wowhead -> the boss would field without a look; the data guard drops a boss
   without a model, and T8 renders every boss model once (dev command). Pinned by: T4, T8.
2. RF2: boss guess wrong (a named rare or a quest NPC as boss, a boss missed) -> reviewed list, not the heuristic.
   Pinned by: T1.
3. RF3: the player is near the stone but on another floor/map (Blackrock Mountain, Orgrimmar's Cleft of Shadow) ->
   the uiMapID must match too, not only the world distance. Pinned by: T3, T5.
4. RF4: the icon shows in combat or inside the instance -> refused like NPC duels (`Refusal` "combat"). Pinned by: T5.
5. RF5: the catch view closed by a reload or a loading screen between win and roll -> the roll happens once, at the
   win, and the view only shows its result (no reroll by reloading). Pinned by: T5.
6. RF6: a dungeon boss caught as a companion must survive older builds and the guild records (it has no world location;
   its origin is the dungeon). Pinned by: T5.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [ ] Protocol: unchanged (all local), to confirm when the design is final.
- [ ] Stored data: new optional `caught.dungeons`; migration none; older builds must drop it (check `SanitizePersisted`).
- [ ] Trust model: n/a: no peer data.
- [ ] Localization: only keys/ids stored; names from shipped data per language; texts DE.
- [ ] Load order: `DungeonData.lua` after `CreatureData.lua`, `Dungeons.lua` after `NpcDuels.lua`.
- [ ] Packaging: the tools stay dev-only; `features/` ignored; check `tools/pipeline.json` `ship`.
- [ ] UI layout: the icon and run view follow `docs/ui-rules.md` (no overlap, icons first, overlap test).
- [ ] 3D models: boss looks through `UI/ModelView.lua` / `PetView.Portrait`.
- [ ] Tests: `tests/test_dungeons.lua` (+ data guard).
- [ ] Docs: README, CHANGELOG, docs/status.md, doc.md, api-findings (entrance pins, stone positions).

## Decisions (user answers and design choices, newest last)
- 2026-12-11: data comes statically from outside sources (Wowhead); the fight happens at the dungeon's meeting stone.
  (user)
- 2026-12-11: Wowhead **Classic** is the source (its levels, names and models match this client's dungeon; the
  retail database has reworked dungeons, e.g. a different Ragefire Chasm). (claude)
- 2026-12-11: stones by position, not by click (Classic stones cannot be interacted with). (claude)

- 2026-12-11: pick one boss of the dungeon and fight it; after a win a chance to catch that boss, shown in a view.
  No trash run. (user)
- 2026-12-11: enemies fight at the dungeon's own level (data), not scaled to my team. (user)
- 2026-12-11: stones: start first (Ragefire Chasm), then gather stone data, then decide how to proceed. (user)
- 2026-12-11: the boss and its team's creatures show in the creature library as found. (user)
- 2026-12-11: the encounter database keeps every patch row (`original` = no patch value), not only the original
  ones; boss abilities, levels and creature types are taken from the linked pages. (user)
- 2026-12-11: the dungeon is detected inside by the instance id; the experience happens inside the dungeon (bubble,
  ring, fights in order, catch window), not at the meeting stone; the work is split into 114-118. (user)

## Open questions
- Raids (MC, BWL, Onyxia, ZG, AQ, Naxx): in the shipped data or not? (needs: user)
- Catch chance moved to 117.
