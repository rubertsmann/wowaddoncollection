# New Forever dungeons and boss dialogue

Status: verifying | Since version: 1.23.0 (open-world bosses), 1.24.0 (dungeons) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Every shipped dungeon and world boss fights with a move that fits it, and 25 bosses of the open world have lines of their own.
The nine dungeons new in WoW Forever are in the dungeon browser and the boss duels: 67 bosses with their own lines, 18 of
them with a new legendary move. Each brings five creatures of its dungeon. Onyxia's Lair is open the same way, and so is the raid Hyjal Summit with
13 bosses and two more legendary moves, Unstable Dream and Dreamfall.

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
- After a dungeon was checked in the game: replace its stand-ins, correct order and levels, set `checked = true`

## Localization
Boss lines are English only, move names and texts are English and German; nothing new is sent.

## Limits and known issues
- None of the nine new dungeons was checked in the game before the release
- Five bosses have a stand-in type and model: Magmatus, Lordaeron Captain, Highland Horror, Primeval Elemental, Deathless
  Marrow
- Order, levels and instance ids come from QuestieDB and fan guides and are not confirmed
- Most creatures in the boss teams have the model of a similar creature until the client has seen the real one
- Hyjal Summit: only the instance id was read in game. All 21 team creatures have a stand-in type and model, most German names
  there are still English, and the boss order comes from guides. Whether the last boss carries npc id 256409 in the fight is open
- Onyxia's team has four creatures beside her, not five; whether WoW Forever changed the lair is not checked

## Changelog line
- 25 bosses of the open world have their own lines before and after a duel, and a fitting move. (1.23.0)
- Nine new dungeons of WoW Forever, with 67 new bosses and 18 new legendary moves. (1.24.0)
- The bosses of the new dungeons bring a full team, and Onyxia's Lair is open. (1.25.0)
- The raid Hyjal Summit is open: 13 bosses with their own lines and full teams, and two new legendary moves. (1.26.0)
