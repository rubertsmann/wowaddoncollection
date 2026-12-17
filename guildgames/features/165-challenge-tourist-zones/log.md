# 165 Challenge tourist zones: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:37 | PLAN | Feature created
- Did: scaffolded `features/165-challenge-tourist-zones/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:40 | PLAN | Spec written
- Did: split out of 149 (C4); spec.md with the entry, requirements, design, tasks and review focus; verify.md rows
- Result: plan only, no code
- Evidence: spec.md
- Next: 149 T1 (start week on pool entries), then T1

## 2026-12-16 11:55 | DEVIATION | Review: zone source
- Did: the zone key is `Api.PlayerMapID()`; the planned `map` from `Api.PlayerPosition` is the continent id (UnitPosition 4th value), which would have made all of Kalimdor one zone; added RF4 for micro maps
- Result: spec.md corrected; still plan only
- Evidence: plan review of 149 and 162-172 (2026-12-16)
- Next: unchanged (see the previous entry)

## 2026-12-16 12:10 | DECISION | Shorter name
- Did: task name shortened so it fits the 190 px name box: 
- Result: spec.md updated; still plan only
- Evidence: user answer to the plan review (2026-12-16)
- Next: unchanged (see the previous entries)

## 2026-12-16 12:52 | BUILD | T1-T2 zones metric, zone yards, sampler feed, entry
- Did: metric `zones`, week field `zoneYards` (repair, sanitize, dev reset), `scopeStep`/`nextValue`, entry `zones6`
  (`from = Challenges.UNSCHEDULED`) in `Core/Data/Challenges.lua`; `Tracker.Sample` notes `zones` with
  `Api.PlayerMapID()` (`Core/Game/ChallengeTracker.lua`); deDE; tests in `tests/test_challenges.lua` (2) and
  `tests/test_challenge_tracker.lua` (1); CHANGELOG, README, doc.md
- Result: suite green; no week changes (unscheduled)
- Evidence: `luajit tests/run.lua` -> 697 passed, 0 failed (baseline 694)
- Next: deploy; T3 rest (rotation lists, simulator shot) with 149 T12; T4 in game at the end of the chain (RF4 micro maps)

## 2026-12-16 12:53 | VERIFY | Deployed
- Did: `python tools/pipeline/deploy.py guildgames` (163, 164 and 165 together)
- Result: in the dev copy; `/reload` is enough (no TOC change)
- Evidence: "GuildGames-Dev: 121 files, 5 written, 0 removed"
- Next: T4 in game at the end of the chain
