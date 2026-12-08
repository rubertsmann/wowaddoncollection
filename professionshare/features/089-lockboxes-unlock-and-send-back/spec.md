# 089 Lockboxes: unlock and send back: spec

- Status: verifying
- Created: 2026-12-08
- Target version: 2.7.0 (protocol 3.3 and schema 10 unchanged)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | replaces the opening part of [084](../084-lockbox-sending-to-rogues/spec.md)

## Goal
The rogue's part of a lockbox job is only: receive the boxes, unlock them, send them back; the sender opens them.

## Requirements
- R1: The rogue's sub-tab (Unlocking, was Opening) lists every lockbox mail (job) sent to them with its boxes as item
  slots; per box kind the unlocked ones are coloured and the ones still locked grey (tooltip: Unlocked / Still locked).
- R2: Each mail row has one secure button that walks that mail: **Unlock (n)** casts Pick Lock on the mail's next
  locked box in the bags (n = its boxes still locked), then **Create mail** fills the mail back, then **Send** sends it.
  There is no Open step and no global button. Out of combat only. A past-timeout mail shows "Timed out" in its row.
  (Changed on user feedback, see log; first built as one global Unlock button plus separate return/timed-out rows.)
- R3: Unlocked boxes are logged per job: after every Pick Lock cast (button or by hand) and when the mailbox opens, the
  unlocked lockboxes in the bags beyond those already logged on jobs whose boxes the rogue holds go to the job taken
  first that still has such a box locked (FIFO); a box unlocked from a row's button goes to that row's mail first.
  One entry per box, no items, no copper.
- R4: When every box of a job is unlocked, its return mail (the job's boxes) is planned; at an open mailbox with an
  empty Send Mail form it is filled by itself. Unlocked boxes are attached before locked ones of the same kind. Sending
  stays the rogue's click.
- R5: Return (give up) and the timeout options keep working and send back all of the job's boxes, unlocked or not.
- R6: No loot or money is read any more (BoxOpener, loot window and GetMoney reading removed).
- R7: Texts say unlock instead of open (mail subject and body, states, history, options), in English and German.
- R8: Compatible with 2.6.0 peers: no protocol or schema change; an unlock entry is a 2.6.0 loot entry without items
  and copper, and 2.6.0 loot entries (items, copper) still merge, count as a box done and show in the history.

## Non-goals
- Opening boxes for the sender, logging their contents, gold in mails.
- A per-mail unlock button (one button walks all mails, oldest taken first).

## Design
- Files touched:
  - `Core/Data/BoxJobs.lua` (changed): states `unlocking`/`unlocked`; `RecordUnlock`, `MatchBox`, `RecordUnlocked`
    (reconcile with the bags), `LockedCount`; `NextStep` only picks; `ReturnPlan(job)` = the boxes; loot matching,
    `IsBoxLoot`, `ARM_SECONDS` removed.
  - `Core/Data/MailQueue.lua` (changed): `SyncBoxes` plans the boxes; `Plan` attaches `sealed` (locked) boxes last.
  - `Core/Game/BoxUnlocker.lua` (new, replaces `Core/Game/BoxOpener.lua`): Pick Lock cast / mailbox open -> check,
    broadcast, fill the return mail. Wired in `Core/Game/Events.lua` (`UNIT_SPELLCAST_SUCCEEDED`, `MAIL_SHOW`), both TOCs.
  - `Core/Game/MailSender.lua` (changed): marks locked boxes for return mails, subject/body texts.
  - `Core/Game/Api.lua` (changed): `LootContents` and `Money` removed.
  - `Core/View/BoxRows.lua` (changed): `BoxSlots` (locked/unlocked split), state and history texts, no copper.
  - `Core/View/BoxRows.lua` `RogueAction` (the row button's step); `Core/Game/BoxUnlocker.lua` `Expect` (the row's job).
  - `UI/LockboxPanel.lua` (one secure action button per job row, docked through `UI/SecureDock.lua`), `UI/BoxWindow.lua`, `UI/Alerts.lua`, `UI/MailTabs.lua`, `UI/DevProbe.lua`, `Locales/deDE.lua`.
- Data shape change: none (the `lt` entry keeps its shape; new entries carry only `b`, `t`, `x`).
- Message shape change: none.
- Pure logic lives in `BoxJobs`, `MailQueue`, `BoxRows`; WoW calls in `Api` / `MailSender` / `BoxUnlocker`.

## Tasks
- [x] T1 (M): BoxJobs unlock model (`RecordUnlock`, `MatchBox`, `RecordUnlocked`, `LockedCount`, `NextStep`, states, `ReturnPlan`). Verify: `tests/test_box_jobs.lua`.
- [x] T2 (S): Return mail with the boxes, unlocked first (`SyncBoxes`, `Plan` + `sealed`). Verify: `tests/test_box_mail.lua`.
- [x] T3 (M): `BoxUnlocker` (cast/mailbox check, broadcast, auto-fill), BoxOpener and loot API removed. Verify: `tests/test_load.lua` + in game.
- [x] T4 (M): Panel: Unlocking sub-tab, Unlock button, grey locked slots; BoxRows/BoxWindow texts. Verify: `tests/test_box_rows.lua`, emulator scene.
- [x] T5 (S): Texts and deDE, dev helpers (`/psd fake box`, `boxtest`, `boxprobe`). Verify: locale and comment tests.
- [x] T7 (M): Per-row action button (Unlock (n) -> Create mail -> Send), row job preferred for its unlock; global button and return/timed-out rows removed. Verify: `test_box_jobs` (row's NextStep, preferred job), `test_box_rows` (RogueAction), emulator scene.
- [x] T6 (S): Docs (README, CHANGELOG, status, doc.md). Verify: read.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: same box kind in two jobs, unlocked in any order -> each unlock goes to the job taken first that still has one locked. Pinned by: T1 (`two jobs with the same box go FIFO`, `unlocked boxes in the bags are logged once`).
2. RF2: the check runs again with the same bags (cast, mailbox open, refresh) -> nothing is logged twice. Pinned by: T1.
3. RF3: the rogue's own unlocked boxes of a kind a job waits for -> counted for the job only up to what the job holds; boxes of finished jobs (returned) leave the count, so a new job's box is logged. Pinned by: T1 (`boxes of a job sent back leave the count`).
4. RF4: the return mail with locked boxes of the same kind also in the bags -> unlocked ones attached first. Pinned by: T2.
5. RF5: a 2.6.0 peer's loot entries -> still merged and shown. Pinned by: T1 (`a box entry from a client before 2.7.0`), `tests/test_box_rows.lua` history.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (3.3); unlock entries are loot entries without `i`/`c`, which 2.6.0 already accepts.
- [x] Stored data: unchanged (schema 10); old loot entries stay valid.
- [x] Trust model: unchanged allow-list (`readLoot`), author check (rogue only), box must be in the job.
- [x] Localization: only ids stored/sent; new texts through `addon.Text`, deDE added, removed keys dropped.
- [x] Load order: `BoxUnlocker.lua` takes `BoxOpener.lua`'s place (after `MailReceiver`/`MailSender`, uses them only at run time).
- [x] Packaging: file under a shipped folder; `features/` stays ignored.
- [x] Tests: `test_box_jobs.lua` (reconcile, FIFO, no double count, finished jobs, legacy entries), `test_box_mail.lua` (boxes returned, unlocked first), `test_box_rows.lua`, `test_load.lua` (Unlocking sub-tab, check, fill).
- [x] Docs: README, CHANGELOG (Unreleased), docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-08: The rogue only receives, unlocks and sends back; no opening, no loot taken out (user).
- 2026-12-08: Every lockbox mail is listed for the rogue; unlocking all of a mail creates the send-back mail by itself (user).
- 2026-12-08: No protocol or schema change: an unlock is a loot entry without items/copper (claude: 2.6.0 peers keep working, [[professionshare-stay-compatible]]).
- 2026-12-08: Unlocks are found by comparing the unlocked boxes in the bags with the logged ones, after each Pick Lock cast and at the mailbox (claude: catches boxes picked by hand; no target info in the cast event).
- 2026-12-08: One button per mail row (Unlock -> Create mail -> Send) instead of one Unlock-all button (user).
- 2026-12-08: "Created by itself" = planned as soon as all are unlocked and filled into the Send Mail form at the mailbox when the form is free; Send stays a click (claude: the existing mail path never sends without a click).

## Open questions
- Does the bag tooltip lose its "Locked" line right after Pick Lock (0.8 s after the cast)? (needs: game)
- Does filling the form 2 s after the mailbox opens clash with the auto-take of new lockbox mails? (needs: game)
