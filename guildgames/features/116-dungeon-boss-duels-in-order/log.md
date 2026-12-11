# 116 Dungeon boss duels in order: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 16:43 | PLAN | Feature created
- Did: scaffolded `features/116-dungeon-boss-duels-in-order/` from the templates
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

## 2026-12-11 17:16 | DECISION | split further (user: "check again if the features can be split even more")
- Did: moved parts into new features: 114 -> 119 (shipped boss data: boss list, generator, guard, SetCreature
  probe); 115 -> 120 (boss ring); 116 -> 121 (boss dialogue); 118 -> 122 (books: drop, shop slot, flavor). The
  shop doubling is 123. spec.md trimmed (goal, requirements, design, tasks, decisions); INDEX titles updated. The
  user: after this split the features stay as they are.
- Result: this spec covers only its own part; the moved requirements live in the new feature.
- Evidence: features/INDEX.md rows 114-123
- Next: as before for the remaining part (see spec.md tasks).
