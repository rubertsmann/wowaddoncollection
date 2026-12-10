# Lockboxes at the mailbox off by default (order mails separate)

Status: verifying | Since version: 2.8.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
At the mailbox, the order mails and the lockboxes are switched on and off separately in Options > Mailbox. The order
mails panel stays on by default; the Lockboxes view (Sending, Unlocking) is off by default for every player, and while
it is off the return mail of unlocked lockboxes is not filled in by itself. The side tabs show only with both on.

## How to use
- Options > Mailbox > **Show the order mails at the mailbox** (on).
- Options > **Lockbox mail**, all off by default: **Show the lockboxes at the mailbox**, **Take lockbox mails out by
  themselves**, **Notify me: count on the tabs**, timeout for boxes not unlocked in time (**never**). Take effect at once.

## How it works
- Data (SavedVariables): `db.ui.mailOrders = false` hides the order mails; `db.ui.mailBoxes = true` shows the lockboxes.
- Messages: no change.
- Modules: `Model.MailViewOn/SetMailViewOn` (Core/View/Model.lua); MailPanel, LockboxPanel, MailTabs and
  `BoxUnlocker.FillReturnMail` check it.

## Localization
Four new UI strings, German in Locales/deDE.lua. Nothing sent.

## Limits and known issues
- Unlock logging after Pick Lock keeps running with the lockboxes off.
- Defaults flipped for existing players too: anyone who used lockboxes switches the options back on once.

## Changelog line
- Lockboxes at the mailbox off by default; order mails and lockboxes each have their own option in Options > Mailbox.
