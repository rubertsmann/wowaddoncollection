# Stoneskin Flask battle item

Status: verifying (offline green, in-game checks open) | Since version: next GuildGames minor (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Stoneskin Flask (30 AzeCoin): in a companion duel your active companion's defense rises by 2 stages (uses your turn).

## How to use
- UI: Duel: Items > Stoneskin Flask. Greyed at +3 defense.
- Commands: none

## How it works
- Catalog entry `stoneskinFlask`; `RegisterItemEffect` with `context.Boost("self", "def", DuelMoves.ITEM_STAGES)`; same stage helper as the horn.
- Messages: no change to any message shape.

## Localization
Name and effect line are `Text["..."]` in the catalog with German in `Locales/deDE.lua` (shop and items block); nothing of it is sent.

## Limits and known issues
- Duel only. Icon `INV_Potion_67` not yet checked in game.

## Changelog line
- Stoneskin Flask: +2 defense stages in a companion duel.
