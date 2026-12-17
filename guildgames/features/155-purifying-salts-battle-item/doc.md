# Purifying Salts battle item

Status: verifying (offline green, in-game checks open) | Since version: next GuildGames minor (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Purifying Salts (25 AzeCoin): in a companion duel they remove burn, poison, bleed, decay, silence and taunt from your active companion and undo its lowered stats (uses your turn).

## How to use
- UI: Duel: Items > Purifying Salts. Greyed when there is nothing to cleanse.
- Commands: none

## How it works
- Catalog entry `purifyingSalts`; `RegisterItemEffect` calls `DuelAbilities.APPLY.cleanse` (the cleanse effect of the abilities, `cleanse` event and plan); `DuelMoves.Cleansable` gives the refusal `nothingToCleanse`.
- Messages: no change to any message shape.

## Localization
Name and effect line are `Text["..."]` in the catalog with German in `Locales/deDE.lua` (shop and items block); nothing of it is sent.

## Limits and known issues
- Not against stun or sleep: those skip the turn before an item can be used. Icon `Spell_Holy_DispelMagic` (exists, used elsewhere).

## Changelog line
- Purifying Salts: clear damage over time, silence, taunt and lowered stats in a companion duel.
