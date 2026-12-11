# Dungeon browser

Status: done | Since version: next GuildGames minor | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A full-screen map of every Classic dungeon, by level, where the player sees their own results (bosses beaten,
caught, waiting to be caught) and which dungeons the addon supports. Each dungeon is one icon; a click shows its
boss ring around the icon, the same ring as inside the dungeon, but nothing in the browser starts a fight or a catch.
The raids are on the map as locked icons ("not supported yet").

## How to use
- UI: `/gg` > AZEcaught > collection: the small dragon-head button right after "Duels". Drag to move the map; click
  a dungeon for its bosses; click another to switch; click the open one or empty map to close the ring. Escape, the
  close button or combat close the browser. Opened inside a dungeon, it starts on that dungeon's ring.
- Commands: none.

## How it works
- Data (SavedVariables): none new. Reads `caught.dungeons[key] = { beaten = { npc = time }, got = { npc = time } }`
  (`DungeonRun.Progress`, `PendingCatch`, new read-only `DungeonRun.Caught`).
- Messages: no change (local only).
- Modules: `Core/View/Model.lua` (pure: entries, layout, pan range and soft edge, focus, start, covered icons,
  tooltip lines); `Core/Minigames/Dungeons.lua` (`List`, `RAIDS`, `CONFIRMED`); `UI/DungeonRing.lua` (the ring body
  `NewBody`/`ShowBody`/`StopBody`, shared with the in-dungeon ring; portraits pooled per size);
  `UI/DungeonBrowser.lua` (frame, drag, icons, one open ring); `UI/AzeCaughtPanel.lua` (the button).

## Localization
All texts through `Text[...]` with German strings in `Locales/deDE.lua`; dungeon and boss names from the shipped data,
raid names from `Dungeons.RAIDS` (EN/DE). Nothing is sent.

## Limits and known issues
- Raids have no boss data; raid support is a later feature. The guild's collected creature data (live
  SavedVariables, 2026-12-11: 280 collected from 2 members, 86 learned) has no raid creature, so it cannot feed it;
  the Wowhead roster from 114 (`roster.json`) does list raid enemies and bosses (Onyxia's Lair empty).
- "Checked in game" only knows the instance ids read so far (Ragefire 389, Blackrock Spire 229), kept by hand in
  `Dungeons.CONFIRMED`.
- No zoom; one map scale.

## Changelog line
- New: dungeon browser: a full-screen map of every dungeon with your results and its boss ring, raids shown as locked.
