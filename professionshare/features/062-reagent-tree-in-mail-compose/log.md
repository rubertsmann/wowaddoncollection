# 062 Reagent tree in mail compose: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-11-30 13:05 | PLAN | Feature created
- Did: scaffolded `features/062-reagent-tree-in-mail-compose/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-11-30 13:06 | PLAN | Spec written
- Did: filled spec.md: R1-R8 (expand button per Mats line, children under the parent covering its missing amount, hover path to the crafted item, bag cap across lines, guild catalog as recipe source, loop/depth guard), T1-T6, RF1-RF5
- Result: plan ready; no protocol or schema change
- Evidence: features/062-reagent-tree-in-mail-compose/spec.md
- Next: user confirms the plan; then T1 (Model.RecipeForItem, tests first). V1 (yield) needs the game.

## 2026-11-30 13:19 | BUILD | T1-T6 reagent tree built
- Did: Core/View/Model.lua (RecipeForItem, ComposeExpand(store, job, entries, selection, key, mailableCounts), ComposeCollapse, ComposePath, bag cap in ComposeView), UI/MailCompose.lua (+/- toggle, indent, "Used for" tooltip, ToggleTree, width 360), Locales/deDE.lua (4 strings), tests/test_mail_compose.lua (7 tree cases), README, CHANGELOG Unreleased, docs/status.md, doc.md, verify.md
- Result: suite green; emulator shows Steel Bar -> Iron Bar + Coal -> Iron Ore with the path tooltip
- Evidence: luajit tests/run.lua -> 452 passed, 0 failed; wow-ui-sim 0 Lua errors; evidence/sim-reagent-tree.png
- Next: user reviews in the emulator; in-game checklist in verify.md (V1 yield dump)

## 2026-11-30 14:31 | DEVIATION | path tooltip as a vertical tree
- Did: Model.ComposePath replaced by Model.ComposePathTree (nodes from the crafted item down to the hovered item, depth, recipe name only when it differs from the item name); UI/MailCompose.lua draws one tooltip line per level (indent, elbow arrow, item icon, name, grey recipe; the hovered item green); deDE "Recipes: {list}" removed; test updated; doc.md and CHANGELOG
- Result: suite green; emulator shows the tree (Corruption > Rugged > Thick > Heavy > Medium > Light (Leichtes Leder) > Ruined Leather Scraps); inline icons/arrow and colours are not drawn by the simulator
- Evidence: luajit tests/run.lua -> 453 passed, 0 failed; wow-ui-sim 0 Lua errors
- Next: in game: icons and elbow arrow in the tooltip (verify.md R5)

## 2026-11-30 14:39 | DECISION | path tooltip dropped
- Did: removed Model.ComposePathTree, the entries' recipes field, the tooltip tree in UI/MailCompose.lua, deDE "Used for:", its test; R5 marked dropped in spec/verify; doc, README, CHANGELOG without the hover
- Result: hover shows the normal item tooltip and the click hint; suite green
- Evidence: luajit tests/run.lua -> 452 passed, 0 failed
- Next: in-game checklist in verify.md
