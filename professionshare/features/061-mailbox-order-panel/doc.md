# Mailbox order panel

Status: built, in-game check open | Since version: next release | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
At a mailbox, a panel to the right of the mail window lists every mail your orders need, already planned: the
reagents for your requests a crafter claimed, the crafted item for orders you claimed. Orders of others you can craft
are offered too. One click fills a mail from your bags, the next click sends it. Sent mails stay greyed in the list
until their order closes, so you see what is still open.

## How to use
- Open a mailbox. The panel "Order mails (n open)" lists the rows; the - / + top left collapses it.
- **Create mail** on a row opens the compose view over the panel's list (Back returns; since 063): **Mats** (the order's reagents, with what you
  have and what the order needs), **Crafted** (its crafted item) and **Items to send**. What the mail is for is already
  in Items to send. Click a line to move it in or out; shift-click an item in your bags to add that stack.
- The button reads **Create Empty Mail** while nothing is chosen (only recipient and tagged subject: attach by hand),
  else **Create Mail** (attaches exactly the chosen items), then **Send**. What was missing stays on the row.
- Check icon = **Finished** (nothing more to send; tells the guild). Cross = **Remove** (hide; not planned again).
- Several crafters on your request: click the row's title to switch to the next crafter (before anything is sent).
- Filter dropdown "Show: n/5" (since 063; checkboxes before): **My requests** (reagent mails), **I claimed** (item mails), **I can craft** (offers for orders you
  know the recipe of), **All orders** (offers for every open order), **Sent** (greyed closed mails).
- Mails are only started here: the Orders tab and the order window have no mail actions any more.
- Crafter: the order window has **Mats complete** when you have all reagents or need no more; the requester's
  reagent row closes and they get order news.
- Options > Mailbox > "Mailbox panel starts collapsed".

## How it works
- `MailQueue:Sync(store, orders, me)` runs at every refresh: adds a job per planned mail (`auto`), closes reagent jobs
  once a crafter confirmed, drops jobs of cancelled orders (and of done orders, except an item still to mail), drops
  closed jobs whose order is gone, re-plans an untouched reagent job when its crafter withdrew.
- Jobs are closed, not deleted: `closed` = sent | finished | confirmed | removed. Removed jobs are hidden and block
  re-planning while the order lives.
- `MailSender.Send()` calls `SendMail(name, subject, body)` from the form, from the player's click. Not Blizzard's
  Send button: its handler calls `SetSendMailMoney` / `SetSendMailCOD`, which the client forbids to addons. A form with
  gold or COD is left to Blizzard's button. The `SendMail` hook and `MAIL_SEND_SUCCESS` count what the mail carried.
- "Mats complete" = an order pickup entry (`rcv`) of kind mats without items, by a claimer. No protocol change.
- Local data: `db.mailQueue[character]` (job list), `db.ui.mailPanelCollapsed`, `mailPanelStartCollapsed`,
  `mailPanelFilter`.

## Limits and known issues
- The list scrolls (fixed height, since 063); the Mail tab lists the same mails.
- Uncrafted mats (cloth instead of bolts) are not offered yet (separate feature).
- The emulator (wow-ui-sim) draws Blizzard's mail window without text; the review scene anchors the panel to a
  stand-in frame over it.

## Changelog line
- Mailbox order panel: the mails your orders need are planned by themselves and listed next to the mailbox; Send mats /
  Send crafted fill and send in two clicks, Empty prepares name and subject, Finished / Remove per mail; sent mails stay
  greyed until the order closes. Crafters confirm "Mats complete" in the order window.
