# 085 Healer profile: group, purge and interrupt: spec

- Status: verifying
- Created: 2026-12-06
- Target version: 0.1.0 (unreleased)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A restoration shaman profile (water shield, four totems, heal over time, cure poison on the group, purge, Earth Shock
interrupt) built only on what the client lets an addon read, with the shaman's spells found in the spellbook.

## Requirements
- R1: The probe also records, in and out of combat, what it can read about **group members** (party1-4, or the first
  raid members): exists, in range, dead, health / max / percent, debuffs by index with `dispelName` and spell id, and
  the debuffs the client marks as dispellable by the player (`HARMFUL|RAID`). Debuffs seen are listed with their
  dispel type.
- R2: The probe records what it can read about the **enemy target's buffs** (`HELPFUL`): id, `dispelName`,
  `isStealable`; buffs seen are listed with their dispel type.
- R3: The probe records whether the **target's casts** can be seen: `UnitCastingInfo("target")` and
  `UnitChannelInfo("target")` field by field (name, times, not-interruptible flag, spell id), and the
  `UNIT_SPELLCAST_*` events for unit `target` (start, stop, failed, interrupted, channel start/stop, interruptible /
  not interruptible), each sampled at the moment of the event. Target casts seen are listed.
- R4: The probe records whether a **hidden value can be displayed**: a hidden StatusBar's `SetMinMaxValues` /
  `SetValue` and a FontString's `SetText` with the player's health (hidden always), and lists the `C_CurveUtil` and
  `C_SpellBook` functions.
- R5: A spellbook scan lists the spells the character knows, highest rank per name, with cast id and client name.
- R6: A role table maps the shaman's rank-1 spell ids to roles (`totem` with slot, `shield`, `heal`, `hot`, `dispel`
  with type, `purge`, `interrupt`); names come from the client, so it works in every client language.
- R7: "New profile from template: Shaman healing" builds the rules from R5 + R6 (shield, four totems, HoT, interrupt,
  heals; cure and purge as out-of-combat rules unless R1/R2 show they are readable in combat).
- R8: New condition kinds, each only if the probe (R1-R3) shows it works: "target is casting (interruptible)", "a group
  member has a debuff of type X", "the target has a buff of type X".
- R10: The window shows a configurable number of "up next" icons (0-8); rules can share a priority level, shown as
  one border with "or" marks around their icons.
- R11: Condition "my buff on my target / focus": live out of combat, in combat from the player's casts on that unit,
  matched by the unit's name (kept in memory only).
- R12: A hidden buff can be believed at most N seconds in a fight (`combatTrust`), shown as a guess.
- R9: Nothing of the above raises a Lua error when a value is hidden, an API is missing or the call raises.

## Non-goals
- No target selection for heals (party health is hidden; the player casts with mouseover or click-cast macros).
- No casting or secure buttons; no combat log.
- No other classes' role tables yet (the format allows them).

## Design
- Files touched:
  - `Core/Game/Api.lua` (changed): `sampleGroup`, `sampleTargetBuffs`, `Api.SampleTargetCast`, `sampleDisplay`;
    `C_SpellBook` in the listed namespaces. Later: `Api.SpellbookSpells` (R5).
  - `Core/Probe/Probe.lua` (changed): target cast events (registered for unit `target`), the new seen lists.
  - `Core/Probe/Tally.lua` (changed): `seenGroupDebuffs`, `seenTargetBuffs`, `seenTargetCasts` in a run and the report.
  - `tests/test_api.lua`, `tests/test_tally.lua` (changed).
  - Later (R5-R8): `Core/Data/Classes/Shaman.lua` (new, pure role table), `Core/Data/Templates.lua` (new, pure),
    `Core/Engine/Rules.lua` + `Core/Data/Store.lua` (condition kinds), Editor template button.
- Data shape change: probe runs get three more seen tables (old runs without them still report). Profiles: none until
  R8 adds condition kinds (an unknown kind already falls back in `Store`).
- Message shape change: none.
- Pure logic lives in: Tally, the role table, the template builder; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (M): Probe round 3: R1-R4 in Api/Probe/Tally, offline tests for hidden / missing / raising / readable values.
  Verify: `luajit tests/run.lua`, simulator without Lua errors.
- [x] T2 (S): In game: the user runs `/shhd probe 300` in a group: idle, then a fight where an enemy casts and is
  interrupted with Earth Shock, an enemy with a magic buff, a poisoned group member. Verify: SavedVariables read from
  disk; findings into `docs/api-findings.md`.
- [x] T3 (M): Spellbook scan (R5) + shaman role table (R6), with tests. Verify: offline suite, `/shhd` command output.
- [x] T4 (M): Template "Shaman healing" (R7), with tests. Verify: offline suite, editor in the simulator.
- [x] T5 (M): The condition kinds (R8), with tests: `casting` (readable in combat by presence), `groupdebuff` and
  `targetbuff` (out of combat only: in combat the check is unknown and its rule waits). Verify: offline suite, in game.
- [~] T7 (S): In game (template created: done; the rest open, see verify.md checklist): create the template, check `/shhd spells`, the validation panel in a fight (Earth Shock on a
  casting enemy). Verify: user report or SavedVariables.
- [x] T6 (S): doc.md, README, CHANGELOG.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: The `unit` argument of a cast event or a field of `UnitCastingInfo` is hidden -> counted as secret, never
   compared. Pinned by: T1.
2. RF2: Solo (no group) -> group checks record nothing, no errors. Pinned by: T1.
3. RF3: `SetValue` with a hidden value raises -> counted as an error with its message, the run continues. Pinned by: T1.
4. RF4: A spell from the role table the character has not learned -> its rule is left out of the template. Pinned by: T4.
5. RF5: `UnitCastingInfo` returns nothing between casts -> "none", not "missing". Pinned by: T1.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: n/a: no addon messages.
- [x] Stored data: probe runs get optional tables; reader tolerates their absence. Profiles unchanged until T5.
- [x] Trust model: n/a: no peer data. Unit names and GUIDs are never stored (only spell ids and names).
- [x] Localization: role table stores spell ids; names come from the client.
- [x] Load order: T1 adds no file; T3/T4 add `Core/Data/Classes/Shaman.lua` and `Core/Data/Templates.lua` before
  `Core/Engine/Rules.lua` (pure, used by the Editor).
- [x] Packaging: `Core` is shipped already; `features/` stays out.
- [x] Tests: `tests/test_api.lua` / `tests/test_tally.lua` extended; adversarial: hidden, missing, raising, solo.
- [x] Docs: README, CHANGELOG, `docs/api-findings.md`, doc.md (T2, T6).

## Decisions (user answers and design choices, newest last)
- 2026-12-06: Probe first: healing decisions need group debuffs, enemy buffs and enemy casts, none of which the
  probe of 081 measured; build only the condition kinds the client shows to be readable in combat.
- 2026-12-06: Cure poison in combat is planned via Poison Cleansing Totem (needs nothing read); Cure Poison and Purge
  become out-of-combat rules unless the probe says otherwise.
- 2026-12-06: The spellbook, not an id range, is the source of the shaman's spells (exact ranks, no NPC spells).

- 2026-12-06: Probe result (`docs/api-findings.md`): group health and range hidden always, group debuffs and enemy
  buffs hidden in combat, an enemy cast is visible by presence (not whether it is interruptible), hidden values can be
  drawn on a status bar. So `groupdebuff` / `targetbuff` work out of combat only, `casting` everywhere.
- 2026-12-06: Feature id is 085 (084 is taken by ProfessionShare).
- 2026-12-06: Window shows a configurable number of "up next" icons (0-8, default 3: `display.nextCount`); a rule can
  share the priority level of the rule above (`rule.samePriority`), the window borders such neighbours.
- 2026-12-06: Templates are entries of `Templates.LIST`; the project skill `rotationhelper-new-template` describes how
  to add one, how to track new information (probe first) and how to report what cannot be tracked.

## Open questions
- A plain cast (not a channel) of an enemy was not caught in combat in the probe run; channels were. Confirm in T7.
  (needs: game)
- A healer strip of group health bars is possible (R4) but not planned yet. (needs: user)
- Riptide on the focused party member: built as `targetmybuff` (the selected member; names and cast targets are
  readable in combat). The focus itself was never set in the probe run, so `focusmybuff` is untested. Probe round 4 records `identity_*` (GUID / name
  status of target, focus, mouseover, party1; UnitIsUnit), `sent_target` (UNIT_SPELLCAST_SENT target argument) and
  `focus_my_buff` (my buffs on the focus). (needs: game, a focus set during a fight)
