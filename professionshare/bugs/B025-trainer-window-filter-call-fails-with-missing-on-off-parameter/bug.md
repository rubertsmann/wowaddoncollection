# B025 Trainer window filter call fails with missing on off parameter

- Status: verifying
- Severity: S2
- Reported: 2026-12-25
- Found in: live 2.16.4 (the call is there since 2.1.0)
- Fixed in: -
- Links: [log](log.md)

## Report
- Who saw it: the user
- Build / version: live 2.16.4
- Where: at two profession trainers (journal 2026-12-25 06:55:34 and 06:58:43)
- What happened (their words): "again a bug appeared in the prod logs". They did not say which line; this is the only
  failed call in the log saved at 06:59.
- Expected: the trainer reader switches all filters on, reads every recipe and sets the filters back
- How often: at both trainers in that session, 2 failed calls each

## Reproduction
- Steps: open a profession trainer with one window filter switched off
- Offline repro: `load: all TOC files run in order for both identities without errors` with a filter stub that takes
  only booleans

## Root cause
`Core/Game/Api.lua`, `Api.ReadTrainerRecipes`: it passes `1` / `0` to `SetTrainerServiceTypeFilter`; this client raises
"Missing on/off parameter" for them. The filter stays off, so recipes it hides are not recorded. `tryCall` catches the
error, so the player sees nothing and the journal has only a DEBUG line. That the client takes true / false is inferred
from the message; not yet seen in game.

## Fix
- Change: `Core/Game/Api.lua` passes `true` / `false`
- Regression test: the test above; FAIL before, pass after
- Protocol / schema: unchanged
- CHANGELOG: "Fixed: trainers' recipe lists are read completely ..." under Unreleased

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` | OFFLINE | 770 passed, 0 failed | pass | 2026-12-25 |
| reported symptom gone | dev copy: open a trainer with a filter off, `/reload`, no `SetTrainerServiceTypeFilter` line in the journal, the filter is off again | NOT-VERIFIED | needs the user | open | |

## Open questions
- Is this the bug the user meant, or was it something on screen after 07:00 (not saved yet)? (needs: user)

## Accepted gaps
- none yet
