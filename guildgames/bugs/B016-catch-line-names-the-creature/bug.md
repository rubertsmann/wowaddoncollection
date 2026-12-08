# B016 Catch line names the creature ?

- Status: fixed
- Severity: S3
- Reported: 2026-12-08
- Found in: live 1.3.0
- Fixed in: 1.4.0
- Links: [log](log.md), [B017](../B017-catch-chance-always-20-percent-and-charms-do-not-change-it/bug.md) (same report)

## Report
- Who saw it: the user
- Build / version: live 1.3.0
- Where: AZEcaught, open world, solo, in combat (rope throw, then the kill)
- What happened (their words): "Also caught stills show ?, gold amount in chat."
- Expected: the chat line after a catch names the creature: "You caught <name>! (+N AzeCoin)"
- How often: always (every catch line seen)

## Reproduction
- Steps: throw the rope at an enemy, kill it inside the window, read the chat line.
- Offline repro: `tests/test_load.lua` block "the catch line names the creature even when the dead unit no longer tells its name"

## Root cause
`Core/Game/Catcher.lua` `Catcher.CheckDeath`: the unit snapshot (and with it the name) was read only when the dead flag
was unknown (`dead == nil and Api.UnitSnapshot(unit) or nil`); when `UnitIsDead` answers, `Catcher.OnDeath` got
`name = nil` and printed "?". The name kept at the throw (`throw.name`) was never used, and in combat the client hides
the unit name anyway (a secret), so the throw also stored nil unless the collection knew it.

## Fix
- Change: `CheckDeath` always reads the snapshot; `Catcher.OnDeath` falls back to the throw's name, then to the name
  the collection learned (`Catcher.KnownName`); `AzeCaught.Throw` stores the collection name when the unit hides its own.
- Regression test: test_load.lua catch-line block; FAIL before: `catch line 1: You caught ?! (+2 AzeCoin) (Your first catch always succeeds.)`, passes after.
- Protocol / schema: unchanged (throw records are session-only).
- CHANGELOG: "Fixed: the catch line named the creature "?" ..."
- Still "?": an NPC whose name the client never showed (not in the collection, hidden at the throw). The collection
  learns it later (NoteFound) when it is readable.

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` | OFFLINE | `377 passed, 1 failed` (the 1 is test_model_view, from the concurrent 086 work) | pass | 2026-12-08 |
| reported symptom gone | catch an NPC in the open world, read the chat line | NOT-VERIFIED | needs the user | | |

## Open questions
- "gold amount in chat": read as part of the same chat line ("You caught ?! (+N AzeCoin)"); if the amount itself
  looks wrong, that is a separate report (needs: user)

## Accepted gaps
- none yet
