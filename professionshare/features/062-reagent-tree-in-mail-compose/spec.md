# 062 Reagent tree in mail compose: spec

- Status: verifying
- Created: 2026-11-30
- Target version: next minor
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
In the mail compose window, a reagent the requester does not have can be broken down into its own reagents (Bolt ->
Cloth), one level per click, as deep as known recipes go, indented under the line it comes from.

## Requirements
- R1: A line in "Mats" whose item some known recipe makes has an expand button ("+"). Items no known recipe makes have
  none (raw material, or nobody in the guild scanned the recipe).
- R2: A click on "+" shows the item's reagents as indented child lines under it, each again with "+" while a recipe for
  it is known. "-" folds the level away again (children and their selection are removed).
- R3: A child's need covers what the parent is missing: `(parent need - parent have) * reagent count` (one item per
  craft); when the parent is fully in the bags, the children cover the parent's full need.
- R4: Child lines behave like reagent lines: click moves them into / out of "Items to send"; when expanded in a reagent
  mail, children with something in the bags go into "Items to send" by themselves.
- R5: (dropped 2026-11-30, the indented view shows it) Hover on any Mats line (top level or child) shows the item tooltip plus the path to the order's crafted item:
  `Iron Ore -> Iron Bar -> Some Part -> Crafted Item`, each step with the recipe name.
- R6: The mail never carries more of an item than the bags hold, also when the same item appears on several lines
  (e.g. Cloth under two different bolts, or as a direct reagent and as a child).
- R7: Recipe source: the guild catalog (`Store.db.catalog`, every recipe scanned by any member). When several recipes
  make an item: the one the order's crafter knows, else the lowest recipe id.
- R8: Recursion is safe: a loop (A makes B, B makes A) or a depth past 6 shows no further "+".

## Non-goals
- Sending gold, COD.
- A note to the crafter that cloth instead of bolts was sent (possible follow-up: line in the mail body).
- Reagent slot alternatives (the catalog keeps only the first item of a slot).
- Multi-yield recipes counted right (needs the yield, see Open questions V1). Until then one item per craft, stated in
  doc.md Limits.
- Expansion state kept across windows / reloads.

## Design
- Files touched:
  - `Core/View/Model.lua` (changed): `Model.RecipeForItem(store, itemID, preferredCrafter)` (reverse lookup over the
    catalog, cached per call), `ComposeEntries` gains tree entries: key `mats:<id>>...>` path (e.g.
    `mats:4339>4338`), fields `depth`, `parentKey`, `path` (item ids from the line up to the crafted item),
    `recipes` (recipe id per step), `expandable`. New `Model.ComposeExpand(store, job, entries, selection, key, mailableCounts)`
    and `Model.ComposeCollapse(entries, selection, key)`. `ComposeView` keeps the tree order (child right after its parent)
    and caps `items[itemID]` by the bags across lines (R6).
  - `UI/MailCompose.lua` (changed): "+"/"-" button at the left of a Mats line, indent per depth.
  - `Locales/deDE.lua` (changed): new strings.
  - `tests/test_mail_compose.lua` (changed): tree cases.
- Data shape change: none (expansion lives in the open window only).
- Message shape change: none.
- Pure logic lives in: `Core/View/Model.lua`; WoW calls only in `Core/Game/Api.lua` (none new).

## Tasks
- [x] T1 (S): `Model.RecipeForItem` reverse lookup with crafter preference. Verify: test "reagent tree: the crafter's
  recipe wins, else the lowest id; an item nobody makes has none".
- [x] T2 (M): tree entries, `ComposeExpand` / `ComposeCollapse`, needs (R3), auto-selection (R4), loop and depth guard
  (R8). Verify: tests "expand shows the reagents with the missing amount", "collapse drops children and their
  selection", "a loop stops expanding".
- [x] T3 (S): `ComposeView` order and bag cap across lines (R6). Verify: test "the same item on two lines never exceeds
  the bags".
- [x] T4 (S): `Model.ComposePath` text (R5; removed again with R5). Verify: test "path reads from the line up to the crafted item".
- [x] T5 (M): UI: expand button, indent, tooltip path; deDE strings. Verify: emulator scene (shirt -> bolt -> cloth),
  screenshot, 0 Lua errors.
- [x] T6 (S): docs (doc.md, README, CHANGELOG, status). Verify: read.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: same item under two parents + bags hold less than both need -> mail total capped by bags. Pinned by: T3
2. RF2: recipe loop / self-referencing catalog entry from a peer -> no endless expansion, no error. Pinned by: T2
3. RF3: parent fully in the bags -> children still expandable, need = full parent need, not 0. Pinned by: T2
4. RF4: collapsing a level whose children are in "Items to send" -> they leave the mail, the button label updates. Pinned by: T2
5. RF5: catalog entry with a reagent count of 0 or missing reagents -> no "+" / no zero lines. Pinned by: T1/T2

## Cross-cutting checklist (answer every line; "n/a" with a reason is fine)
- [x] Protocol: unchanged, nothing new is sent.
- [x] Stored data: unchanged, expansion is window state only.
- [x] Trust model: catalog entries are already sanitized on receipt; item and recipe names escaped before display (as now).
- [x] Localization: new UI strings through `addon.Text`, deDE added; nothing stored.
- [x] Load order: no new file.
- [x] Packaging: no new file.
- [x] Tests: tree cases in `tests/test_mail_compose.lua` (loop, zero count, shared item, collapse with selection).
- [x] Docs: README, CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-11-30: Mats lines get a button that shows the reagents one level deeper, clickable while there is a deeper
  layer; hovering an item shows its path (Iron Ore -> Iron Bar -> some item -> craftable). (user)
- 2026-11-30: Children are shown under the parent (parent stays, so "2 Bolts + 15 Cloth for the 3 missing" works); the
  children cover the parent's missing amount. (claude, R3)
- 2026-11-30: Recipe source is the guild catalog; crafter's own recipe preferred. (claude, R7)
- 2026-11-30: the path tooltip is dropped: the indented lines show the same chain. (user)

## Open questions
- V1: does `C_TradeSkillUI.GetRecipeSchematic` give the yield (`quantityMin`/`quantityMax`) on Forever? If yes, a
  follow-up stores it in the catalog (schema/protocol decision) and R3 divides by it. (needs: game)
