# 099 Lockboxes at the mailbox off by default (order mails separate): verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 614 passed, 0 failed (2.7.1)
Result after work:    `luajit tests/run.lua` -> 615 passed, 0 failed

| ID | Requirement / Review Focus | How verified | Level | Evidence | Result | Date |
|---|---|---|---|---|---|---|
| R1 | two stored options | test_mail_panel "order mails on and lockboxes off by default" | OFFLINE | 615 passed, 0 failed | pass | 2026-12-10 |
| R1 | two checkboxes on the options page | in-game checklist 1 | IN-GAME | user: "looks fine" after /reload | pass | 2026-12-10 |
| R2 | defaults orders on, boxes off | test_mail_panel; test_load ("the order mails are on by default", "the lockboxes are off by default") | OFFLINE | 615 passed, 0 failed | pass | 2026-12-10 |
| R3 | lockboxes off: order panel only | test_load (View stays "orders"); in-game checklist 2 | OFFLINE + IN-GAME | 615 passed, 0 failed; user: "looks fine" | pass | 2026-12-10 |
| R4 | lockboxes off: no return-mail fill | test_load (FillJob not called) | OFFLINE | 615 passed, 0 failed | pass | 2026-12-10 |
| R5 | tabs only with both on; toggle at once | test_load (View fallback); in-game checklist 3 | OFFLINE (logic) / NOT-VERIFIED (screen) | 615 passed, 0 failed | partly | 2026-12-10 |
| R6 | auto-take, counts, timeout off by default | test_mail_panel (BoxAutoTakeOn), test_box_rows (NotifyOn), test_box_mail ("defaults to off") | OFFLINE | 615 passed, 0 failed | pass | 2026-12-10 |
| R7 | own section "Lockbox mail" | in-game checklist 4 | IN-GAME | user: "looks fine" after /reload | pass | 2026-12-10 |
| RF1 | garbage -> defaults | test_mail_panel | OFFLINE | 615 passed, 0 failed | pass | 2026-12-10 |
| RF2 | no fill while off | test_load | OFFLINE | 615 passed, 0 failed | pass | 2026-12-10 |
| RF3 | stored "boxes" tab, lockboxes off -> order mails | test_load | OFFLINE | 615 passed, 0 failed | pass | 2026-12-10 |
| RF4 | toggle with mailbox open | in-game checklist 3 | NOT-VERIFIED | needs the user | | |

## In-game checklist (things only the user can do)
- [x] 1. Options > Mailbox: "Show the order mails at the mailbox" (ticked) and "Show the lockboxes at the mailbox" (unticked).
- [x] 2. Open a mailbox: the order mails panel shows, no side tabs, no Lockboxes view.
- [ ] 3. Mailbox open, tick lockboxes: side tabs appear and switch views; untick order mails: the lockbox view shows alone, no tabs.

- [x] 4. Options: section "Kassetten-Post" / "Lockbox mail" below Mailbox with Show the lockboxes, Take lockbox mails out, Notify me, and the timeout (never), all off.
- [ ] 5. A guild mate sends you lockboxes: at the mailbox they stay in the inbox (auto-take off).

## Accepted gaps
- none
