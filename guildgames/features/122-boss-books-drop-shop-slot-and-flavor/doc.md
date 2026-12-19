# 122 Boss books: drop, shop slot and flavor

## What it does
- The first win against a dungeon boss drops the book of its boss move (118): chat "<boss> dropped a book: Tome:
  <move>." (none when that book's stack is full; the win still counts).
- On a legendary shop day (about one in seven) the daily book shop offers a catalog legendary in slot 4 and a boss
  book in slot 8 (2000 AzeCoin), the same for the whole guild.
- Every boss move and boss book tooltip ends with "Learned from <boss> in <dungeon>." in the client's language.

## How it works
- `BookShop.BOSS_SLOT = 8` draws from `DuelAbilities.BossMoves()`; the other slots from `OfRarity` (no boss moves).
- `DungeonRun.Finish` gives the book (`Items.Give(..., "dungeon")`), `result.book`.
- `DuelAbilities.Flavor(entry, locale)`: shipped names at show time, the move's short name as the fallback.

## Dev commands
`/ggd dungeon book [key] [n]` (a boss book into the bags), `/ggd dungeon beat [key] [n]` (drops the books too).

## Verified
See [verify.md](verify.md).

> Changed by 184: the book no longer drops on the first win; the catch gives it, with a reveal in the catch window
> (features/184-boss-book-reveal-after-the-catch/doc.md).
