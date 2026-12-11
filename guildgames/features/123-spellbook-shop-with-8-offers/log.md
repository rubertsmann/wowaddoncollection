# 123 Spellbook shop with 8 offers: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 17:14 | PLAN | Feature created
- Did: scaffolded `features/123-spellbook-shop-with-8-offers/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 17:16 | BUILD | T1 8 offers, two legendary slots, compact rows
- Did: (user: "double the amount of books in the shop") `Core/Minigames/BookShop.lua` (`SLOTS` 8: common, common,
  rare, epic twice; `LEGENDARY_SLOTS` 4 and 8), `UI/ShopView.lua` (8 one-line rows of 28 px, 31 px apart),
  `UI/BookShopView.lua` (no rarity text line; element and rarity in the tooltip), `tests/test_book_shop.lua` (8
  offers, both legendary slots different, slots 1-4 equal to the 4-book shop over 61 days, marks 5-8 kept, 9 dropped),
  `tests/test_load.lua` (overlap test 0-8 offers, eight rows). Dev copy deployed (3 files written).
- Result: offline green; the look in game is not checked.
- Evidence: `luajit tests/run.lua` -> `610 passed, 0 failed`
- Next: in game (user): AZEcaught > Shop > Spellbooks: 8 rows fit, German names readable, Buy/Sold, tooltip.
