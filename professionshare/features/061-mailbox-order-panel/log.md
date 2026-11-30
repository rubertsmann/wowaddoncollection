# 061 Mailbox order panel: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-11-30 10:46 | PLAN | Feature created
- Did: scaffolded `features/061-mailbox-order-panel/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-11-30 10:55 | PLAN | Spec written from the user's 10 answers
- Did: filled spec.md (R1-R12, T1-T8, RF1-RF5, checklist, decisions Q1-Q10 + two assumptions)
- Result: plan ready; uncrafted mats (reagent tree) split off as a separate future feature
- Evidence: features/061-mailbox-order-panel/spec.md
- Next: user answers open questions Q-A ("I can craft" filter meaning) and Q-B (order view mail icons), and confirms the two assumptions (send in one click; "mats complete" as shared event, protocol 2.12); then T1

## 2026-11-30 11:00 | DECISION | Open questions resolved by claude
- Did: user said "go ahead, implement it"; Q-A ("I can craft" = offers for orders of others whose recipe I know) and Q-B (order view mail icons stay) decided and written into spec.md Decisions
- Result: no open questions
- Evidence: spec.md Decisions
- Next: T1

## 2026-11-30 11:10 | BUILD | T1-T4 planning, closing, send, empty, finish
- Did: `Core/Data/MailQueue.lua` (Sync, PlannedMail, Candidates, MatsConfirmedBy, OtherClaimers, SetRecipient, Close, Open, closed jobs), `Core/Game/MailSender.lua` (Planned, Send, CreateEmpty, Finish, Adopt, Release); `tests/test_mail_panel.lua` new, 4 cases added and 4 updated in tests/test_mail_sender.lua / test_mail_queue.lua (closed instead of deleted)
- Result: offline suite green
- Evidence: `luajit tests/run.lua` -> 437 passed, 0 failed
- Next: T5 panel UI

## 2026-11-30 11:12 | DEVIATION | send in two clicks, confirmation as pickup, job list kept
- Did: spec.md rewritten to what is true: sending is the second click on the same button (the fill runs over timers; a send must come from the player's click); "Mats complete" is a reagent pickup without items (no protocol bump, no digest drift); closed jobs stay in the job list (no migration)
- Result: spec.md describes the built state
- Evidence: spec.md Decisions (last three)
- Next: T5

## 2026-11-30 11:20 | BUILD | T5-T8 panel, Mail tab, Mats complete, options, deDE, docs
- Did: `UI/MailPanel.lua` rewritten; `UI/Window.lua` Mail tab on the planned queue; `UI/OrderWindow.lua` Mats complete + history line; `UI/Alerts.lua` option + news text; `Core/View/Model.lua` (BuildMailRows fields, MatsCompleteTarget); deDE strings; README, CHANGELOG, docs/status.md, doc.md, verify.md
- Result: offline suite green
- Evidence: `luajit tests/run.lua` -> 437 passed, 0 failed
- Next: emulator review

## 2026-11-30 11:25 | VERIFY | emulator (wow-ui-sim v0.1.41)
- Did: ran tools/wow-sim.ps1 (copy from branch feature/040-libgamedata, the script is not on master) with evidence/sim-mailbox.lua: fake catalog, bags, 4 orders, mailbox open, window on the Mail tab
- Result: 0 Lua errors; panel shows 2 planned rows (item 2 ready; mats 22 ready / 3 missing), 1 offer (not planned, Send disabled), 1 greyed Sent row. The sim draws Blizzard's MailFrame without its text and so would the panel parented to it: the scenario anchors the panel to a stand-in over the real MailFrame. The sim's server time has a fraction, which order validation refuses: the scenario floors it. Row text overlapped the buttons: text column narrowed (-190)
- Evidence: evidence/sim-mailbox-panel.png
- Next: user reviews in the emulator (GUI mode), then the in-game checklist in verify.md; commit when the user asks

## 2026-11-30 12:05 | DEVIATION | user review: no mail actions in the order view, filters, Send blocked
- Did: user: the order view mail buttons must go (planning always on, the panel is the mail view), the panel must be filterable, and Send was blocked by the Blizzard UI. Reproduced the block in wow-ui-sim (evidence/sim-send-probe.lua): `MailSender.Send` clicked SendMailMailButton, whose handler ran SetSendMailCOD() / SetSendMailMoney() as the addon -> ADDON_ACTION_FORBIDDEN. Now Send calls SendMail(name, subject, body) itself (state "sending" until MAIL_SEND_SUCCESS / MAIL_FAILED), refuses a form with gold/COD typed in ("money"). Removed: Orders tab row icons mats/item, right-click entries, order window action row mats/item, UI.MailOrder/queueMail/mailOrder, OrderRow canMailMats/canMailItem, 12 stale deDE strings. Panel: "Show all orders" replaced by filter boxes My requests / I claimed / I can craft / All orders / Sent (`Model.MailPanelFilter`, `Model.MailPanelJobs`, db.ui.mailPanelFilter)
- Result: emulator probe after the fix: SendMail called, MAIL_SEND_SUCCESS, no forbidden event; 0 Lua errors; Orders tab without mail icons; spec.md/doc.md/verify.md/README/CHANGELOG updated
- Evidence: `luajit tests/run.lua` -> 439 passed, 0 failed; evidence/sim-mailbox-panel.png, evidence/sim-orders-tab.png
- Next: user reviews in the emulator; in-game: Send from the panel (no "blocked" message), checklist in verify.md; 055's spec R5 (order window mail actions) is superseded by this

## 2026-11-30 12:30 | VERIFY | emulator: send mats from the bags, end to end
- Did: evidence/sim-sendmats.lua: my open request (5 Bolts of Mageweave = 25 Mageweave Cloth, claimed by a crafter) with 20 + 5 cloth in the bags, plus a silk request with only half the cloth; the simulator's bag, cursor and attachment calls and the mail server are stand-ins, the addon code is real. Headless check: fill attached 4338x25, Send -> job closed "sent", order mail recorded; silk: 4 of 8 sent, job open with 4 left; no ADDON_ACTION_FORBIDDEN
- Result: found and fixed: `MailSender.Send` set "sending" after SendMail returned, so a confirmation inside the call left the panel stuck at "sending" (buttons grey); now set before the call. Test "a confirmation that arrives inside SendMail does not leave the state at sending"
- Evidence: `luajit tests/run.lua` -> 440 passed, 0 failed
- Next: user tries Send mats in the emulator window; in-game send

## 2026-11-30 13:10 | DEVIATION | compose window per mail
- Did: user: "Create mail" per row opens a window with Mats / Crafted / Items to send, recommended items preselected, click and shift-click move lines, shift-click in the bags adds, button "Create Empty Mail" / "Create Mail"; the panel's Empty button goes. New `UI/MailCompose.lua` (TOC after MailPanel; post-hook on HandleModifiedItemClick, takes bag/slot from itemLocation, hides the stack split box the same click opens), `Model.ComposeEntries/ComposeDefaultSelection/ComposeToggle/ComposeAddFromBags/ComposeView`, `MailSender.FillJob(jobID, items)`, `MailSender.StackAt`; panel rows: one "Create mail" button; Mail tab and status texts; deDE
- Result: emulator check (bags, cursor, attachments and mail server stand-ins; stand-in MailFrame now carries numTabs/selectedTab/Tabs, the tab code read them): 25 cloth preselected, shift-click adds 12 linen (capped), click removes, Create Mail attaches 4338x25, Send closes the row, no forbidden event, 0 Lua errors
- Evidence: `luajit tests/run.lua` -> 445 passed, 0 failed; evidence/sim-compose.png, evidence/sim-compose-check.lua
- Next: user reviews in the emulator; in game: shift-click a real bag item with the compose window open (the split box must not stay open), Send
