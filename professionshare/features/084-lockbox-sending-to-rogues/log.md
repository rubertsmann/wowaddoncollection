# 084 Lockbox sending to rogues: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-06 20:18 | PLAN | Feature created
- Did: scaffolded `features/084-lockbox-sending-to-rogues/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-06 20:25 | PLAN | Spec written from 10 user answers
- Did: filled `spec.md`: R1-R13 + R11a (timeout option), design (separate synced board `BoxJobs`, protocol 3.3 additive, schema 10), tasks T1-T12, review focus RF1-RF5, decisions
- Result: plan ready for review; 4 open questions need the game (Lockpicking skill line, secure Pick Lock on a bag slot, LOOT_OPENED for boxes, TakeInboxItem without click)
- Evidence: n/a (plan only)
- Next: user reviews spec.md; then check the open questions in game (or a quick probe), then T1 + T2 tests first

## 2026-12-07 14:30 | DECISION | Implementation started on the user's "implement the feature"
- Did: took "implement the feature" as approval of the spec and its open questions; the game-only questions stay open and are checked by a T0 probe before T8/T9 are trusted
- Result: status planned -> in-progress
- Evidence: user message "implement the feature"
- Next: pure layers first (T1-T5, T11a), then the client parts

## 2026-12-07 14:31 | DEVIATION | R8 fallback is an adopted job, box list from memory
- Did: the fallback "open mail -> open box -> those items" is built as `BoxJobs:Adopt`: an untagged mail with lockboxes the rogue takes becomes a job of the rogue with only a `taken` event (sender = the mail's sender), so FIFO matching (`MatchLoot`) covers both cases with one rule; the built-in box ids and skills (`Core/Data/Lockboxes.lua`) are the classic values from memory (the WoW Forever guide refused automated reading, the wiki has no ids); `Lockboxes.Learn` lets a skill read from the item tooltip win
- Result: spec R8 and the design list updated
- Evidence: Core/Data/BoxJobs.lua `Adopt`, Core/Data/Lockboxes.lua `REQUIRED_SKILL`
- Next: verify every box id and skill in game (verify row R1)

## 2026-12-07 14:32 | BUILD | T1-T4, T11a (pure): Lockboxes, BoxJobs, Store schema 10, lp
- Did: new `Core/Data/Lockboxes.lua` (box list, RequiredSkill, CanOpen, RankRogues), `Core/Data/BoxJobs.lua` (create, adopt, events with author per kind, loot, sanitize, merge, State, Remaining, ReturnPlan, MatchLoot FIFO, TimedOut, List, Digest/Missing, Prune, SanitizePersisted); `Core/Data/Store.lua` schema 10 + migration 9 -> 10, `boxJobs` in withAllTables/Clean/SanitizePersisted/CanonicalizeStoredNames, `lp` on rogue records; both TOCs and `tests/run.lua` load the new files after MailQueue; `tests/test_craft_cooldowns.lua` now expects the current schema after migration
- Result: pure layer complete
- Evidence: `luajit tests/run.lua` -> 587 passed, 0 failed (tests/test_lockboxes.lua, tests/test_box_jobs.lua)
- Next: T5 protocol

## 2026-12-07 14:33 | BUILD | T5 protocol 3.3: BOX, BPUSH, bdig, lp
- Did: `Core/Net/Sync.lua` boxJobsHelloHook (bdig/bdigFrom -> BPUSH), handlers BOX/BPUSH, SuppressPushedBoxJobs, CanonicalBoxJob, privacy (BOX = orders kind, BPUSH keeps others' jobs), `sync:BroadcastBoxJob`; `Core/Net/Communication.lua` BOX is a priority type; `Core/Base/Init.lua` PROTOCOL_MINOR 3 (tests/run.lua too); `docs/protocol.md` section 24
- Result: offline sync of lockbox jobs works between 3.3 peers; a 3.2 peer is never pushed jobs and keeps its orders
- Evidence: `luajit tests/run.lua` -> 593 passed, 0 failed (tests/test_box_sync.lua: live BOX, bdig -> BPUSH, 3.2 peer, forged BOX, privacy, push suppression)
- Next: client side: T6 Api, T0 probe, T7 sender UI, T8 auto-take, T9 opener, T10 return mail, T11 list/window, T12 locales/docs

## 2026-12-07 14:51 | BUILD | T6-T12: client side, UI, options, locales, dev tools
- Did: `Core/Data/MailQueue.lua` box and return mail jobs (BoxMailJob, ReturnMailJob, SyncBoxes, TimedOutBoxJobs, ApplyBoxPickup, UntaggedBoxTotals, TakeKey, AdoptBoxPickup); `BoxJobs:Create` takes the id the tag was made from, `TimeoutSetting`/`SetTimeout`, `NextStep`, `IsBoxLoot`; `MailSender` lockbox subjects and bodies, the job on send success, `returned`, `PlanBoxReturns`; `MailReceiver` taken/done/adopt and auto-take with a bag-space stop; new `Core/Game/BoxOpener.lua` (box use armed from the button and UseContainerItem hooks, loot read on LOOT_OPENED, money delta and box count on LOOT_CLOSED); new `Core/View/BoxRows.lua`, `UI/LockboxPanel.lua` (secure Pick lock/Open macro button through SecureDock), `UI/BoxWindow.lua` and `/ps boxes`; options in `UI/Alerts.lua`; Events/Communication wiring (board, BOX broadcast, prune); 59 deDE strings; `/psd fake box`, `/psd fake boxprobe` (the T0 probe for the open game questions)
- Result: built; spec status in-progress -> verifying; verify.md filled (R1-R13, RF1-RF5, 8 in-game steps)
- Evidence: `luajit tests/run.lua` -> 607 passed, 0 failed (baseline at HEAD 85ff726: 565); test_load caught `panel.stepTop` nil in the dock anchor before the first refresh, fixed
- Next: user runs the in-game checklist in verify.md, starting with `/psd fake boxprobe` on a rogue

## 2026-12-07 14:51 | DEVIATION | taken per job, no Mail tab filter, options in 3..30 days
- Did: `taken` stays one event per job, so a mail taken out in part (full bags) counts as taken; loot matching only uses boxes really in the bags, so nothing is misattributed (RF4 still stops and says so); the jobs list lives in the mailbox panel and `/ps boxes`, not as a Mail tab filter (R13); the options days button cycles 3, 5, 7, 10, 14, 30 (stored range 1..30)
- Result: doc.md "Limits and known issues" names all three
- Evidence: Core/Game/MailReceiver.lua `AutoTakeBoxes`, UI/LockboxPanel.lua, UI/Alerts.lua
- Next: ask the user whether a Mail tab filter is still wanted after trying the panel

## 2026-12-07 15:41 | DEVIATION | Lockboxes as a side tab, boxes as icons (user feedback)
- Did: after the user's first in-game try (box selection worked) the lockbox panel is no longer a panel under the order panel but a second view of the mailbox panel, switched by spellbook-style side tabs on its right edge (new `UI/MailTabs.lua`, `db.ui.mailPanelView`); the boxes are an icon grid (count, tooltip with the skill, grey and faded while left out, coloured with a glow once included); `/psd fake boxtest <itemID>` lets openable containers stand in for lockboxes so the loot logging is testable without a rogue who can pick locks
- Result: spec R1 and verify step 2 updated
- Evidence: user message "switch the text display of the box with a rendered icon display ... tabbed alternative view to the postbox with the flaps on the right side"; `luajit tests/run.lua` -> 607 passed, 0 failed (test_load switches to the lockbox tab and back); deployed to ProfessionShare-Dev (TOC changed: game restart)
- Next: user restarts the game and checks the tabs and icons at a mailbox, then `/psd fake boxtest <itemID>` for the opening path

## 2026-12-07 16:01 | TEST | Emulator scene of the rogue's Lockboxes tab
- Did: `evidence/sim-rogue.lua` (wow-ui-sim): me as a rogue at the mailbox, Lockboxes tab, a half-opened job, a fully opened one with its return mail, one past the timeout, one I sent, five boxes in the bags, the Details window; fixed what it showed: the return row lost its copper (`x and f()` keeps one value), job texts were cut at a fixed width (now up to the leftmost button), "1 days ago" -> "1 day ago"
- Result: 0 Lua errors in the emulator; the screenshot shows the icon row, Rogue/Create/Send, "Open: Iron Lockbox", "Return mail to Annabell +43s 55c", the timed-out row, four job rows, the history window
- Evidence: `powershell -File tools/wow-sim.ps1 -Addon professionshare -Mode shot -NoOpen -Lua professionshare/features/084-lockbox-sending-to-rogues/evidence/sim-rogue.lua`; `luajit tests/run.lua` -> 607 passed, 0 failed
- Next: user reviews the scene in the emulator window, then the in-game checklist

## 2026-12-07 16:09 | DEVIATION | Lockbox rows: direction arrow and item slots (user feedback)
- Did: every row of the Lockboxes tab (return mails, timed-out jobs, my jobs) shows a direction arrow (red pointing right = going out from me, green pointing left = coming in), the other member over the state, and the items as bag-style slots with counts and item tooltips instead of item text; a job shows its boxes while they travel to the rogue and the loot (with the gold found) once it comes back, so the arrow turns around (`BoxRows.Build` direction/slots/copper, `BoxRows.Slots`)
- Result: emulator screenshot shows the arrows and slots; spec R13 describes it
- Evidence: user message "display icons similar to like a bag view instead of text - red arrow for outgoing and green arrow for incoming"; `luajit tests/run.lua` -> 608 passed, 0 failed (test_box_rows: the arrow and slots follow what moves); `evidence/sim-rogue.lua` 0 Lua errors
- Next: user reviews in the emulator window or in game (/reload)

## 2026-12-07 16:18 | DEVIATION | Sending / Opening sub-tabs, rogue notifications (user feedback)
- Did: the Lockboxes tab has two sub-tabs, Sending (box icons, rogue, Create/Send, lockboxes I sent; open at every mailbox visit) and Opening (notify toggle, the opening button, return mails, timed-out jobs, lockboxes sent to me); a red count badge on the Opening sub-tab and the Lockboxes side tab shows the jobs waiting for me as the rogue (`BoxRows.RogueTodo`: sent, taken, opening, opened, unopened), switchable in the Opening tab and in Options > Mailbox (`db.ui.boxNotify`, on by default); a gold bar marks the sub-tab shown; fixed `x and false or nil` (always nil) in the new notify setter and in the auto-take option, which could not be switched off
- Result: emulator screenshots of both sub-tabs, badge 3 on both tabs
- Evidence: user message "make it a sub tab on the lockbox menue and default sending is open ... the rogue can see notification on the tabs and flaps but can also toggle to subscribe to them"; `luajit tests/run.lua` -> 609 passed, 0 failed (test_box_rows: the rogue's count, notify setting); `evidence/sim-rogue.lua` 0 Lua errors
- Next: user reviews in the emulator or in game (/reload); pre-existing: UI/Alerts.lua "Search the buy list when I open the auction house" uses the same `and false or nil` and likely cannot be switched off (not part of 084)

## 2026-12-07 16:22 | DOC | Release 2.6.0
- Did: the notify toggle moved out of the Opening sub-tab (it stays in Options > Mailbox, user request); version 2.6.0 in the TOC, Init.lua, CHANGELOG, RELEASE_NOTES, features/INDEX.md, docs/status.md, spec and doc.md (How to use rewritten for the tabs)
- Result: released as 2.6.0 on the user's request with the in-game checklist still open (status stays verifying)
- Evidence: user message "move the notification checkbox to the seettings appart from that everything looks fine - cleanup commit release push"; `luajit tests/run.lua` -> 609 passed, 0 failed
- Next: user runs the in-game checklist in verify.md on 2.6.0 (rogue with Pick Lock for steps 1 and 5)

## 2026-12-08 23:22 | NOTE | Opening and loot logging replaced by 089
- Did: the rogue's side (R7 Open step, R8 loot entries, R9 loot return mail, BoxOpener) is replaced by feature 089: the rogue only unlocks the boxes and mails them back
- Result: R7-R9 rows of this verify.md no longer apply; checks continue in 089's verify.md
- Evidence: features/089-lockboxes-unlock-and-send-back/spec.md
- Next: run the remaining 084 rows (sending, auto-take, timeout) together with 089's checklist
