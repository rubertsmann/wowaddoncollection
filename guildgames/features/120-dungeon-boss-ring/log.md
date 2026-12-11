# 120 Dungeon boss ring: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 17:14 | PLAN | Feature created
- Did: scaffolded `features/120-dungeon-boss-ring/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 17:16 | PLAN | spec written (split out of 114/115/116/118)
- Did: wrote spec.md from the requirements moved out of the feature named in its Links line, plus the user's
  decisions that belong here.
- Result: planned.
- Evidence: spec.md
- Next: see spec.md Tasks T1 (119 first: 115-118 and 120-122 need its shipped data).

## 2026-12-11 18:18 | BUILD | T1 layout and T2 ring frame
- Did: `Core/View/Model.lua` DungeonRingLayout/States/BossLines; `UI/DungeonRing.lua` (dimmed click-catcher, ring
  frame in UISpecialFrames, portraits through PetView.Portrait with a type-icon fallback, gold glow on the next boss,
  dim + lock on locked, green ring + check on beaten, staggered fly-in tween finished on every close, closes on
  combat / leaving the dungeon); both TOCs; deDE 5 keys; `tests/test_dungeon_ring.lua` (4 tests); README, CHANGELOG.
- Result: one ring for 1..25 bosses without overlap; Escape, click outside, combat, zone change close it.
- Evidence: `luajit tests/run.lua` -> `622 passed, 0 failed`; deploy `GuildGames-Dev: 114 files, 5 written, 0 removed`
- Next: user: restart the game (TOC changed), in a dungeon click the bubble; check the in-game list in verify.md.

## 2026-12-11 18:21 | VERIFY | fly-in confirmed in game
- Did: the user opened the ring in game.
- Result: the fly-in animation works ("the animations look nice"). States, tooltips, the click line and the closing
  ways are not reported yet.
- Evidence: user message; verify.md R1 row
- Next: user: checklist items 2-4 in verify.md; then commit 120 and mark it done.

## 2026-12-11 18:26 | NOTE | committed c6a4567
- Did: committed the ring (user: "commit"); status stays verifying.
- Result: c6a4567 feat(guildgames): dungeon boss ring
- Evidence: `luajit tests/run.lua` -> `622 passed, 0 failed`
- Next: user: in-game checklist items 2-4 in verify.md; then mark 120 done with c6a4567.
