# 084 Lockbox sending to rogues: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 565 passed, 0 failed (HEAD 85ff726)
Result after work:    `luajit tests/run.lua` -> 607 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Send lockboxes section, box list with skill, up to 12 | test_lockboxes.lua; test_box_mail "box mail: the queue job carries the boxes" (13 boxes refused); test_load runs `LockboxPanel.Refresh`; box ids and skills from memory: in-game step 1 | OFFLINE (logic) / NOT-VERIFIED (game) | suite 607/0 | partial | 2026-12-07 |
| R2 | Rogue dropdown: can open first, online first, "?" for unknown, greyed too low | test_lockboxes.lua `RankRogues`; panel cycle button: in-game step 2 | OFFLINE (ranking) / NOT-VERIFIED (UI) | suite 607/0 | partial | 2026-12-07 |
| R3 | Create fills tagged mail; job only on confirmed send | test_box_mail "box mail: the queue job carries the boxes..." (no job before the mail went out, id used once); `MailSender.RecordBoxMail` on send success: in-game step 3 | OFFLINE (ids) / NOT-VERIFIED (send) | suite 607/0 | partial | 2026-12-07 |
| R4 | Separate synced board, merge-safe | test_box_jobs merge convergence, fixed part; test_box_sync live BOX, bdig -> BPUSH | OFFLINE | suite 607/0 | pass | 2026-12-07 |
| R5 | State from events | test_box_jobs states; test_box_rows state texts | OFFLINE | suite 607/0 | pass | 2026-12-07 |
| R6 | Auto-take at the rogue's mailbox, taken event | test_box_mail "the rogue taking the boxes writes taken once"; `MailReceiver.AutoTakeBoxes`: in-game step 4 | OFFLINE (event) / NOT-VERIFIED (take) | suite 607/0 | partial | 2026-12-07 |
| R7 | One secure button: Pick lock, then Open | test_box_jobs "the opening button opens an unlocked box first..."; the macro on a bag slot: in-game step 5 | OFFLINE (step order) / NOT-VERIFIED (cast) | suite 607/0 | partial | 2026-12-07 |
| R8 | Loot entry per box, FIFO, untagged fallback | test_box_jobs FIFO, Adopt; test_box_mail "untagged mails with lockboxes are summed by sender and adopted"; `BoxOpener`: in-game step 5 | OFFLINE (matching) / NOT-VERIFIED (loot read) | suite 607/0 | partial | 2026-12-07 |
| R9 | Return mail planned with summed loot; copper shown | test_box_mail "a job with every box opened gets its return mail with the loot"; copper row: in-game step 6 | OFFLINE (plan) / NOT-VERIFIED (mail) | suite 607/0 | partial | 2026-12-07 |
| R10 | returned on send, done on pickup | test_box_mail "...writes taken once; the sender taking the return mail writes done", "a sent return mail leaves the queue once its job is done"; in-game step 6 | OFFLINE (events) / NOT-VERIFIED (mail) | suite 607/0 | partial | 2026-12-07 |
| R11 | Return unopened; 7-day flag + Cancel | test_box_mail "returning unopened boxes plans them with the loot so far"; test_box_rows (noProgress, canCancel, canReturnUnopened) | OFFLINE | suite 607/0 | pass | 2026-12-07 |
| R11a | Timeout option Off / Recommend / Auto, days | test_box_mail "timeout: recommend lists the job, auto plans the return...", "the timeout setting defaults to recommend after 7 days"; test_box_jobs TimedOut boundary; options buttons: in-game step 7 | OFFLINE (logic) / NOT-VERIFIED (options UI) | suite 607/0 | partial | 2026-12-07 |
| R12 | Rogues share Lockpicking, others nothing | test_box_jobs "lp" (kept for ROGUE only); `Api.LockpickingSkill`: in-game step 1 (`/ps dump`) | OFFLINE (store) / NOT-VERIFIED (read) | suite 607/0 | partial | 2026-12-07 |
| R13 | Lockboxes list and history window | test_box_rows history rows; test_load runs `BoxWindow.Show` and `/ps boxes`; look: in-game step 8 | OFFLINE (rows) / NOT-VERIFIED (look) | suite 607/0 | partial | 2026-12-07 |
| RF1 | Two jobs, same box id, FIFO by taken time | test_box_jobs FIFO test | OFFLINE | suite 607/0 | pass | 2026-12-07 |
| RF2 | Corpse/chest loot while armed is not logged | test_box_jobs "a loot window counts as a box only right after a box use..." | OFFLINE (rule) / NOT-VERIFIED (events) | suite 607/0 | partial | 2026-12-07 |
| RF3 | Forged entries by a third member dropped | test_box_jobs forged entries; test_box_sync forged BOX | OFFLINE | suite 607/0 | pass | 2026-12-07 |
| RF4 | Bags full: stop, say so, no taken for what stayed | `AutoTakeBoxes` checks `FreeBagSlots` and prints once; in-game step 4 | READ-ONLY | MailReceiver.lua | open | 2026-12-07 |
| RF5 | 3.2 peer keeps syncing, never sees boxes | test_box_sync 3.2 peer | OFFLINE | suite 607/0 | pass | 2026-12-07 |

## In-game checklist (things only the user can do)
- [ ] 1. Dev build, on a rogue: `/psd fake boxprobe`. Expected: "Lockpicking <n>", a Pick Lock name, each lockbox in the bags with "needs <skill>" and locked/unlocked, no "missing API" line. `/ps dump` shows `lp`. Tell me any box id whose skill differs from the line.
- [ ] 2. On a non-rogue with a lockbox in the bags, open a mailbox: two side tabs on the right edge of the order panel; the second (Lockboxes) switches to the lockbox view in the same place. Each box kind is a grey icon with its count; click one: it turns coloured with a glow (tooltip: item, "Needs Lockpicking n"), the Rogue button names a guild rogue with their skill; with two rogues a click switches.
- [ ] 3. Create mail: the Send Mail form has the rogue, subject "ProfessionShare: Lockboxes [#xxxxxx]", the boxes. Send: the panel lists "Sent, to <rogue>" under My lockbox jobs. Pressing only Create (no Send) lists no job.
- [ ] 4. On the rogue (second client), open the mailbox: the boxes go into the bags one by one; the sender's list shows "Taken by the rogue". With full bags: one chat line "your bags are full", the rest stays in the mail.
- [ ] 5. Rogue's panel: the button reads "Pick lock: <box>". Click: Pick Lock is cast on that box. Click again: "Open: <box>", the loot window opens; take all. `/ps boxes` shows "opened <box>: <items>, <copper>". Opening a box with the bags' own right-click logs it too. Looting a mob right after a box use logs nothing.
- [ ] 6. After the last box: a "Return mail to <sender>" row (with "+<gold>" when copper was found). Create mail, Send: sender's list shows "Returned"; the sender takes the mail: "Done" on both.
- [ ] 7. Options > Mailbox: the lockbox timeout buttons cycle never / offer Send back / send back by themselves and 3..30 days; the auto-take checkbox switches.
- [ ] 8. Details on a job: the window shows from/to, state, gold found and one row per event and per opened box, oldest first.

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
