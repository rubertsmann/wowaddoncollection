# 147 Challenge task text fits its row: spec

- Status: verifying
- Created: 2026-12-16
- Target version: 1.14.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
In the Challenges view no text runs into a progress bar or into another text: every text keeps to its own box, in
English and German.

## Requirements
- R1: Task rows: the name is one line in its box (`Widgets.FitText`: shrinks to 0.8, then "..."), never wrapping into
  the progress bar; the full name and description are in the row's tooltip.
- R2: The reward text, the progress text inside the bar, the check icon, the circle Start and the book icon each have
  their own rect; none overlaps another or the bar.
- R3: The active card: name, description (at most 2 lines, then "..."), status line, Start button and rewards keep to
  their rects; the status line does not run under the Start button.
- R4: The layout comes from a pure `ChallengesView.Layout(options)` (rects), and the overlap test covers: longest
  deDE task name, every reward kind (coins, book), circle row, every status text of the active card.

## Non-goals
- Changing task names (they stay as written); new challenge content.

## Design
- Today (READ-ONLY, `UI/ChallengesView.lua:49-75`): name `SetWidth(190)` without word-wrap off, so a long German name
  wraps to a second line over the bar at the row bottom; positions are hand-set `SetPoint`s (against ui-rules 1).
- `UI/ChallengesView.lua` (changed): `ChallengesView.Layout`, widgets placed from rects, `FitText` for every text.
- `tests/test_load.lua` or `tests/test_challenges_layout.lua` (new): overlap test per ui-rules.
- Data/message shape change: none.

## Tasks
- [x] T1 (M): `ChallengesView.Layout` + overlap test (fails first on today's rects). Verify: test output.
- [x] T2 (M): place widgets from the rects, FitText, tooltips with the full text. Verify: test green, in-game
  screenshots EN/DE in evidence/ (open, at the end of the chain).
- [x] T3 (S): CHANGELOG. Verify: suite green.

## Review Focus
1. RF1: the longest German task name at the smallest UI scale -> one line, "...", tooltip full. Pinned by: T1, T2
2. RF2: a 2-digit/large progress text ("123,456 / 500,000") fits the bar. Pinned by: T1
3. RF3: the circle row with Start + book icon + reward at once. Pinned by: T1

## Cross-cutting checklist
- [x] Protocol: unchanged.
- [x] Stored data: none.
- [x] Trust model: n/a.
- [x] Localization: no new text; the deDE strings are the test case (in game).
- [x] Load order: unchanged.
- [x] Packaging: unchanged.
- [x] UI layout: pure layout + overlap test (R4).
- [x] 3D models: n/a.
- [x] Tests: challenges layout test (test_challenges_ui).
- [x] Docs: CHANGELOG, doc.md.

## Decisions
- 2026-12-16: shrink to 0.8 then "..." (`Widgets.FitText`, the existing helper), full text in the tooltip.

- 2026-12-16: fixed slots per row: name | reward on top; bar (170 px, was 200) | check | book | circle Start
  below, so a row with every part at once has room; the card description keeps 2 lines (`SetMaxLines`), every other
  text one line through FitText.
- 2026-12-16: the overlap test checks the rects; the text cases (longest deDE name, every status text) fit at run time
  through FitText, so their look is an in-game check.

## Open questions
- none
