# New Forever dungeons and boss dialogue

Status: verifying | Since version: not released | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Every shipped dungeon and world boss fights with a move that fits it, and 25 bosses of the open world have lines of their own.
The dev build also has the nine dungeons new in WoW Forever: 67 bosses with their own lines, 18 of them with a new
legendary move. A release gets a dungeon only after it was checked in the game.

## How to use
- UI: the dungeon bubble, the dungeon browser and the duel button, as before
- Dev build: `/ggd dungeon record on` in a dungeon, target or point at each boss, `/reload`; `/ggd dungeon record list`
  prints what it has, `off` stops it, `clear` forgets it

## How it works
- Data (SavedVariables), dev build only: `dungeonRecord = { on, places = { [instance id] = { name, npcs = { [npc id] = facts } } } }`
- Messages: no change
- Modules: `Core/Data/BossSkillData.lua` (which boss teaches what), `Core/Data/ForeverDungeonData.lua` (the nine dungeons),
  `UI/DungeonDev.lua` (recorder)
- Check against the client: `python tools/forever_dungeons.py "<game folder>/_forever_/Cache/WDB"`
- Release a dungeon: replace its stand-ins, set `checked = true`, remove `dev` > `only` in `tools/pipeline.json`

## Localization
Boss lines are English only, move names and texts are English and German; nothing new is sent.

## Limits and known issues
- The nine new dungeons are not in a release yet
- Six bosses have a stand-in type and model: Magmatus, Lordaeron Captain, Highland Horror, Primeval Elemental, Deathless
  Marrow, Tor'Rel
- Order, levels and instance ids come from QuestieDB and fan guides and are not confirmed
- Their other creatures are unknown, so these bosses fight alone

## Changelog line
- 25 bosses of the open world have their own lines before and after a duel, and a fitting move.
