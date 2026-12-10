# Companion duels: daily rotating spellbook shop

Status: done | Since version: 1.6.0 (planned) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Shop > Spellbooks offers 4 spellbooks per day (UTC), the same for the whole guild: 2 common, 1 rare and 1 epic, or a
legendary instead of the epic on about one day in seven. Each offer can be bought once per character per day.

## How to use
- AZEcaught > Shop: switch "Items" / "Spellbooks" at the top. Each row: book (ability icon in its rarity border),
  element, name, element and rarity, price, Buy or a green tick once bought. The clock shows when new books come.
- A warning sign on a row: none of your companions can learn that book yet (the offer stays).
- A legendary day puts a gold star on the Shop tab until you open the Shop, and on the Spellbooks switch.
- After a buy the Abilities tab glows: teach the book there.
- Dev build: `/ggd books [+n | -n | 0 | legendary]` previews another day (the Shop follows; buys count for it).

## How it works
- `Core/Minigames/BookShop.lua` (pure): `Today`, `SecondsLeft`, `IsLegendaryDay` (`Duel.Seed("books:" .. day) % 7 == 0`),
  `Offers(day)` (per slot `Duel.Seed("books:" .. day .. ":" .. slot)` over `DuelAbilities.OfRarity`, a repeat takes the
  next), `BuyRefusal`/`Buy` (wallet kind "shop", note = book id), `LegendaryUnseen`/`MarkSeen`, `SanitizePersisted`.
- Data (SavedVariables): `caught.bookShop = { d = day, b = { [slot] = true }, seen = day }` (optional, sanitized on
  load; marks of another day count as none; cleared with the wallet reset). No schema bump.
- Messages: none (local).
- UI: `ShopView.Layout` places the switch, pool, list or offers; `UI/BookShopView.lua` fills the offers and the clock;
  `UI/AzeCaughtPanel.lua` the tab star, `GlowView`, the clock tick.

## Localization
Section texts, refusals and tooltips in deDE; book names from 097.

## Limits and known issues
- Clients with different ability catalogs (versions) may see different offers.
- No restock, no selling back.

## Changelog line
- Spellbook shop: 4 books a day for the guild, 100 / 300 / 800 / 2000 AzeCoin, each once per day.
