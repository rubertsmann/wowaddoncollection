# 085 Healer profile: group, purge and interrupt: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-06 21:23 | PLAN | Feature created
- Did: scaffolded `features/085-healer-profile-group-purge-and-interrupt/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-06 21:25 | PLAN | Spec filled
- Did: goal, R1-R9, design, tasks T1-T6, review focus, checklist, decisions in `spec.md`
- Result: probe first; condition kinds only for what the client shows readable in combat
- Evidence: spec.md
- Next: T1

## 2026-12-06 21:27 | BUILD | T1 probe round 3 (group, target buffs, target cast, hidden value display)
- Did: `Core/Game/Api.lua`: `sampleGroup` (party1-4 / raid: exists, range, dead, health, debuffs `HARMFUL` and
  `HARMFUL|RAID` with dispel type), target `HELPFUL` buffs with dispel type and stealable, `Api.SampleTargetCast`
  (UnitCastingInfo / UnitChannelInfo field by position, plain values kept), `sampleDisplay` (player health into a hidden
  StatusBar and FontString), spellbook / cast globals listed. `Core/Probe/Probe.lua`: UNIT_SPELLCAST_* registered for
  `player` and `target`, target events counted as `target_event:*` and sampled at the event as `target_cast_at_event`;
  seen lists by kind. `Core/Probe/Tally.lua`: seen group debuffs / target buffs / target casts in run and report.
  Tests in `tests/test_api.lua`, `tests/test_tally.lua`.
- Result: offline green; simulator (4 fake party members) records every new check, no probe errors
- Evidence: `luajit tests/run.lua` -> "43 passed, 0 failed"; `tools/wow-sim.ps1 -Addon rotationhelperextreme` ->
  "sim: 0 Lua error(s) in RotationHelperExtreme"; run read back in the sim: group_exists ok=4, group_debuff_dispel none=2,
  display_bar_value ok=1; deploy: "RotationHelperExtreme-Dev: 28 files, 4 written"
- Next: T2 in game (no TOC change: /reload is enough): `/shhd probe 300` in a group, see the steps in the final chat
  message; then read `WTF/.../SavedVariables/RotationHelperExtremeDevDB` (via `/shhd probe report` or from disk)

## 2026-12-06 21:28 | BLOCKED | T2 needs the user in game with a group
- Did: nothing yet
- Result: waiting
- Evidence: n/a
- Next: user runs the probe (group member with poison, enemy with a magic buff, enemy caster interrupted with Earth
  Shock), then `/logout` or `/reload` so the SavedVariables are written; Claude reads them from disk

## 2026-12-06 21:34 | VERIFY | T2 probe run read from disk
- Did: read run 3 of `WTF/Account/<account>/SavedVariables/RotationHelperExtreme-Dev.lua` (dungeon group, 117 combat
  and 106 idle samples); findings into `docs/api-findings.md`
- Result: group health / range hidden always; group debuffs and enemy buffs raise in combat, readable idle with dispel
  type; enemy cast/channel present-but-hidden (presence readable), interruptible flag hidden; status bar and font string
  take hidden values; classic spellbook globals absent, `C_SpellBook` present
- Evidence: report lines group_health secret 468, group_debuff error 464, target_buff error 110,
  target_cast.channel secret 2, display_bar_value ok 117, "api globals: ... absent: GetNumSpellTabs"
- Next: T3-T5

## 2026-12-06 21:45 | BUILD | T3-T5 spellbook, template, condition kinds
- Did: `Core/Game/Api.lua`: `TargetCasting`, `AuraTypes`, `SpellbookSpells` (C_SpellBook, learned, not passive,
  highest rank by name), `IsSpellKnown`. `Core/Data/Templates.lua` (new, TOC after Store): shaman role table (rank-1
  ids), `Resolver`, `ShamanHealing`. `Core/Data/Store.lua`: kinds `casting`, `groupdebuff`, `targetbuff`,
  `DISPEL_TYPES`, `CreateProfileFrom`. `Core/Engine/Rules.lua`: checks and sentences. `Core/Game/State.lua`: facts
  `targetCasting`, `groupDebuffTypes`, `targetBuffTypes` (read only when auras are readable). `Core/UI/Editor.lua`:
  labels, dispel type menu, "New from template: Shaman healing...". `Core/UI/Validation.lua`: dispel in sentences.
  `Core/Commands.lua`: `/shh spells`. Tests in `tests/test_engine.lua`, `tests/test_api.lua`. README, CHANGELOG.
- Result: offline green, simulator clean; TOC changed (new file): the game needs a restart
- Evidence: `luajit tests/run.lua` -> "46 passed, 0 failed"; sim -> "0 Lua error(s) in RotationHelperExtreme";
  deploy -> "RotationHelperExtreme-Dev: 29 files"
- Next: T7 in game: restart the game, `/shhd spells`, editor profile menu -> "New from template: Shaman healing",
  read the chat line (rules / not in your spellbook), fight a caster with `/shhd check` open

## 2026-12-06 22:05 | BUILD | Up-next count, priority levels, identity probe, template list, skill
- Did: `Core/Engine/Rules.lua` `Levels`, `SameLevelRuns`, queue entries carry `level`, queue up to 9;
  `Core/Data/Store.lua` `NextCount`/`SetNextCount` (0-8); `Core/UI/Display.lua` shows the configured count, resizes,
  borders runs of the same level; `Core/UI/Editor.lua` "Up next" header menu, priority numbers by level ("=" when
  shared), "Same priority as the rule above" checkbox, templates from `Templates.LIST`; `Core/Commands.lua`
  `/shh next [0-8]`. Probe: `sampleIdentity` (GUID / name status of target, focus, mouseover, party1, UnitIsUnit,
  my buffs on the focus), `sent_target`, `PLAYER_FOCUS_CHANGED`. Skill `.claude/skills/rotationhelper-new-template/`
  (SKILL.md, probe-report.lua).
- Result: offline green; simulator shows 7 icons with two gold borders for two same-level runs; no Lua errors
- Evidence: `luajit tests/run.lua` -> "47 passed, 0 failed"; sim "0 Lua error(s) in RotationHelperExtreme";
  probe-report.lua on the real file prints "[combat:instance]   group_health: secret 468"
- Next: user `/reload`, sets a focus on a party member, `/shhd probe 300`, casts Riptide on the focus in and out of
  combat, `/reload`; read `identity_*`, `sent_target`, `focus_my_buff` with probe-report.lua; then decide the
  "my buff on the focus" condition kind

## 2026-12-06 22:20 | BUILD | Riptide on the selected group member
- Did: read probe round 4 (probe-report.lua): unit names / GUIDs and the cast event's target readable in combat; no
  focus in the run. Built kinds `targetmybuff` / `focusmybuff`: `Core/Engine/Tracker.lua` `OnKind`, `CastOn` (a buff
  never cast on that unit is not up), `Core/Engine/Rules.lua` `onUnitCheck` + sentences, `Core/Game/State.lua`
  unit names and live reads (`Api.AuraOn`, learned duration under `hot:<spell>`), `Core/Main.lua` UNIT_SPELLCAST_SENT
  target name -> CastOn at SUCCEEDED (hidden name: not followed; none: self-cast), `Core/Game/Api.lua` `UnitName`,
  `PlainName`, `AuraOn`; Editor labels; template Riptide: in combat, no attackable target, unless my Riptide is on my
  target (15 s fallback). Findings in `docs/api-findings.md`, skill table updated.
- Result: offline green, simulator clean
- Evidence: `luajit tests/run.lua` -> "48 passed, 0 failed"; sim "0 Lua error(s) in RotationHelperExtreme"; deploy
  "29 files, 8 written"
- Next: user `/reload`, re-create the template (old profiles keep the old Riptide rule), select a member, cast Riptide,
  watch `/shhd check`: "my Riptide on my target" -> timer, then missing after 15 s; say whether a focus is wanted

## 2026-12-06 22:35 | BUILD | Probe round 5: following a buff by its instance id while auras are hidden
- Did: user report: Water Shield used up in a fight is not recommended again (the own-cast timer runs its full
  duration, charges are not seen). `Core/Game/Api.lua`: keeps the player's buff instance ids from the last readable
  sample; `sampleInstances` looks each up again (`aura_instance:<spellId>`), `GetUnitAuraInstanceIDs`;
  `RecordAuraUpdate` records `removedAuraInstanceIDs` / `updatedAuraInstanceIDs` and whether a known buff is named.
  Test "api: a buff followed by its instance id while auras are hidden".
- Result: offline green, simulator clean, deployed
- Evidence: `luajit tests/run.lua` -> "49 passed, 0 failed"; sim "0 Lua error(s) in RotationHelperExtreme"
- Next: user: `/reload`, Water Shield up out of combat, `/shhd probe 300`, fight until the shield is used up and some
  seconds after, `/reload`; read `aura_instance:408510` and `unit_aura.removedAuraInstanceIDs*` per context

## 2026-12-06 22:50 | BUILD | Hidden-buff limit, "or" marks, button count probe
- Did: read probe round 5 (findings in `docs/api-findings.md`: no in-combat signal for a removed buff). Built
  `combatTrust` on aura conditions: `Core/Engine/Tracker.lua` `CombatStarted`, states carry `since`;
  `Core/Engine/Rules.lua` `judge` caps a timer / pre-combat state (source `guess`), sentence "(hidden: gone after N s)";
  `Core/Main.lua` marks the fight start; Editor box "hidden: gone after N s"; Validation passes it; colour `guess`.
  `Core/UI/Display.lua` "or" marks between same-level icons. Probe: spell / action button display counts.
- Result: offline green; simulator shows borders with "or" marks, no Lua errors; deployed
- Evidence: `luajit tests/run.lua` -> "50 passed, 0 failed"; sim "0 Lua error(s) in RotationHelperExtreme"
- Next: user sets "hidden: gone after" on the Water Shield condition, tests a fight; optional probe run with Water
  Shield on an action bar to read `action_display_count:*` / `spell_display_count:408510` in combat

## 2026-12-06 22:17 | VERIFY | Probe round 6: button counts
- Did: read the run (68 s, 72 combat / 50 idle samples) with probe-report.lua
- Result: action and spell display / cast counts hidden in combat, empty or 0 out of combat (Water Shield included);
  no charge signal exists. Findings in `docs/api-findings.md`
- Evidence: "[combat:instance] action_display_count:1: secret 72", "value [idle:instance] spell_display_count:408510 = "
- Next: user sets "hidden: gone after N s" on Water Shield and judges the guess in fights; then T6/T7 (doc.md,
  in-game verification of the template rows), commit when asked

## 2026-12-06 22:20 | DOC | Wrap-up: doc, verification, requirements R10-R12
- Did: doc.md; spec R10-R12 (window levels, my buff on a unit, hidden-buff limit), T6 ticked, T7 partly; verify.md
  rows R6/R7 IN-GAME (template with 11 rules in SavedVariables), R10-R12 OFFLINE, in-game checklist; README, skill
  note on patterns; forbidden-words scan of the addon and the skill: no match; status verifying (INDEX too); 081 done
- Result: offline green, simulator clean, deployed
- Evidence: `luajit tests/run.lua` -> "50 passed, 0 failed"; sim "0 Lua error(s) in RotationHelperExtreme"
- Next: in-game checklist in verify.md (Earth Shock on a caster, Riptide on the selected member, Water Shield limit,
  optional focus); commit when the user asks
