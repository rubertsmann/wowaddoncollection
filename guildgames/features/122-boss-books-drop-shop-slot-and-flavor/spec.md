# 122 Boss books: drop, shop slot and flavor: spec

- Status: planned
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
- `Core/Minigames/BookShop.lua` (slot 8 draws from boss moves, slot 4 from the others), `Core/Minigames/Items.lua`
  (boss books), 116 `Finish` (the drop), tooltips (`UI/AbilitiesView.lua`, `UI/BookShopView.lua`, inventory),
  `Locales/deDE.lua` (the template).
- Data shape: book item ids in the inventory (`Items.BookID`), as today.
- Pure logic in `Core/Minigames/` or `Core/Data/`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [ ] T1 (S): shop pools by slot (tests: slot 4 never a boss book, slot 8 always one on legendary days).
- [ ] T2 (S): the drop on the first win; tests (once, a reload, a full stack).
- [ ] T3 (S): flavor line in every tooltip; tests (missing name -> fallback). In game: a boss book dropped and bought.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: slots 1-4 change on the update day -> 123's stability test stays green. T1.
2. RF2: "Learned from  in ." with a missing name -> fallback. T3.
3. RF3: an older build loads a boss book id -> dropped as unknown, no error. T2.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [ ] Protocol: unchanged (local only), to confirm in build.
- [ ] Stored data: book ids in `caught.items` as today; older builds drop unknown ids (check).
- [x] Trust model: n/a: no peer data.
- [ ] Localization: only ids/keys stored; texts EN/DE through `Text[...]`; boss names from the shipped data per language.
- [ ] Load order: no new file.
- [ ] Packaging: no dev tool shipped; `features/` ignored; `tools/pipeline.json` `ship` unchanged.
- [ ] UI layout: tooltips only; `docs/ui-rules.md`.
- [ ] 3D models: n/a.
- [ ] Tests: listed in Tasks.
- [ ] Docs: README, CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-11: one book per boss, dropped on the first win; also available as legendary books; flavor text saying
  where they came from. (user)
- 2026-12-11: double the books in the shop (123); boss books take the second legendary slot, so the 10 old
  legendaries keep slot 4. (user: "double the amount of books"; the slot split: claude, to confirm)
- 2026-12-11: split from 118 (user: split the features further). (user)

## Open questions
- none
