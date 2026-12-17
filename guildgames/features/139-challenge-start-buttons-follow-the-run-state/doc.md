# Challenge Start buttons follow the run state

Status: verifying | Since version: unreleased | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The Start button of this week's active challenge shows what the run is doing: "3, 2, 1" from the click, Running
while it is on (the status line's time left ticks each second), Done after it, and Solo only while you are grouped.
The perfect circle row's button counts down too and reads Stop while the attempt runs; a click stops it.

## How to use
- UI: `/gg` > Challenges. Hover a button that is off to see why.
- Commands: none new (dev: `/ggd ch run short 60`, `/ggd ch add circle` to try it).

## How it works
- Data (SavedVariables): no change.
- Messages: no change.
- Modules: `Core/View/Model.lua` `Model.ChallengeStartState` / `Model.CircleStartState` (pure: state, word, on/off,
  status line, tooltip); `UI/ChallengesView.lua` reads the tracker (`countdown`, `circle`) and the run
  (`Challenges.Running`, `RunOf`), redraws on `CHALLENGES_CHANGED`, `CHALLENGE_COUNTDOWN`, `CIRCLE_CHANGED` and on
  show, and runs a 1 s ticker only while a run is on and the panel is visible.

## Localization
New: "Running", "Done", "Solo only", "The run starts in {seconds}..." (enUS keys, deDE Läuft / Erledigt / Nur solo /
Der Lauf beginnt in {seconds}...). The circle's Stop uses the existing "Stop" (Stoppen).

## Limits and known issues
- The circle button stays on while mounted or indoors: the click says why in chat (the panel does not follow the
  mount state).
- No Stop for the weekly active run (non-goal).

## Changelog line
- Challenges panel: the Start buttons show the run's real state (3, 2, 1, Running, Done, Solo only); the circle row's button stops an attempt.
