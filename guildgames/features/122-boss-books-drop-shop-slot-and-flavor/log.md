# 122 Boss books drop shop slot and flavor: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 17:14 | PLAN | Feature created
- Did: scaffolded `features/122-boss-books-drop-shop-slot-and-flavor/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 17:16 | PLAN | spec written (split out of 114/115/116/118)
- Did: wrote spec.md from the requirements moved out of the feature named in its Links line, plus the user's
  decisions that belong here.
- Result: planned.
- Evidence: spec.md
- Next: see spec.md Tasks T1 (119 first: 115-118 and 120-122 need its shipped data).

## 2026-12-11 19:47 | BUILD | T1-T3 shop slot, drop, flavor
- Did: `BookShop.BOSS_SLOT`, slot 8 from `DuelAbilities.BossMoves()` on legendary days (Core/Minigames/BookShop.lua);
  the drop in `DungeonRun.Finish` + chat line (Core/Minigames/DungeonRun.lua, UI/NpcDuelButton.lua);
  `DuelAbilities.Flavor` and the flavor line in the ability, shop, duel and item tooltips (UI/AbilitiesView.lua,
  UI/BookShopView.lua, UI/AzeCaughtPanel.lua, UI/DuelView.lua, UI/ShopView.lua, UI/CatchItems.lua); 2 DE keys.
- Result: offline suite green.
- Evidence: `luajit tests/run.lua` -> 641 passed, 0 failed
- Next: in-game checklist in verify.md (final test run).

## 2026-12-11 19:44 | NOTE | correction of the time above
- Did: the BUILD entry above says 19:47; the system clock said 19:44 when it was written (typed before reading the
  clock).
- Result: the entry's time is wrong by 3 minutes; its content stands.
- Evidence: `date` -> 2026-12-11 19:44
- Next: in-game checklist in verify.md (final test run).

## 2026-12-26 19:12 | NOTE | open checks reworded
- Did: verify.md: the book comes with the catch, the origin line belongs to own boss moves.
- Result: the checks fit the current game again; nothing was checked in the game.
- Evidence: tools/test_commands.txt has a setup for each
- Next: the open checks in the game (docs/test-commands.md)
