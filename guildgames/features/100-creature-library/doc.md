# Creature library

Status: done | Since version: 1.5.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The addon ships a library of creatures built from real player data (npc id, level range, classification, look,
creature type, sex, power type, class, names per client language). NPC duels (101) build their teams from it, so an
NPC fields the same team on every client of one addon version. Every creature a player meets is also noted in an
account-wide learned part, the input of the next library.

## How to use
Nothing for players. Dev build: `/ggd creatures` (counts), `/ggd creatures <npc id>` (one creature and a fighter of
it), `/ggd creatures probe` (client listing calls), `/ggd creatures live` (what the client reads from units around).

Regenerate the shipped file (from `guildgames/`):
`luajit tools/creature_library.lua "<WoW>/_forever_/WTF/Account/<account>/SavedVariables"` reads `GuildGames.lua` and
`GuildGames-Dev.lua`, writes `Core/Data/CreatureData.lua` with the next data version. A new file changes NPC teams.
The previous library is merged in first, so the library only grows (a creature no longer in any SavedVariables file stays).

## How it works
- `Core/Data/CreatureData.lua` (generated): `addon.CreatureData = { DATA_VERSION, ENTRIES = { {npc, lo, hi, cls, disp,
  ty, sex, pw, cb, n = {locale = name}, fam = {...}} } }`, sorted by npc id, game data only.
- `Core/Minigames/CreatureLibrary.lua` (pure): checks every entry on first use (a broken one is dropped alone),
  `Get`, `All`, `Pool(filter)` (look and type needed, no totems; level window, types, classifications), `Pick`,
  `Fighter(entry, level, random)` (stats as a caught one of that level, 4 abilities its type may learn), `Name`.
- Learned part: `db.creatures.learned[npc]` (account-wide SavedVariables, optional, sanitized on load, at most 5000),
  filled from `AzeCaught.NoteFound` with the client language (`GetLocale`) and the unit's class token.
- The client has no call that lists all creatures (feature log, T1). A live NPC gives id, name, level, classification,
  type, family, sex, power type, class, reaction, map and its look; health, power and combat stats are hidden or 0.
- Messages: none (102 adds the guild collection).

## Localization
No player-facing text. Names are client text per language; a missing language falls back to English, then any.

## Limits and known issues
- The first file comes from one account's two characters: levels 41-50 dominate (113 of 191), low levels are thin.
- A seen list has no language: names are tagged by guessing (type names); Humanoid-only lists may be mis-tagged.
- Dev test creatures (`/ggd caught add` without a target) carry English names and no look: in the file, never fielded.

## Changelog line
- Creature library: the creatures NPC duels draw from, built from real player data.
