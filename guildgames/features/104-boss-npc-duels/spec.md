# 104 Boss NPC duels: spec

- Status: verifying
- Created: 2026-12-11
- Target version: 1.6.0 (after 103, which it builds on)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Make a duel against an elite, rare or boss NPC feel special: elite creatures in its team, a small boost per tier, the
boss leading its own team as itself, a fixed level from gathered data, and a double reward plus a boss trophy.

## Background (as of 1.5.0)
- `NpcDuels.Team` (`Core/Minigames/NpcDuels.lua:70`) fields 1 + level/12 library creatures at the NPC's level. A non-normal
  NPC only drops the class filter; its own classification gives no stat bonus.
- A "??" level is read as my level + 10 (`Api.UnitSnapshot`, `Core/Game/Api.lua:169`), so a boss grows with the player.
- The shipped library has 191 fieldable creatures, about 20 elite, none above level 55, no world boss. A level-70 boss
  falls back to random creatures of the whole library.
- Dialog sightings already feed the library (`record` -> `CreatureLibrary.Learn`), but without creature type, sex or
  power (no `stats`), and with the faked "??" level as a real one. The path to static data exists: learned part ->
  guild collection (`CREQ`/`CLIB`, feature 102) -> `tools/creature_library.lua` -> `Core/Data/CreatureData.lua`.

## Requirements
- R1 Tiers: an NPC's tier comes from its classification only:
  `normal`; `elite`; `rare` (rare and rare elite); `boss` (world boss). A "??" level alone does not make a boss (it
  only means the NPC is 10+ levels above me); it changes the level (R6), not the tier.
- R2 Team per tier:
  - normal: as today.
  - elite: at least half the team (rounded up) are elite-or-better library creatures, the rest as today.
  - rare: elite-or-better creatures only.
  - boss: elite-or-better creatures only, always `Duel.TEAM_LIMIT` (6) fighters, the boss itself first (R4).
  - The ±10 level window does not apply to the elite part (every elite is rebuilt at the NPC's level anyway). With
    fewer elite creatures than needed, the rest is filled as today. Same NPC, same data, same team.
- R3 Boost: arena levels on top of today's `1 + level/10`: elite +1, rare +2, boss +4 (each +3% stats), clamped to
  `Arena.MAXIMUM_LEVEL`. Shown through the duel level of 103 (no hidden multiplier).
- R4 Boss in its team: a boss NPC fights as the last creature of its own team: its name, its look (dialog display id), its
  creature type, `cls = worldboss`, and 4 abilities themed by its class: abilities whose element fits its gathered
  class token (MAGE arcane/fire/frost, WARRIOR physical, PALADIN holy/physical, PRIEST holy/shadow, WARLOCK
  shadow/fire, SHAMAN storm/nature/fire, DRUID nature, ROGUE and HUNTER physical/nature), within what its creature
  type may learn, picked seeded by its npc id (the same loadout every time); fewer than 4 fitting or no class token:
  the rest seeded random as today.
  Without a display id or a fieldable type (no type, or a type in `NO_TEAM_TYPES`) the boss does not fight and the team stays 6
  library creatures.
- R5 Data gathering: a dialog sighting teaches the library everything the client tells about the NPC: creature type,
  sex, power type, class token, family (as a catch does today), and whether the level was hidden.
  - A hidden level is not stored as a real level: the entry gets `hl = 1` and its `lo`/`hi` are lower bounds
    (my level + 10). The first real level seen clears `hl` and sets `lo`/`hi` to real values.
  - The guild collection (`CLIB` entries) and `tools/creature_library.lua` carry `hl`, so a boss gathered on one
    client ships as static data in the next version.
- R6 Fight level: an NPC whose level shows "??" fights at the highest level gathered for it (learned part and shipped
  data, real levels and lower bounds), at most `NpcDuels.MAXIMUM_LEVEL`; a boss with a hidden level at least
  `BOSS_LEVEL` 63. It no longer depends on my own level. An NPC whose level shows keeps that level.
- R7 Reward: the first win per character against a boss NPC pays 2x the coins of `NpcDuels.Coins(level)` and one boss
  trophy of that NPC. Arena XP unchanged. Other tiers unchanged.
- R8 Boss trophy: a new item kind, one trophy per boss npc id; not sold in the shop, not usable, not tradable; shows the
  boss's name and look; listed in the inventory and marked on the boss's row of the Collection's Duels section. Winning
  again gives no second trophy. Rematches stay free and unlimited, a loss costs nothing (as NPC duels today).
- R8a Trophy shelf: a Collection section with a grid of boss portraits: won trophies in colour (tooltip: boss, date),
  bosses I found (dialog opened) but have not beaten greyed out; bosses never found are not shown.
- R9 Display: the dialog's Duel button tooltip names the tier, the team size and the reward (coins, trophy for a boss);
  the duel plate shows the boss's own model as the lead. Duel level (103) shows the boost.
- R10 Offline tests: tiers, team makeup per tier, boost, boss lead, the boss level rule, the hidden-level learning
  (bound, then cleared by a real level), the reward and the single trophy, the generator merging `hl`, and a balance
  check that the boost keeps hits-to-kill in range (no one-shot of a same-level untrained normal creature by a
  non-lead boss team creature at levels 10/60/100).

## Non-goals
- No hand-curated list of famous bosses; which NPC is a boss comes only from the client's classification and gathered
  data (first on clients, later static).
- No change to normal NPC duels, PvP duels or arena fights.
- No new stat multiplier beyond arena levels; no change to the damage formula.
- No raid or instance boss fights (a dialog window is still the only way in).

## Design
- `Core/Minigames/NpcDuels.lua` (changed):
  - `NpcDuels.Tier(npc)`, `NpcDuels.FightLevel(npc)` (R6), `NpcDuels.CLASS_ELEMENTS` (R4), `NpcDuels.BOOST = { elite = 1, rare = 2, boss = 4 }`,
    `NpcDuels.BOSS_LEVEL = 63`, `NpcDuels.BOSS_COIN_FACTOR = 2`.
  - `Team` builds the elite part and the rest from separate pools on one seeded random; the boss itself last.
  - The seed text uses the fight level, so a boss's team is the same for every player.
  - `Finish` doubles the coins and grants the trophy for a boss.
  - `DialogNpc` gains `hidden` (level shown as "??") and `stats` (type, sex, power, class, family); `Clean` keeps them.
- `Core/Minigames/CreatureLibrary.lua` (changed): `Learn` takes a hidden level (R5); `Sanitize` allow-lists `hl`;
  new `MergeLevels`/`Merge` (one rule for bounds, used by `Learn`, `CreatureCollect.Known`/`Receive`/`IsNews`); the
  boss lead is a library entry built from the dialog NPC (`leadEntry` in NpcDuels) and goes through `Fighter`.
- `Core/Minigames/DuelAbilities.lua` (changed): `ThemedLoadout(typeID, elements, random)` (R4).
- `Core/Game/Api.lua` (changed): `UnitSnapshot` reports `hiddenLevel = true` next to the faked level; `DialogNpc` adds
  `Api.UnitStats("npc")`.
- `Core/Minigames/CreatureCollect.lua` (changed): `CLIB` entries carry `hl` (additive).
- `tools/creature_library.lua` (changed): merges `hl` (a real level anywhere wins over bounds).
- Trophy: not an `Items.CATALOG` entry (bosses are only known at runtime, one trophy per npc id): stored per character
  as `caught.trophies[npc] = server time` (`NpcDuels.Trophies`, `HasTrophy`, `Shelf`, sanitized in
  `NpcDuels.SanitizePersisted`), shown as its own group in the inventory; `UI/AzeCaughtPanel.lua` inventory, Duels section mark and the trophy shelf section (R8a, portraits through `PetView.Portrait`); `UI/NpcDuelButton.lua`
  tooltip.
- Locales: enUS and deDE strings for the tier names, the tooltip lines and the trophy.
- Data shape change: library entries `hl` (optional, 1); `caught.trophies` (new, sanitized: npc id = integer time).
- Message shape change: `CLIB` entry field `hl` (additive, old maintainers drop it through their allow-list).

## Tasks
- [x] T1 (S): `Api.UnitSnapshot` hidden-level flag, `DialogNpc` stats + `hidden`, `NpcDuels.Clean`. Verify: test_npc_duels.
- [x] T2 (M): `CreatureLibrary.Learn`/`Sanitize` hidden level (bound, cleared by a real level); dialog `record` passes stats. Verify: test_creature_library.
- [x] T3 (S): `CLIB` carries `hl`; generator merges it. Verify: test_creature_collect, generator run on a fixture.
- [x] T4 (M): `Tier`, `FightLevel`, `BOOST`, team makeup per tier, boss lead. Verify: test_boss_duels.
- [x] T5 (M): reward x2 + trophy item kind, `caught.trophies` sanitize. Verify: test_boss_duels, test_items.
- [x] T6 (M): UI: Duel button tooltip, inventory trophy, Duels section mark, boss model as lead. Verify: layout tests + in-game.
- [x] T6a (M): trophy shelf section in the Collection (R8a). Verify: layout/overlap test + in-game.
- [x] T4a (S): `DuelAbilities.ThemedLoadout` + class elements map (R4). Verify: test_boss_duels.
- [x] T7 (S): locales + `/ggd npcduel` prints tier, fight level, lead. Verify: test_locales.
- [x] T8 (S): balance test (R10). Verify: test_boss_duels.
- [x] T9 (S): docs (README, CHANGELOG, doc.md, docs/protocol.md `hl`, docs/status.md).

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a level-20 character opens Thrall's dialog -> boss level stays >= 63, the learned entry gets a bound (30), not a real level 30. A level-10 character opens a level-30 guard ("??") -> still a normal NPC, no trophy, fights at its gathered level. Pinned by: T2, T4.
2. RF2: a boss without a display id or with a totem/unknown type -> no lead, 6 library creatures, no error. Pinned by: T4.
3. RF3: an old 1.5.0 member answers a collection request without `hl`, or a new member answers an old maintainer -> nothing breaks, a bound never overwrites a real level. Pinned by: T3.
4. RF4: winning against the same boss twice, or on a second character -> one trophy per character, coins x2 only once. Pinned by: T5.
5. RF5: library with fewer elites than needed (or none) -> team filled as today, same size. Pinned by: T4.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: additive: `CLIB` entry field `hl`, allow-listed on receive; old clients ignore it. Duel messages unchanged (NPC duels are local).
- [x] Stored data: `Store.SCHEMA` unchanged (4); new optional fields sanitized on load (`hl`, `caught.trophies`), no migration needed.
- [x] Trust model: `CLIB` `hl` through `CreatureLibrary.Sanitize`; NPC names from the client are cleaned (64 bytes, no `|`).
- [x] Localization: tier and trophy text through `L`; trophies stored as npc id + time, names from the library per language.
- [x] Load order: no new file expected (trophy in Items.lua); if one is added it loads after CreatureLibrary.lua.
- [x] Packaging: no new folders; `features/` stays ignored.
- [x] UI layout: tooltip lines and the Duels section mark through the layout tests; the trophy as an icon with a tooltip.
- [x] 3D models: the boss lead and trophy look through `UI/ModelView.lua` / `PetView.Portrait`.
- [x] Tests: new `tests/test_boss_duels.lua`; adversarial: no display, totem type, hidden level from a low player, empty elite pool, double win, broken `caught.trophies`.
- [x] Docs: README, CHANGELOG, doc.md, docs/protocol.md (no docs/status.md in GuildGames).

## Decisions (user answers and design choices, newest last)
- 2026-12-11: tier boosts elite +1, rare +2, boss +4 arena levels; elite-only teams for rare and boss (user: "sounds ok").
- 2026-12-11: a boss leads its own team as its own model (user: "sounds good").
- 2026-12-11: no curated boss list; bosses come from a data gathering mechanism, first on clients, later static (user).
- 2026-12-11: boss level = highest gathered level; for a hidden-level boss at least 63 (user chose "highest gathered"; a
  "??" sighting only gives a lower bound, so 63 keeps a low-level character's bound from making Thrall level 30).
- 2026-12-11: reward of a boss: 2x coins and a new boss trophy item; only world boss / "??" NPCs (user).
- 2026-12-11: ~~a hidden-level NPC that is not a world boss also counts as a boss~~ replaced: only the world boss rank makes a boss; "??" alone changes the level, not the tier (user: "World boss rank only"; "??" differs per character level).
- 2026-12-11: boss moves themed by its gathered class token, within its type's learnable abilities (user).
- 2026-12-11: trophy shelf in the Collection besides the inventory; no guild board ranking (user).
- 2026-12-11: rematches free and unlimited, no cost on a loss (user).
- 2026-12-11: a trophy is not a catalog item but `caught.trophies` (one per boss npc id, known only at runtime); a win
  against a boss also gives a trophy that is still missing (a boss beaten in 1.5.0 before trophies existed).
- 2026-12-11: R10 balance is pinned against the untrained normal creature at even spread (the duel level's
  reference); at the weakest spread (-15%) a high-attack beast elite of a boss team one-shots it at 60/100 (also a
  plain elite team at 100): the type-weight gap of 103, open with the user.
- 2026-12-11: after the in-game check the user asked for the world boss to fight last in its team, not first (it was
  the lead). `Team` now appends it after the elite part and the rest; the tooltip line reads "Fights last in its own team."

## Open questions
- none
