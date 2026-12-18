# 179 Change log window: verification

Baseline before work: `luajit tests/run.lua` -> 771 tests (before the new file)
Result after work:    `luajit tests/run.lua` -> 776 passed, 0 failed

| ID | Requirement / Review Focus | How verified | Level | Evidence | Result | Date |
|---|---|---|---|---|---|---|
| R1 | entry per CHANGELOG version | test_change_log "every CHANGELOG.md version has an entry" | OFFLINE | suite line | pass | 2026-12-18 |
| R2 | newest = TOC, dates match | test_change_log "newest entry is the TOC version", "date is the CHANGELOG.md date" | OFFLINE | suite line | pass | 2026-12-18 |
| R3 | 1-5 short lines, no codes | test_change_log "1-5 short lines" | OFFLINE | suite line | pass | 2026-12-18 |
| R4 | "?" button toggles window | in game: click "?" twice | NOT-VERIFIED | needs user | | |
| R5 | bottom row no overlap | test_load "the window layout has no overlapping controls" | OFFLINE | suite line | pass | 2026-12-18 |
| R6 | window lists, scrolls, closes | in game | NOT-VERIFIED | needs user | | |
| RF1 | missing release entry fails | temporary edit of the newest version | OFFLINE | 773 passed, 3 failed | pass | 2026-12-18 |
| RF2 | creature button own rect | test_load layout | OFFLINE | suite line | pass | 2026-12-18 |
| RF3 | no scroll template | read | READ-ONLY | code | | |

## In-game checklist (things only the user can do)
- [ ] Open /gg (full window): a gold "?" sits left of the bottom-right grip; hover says "Change log" and the version.
- [ ] Click it: the window opens left of the main window with 1.15.0 on top; scroll down to 0.1.0.
- [ ] Escape, the x, and a second click on "?" each close it. The AzeCoin balance is still centred and readable.

## Accepted gaps
- R4, R6: shipped before the in-game check at the user's request (release asked in the same message) on 2026-12-18.
