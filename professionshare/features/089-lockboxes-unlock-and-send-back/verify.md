# 089 Lockboxes: unlock and send back: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 608 passed, 1 failed (comment audit: `Lockboxes.lua` named a missing `Api.LockboxSkill`; fixed here)
Result after work:    `luajit tests/run.lua` -> 614 passed, 0 failed (after T7)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Every mail listed, locked boxes grey | `test_box_rows` "slots split unlocked from locked"; emulator scene | OFFLINE | suite 612/0; `evidence/sim-rogue-unlock.webp` (Samwise: 2 coloured, 2 grey) | pass offline; in game open | 2026-12-08 |
| R2 | Per-row button Unlock (n) -> Create mail -> Send | `test_box_jobs` "a row's unlock button picks the first locked box of its own job"; `test_box_rows` "Unlock (n), then Create mail, then Send"; emulator scene | OFFLINE | `evidence/sim-rogue-unlock.webp`: Unlock (1), Unlock (2), Create mail; Pick Lock on a bag slot in game still open | pass offline | 2026-12-08 |
| R3 | Unlocks logged FIFO from the bags | `test_box_jobs` "unlocked boxes in the bags are logged once", "boxes of a job sent back leave the count" | OFFLINE | suite 612/0 | pass offline; cast timing in game open | 2026-12-08 |
| R4 | Return mail planned and filled, unlocked first | `test_box_mail` "every box unlocked gets its return mail", "attaches unlocked boxes before locked ones"; `test_load` FillReturnMail | OFFLINE | suite 612/0; the fill itself needs real bags (emulator has none) | pass offline; fill in game open | 2026-12-08 |
| R5 | Return / timeout send all boxes | `test_box_mail` "giving up plans every box", timeout test | OFFLINE | suite 612/0 | pass | 2026-12-08 |
| R6 | No loot/money reading | code: BoxOpener, Api.LootContents, Api.Money removed | READ-ONLY | `git diff` | - | 2026-12-08 |
| R7 | Texts unlock, deDE | locale tests, comment audit | OFFLINE | suite 612/0 | pass | 2026-12-08 |
| R8 | 2.6.0 peers compatible | `test_box_jobs` "a box entry from a client before 2.7.0"; `test_box_sync` | OFFLINE | suite 612/0 | pass offline; two clients open | 2026-12-08 |
| RF1 | FIFO across jobs; a row's unlock goes to its own job | `test_box_jobs` "two jobs with the same box go FIFO", "a box unlocked from a row goes to that row's job" | OFFLINE | suite 614/0 | pass | 2026-12-08 |
| RF2 | No double logging | `test_box_jobs` "the same bags again: nothing new" | OFFLINE | suite 612/0 | pass | 2026-12-08 |
| RF3 | Own boxes, finished jobs | `test_box_jobs` "more than the jobs hold", "sent back leave the count" | OFFLINE | suite 612/0 | pass | 2026-12-08 |
| RF4 | Unlocked attached first | `test_box_mail` "attaches unlocked boxes before locked ones" | OFFLINE | suite 612/0 | pass | 2026-12-08 |
| RF5 | Legacy loot entries | `test_box_jobs`, `test_box_rows` history | OFFLINE | suite 612/0 | pass | 2026-12-08 |

## In-game checklist (things only the user can do)
- [ ] 1. Rogue with Pick Lock, a lockbox mail from a guild mate (or `/psd fake box` as the rogue): Lockboxes > Unlocking lists the mail with grey boxes; its row button reads "Unlock (n)".
- [ ] 2. Click it once: Pick Lock runs on one of that mail's boxes; within ~1 s a slot turns coloured, the state reads "Unlocking 1/n" and the button "Unlock (n-1)". With two mails of the same box kind, the clicked row's mail counts up.
- [ ] 3. Pick one box by hand (Pick Lock, click the box in the bag): it is counted too.
- [ ] 4. Unlock the last box at the mailbox: the Send Mail form fills with the boxes to the sender (subject "ProfessionShare: Unlocked lockboxes") and the row button reads Send (if the form was busy: Create mail, click it first); press Send; the job reads Returned and the button disappears.
- [ ] 5. Unlock all boxes away from the mailbox, then open it: after ~2 s the return mail is filled (also while new lockbox mails are being taken out: no clash).
- [ ] 6. Sender takes the mail: the job reads Done; the boxes in the sender's bags are unlocked and open on right-click.
- [ ] 7. Without a rogue: `/psd fake boxtest <clam item id>` at a mailbox fills a return mail at once.

## Accepted gaps
- none yet
