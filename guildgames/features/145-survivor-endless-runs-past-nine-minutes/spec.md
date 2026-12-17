# 145 Survivor endless runs past nine minutes: spec

- Status: verifying
- Created: 2026-12-16
- Target version: 1.14.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A Survivor run is only lost to enemies the player can see, and strong builds can survive clearly longer than the
current wall at about 9 minutes.

## Live data (local SavedVariables, 2026-12-16 09:48; own and synced guild boards, names left out)
- Survivor daily bests across the guild: 0:52, 1:10, 1:15, 1:32, 1:37, 2:16, 3:00, 6:15, 6:16, 7:30, 8:26, 9:13, 9:41,
  11:38, 12:12. Long runs end between 8:26 and 12:12; own journal: `result=lost time=581.4` (9:41), 2026-12-15.
- Evidence file: evidence/live-board-2026-12-16.txt (written 2026-12-16 at planning, without names).

## Findings (READ-ONLY, to be proven in T1)
- H1 draw cap: `UI/SurvivorArena.lua:28` draws at most `MAXIMUM_DRAWN_ENEMIES = 120`, in list order (oldest first).
  The simulation has no cap, so every enemy past 120 is invisible but still walks to the tower and hits it.
- H2 spawn rate: `Survivor.Difficulty` reaches its 0.16 s floor at about 2:10 (6 spawns a second) and never stops.
- H3 health: `(1 + t/50 + (t/70)^2.1) * Frenzy(t)`: about 85 x 12 = ~1000x at 9:00, ~1600x at 10:00 (frenzy 2.5 per
  minute from 4:00 to 6:00, then 1.25 per minute). Enemies stop dying, the alive count explodes, H1 hides them.

## Requirements
- R1: Measure first: a headless run (pure Survivor with a fixed seed and the dev bot build) reports per minute: alive
  enemies, enemies beyond the draw cap, damage taken from undrawn enemies. Result in log.md before any change.
- R2: Alive cap: never more than `Survivor.MAXIMUM_ENEMIES` (= the draw cap, 120) enemies alive. A spawn over the cap
  waits in a backlog and enters when a slot frees up (the run still gets harder through health and frenzy).
- R3: Every alive enemy is drawn (the cap and the draw pool are the same constant; a test asserts it).
- R4: Difficulty retune so the headless strong build reaches a target of about 12-15 minutes and a weak one still ends
  by 6-8 minutes (numbers from R1; see Decisions). Payouts are unchanged (ENDLESS_MAXIMUM_PERCENT at 6 minutes).
  Done: only the frenzy after 6:00 changed (`FRENZY_GENTLE_GROWTH` 1.25 -> 1.05 per minute); everything up to 6:00,
  the fixed targets and the payouts play exactly as before.
- R5: Run end journal line adds `maxAlive` and `backlog` (DEBUG), so the next live check has the data.

## Non-goals
- New weapons or passives (feature 138). Changing payouts, the board or the stake rules.

## Design
- `Core/Minigames/Survivor.lua` (changed, pure): `MAXIMUM_ENEMIES` (120), `MAXIMUM_BACKLOG` (1000); `step` counts due
  spawns into `run.backlog` and lets them in while fewer than the cap are alive; `run.maxAlive`; `FRENZY_GENTLE_GROWTH`
  1.05.
- `UI/SurvivorArena.lua` (changed): draw pool = `Survivor.MAXIMUM_ENEMIES` (exposed as
  `SurvivorArena.MAXIMUM_DRAWN_ENEMIES`); the run-end debug line carries `maxAlive` and `backlog`.
- `tests/test_survivor_cap.lua` (new), a draw test in `tests/test_games_ui.lua`, and the console tool
  `tools/survivor_sim.lua` (dev only: tools/ is not shipped).
- Data shape: none (runs are not saved mid-run; board values unchanged). Message shape: none.

## Tasks
- [x] T1 (M): headless measurement (R1) + live board evidence file. Verify: output pasted into log.md.
- [x] T2 (M): alive cap + backlog. Verify: test_survivor_cap (never > cap, backlog drains, seed replay identical).
- [x] T3 (S): draw cap from the same constant. Verify: test asserts equality.
- [x] T4 (M): retune with the headless sim. Verify: sim table (strong/weak build end times) in log.md.
- [x] T5 (S): run-end journal fields, CHANGELOG, README. Verify: suite green; in-game endless run, journal line.

## Review Focus
1. RF1: backlog grows without bound in very long runs -> capped counter, no table growth. Pinned by: T2
2. RF2: the same seed must play the same with and without the UI (headless == in game). Pinned by: T2
3. RF3: guild board fairness: runs before the change were harder/easier -> note in CHANGELOG; boards reset weekly. Pinned by: T5
4. RF4: frame time with 120 enemies at the minimum spawn interval stays as today or better. Pinned by: T4 (in-game)

## Cross-cutting checklist
- [x] Protocol: unchanged (board values keep their meaning: seconds survived).
- [x] Stored data: none.
- [x] Trust model: unchanged.
- [x] Localization: none.
- [x] Load order: unchanged.
- [x] Packaging: sim tool in tools/ (not in pipeline.json `ship`).
- [x] UI layout: n/a.
- [x] 3D models: n/a.
- [x] Tests: tests/test_survivor_cap.lua, tests/test_games_ui.lua, tools/survivor_sim.lua.
- [x] Docs: CHANGELOG (balance note), doc.md.

## Decisions
- 2026-12-16: measure before changing (the 9-minute wall has three causes; the data says which one dominates).
- 2026-12-17: target taken as proposed (strong build about 12-15 minutes, weak still ends by 6-8); the user asked to
  build the chain and validate at the end, so they can change it then.
- 2026-12-17: the "strong" bot is the end build placed at the start (nova, cleave, lightning, starfall, smite, knives,
  every passive maxed): bots that pick cards die in the first minutes, so they cannot measure the late wall. The "weak"
  late build is the same without nova and cleave (no slow, no knockback).
- 2026-12-17: retune only after 6:00 (the gentle frenzy), so short targets, the payout minutes and the early game are
  unchanged.

## Open questions
- none (target taken as proposed, see Decisions)
