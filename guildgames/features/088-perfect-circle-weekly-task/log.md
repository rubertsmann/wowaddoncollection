# 088 Perfect circle weekly task: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-08 16:30 | PLAN | Feature created
- Did: scaffolded `features/088-perfect-circle-weekly-task/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-08 16:30 | PLAN | spec filled from the design conversation
- Did: spec.md (R1-R12, RF1-RF5, T1-T6, decisions), verify.md rows and in-game checklist; the draft at docs/superpowers/specs/ was moved here and deleted
- Result: status planned; design reviewed once (walk-out scoring fixed, keyboard circle left to the in-game check RF5)
- Evidence: n/a
- Next: T1, `Core/Data/Circle.lua` and `tests/test_circle.lua` (tests first), when the user starts the build

## 2026-12-08 16:58 | BUILD | T1-T5: Circle module, pool entry, tracker, live display, Start, texts, docs
- Did: new `Core/Data/Circle.lua` (+ both TOCs and `tests/run.lua` before Challenges); `Core/Data/Challenges.lua` (METRICS.circle,
  pool entry `circle` appended, `nextValue`/`scopeStep` circle, `InWeek`, `ValueText`); `Core/View/Model.lua` (decoded values);
  `Core/Game/ChallengeTracker.lua` (BeginCircle/StopCircle/CircleTick/AbortCircle/FinishCircle, own 0.1 s ticker, aborts on
  group and loading screen; the run refuses during an attempt); `UI/ChallengeBanner.lua` (live display + Stop + result);
  `UI/ChallengesView.lua` (Start on the circle row); `UI/ChallengeDev.lua` (`/ggd ch circle`); deDE; README; CHANGELOG; doc.md.
  Tests: new `tests/test_circle.lua` (11), circle cases in test_challenges, test_challenge_tracker (5), test_challenges_ui (2),
  test_challenge_dev (1); rotation test updated (W53 and W49 shift, 2027-W01 pinned).
- Result: suite green; circle tests passed first try. Simulator shot: row text fits, display renders, 0 Lua errors.
  Note: `load: all TOC files run ...` (test_load.lua:493, rope effect nameplate pin) failed in about 1 of 5 runs during this
  work; it is in the catch rope effect, not touched here: flaky, not investigated.
- Evidence: `luajit tests/run.lua` -> `398 passed, 0 failed`; `evidence/circle-row-and-display.webp` (scenario `evidence/sim-circle.lua`)
- Next: T6: deploy (`python tools/pipeline/deploy.py guildgames`, restart the game: new file in the TOC), `/ggd ch circle`,
  then the in-game checklist in verify.md (needs the user). Ship in a release before 2026-12-28 (W53 shift).

## 2026-12-08 21:08 | VERIFY | T6 in-game checklist; minimum radius raised to 25 yd
- Did: the user ran the in-game checklist with the dev copy: "did that and looked good - the only bad thing was the min
  radius of 2 is way to small - only at about 25 meters it looked like a proper challenge". `Circle.MIN_RADIUS` 2.0 -> 25.0
  (Core/Data/Circle.lua); tests rescaled to the new minimum (tests/test_circle.lua: circles 30 yd, ellipse 45x30, big
  circle 75 yd; tests/test_challenge_tracker.lua circlePath 30 yd; tests/test_challenges_ui.lua "x / 25.0 yd");
  spec/doc/README/CHANGELOG updated; RF5 settled (the keyboard turn circle cannot score any more).
- Result: checklist pass (IN-GAME, user report); suite green after the change
- Evidence: `luajit tests/run.lua` -> `398 passed, 0 failed` (3 runs)
- Next: deploy, `/reload`, one circle at 25 yd+ and one smaller (verify.md row R6b, needs the user); then commit and
  ship in a release before 2026-12-28 (W53 shift)

## 2026-12-08 21:20 | VERIFY | 25 yd minimum checked in game
- Did: the user deployed copy, /reload, circles with the 25 yd minimum
- Result: pass ("looks good"); every verify.md row is OFFLINE or IN-GAME
- Evidence: user report in chat, 2026-12-08
- Next: commit; ship in a release before 2026-12-28; after release, check another member's circle value in the task's
  member list and the first circle podium payout after 2026-W53

## 2026-12-08 21:40 | DONE | released in 1.4.0
- Did: release commit abd5b1e, tag guildgames/v1.4.0, CurseForge file 10145315
- Result: done; every row OFFLINE or IN-GAME
- Evidence: `luajit tests/run.lua` -> `398 passed, 0 failed`; zip sha256 01f51d56...349c reproducible
- Next: none

## 2026-12-08 21:34 | NOTE | correction
- Did: the DONE entry above is stamped 21:40, a guessed time; the release was before 21:34
- Result: n/a
- Evidence: n/a
- Next: none
