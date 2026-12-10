# 086 Endtrap (catch in dungeons): spec

- Status: abandoned (shelved 2026-12-08: the client hides every creature identity in instances, see evidence/probe.md)
- Created: 2026-12-08
- Target version: next GuildGames minor (after 1.4.0), items are local: protocol and schema unchanged
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A trap like the Final Trap, the Endtrap, that also works **inside dungeons and raids**. All it needs there is the target's
NPC id (from its GUID). Every other value the client hides in an instance is treated as unknown, and a check on an
unknown value lets the catch through.

## Background (what is known before this feature)
- Feature 031 blocks every catch in dungeons and raids (`Api.InDungeon()` in `Catcher.Throw` and `Catcher.UseTrap`)
  because the client hides unit values there. The rope cannot work in instances: it needs health (always hidden) and
  a kill.
- RotationHelperExtreme measured an instance with `/shhd probe` (its feature 085, `rotationhelperextreme/docs/api-findings.md`
  "Unit identity"). `UnitName` and `UnitGUID` of `target` are **readable in a dungeon, in and out of combat**.
  `UnitInRange` (group) and every `UnitHealth*` are hidden. So the NPC id can be read, and no range was readable.
- Never measured in an instance: an *enemy* target's GUID (that run was a healer, so the target may have been a friend),
  `UnitClassification`, `UnitLevel`, `UnitCanAttack`, `UnitIsTapDenied`, `UnitFactionGroup`, `UnitThreatSituation`,
  `UnitIsDead`, the hidden-model display (`SetUnit` + `GetDisplayInfo`), and any enemy range (`CheckInteractDistance`,
  `C_Spell.IsSpellInRange`, `C_Item.IsItemInRange`, whether the target has a nameplate). The data run (T1/T2)
  measures these once.

## Requirements
- R1: a dev-only command `/ggd caught dungeonprobe` reads the target with every API in the Background list and prints,
  per API, `ok <value>`, `secret`, `missing` (nil or no such API) or `error`. It also writes the results to the
  journal, with the instance type and whether I am in combat. The NPC name is printed in chat only and never saved.
  It never raises a Lua error, even when every value is hidden.
- R2: catalog entry `trapEnd` "Endtrap" (group `catch`, kind `trap`, tier `worldboss`, `noFight`, `otherFaction`,
  new field `dungeon = true`, stack 1). price 10000 AzeCoin, DE "Endfalle".
- R3: inside a dungeon or raid the Endtrap catches when the target's NPC id is readable. The other traps and the rope
  are still refused there with the same text as today. Outside instances the Endtrap works exactly like the Final Trap.
- R4: in an instance, a value the client hides counts as unknown and does not refuse the catch. This covers health,
  hostile, tapped, dead, fighting, classification and faction. A value that is readable still refuses (tapped by
  others, dead, can't attack). One exception: my own faction unknown refuses, as for the Final Trap.
- R5: GUID hidden or not a creature: refused with a clear text ("The client hides this enemy here: no Endtrap
  possible."). The trap is kept.
- R6: range. When the data run finds an enemy range check that is readable in instances, an Endtrap on a target out
  of that range is refused ("Too far away"). A hidden answer allows the catch. When no range check is readable, there
  is no range rule; this is written in doc.md as a limit.
- R7: classification hidden in an instance: the companion is recorded as `worldboss`; a readable classification is
  used as it is. The reward is that of a best-moment catch of that classification.
- R8: the catch-items row shows the Endtrap at a dungeon target (target frame or nameplate). Other traps in the row
  are greyed out with the dungeon text.
- R9: texts in EN and DE; README item list, CHANGELOG `## Unreleased`.

## Non-goals
- The rope in dungeons (it needs health and the kill; both are hidden).
- Catching players, friendly NPCs or summoned pets (a GUID that is not a creature is refused, as today).
- Changing the Final Trap or its `/gg gift`.
- Sending anything to the guild: items stay local.

## Design
- `Core/Game/Api.lua` (changed): `Api.ProbeRead(func, ...)` and `Api.ProbeUnit(unit, inCombat)` give rows
  `{ check, status, value }`, each read in pcall with `issecretvalue`; `CheckInteractDistance` is skipped in combat.
  `Api.EnemyInRange(unit)` gives true/false/nil and uses only the checks the data run found readable.
- `Core/Game/Catcher.lua` (changed): `developmentCommands.dungeonprobe`. `Catcher.UseTrap`: the `InDungeon` refusal is
  skipped when `item.dungeon`. In an instance it uses a snapshot that only needs the GUID, and the range rule (R6).
- `Core/Minigames/Items.lua` (changed): the entry, the `dungeon` field in `ItemDefinition`, and a new refusal
  `"instance"` from `Items.TrapRefusal` for a trap without `dungeon` when `target.instance` is true. The UI and the core
  share that one refusal.
- `Core/Minigames/AzeCaught.lua` (changed, small): `TrapCatch` passes `target.instance` on; the nil-tolerant checks
  stay as they are (they already allow a nil value).
- `UI/CatchItems.lua` (changed): `Target()` accepts an instance target whose health, dead or hostile is unknown; `Refusal`
  passes `instance`.
- `Locales/deDE.lua`, `README.md`, `CHANGELOG.md`, `tests/test_items.lua`, `tests/test_load.lua` (probe smoke).
- Data shape change: none (a new item id in `caught.items`; older builds drop unknown ids in `SanitizePersisted`,
  to be checked in T3).
- Message shape change: none.
- Pure logic lives in Items / AzeCaught; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): `Api.ProbeUnit` and `/ggd caught dungeonprobe`, with tests (all secret / all missing / all raising: no error).
  Verify: `luajit tests/run.lua`.
- [ ] T2 (S): **data run (user, once)**. Deploy the dev build and enter a dungeon. Target an enemy that has not been
  pulled and run `/ggd caught dungeonprobe`. Do the same in combat, then on a boss. Results go in `evidence/probe.md`
  (no names). Verify: the journal in SavedVariables, read from disk.
- [x] T3 (M): tests first: Endtrap in an instance with every value hidden catches; other traps refuse "instance";
  a readable tapped/dead value still refuses; GUID hidden refuses; my faction unknown refuses; outside instances it is
  the same as the Final Trap; an older build drops the id. Verify: they fail before T4.
- [x] T4 (M): Items entry and refusal, TrapCatch, Catcher.UseTrap, `Api.EnemyInRange` (from T2), CatchItems. Verify:
  full suite.
- [x] T5 (S): DE texts, README, CHANGELOG, doc.md, verify.md. Verify: catalog guard (translations).
- [ ] T6 (S): in game: an Endtrap on a dungeon trash mob and on a dungeon boss; another trap greyed out; the companion
  shows its model. Needs the user.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a hidden value is compared or used as a table key (raises in combat) -> every read goes through `NotSecret` /
   the probe's status, never a comparison. Pinned by: T1, T3 (fake `issecretvalue`).
2. RF2: the Magic Trap / Final Trap in a dungeon must still be refused, also from the catch-items row. Pinned by: T3.
3. RF3: a hidden classification makes a dungeon boss a "normal" companion (cheap catch, wrong stats). This is a
   decision (R7), not a silent default. Pinned by: T2 + Decisions.
4. RF4: the GUID is readable but belongs to a friendly NPC or a player's pet in the group -> `NpcIDFromGuid` returns
   only `Creature-`/`Vehicle-` ids; a readable `UnitCanAttack` false refuses. Pinned by: T3.
5. RF5: an older build loads a saved `trapEnd` -> dropped, no error. Pinned by: T3.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged, items are local and nothing about them is sent.
- [x] Stored data: `Store.SCHEMA` unchanged; a new item id in `caught.items`, sanitized as before.
- [x] Trust model: n/a: no peer data.
- [x] Localization: only the item id is stored; texts through `Text[...]`, DE added; probe output is dev-only English.
- [x] Load order: no new file.
- [x] Packaging: no new file; the probe is a dev command (`/ggd`), `features/` stays ignored.
- [x] Tests: `tests/test_items.lua` (instance cases), `tests/test_load.lua` (probe with all values secret, Endtrap in a dungeon).
- [x] Docs: README, CHANGELOG, doc.md; `docs/api-findings.md` row after the data run.

## Decisions (user answers and design choices, newest last)
- 2026-12-08: an Endtrap like the Final Trap that also works in dungeons; target + NPC id is enough; a range check if
  the client allows one; data is collected once first. (user)
- 2026-12-08: a new item, not a change to the Final Trap (its spec says "not in dungeons"; the user said "new item").
  (claude)
- 2026-12-08: in instances a hidden value allows the catch, the same rule as the rope's R8 in feature 031. (claude)

- 2026-12-08: price 10000 AzeCoin, one owned at most (stack 1); no gift. (user, gift: claude, not asked for)
- 2026-12-08: dungeons and raids. (user)
- 2026-12-08: classification: use what the data run shows is readable; when the client hides it, record `worldboss`
  ("boss it is"). (user)
- 2026-12-08: German name "Endfalle", icon `Interface\Icons\INV_Misc_Gem_Amethyst_02` (to be checked in game). (user)

- 2026-12-08: build T3-T5 before the data run; the user checks the Endtrap and runs the probe in the same dungeon
  visit (user: "now implement the endtrap and i will validate if they work in a dungeon"). So the range rule is
  `CheckInteractDistance(unit, 4)` (about 28 yd) out of combat only, a secret or blocked answer allows; the
  classification rule uses `classificationKnown` (hidden -> worldboss). Both are tightened after the probe data if
  needed. (claude)
- 2026-12-08: the refusal for the rope and the other traps in instances is now "Only the Endtrap catches in dungeons
  and raids." (one text for both). (claude)

## Open questions
- Which range check, if any, answers for an enemy in an instance? (needs: game T2)
- Is the classification readable for an enemy in an instance? (needs: game T2)
- 2026-12-08: shelved (user). The probe shows no readable creature identity in instances (GUID, name, tooltips secret;
  the look unreliable); only a boss encounter's id and name. The Endtrap code was removed before any commit; the
  extended dev probe stays.
