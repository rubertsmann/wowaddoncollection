# 119 Shipped dungeon boss data: documentation

## What it does
Ships the bosses of every Classic dungeon (19 dungeons, 172 bosses) in fighting order, plus each dungeon's normal and
elite enemies for boss teams. Nothing is shown to the player by itself: the dungeon bubble, ring, dialogue, boss duels,
catching and boss books (115-118, 120-122) read it.

## How it works
- `Core/Data/DungeonData.lua` (generated, never edited by hand): `DUNGEONS` (key, instance id from `GetInstanceInfo`,
  names enUS/deDE, level range, `bosses` = npc ids in fighting order, `trash` = npc ids) and `CREATURES` (one entry per
  npc in the creature library's shape: `lo`, `hi`, `cls`, `disp`, `ty`, `n`, `hl = 1` for a "??" level).
- `Core/Minigames/Dungeons.lua`: `Info(key)`, `Bosses(key)`, `Creature(npc)`, `Name(key, locale)`, `DataVersion()`.
- Regenerate: `python -I tools/dungeon_data.py <roster.json> Core/Data/DungeonData.lua --cache <wowhead cache>
  --encounters <encounters.sqlite> --report features/119-shipped-dungeon-boss-data/evidence/bosses.md`. The reviewed
  boss list (`BOSSES`, `NOTES`) lives in the tool; the inputs come from 114's tools.
- Dev: `/ggd dungeon models [key]` loads every boss by display id and by npc id and counts what the client draws.

## Limits
- Wings sharing an instance id (Scarlet Monastery, Dire Maul, Lower/Upper Blackrock Spire) are one list.
- Group encounters are one boss (Ring of Law: Gorosh, The Seven: Doom'rel, Lost Dwarves: Baelog).
- Raids are not included. Model ids are required: `SetCreature(npc)` alone drew only 25 of 172 bosses.

## Verification
See [verify.md](verify.md): offline data guard and an in-game model check (172/172 drawn).
