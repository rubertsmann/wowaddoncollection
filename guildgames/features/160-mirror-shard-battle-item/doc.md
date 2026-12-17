# Mirror Shard battle item

Status: verifying (offline green, in-game checks open) | Since version: next GuildGames minor (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Mirror Shard (80 AzeCoin): in a companion duel your active companion uses the opponent's last move, with its own strength. Turn a dungeon boss's own move against it.

## How to use
- UI: Duel: Items > Mirror Shard after the opponent used a move. Not after a move that charges first, not twice in a row.
- Commands: none

## How it works
- Catalog entry `mirrorShard`; `DuelMoves.MirrorMove` finds the opponent active duelist's `lastMove`; `context.UseMove` emits `mirror` and runs that move's resolve in a new context of the user (same turn random, no cooldown, no lastMove). Side field `lastItem` (in the duel state only) refuses a second shard in a row. `PLANS.mirror`: a silver ring and shard from the opponent.
- Messages: no change to any message shape.

## Localization
Name and effect line are `Text["..."]` in the catalog with German in `Locales/deDE.lua` (shop and items block); nothing of it is sent.

## Limits and known issues
- Duels need the same addon version on both sides (new event kind, new state field). Icon `INV_Misc_Gem_Crystal_01` not yet checked in game.

## Changelog line
- Mirror Shard: use the opponent's last move against it in a companion duel.
