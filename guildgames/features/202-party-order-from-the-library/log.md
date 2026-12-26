# 202 Party order from the library: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-26 14:58 | PLAN | Feature created
- Did: scaffolded `features/202-party-order-from-the-library/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-26 15:00 | PLAN | Spec written, no code
- Did: read `UI/CompanionBox.lua`, the library tab in `UI/AzeCaughtPanel.lua`, the box model functions and feature 126; wrote spec.md and verify.md
- Result: one window with a second "party" mode; `AzeCaught.ReorderParty` already does the reorder, no stored or sent data changes
- Evidence: n/a
- Next: user answers Q1 (insert or swap) and Q2 (boxed companions only at the innkeeper) and approves; then T1

## 2026-12-26 15:22 | DECISION | Swap, and look into the box
- Did: user answered Q1 (swap the two) and Q2 (boxed companions may be looked at, moved only at an innkeeper); spec R4, R9
- Result: swap in both views; a fold button shows the box read-only
- Evidence: n/a
- Next: build T1-T6

## 2026-12-26 15:22 | TEST | Built, suite green, deployed
- Did: `ReorderParty`, `CompanionBoxLayout` modes, `UI/CompanionBox.lua`, `UI/AzeCaughtPanel.lua`, tour, German, README, CHANGELOG; the frame stub in `tests/test_load.lua` now keeps scripts
- Result: green; deployed with `python tools/pipeline/deploy.py guildgames`, `/reload` is enough
- Evidence: 935 passed, 0 failed
- Next: user runs the in-game checklist in verify.md
