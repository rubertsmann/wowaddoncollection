# B025 Trainer window filter call fails with missing on off parameter: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-25 08:11 | REPORT | Bug created
- Did: scaffolded `bugs/B025-trainer-window-filter-call-fails-with-missing-on-off-parameter/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-12-25 08:12 | ROOTCAUSE | The filter call gets numbers, the client wants a boolean
- Did: read the live journal, traced the call to `Api.ReadTrainerRecipes`, made the test stub accept only booleans
- Result: reproduced offline
- Evidence: `FAIL tests/test_load.lua :: load: all TOC files run in order for both identities without errors`
- Next: pass true / false

## 2026-12-25 08:12 | FIX | true / false instead of 1 / 0
- Did: `Core/Game/Api.lua`, CHANGELOG line, `docs/api-findings.md`
- Result: suite green, dev copy deployed
- Evidence: `770 passed, 0 failed`
- Next: the user opens a trainer with a filter off on the dev copy, then `/reload`; check the journal
