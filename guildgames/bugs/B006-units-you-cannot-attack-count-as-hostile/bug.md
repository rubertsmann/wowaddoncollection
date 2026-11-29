# B006 Units you cannot attack count as hostile

- Status: fixed
- Severity: S2
- Reported: 2026-11-29
- Found in: 0.17.0 (seen in the in-game check of feature 058)
- Fixed in: 0.18.0
- Links: [log](log.md)

## Report
- Who saw it: the user, running the Final Trap town check in the dev build
- Build / version: 0.17.0 + feature 058 (dev)
- Where: Booty Bay (neutral town), Horde character, out of combat
- What happened: the check journal shows `hostile=nil` for a friendly Horde flight master and for an enemy-faction
  player character, `hostile=true` for an attackable Alliance NPC. The user: an enemy-faction playable character
  "shouldnt be able to be caugh[t]".
- Expected: "Only hostile NPCs can be caught." (README, `Catcher.lua` refusal text).
- How often: always.

## Reproduction
- Steps: target a friendly NPC, read `Api.UnitSnapshot("target").hostile`: nil, never false.
- Offline repro: `tests/test_load.lua` "load: a unit I cannot attack is not hostile (UnitCanAttack returns nil)"

## Root cause
`Core/Game/Api.lua` `UnitSnapshot`: the client answers `UnitCanAttack` with 1/nil; `read` keeps the nil (unknown), and
`canAttack ~= nil and (canAttack and true or false) or nil` turns even a false into nil (Lua and/or). So `hostile` was
never false and every `hostile == false` refusal (throw, trap, icons, catch items) was dead code.

## Fix
- Change: `UnitSnapshot` calls `UnitCanAttack` with pcall: a successful call gives true/false, only a secret or a failed
  call stays nil; the field is assigned directly.
- Regression test: the test above (nil -> false, 1 -> true); the secret test also checks `hostile = nil`. FAIL before
  (`expected false, got nil`), pass after.
- Protocol / schema: unchanged
- CHANGELOG: "Fixed: the "only hostile NPCs can be caught" check never applied (B006)."
- Players were never catchable: `NpcIDFromGuid` refuses every non-creature GUID ("unknown"), now pinned for the Final
  Trap in `tests/test_items.lua`.

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` | OFFLINE | `281 passed, 0 failed` | pass | 2026-11-29 |
| reported symptom gone | target a friendly NPC, use a trap | IN-GAME | user, 2026-11-29: "it shows up in the shop gg gift doesnt happen twice trap was tried on a friendly didnt work" | pass | 2026-11-29 |

## Open questions
- none

## Accepted gaps
- none yet
