# 074 Opt-in data sharing and privacy settings: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 518 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 529 passed, 0 failed (after the send-path fixes)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | nothing shared before the choice; reading still works | test_privacy "a member who only reads announces nothing ..." | OFFLINE | suite 523 passed | pass | 2026-12-04 |
| R1 | the same with a real guild mate | checklist 4 | NOT-VERIFIED | needs a second member | open | |
| R2 | question on first open, confirm on share, back until answered | checklist 1-2 | NOT-VERIFIED | needs the user in game | open | |
| R3 | order actions refused while only reading | test_load (withdraw refused) | OFFLINE | suite 523 passed | pass | 2026-12-04 |
| R3 | request, dibs, chat refused with the chat line | checklist 3 | NOT-VERIFIED | needs the user in game | open | |
| R4 | Privacy section, switches greyed while off, per-kind effect | test_privacy "one kind held back ..." (effect); checklist 5 (page) | OFFLINE (effect) / NOT-VERIFIED (page) | suite 523 passed | open | |
| R5 | off again: peers keep the record | test_privacy "sharing turned on later ..." | OFFLINE | suite 523 passed | pass | 2026-12-04 |
| R6 | feedback still sent while only reading | test_privacy "nothing is shared before the choice ..." (Shares feedback) | OFFLINE | suite 523 passed | pass | 2026-12-04 |
| R7 | last check on send; OPUSH without my orders | test_privacy "the last check holds back ...", "... relays the others' orders but not their own", "answers scheduled while sharing ..." | OFFLINE | suite 529 passed | pass | 2026-12-04 |
| R8 | no mail or pickup recorded while only reading | test_mail_sender "a member who only reads records no mail ...", test_mail_pickup "a member who only reads records no pickup" | OFFLINE | suite 529 passed | pass | 2026-12-04 |
| R2 | question appears, choice stored, switch toggled (dev build) | dev SavedVariables log: privacy.share at 10:46:25 (share=false), 10:47:01/44/47 (true/false/true); `db.ui.privacy.share = true` | IN-GAME | ProfessionShare-Dev.lua (SavedVariables, 11:00) | pass (question + settings); confirm text not seen in evidence | 2026-12-04 |
| RF1 | WANT / WANTCAT unanswered | test_privacy "a member who only reads ..." | OFFLINE | suite 523 passed | pass | 2026-12-04 |
| RF2 | on later -> pulled; off -> kept | test_privacy "sharing turned on later ..." | OFFLINE | suite 523 passed | pass | 2026-12-04 |
| RF3 | rep off: no rrev / REP, char still shared | test_privacy "one kind held back ..." | OFFLINE | suite 523 passed | pass | 2026-12-04 |
| RF4 | broken / unknown switch values | test_privacy "nothing is shared before the choice ..." | OFFLINE | suite 523 passed | pass | 2026-12-04 |
| RF6 | scheduled SNAP held back after switching off | test_privacy "answers scheduled while sharing ..." | OFFLINE | suite 529 passed | pass | 2026-12-04 |
| RF7 | newcomer gets only the others' order | test_privacy "... relays the others' orders but not their own" | OFFLINE | suite 529 passed | pass | 2026-12-04 |
| RF8 | mail / pickup while only reading | test_mail_sender, test_mail_pickup (only read cases) | OFFLINE | suite 529 passed | pass | 2026-12-04 |
| RF5 | refused action changes nothing | test_load "only read: withdraw refused" | OFFLINE | suite 523 passed | pass | 2026-12-04 |

## In-game checklist (things only the user can do)
- [ ] 1. Dev build (`/psd`, fresh choice in its own DB): open the window. The question appears with "Share my data" /
      "Only read"; Escape does not close it.
- [ ] 2. "Share my data" -> the confirmation ("cannot be deleted") -> Share: chat line. `/reload`, open again: no question.
- [ ] 3. Settings -> Privacy -> untick "Share my data with my guild": chat line, the sub-switches turn grey. Try "Request"
      on a recipe, a claim, order chat and Dibs: each prints the "Only read" line and changes nothing.
- [ ] 4. With a second member: while you only read, their client does not get your newer record (`/psd comm` or the
      Professions table on their side); after you turn sharing on, it appears within a minute.
- [ ] 5. The Privacy page shows the switches indented under the main switch; "Recipe drops" no longer has the share switch.

## Accepted gaps
- none yet
