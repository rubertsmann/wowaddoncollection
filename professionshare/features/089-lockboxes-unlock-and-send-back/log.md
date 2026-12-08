# 089 Lockboxes: unlock and send back: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-08 23:06 | PLAN | Feature created
- Did: scaffolded `features/089-lockboxes-unlock-and-send-back/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-08 23:10 | DECISION | Rogue only unlocks and sends back
- Did: user asked for receive -> unlock -> send back, with every box mail listed for the rogue and the send-back mail created by itself; spec.md Decisions record it, plus: no protocol/schema change (an unlock is a loot entry without items/copper), unlocks found by comparing the bags after Pick Lock casts, send stays a click
- Result: spec.md R1-R8
- Evidence: user message "It should actually only be - receive boxes, unlock boxes, send back boxes ... unlock them all and automatically create a send back mail"
- Next: build T1-T6

## 2026-12-08 23:22 | BUILD | T1-T6 unlock model, return mail, BoxUnlocker, panel, texts, docs
- Did: `Core/Data/BoxJobs.lua` (RecordUnlock, MatchBox, RecordUnlocked, LockedCount, NextStep pick only, states unlocking/unlocked, ReturnPlan = boxes; loot matching removed); `Core/Data/MailQueue.lua` (SyncBoxes plans boxes, Plan attaches `sealed` boxes last); new `Core/Game/BoxUnlocker.lua` replacing `Core/Game/BoxOpener.lua` (both TOCs, Events.lua: UNIT_SPELLCAST_SUCCEEDED, MAIL_SHOW); `Core/Game/MailSender.lua` (sealed marks, texts); `Api.LootContents`/`Api.Money` removed; `Core/View/BoxRows.lua` (BoxSlots, texts, no copper); `UI/LockboxPanel.lua` (Unlocking sub-tab, Unlock button, grey locked slots), `UI/BoxWindow.lua`, `UI/Alerts.lua`, `UI/MailTabs.lua`, `UI/DevProbe.lua`, deDE; fixed the pre-existing comment-audit finding in `Core/Data/Lockboxes.lua`; README, CHANGELOG (Unreleased), docs/status.md, doc.md
- Result: built; status verifying
- Evidence: `luajit tests/run.lua` -> 612 passed, 0 failed (baseline 608 passed, 1 failed); `powershell -File tools/wow-sim.ps1 -Addon professionshare -Mode shot -Delay 4000 -NoOpen -Lua professionshare/features/089-lockboxes-unlock-and-send-back/evidence/sim-rogue-unlock.lua` -> 0 Lua errors, `evidence/sim-rogue-unlock.webp`
- Next: user deploys (`python tools/pipeline/deploy.py professionshare`, TOC changed: restart the game) and runs the in-game checklist in verify.md on a rogue

## 2026-12-08 23:38 | DEVIATION | One button per mail row instead of Unlock-all (user feedback)
- Did: each job row on the Unlocking sub-tab has one secure button: Unlock (n) (Pick Lock on that job's next locked box, `BoxJobs:NextStep(bags, me, jobID)`), then Create mail, then Send (`BoxRows.RogueAction`); the row's job gets the box it unlocked (`BoxUnlocker.Expect`, `RecordUnlocked(..., preferredJobID)`); the global Unlock button, the return-mail rows and the timed-out rows are gone (timed out shows in the row text); `MailQueue:TimedOutBoxJobs` removed (unused); 5 deDE texts added, 6 unused removed; spec R2/R3, verify, doc, README, CHANGELOG updated
- Result: emulator scene shows Unlock (1), Unlock (2), Create mail per row
- Evidence: user message "Why do we have a unlock all button - i would expect that we have a singular button on each row that does - open -> create send back mail"; `luajit tests/run.lua` -> 614 passed, 0 failed; wow-sim shot 0 Lua errors, `evidence/sim-rogue-unlock.webp`
- Next: user checks the scene in the emulator window, then deploys and runs the in-game checklist in verify.md on a rogue

## 2026-12-08 23:46 | DEVIATION | Rogue picker is a dropdown (user feedback)
- Did: `UI/LockboxPanel.lua` Sending sub-tab: the "Rogue: <name>" cycle button is a menu dropdown (WowStyle1DropdownTemplate, one radio entry per guild rogue in RankRogues order, colour as before, tooltip with the reason when the skill is too low); the cycle button stays as the fallback on clients without menu dropdowns; 1 deDE text
- Result: emulator shows the open dropdown with every rogue
- Evidence: user message "make the Rogue: \"name\" button a dropdown instead of a \"toggle through\""; `luajit tests/run.lua` -> 614 passed, 0 failed; wow-sim 0 Lua errors, `evidence/sim-sender-dropdown.lua`, `evidence/sim-sender-dropdown.webp`
- Next: user deploys and runs the in-game checklist in verify.md on a rogue
