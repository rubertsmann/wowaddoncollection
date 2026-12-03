# 070 Recipe sources in the detail panel and drop sources: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-03 23:42 | PLAN | Feature created
- Did: scaffolded `features/070-recipe-sources-in-the-detail-panel-and-drop-sources/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-03 23:43 | PLAN | spec written
- Did: spec.md: sources subsection for every selected recipe, drop facts in a new record field `d` (creature, object, fishing), protocol 3.2 additive
- Result: plan ready; no code yet
- Evidence: Discovery.Sanitize (2.1.0) rebuilds name/rev/f/p only, so `d` is dropped by old peers; a new kind in `f` would reject the whole record
- Next: user confirms scope, then T1 (Discovery drop facts, tests first)

## 2026-12-04 00:05 | BUILD | T1-T7 drops, sources section, dataset tool, docs
- Did: Core/Data/Discovery.lua (`d` drops: keys, Sanitize, RecordDrops, Sources, History, Prune), Core/Game/Api.lua (LootRecipeItems), Core/Game/DiscoveryReaders.lua (LOOT_OPENED), Core/View/Model.lua (drop texts, FitLines), UI/Window.lua (Learn it from section for every recipe), tools/recipe-dataset.lua, Locales/deDE.lua, protocol 3.2; tests/test_recipe_drop_sources.lua, test_load, test_recipe_dataset
- Result: offline suite green; a stale path in a Discovery.lua comment (comment audit failure on HEAD) fixed on the way
- Evidence: `luajit tests/run.lua` -> "503 passed, 0 failed"
- Next: release 2.2.0

## 2026-12-04 00:05 | DECISION | released before the in-game check
- Did: the user asked to release it ("release the other thing and cleanup release and commit push"); in-game rows stay open in verify.md
- Result: status verifying
- Evidence: verify.md Accepted gaps
- Next: in game: select a learned recipe (Erlernbar bei), loot a recipe item from a targeted mob, check Gefundene Rezepte
