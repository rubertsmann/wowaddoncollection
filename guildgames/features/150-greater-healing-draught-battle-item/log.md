# 150 Greater Healing Draught battle item: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:18 | PLAN | Feature created
- Did: scaffolded `features/150-greater-healing-draught-battle-item/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:21 | PLAN | Spec written
- Did: filled spec.md (goal, 5 requirements, 5 tasks, 3 review focus items, checklist) and the verify.md rows from the 11-item plan
- Result: planned; open questions listed in spec.md
- Evidence: n/a (plan only)
- Next: answer the open questions, then T1

## 2026-12-17 17:57 | BUILD | T1-T5 built
- Did: `Core/Minigames/DuelMoves.lua` `GREATER_DRAUGHT_SHARE = 0.65`, `share` on each battle item's effect entry and
  the `greaterDraught` effect (order 2, salts move to 3); `Core/Minigames/Items.lua` catalog entry (50 AzeCoin,
  `INV_Potion_53`) and the outside branch reads `DuelMoves.ITEMS[id].share`; deDE keys; tests in test_duel,
  test_healing_items, the expected item lists in test_load/test_healing_items/test_items; README, CHANGELOG, doc.md
- Result: suite green; the Items tab and the duel Items menu needed no code (both built from the catalog)
- Evidence: `luajit tests/run.lua` -> 747 passed, 0 failed
- Next: deploy, then the in-game checklist in verify.md (buy, duel use, outside use, icon look); ships in the release
  with 151-155 and 160

## 2026-12-17 17:59 | BLOCKED | In-game checks
- Did: `python tools/pipeline/deploy.py guildgames` -> GuildGames-Dev: 121 files, 4 written, 0 removed
- Result: deployed; `/reload` is enough (no TOC change)
- Evidence: deploy output above
- Next: user runs the verify.md in-game checklist (buy, duel use 65%, Items tab use 65%, icon look); then 151
