# 148 Guild companions page text fits: spec

- Status: verifying
- Created: 2026-12-16
- Target version: 1.14.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
The Arena's Guild page (every member's companion) shows no overlapping text: each text keeps to its box, shrinks or
ends in "...", and the full text is in the tooltip.

## Requirements
- R1: List rows: rank, owner and TLevel/hearts have their own rects; the owner name uses `FitText` (0.8, then "...").
- R2: TLevel and hearts become icons with numbers (the badges' TLevel icon and the heart icon) instead of
  "TLevel 23 (+4)" text, so the column has a fixed width in every language.
- R3: The winner line above the list, the preview name above the model and the eight stat badges keep to their rects
  (one line, FitText), next to the model without touching it.
- R4: Pure `Panel.GuildLayout()` rects + overlap test with the longest cases: 12-letter owner, 3-digit TLevel,
  +99 hearts, long German companion names, the German "TLevel"/badge labels.
- R5: Tooltips: row hover keeps the info panel; truncated texts are complete there.

## Non-goals
- Changing what the guild page lists or how it ranks. The collection and companion pages (their own layouts).

## Design
- Today (READ-ONLY, `UI/AzeCaughtPanel.lua:1391-1440`): owner box 76 px at x 22, level box 88 px right-aligned in a
  190 px row; "TLevel 123 (+45)" is wider than 88 px and runs into the owner; no word-wrap off, hand-set `SetPoint`s.
- `UI/AzeCaughtPanel.lua` (changed): `Panel.GuildLayout`, rows and preview placed from rects, icons for TLevel/hearts.
- Tests: guild page layout in the existing panel layout test (or tests/test_guild_layout.lua).
- Data/message shape change: none.

## Tasks
- [x] T1 (M): `Panel.GuildLayout` + overlap test with the long cases (fails first). Verify: test output.
- [x] T2 (M): rows with icons + FitText; preview name, winner line, badges from rects. Verify: test green, in-game
  screenshots EN/DE in evidence/.
- [x] T3 (S): CHANGELOG. Verify: suite green.

## Review Focus
1. RF1: an owner with realm suffix on a cross-realm guild -> realm stripped (as today), FitText on the rest. Pinned by: T2
2. RF2: negative hearts (neglect) "-12" -> fits the hearts column. Pinned by: T1
3. RF3: the selected-row highlight and "mine" tint still cover the whole row. Pinned by: T2

## Cross-cutting checklist
- [x] Protocol: unchanged.
- [x] Stored data: none.
- [x] Trust model: peer names and companion names escaped before display (as today, `Utility.Escape`).
- [x] Localization: TLevel/hearts move to icon tooltips; EN/DE.
- [x] Load order: unchanged.
- [x] Packaging: unchanged.
- [x] UI layout: pure layout + overlap test (R4).
- [x] 3D models: preview stays the existing `ModelView` "portrait" view; only its anchor rect is from the layout.
- [x] Tests: guild layout test (test_load) and compact counts (test_azecaught).
- [x] Docs: CHANGELOG, doc.md.

## Decisions
- 2026-12-16: "scale text or ellipsis": both, via `Widgets.FitText` (shrink to 0.8, then "..."); numbers become icons.

- 2026-12-16: numbers in the row use `Model.CompactCount` ("12", "-12", "1.2k", "1M"): hearts go up to a million,
  so a fixed column needs a short form. The winner line spans the page width above list and preview.
- 2026-12-16: the overlap test checks the rects; the long text cases fit at run time through FitText, so their look is
  an in-game check.

## Open questions
- none
