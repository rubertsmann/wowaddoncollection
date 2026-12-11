# 122 Boss books: drop, shop slot and flavor: spec

- Status: verifying
- Created: 2026-12-11
- Target version: next GuildGames minor
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | split from [118](../118-ability-books-from-dungeon-boss-abilities/spec.md); needs 118 (moves), 116 (first win), 123 (8 offers)

## Goal
Each boss move (118) has a legendary spellbook: the first win against that boss drops it, the daily shop offers boss books in its second legendary slot, and every boss move and book says where it came from.

## Background (what is known before this feature)
- 097/098 spellbooks and the daily shop (`Core/Minigames/BookShop.lua`, `Core/Minigames/Items.lua` `BookID`);
  123 doubles the shop to 8 offers with legendary slots 4 and 8.
- 116 `Finish` knows the first win per boss.

## Requirements
- R1 Drop: the first win against a dungeon boss puts that boss's book into the inventory (once per character).
- R2 Shop: on a legendary day slot 4 offers a legendary book of the catalog (the 10 existing ones), slot 8 a boss
  book; the pools never mix, so the old legendaries stay visible.
- R3 Flavor: the move's and the book's tooltip say "Learned from <boss> in <dungeon>." (DE "Erlernt von <Boss> in
  <Dungeon>."), one EN/DE template and the shipped names (119) in the client's language; enUS fallback.

## Non-goals
- The moves themselves (118). Selling boss books outside legendary days.

## Design
- `Core/Minigames/BookShop.lua`: `BOSS_SLOT = 8`; on a legendary day slot 8 draws from `DuelAbilities.BossMoves()`,
  slot 4 from `OfRarity("legendary")` (which leaves boss moves out, 118).
- `Core/Minigames/DungeonRun.lua` `Finish`: the first win gives the boss move's book (`Items.Give`, reason
  "dungeon"); `result.book` (nil when the stack is full); the chat line in `UI/NpcDuelButton.lua` FinishDungeon.
- `DuelAbilities.Flavor(entry, locale)`: "Learned from <boss> in <dungeon>." from the shipped names at show time
  (the move's short name when the boss is missing). Tooltips: AbilitiesView (cards and lists), BookShopView,
  AzeCaughtPanel move icons, DuelView move cards, ShopView and CatchItems item tooltips.
- Data shape: book item ids in the inventory (`Items.BookID`), as today.
- Pure logic in `Core/Minigames/` or `Core/Data/`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): shop pools by slot (test_book_shop "on a legendary day slot 8 offers a boss book ...").
- [x] T2 (S): the drop on the first win (test_dungeon_catch "boss books: ...": once, a full stack).
- [ ] T3 (S): flavor line in every tooltip (offline: Flavor test incl. the fallback); in game: a boss book dropped
  and bought.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: slots 1-4 change on the update day -> 123's stability test stays green. T1.
2. RF2: "Learned from  in ." with a missing name -> fallback. T3.
3. RF3: an older build loads a boss book id -> dropped as unknown, no error. T2.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (local only).
- [x] Stored data: book ids in `caught.items` as today; older builds drop unknown ids (Items.SanitizePersisted).
- [x] Trust model: n/a: no peer data.
- [x] Localization: 2 new keys EN/DE; names from the shipped data per language at show time.
- [x] Load order: no new file.
- [x] Packaging: unchanged.
- [x] UI layout: tooltip lines only.
- [x] 3D models: n/a.
- [x] Tests: listed in Tasks.
- [x] Docs: README, CHANGELOG, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-11: one book per boss, dropped on the first win; also available as legendary books; flavor text saying
  where they came from. (user)
- 2026-12-11: double the books in the shop (123); boss books take the second legendary slot, so the 10 old
  legendaries keep slot 4. (user: "double the amount of books"; the slot split: claude, to confirm)
- 2026-12-11: split from 118 (user: split the features further). (user)

- 2026-12-11: the slot split (old legendaries slot 4, boss books slot 8) taken as proposed: the user's goal is to
  finish without stopping. (claude)
- 2026-12-11: the shop offers every boss's book, not only bosses this character has beaten (the offers are the same
  for the whole guild). (claude)

## Open questions
- none
