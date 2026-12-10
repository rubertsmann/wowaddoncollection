# B019 Abilities view shows creature type unknown

- Status: verifying (fix released in 1.5.0; in-game check open)
- Severity: S2
- Reported: 2026-12-10
- Found in: dev 1.4.0-dev with 096/097 (Abilities view)
- Fixed in: 1.5.0
- Links: [log](log.md)

## Report
- Who saw it: the user
- Build / version: dev
- Where: AZEcaught > Abilities, companion Skorpidjäger (a beast)
- What happened (their words): "why do the skorpidjäger still shows "creature type unknown" in the ability menue?"
- Expected: its creature type (Beast) and its matchups; books bound to beasts teachable
- How often: always, every companion

## Reproduction
- Steps: open Abilities for any companion
- Offline repro: test_spellbooks "a roster companion's creature type comes from its NPC's seen-list entry"

## Hypotheses (not shown yet)
- H1: `DuelAbilities.TypeOf` reads `companion.st`, which roster entries never have

## Root cause
`Core/Minigames/DuelAbilities.lua` `TypeOf`: it read the type from `companion.st`, but a roster companion keeps no
stats; they are on its NPC's seen-list entry (`caught.collection[npc].st`). Every companion read as type 0: the
Abilities view said "unknown", showed no matchups, and refused type-bound books ("type"), and the Book Shop's warning
sign showed on them. The old tests built companions with `st` on them, so they passed.

## Fix
- Change: `TypeOf` falls back to the seen-list entry of `companion.npc` (a table with `st` is still read directly).
- Regression test: test_spellbooks "a roster companion's creature type comes from its NPC's seen-list entry" (fails
  before: 0 instead of 8; passes after)
- Protocol / schema: unchanged (duel teams already took the type from the seen list, `AzeCaught` line 1868)
- CHANGELOG: not needed (096/097 are unreleased)

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` | OFFLINE | 518 passed, 0 failed | pass | 2026-12-10 |
| reported symptom gone | Abilities > Skorpidjäger shows Beast and its matchup | NOT-VERIFIED | needs the user (/reload) | open | 2026-12-10 |

## Open questions
- <question> (needs: user | reporter | game | second player)

## Accepted gaps
- none yet
