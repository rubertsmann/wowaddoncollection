# 199 First steps tour with the helper arrow: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-26 12:51 | PLAN | Feature created
- Did: scaffolded `features/199-first-steps-tour-with-the-helper-arrow/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-26 13:03 | BUILD | Tour, arrow labels, options button, tests, docs
- Did: `Core/View/Tour.lua`, `UI/HelperArrow.lua`, `UI/TourArrow.lua`; labels in `UI/AzeCaughtPanel.lua` and `Core/Game/Catcher.lua`; "Show the tour" in `UI/AzeCaughtOptions.lua`; German; `tests/test_tour.lua` and a load test; spec, verify, doc, README, CHANGELOG
- Result: offline tests of this feature pass; the load test found the care tip looking for the wrong ring key (fixed)
- Evidence: `GG_TEST=test_tour` -> 6 passed, 0 failed; `GG_TEST=test_load` -> 36 passed, 1 failed (the generated Dev TOC is stale until the deploy)
- Next: full suite and deploy, then the in-game checklist in verify.md (user)

## 2026-12-26 13:37 | TEST | Self tests for one player, full suite, deploy
- Did: `UI/SelfTest.lua` (dev build only) with `/ggd testoutside`, `testinvite`, `testtour`, `testall`, `testclean`; a load test for them; README and the checklist in verify.md
- Result: green offline and deployed; the commands have not run in the game yet
- Evidence: `luajit tests/run.lua` -> 924 passed, 0 failed; `GuildGames-Dev: 134 files, 4 written, 0 removed`
- Next: user restarts the game and runs `/ggd testall`, then `/reload`; read the "selftest" journal lines. The look of arrow and notes stays open

## 2026-12-26 14:11 | TEST | First in-game run skipped the tour
- Did: `/ggd testall` left its own invite open (wrong name of the invented player, see 198), so the tour test waited; it now closes the invite first and says what it waits for
- Result: tour not yet looked at in the game
- Evidence: journal 13:59:02 "SKIP tour"; whole suite 924 passed, 0 failed
- Next: user repeats `/ggd testall` on the new build; the look of arrow and notes stays open

## 2026-12-26 14:16 | TEST | Tour walked through in the game; note texts were cut
- Did: read the journal (22 of 22 steps point at the right place). User: the hints end in "...". `UI/TourArrow.lua`: the text's height is freed before the next text is measured; before, a short note's height stayed and cut every longer text after it. The load test measures text as the client does; `/ggd testtour` also checks for cut texts
- Result: fixed offline, to be looked at in the game
- Evidence: `GG_TEST=test_load` 37 passed, 1 failed ("the note cuts the text of caught") -> 38 passed, 0 failed
- Next: whole suite, deploy; user: `/reload`, `/gg tour`, English and German

## 2026-12-26 14:23 | VERIFY | The tour works in the game
- Did: deployed the fix at 14:22; the user went through the tour
- Result: "tour works as expected"
- Evidence: user message; tests outside Survivor: 799 passed, 0 failed
- Next: the open lines of the checklist (resize, combat, one-time tips, new account), or the user accepts them as open
