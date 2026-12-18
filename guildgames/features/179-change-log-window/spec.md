# 179 Change log window: spec

- Status: done
- Created: 2026-12-18
- Target version: 1.15.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A "?" button in the bottom row of the GuildGames window opens a change log window with every released version, as
ProfessionShare's change log does.

## Requirements
- R1: `Core/Data/ChangeLog.lua` holds one entry per `## x.y.z` heading of CHANGELOG.md, same order, newest first.
- R2: The newest entry is the TOC version; each entry's date is its CHANGELOG.md date.
- R3: Every entry has 1-5 English lines of at most 90 characters, no `|` escape codes.
- R4: A gold "?" button in the window's bottom row (left of the scale grip) toggles the change log window; hover
  shows "Change log" and the version.
- R5: The bottom row's controls (move, builds, creatures, bar, change log, grip) never overlap.
- R6: The window lists every version (header with date, then its lines), scrolls, opens at the newest, closes by
  Escape, its close button or a second click on "?".

## Non-goals
- No German translation of the history lines (same as ProfessionShare).
- No "new version" notice or unread badge.

## Design
- Files touched: `Core/Data/ChangeLog.lua` (new, pure data + `ChangeLog.Rows`), `UI/ChangeLogWindow.lua` (new),
  `UI/Window.lua` (bottom row layout gets `creatures` and `changelog` rects, `UI.LayoutRect`, the "?" button),
  `GuildGames.toc` / `GuildGames-Dev.toc`, `tests/run.lua` (PURE_FILES), `tests/test_change_log.lua` (new),
  `tests/test_load.lua` (layout numbers), `Locales/deDE.lua` ("Change log").
- Data shape change: none. Message shape change: none.

## Tasks
- [x] T1 (M): history data for all 46 versions + `ChangeLog.Rows`. Verify: tests/test_change_log.lua
- [x] T2 (S): window (dialog frame, scroll area, rows). Verify: in game
- [x] T3 (S): bottom row layout + "?" button. Verify: test_load layout test, in game
- [x] T4 (S): release skill names the GuildGames change log. Verify: read

## Review Focus
1. RF1: a release without its ChangeLog entry -> test_change_log fails. Pinned by: T1
2. RF2: the maintainer-only creature library button sat over the bar (40-54 vs bar from 40) -> now its own rect. Pinned by: T3
3. RF3: template scroll frame missing -> plain scroll frame with mouse wheel. Pinned by: T2 (read-only)

## Cross-cutting checklist
- [x] Protocol: unchanged, nothing sent.
- [x] Stored data: n/a, nothing saved.
- [x] Trust model: n/a, static text only.
- [x] Localization: title through `Text`; the history lines are English for every client (as ProfessionShare).
- [x] Load order: ChangeLog.lua after Challenges.lua (pure data), ChangeLogWindow.lua after Window.lua (used on click).
- [x] Packaging: both new files are under Core/ and UI/, shipped by the existing rules.
- [x] UI layout: bottom row rects from `UI.Layout`, overlap test in tests/test_load.lua; "?" is a glyph with tooltip.
- [x] 3D models: n/a.
- [x] Tests: tests/test_change_log.lua (order, TOC version, dates, line length, rows).
- [x] Docs: README, CHANGELOG, doc.md; release skill step 3.

## Decisions
- 2026-12-18: the button is a "?" in the bottom row (user).
- 2026-12-18: history condensed from RELEASE_NOTES.md (player text) and CHANGELOG.md (0.1.0-0.3.0 have no notes).
- 2026-12-18: the window opens left of the main window, so it never covers the leaderboard sidebar on the right.

## Open questions
- none
