# 139 Challenge Start buttons follow the run state: spec

- Status: verifying
- Created: 2026-12-16
- Target version: 1.14.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
The Start button of this week's active challenge and of the perfect circle row always show the run's real state
(ready, counting down, running, done, blocked), from the click on and after a `/reload`.

## Requirements
- R1: A click on the active card's Start changes the button in the same frame: disabled, label `3`, `2`, `1` while the
  countdown runs; the status line shows the countdown too.
- R2: While the run is on, the button reads "Running" (disabled) and the status line's time left ticks every second
  while the Challenges view is shown.
- R3: After this week's run the button reads "Done" (disabled). Grouped: "Solo only" (disabled), reason in the tooltip.
- R4: A group join during the countdown or the run puts the button back to its true state (Start when allowed again).
- R5: The circle row's button: "Start" -> countdown -> "Stop" while the attempt runs (calls `ChallengeTracker.StopCircle`,
  like the banner's Stop) -> back to "Start"/disabled when the attempt ended. Disabled while the active run or its
  countdown is on (`Tracker.CanStartCircle`).
- R6: After `/reload` during a run, the button shows "Running" (state from `Challenges.Running()`, not from the click).

## Non-goals
- Changing the run rules, rewards or the countdown length. A Stop for the weekly active run (it has none today).

## Design
- Root cause (READ-ONLY, `UI/ChallengesView.lua:178`): `activeStatus` ignores `ChallengeTracker.countdown`, so the
  button stays "Start"/enabled for the 3 s; the view never listens to `CHALLENGE_COUNTDOWN`; the running status is
  only redrawn on `CHALLENGES_CHANGED`, so its time left freezes; the circle button only toggles enabled.
- `Core/View/Model.lua` (changed): `Model.ChallengeStartState(facts)` -> `{ state, label, enabled, tooltip }` for the
  active card and `Model.CircleStartState(facts)` for the circle row. Facts: running, countdown seconds, run done,
  grouped, circle phase. Pure.
- `UI/ChallengesView.lua` (changed): both buttons from those states; listens to `CHALLENGE_COUNTDOWN`; a 1 s ticker
  only while the view is shown and a run or countdown is on.
- `Locales/*.lua`: "Running", "Done", "Solo only" (EN/DE).
- Buttons keep their layout size: the word is set with `SetText` (not `SetLabel`, which widens the button).
- The circle button is off only during the active run or its countdown and while grouped; mounted or indoors it stays
  on and the click says why in chat (the view does not follow the mount state).
- The 1 s ticker runs only while a run is on and the panel is visible; the countdown digits come from
  `CHALLENGE_COUNTDOWN`, so the countdown needs no ticker. The panel's OnShow redraws, OnHide stops the ticker.
- Data shape change: none. Message shape change: none.

## Tasks
- [x] T1 (S): `Model.ChallengeStartState` + `CircleStartState`. Verify: tests/test_challenge_start_state.lua (every state).
- [x] T2 (M): ChallengesView uses them, countdown event, 1 s ticker while shown. Verify: test_load smoke (click Start ->
  label `3`), in-game: click Start, watch 3-2-1-Running-Done.
- [x] T3 (S): circle row Start/Stop. Verify: test_load smoke, in-game circle attempt.
- [x] T4 (S): CHANGELOG, README line. Verify: suite green.

## Review Focus
1. RF1: click Start while grouped -> button stays "Solo only", chat refusal as today, no countdown state. Pinned by: T1
2. RF2: join a group in second 2 of the countdown -> button back to "Solo only", not stuck on `2`. Pinned by: T1, T2
3. RF3: `/reload` mid-run -> "Running" with the right time. Pinned by: T1
4. RF4: view hidden during the run -> no ticker runs (CPU). Pinned by: T2
5. RF5: run ends by its timer while the view is open -> "Done" without reopening. Pinned by: T2

## Cross-cutting checklist
- [x] Protocol: unchanged (local UI only).
- [x] Stored data: none.
- [x] Trust model: n/a (own state only).
- [x] Localization: four new strings (three labels + the countdown status), EN/DE; German labels must fit the 120 / 70 px buttons (layout test).
- [x] Load order: unchanged.
- [x] Packaging: unchanged.
- [x] UI layout: button labels one line within their button; checked with the deDE strings (length test; in-game look open).
- [x] 3D models: n/a.
- [x] Tests: tests/test_challenge_start_state.lua + 4 tests in tests/test_challenges_ui.lua (grouped, countdown 3..1, running, done, circle phases, reload).
- [x] Docs: CHANGELOG, README, doc.md.

## Decisions
- 2026-12-16: labels are short words on the button, the reason sentence goes to the tooltip (docs/ui-rules.md 2).
- 2026-12-16: state order: running > done > grouped > countdown > circle attempt > ready (a used run says Done even
  while grouped; a group beats a countdown the tracker has not dropped yet).
- 2026-12-16: the run's Start during a circle attempt shows "Start", off, reason in the tooltip (the tracker refuses it).

## Open questions
- none
