# 146 Survivor Dash obstacles drawn in time: spec

- Status: planned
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
- `UI/LaneRunnerView.lua` (changed): prefetch pass before the draw pass; pool size constant; stats counters.
- `Core/Minigames/LaneRunner.lua` (unchanged unless a helper for "obstacles in depth range" is needed: pure).
- `UI/DungeonDev.lua`/dev command file: `/ggd lane stats`.
- Data/message shape change: none.

## Tasks
- [ ] T1 (S): stats counters + `/ggd lane stats`. Verify: in-game dev run, stats pasted into log.md.
- [ ] T2 (M): prefetch buffer. Verify: test_load smoke with a scripted run (no errors, hidden scenes assigned ahead),
  in-game stats: late obstacles = 0.
- [ ] T3 (S): pool size from T1 data, journal on empty pool. Verify: stats.
- [ ] T4 (S): CHANGELOG. Verify: suite green.

## Review Focus
1. RF1: an obstacle is passed before its model loads (very fast run) -> texture shown, scene freed. Pinned by: T2
2. RF2: a model file that never loads (5 s rule) -> next file / texture, no endless reload. Pinned by: T2
3. RF3: prefetched scenes of obstacles removed from the course (run end, restart) -> all freed. Pinned by: T2

## Cross-cutting checklist
- [ ] Protocol: unchanged.
- [ ] Stored data: none.
- [ ] Trust model: n/a.
- [ ] Localization: dev output only (English, dev build).
- [ ] Load order: unchanged.
- [ ] Packaging: unchanged.
- [ ] UI layout: n/a (scene drawing).
- [ ] 3D models: props use the lane view's own scene pool (the existing exception for props, see the
      `guildgames-prop-models` skill); no new model frames.
- [ ] Tests: scripted run in test_load or tests/test_lane_prefetch.lua.
- [ ] Docs: CHANGELOG, doc.md.

## Decisions
- 2026-12-16: "Survivor sprint" = Survivor Dash (LaneRunner). Measure before tuning.

## Open questions
- none
