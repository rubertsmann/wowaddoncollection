# 192 Survivor shared physics for monsters: spec

- Status: verifying
- Created: 2026-12-21
- Target version: next GuildGames minor after 1.20.0 (with 189 T13 Darkness)
- Owner: claude (build), user (decisions, in-game checks)
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | used by [189](../189-survivor-paths-for-ten-abilities/spec.md) T13 Void, T3 Shockwave, T8 Bramble, T4 Frost nova

## Goal
All movement that abilities force on monsters (knockback, pull, ring pushes, roots, slows) goes through one shared,
pure motion module in the TypeScript rules. Each skill states what it does to monsters as a named force preset (data)
and one call, so any new skill gets physics without writing its own movement code.

## Why
Today every ability moves monsters its own way: `push()` teleports a monster N px away from the tower (cleave, quake,
phoenix), the nova/chill/frost aura/bramble root are separate fields read by one `factor` line in `moveEnemies`, and
monsters pass through each other. The planned paths need much more: Void pulls monsters into a hole for 2 s,
Shockwave runs out as a ring that pushes, Bramble roots once. Built one by one, each would bring its own clamps and
its own bugs (the 188 lesson: a push that held every monster off the tower stalled the run).

## How a skill uses it (the shared function)
```ts
// rules/data.ts: one row per thing a skill does to monsters (numbers only, no code)
Survivor.FORCES = {
    cleave:    { kind: "impulse", pixels: 10, from: "tower" },
    quake:     { kind: "impulse", pixels: 6,  from: "point" },
    phoenix:   { kind: "impulse", pixels: 40, from: "tower" },
    shockwave: { kind: "ring",   pixels: 20, radius: 1.6, seconds: 0.3, once: true },   // radius x the cleave radius
    void:      { kind: "pull",   speed: 60, radius: 90, seconds: 2, core: 25, stopAtCentre: true },
    bramble:   { kind: "hold",   seconds: 0.3, perLevel: true, once: true },
    nova:      { kind: "slow",   factor: 0.45, seconds: 2 },
    chill:     { kind: "slow",   factor: 0.7 },
};
// rules: a skill names its preset; reach, level, might... come in as `scale`
Motion.Open(run, "void", x, y, scale);   // fields (pull, push, ring) live in run.fields; scale x the radius
Motion.Apply("cleave", enemy, scale);     // per-monster forces (impulse, hold, slow); scale x pixels or seconds
// a damaging core (Void) is the skill's own hit code: it reads its field from run.fields; Motion only moves
```
- Kinds (closed list; a new kind is a change to motion.ts with its own tests):
  - `impulse`: a velocity kick away from (or, with negative pixels, towards) the tower or a point. The monster slides
    about `pixels` and slows down through friction over about 0.2 s, instead of jumping.
  - `pull` / `push`: a circular field at a point for some seconds that moves every monster inside towards or away
    from its centre (px/s), with an optional damaging core.
  - `ring`: a field whose edge runs out from a point; each monster is pushed once when the edge passes it.
  - `hold`: a root, which sets walking speed to 0. Forces still move a rooted monster.
  - `slow`: a share of walking speed for some seconds. Slows multiply, but the result never drops below `SLOW_FLOOR`.
- Response (how far a force moves a monster) comes from its speed: `speed / 24`, kept between 0.5 and 1
  (`FORCE_RESPONSE_BASE`, `_MIN`, `_MAX`). That gives spider 1, wolf 1 (capped from 1.9) and bear 0.58, so slow
  monsters take weaker knockback and weaker pulls. It also gives the planned "bosses half".
- One step (`Motion.Step(run, dt)`, called where `moveEnemies` now moves monsters), in a fixed order:
  1. walk towards the tower × speed factor;
  2. add the field velocities and the impulse velocity;
  3. apply friction;
  4. clamp: never inside the tower's contact ring, never past a pull's centre, never outside the arena, never faster
     than `MAX_FORCE_SPEED`.
- Only `rules/motion.ts` writes a monster's `x`/`y`. A test fails if any other rules file assigns `enemy.x`/`enemy.y`.

## Requirements
- R1 `survivor/src/rules/motion.ts` (new, pure, in both builds): `Apply`, `Step`, `SpeedFactor`, `Clear`; the
  `FORCES` presets in `rules/data.ts`; the types in `rules/types.ts` (`Force`, `Field`, enemy `vx`/`vy`).
- R2 All current movement moves into it with the same behaviour: cleave/quake/phoenix push, nova slow, frost
  chill, frost aura, bramble root, the walk itself. Only the knockback changes, from a jump to a slide (T2).
- R3 Fields: at most `MAXIMUM_FIELDS` (8) at once, the oldest replaced; each field ends after its seconds, at run
  end and on undying (the tower rises). A field emits one `field` event when it opens and one when it closes, so
  both hosts can draw it.
- R4 Clamps hold in every step for every monster: outside the contact ring, inside the arena, never past a pull
  centre within one step, speed capped. A rooted monster stays rooted (no walking) but forces still move it.
- R5 Run-length bound: no bot run with the strongest crowd control (cleave + shockwave + void + nova + bramble +
  frost aura) holds every monster off the tower for good. The run length stays within the 188 bound, measured by
  the bot runs.
- R6 Parity: Lua and JS stay within the golden tolerance (`npm test`). The golden fixtures are re-recorded once, as an
  intended change, when knockback becomes a slide (and when separation goes in).
- R7 Speed: 120 monsters at 30 steps/s in WoW with no frame drop. Monsters do not collide, so the cost is one pass
  over the monsters per field.
- R8 How to use it is written down: the skill `guildgames-survivor-new-path` gets a "Physics" row (pick a
  `FORCES` preset or add one; never move monsters directly), and `docs/` gets a short motion page.

## Non-goals
- Physics for projectiles, imps or the tower (projectiles keep their own flight code).
- Monsters pushing each other apart (no collisions; decided 2026-12-21), hitting each other for damage, or bouncing
  off walls.
- New skills themselves: Void, Shockwave, Bramble and the others are built in 189 on top of this.

## Design
- Files touched: `survivor/src/rules/motion.ts` (new); `rules/rules.ts` (`push`, the `factor` line, `enemy.x =` in
  `moveEnemies` replaced by Motion calls; undying and run end call `Motion.Clear`); `rules/data.ts` (`FORCES`,
  `MAXIMUM_FIELDS`, `MAX_FORCE_SPEED`, `FRICTION`); `rules/types.ts`; the host entries (export
  `Survivor.Motion`); `Core/Minigames/Survivor.lua` (generated); `tests/test_survivor_motion.lua` (new);
  `tests/fixtures/survivor_golden.lua` (re-recorded); the Play tab and the WoW arena (T6: a generic field cue, a
  circle with particles drawn from `run.fields`, which the Void, Shockwave and later cues reuse).
- Data shape: runs are not stored, so there is no migration. Messages: no change.
- Pure logic lives in: `rules/motion.ts`. The hosts only draw `run.fields` and the field events.

## Tasks
- [x] T1 (M): motion.ts seam with the same behaviour: walk, speed factor (nova/chill/aura/root), `push` as a
  same-step impulse. Verify: goldens unchanged (`npm test`, `luajit tests/run.lua`), and the test that only
  motion.ts writes `enemy.x`/`enemy.y`. Done as `Motion.Apply / Tick / SpeedFactor / Walk`, with the `FORCES`
  presets for today's movers already in (cleave, quake, phoenix impulses; bramble hold; nova, icelance, chill slows);
  `Step` and `Clear` come with T2/T3.
- [x] T2 (S): knockback slides (velocity and friction, response from speed). Verify: motion tests (a cleave moves a
  spider about 10 px over about 0.2 s, a bear about 0.58x that and a wolf the same as a spider); goldens re-recorded
  (intended).
- [x] T3 (M): fields (`pull`, `push`, `ring`), `MAXIMUM_FIELDS`, `Clear` on undying and run end, field events.
  Verify: motion tests (never past the centre, at most 8 fields, a ring pushes each monster once, cleared on
  undying).
- [x] T5 (S): the `FORCES` presets for all current movers, docs, and the skill's "Physics" row. Verify: a test that
  every preset is used and every kind is known.
- [x] T6 (M): field cue in the Play tab and the WoW arena (circle, inward or outward particles). Verify: browser
  check, then in game.
- [x] T7 (S): run-length bound with a crowd-control bot (R5). Verify: bot runs, log line.
- Then 189 T13 Darkness (Imps / Void) uses `Motion.Open(run, "void", x, y)`.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a pull centre next to the tower: monsters are pulled into the contact ring. Expected: the contact clamp
   wins, and they stop at the ring. Pinned by: T3.
2. RF2: two pulls overlap, or a pull meets a ring push. Expected: the velocities add, then the speed cap and the
   clamps hold, so no monster flies out of the arena. Pinned by: T3.
3. RF3: a fast wolf (response 1) knocked by phoenix (40 px) slides out of the arena. Expected: clamped to the arena
   edge. Pinned by: T2.
4. RF4: undying or run end while a field is open. Expected: every field is gone, and no field events come after
   the close. Pinned by: T3.
5. RF5: all crowd control at once holds the line forever, so the run never ends. Pinned by: T7.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: n/a, nothing sent.
- [x] Stored data: n/a, runs are not saved.
- [x] Trust model: n/a, no peer data.
- [x] Localization: n/a, no new text (cues are drawings).
- [x] Load order: none in the TOC. motion.ts is compiled into Core/Minigames/Survivor.lua.
- [x] Packaging: no change.
- [x] UI layout: field cue drawn inside the arena clip (T6).
- [x] 3D models: n/a.
- [ ] Tests: tests/test_survivor_motion.lua, goldens re-recorded, the bot run bound.
- [ ] Docs: docs/ motion page, skill guildgames-survivor-new-path, CHANGELOG.

## Decisions (user answers and design choices, newest last)
- 2026-12-21 (user): plan shared physics first, then Darkness (shadow bolt paths), then the other fully planned
  paths (Thorns, ...).

- 2026-12-21 (user): no collisions between monsters; they keep overlapping (T4 dropped).
- 2026-12-21 (user): knockback becomes a slide (T2).
- 2026-12-21 (user): the response to forces comes from a monster's speed, so slow monsters take weaker knockback. The
  numbers (base 24, kept between 0.5 and 1) are a design choice and can be tuned.
- 2026-12-21 (build): the response is capped at 1, not 1.5: wolves knocked 1.2x or 1.5x were held off the tower for
  good, filled the 120-monster cap and the full-build bot runs never ended (30:00). At 1 they end at 15:35 / 15:23.

## Open questions
- none
