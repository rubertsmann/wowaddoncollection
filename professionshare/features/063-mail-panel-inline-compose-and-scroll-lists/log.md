# 063 Mail panel inline compose and scroll lists: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-11-30 13:56 | PLAN | Feature created
- Did: scaffolded `features/063-mail-panel-inline-compose-and-scroll-lists/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-11-30 14:01 | BUILD | T1-T3 panel dropdown, scroll list, compose overlay
- Did: UI/MailPanel.lua (filter dropdown WowStyle1FilterDropdownTemplate with cycle-button fallback, MailPanel.CreateScrollArea, pooled rows in a 7-row scroll area, fixed panel height, refreshes the compose view), UI/MailCompose.lua (overlay child of the panel, Back button, Mats+Crafted scroll area 120 px, Items to send scroll area 100 px always shown, hint and button at the bottom), Locales/deDE.lua (+Back, -"{n} more on the Mail tab."), 061 doc.md, README, CHANGELOG, docs/status.md
- Result: suite green; emulator shows the dropdown, the scrolling list (13 rows) and the overlay with Corruption fully expanded
- Evidence: luajit tests/run.lua -> 452 passed, 0 failed; wow-ui-sim 0 Lua errors; evidence/sim-panel-list.png, evidence/sim-compose-overlay.png
- Next: user review in the emulator; in-game checklist in verify.md

## 2026-11-30 14:16 | BUILD | have/need as "0/16" with colour
- Did: Model.ComposeCountText (green complete, yellow part, grey none), UI/MailCompose.lua uses it on Mats/Crafted lines, deDE "have {have}, order needs {need}" removed, test added
- Result: suite green; emulator shows "0/84", "20/2" (the simulator draws only the first colour code of a string, so the count colour shows in game only)
- Evidence: luajit tests/run.lua -> 453 passed, 0 failed
- Next: user review; in-game checklist in verify.md (add: count colours)
