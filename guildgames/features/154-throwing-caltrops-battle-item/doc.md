# Throwing Caltrops battle item

Status: verifying (offline green, in-game checks open) | Since version: next GuildGames minor (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Throwing Caltrops (25 AzeCoin): in a companion duel they hit the opponent for physical damage (power 40) with your companion's attack; they never miss (uses your turn).

## How to use
- UI: Duel: Items > Throwing Caltrops.
- Commands: none

## How it works
- Catalog entry `caltrops`; `RegisterItemEffect` with `context.Damage(DuelMoves.CALTROPS_POWER, { element = "physical" })`: the normal roll, block, guard, shield and counter rules.
- Messages: no change to any message shape.

## Localization
Name and effect line are `Text["..."]` in the catalog with German in `Locales/deDE.lua` (shop and items block); nothing of it is sent.

## Limits and known issues
- Duel only. Icon not yet checked in game.

## Changelog line
- Throwing Caltrops: a power-40 physical hit in a companion duel.
