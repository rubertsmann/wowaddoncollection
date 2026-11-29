# 058 Final Trap: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-11-29 08:49 | PLAN | Feature created
- Did: scaffolded `features/058-final-trap/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-11-29 08:53 | DECISION | design approved
- Did: spec.md filled from the user's answers (gift for everyone once, town check command)
- Result: R1-R10, T1-T6
- Evidence: spec.md Decisions
- Next: tests first

## 2026-11-29 08:53 | TEST | T1 tests fail first
- Did: 	ests/test_items.lua Final Trap + gift tests
- Result: fail before the code
- Evidence: `tests/test_items.lua:174: the entry` / `attempt to call field 'ClaimGift' (a nil value)` (278 passed, 2 failed)
- Next: T2-T4

## 2026-11-29 08:53 | BUILD | T2-T5 Final Trap, gift, trapcheck, texts
- Did: Core/Minigames/Items.lua, Core/Minigames/AzeCaught.lua, Core/Game/Api.lua, Core/Game/Catcher.lua, UI/CatchItems.lua, Locales/deDE.lua, 	ests/test_load.lua (UI block), README, CHANGELOG, doc.md, verify.md
- Result: all offline rows pass
- Evidence: `luajit tests/run.lua` -> `280 passed, 0 failed`
- Next: BLOCKED on the user: /ggd caught trapcheck in a town on a guard, the faction leader, a neutral NPC and a monster; check the icon line; /ggd gift twice (verify.md in-game checklist). Deploy with powershell tools/deploy.ps1 first.

## 2026-11-29 09:09 | VERIFY | town check read from the dev SavedVariables
- Did: read the `caught.trapcheck` journal lines (08:57-09:03) of the user's check near Booty Bay
- Result: faction rule, no-fight and world-boss tiers behave as designed; `hostile=nil` for units I cannot attack -> bug B006 (fixed); players refused by the creature-GUID check (now tested)
- Evidence: verify.md rows R4, R9, R11
- Next: release cleanup

## 2026-11-29 09:09 | DEVIATION | trapcheck removed
- Did: `/gg caught trapcheck` taken out of `Core/Game/Catcher.lua`, test_load, README, CHANGELOG; spec R9 marked removed, R11 added
- Result: the helper was only for the town check, and its verdicts ignored players, the dead and the hostile flag
- Evidence: `luajit tests/run.lua` -> `281 passed, 0 failed`
- Next: release 0.18.0; in game: the icon, `/gg gift` twice, a trap on a friendly NPC (verify.md checklist)

## 2026-11-29 09:12 | DONE | in-game checks passed
- Did: user checked the Shop icon, `/gg gift` twice and a trap on a friendly NPC
- Result: all pass; verify.md has no open rows
- Evidence: user: "it shows up in the shop gg gift doesnt happen twice trap was tried on a friendly didnt work"
- Next: none
