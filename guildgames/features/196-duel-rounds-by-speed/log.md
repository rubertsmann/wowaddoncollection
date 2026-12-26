# 196 Duel rounds by speed: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-26 08:48 | PLAN | Feature created
- Did: scaffolded `features/196-duel-rounds-by-speed/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-26 08:50 | PLAN | tempo checked, spec written
- Did: read Duel, DuelSession, DuelRemote; measured the worth of speed with bot fights.
- Result: speed only decides turn 1; moves have no speed. spec.md written, no code changed.
- Evidence: speed x1.01 and x2.00: 58.9% (1v1), 52.1% (3v3) of 1500 fights each
- Next: the user answers the open questions, after the in-game check of 195.
