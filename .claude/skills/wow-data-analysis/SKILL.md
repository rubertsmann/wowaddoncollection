---
name: wow-data-analysis
description: Use first, before Wowhead, web search, memory or a self-written parser, when a question or feature in the wowaddons monorepo needs WoW Forever game data - which bosses, mobs, quests or objects a dungeon or zone has, what a mob drops, where an item comes from, who gives or ends a quest, quest chains, spawn coordinates, npc/item/quest/zone/instance ids - or when asked to analyse, look up, export or compare Questie/QuestieDB data, list dungeon bosses for AzeCaught (GuildGames), or refresh the boss export.
---

# WoW data analysis: the installed QuestieDB first

The QuestieDB addon in the game folder is the preferred source: local, no rate limits, and it has the Forever dungeons
that Wowhead Classic lacks. Do not decode it by hand and do not write a new parser: two scripts do it.

| Question | Script |
|---|---|
| Bosses of one or all Forever dungeons, with loot and evidence | `guildgames/tools/questie_bosses.py` |
| Anything about one quest, NPC, item or object; the NPCs, objects or quests of a zone | `.claude/skills/wow-data-analysis/scripts/query.py` |

Run from the repo root. `$Q` = `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\QuestieDB`
(`query.py` uses it by default; `--questiedb` for another folder).

```
python -I guildgames/tools/questie_bosses.py "$Q"                  # all Forever dungeons
python -I guildgames/tools/questie_bosses.py "$Q" --zone 16667     # one dungeon (Classic zone ids work too)
python -I guildgames/tools/questie_bosses.py "$Q" --calibrate      # accuracy against the reviewed Classic bosses

python -I .claude/skills/wow-data-analysis/scripts/query.py npc 261809          # full record, drops, kill quests
python -I .claude/skills/wow-data-analysis/scripts/query.py item "control spire"
python -I .claude/skills/wow-data-analysis/scripts/query.py npc . --zone 16667  # everything in a zone
python -I .claude/skills/wow-data-analysis/scripts/query.py quest . --zone 16667 --json
```

The boss export writes `questie-bosses.md` (read this one) and `.json` to `guildgames/tools/out/`. `--zone` overwrites a
full export there: pass `--out <scratch folder>` for a one-off look.

Zone ids: `support/Forever/Zones/dungeons.lua` in the addon (dungeons, entrances); instance ids:
`instanceIdToAreaId.lua` next to it. Classic drop chances: `support/Forever/DropTables/classicItemDrops.lua`.

For a question neither script answers (counts, joins over all records), write a short throwaway script in the
scratchpad that imports `questie_bosses` and uses `Database(folder).records("Npc")`. Field numbers and their meaning
are in the addon's `src/meta/<kind>Meta.lua`. Wrap list fields in `as_map`: a Lua table can arrive as a list or a map.

## Read the results correctly
- **Bosses are inferred, never marked.** Strong = 2 or more weapons/armor pieces that at most 3 NPCs drop. On the
  reviewed Classic list this finds about 90% of the bosses, and about 3 in 10 strong hits are not on that list. Say
  "likely boss" until the user or a second source confirms it.
- **No candidates does not mean no bosses.** It can mean no loot is recorded yet (e.g. The Barrow Deeps).
- Rows are not in fighting order. `rank` 1 is elite, 2 rare elite, 3 world boss, 4 rare; raid bosses have rank 3.
- A spawn at `-1, -1` means "inside the instance, position unknown". Level 9999 means "??".
- Health fields are placeholders. Abilities, creature type and model are not in the database at all.
- Names are English; `questie_bosses.py` adds German names where they exist (few for new content).
- The raw records leave out the addon's per-character corrections (faction, class).
- Name the QuestieDB version in the answer. If the user's dungeon name has no match, search for part of it and say
  which one you assumed.

## When it is not enough
Go on in this order, and say which value came from where:
1. Our own data: `guildgames/Core/Data/DungeonData.lua` (reviewed Classic bosses: order, level, type, model).
2. Wowhead through the existing tools (`guildgames/tools/dungeon_roster.py`, `dungeon_data.py`: cached, slow on
   purpose). Never work around a bot challenge.
3. An in-game check by the user.

## Data into an addon
- QuestieDB's license says to treat its data as "all rights reserved" when in doubt. Never copy records or exports into
  a shipped file or a commit; `guildgames/tools/out/` is ignored by git. Use the data to find and check facts, and ask
  the user before anything derived from it ships.
- An addon can read it live when the player has it: `GetLibQuestieDB(7, addonName)`, as an optional dependency (not
  yet tried in game).
- New bosses for AzeCaught: export, let the user review the list and give the order, collect the missing type, model
  and level (above), then add them through `BOSSES` in `dungeon_data.py`. `DungeonData.lua` is generated: never edit it.

## After a QuestieDB update
Rerun the export and compare it with the previous one. A changed field layout stops the script with an error that names
the field: fix `FIELDS` there. Changed `--calibrate` totals (baseline below) mean the rule needs a look.

Baseline, QuestieDB 1.1.17: strong 154 of 172 reviewed bosses in 223 hits; strong and weak 157 in 290.
