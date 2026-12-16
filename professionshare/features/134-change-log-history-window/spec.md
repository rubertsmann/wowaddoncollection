# 134 Change log history window: spec

- Status: done
- Created: 2026-12-16
- Target version: 2.11.0 (UI + static data)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
An icon flap next to the Options gear opens a scrollable window with the whole version history of ProfessionShare,
each version as a few short bullet points.

## Requirements
- R1: A change log flap (book/scroll icon) sits directly below the Options gear in the side flap column (slot reserved
  by 133); tooltip "Change log" + the current version.
- R2: Clicking it opens (toggles) a change log window: one scrollable list, newest version first; each version is a
  header row (version + date) followed by its bullet rows.
- R3: Every version in `CHANGELOG.md` (currently 50, 2.10.0 back to the first) has an entry; each entry has 1-5
  bullets, each bullet one short line (target <= 90 characters, no protocol/schema/feature-id noise unless the player
  needs it).
- R4: Long bullets never overflow: fixed row width, word-wrapped to at most 2 lines, row height from the wrapped text
  so nothing overlaps; mouse wheel + scroll bar; the list starts at the top on every open.
- R5: The window closes with Escape (UISpecialFrames) and its close button, sits above the main window, and is
  movable; it does not overlap the main window's flaps on open (anchored beside the main window, clamped to screen).
- R6: A guard test fails when `CHANGELOG.md` has a `## x.y.z` version without an entry in the data file, or the data
  file's newest version differs from the TOC `## Version:` at release time; the `release` skill writes the short
  entry with every release.

## Non-goals
- No "what's new" popup on login (can follow later), no filtering/search in the list.
- No change to `CHANGELOG.md` itself (it stays the long, developer-facing log).

## Design
- Files touched:
  - `Core/Data/ChangeLog.lua` (new, pure data): `addon.ChangeLog.ENTRIES = { { version = "2.10.0", date = "2026-12-15",
    lines = { "...", ... } }, ... }` newest first, hand-condensed from `CHANGELOG.md`.
  - `ChangeLog.Rows(entries)` in the same pure file: flat row list `{ kind = "version"|"line", text, date? }` for the
    scroll list (`addon.ChangeLog.ENTRIES` is the data).
  - `UI/ChangeLogWindow.lua` (new): window built on first open (`Widgets.CreateDialogFrame`, its X is the close
    button), `MailPanel.CreateScrollArea` with one row per change log row, stacked by `GetStringHeight` (max 2 lines);
    the book flap (`INV_Misc_Book_09`) stays checked while the window is open.
  - `UI/Window.lua` (changed): the change log flap in the side column (133 helper).
  - Both TOCs: `Core/Data/ChangeLog.lua` after `Core/Data/Discovery.lua`, `UI/ChangeLogWindow.lua` after
    `UI/SideTabs.lua` (before `UI/Window.lua`); `tests/run.lua` loads the data file.
  - `tests/test_change_log.lua` (new): parses `CHANGELOG.md` headings, compares with the data; line length; order.
  - `.claude/skills/release/SKILL.md` (changed): step "add the short entry to `Core/Data/ChangeLog.lua`".
- Data shape change: none in SavedVariables. Message shape change: none.

## Tasks
- [x] T1 (L): write `Core/Data/ChangeLog.lua` for all 50 versions (condense each section to 1-5 short bullets).
  Verify: `tests/test_change_log.lua` (every version present, newest first, lengths).
- [x] T2 (S): `ChangeLogRows` + test (headers, order, empty data). Verify: offline test.
- [x] T3 (M): `UI/ChangeLogWindow.lua` (scroll list, wrapped rows, Escape, close, position beside the main window).
  Verify: in game, scroll to the oldest entry, long German-free bullet wraps without overlap.
- [x] T4 (S): change log flap below the gear, toggles the window. Verify: in game.
- [x] T5 (S): release skill step + guard; README/CHANGELOG/doc.md. Verify: test fails when a heading is added without data.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: A release adds `## 2.11.0` to CHANGELOG.md but forgets the data file -> the guard test fails. Pinned by: T5.
2. RF2: A bullet wraps to 3 lines -> row height grows or the text is cut with "..." + tooltip; rows never overlap.
   Pinned by: T3 (length test caps it at the data side, T1).
3. RF3: Window opened while the main window is near the right screen edge -> clamped, still fully visible. Pinned by: T3.
4. RF4: Hotfix versions with one line (2.5.4, 2.8.1) and versions without a date in the heading -> header still
   renders. Pinned by: T2.
5. RF5: Scroll position after close/reopen -> back at the top (newest). Pinned by: T3.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged.
- [x] Stored data: unchanged (window position not saved; optional later).
- [x] Trust model: n/a, static local text only.
- [x] Localization: the bullets are English data text, like CHANGELOG.md (see Decisions); window title and tooltip
  through `addon.Text` with deDE.
- [x] Load order: data file with `Core/Data/*`, window file before `UI/Window.lua`, both TOCs.
- [x] Packaging: `Core/Data/` and `UI/` are shipped; `CHANGELOG.md` stays as is.
- [x] UI layout: fixed row width, wrapped height computed before placing, list inside the window with 4 px margins.
- [x] 3D models: n/a.
- [x] Tests: `tests/test_change_log.lua` (missing version, order, line length, empty data).
- [x] Docs: README, CHANGELOG, docs/status.md, doc.md, release skill.

## Decisions (user answers and design choices, newest last)
- 2026-12-16: The in-game history is a separate, hand-condensed data file, not CHANGELOG.md parsed at runtime (the
  addon cannot read .md files; the long entries are developer-facing).
- 2026-12-16: Bullets in English only, like the release notes on CurseForge; translating 50 versions is out of scope
  (assumption, see open question).

- 2026-12-16: User: English only. Source is the local `CHANGELOG.md` (0.1.0 .. 2.10.0), no external link needed.

## Open questions
- none
