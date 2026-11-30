# 061 Mailbox order panel: spec

- Status: verifying
- Created: 2026-11-30
- Target version: next minor (1.9.0)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
At the mailbox, one panel lists the orders that need a mail from me and fills and sends mats, the crafted item or an
empty tagged mail per order with a click each, without first queuing it from the order view.

## Requirements
- R1: The panel replaces the old mail queue panel (`UI/MailPanel.lua`): same side of `MailFrame`, same orientation.
  It shows whenever the mailbox is open (with an empty text when nothing is to mail).
- R2: The panel has a collapse toggle in its title bar (collapsed = title bar with the open count only). The options
  page has "Mailbox panel starts collapsed" (`db.ui.mailPanelStartCollapsed`); each mailbox visit starts in that state.
- R3: Mails are planned automatically from the orders (`MailQueue:Sync`, no manual step):
  - mats: my live request with a claimer other than me and known reagents (first claimer by name; with several,
    a click on the row title switches to the next one while nothing was sent);
  - item: a live order I claimed whose recipe produces an item and that is not "mailed" yet.
  A complete mail already recorded on the order, or the crafter's "Mats complete", plans nothing.
- R4: Filter checkboxes on the panel (`db.ui.mailPanelFilter`, `Model.MailPanelFilter` / `Model.MailPanelJobs`):
  My requests (reagent mails), I claimed (item mails), I can craft (offers: orders of others whose recipe I know),
  All orders (offers: every live order of others), Sent (closed mails). Default: all on except All orders.
- R4b: The Orders tab rows, their right-click menu and the order window's action row have no mail actions: planning
  is always on and the panel is the only place a mail starts.
- R5: Each row shows mode, recipient, qty x label, items ready in bags / missing (with names), "partly sent",
  "not planned" for offers, and for closed rows "Sent" / "Finished" / "The crafter has all mats".
- R6: Each panel row has one button, "Create mail", which opens the compose window (`UI/MailCompose.lua`) next to the
  panel with three sections: "Mats" (the order's reagents: have / order needs), "Crafted" (its crafted item) and "Items
  to send". The recommended items (reagents for a reagent mail, the item for an item mail) start in "Items to send",
  capped by bags and need. A click (also shift-click) on a line moves it between its section and "Items to send";
  a shift-click on a bag item adds that stack (an order item counts toward its line, capped by the bags). The button
  reads "Create Empty Mail" while "Items to send" is empty, else "Create Mail" (`MailSender.FillJob(jobID, items)`
  attaches exactly the chosen items), then "Send" (`MailSender.Send` calls `SendMail(name, subject, body)` itself;
  never Blizzard's Send button, whose handler calls `SetSendMailMoney` / `SetSendMailCOD`, forbidden to addons). A form
  with gold or COD typed in is left to Blizzard's Send button. Changing the choice after Create Mail puts the attached
  items back. The window closes once the mail went out.
- R7: After a send to the row's recipient the remaining amounts drop by what was attached. A row with nothing
  remaining closes itself ("sent") and stays visible greyed until its order closes.
- R8: Per row: Finished (close although items remain; records a complete mail marked by hand on the order) and Remove
  (hides the row; planning does not bring it back while the order lives).
- R9: "Create Empty Mail" (compose window with nothing chosen): fills only recipient and tagged subject
  (`<label> [#tag]`), no items, no body. What the player attaches and sends to that recipient still counts.
- R10: One row per order and mode; orders are never bundled. A row needing more than the attachment limit fills the
  first 12 stacks; the row stays open with the rest.
- R11: Crafter side: the order window lists what came in by mail (pickup history, 050) and has "Mats complete" for an
  active claimer (not the requester). It is shared with the guild, shown in the history, gives the requester order
  news, and closes the requester's reagent row.
- R12: Nothing is filled or sent in combat, with the mailbox closed, or over items the player put in the form.

## Non-goals
- Sending uncrafted mats (Bolt -> Cloth) and the reagent tree picker: own feature later.
- Gold, tips and cash on delivery.
- Bundling several orders into one mail.

## Design
- Files touched:
  - `Core/Data/MailQueue.lua` (changed): jobs get `closed` ("sent"|"finished"|"confirmed"|"removed"), `partial`,
    `auto`; `List` (not removed), `Open`, `Close`, `Sync`, `PlannedMail`, `Candidates`, `MatsConfirmedBy`,
    `OtherClaimers`, `SetRecipient`; `ApplySent` closes instead of deleting; sanitizer keeps the new fields.
  - `Core/Game/MailSender.lua` (changed): `Planned`, `Send`, `CreateEmpty`, `Finish`, `Adopt`, `Release`; `Done`
    closes as finished; `Remove` closes as removed; a send with nothing for the job records nothing.
  - `UI/MailCompose.lua` (new, TOC after MailPanel): the compose window and the shift-click hook on `HandleModifiedItemClick`.
  - `UI/MailPanel.lua` (rewritten): rows from the planned queue + offers, collapse toggle, "Show all orders",
    Send mats / Send crafted / Send, Empty, Finished, Remove.
  - `Core/View/Model.lua` (changed): `BuildMailRows` carries closed / partial / ready / missingCount and counts bags
    only for open jobs; `MatsCompleteTarget`.
  - `UI/Window.lua` (changed): Mail tab uses the planned queue, closed rows greyed with their state; texts.
  - `UI/OrderWindow.lua` (changed): "Mats complete" button; history line for the confirmation.
  - `UI/Alerts.lua` (changed): option "Mailbox panel starts collapsed"; news text for a confirmation.
  - `Locales/deDE.lua`: new strings, stale ones removed.
- Data shape change: `db.mailQueue[character]` stays a job list; new optional job fields (old saves load unchanged).
  `db.ui.mailPanelCollapsed`, `db.ui.mailPanelStartCollapsed`, `db.ui.mailPanelShowAll`.
- Message shape change: none. "Mats complete" is an order pickup entry (`rcv`, protocol 2.11) of kind mats without
  items, written by the crafter; peers since 2.11 already accept, store and sync it.
- Pure logic lives in: `MailQueue` (planning, closing, offers), `Model`; WoW calls only in `Core/Game/*` and `UI/*`.

## Tasks
- [x] T1 (M): `MailQueue:Sync` + closed / removed / partial jobs + offers. Verify: `tests/test_mail_panel.lua`.
- [x] T2 (S): Old saves: n/a, the job list keeps its shape (sanitizer accepts the new fields). Verify: test "a saved closed job with no items loads".
- [x] T3 (S): "Mats complete" as a pickup without items; only a claimer's counts. Verify: `tests/test_mail_panel.lua`.
- [x] T4 (M): `MailSender.Send` (second click), `CreateEmpty`, `Finish`, `Adopt`. Verify: `tests/test_mail_sender.lua` + emulator + in-game.
- [x] T5 (M): `UI/MailPanel.lua` rewrite. Verify: emulator screenshot; in-game open.
- [x] T6 (S): option "starts collapsed"; Mail tab on the planned queue. Verify: `tests/test_load.lua`, in-game.
- [x] T7 (S): order window "Mats complete" + history + news text. Verify: in-game with a second member.
- [x] T8 (S): deDE, CHANGELOG, README, docs/status.md, doc.md.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: Send fails or goes to another name -> nothing counted, row stays open. Pinned by: existing sender tests (RF2 of 049) + T4.
2. RF2: Order cancelled / done by someone else -> its rows leave on the next refresh; an item still to mail survives "done". Pinned by: T1.
3. RF3: Player's own items in the form -> no fill, no empty mail, message. Pinned by: T4.
4. RF4: Old saved queue (1.8.x jobs) -> loads, nothing lost. Pinned by: T2.
5. RF5: A "Mats complete" written by someone without a claim, or a real pickup with items -> no confirmation. Pinned by: T3.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (2.11): the confirmation uses the existing pickup entry; older 2.11 peers show it as a pickup line.
- [x] Stored data: `Store.SCHEMA` unchanged; `db.mailQueue` jobs get optional fields, sanitized on load.
- [x] Trust model: a confirmation counts only from a name holding a claim on the order; names validated by `IsSafeName` in `sanitizeEntries`.
- [x] Localization: only ids and counts stored; all labels through `Text`; deDE complete (locale test).
- [x] Load order: no new file.
- [x] Packaging: no new shipped file; tests and features stay out of the zip.
- [x] Tests: `tests/test_mail_panel.lua` (9 cases), 4 new cases in `tests/test_mail_sender.lua`, 4 updated for closed jobs.
- [x] Docs: README, CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-11-30: The panel replaces the queue panel, same position/orientation at the mailbox; collapsible on the panel and "starts collapsed" in options. (user Q1)
- 2026-11-30: Rows are planned automatically from orders and closed automatically when sent; closed rows stay visible as an indicator; rows can be closed and removed by hand if planning is wrong. (user Q2)
- 2026-11-30: Default filters "I claimed" and "I can craft", plus a "Show all orders" checkbox. (user Q3)
- 2026-11-30: Send attaches everything the bags hold toward the row, like today. (user Q4)
- 2026-11-30: Partial send reduces the remaining amount; an easy "Finished" button closes the row. (user Q5)
- 2026-11-30: One row per order, no bundling. (user Q6)
- 2026-11-30: "Create empty" = recipient + subject only, for when the mats finder cannot help. (user Q7)
- 2026-11-30: Uncrafted mats with a reagent tree picker is a separate feature. (user Q8)
- 2026-11-30: Crafter side only lists what came in, with a manual "mats complete" confirmation. (user Q9)
- 2026-11-30: No gold / COD for now. (user Q10)
- 2026-11-30: User said "go ahead, implement it" without answering Q-A / Q-B; resolved by claude as below.
- 2026-11-30: Q-A: "I can craft" = offers for live orders of others whose recipe I know (the Orders tab filter of that name); my claimed requests (mats) are always planned. (claude)
- 2026-11-30: Q-B: the order view's mail icons stay; they still add a mail by hand (useful for orders not planned). (claude; reversed below)
- 2026-11-30: Sending needs a second click on the same button ("Send"), not one click with shift for fill-only: the fill runs over timers, and sending from a timer is not a click of the player. (claude, DEVIATION from the first plan)
- 2026-11-30: "Mats complete" is a reagent pickup entry without items instead of a new event kind: no protocol bump, no digest drift with older peers. (claude, DEVIATION from the first plan)
- 2026-11-30: The job list keeps its shape (closed jobs stay in it) instead of a new row-state map: no migration. (claude, DEVIATION from the first plan)

- 2026-11-30: The order view mail actions go: Orders tab row icons, right-click entries, order window action row. Planning is always on; the panel is the only mail view. The "mark mailed / handed over by hand" buttons of the order window stay (a trade is not a mail). (user)
- 2026-11-30: The panel is filterable (checkbox row instead of the single "Show all orders"). (user)
- 2026-11-30: Send was blocked in the client: clicking Blizzard's Send button from addon code runs SetSendMailMoney / SetSendMailCOD as the addon (ADDON_ACTION_FORBIDDEN, reproduced in wow-ui-sim). Send now calls SendMail directly. (user report, claude fix)

- 2026-11-30: Compose window instead of fill-on-click: "Create mail" per row opens Mats / Crafted / Items to send, shift-click in the bags adds; the panel's "Empty" button goes (the compose window makes the empty mail). (user)

## Open questions
- none
