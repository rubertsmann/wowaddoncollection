# 193 Survivor shared effect building blocks: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-21 15:14 | PLAN | Feature created
- Did: scaffolded `features/193-survivor-shared-effect-building-blocks/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-21 15:15 | PLAN | Shared building blocks for the planned 189 paths
- Did: read the eleven planned 189 designs side by side with rules.ts, motion.ts and types.ts; wrote spec.md (R1-R10, T1-T9, RF1-RF5, Q1-Q3)
- Result: plan only, no code. Blocks: status store, damage areas + pulse, chain walk, friendly units, targeting, motion additions, hit context, cue table
- Evidence: features/193-survivor-shared-effect-building-blocks/spec.md
- Next: user answers Q1-Q3; then T1 (hit context) with goldens unchanged

## 2026-12-21 15:25 | DECISION | Q1-Q3 answered
- Did: recorded the answers in spec.md Decisions; added the `iced` status row; motion reads `iced` for friction (no ice field); 189 T4 Iced rewritten to the per-monster status; 189 Decisions notes 193 comes first
- Result: no open questions; plan only, no code
- Evidence: features/193-survivor-shared-effect-building-blocks/spec.md, features/189-survivor-paths-for-ten-abilities/spec.md
- Next: when the user says build: T1 (hit context), goldens must stay unchanged

## 2026-12-21 15:33 | NOTE | checkpoint commit before the break
- Did: committed the 193 plan, the 189 plan updates and the unfinished Starfall paths (prickly, highlight) as they are; tagged guildgames/plan-193 and pushed
- Result: offline suite 859 passed, 5 failed (golden runs, recorded menus, 3 Starfall path tests); all from the unfinished Starfall work
- Evidence: luajit tests/run.lua
- Next: when the user says build: finish or revert Starfall, then 193 T1-T9 (stop after T9), then the 189 paths on top
