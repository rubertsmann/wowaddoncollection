# 063 Mail panel inline compose and scroll lists: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 452 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 452 passed, 0 failed (UI only; test_load runs the panel and compose files)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | filter dropdown | wow-ui-sim: "Show: 4/5" / "5/5" dropdown in the panel header | READ-ONLY (emulator) | evidence/sim-panel-list.png | ok in emulator; menu clicks in game open | 2026-11-30 |
| R2 | list fixed height, scrolls | wow-ui-sim: 7 visible rows of 13, scroll bar shown | READ-ONLY (emulator) | evidence/sim-panel-list.png | ok in emulator | 2026-11-30 |
| R3 | compose as overlay, Back | wow-ui-sim: compose view over the list in the same panel | READ-ONLY (emulator) | evidence/sim-compose-overlay.png | ok in emulator | 2026-11-30 |
| R4 | two scroll areas, Items to send always shown | wow-ui-sim: Corruption fully expanded, both areas with scroll bars | READ-ONLY (emulator) | evidence/sim-compose-overlay.png | ok in emulator | 2026-11-30 |
| R5 | compose behaviour unchanged | suite (compose model tests unchanged), tests/test_load.lua loads both files | OFFLINE | 452 passed | pass | 2026-11-30 |
| R6 | collapse hides the overlay | code: MailCompose.Refresh hides when db.ui.mailPanelCollapsed | READ-ONLY | UI/MailCompose.lua | not run | |
| RF1 | send closes the overlay | code path unchanged (closed job -> Hide) | READ-ONLY | | not run | |
| RF2 | scroll clamped when rows go away | `SetContentHeight` clamps the offset | READ-ONLY | UI/MailPanel.lua | not run | |
| RF3 | mailbox closed with overlay open | overlay is a child of the panel, hides with it (OnHide resets state) | READ-ONLY | | not run | |
| RF4 | clicks do not reach rows under the overlay | overlay mouse-enabled, frame level +30 | READ-ONLY | | not run | |

## In-game checklist (things only the user can do)
- [ ] Mailbox: "Show: n/5" opens a checkbox menu; ticking changes the list at once.
- [ ] More than 7 mails: wheel and scroll bar scroll the list.
- [ ] Create mail: the view covers the list inside the panel; Back returns; Create Mail / Send work; after Send the list shows the row greyed.
- [ ] Collapse the panel with the view open: both fold; the mailbox closed and reopened shows the list.
- [ ] Mats/Crafted lines read "have/need": green when complete, yellow when partly there, grey when none.

## Accepted gaps
- none yet
