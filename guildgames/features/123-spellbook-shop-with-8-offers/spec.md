# 123 Spellbook shop with 8 offers: spec

- Status: verifying (built and tested offline; in-game look open)
- Created: 2026-12-11
- Target version: next GuildGames minor
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | changes [098](../098-companion-duels-daily-rotating-spellbook-shop/spec.md); used by 122

## Goal
The daily spellbook shop offers 8 books instead of 4 (two rows of common, common, rare, epic; on a legendary day both epic slots are legendary), in compact one-line rows so all 8 fit the Shop panel.

## Background (what is known before this feature)
- 098: 4 offers a day (`BookShop.SLOTS`), slot 4 legendary on about one day in seven, each bought once per
  character per day (`caught.bookShop` marks per slot). The Shop panel (300 x 338) held 4 rows of 60 px.

## Requirements
- R1 8 offers a day: `SLOTS = common, common, rare, epic, common, common, rare, epic`; same for everyone.
- R2 Slots 1-4 offer exactly what the 4-book shop offered (same seeds, computed first), so the update day changes no
  shown or bought offer.
- R3 Legendary days: slots 4 and 8 (`LEGENDARY_SLOTS`) offer two different legendary books.
- R4 Rows: one line each (book icon in its rarity border, element icon, name in the rarity colour, the "nobody can
  learn it" warning, price, Buy or Sold); element and rarity by name in the tooltip; no overlap (layout test 0-8).
- R5 Saved marks for slots 1-8 are kept; anything else is dropped (older builds drop 5-8).

## Non-goals
- Boss books in slot 8 (122). Prices unchanged.

## Design
- `Core/Minigames/BookShop.lua` (`SLOTS`, `LEGENDARY_SLOTS`), `UI/ShopView.lua` (`Layout`: 8 compact rows),
  `UI/BookShopView.lua` (no rarity line; element/rarity in the tooltip), `tests/test_book_shop.lua`,
  `tests/test_load.lua`.
- Data shape: `caught.bookShop.b` slots 1..8 (was 1..4); sanitized by `#SLOTS`.
- Pure logic in `Core/Minigames/` or `Core/Data/`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): 8 slots, two legendary slots, compact rows, tests. Verify: `luajit tests/run.lua` -> `610 passed, 0 failed`.
- [ ] T2 (S): in game: 8 rows fit, names readable (German too), Buy and Sold, tooltip shows element and rarity.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: slots 1-4 change on the update day -> stability test over 61 days incl. legendary days. T1.
2. RF2: a long German name in 98 px -> `FitText` shrinks it; checked in game. T2.
3. RF3: an older build with 4 slots meets marks 5-8 -> dropped there, no error. T1 (sanitize by `#SLOTS`).

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [ ] Protocol: unchanged (local only), to confirm in build.
- [ ] Stored data: `caught.bookShop.b` slots 1..8; no migration; older builds drop 5..8.
- [x] Trust model: n/a: no peer data.
- [ ] Localization: only ids/keys stored; texts EN/DE through `Text[...]`; boss names from the shipped data per language.
- [ ] Load order: no new file.
- [ ] Packaging: no dev tool shipped; `features/` ignored; `tools/pipeline.json` `ship` unchanged.
- [ ] UI layout: layout test `load: spellbook shop does not overlap (items, books 0-8 offers, sold and unsold)`.
- [ ] 3D models: n/a.
- [ ] Tests: listed in Tasks.
- [ ] Docs: README, CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-11: double the amount of books in the shop. (user)
- 2026-12-11: slots 1-4 stay as they were; the second row repeats the rarities; on a legendary day both epic slots
  are legendary; rows become one line to fit. (claude)

## Open questions
- none
