# Dungeon bubble

Status: verifying | Since version: next minor | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Inside a Classic dungeon with shipped boss data (19 dungeons, feature 119) a round, softly glowing bubble shows in the
lower middle of the screen. Its tooltip names the dungeon and its number of bosses; a click lists the bosses in
fighting order. It is the entry point for the dungeon boss duels (ring 120, fights 116).

## How to use
- UI: hover the bubble for the dungeon; click it for the bosses; drag it anywhere (the spot is kept for the account);
  Ctrl-click hides it until you enter a dungeon again.
- It hides in combat and outside dungeons by itself. No command.

## How it works
- Data (SavedVariables): `GuildGamesDB.ui.dungeonBubble = { left, top }` (UIParent units), read through
  `Model.DungeonBubbleSettings`; a missing or broken value gives the default spot.
- Messages: no change (local only).
- Modules: `UI/DungeonBubble.lua` (frame, glow, drag, events: entering world + a recheck after 1 s, zone change,
  combat start/end); `Dungeons.BubbleDungeon` (which dungeon); `Model.DungeonBubbleSpot/Lines`,
  `Model.DungeonBossListText`; `UIHelpers.MakeRound`. The journal area is `dungeon.bubble`.
- A click calls `addon.DungeonRing.Toggle(key)` when the ring (120) exists, else prints the list.

## Localization
3 texts EN/DE. Dungeon and boss names come from the shipped data in the client language (enUS otherwise).

## Limits and known issues
- Raids have no data, so no bubble.
- Scarlet Monastery and Dire Maul show one bubble for all wings (one instance id each).
- The tooltip shows the number of bosses, not yet how many are beaten (116).

## Verification
See [verify.md](verify.md): every row passes offline and in the game (the user's check).
