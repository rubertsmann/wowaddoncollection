# 113 Sleeping bed trinket: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 14:48 | PLAN | Feature created
- Did: scaffolded `features/113-sleeping-bed-trinket/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 14:48 | PLAN | spec written
- Did: spec.md filled (R1-R7, T1-T4, RF1-RF5): new kind trinket with its own slot, Sleeping Bed auto-sleeps a companion when its energy turns critical
- Result: plan ready, open questions on names, trigger level, price, slot
- Evidence: features/113-sleeping-bed-trinket/spec.md
- Next: get the user's answers, record them under Decisions, then T1

## 2026-12-11 15:25 | DECISION | user answers
- Did: names Sleeping Bed / Schlafsack, group Trinkets / Schmuckstücke, trigger critical, price 700, own slot, icon accepted; recorded in spec.md Decisions
- Result: plan approved
- Evidence: spec.md Decisions
- Next: T1

## 2026-12-11 15:25 | BUILD | T1-T4 trinket slot, AutoSleep, UI, texts
- Did: Core/Minigames/Items.lua (group, kind, Worn/Wear/TrinketActive, EFFECTS.trinket, sanitize, catalog entry); Core/Minigames/AzeCaught.lua (startSleep shared with Care, AutoSleep, Tick busy param, autoSlept result, bedDone sanitize, reset); Core/Game/Catcher.lua (passes Duels.Busy, chat line); UI/ShopView.lua (slot header, Put on / Take off); UI/AzeCaughtPanel.lua (Panel.AutoSlept burst); Locales/deDE.lua; README.md; CHANGELOG.md
- Result: done
- Evidence: luajit tests/run.lua -> 601 passed, 0 failed
- Next: in-game checklist in verify.md

## 2026-12-11 15:25 | DEVIATION | duel check passed in
- Did: AzeCaught cannot read Duels (client module, the module-guard convention test failed on a guard); Catcher passes Duels.Busy() as Tick's third argument instead
- Result: spec Design updated
- Evidence: test_store_and_locale "no guard on another addon module" passes
- Next: in-game checklist in verify.md
