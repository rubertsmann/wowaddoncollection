# Meeting stone and instance data run

Source: dev SavedVariables journal (`caught.dungeon.where`, `caught.dungeon.stone`, `caught.dungeon.hover`),
2026-12-11, deDE client. No character names.

## At the Blackrock Mountain meeting stone (16:25-16:26)
| Read | Value |
|---|---|
| instance | `none`, name "Östliche Königreiche", id 0 |
| uiMap | 1428 (Burning Steppes), map 0.3140, 0.4762 |
| world (`UnitPosition`) | -1186.4, -7960.8 on continent 0 |
| zone / subzone | "Brennende Steppe" / "Der Blackrock" |
| entrance pins (`C_EncounterJournal.GetDungeonEntrancesForMap(1428)`) | the API exists, **0 pins** |
| hover over the stone | line 1 "Versammlungsstein", line 2 "Blackrockspitze"; `GetTooltipData` type 4, **id nil** |
| recorded | `/ggd dungeon stone blackrockspire` -> continent 0, -1186.4, -7960.8, uiMap 1428 |

## Inside Blackrock Spire (16:28)
| Read | Value |
|---|---|
| instance | `party`, name "Blackrockspitze", **id 229**, difficulty 1, lfg nil |
| uiMap, position, subzone | nil (hidden or none) |
| helper | `inside blackrockspire`, stone `usable false (instance)` |

## What it means
- The instance id names the dungeon inside: 229 = Blackrock Spire, as in `Dungeons.INSTANCES` (2 of 26 ids now
  confirmed: 389, 229).
- This stone serves Blackrock Spire alone (its tooltip names only that dungeon), not every Blackrock Mountain dungeon.
- The stone's tooltip names its dungeon, but only in the client's language and without an object id; the instance
  name read inside ("Blackrockspitze") is the same text. A position stays the key; the tooltip can confirm it.
- No entrance pins on this client's map: stone positions have to be recorded.
