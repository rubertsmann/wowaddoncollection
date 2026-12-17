# Mystery Tome item

Status: verifying (offline green, in-game checks open) | Since version: next GuildGames minor (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Mystery Tome (200 AzeCoin): use it and it becomes a random spellbook: 75% common, 20% rare, 5% epic. Never a boss book or a legendary.

## How to use
- UI: Shop > Items > Spellbooks: buy. Inventory > Spellbooks > Mystery Tome > Use: the chat line names the book.
- Commands: none

## How it works
- New kind `bookBox`: `Items.MysteryBook(random)` rolls `Items.MYSTERY_WEIGHTS`, picks from `DuelAbilities.OfRarity`, and the book is given with `Items.Give`. Local only.
- Messages: no change to any message shape.

## Localization
Name and effect line are `Text["..."]` in the catalog with German in `Locales/deDE.lua` (shop and items block); nothing of it is sent.

## Limits and known issues
- No pity counter, no duplicate protection. Icon `INV_Misc_Book_09` (exists).

## Changelog line
- Mystery Tome: a random common, rare or epic spellbook.
