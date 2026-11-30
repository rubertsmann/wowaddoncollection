# 064 Auctionator prices in mail compose: spec

- Status: verifying
- Created: 2026-11-30
- Target version: next minor (with 062, 063)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
When Auctionator is loaded, every line of the mail compose view shows the auction value of its stack, and a summary at
the bottom shows what the mail is worth.

## Requirements
- R1: Price source: `Auctionator.API.v1.GetAuctionPriceByItemID("ProfessionShare", itemID)` (copper per item, the
  last scan's price). No Auctionator, an error or no price -> no price shown; nothing else changes.
- R2: Each line shows the value of its stack at its right edge: Items to send lines count x price; Mats and Crafted
  lines the order's need x price.
- R3: Summary at the bottom: "Mail: <value>" = the sum of the Items to send lines; "(n without price)" when some
  lines in the mail have no price. Shown only with Auctionator.
- R4: Money as `12g 30s 5c` (zero leading units left out), in the game's coin colours.

## Non-goals
- Other price sources (TSM etc.), price age, vendor prices, prices in the mailbox panel rows or the order window.
- Buying missing mats.

## Design
- `Core/Game/Api.lua` (changed): `Api.AuctionPrice(itemID)` (guarded call, nil on anything unexpected).
- `Core/View/Model.lua` (changed): `ComposeView(entries, selection, itemName, mailableCounts, priceOf?)` gives each line
  `value` (nil without price) and the view `mailValue`, `unpriced`, `priced`; `Model.MoneyText(copper)`.
- `UI/MailCompose.lua` (changed): right-aligned price per line, summary next to the main button.
- `Locales/deDE.lua`: summary strings.
- Data shape: none. Messages: none. Auctionator is an optional dependency (`## OptionalDeps`? not needed: the price is
  read at refresh time, after all addons loaded).

## Tasks
- [x] T1 (S): `Api.AuctionPrice`. Verify: test with a fake Auctionator (price, nil, error, missing API).
- [x] T2 (S): ComposeView values, mail value, unpriced count; MoneyText. Verify: tests.
- [x] T3 (M): UI price column and summary; deDE. Verify: emulator with a fake Auctionator.
- [x] T4 (S): docs. Verify: read.

## Review Focus
1. RF1: Auctionator missing or its API changed -> no error, no prices. Pinned by: T1.
2. RF2: a line whose count is capped by the bags -> value of what goes into the mail. Pinned by: T2.
3. RF3: a huge value (Corruption tree, thousands of items) -> formatted, no overflow. Pinned by: T2.

## Cross-cutting checklist
- [x] Protocol: unchanged (prices are never sent).
- [x] Stored data: unchanged.
- [x] Trust model: prices come from the local Auctionator only.
- [x] Localization: summary strings in deDE.
- [x] Load order: unchanged.
- [x] Packaging: no new file.
- [x] Tests: Api.AuctionPrice and the view values.
- [x] Docs: README, CHANGELOG, doc.md.

## Decisions
- 2026-11-30: Auctionator prices inline per item stack with a summary at the bottom. (user)
- 2026-11-30: Mats/Crafted lines show the value of the order's need, Items to send lines the value of what goes in;
  the summary is the mail's value. (claude)

## Open questions
- none
