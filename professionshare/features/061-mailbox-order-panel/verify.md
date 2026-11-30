# 061 Mailbox order panel: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 424 passed, 0 failed (055 changes in the tree)
Result after work:    `luajit tests/run.lua` -> 445 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | panel next to the mailbox | wow-ui-sim (v0.1.41, Forever UI) with fake orders and bags, panel anchored to a stand-in lying over the real MailFrame (the sim draws MailFrame without its text) | READ-ONLY (emulator) | evidence/sim-mailbox-panel.png, 0 Lua errors | ok in the emulator; in-game open | 2026-11-30 |
| R2 | collapse toggle + option | code; emulator shows the toggle | NOT-VERIFIED | | in-game | |
| R3 | planning from orders | "mail panel: my claimed request plans mats, my claim plans the item, nothing else", "... follows the claim ...", "several crafters ..." | OFFLINE | 437 passed | pass | 2026-11-30 |
| R4 | filter boxes | "mail panel: offered orders are the ones I can craft, all live ones with show all", "mail panel: the filter defaults to all on but All orders; each box hides its rows"; emulator screenshot | OFFLINE | 439 passed; evidence/sim-mailbox-panel.png | pass | 2026-11-30 |
| R4b | no mail actions in the order view | tests/test_buy_list.lua "order rows carry no mail actions", tests/test_load.lua (UI.MailOrder gone); emulator Orders tab | OFFLINE | 439 passed; evidence/sim-orders-tab.png | pass | 2026-11-30 |
| R5 | row content | emulator screenshot (ready/missing, not planned, Sent) | READ-ONLY (emulator) | evidence/sim-mailbox-panel.png | ok | 2026-11-30 |
| R6 | fill, then Send | "mail sender: Send calls SendMail itself (not Blizzard's button), only for a filled mail, once", "gold or COD typed into the form is left to Blizzard's Send button"; emulator probe: before the fix ADDON_ACTION_FORBIDDEN SetSendMailCOD() / SetSendMailMoney(), after it SendMail called + MAIL_SEND_SUCCESS, no forbidden event | OFFLINE | 439 passed; evidence/sim-send-probe.lua | pass; in-game send open | 2026-11-30 |
| R7 | partial / auto close, closed stays | "a partly sent job keeps the rest ...", "a sent job stays closed until its order closes ..." | OFFLINE | 437 passed | pass | 2026-11-30 |
| R8 | Finished / Remove | "mail sender: Finish closes the job ...", "... a removed job is not planned again" | OFFLINE | 437 passed | pass | 2026-11-30 |
| R6b | compose window | tests/test_mail_compose.lua (4 cases), "a fill with chosen items attaches exactly those"; emulator check evidence/sim-compose-check.lua: 25 cloth preselected, shift-click on bag 0 slot 4 adds 12 linen (capped), click removes it, Create Mail attaches 4338x25, Send -> closed sent, no forbidden event | OFFLINE | 445 passed; evidence/sim-compose.png | pass; real bag shift-click in game open | 2026-11-30 |
| R9 | empty mail | "mail sender: an empty mail has name and tagged subject only; what the player attaches counts" | OFFLINE | 437 passed | pass | 2026-11-30 |
| R10 | 12 attachment limit | existing "mail queue" plan tests (limit) | OFFLINE | 437 passed | pass | 2026-11-30 |
| R11 | Mats complete | "the crafter's mats complete closes my reagent job ...", "a confirmation by someone without a claim does not count" | OFFLINE | 437 passed | pass offline; two clients open | 2026-11-30 |
| R12 | guards | "an empty mail is refused over items the player put in", existing combat/closed tests | OFFLINE | 437 passed | pass | 2026-11-30 |
| RF1 | failed / other-name send | existing "a mail to someone else does not count for the job" | OFFLINE | 437 passed | pass | 2026-11-30 |
| RF2 | order closed elsewhere | "a sent job stays closed until its order closes ..." | OFFLINE | 437 passed | pass | 2026-11-30 |
| RF3 | player's items in form | "an empty mail is refused over items the player put in ..." | OFFLINE | 437 passed | pass | 2026-11-30 |
| RF4 | old saves | "a saved closed job with no items loads; a bad close kind is dropped" | OFFLINE | 437 passed | pass | 2026-11-30 |
| RF5 | fake confirmation | "a confirmation by someone without a claim does not count" | OFFLINE | 437 passed | pass | 2026-11-30 |

## In-game checklist (things only the user can do)
- [ ] Open a mailbox with a claimed request of yours: the panel sits right of the mailbox, the reagent row lists ready/missing.
- [ ] Send mats: first click fills the Send Mail tab, button reads "Send"; second click sends; row turns grey "Sent" (or stays with the rest).
- [ ] Empty: only name and subject `... [#xxxxxx]` are filled; attach by hand, send: the row's remaining amount drops.
- [ ] Collapse toggle; Options > Mailbox > "Mailbox panel starts collapsed" applies on the next mailbox visit.
- [ ] Two members: crafter clicks "Mats complete" in the order window; the requester's reagent row turns "The crafter has all mats" and they get order news.

## Accepted gaps
- none yet
