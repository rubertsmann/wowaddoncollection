# 117 Catch a dungeon boss after the win: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 16:43 | PLAN | Feature created
- Did: scaffolded `features/117-catch-a-dungeon-boss-after-the-win/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 16:45 | PLAN | spec written (split from 114)
- Did: wrote spec.md from the user's description of the dungeon experience (114 log, 16:45 DECISION): goal,
  requirements, design, tasks, review focus, decisions, open questions.
- Result: planned; depends on 114's shipped data (`Core/Data/DungeonData.lua`, not built yet).
- Evidence: spec.md
- Next: the user answers this spec's open questions; build after 114 T4b.

## 2026-12-11 16:47 | DECISION | user answered the open questions
- Did: recorded the answers in spec.md (requirements and Decisions): 116 boss +5 / team +2, progress never resets;
  117 the first win always catches; 118 one book per boss, dropped on the first win.
- Result: no open user question left in this spec.
- Evidence: spec.md Decisions 2026-12-11 (user)
- Next: build after 114 T4b (shipped dungeon data).

## 2026-12-11 19:26 | BUILD | T1 + T2 catch logic, window, ring state, dev commands
- Did: `DungeonRun.PendingCatch/NoteCaught/Reset`, `got` in SanitizePersisted (Core/Minigames/DungeonRun.lua);
  `AzeCaught.DungeonCatch`, `info.dg` in CleanInfo/CatchOrigin (Core/Minigames/AzeCaught.lua); origin line names the
  dungeon (UI/AzeCaughtPanel.lua); `Model.DungeonRingStates` "catch" + tooltip line, `Model.DungeonCatchLayout`
  (Core/View/Model.lua); UI/DungeonCatch.lua (new, TOC after DungeonDialogue); ring: catch state, rope badge, click
  opens the window, the model takes no mouse (bigger hitbox, the user's report), click burst (UI/DungeonRing.lua);
  FinishDungeon opens the window when free (UI/NpcDuelButton.lua); duel victory celebration with particles
  (UI/DuelView.lua); `/ggd dungeon state|ring|talk|beat|catch|reset` (UI/DungeonDev.lua); 7 DE keys.
- Result: offline suite green; deployed (117 files, 10 written).
- Evidence: `luajit tests/run.lua` -> 637 passed, 0 failed
- Next: in-game checklist in verify.md (user's final test run); continue with 118.

## 2026-12-11 19:26 | DECISION | the user's goal for the chain
- Did: the user asked to implement every remaining dungeon feature without stopping, one final in-game test run for
  all of them, many dev helper commands, a bigger ring click area, particles for animations and celebrations.
- Result: 117 left at verifying with its checklist; the chain continues.
- Evidence: user message 2026-12-11
- Next: 118.
