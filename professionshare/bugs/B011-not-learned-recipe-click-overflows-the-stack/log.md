# B011 Not learned recipe click overflows the stack: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-03 21:50 | REPORT | Bug created
- Did: scaffolded `bugs/B011-not-learned-recipe-click-overflows-the-stack/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-12-03 21:51 | FIX | detail panel uses the index; spell load requested once
- Did: report filled from the user's error; root cause UI/Window.lua:463 (catalog-only "makes no item" check) plus
  Core/Game/Api.lua SpellDescription re-requesting a load the client answers inside the call. Window reads
  Model.RecipeDetails; SpellDescription requests each spell once per session. Regression check in tests/test_load.lua.
- Result: fixed offline
- Evidence: without the guard "495 passed, 1 failed" (expected 1, got 51); with it "496 passed, 0 failed"
- Next: the user /reloads and clicks not learned rows (an item recipe and an enchant); then status fixed with feature 069.

## 2026-12-03 21:58 | CLOSED | confirmed in game
- Did: the user clicked not learned rows after /reload.
- Result: "displayed correctly no errors shown"; status fixed (ships with feature 069, unreleased).
- Evidence: user report in the session
- Next: none
