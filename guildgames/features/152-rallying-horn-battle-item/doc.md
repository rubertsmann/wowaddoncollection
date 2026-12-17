# Rallying Horn battle item

Status: verifying (offline green, in-game checks open) | Since version: next GuildGames minor (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Rallying Horn (30 AzeCoin): in a companion duel your active companion's attack rises by 2 stages (uses your turn).

## How to use
- UI: Duel: Items > Rallying Horn. Greyed at +3 attack.
- Commands: none

## How it works
- Catalog entry `rallyingHorn` (kind battle, no wound); `RegisterItemEffect` with `context.Boost("self", "atk", DuelMoves.ITEM_STAGES)`; refused `limit` at `STAGE_LIMIT`. Stages end on a switch as usual.
- Messages: no change to any message shape.

## Localization
Name and effect line are `Text["..."]` in the catalog with German in `Locales/deDE.lua` (shop and items block); nothing of it is sent.

## Limits and known issues
- Duel only; the inventory Use button explains where it is used. Icon `INV_Misc_Horn_01` not yet checked in game.

## Changelog line
- Rallying Horn: +2 attack stages in a companion duel.
