# 064 Auctionator prices in mail compose: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-11-30 14:44 | PLAN | Feature created
- Did: scaffolded `features/064-auctionator-prices-in-mail-compose/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-11-30 14:48 | BUILD | T1-T4 Auctionator prices
- Did: Core/Game/Api.lua (Api.AuctionPrice, Api.HasAuctionPrices), Core/View/Model.lua (ComposeView priceOf: line value, mailValue, unpriced; Model.MoneyText without zero units), UI/MailCompose.lua (right-aligned value per line, grey outside the mail; "Mail: ..." right of the button), deDE 2 strings, tests/test_auction_price.lua (new, 2), tests/test_mail_compose.lua (+2), README, CHANGELOG, docs/status.md, doc.md, verify.md
- Result: suite green; emulator with a stand-in Auctionator: values per line, "Mail: 114g 30s" = the sum of the Items to send lines
- Evidence: luajit tests/run.lua -> 456 passed, 0 failed; wow-ui-sim 0 Lua errors; evidence/sim-prices.png
- Next: in game with Auctionator after an AH scan (verify.md checklist)

## 2026-11-30 14:54 | VERIFY | prices checked in game by the user
- Did: user looked at the compose view with Auctionator in game
- Result: "Ingame it makes sense" (user); verify.md checklist item 1 ticked, R1 noted
- Evidence: user statement in chat, 2026-11-30
- Next: the check without Auctionator (no values, no error); then 064 can be done
