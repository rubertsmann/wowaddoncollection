# 066 Guild-only sync: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-01 12:26 | PLAN | Feature created
- Did: scaffolded `features/066-guild-only-sync/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-01 12:26 | PLAN | spec written
- Did: spec.md: GuildGames switches to guild-only sync on the library option from professionshare 065; hard cut protocol 2.0, announcement, in-flight stakes at the cut, GAMES size measurement
- Result: 7 requirements, 7 tasks, 3 review focus items, 3 open questions
- Evidence: features/066-guild-only-sync/spec.md
- Next: wait for professionshare 065 (library option); user answers cut date and stake handling; then T1 measurement
