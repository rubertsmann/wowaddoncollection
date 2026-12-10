# 098 Companion duels: daily rotating spellbook shop: spec

- Status: done (in-game QA run; star look and icon check accepted open; not committed)
- Created: 2026-12-09
- Target version: 1.6.0 (with 097)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)
- Depends on: 096, 097.

## Goal
A shop section that offers 4 spellbooks a day, the same for the whole guild, each buyable once per character.

## Requirements
- R1: 4 offers per server day (UTC): slots 1-2 common, slot 3 rare, slot 4 epic, or legendary on about one day in
  seven. Day = `LaneRunner.DailySeed(now)`'s UTC day; for each slot `Duel.Seed("books:" .. day .. ":" .. slot)`
  indexes the abilities of the slot's rarity in catalog order (not retired); a repeat takes the next one in that list.
  Legendary day: `Duel.Seed("books:" .. day) % 7 == 0`. Every member with the same version sees the same books.
- R2: Prices: common 100, rare 300, epic 800, legendary 2000 AzeCoin (wallet as every shop buy; refused with
  `funds`).
- R3: Each offer can be bought once per character per day; a bought slot shows "Sold". The bought marks reset with
  the day.
- R4: The Shop view gets two sub-sections, switched at its top: "Items" (today's list) and "Spellbooks": 4 rows
  (rarity colour, "Tome: <name>", element and rarity, price, ability tooltip, Buy / "Sold") and "New books in 5 h 12 min";
  after a buy the status line says "Teach it in Abilities." (sketch: 097 evidence/ui-walkthrough.md)
- R5: A legendary day shows a small gold banner on the Shop tab button until the Shop tab is opened that day
  (`caught.bookShop.seen = day`).

- R6: Clean UI (`docs/ui-rules.md`). A book row: book icon, element icon, rarity border, name in a fixed truncated
  box, price with the coin icon, Buy button or a "Sold" stamp icon; the countdown is a clock icon with "5h 12m";
  after a buy the Abilities view button glows (`Animate.Glow`) instead of the status line (its text moves to the
  tooltip); the legendary banner (R5) is a small gold star badge. The Shop layout's overlap test covers the
  sub-switch and 4 rows, sold and unsold.
## Non-goals
- Selling books back, restocks, per-character offers.

## Design
- `Core/Minigames/BookShop.lua` (new, pure): `Offers(day)`, `Buy(day, slot, now)`; stored `caught.bookShop = { d, b = { [slot] = true }, seen }` (local, optional, sanitized; no schema bump).
- `UI/ShopView.lua`: the section; `UI/Window.lua`: the tab banner.
- Message shape: none.

## Tasks
- [x] T1 (M): `BookShop.Offers` (deterministic, rarity slots, legendary 1/7, no repeats). Verify: test "same day same offers", "legendary about 1 in 7 over 700 days".
- [x] T2 (S): `BookShop.Buy` (funds, sold, day change). Verify: test "buy once", "new day resets".
- [x] T3 (M): Shop section with cards and countdown. Verify: in-game.
- [x] T4 (S): legendary banner. Verify: in-game (or `/ggd` day override).
- [x] T5 (S): dev command to preview another day's offers (`/ggd books <day>`). Verify: in-game.
- [x] T6 (S): Spellbooks layout + overlap test, icons, glow. Verify: test_load "spellbook shop does not overlap"; in-game screenshot.

## Review Focus
1. RF1: buying at 23:59:59 UTC with the window open past midnight -> `Buy` gets the day the card was built for; if that
   is no longer today it is refused with "The offer changed." and the section redraws. Pinned by: T2
2. RF2: two members on different versions (catalog grew) -> they may see different books; the shop never offers an id the client doesn't know. Pinned by: T1
3. RF3: a stored `bookShop` from yesterday -> treated as empty. Pinned by: T2

## Cross-cutting checklist
- [x] UI layout: `docs/ui-rules.md` (no overlap: layout rects + overlap test per state; icons first, text in tooltips).
- [x] Protocol: none (local).
- [x] Stored data: `caught.bookShop` optional, sanitized.
- [x] Trust model: local only.
- [x] Localization: section texts.
- [x] Load order: BookShop after DuelAbilities and Items.
- [x] Packaging: n/a.
- [x] Tests: test_book_shop.lua.
- [x] Docs: README, CHANGELOG, doc.md, `guildgames-new-item` economy table (book prices).

## Decisions
- 2026-12-09: user: 4 books per day.
- 2026-12-09: user: prices 100 / 300 / 800 / 2000 AzeCoin.
- 2026-12-09: user: the same offer for the whole guild (from the server day).
- 2026-12-09: user: each offer once per character per day.
- 2026-12-09: user: legendary rarely (slot 4 about one day in seven).
- 2026-12-10: every legendary is type-bound now (096 R9); offers stay the same for the whole guild, the card warns when
  none of my companions fits instead of filtering the offer.

- 2026-12-10: user (menu placement): the daily books are a sub-section "Spellbooks" of the Shop view (switch Items / Spellbooks at the top).
- 2026-12-10: user: clean UI is a priority: nothing may overlap, not even a little; icons first, text in tooltips (`docs/ui-rules.md`). Book rows as icons, Sold stamp, clock, Abilities glow (R6).

- 2026-12-10: claude: day = floor(now / 86400) (`BookShop.Today`; the same UTC day as `LaneRunner.DailySeed`). A
  rarity without a teachable ability leaves its slot out. The section switch is two buttons "Items" / "Spellbooks"
  at the Shop's top with the pool as a coin amount beside them; the Spellbooks switch carries a small star on a
  legendary day. After a buy the status line says "Bought Tome: X." and the Abilities tab glows. The dev preview
  `/ggd books +n` shifts the shop day in memory (`BookShop.devOffset`).

## Open questions
- none
