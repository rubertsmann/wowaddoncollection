# B007 Settings page opens with empty values: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-11-29 13:43 | REPORT | Bug created
- Did: scaffolded `bugs/B007-settings-page-opens-with-empty-values/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-11-29 13:48 | ROOTCAUSE | page never hidden, so OnShow does not fire on first open
- Did: read `UI/AzeCaughtOptions.lua` (Build, Refresh, Change); the only refresh on open is the OnShow script
- Result: the frame starts shown (CreateFrame without Hide); being parented and shown by the options window does not change its visibility, so no OnShow and no Refresh; any button calls Refresh, which fills everything (matches the report)
- Evidence: code read; offline: Build also stopped at line 99 in the stub (`attempt to index a function value`), so tests never reached OnShow/registration
- Next: regression test, fix

## 2026-11-29 13:48 | FIX | hide the new page, add OnRefresh, guard the slider label clearing
- Did: `UI/AzeCaughtOptions.lua` (frame:Hide(), frame.OnRefresh/refresh, type check on slider parts); `tests/test_load.lua` options part; CHANGELOG Unreleased line
- Result: FAIL before, pass after
- Evidence: before `tests/test_load.lua:400: the options page was built to the end and has an OnRefresh hook` / `280 passed, 1 failed`; after `281 passed, 0 failed`
- Next: in-game check by the user: /reload, open the AZEcaught options page first; values must show at once

## 2026-11-29 14:03 | CLOSED | confirmed in game, ships in 0.18.1
- Did: the user ran the in-game check (options page opened first after /reload)
- Result: values show at once; status fixed, Fixed in 0.18.1
- Evidence: the user: "seems to work"
- Next: none
