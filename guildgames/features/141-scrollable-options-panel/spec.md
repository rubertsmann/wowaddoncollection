# 141 Scrollable options panel: spec

- Status: verifying
- Created: 2026-12-16
- Target version: 1.14.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
The GuildGames options page scrolls, so every section (rope icon, pet view, challenges, duels and every later one) can
be reached at any UI scale.

## Requirements
- R1: The page content sits in a scroll frame with a scroll bar and mouse wheel; its height is computed from the
  sections (not a fixed number), so a new option never lands out of reach again.
- R2: Works in the Settings canvas (current client) and the older interface options; the content width follows the
  canvas width.
- R3: Sections stack from a pure table: `Options.SECTIONS = { { key, height, build } ... }`; each build gets its top y.
  A test checks: sections do not overlap, every control's rect lies inside its section.
- R4: The scroll position stays while the page is open; reopening starts at the top.

## Non-goals
- Reordering, regrouping or renaming the options. A search field.

## Design
- Today (READ-ONLY, `UI/AzeCaughtOptions.lua:320`): one plain frame, sections placed with hand-set y offsets
  (-72 ... -566 + the duel rows, about 680 px), registered with `Settings.RegisterCanvasLayoutCategory`; the canvas
  shows about 560 px, the rest is cut off.
- `UI/AzeCaughtOptions.lua` (changed): `frame` (registered canvas) -> `ScrollFrame` (`UIPanelScrollFrameTemplate`,
  pcall fallback to a plain ScrollFrame + `Options.WheelOffset` on the wheel) -> `content` (width
  `max(600, scroll width)` on OnSizeChanged, height from `Options.Layout()`); the rope icon part became
  `Options.BuildIcon`; `Options.SECTIONS` = icon 244, petView 236, challenges 70, duels 130 (+16 top = 696 px).
  OnShow scrolls to the top; OnRefresh keeps the place.
- Data/message shape change: none.

## Tasks
- [x] T1 (S): `Options.SECTIONS` + layout function, sections moved to it. Verify: tests/test_options_layout.lua.
- [x] T2 (M): scroll frame, wheel, width on size change. Verify: test_load smoke (build, scroll range > 0), in-game (open) at
  UI scale 1.0 and the smallest: every section reachable, screenshots in evidence/.
- [x] T3 (S): CHANGELOG. Verify: suite green.

## Review Focus
1. RF1: client without `UIPanelScrollFrameTemplate` -> plain scroll frame, wheel still works. Pinned by: T2
2. RF2: a section added later (140 duel combat, 142 pet view) -> height grows, the test catches an overlap. Pinned by: T1
3. RF3: canvas resized (Settings window size) -> content width follows, no cut buttons. Pinned by: T2

## Cross-cutting checklist
- [x] Protocol: unchanged.
- [x] Stored data: none.
- [x] Trust model: n/a.
- [x] Localization: no new text.
- [x] Load order: unchanged.
- [x] Packaging: unchanged.
- [x] UI layout: section layout test (R3).
- [x] 3D models: n/a.
- [x] Tests: tests/test_options_layout.lua.
- [x] Docs: CHANGELOG, doc.md.

## Decisions
- 2026-12-16: built before 140 and 142, which add options rows. (In fact 140 was built first; its third duel row
  is the duels section's last row here.)
- 2026-12-16: the section rects are not declared twice: the test loads the TOC with recording widgets and checks
  every TOPLEFT-placed control on the page against the section whose build made it (relatively anchored parts such as
  the stepper value and + button are not measured). Wrapped notes get a fixed height of 28 (two lines).
- 2026-12-16: the content is never narrower than 600 px; a wider canvas widens it (R2/RF3), the controls keep their
  places (no reflow).

## Open questions
- none
