# Lockbox sending to rogues

Status: verifying | Since version: 2.6.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
At the mailbox you can send the lockboxes in your bags to a guild rogue who can open them. The rogue takes the mail at
their mailbox, opens the boxes with one button (Pick lock, then Open), and the addon logs what each box held. When all
boxes are open, a return mail with the loot is prepared for the rogue. Both of you can follow each job, box by box.

## How to use
- Mailbox panel: two side tabs on its right edge, Order mails and Lockboxes. Lockboxes has two sub-tabs; Sending is
  open at every mailbox visit.
- Sending: your lockboxes as icons (grey = left out, coloured = included; click to toggle, up to 12 boxes), **Rogue**
  cycles through the guild's rogues (green: online, grey: too low, "?": skill not known), **Create mail**, **Send**.
  Below: the lockboxes you sent, each with a red (outgoing) or green (incoming, once the loot comes back) arrow, the
  boxes or the loot as item slots, **Details** for the history, **Cancel** after 7 days without progress.
- Opening (the rogue): the lockbox mails for you are taken out by themselves; one button walks your boxes
  (**Pick lock: <box>**, then **Open: <box>**); after the last box a return mail row (Create mail, Send; copper found is
  shown, type it into the mail's money field yourself); timed-out jobs offer **Send back**; **Return** sends unopened
  boxes back. A red count on the Opening sub-tab and the Lockboxes side tab shows the jobs waiting for you.
- Options > Mailbox: the count on the tabs (on), take lockbox mails out by themselves (on), timed-out lockboxes (never /
  offer Send back / send back by themselves, after 3..30 days, default offer after 7).
- Commands: `/ps boxes [n]` lists your jobs and opens the newest (or the n-th). Dev build: `/psd fake box [skill]`,
  `/psd fake boxtest <itemID>` (open containers as test lockboxes), `/psd fake boxprobe`.

## How it works
- Data (SavedVariables): `boxJobs[id] = { id, s, r, t, bx = {itemID, count, ...}, ev = { {k, b, t} }, lt = { {b, t, x, i, c} } }`
  (schema 10); rogue character records carry `lp` (Lockpicking). Closed jobs are pruned 30 days after their last
  entry, any job after 90 days. Local options `ui.boxTimeoutMode`, `ui.boxTimeoutDays`, `ui.boxAutoTake`, `ui.boxNotify`, `ui.mailPanelView`.
- Messages: protocol 3.3 (additive): `BOX` (one job, live), `bdig`/`bdigFrom` in HELLO, `BPUSH` (jobs the peer lacks);
  `lp` in the character record. See `docs/protocol.md` section 24. A 3.2 peer ignores all of it.
- Modules: `Core/Data/Lockboxes.lua` (box list, skill needs, rogue ranking), `Core/Data/BoxJobs.lua` (the board:
  events with an author per kind, loot entries, merge, state, FIFO matching, return plan, timeout, opening step, loot
  guard), `Core/Data/MailQueue.lua` (box and return mail jobs, pickups, untagged adoption, return planning),
  `Core/Net/Sync.lua` (BOX/BPUSH), `Core/Game/MailSender.lua` (subjects, the job on send success, `returned`),
  `Core/Game/MailReceiver.lua` (taken/done/adopt, auto-take), `Core/Game/BoxOpener.lua` (loot reading),
  `Core/Game/Api.lua` (skill, Pick Lock, bag lockboxes, loot, money), `Core/View/BoxRows.lua`, `UI/MailTabs.lua` (side tabs, badge),
  `UI/LockboxPanel.lua` (Sending/Opening), `UI/BoxWindow.lua`, options in `UI/Alerts.lua`.

## Localization
Only item ids, counts, copper, names and times are stored and sent. Box and item names come from the client's item
cache; every label goes through `addon.Text` (English and German). The mail subject keeps "ProfessionShare:" and the tag.

## Limits and known issues
- The built-in box ids and skills are classic values from memory until checked in game; a skill read from the item
  tooltip wins.
- An addon cannot attach copper: the rogue sends found gold by hand.
- `taken` is one event per job: a mail taken out in part (full bags) still counts as taken; loot matching only uses
  boxes actually in the bags, so no loot goes to the wrong job.
- Sending stays a click (Send), also for automatic returns.
- No Lockboxes filter in the Mail tab yet; jobs are listed in the mailbox panel and with `/ps boxes`.

## Changelog line
- **Lockboxes to rogues** (feature 084; protocol 3.3, schema 10): send your lockboxes to a guild rogue from the mailbox, the rogue opens them with one button, every box's loot is logged and a return mail is prepared.
