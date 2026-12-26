# B026 Quest screen in a dungeon shows a secret value error: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-25 08:24 | REPORT | Bug created
- Did: scaffolded `bugs/B026-quest-screen-in-a-dungeon-shows-a-secret-value-error/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-12-25 08:25 | FIX | A hidden quest giver GUID is skipped
- Did: `readable()` check in `questGiverUnit` (`Core/Game/Api.lua`), new `tests/test_quest_secrets.lua`, CHANGELOG line, bug.md
- Result: test failed before the guard, passes after; whole suite green (run in parallel parts); dev copy deployed
- Evidence: before `detail: the hidden GUID is not read: expected nil, got table`; after 0 failed in every part
- Next: the user opens a quest window in a dungeon on the dev copy with tracking on, then `/reload`; check the journal
