# 144 Ability view without the spellbooks header: spec

- Status: verifying
- Created: 2026-12-16
- Target version: 1.14.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
The ability view no longer shows the "Your spellbooks (n)" / "Deine Zauberbücher (n)" text next to its tabs.

## Requirements
- R1: The `booksHeader` text and its layout rect are gone (`UI/AbilitiesView.lua:111`, `:610`, `:1015`).
- R2: The book count stays available without text: the Spellbooks tab's tooltip says "Your spellbooks: n".
- R3: The empty-list note ("No spellbooks yet. Weekly tasks pay them.") is unchanged.
- R4: The unused locale keys `"Your spellbooks ({n})"` are removed from every locale file (the locale test finds no
  orphan keys).

## Non-goals
- Other texts of the ability view; the tab labels.

## Design
- `UI/AbilitiesView.lua` (changed): drop the rect, the widget and its fill; tab tooltip line.
- `Locales/deDE.lua` (changed): the key becomes "Your spellbooks: {n}" for the tooltip (enUS needs no entry: the key
  is the English text).
- `tests/test_load.lua` (changed): no `booksHeader` rect in any layout case; the smoke test reads the tab tooltip.
- Data/message shape change: none.

## Tasks
- [x] T1 (S): remove header + rect, tooltip count, locales. Verify: layout test of the ability view (no `booksHeader`
  rect), test_load smoke, in-game screenshot of both tabs.
- [x] T2 (S): CHANGELOG. Verify: suite green.

## Review Focus
1. RF1: code still calling `widgets.booksHeader` (refresh paths) -> nil error. Pinned by: T1 (grep + smoke).
2. RF2: a locale file keeps the dead key -> locale test. Pinned by: T1

## Cross-cutting checklist
- [x] Protocol: unchanged.
- [x] Stored data: none.
- [x] Trust model: n/a.
- [x] Localization: one key removed, one tooltip key added, EN/DE.
- [x] Load order: unchanged.
- [x] Packaging: unchanged.
- [x] UI layout: one rect less; the layout test still passes for both tabs.
- [x] 3D models: n/a.
- [x] Tests: existing ability view layout test updated.
- [x] Docs: CHANGELOG, doc.md.

## Decisions
- 2026-12-16: the count moves to the tab tooltip (icons first, text in tooltips).
- 2026-12-17: the tooltip is a single white line on the Books tab; the Items tab keeps no tooltip (nothing to count).

## Open questions
- none
