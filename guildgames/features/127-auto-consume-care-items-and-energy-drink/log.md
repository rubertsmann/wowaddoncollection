# 127 Auto-consume care items and energy drink: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-14 21:34 | PLAN | Feature created
- Did: scaffolded `features/127-auto-consume-care-items-and-energy-drink/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-14 21:36 | PLAN | Spec filled, assumptions recorded
- Did: spec.md R1-R6, RF1-RF5, decisions (trigger = about to turn critical; 100 stack for the care group; asleep waits; drink before the Sleeping Bed)
- Result: user asked to implement directly; assumptions logged under Decisions
- Evidence: baseline `luajit tests/run.lua` -> 657 passed, 0 failed
- Next: T1-T4

## 2026-12-14 21:38 | BUILD | T1-T3 catalog, Items.AutoCare, tick hook, chat line, panel burst
- Did: `Core/Minigames/Items.lua` (energyDrink, CARE_STACK = 100, AutoCare, Fills, sanitizer clamp), `Core/Minigames/AzeCaught.lua` (live calls AutoCare before updateZones, TickResult.autoCared), `Core/Game/Catcher.lua` (chat line), `UI/AzeCaughtPanel.lua` (Panel.AutoCared), `Locales/deDE.lua`, `tests/test_auto_care.lua` (new, 6 tests), `tests/test_items.lua` (energy need, care stack, price)
- Result: green
- Evidence: `luajit tests/run.lua` -> 663 passed, 0 failed
- Next: docs, deploy

## 2026-12-14 21:39 | DOC | T4 README, CHANGELOG, doc.md; deployed
- Did: README care list, CHANGELOG Unreleased, doc.md, verify.md; `python tools/pipeline/deploy.py guildgames`
- Result: deployed: "GuildGames-Dev: 120 files, 6 written, 0 removed" (no TOC change: /reload is enough)
- Evidence: deploy output above
- Next: user runs the in-game checklist in verify.md (icon INV_Drink_04, auto use chat line and burst)

## 2026-12-14 21:45 | NOTE | Released in 1.12.0
- Did: feature commit 7a4962b, release commit ba1ba6e, tag guildgames/v1.12.0 pushed, CurseForge file 10312142
- Result: shipped; in-game checklist still open
- Evidence: build.py --check "reproducible ... sha256 3a8712691815da7473033ff8079a7f7bead6aa7d584a2a4df09b9261b9b0ff95"
- Next: user runs the verify.md in-game checklist (icon, auto-use chat line and burst, 100 stack), then status done
