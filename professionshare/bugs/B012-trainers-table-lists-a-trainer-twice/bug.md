# B012 Trainers table lists a trainer twice

- Status: fixed
- Severity: S3
- Reported: 2026-12-04
- Found in: dev build after 2.2.0, while verifying feature 073 (Trainers table, unreleased)
- Fixed in: 2.3.0 (shipped together with feature 073)
- Links: [log](log.md) | feature [073](../../features/073-trainers-table/spec.md)

## Report
- Who saw it: the user
- Build / version: dev (2.2.0-dev with 072 and 073)
- Where: Misc Items -> Trainers, out of combat
- What happened (their words): "why is the katoom duplicate in that list?"
- Expected: one row per trainer (a trainer teaches one profession)
- How often: always, for every trainer that offers an entry the recipe index does not know

## Reproduction
- Steps: open the fishing trainer's window (dev build), then Misc Items -> Trainers: two rows for the trainer,
  "Fishing" and "?".
- Data (dev SavedVariables, `found`): trainer npc 14740 has two facts: `1229745:t:14740` (in the recipe index, skill
  line 2943 = Fishing) and `7731:t:14740` (not in the index; most likely the Fishing skill rank the trainer sells,
  not confirmed in game).
- Offline repro: `tests/test_trainers_table.lua` "an entry the index does not know counts for the trainer's one
  profession, no second row" (FAIL before the fix: "expected nil, got table").

## Hypotheses (not shown yet)
- none open

## Root cause
`Core/View/Model.lua` `collectTrainerRows` (feature 073, its R2): rows are grouped by npc and the profession of each
recipe; an entry the recipe index does not know (here a skill rank) got its own "?" group, so the same trainer
showed as a second row.

## Fix
- Change: `collectTrainerRows` merges a trainer's "?" group into its one known-profession row (recipes, skill range,
  earliest finder, place). A "?" row stays only for a trainer with no known profession (or several).
- Regression test: `tests/test_trainers_table.lua` "an entry the index does not know counts for the trainer's one
  profession, no second row" and "a trainer of whom only unknown entries are known keeps a ? row".
- Protocol / schema: unchanged.
- CHANGELOG: none; 073 is unreleased, its own Unreleased line covers the corrected behaviour.

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` | OFFLINE | before: 513 passed, 5 failed; after: 518 passed, 0 failed | pass | 2026-12-04 |
| reported symptom gone | `/reload`, Misc Items -> Trainers: the fishing trainer once, as Fishing, 2 recipes | IN-GAME | user: "works fine" (2026-12-04) | pass | 2026-12-04 |

## Open questions
- Is 7731 the Fishing skill rank (the recipe list then names it by its spell)? (needs: game; does not change the fix)

## Accepted gaps
- none yet
