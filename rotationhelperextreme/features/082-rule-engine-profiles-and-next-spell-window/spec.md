# 082 Rule engine, profiles and next-spell window: spec

- Status: verifying
- Created: 2026-12-06
- Target version: 0.1.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Show the next spell to press from an ordered, per-profile list of toggleable rules that the player builds by dragging
spells from the spellbook, with no spell hard-coded, and show live why each rule passes or fails.

## Requirements
- R1: Rules form a priority list: the first enabled rule whose checks all hold names the spell to show; the following
  passing rules (other spells) fill the small "next" icons (up to 3).
- R2: A rule has a spell (dropped from the spellbook, stored as spell id), an on/off toggle, an optional implicit check
  "own spell ready and usable" (on by default) and zero or more conditions; rules are added by drop, removed, toggled
  and moved up/down; conditions are added, removed, toggled and edited in the editor.
- R3: Condition kinds: spell ready, spell usable (incl. mana), my buff from spell X (at least N s left), my debuff from
  spell X on the target (at least N s left), totem in element slot (at least N s left), in combat, attackable target.
  Each can be negated. "Spell X" is any spell (default: the rule's own spell), never fixed in code.
- R4: Hidden values (docs/api-findings.md): auras are read live when the client allows it; in combat they come from the
  last live read before combat and from the player's own casts after it (cast time + duration learned from a live read,
  else the condition's fallback duration). A target change resets the debuff timers. Spells are matched across ranks by
  name.
- R5: Window: one big icon with the key binding of the spell's action button, up to 3 small icons beside it, animated
  when the recommendation changes; movable, lockable, position saved.
- R6: Profiles: named rule lists; create, copy, rename, delete, switch in the editor or `/shh profile <name>`; the
  active profile is per character.
- R7: First login of a shaman creates a "Shaman leveling" preset (Windfury Totem, Lightning Shield, Zorn des
  Scharfsehers, Stormstrike, Earth Shock when Stormstrike is on cooldown).
- R8: Validation panel: per rule its result (pass, fail, unknown, off) and per check the value, detail and source
  (`live`, `timer`, `pre-combat`, `hidden`, `unknown`), the combat state, and a history of the last recommendations
  with the reason.
- R9: Nothing raises in combat: every client value goes through Api's classification.
- R10: A rule matches ALL of its conditions or ANY of them; the own-spell ready/usable check always applies.
- R11: Spell catalogue: scan an id range for spell names (in slices, session only), search by name or id, pick a spell
  for a rule or a condition.
- R12: Fight recording: from combat start to end, each recommendation change and each cast, scored (cast = the spell
  shown, 0.5 s grace); last 5 fights saved; validation panel shows them, can pause, copy a report, and treat auras as
  hidden outside combat (test mode).

## Non-goals
- Casting from one button in combat (protected; the player presses the shown spell's key).
- Combat log, drag-to-reorder (up/down buttons instead), other classes' presets.

## Design
- Pure (offline tests): `Core/Data/Store.lua` (schema 2, profiles, characters, display, learned durations; keeps
  `probe`), `Core/Data/Keys.lua` (action slot -> binding command, key text), `Core/Engine/Tracker.lua` (live reads,
  casts, target changes -> aura state with source), `Core/Engine/Rules.lua` (condition and rule evaluation, queue, labels).
- Client: `Core/Game/State.lua` (facts per tick through Api: cooldown flags, usable, totem time left, combat, target,
  auras when readable; key bindings), `Core/Main.lua` (events: casts, target change, regen, bindings; 10 Hz evaluation;
  history), `Core/UI/Widgets.lua` (menu, buttons, icons), `Core/UI/Display.lua`, `Core/UI/Editor.lua`,
  `Core/UI/Validation.lua`.
- Data shape (`<DB>`): `schema = 2`, `profiles = { [name] = { rules = { { spell, enabled, checkReady,
  conditions = { { kind, spell, seconds, slot, negate, enabled, duration } } } } } }`, `characters = { [name-realm] =
  { profile } }`, `display = { point, x, y, locked, shown }`, `learned = { durations = { ["buff:<name>"] = s } }`,
  `probe` unchanged. Migration 1 -> 2 adds the new tables.
- Message shape: none.

## Tasks
- [x] T1 (M): Store + tests (init, migration from 1, preset, profile ops, rule/condition ops).
- [x] T2 (S): Keys + tests (slot -> command, key abbreviation).
- [x] T3 (M): Tracker + tests (live, pre-combat, cast timer, learned/fallback duration, target change).
- [x] T4 (M): Rules + tests (every kind, negate, unknown, implicit check, queue, labels).
- [x] T5 (M): State + Main (facts, events, ticker, history).
- [x] T6 (L): UI: Display, Editor, Validation; commands. Verify: simulator screenshots, no Lua errors.
- [~] T7 (S): In game: user builds/edits rules, fights (done, SavedVariables read: 5 fights, 5 profiles); validation panel in a fight still open.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a buff that was hidden all along (logged in during combat) -> unknown, not "missing". Pinned by: T3.
2. RF2: buff recast in combat with no learned duration and no fallback -> up with unknown end, not up forever when a
   threshold is asked (unknown). Pinned by: T3, T4.
3. RF3: profile deleted while active / last profile deleted -> a default profile exists. Pinned by: T1.
4. RF4: a rule whose spell the character does not know (lower rank) -> rule fails, nothing raises. Pinned by: T4, T5.
5. RF5: secret cooldown flags -> "ready" unknown, rule not shown as passing. Pinned by: T4.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: n/a, no addon messages.
- [x] Stored data: schema 2 with migration from 1 (probe kept).
- [x] Trust model: n/a, no peer data.
- [x] Localization: spell ids stored; names only for matching ranks and display (client language). UI text English.
- [x] Load order: Libs (LibStub, CallbackHandler, LibDataBroker, LibDBIcon), Init, Probe/Tally, Game/Api, Probe/Probe, Data/Store, Data/Keys, Engine/Tracker, Data/Catalog, Engine/Rules, Engine/Journal,
  Game/State, UI/Widgets, UI/Display, UI/Validation, UI/Picker, UI/Editor, UI/Minimap, Main, Commands.
- [x] Packaging: `Core` and `Libs` in `ship`.
- [x] Tests: test_store, test_keys, test_tracker, test_rules.
- [x] Docs: README, CHANGELOG, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-06: Display = one big icon plus small animated icons of the likely next casts (user).
- 2026-12-06: Conditions configurable, spells interchangeable and related to each other, not hard-coded (user).
- 2026-12-06: Profiles to switch quickly (user).
- 2026-12-06: Any class eventually; shaman first. Missing state may need workarounds such as scanning friendly units (user).
- 2026-12-06: Spells added by drag and drop from the spellbook (user).
- 2026-12-06: Where a value is hidden, track the cast time ourselves and prompt a recast when the duration runs out (user).
- 2026-12-06: Condition kinds chosen by Claude from 081's findings (docs/api-findings.md).
- 2026-12-06: A UI for tracking the validations: validation panel R8 (user).
- 2026-12-06: Priority stays the rule order (shown as numbers); "this or that" via ANY-matching rules; catalogue by id-range scan (user asked).
- 2026-12-06: Assumed (question unanswered): in combat a buff counts as up until the own-cast timer ends; Lightning
  Shield charges lost to hits are not seen until combat ends.

## Open questions
- Dungeon probe run (needs: user, optional).
