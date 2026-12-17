# Heart Locket trinket

Status: verifying (offline green, in-game checks open) | Since version: next GuildGames minor (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Heart Locket (900 AzeCoin, a trinket): while worn, the first heart each companion would lose to neglect each day (UTC) is kept.

## How to use
- UI: Inventory > Trinkets > Put on. The hearts history shows a "Heart Locket" row with 0 when it kept one.
- Commands: none

## How it works
- Catalog entry `heartLocket` (`trinket = "heartGuard"`); `AzeCaught.LocketKeeps` in `loseHeartsToNeglect`; companion field `locketDay` (UTC day, `Wallet.DayOf`), sanitised on load; ledger row `{ r = "heartLocket", d = 0 }`.
- Messages: no change to any message shape.

## Localization
Name and effect line are `Text["..."]` in the catalog with German in `Locales/deDE.lua` (shop and items block); nothing of it is sent.

## Limits and known issues
- One heart per companion per day; later losses that day go through. Takes the one trinket slot. Icon `INV_Jewelry_Necklace_01` not yet checked in game.

## Changelog line
- Heart Locket: a trinket that keeps the first neglect heart per companion each day.
