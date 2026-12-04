# 074 Opt-in data sharing and privacy settings: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-04 10:26 | PLAN | Feature created
- Did: scaffolded `features/074-opt-in-data-sharing-and-privacy-settings/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-04 10:28 | DECISION | Scope from the user
- Did: asked about extra privacy switches and orders in "only read"
- Result: Privacy section (user: "add it under privacy grouping"); per-kind switches, recipe-drop sharing moved into it, developer diagnostics; "only read" blocks orders
- Evidence: the user's answers, recorded in spec.md Decisions
- Next: build

## 2026-12-04 10:31 | BUILD | T1-T4 Privacy module, Sync/Communication gates, dialogs, settings, deDE
- Did: new `Core/Data/Privacy.lua`; `Core/Net/Sync.lua` (shares in every kind, WANTCAT), `Core/Net/Communication.lua`, `Core/Game/Drops.lua`, `UI/Alerts.lua` (dialogs, Privacy section), `UI/Window.lua` + `UI/OrderWindow.lua` (RequireSharing), TOC, tests/run.lua, `Locales/deDE.lua` (21 strings); dev TOC regenerated with tools/deploy.ps1
- Result: suite green; test_load now answers the question (SetSharing) after checking that a withdraw is refused
- Evidence: `luajit tests/run.lua` -> 518 passed, 0 failed (before the new test file)
- Next: tests/test_privacy.lua

## 2026-12-04 10:32 | TEST | test_privacy.lua
- Did: 5 tests: defaults and switches, only-read peer (HELLO rev 0, no SNAP/CATALOG, still reads), on later/off again, one kind held back, no shares function
- Result: all pass
- Evidence: `luajit tests/run.lua` -> 523 passed, 0 failed
- Next: docs, then the user's in-game checklist (verify.md 1-5) in the dev build; open question: also ask at login?

## 2026-12-04 11:05 | VERIFY | In-game report "cannot see the data" checked
- Did: read the dev SavedVariables (ProfessionShare-Dev.lua, written 11:00) and its backup, and the live ProfessionShare.lua
- Result: not caused by 074. The dev DB has only ever held my own character (the backup from before the session too), because the dev build syncs only with other dev clients (prefix PShareDev) and none are online. The live DB holds 8 members. The log shows the question answered "only read" at 10:46:25, then the switch true/false/true at 10:47, with no errors.
- Evidence: dev db chars(1), only my own character, now and in .bak; log lines privacy.share 10:46:25-10:47:47; live db chars(8)
- Next: implement the send-path audit fixes

## 2026-12-04 11:15 | BUILD | Send-path audit fixes (T6)
- Did: a subagent audit listed ungated sends. Fixed: `Sync.PrivacyFilter` in the Sync send function (`Core/Net/Sync.lua`); `Orders.Involves` (`Core/Data/Orders.lua`); gates in `Core/Game/MailSender.lua` recordMail and `Core/Game/MailReceiver.lua` handlePickup; RequireSharing in `UI/MailCompose.lua`, `UI/MailPanel.lua` (finish) and `UI/Window.lua` (fill, done); bug report attachment follows "diagnostics". Digests left complete (spec Non-goals).
- Result: green; the mail tests now set the sharing choice and have an only-read case each
- Evidence: `luajit tests/run.lua` -> 529 passed, 0 failed
- Next: user in-game checklist (verify.md 1-5) in the dev build; two-member check needs a second dev client or the live release

## 2026-12-04 11:20 | NOTE | Released in 2.4.0 on the user's request
- Did: version bump, changelog, release notes (user: "cleanup commit push release")
- Result: status stays verifying: verify.md checklist 1-5 (confirm dialog, refusals, page layout, two-member check) is not confirmed in game yet
- Evidence: see the release commit
- Next: user checks verify.md 1-5 with the live 2.4.0; then done
