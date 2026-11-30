# Auctionator prices in mail compose

Status: built, in-game check open | Since version: 1.10.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
With Auctionator loaded, every line of the mail compose view shows what its stack is worth at the auction house, and
the bottom right shows the value of the whole mail. Without Auctionator nothing changes.

## How to use
- Mailbox panel > Create mail: the value is at the right of each line. Items to send lines: what goes into the mail;
  Mats and Crafted lines (grey): what the order needs of it.
- "Mail: 114g 30s" next to the Create Mail button; "(n without price)" when items in the mail have no Auctionator
  price.

## How it works
- `Api.AuctionPrice(itemID)` calls `Auctionator.API.v1.GetAuctionPriceByItemID("ProfessionShare", itemID)` (the price of
  Auctionator's last scan) in a pcall; anything but a positive number counts as no price.
- `Model.ComposeView(..., priceOf)` gives each line `value` and the view `mailValue` / `unpriced`; `Model.MoneyText`
  formats copper ("12g 30s 5c", zero units left out).
- Data: none stored. Messages: none.

## Localization
"Mail: {value}" and "({n} without price)" in deDE.

## Limits and known issues
- The price is only as fresh as the last Auctionator scan; no age is shown.
- Only Auctionator is read (no TSM or vendor prices).

## Changelog line
- Mail compose shows Auctionator prices per stack and the mail's value.
