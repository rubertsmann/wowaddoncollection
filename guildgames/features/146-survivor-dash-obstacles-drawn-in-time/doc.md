# Survivor Dash obstacles drawn in time

Status: draft | Since version: 1.14.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Survivor Dash obstacles (trains, ramps, barriers) appear fully drawn as they come over the horizon, also in busy
stretches with several trains at once. An obstacle whose model is not ready yet is shown as its flat stand-in, never
as an empty spot or with a missing car.

## How to use
- UI: nothing to do; Games tab -> Survivor Dash.
- Commands (dev build): `/ggd lane stats` prints the counters of the current or last run.

## How it works
- Each model piece has its own ModelScene, and each scene's actor loads its model on its own. Pieces up to 40 m beyond
  view get their scene and load invisibly (at most 4 new loads a frame); idle frames give free scenes an invisible
  actor of every obstacle model, so a scene usually already holds its model when it is handed out.
- An obstacle is drawn from models only when every piece in view is drawn; otherwise its texture stand-in is drawn.
- Pool: 64 scenes (was 36), sized from scripted worst-case runs with the real tram car (3.4 m once fitted): peak 47.
- Counters: `LaneRunnerView.stats` (late obstacles and frames, empty-pool hits, peak scenes, prefetched pieces),
  journaled at each run's end under `model.lanes`.
- Data (SavedVariables): no change. Messages: no change.

## Localization
Dev output only (English).

## Limits and known issues
- A piece whose actor never draws keeps that obstacle on its stand-in for the session (visible and dodgeable).
- Whether a hidden ModelScene loads its actors is a client fact still to be confirmed in game; if not, the first rows
  of a run may show as stand-ins for a moment.

## Changelog line
- Survivor Dash: obstacles load before they come into view, so none pops in late or misses a part.
