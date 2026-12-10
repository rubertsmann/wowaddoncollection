# 099 Mailbox panel off by default: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-10 00:41 | PLAN | Feature created
- Did: scaffolded `features/099-mailbox-panel-off-by-default/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-10 00:46 | BUILD | T1-T4 option, gates, tests, docs
- Did: `Model.MailPanelOn/SetMailPanelOn` (Core/View/Model.lua); gates in UI/MailPanel.lua, UI/LockboxPanel.lua, Core/Game/BoxUnlocker.lua (FillReturnMail); checkbox in UI/Alerts.lua (Mailbox section); deDE strings; tests in tests/test_mail_panel.lua and tests/test_load.lua; README, CHANGELOG (Unreleased), docs/status.md
- Result: panel off unless switched on; offline suite green
- Evidence: `luajit tests/run.lua` -> 615 passed, 0 failed
- Next: in-game check (verify.md checklist), then release with the next ProfessionShare version

## 2026-12-10 00:52 | DEPLOY | first build to ProfessionShare-Dev
- Did: `python tools/pipeline/deploy.py professionshare` (the first build had not been deployed)
- Result: ProfessionShare-Dev: 89 files, 7 written
- Evidence: deploy output
- Next: user checks in game

## 2026-12-10 00:56 | DEVIATION | two options instead of one switch
- Did: in game the one switch hid the whole panel; the user wants order mails and lockboxes handled apart. Replaced `Model.MailPanelOn` by `Model.MailViewOn(ui, view)` / `SetMailViewOn` (Core/View/Model.lua); `db.ui.mailOrders` (on by default) and `db.ui.mailBoxes` (off by default); MailTabs.View falls back to the only view on, tabs only with both on (UI/MailTabs.lua); gates in UI/MailPanel.lua, UI/LockboxPanel.lua, Core/Game/BoxUnlocker.lua; two checkboxes in UI/Alerts.lua; deDE; tests; spec.md, README, CHANGELOG, status.md, INDEX updated; redeployed
- Result: order mails show as before, lockboxes off by default
- Evidence: `luajit tests/run.lua` -> 615 passed, 0 failed; deploy: ProfessionShare-Dev: 89 files, 7 written
- Next: in-game checklist in verify.md (needs the user, /reload)

## 2026-12-10 01:10 | DEVIATION | every lockbox option off by default, own section
- Did: user asked for auto-take off by default, then every lockbox option off and grouped. `Model.BoxAutoTakeOn/SetBoxAutoTake` (Core/View/Model.lua), MailReceiver.AutoTakeBoxes checks it; `BoxRows.NotifyOn` now true = on; `BoxJobs.TimeoutSetting` defaults to "off" (stored nil), "recommend" stored; UI/Alerts.lua: new section "Lockbox mail" (Kassetten-Post) with Show the lockboxes, auto-take, notify counts, timeout; deDE; tests test_box_rows, test_box_mail, test_mail_pickup (switches auto-take on), test_mail_panel; CHANGELOG, README, status, spec, verify, doc
- Result: all lockbox options off by default; order mails stay on
- Evidence: `luajit tests/run.lua` -> 615 passed, 0 failed; deployed to ProfessionShare-Dev
- Next: in-game checklist 1-5 in verify.md (user, /reload)

## 2026-12-10 01:05 | VERIFY | user checked in game
- Did: user reloaded the dev build and reviewed options and mailbox
- Result: "alright looks fine"; checklist 1, 2, 4 ticked in verify.md; 3 (toggle) and 5 (lockbox mail stays in the inbox) not explicitly confirmed
- Evidence: user message 2026-12-10
- Next: release 2.8.0; afterwards confirm checklist 3 and 5, then set done
