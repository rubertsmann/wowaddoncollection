# 163 Challenge big game kills: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:37 | PLAN | Feature created
- Did: scaffolded `features/163-challenge-big-game-kills/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:40 | PLAN | Spec written
- Did: split out of 149 (C2); spec.md with the entry, requirements, design, tasks and review focus; verify.md rows
- Result: plan only, no code
- Evidence: spec.md
- Next: 149 T1 (start week on pool entries), then T1

## 2026-12-16 12:10 | DECISION | Shorter name
- Did: task name shortened so it fits the 190 px name box: Text["Big game: kill 15"]
- Result: spec.md updated; still plan only
- Evidence: user answer to the plan review (2026-12-16)
- Next: unchanged (see the previous entries)

## 2026-12-16 12:29 | BUILD | T1-T2 entry, deDE, test
- Did: entry `biggame15` (`from = Challenges.UNSCHEDULED`) at the end of WEEKLY in `Core/Data/Challenges.lua`; deDE in
  `Locales/deDE.lua`; test "big game counts dragonkin, elementals and giants only; 15 pay 50 AzeCoin and no book" in
  `tests/test_challenges.lua`; CHANGELOG (Unreleased), README challenge list, doc.md
- Result: suite green; no week changes (unscheduled)
- Evidence: `luajit tests/run.lua` -> 692 passed, 0 failed (baseline 691)
- Next: T3 rest (rotation lists, simulator shot) with 149 T12; T4 in game at the end of the chain

## 2026-12-16 12:53 | VERIFY | Deployed
- Did: `python tools/pipeline/deploy.py guildgames` (163, 164 and 165 together)
- Result: in the dev copy; `/reload` is enough (no TOC change)
- Evidence: "GuildGames-Dev: 121 files, 5 written, 0 removed"
- Next: in-game check at the end of the chain; rotation lists and simulator shot with 149 T12
