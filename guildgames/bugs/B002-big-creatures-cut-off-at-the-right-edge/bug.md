# B002 Big creatures cut off at the right edge

- Status: verifying
- Severity: S3
- Reported: 2026-11-28
- Found in: 0.15.x, in-game check of feature 043
- Fixed in: -
- Links: [log](log.md)

## Report
- Who saw it: the user
- Build / version: 0.15.x
- Where: Survivor and/or Companion Dash (not stated which), with a really big creature
- What happened (their words): "really big creatures are still cut off at the right side"
- Expected: every model fits its box (feature 043 R1)
- How often: with really big creatures

## Reproduction
- Steps: make a very big creature the active companion (or have big monsters in Dash), open the game
- Offline repro: none yet (043's framing test only checks the height fit)

## Hypotheses (not shown yet)
- H1: the 043 fit scales the camera by model **height** only (x1.15, padded frames); a wide model's width or
  horizontal offset is not fitted, which matches a cut on one side. Files: `UI/CompanionModel.lua`,
  `UI/SurvivorArena.lua`, `UI/RunnerView.lua`.

## Root cause
Not reproduced. The report was made with model frames 1.15 times the creature size. Since then the frames grew: 1.8 times
for every creature in a game (`ModelView.PRESET.actor.pad`) and 2 times in Companion Survivor (`PET_PAD`), which leaves
room at the sides too. Whether that is enough for the reported creature is not confirmed in the game.

## Fix
- Change: none beyond the larger frames that are in since 1.5.0; a test keeps them from shrinking
- Regression test: `tests/test_model_view.lua` "every preset is complete ..." (both sizes). It cannot show the cut itself.
- Protocol / schema: unchanged
- CHANGELOG: none (the change is already released)

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| frame room | `luajit tests/run.lua` | OFFLINE | test_model_view, preset test | pass | 2026-12-26 |
| reported symptom gone | in game: same creature in Survivor and Dash, nothing cut off | NOT-VERIFIED | needs the user | | |

## Open questions
- Survivor, Companion Dash, or both? Which creature? (needs: user)
- The "survivor companion was framed" line from `/gg caught log 5 model` (needs: user)

## Accepted gaps
- none yet
