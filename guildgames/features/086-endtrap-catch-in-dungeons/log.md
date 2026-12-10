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

## 2026-12-08 21:33 | BUILD | T3-T5 Endtrap built before the data run
- Did: user asked to build it now and check it in a dungeon. Tests first (tests/test_items.lua: 2 Endtrap tests,
  failed before the code); Core/Minigames/Items.lua (entry trapEnd, `dungeon` field, TargetClassification, TrapRefusal
  "instance"/"range"), Core/Minigames/AzeCaught.lua (TrapCatch records the dungeon classification), Core/Game/Api.lua
  (`classificationKnown`, `Api.EnemyInRange`), Core/Game/Catcher.lua (UseTrap in instances, texts "hidden"/"range",
  one dungeon line for rope and traps; ResetEffectPins), UI/CatchItems.lua (instance flag), Locales/deDE.lua, README,
  CHANGELOG, doc.md; tests/test_load.lua dungeon block (UseTrap with the whole addon).
- Result: the test_load block found a real bug: `instance and Api.EnemyInRange(unit) or nil` turned "out of range"
  (false) into nil; fixed. It also showed why `load: all TOC files ...` (rope landing pin) failed about 1 in 5: the
  effect pins are built once, and an earlier catch or slip in the run had built them with plain stubs; the test now
  resets them (`Catcher.ResetEffectPins`).
- Evidence: `luajit tests/run.lua` -> `400 passed, 0 failed` (repeated runs, see below)
- Next: deploy the dev copy; T6 and T2 in one dungeon visit (verify.md checklist, needs the user); then the
  api-findings row and any tightening of range/classification from the probe data

## 2026-12-08 23:12 | VERIFY | T2 probe out of combat, T6 step 1 failed
- Did: read the dev journal after the user's dungeon visit; results in `evidence/probe.md`.
- Result: out of combat the GUID and the name are secret, so there is no NPC id; classification, level, dead,
  tapDenied, canAttack, interact4 and the display id (11266, through the hidden model) are readable. Every Endtrap use
  was refused "hidden" (user: the item only shows, using it says the client hides the enemy). The design assumption
  "the GUID stays readable" is wrong: the catch, the collection, the companion and the sync are keyed by NPC id + name.
- Evidence: GuildGames-Dev.lua journal `caught.dungeon.probe` 23:11:05, `caught.trap.refused reason=hidden` x3
- Next: the user decides how a dungeon catch is identified without an NPC id (see the chat options); then DECISION

## 2026-12-08 23:16 | BUILD | probe extended with identity reads
- Did: the user asked what else the client shows. `Api.ProbeUnit` now also reads sex, family, power type, raid icon,
  UnitIsBossMob, instance name and id, boss1 (exists, name, NPC id), C_TooltipInfo.GetUnit (guid, lines 1-2) and an
  own hidden tooltip (lines 1-3); `/ggd caught dungeonprobe` adds the model file id and the last ENCOUNTER_START
  (dev build only). `tests/test_model_view.lua` allows the tooltip's SetUnit and the probe's model-file read.
- Result: dev copy deployed (2 files written).
- Evidence: `luajit tests/run.lua` -> `400 passed, 0 failed`
- Next: the user runs `/ggd caught dungeonprobe` in a dungeon on an un-pulled enemy, an enemy in combat and a boss;
  then choose how a dungeon catch is identified

## 2026-12-08 23:21 | VERIFY | T2 extended probe: no identity readable
- Did: read the three extended probes from the dev journal into `evidence/probe.md`.
- Result: every read that names the creature is secret (GUID, name, both tooltip sources) and the look was missing
  this time; readable are level, rank, dead, tapped, attackable, range, threat, power type and the instance. No boss
  was probed (boss1 false, no encounter). An Endtrap catch of a specific creature is not possible on this client.
- Evidence: GuildGames-Dev.lua journal `caught.dungeon.probe` 23:20:53, 23:20:58, 23:21:03
- Next: the user decides: shelve the Endtrap, or a different design (a trophy per dungeon instead of a creature)

## 2026-12-08 23:27 | VERIFY | T2 boss probe: the encounter names the boss
- Did: read the three boss probes (23:24:35, 23:24:45, 23:24:55) into `evidence/probe.md`.
- Result: the unit stays fully hidden (boss1 false), but ENCOUNTER_START gives the encounter id and the localized boss
  name (2733, the Ragefire Chasm end boss). A boss-only Endtrap is possible if the encounter maps to an NPC id
  (shipped table or the Encounter Journal API, not yet probed).
- Evidence: GuildGames-Dev.lua journal `caught.dungeon.probe` 23:24:45 `encounter=ok 2733 ...`
- Next: the user decides the boss-only design; then probe the Encounter Journal API (encounter -> NPC id, look)

## 2026-12-08 23:31 | DECISION | shelved
- Did: the user chose to shelve the Endtrap. Removed the Endtrap code (item, refusals, range check, classification
  rule, locale keys, README and CHANGELOG lines, tests) with `git restore` and by hand in Api.lua, Catcher.lua and
  tests/test_load.lua. Kept: the extended dev probe, `Catcher.ResetEffectPins` (flaky rope-pin test fix). Saved
  `trapEnd` counts are dropped on load as unknown ids. Status abandoned in spec.md and INDEX.md; doc.md rewritten.
- Result: dev copy deployed (7 files written).
- Evidence: `luajit tests/run.lua` -> `398 passed, 0 failed` (3 runs)
- Next: nothing; commit the probe extension and the 086 docs when the user asks. Revisit after a client patch with
  `/ggd caught dungeonprobe`.
