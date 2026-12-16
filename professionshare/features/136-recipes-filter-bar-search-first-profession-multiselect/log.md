# 136 Recipes filter bar: search first, profession multiselect: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 08:44 | PLAN | Feature created
- Did: scaffolded `features/136-recipes-filter-bar-search-first-profession-multiselect/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 08:52 | PLAN | spec written (split 133-137 from one UI request)
- Did: filled spec.md (goal, requirements, design, tasks, review focus, checklist); one user request split into
  133 side flaps, 134 change log, 135 profession buttons footer, 136 filter bar, 137 request icon
- Result: status planned; build order 133 -> 134 -> 135 -> 136 -> 137, stop after each for the user's QA run
- Evidence: spec.md
- Next: wait for the user's go / answers to the open questions in spec.md, then T1

## 2026-12-16 09:20 | BUILD | T1 Model professions set
- Did: `Core/View/Model.lua` `RecipeFilterState.professions` replaces `profession` (BuildRecipeRows, not-learned rows,
  RecipeCategories, RecipePlayerChoices); `Model.LiveProfessions`, `Model.ProfessionFilterLabel`; deDE
  "Professions ({n})"; new `tests/test_profession_multiselect.lua` (5 tests); 6 test callers moved to the set
- Result: none/one/two professions, shared category, gone profession, German+English peers all covered
- Evidence: `luajit tests/run.lua` -> 661 passed, 0 failed
- Next: T2

## 2026-12-16 09:20 | DEVIATION | R1 hint in the box, R4 no profession titles
- Did: search hint is the placeholder + tooltip (above the leftmost box it would touch "Recipe drops"); category menu
  keeps one entry per category under the item-group titles (RF1 decision); spec.md R1/R4/R5/R6, Design, Decisions updated
- Result: spec describes what is built
- Evidence: spec.md Decisions
- Next: T2

## 2026-12-16 09:20 | BUILD | T2 filter bar order, T3 window
- Did: `RecipeTable.FILTER_BAR` search 245 first, then profession, category, players, show (722 of 756 px);
  `tests/test_recipe_table.lua` checks order and that the placeholder and "Professions (11)" fit in enUS/deDE;
  `UI/Window.lua` windowState.professions, checkbox profession menu with "Show all", categories pruned on change,
  label from the Model, cycle fallback, search box first with placeholder/tooltip, Show anchored after Players
- Result: green after guarding `searchBox.Instructions` (the load test's stub frame returns functions)
- Evidence: `luajit tests/run.lua` -> 661 passed, 0 failed; deploy: "ProfessionShare-Dev: 94 files, 4 written, 0 removed"
  (no TOC change: /reload is enough)
- Next: T4 docs

## 2026-12-16 09:20 | VERIFY | offline rows set, in-game open
- Did: verify.md rows R1-R6, RF1-RF4; doc.md; README, CHANGELOG, docs/status.md, INDEX status verifying
- Result: OFFLINE where the Model/layout covers it, the menu behaviour NOT-VERIFIED until the in-game run
- Evidence: verify.md
- Next: user runs the verify.md in-game checklist (and 133-135's); then build 137 (request icon in the recipe detail panel)

## 2026-12-16 09:31 | DEVIATION | search placeholder reads "fulltext search"
- Did: user asked for the search box text "fulltext search"; `UI/Window.lua` placeholder uses the new key
  `Text["fulltext search"]` (deDE "Volltextsuche"); the tooltip keeps "search name, reagent, slot or effect";
  `tests/test_recipe_table.lua` fit check and the RecipeTable.lua comment follow; doc.md and verify.md step 1 updated
- Result: suite green; deployed
- Evidence: `luajit tests/run.lua` -> 661 passed, 0 failed; deploy -> "ProfessionShare-Dev: 94 files, 4 written, 0 removed"
- Next: user runs the verify.md in-game checklist (and 133-135's and 137's)

## 2026-12-16 09:33 | DONE | User sign-off, released in 2.11.0
- Did: status done in spec.md and INDEX.md; sign-off note in verify.md
- Result: the user confirmed 133-137 in game ("looks good and better") and asked for the release
- Evidence: user message 2026-12-16; release commit and tag professionshare/v2.11.0
- Next: none; follow-ups go in a new feature or bug
