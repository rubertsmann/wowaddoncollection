# Campfire Kit rest item

Status: verifying (offline green, in-game checks open) | Since version: next GuildGames minor (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Campfire Kit (100 AzeCoin, care group): rests your party anywhere like at an inn: heals, revives and fills all needs.

## How to use
- UI: Inventory > Care > Campfire Kit > Use. Refused during a duel and when the party is already rested (the kit is kept).
- Commands: none

## How it works
- New kind `rest`: `Items.EFFECTS.rest` checks `Innkeeper.NeedsRest(party)` and calls `Innkeeper.RestParty` (the innkeeper's own rule). Party only, the box is untouched.
- Messages: no change to any message shape.

## Localization
Name and effect line are `Text["..."]` in the catalog with German in `Locales/deDE.lua` (shop and items block); nothing of it is sent.

## Limits and known issues
- Never auto-used. Icon `Spell_Fire_Fire` (exists).

## Changelog line
- Campfire Kit: the innkeeper's rest for your party, anywhere.
