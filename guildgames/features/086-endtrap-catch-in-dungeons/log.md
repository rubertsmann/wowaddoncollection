# 086 Endtrap (catch in dungeons): log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-08 11:45 | PLAN | Feature created
- Did: scaffolded `features/086-endtrap-catch-in-dungeons/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-08 11:50 | PLAN | Spec written
- Did: spec.md filled in: goal, R1-R9, design, T1-T6, review focus, checklist. Read 031 (dungeon block), 058 (Final Trap)
  and RotationHelperExtreme's `docs/api-findings.md` "Unit identity" (target GUID readable in dungeons, in and out of combat).
- Result: plan ready. The data run (T1 probe, T2 user run) comes before the trap code. Item details (price, stack, DE
  name, icon, raids) are open questions for the user.
- Evidence: n/a
- Next: get the user's answers to the open questions, then build T1 (probe) and ask for the T2 dungeon run.

## 2026-12-08 12:05 | DECISION | Item details from the user
- Did: asked price, instances, hidden classification, name/icon.
- Result: 10000 AzeCoin, one owned; dungeons and raids; classification as read, hidden -> `worldboss`; DE "Endfalle",
  icon INV_Misc_Gem_Amethyst_02. Written in spec.md Decisions, R2 and R7.
- Evidence: user answers in chat
- Next: T1 probe

## 2026-12-08 12:20 | BUILD | T1 dungeon probe
- Did: `Core/Game/Api.lua` `Api.ProbeRead`, `Api.ProbeUnit(unit, inCombat)` (exists, guid prefix, npc, name, level,
  classification, creatureType, canAttack, tapDenied, dead, faction, threat, health, healthMax, nameplate, interact3/4
  only out of combat, instance); `Core/Game/Catcher.lua` `/ggd caught dungeonprobe` (adds the look via
  `Catcher.CaptureDisplay`, journal area `caught.dungeon.probe`, name in chat only); `tests/test_load.lua` probe test +
  dev command smoke. First version drove a model frame itself: the model guard refused it, so it now reuses
  CaptureDisplay. Deployed the dev copy.
- Result: suite green. Note: another session has B016/B017 edits in the same files; they were left untouched.
- Evidence: `luajit tests/run.lua` -> `378 passed, 0 failed`; deploy: "GuildGames-Dev: 79 files, 6 written, 0 removed"
- Next: BLOCKED on T2 (below)

## 2026-12-08 12:22 | BLOCKED | T2 dungeon data run
- Did: n/a
- Result: needs the user in a dungeon: `/reload`, then `/ggd caught dungeonprobe` on an un-pulled enemy, on an enemy in
  combat, and on a boss.
- Evidence: n/a
- Next: read the journal from SavedVariables (`caught.dungeon.probe` lines), write `evidence/probe.md`, decide range
  (R6) and classification (R7), then T3 tests first.
