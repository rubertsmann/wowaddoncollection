# 134 Change log history window: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 650 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 654 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Book flap below the gear, tooltip "Change log" + version | in-game checklist 1 | NOT-VERIFIED | needs the user | | |
| R2 | Click toggles the window; newest version first, header + lines | `change log: rows are a version header followed by its lines, newest first`; in-game 2 | OFFLINE (rows) / NOT-VERIFIED (window) | 654 passed, 0 failed | pass (rows) | 2026-12-16 |
| R3 | Every CHANGELOG.md version has an entry, 1-5 lines <= 90 chars | `change log: every CHANGELOG.md version has an entry, in the same order`; `change log: every entry has 1-5 short lines and a valid date` | OFFLINE | 654 passed, 0 failed | pass | 2026-12-16 |
| R4 | Wrapped rows never overlap; wheel + scroll bar; top on open | in-game 3, 4 | NOT-VERIFIED | needs the user | | |
| R5 | Escape, close button, movable, above the main window, beside it, clamped | in-game 5, 6 | NOT-VERIFIED | needs the user | | |
| R6 | Guard test + release skill step | `change log: every CHANGELOG.md version has an entry, in the same order`; `change log: the newest entry is the TOC version`; `.claude/skills/release/SKILL.md` step 3 | OFFLINE | 654 passed, 0 failed | pass | 2026-12-16 |
| RF1 | Release adds a heading without data -> test fails | same guard test (compares every heading in order) | OFFLINE | test code: entry index mismatch names the missing version | pass | 2026-12-16 |
| RF2 | A bullet wrapping to 3 lines | data capped at 90 chars (test); `SetMaxLines(2)`; row height from `GetStringHeight` | OFFLINE (cap) / NOT-VERIFIED (render) | | | |
| RF3 | Main window near the right screen edge | in-game 6 | NOT-VERIFIED | needs the user | | |
| RF4 | Hotfix with one line, versions without a date | rows test (entry without date still a header) | OFFLINE | 654 passed, 0 failed | pass | 2026-12-16 |
| RF5 | Reopen starts at the top | in-game 4 | NOT-VERIFIED | needs the user | | |

## In-game checklist (things only the user can do)
Restart the game (new files), `/psd`.
- [ ] 1. Below the gear flap is a book flap; hover: "Change log" and "Version 2.10.0-dev. What changed in every version."
- [ ] 2. Click it: a window "Change log  v2.10.0-dev" opens right of the flaps; first header "2.10.0  2026-12-15", its
  lines below with a "-" bullet; the book flap stays highlighted while the window is open. Click again: it closes.
- [ ] 3. Scroll down with the wheel and the scroll bar to "0.1.0" at the bottom; no rows overlap, no text runs past
  the right edge (long lines wrap to a second line).
- [ ] 4. Scroll halfway, close (X), reopen: the list starts at the top again.
- [ ] 5. Escape closes it; the window can be dragged; it is drawn above the main window when moved over it.
- [ ] 6. Move the main window to the right screen edge and open the change log: the window stays fully on screen.

## Accepted gaps
- none yet

## Sign-off
The user looked at 133-137 together in game on 2026-12-16 ("looks good and better") and released them in 2.11.0. Rows still marked NOT-VERIFIED or READ-ONLY above were not checked one by one; the user accepted them with that sign-off.
