# Field Surgeons Satchel trinket

Status: verifying (offline green, in-game checks open) | Since version: next GuildGames minor (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Field Surgeon's Satchel (700 AzeCoin, a trinket): while worn, your companions' wounds heal twice as fast (50% per hour instead of 25%).

## How to use
- UI: Inventory > Trinkets > Put on. It takes the one trinket slot (the Sleeping Bed is the other choice).
- Commands: none

## How it works
- Catalog entry `surgeonSatchel` (`trinket = "fastMend"`); `Wounds.RegenPerHour()` is the one rate, read by `Wounds.Pct` and the state text; `Items.Wear` settles the party's wounds before the slot changes.
- Messages: no change to any message shape.

## Localization
Name and effect line are `Text["..."]` in the catalog with German in `Locales/deDE.lua` (shop and items block); nothing of it is sent.

## Limits and known issues
- Critical needs still stop recovery. Icon `INV_Misc_Bag_11` not yet checked in game.

## Changelog line
- Field Surgeon's Satchel: a trinket that doubles wound recovery.
