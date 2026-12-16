# Change log history window

Status: verifying | Since version: 2.11.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A book flap below the Options gear opens a small window with the whole version history of ProfessionShare, newest
version first, each version a header (version and date) with a few short lines about what changed for players.

## How to use
- UI: main window, book flap below the gear (tooltip "Change log"). Click again, the X or Escape closes it; drag to move.
- Commands: none.

## How it works
- Data (SavedVariables): none. The history is static data: `addon.ChangeLog.ENTRIES` in `Core/Data/ChangeLog.lua`,
  `{ version, date?, lines }` newest first, hand-condensed from `CHANGELOG.md`.
- Messages: no change.
- Modules: `Core/Data/ChangeLog.lua` (data + pure `ChangeLog.Rows` -> flat version/line rows),
  `UI/ChangeLogWindow.lua` (window, built on first open; rows stacked by their wrapped text height, at most 2 lines
  each; `ChangeLogWindow.Toggle(anchor, onChange)`), `UI/Window.lua` (the `changelog` action flap).
- Release: the `release` skill adds the new version's entry; `tests/test_change_log.lua` fails when a CHANGELOG.md
  version has no entry or the newest entry is not the TOC version.

## Localization
The window title and the flap tooltip go through `addon.Text` (deDE). The history lines are English only, like the
CurseForge release notes.

## Limits and known issues
- The window position is not saved; it opens beside the main window each time.
- Versions before 1.0.0 have no date.
- "Unreleased" changes are not listed; they appear with the release.

## Verification
See [verify.md](verify.md).
