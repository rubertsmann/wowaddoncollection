# 125 Player filter in the Recipes tab: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 23:37 | PLAN | Feature created
- Did: scaffolded `features/125-player-filter-in-the-recipes-tab/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 23:38 | PLAN | spec filled
- Did: spec.md: goal, R1-R10, design (Model players filter + RecipePlayerChoices, RecipeTable.FilterBarLayout, Window Players menu), T1-T6, RF1-RF5, checklist, decisions.
- Result: plan ready; user picked ProfessionShare, Recipes tab, filter by player.
- Evidence: features/125-player-filter-in-the-recipes-tab/spec.md
- Next: wait for the user's OK on the plan (and the open "Online now" question), then T1 tests first.

## 2026-12-11 23:57 | DECISION | build without "Online now"
- Did: user said "implement it" without answering the open question; recorded in spec.md Decisions.
- Result: Players menu lists stored members only.
- Evidence: user message "implement it"
- Next: T1-T3 tests first.

## 2026-12-11 23:57 | BUILD | T1-T3 model: players filter, Not learned scope, menu choices
- Did: tests/test_recipe_player_filter.lua (10 cases) first; Core/View/Model.lua: liveFilter moved above the recipe code, recipeScopeOwners (Mine only and/or live checked players), BuildRecipeRows and addNotLearnedRows use it, RecipeCategories passes players, new Model.RecipePlayerChoices.
- Result: one test assertion of mine was wrong (escaped "||c" still contains "|c"); fixed the test, not the code.
- Evidence: luajit tests/run.lua -> 626 passed, 0 failed (baseline 616)
- Next: T4 layout.

## 2026-12-11 23:57 | DEVIATION | filter bar room
- Did: the spec moved the recipe count to the hint line above the bar; that line's right end sits under the Options button, so it was dropped. A first one-row layout (widths 170/120/100/140/110 + count) passed the offline test, but the simulator showed the bar's right end shared with my profession buttons (up to 5, 24 px) and the "CLICK HERE ->" hint. Final: count in the Name header ("Name (n)", RecipeTable.NameHeader), profession dropdown shows the name only ("All professions"), widths 130/115/95/120/105; FilterBarLayout(tabWidth, iconCount) includes the buttons and the test checks 0-5 of them at 780 px in enUS/deDE (5.5 px/char estimate). Locales: "Players ({n})", "Name ({n})", "All professions" added; "Profession: {name}" removed (unused). spec.md updated (R10, Design, Decisions).
- Result: bar fits beside 5 buttons offline; simulator shows no overlap of the new controls.
- Evidence: luajit tests/run.lua -> 628 passed, 0 failed; tools/wow-sim.ps1 ... -> "0 Lua error(s) in ProfessionShare"; evidence/sim-players.png, evidence/sim-players-bar.png
- Next: docs.

## 2026-12-11 23:57 | NOTE | pre-existing overlap seen in the simulator
- Did: the pulsing "CLICK HERE ->" (all my professions at 0 recipes) overlaps the Show menu; it did before this feature too (Show ended at 606 px, the hint is ~130 px wide left of the buttons).
- Result: not fixed here; candidate bug, asked the user.
- Evidence: evidence/sim-players-bar.png
- Next: user decides whether to open it with bug-workflow.

## 2026-12-11 23:57 | DOC | doc.md, verify.md, README, CHANGELOG, docs/status.md, INDEX
- Did: T6; status verifying in spec.md and INDEX.md; CHANGELOG "Unreleased (2.9.0)".
- Result: offline rows pass; R1 menu, R6, R8, R9, R10 real fonts need the game.
- Evidence: verify.md
- Next: user runs the in-game checklist in verify.md (deploy, Players menu, min width in deDE) and reports; then done. Nothing committed yet.

## 2026-12-12 00:02 | NOTE | released in 2.9.0
- Did: feature commit cfcaa59; release 2.9.0 (TOC, Init fallbackVersion, CHANGELOG, RELEASE_NOTES, status.md).
- Result: user reviewed ("looks good") and asked for the release; the in-game checklist in verify.md was not reported, rows stay as they are.
- Evidence: luajit tests/run.lua -> 628 passed, 0 failed
- Next: user runs the in-game checklist in verify.md on 2.9.0; then status done.
