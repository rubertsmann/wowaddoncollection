# 084 Lockbox sending to rogues: spec

- Status: verifying
- Created: 2026-12-06
- Target version: 2.6.0 (protocol 3.3 additive, schema 10)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A player sends lockboxes to a guild rogue from the mailbox panel in a few clicks. Sending the mail creates a tracked
lockbox job. The rogue's client takes the mail, unlocks and loots each box with one click per step, logs each box's loot
in the job's history and plans the return mail to the sender.

## Requirements
- R1: The mailbox panel (061/063) has a **Send lockboxes** section (built as: a Lockboxes view switched with the order mails by side tabs on the panel's right edge, spellbook style; the boxes as icons, grey = left out, coloured = included). It lists the lockboxes in the sender's bags (built-in
  list with the Lockpicking skill each box needs), and the player ticks which ones to send (up to 12, one mail).
- R2: A dropdown lists guild rogues who can open every ticked box: synced Lockpicking skill >= the highest skill a ticked
  box needs. Online rogues come first, then by last seen. Rogues with unknown skill show "?" and can be picked. Rogues
  who are too low show greyed with the reason.
- R3: **Create Mail** fills recipient, tagged subject (`MailQueue.Tag`, kind `box`) and the ticked boxes. **Send**
  sends it. The lockbox job is created only on a confirmed send (`MAIL_SEND_SUCCESS` with the boxes counted), never on
  Create alone.
- R4: Lockbox jobs are a **separate synced board** (not Orders). Each job holds: id, sender, rogue, the box list, the
  creation time and an event history, and syncs to the guild like orders (merge-safe, whatever order messages arrive in).
- R5: The job shows its state from the events, newest wins: `sent` -> `taken` (rogue took the mail) -> `opening k/n` ->
  `returned` (loot mail sent) -> `done` (sender took the return mail) | `unopened` (boxes returned) | `cancelled`.
- R6: At the rogue's mailbox, tagged lockbox mails addressed to them are taken into the bags automatically (throttled,
  bag space checked; a full bag stops and says so). The take writes a `taken` event.
- R7: The rogue's panel has one secure button that walks the boxes: **Pick lock: <box>** (casts Pick Lock on the bag slot),
  then **Open: <box>** (uses the box). One click per step, out of combat only. Boxes picked by hand are also seen.
- R8: Each looted box writes one history entry by the rogue: box itemID, every item with its count, and copper. Boxes
  are matched to jobs **FIFO**: the oldest taken, unopened box of that itemID across the rogue's jobs. Fallback when no
  tagged job matches: the most recently taken mail that had that box itemID ("open mail -> open box -> those items").
  A box with no match at all is not logged. (Built as: an untagged mail with lockboxes the rogue takes becomes a job
  of the rogue, `BoxJobs:Adopt`, with only a `taken` event; FIFO then covers both cases.)
- R9: When every box of a job is opened (or the rogue marks the rest unopenable), the rogue's mailbox panel plans a
  return mail to the sender: the summed loot of the job's entries, tagged subject, through the existing
  `MailQueue`/`MailSender` path (items the rogue no longer has are left out, as today). Copper cannot be attached by an
  addon: the panel shows the amount, and the rogue sends it with Blizzard's own Send button if they want to.
- R10: Sending the return mail writes `returned`. The sender taking it out (050 pickup) writes `done`.
- R11: The rogue can **Return unopened** for boxes they cannot open: a return mail with those boxes is planned and an
  `unopened` event is written. After 7 days without an event the sender's list flags the job ("no progress") and offers
  **Cancel**. Untaken mails return through the game's own 30-day mail return; the addon only records `cancelled`.
- R11a: Option "Timed-out lockboxes" (Options > Mailbox, local, default **Recommend**; timeout days 1..30, default 7):
  **Off** = only the flag of R11; **Recommend** = the rogue's mailbox panel shows a highlighted "Send back (timed out)"
  row for jobs whose boxes stayed unopened past the timeout, one click plans the return; **Auto send back** = that return
  mail (unopened boxes plus any loot already logged) is planned by itself and filled first at the next mailbox, the rogue
  only presses Send (sending stays a click). The sender's side shows the same timeout as a recommendation to Cancel. (Built as: the options days button cycles 3, 5, 7, 10, 14, 30. `taken` is one event per job, also when full bags left part of the mail.)
- R12: Rogues share their Lockpicking skill with the guild (additive field, rogues only). Other classes send nothing.
- R13: The sender and the rogue see their jobs in a **Lockboxes** list (Mail tab and mailbox panel filter) and a detail
  view with the history entries as message-style rows (box name, items with icons, copper, who, when). (Built as: the list is "My lockbox jobs" in the mailbox Lockboxes tab plus `/ps boxes`; no Mail tab filter yet. Each row: a red (out) or green (in) arrow, the other member and state, the boxes or the loot as item slots. The history window keeps item names.)

## Non-goals
- Attaching gold or COD (client forbids `SetSendMailMoney` to addons).
- Picking or opening without a click (protected actions).
- Lockboxes from the bank, Junkboxes the rogue pickpocketed themselves, payment or tipping logic.
- Showing lockbox jobs in the Orders tab.

## Design
- Files touched:
  - `Core/Data/Lockboxes.lua` (new, pure): built-in box list `{ [itemID] = requiredSkill }`, `RequiredSkill(itemIDs)`,
    `Learn` (skill read from the tooltip wins), `RankRogues` (the dropdown order).
  - `Core/Data/BoxJobs.lua` (new, pure): board like `Orders` (create, merge, sanitize allow-list, `State`, `Version`,
    events, loot entries), FIFO matcher `MatchLoot(jobs, me, boxItemID)`, `ReturnPlan(job)`.
  - `Core/Data/MailQueue.lua` (changed): tag kind `box` / `boxret`; job modes `box` (boxes to rogue) and `boxret`.
  - `Core/Data/Store.lua` (changed): `db.boxJobs`, character field `lp` (Lockpicking skill), schema 10 migration.
  - `Core/Net/Sync.lua`, `Core/Net/Codec.lua` (changed): `BOX` broadcast, `BPUSH` batches, `HELLO` field `bdig`.
  - `Core/Game/Api.lua` (changed): Lockpicking skill read, loot slot read, bag slot lookups.
  - `Core/Game/MailReceiver.lua` (changed): auto-take of tagged `box` mails, `taken` event; pickup of `boxret` -> `done`.
  - `Core/Game/BoxOpener.lua` (new): watches box use (secure button PostClick + `UseContainerItem` hook), on
    `LOOT_OPENED` reads slots and copper, hands them to `BoxJobs.MatchLoot`, writes the entry.
  - `UI/MailPanel.lua`, `UI/MailCompose.lua` (changed): Send lockboxes section, rogue dropdown, rogue's unlock section.
  - `UI/BoxWindow.lua` (new): job detail with history rows; `UI/Window.lua` Mail tab: Lockboxes list.
  - `UI/SecureDock.lua` (changed or reused): the Pick lock / Open secure button.
- Data shape change: `db.boxJobs[id] = BoxJob`. `BoxJob = { id, s (sender), r (rogue), t (created), bx = {itemID, n, ...},
  ev = { {k, b, t} } (k: sent taken unopened returned done cancel), lt = { {b, t, x (box itemID), i = {itemID, n, ...},
  c (copper)} } }`. Character record: `lp` integer 1..400 or absent.
- Message shape change: `BOX {job}` on GUILD; `BPUSH {jobs}` (batches like OPUSH); `HELLO.bdig = { [id] = version }` for
  the newest 50 open jobs. A 3.2 peer drops the unknown types and the `bdig`/`lp` fields.
- Pure logic lives in `Lockboxes`, `BoxJobs`, `MailQueue`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): `Lockboxes` list + `RequiredSkill`. Verify: `tests/test_lockboxes.lua`.
- [x] T2 (L): `BoxJobs` board: create, events, loot entries, merge, sanitize, `State`, `Version`. Verify: `tests/test_box_jobs.lua` (merge order, bad entries dropped, size caps).
- [x] T3 (M): FIFO `MatchLoot` + fallback + `ReturnPlan`. Verify: `tests/test_box_jobs.lua` (two jobs same box, partial open, unknown box).
- [x] T4 (M): Store schema 10 (`boxJobs`, `lp`), migration, prune of old closed jobs. Verify: `tests/test_store.lua`.
- [x] T5 (M): Protocol 3.3: `BOX`, `BPUSH`, `bdig`, `lp`; `docs/protocol.md` section 24. Verify: `tests/test_sync.lua` (3.2 peer ignores, forged `b` dropped).
- [x] T6 (S): Api: Lockpicking skill, loot slots, bag lookups. Verify: in game `/ps dump` shows `lp`.
- [x] T7 (M): Sender UI: Send lockboxes section, rogue dropdown, Create/Send, job on `MAIL_SEND_SUCCESS`. Verify: review scene + in game.
- [x] T8 (M): Rogue auto-take of tagged mails + `taken`. Verify: in game, 2 clients.
- [x] T9 (L): BoxOpener + secure Pick lock/Open button + loot entry. Verify: in game, 2 clients.
- [x] T10 (M): Return mail planning (`boxret`), Return unopened, `returned`/`done`/`unopened`. Verify: offline plan test + in game.
- [x] T11 (M): Lockboxes list, BoxWindow history rows, 7-day flag + Cancel. Verify: review scene.
- [x] T11a (S): Timeout option (Off / Recommend / Auto send back, days) + `BoxJobs.TimedOut(job, now, days)`. Verify: `tests/test_box_jobs.lua` (boundary day, partly opened job) + review scene.
- [x] T12 (S): Locales (deDE), docs, `/psd fake box` dev helper. Verify: `tests/test_locale*.lua`, `tests/test_comments.lua`.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: two jobs from different senders with the same box itemID, opened out of order -> FIFO by `taken` time, each loot
   goes to exactly one job. Pinned by: T3
2. RF2: loot window opened by a corpse/chest while a box is "armed" -> not logged (box use must precede `LOOT_OPENED`
   within a short window and the box count must drop). Pinned by: T9
3. RF3: forged `BOX` from a member who is neither sender nor rogue writing loot/events -> entries whose `b` is not the
   job's rogue (loot, taken, returned, unopened) or sender (sent, cancel, done) are dropped. Pinned by: T2, T5
4. RF4: bags full during auto-take or loot -> stops, says so, no `taken` event for what stayed in the mail. Pinned by: T8
5. RF5: 3.2 peer in the guild -> orders and everything else keep syncing; it never sees boxes. Pinned by: T5

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: additive minor 3.3 (`BOX`, `BPUSH`, `bdig`, `lp`); no hard cut ([[professionshare-stay-compatible]]).
- [x] Stored data: `Store.SCHEMA` 9 -> 10, migration adds empty `boxJobs`; sanitize on load; prune closed jobs 30 days after their last entry, any job after 90 days.
- [x] Trust model: allow-list sanitize, author checks per event kind (RF3), item ids/counts bounded, no peer strings stored.
- [x] Localization: only ids, counts and copper stored/sent; box names from the item cache; labels through `ns.L`.
- [x] Load order: `Lockboxes`, `BoxJobs` after `MailQueue` in Core/Data; `BoxOpener` after `MailReceiver`; `BoxRows` after `Model`; `LockboxPanel`, `BoxWindow` after `MailCompose` (they use MailPanel; Window does not use them).
- [x] Packaging: new files under shipped folders; `features/` stays ignored.
- [x] Tests: `test_lockboxes.lua`, `test_box_jobs.lua`, `test_box_sync.lua`, `test_box_mail.lua`, `test_box_rows.lua`; `test_load.lua` runs the panel, window and `/ps boxes`.
- [x] Docs: README, CHANGELOG, docs/status.md, docs/protocol.md section 24, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-06: Separate synced board for lockbox jobs, not an Order kind (user choice).
- 2026-12-06: Contents go back: the rogue's mailbox panel plans a return mail with the loot (user).
- 2026-12-06: Dropdown = rogues with enough synced Lockpicking skill, online first, unknown skill shown as "?" (user).
- 2026-12-06: No accept step: the job is created by sending the mail and tracked through its states (taken, opened,
  returned). Loot is matched to boxes FIFO; fallback "open mail -> open box -> those items" (user).
- 2026-12-06: Lockpicking skill synced as an additive field (user).
- 2026-12-06: Box detection by a built-in itemID list with required skill (user).
- 2026-12-06: One job per mail, up to 12 boxes (user).
- 2026-12-06: Auto-take at the rogue's mailbox; one secure button per step: Pick lock, then Open (user).
- 2026-12-06: One history entry per box with items and copper (user).
- 2026-12-06: Return unopened button + 7-day "no progress" flag with Cancel; 30-day game mail return (user).
- 2026-12-06: Timed-out boxes: option Off / Recommend / Auto send back, with days; "auto" plans the mail, Send stays a
  click (protected-action limits, same as every other mail). Default Recommend (user asked for the option; default is
  claude's choice).

## Open questions
- Does WoW Forever have the Lockpicking skill line and `GetSkillLineInfo`? Which lockbox itemIDs/skills exist there? (needs: game)
- Does the secure `spell` action accept `target-bag`/`target-slot` for Pick Lock on Forever? (needs: game)
- Is `LOOT_OPENED` fired for an opened box, and is `GetLootSlotInfo` money readable there? (needs: game)
- Does `TakeInboxItem` from the `MAIL_INBOX_UPDATE` handler (no click) work on Forever? (needs: game)
