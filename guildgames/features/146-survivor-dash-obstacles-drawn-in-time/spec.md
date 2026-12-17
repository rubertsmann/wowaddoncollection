# 146 Survivor Dash obstacles drawn in time: spec

- Status: verifying
- Created: 2026-12-16
- Target version: 1.14.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
In Survivor Dash every obstacle is fully drawn when it comes into view, never popping in late, also when several
appear at once.

## Findings (READ-ONLY, to be proven in T1)
- H1 load time: models load asynchronously (`PROP_LOAD_SECONDS = 5`, `UI/LaneRunnerView.lua:29`); a scene is only
  given to an obstacle once it is inside `VISIBLE_DEPTH`, so the model is still loading when it should be seen.
- H2 pool: at most `PROP_SCENES = 36` model pieces at once; a train is several cars, a high barrier three parts. A busy
  stretch runs out of scenes and later obstacles wait for a free one.
- The course itself is generated 140 m ahead (`LaneRunner.LOOKAHEAD`), so the data for a buffer is already there.

## Requirements
- R1: Measure first: a dev counter (`/ggd lane stats`) per run: obstacles that became visible without their model,
  frames until the model showed, times the scene pool was empty. Journal at run end.
- R2: Prefetch buffer: obstacles in `[VISIBLE_DEPTH, VISIBLE_DEPTH + PREFETCH_DEPTH]` get their scenes and start
  loading hidden (alpha 0) before they become visible; at most `PREFETCH_PER_FRAME` new loads a frame.
- R3: Pool sized from the worst case in view + buffer (from R1 data); an empty pool is journaled once per run.
- R4: Nothing inside view is blank: until its model shows, an obstacle is drawn from its texture fallback (existing
  path), so it can always be seen and dodged.
- R5: Frame rate does not drop below today's in a busy stretch (in-game check).

## Non-goals
- New obstacle models or kinds (`guildgames-prop-models` skill). Track or speed changes.

## Design
- `UI/ModelView.lua` (changed): `ModelView.SceneWarm(scene, fileID, create)` / `scene.Warm`: whether this scene's own
  actor of a file is drawn (each actor loads its model on its own, also when the loader already drew the file);
  `create` makes it invisibly so it starts loading.
- `UI/LaneRunnerView.lua` (changed): `drawProps(obstacle, distance, visible)` gives every piece up to
  `VISIBLE_DEPTH + PREFETCH_DEPTH` (40 m) its scene, warms it and puts it with alpha 0 until every piece in view is
  drawn; until then the texture slot draws the obstacle (R4). New loads ahead of view: `PREFETCH_PER_FRAME` (4).
  `warmPool()` spends the rest of that budget giving free scenes an invisible actor of every drawn obstacle file, so a
  scene handed out (also at a run's start, where rows are already in view) already holds its model.
  `PROP_SCENES` 36 -> 64. Counters `LaneRunnerView.stats`, reset at Start, journaled at run end
  (`model.lanes` "a run's obstacle models"); the first empty pool of a run journals a WARNING.
- `Core/Minigames/LaneRunner.lua`: unchanged.
- `UI/DevProbe.lua`: `/ggd lane stats`.
- Data/message shape change: none.

## Tasks
- [x] T1 (S): stats counters + `/ggd lane stats`. Verify: in-game dev run, stats pasted into log.md.
- [x] T2 (M): prefetch buffer. Verify: test_load smoke with a scripted run (no errors, hidden scenes assigned ahead),
  in-game stats: late obstacles = 0.
- [x] T3 (S): pool size from T1 data, journal on empty pool. Verify: stats.
- [x] T4 (S): CHANGELOG. Verify: suite green.

## Review Focus
1. RF1: an obstacle is passed before its model loads (very fast run) -> texture shown, scene freed. Pinned by: T2
2. RF2: a model file that never loads (5 s rule) -> next file / texture, no endless reload. Pinned by: T2
3. RF3: prefetched scenes of obstacles removed from the course (run end, restart) -> all freed. Pinned by: T2

## Cross-cutting checklist
- [x] Protocol: unchanged.
- [x] Stored data: none.
- [x] Trust model: n/a.
- [x] Localization: dev output only (English, dev build).
- [x] Load order: unchanged.
- [x] Packaging: unchanged.
- [x] UI layout: n/a (scene drawing).
- [x] 3D models: props use the lane view's own scene pool (the existing exception for props, see the
      `guildgames-prop-models` skill); no new model frames.
- [x] Tests: scripted run in test_load or tests/test_lane_prefetch.lua.
- [x] Docs: CHANGELOG, doc.md.

## Decisions
- 2026-12-16: "Survivor sprint" = Survivor Dash (LaneRunner). Measure before tuning.
- 2026-12-17: the in-game measurement (T1) is not a gate for T2/T3: the counters ship with the fix and the in-game run
  proves both. Pool size from an offline worst case instead (scripted runs at the top speed with a pessimistic 4.8 m
  car: peak 24-36 of 36, cap reached once) -> 48.
- 2026-12-17: in game the tram car's box is 18.4 x 11.4 x 17.4 (fitted: 3.4 m long, shorter than assumed); the
  scripted worst case with that box peaks at 47 -> `PROP_SCENES` 64. In-game run (478 m): peak 32, late 0.
- 2026-12-17: a piece that never draws in its scene keeps its obstacle on the texture stand-in (visible, dodgeable);
  no reload loop.

## Open questions
- none
