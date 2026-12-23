# 193 Survivor shared effect building blocks: spec

- Status: verifying
- Created: 2026-12-21
- Target version: 1.22.0 (with the 189 paths)
- Owner: claude, plan reviewed by the user
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | serves [189](../189-survivor-paths-for-ten-abilities/spec.md) | builds on [192](../192-survivor-shared-physics-for-monsters/spec.md)

## Goal
Give the Survivor rules a small set of shared building blocks: statuses, damage areas, chains, friendly units,
directional motion and a hit context. The planned 189 paths then become mostly data and a short rule each, not
eleven new loops.

## Why (what the planned paths have in common)
The 189 plan has eleven abilities that are not built yet (T1-T5, T7, T14-T18). Read side by side, they reuse a handful
of mechanics. Today each of those mechanics is hand-written once per ability in `survivor/src/rules/rules.ts`:

| Mechanic | Already in the code (each with its own fields and loop) | Planned in 189 |
|---|---|---|
| **Status on a monster** (a timer, a strength, a tick, a stacking rule) | `burn`/`burnDps` (fire), `poison`/`poisonDps`/`jumped` (Venom), `mark`/`markBonus` (Highlight), `star`/`starDps` (Prickly), `chill` | Needle bleed (stacks, refresh all), Scorch (until death, strongest wins), Bite chilled tint, Big stun tint, Iced `iced` |
| **Constant damage area** (thorn-like ticks, element at the thorns rates) | thorns, Prickly star, Napalm/trail `zones` with `groundAt` | Infinite ∞ band, Zero disc, Tesla field, Beam line, Volcano fireballs |
| **Pulse** (hit every monster in a shape once) | `blast()`, Frost nova, `quake()` | Blast ring, Tesla pulse, Surge (whole arena), Glacier forming |
| **Chain / jump** (from monster to monster, each once) | storm `arc()`, `poisonJump()` | Tesla jumps + sub-jumps, Bite (touching), Bouncy hops, Surge "never chains" |
| **Friendly unit** (moves by itself, hits on contact, capped, ends on undying) | imps (`run.imps`, `moveImps`), void holes | Dog, Volcano, Ring bolts, Knockout blocks, Infinite blade, whirlwinds, ice blocks |
| **Targeting rule** | nearest, random, spiral | farthest (Beam), highest health (Banish), prefer unmarked (Scorch), nearest not yet hit (Bouncy) |
| **Motion** | `knock` always away from the tower, one FRICTION | direction along a vector (Iced), toward a point (Bouncy drag), per-preset friction (Knockout, slip), low friction while `iced`, new field kinds `wall`, `vortex`, `gradient`, hold `stun` |
| **Follow-up flags** (the 189 RF1 spawn cap) | `jumped`, `quiet`, `as`, source `undefined` for follow-ups, `rooted` | volcano kills do not count, Surge arcs never chain, Bite arcs never chain, whirlwinds never open whirlwinds |
| **Per-monster draw/tick timers** | `zapAt`, `groundAt`, `starAt`, `spark` | one per new area and unit |

## Requirements
- R1: **Status.** One status store per monster (`enemy.status[key]`) and one table `Survivor.STATUSES` in `data.ts`.
  Each row gives the stacking rule (`strongest`, `refresh`, `stack`, `until-death`), the tick (damage per second or
  none), what it changes (damage taken, nothing), what happens on death (`jump` once), and its cue key.
  `Status.Apply(run, enemy, key, strength, seconds, hit)`, `Status.Tick(run, step)`, `Status.Get(enemy, key)`.
  Burn, poison and the Highlight mark move onto it first, with no change to the goldens.
- R2: **Areas.** One list `run.areas` replaces `run.zones` and the per-ability tick loops for constant damage.
  An area has a shape (`circle`, `ring`, `segment`, `band8`), an anchor (`tower`, `point`, `enemy`), a damage per
  second, a tick, a life, a kind with a cap (the oldest goes), and the "thorns line" element rule. One per-monster
  tick timer per area replaces `groundAt`/`starAt`-style fields. Napalm, trail and the Prickly star move onto it first,
  with no change to the goldens.
- R3: **Pulse.** `Pulse(run, shape, damage, hit)` hits every monster inside a shape once and emits one event.
  `blast()` and the nova pulse move onto it, with no change to the goldens.
- R4: **Chain.** `Chain.Walk(run, start, rule)` returns the hops (from, to) of a chain, given the range, branches per
  hop, depth, total cap, the gap rule (centre or edge to edge) and a hit list (each monster once). It never applies
  damage itself. Storm `arc` and `poisonJump` move onto it, with no change to the goldens.
- R5: **Hit context.** `applyHit` takes one `Hit` object instead of loose arguments: `source`, `rate`, `as`,
  `direction` (dx, dy of the projectile), and `followup`. A follow-up hit never spawns anything (no unit, area,
  chain, kill count). This is the single place where the 189 spawn cap (RF1) is enforced.
- R6: **Friendly units.** One list `run.units` with a mover (`seek` nearest, `orbit` the tower, `path` along a curve,
  `fixed`), a contact rule (`explode`, `hit` once per monster per lap/throw, `knock`), a cap per kind, and a life.
  It is cleared at run end and on undying in one place. Imps move onto it first, with no change to the goldens.
  Units have no health: monsters never hit them.
- R7: **Targeting.** `Target.Pick(run, rule, count, exclude)` with the rules `nearest`, `farthest`, `random`,
  `toughest`, `prefer-without:<status>`, `nearest-unhit`. The existing nearest / random / spiral aims call it, with no
  change to the goldens.
- R8: **Motion.** `motion.ts` gains the general pieces the 189 plan names, each with its own test in
  `tests/test_survivor_motion.lua`:
  - a direction on impulses: `Motion.Apply(key, enemy, scale, dx, dy)`, away from the tower when none is given;
  - `toward` a point that stops at the point (drag);
  - `friction` per preset, and low friction while the monster has the `iced` status (motion reads the status, never writes it);
  - the field kinds `wall`, `vortex` and `gradient`, and the hold `stun`.
  Every existing preset behaves exactly as before.
- R9: **No behaviour change.** Every refactor task (R1-R7 onto existing code) leaves all golden runs byte-identical
  and `npm test` within tolerance. The new pieces are unused until the 189 tasks call them.
- R10: **Cues by key.** The Play tab draws statuses, areas, chains and units from a cue table keyed by status, area,
  unit or chain kind (colour, shape, particles). A new path adds a row, not a new branch in `drainEvents`/`draw`.
  The WoW arena gets the same table in 189 T11.

## Non-goals
- No new path, ability or balance change. Numbers stay as they are.
- No monster-vs-unit fights (units have no health, monsters do not target them).
- No change to the path menu, the relation map or the skills page layout.
- No rewrite of projectiles beyond passing their direction in the hit context.

## Design
### Modules (all in `survivor/src/rules/`, built into `Core/Minigames/Survivor.lua` like `motion.ts`)
| New file | Owns | Used by (existing → planned) |
|---|---|---|
| `status.ts` | `enemy.status`, `STATUSES` rules, ticks, death hooks (jump) | burn, poison, mark, star → bleed, scorch, stun tint, chilled tint, iced |
| `areas.ts` | `run.areas`, shapes, per-monster tick, caps, "thorns line" element | napalm, trail, Prickly star → Infinite, Zero, Tesla, Beam |
| `chain.ts` | `Chain.Walk` hops and hit lists | storm arc, poison jump → Tesla, Bite, Bouncy, Surge |
| `units.ts` | `run.units`, movers, contact rules, caps | imps → Dog, Volcano, Ring, Knockout, Infinite blade, whirlwinds |
| `target.ts` | `Target.Pick` rules | nearest, random → farthest, toughest, prefer-without, nearest-unhit |
| `motion.ts` (changed) | direction, toward, per-preset friction, new field kinds | all pushes → Iced (reads `iced`), Bouncy, Knockout, Glacier, Wind, Zero, Big |

`rules.ts` keeps the abilities (when they fire and with what numbers) and calls these modules.
`hurtEnemy`/`applyHit` stay the only places where damage is dealt.

### Ownership rule: statuses vs motion
`motion.ts` keeps owning everything that moves or holds a monster: root, slow, chill, stun, slides.
`status.ts` owns damage over time, damage-taken changes and flags. A status that also needs a cue for a motion effect
(stun stars, chilled tint) reads the Motion timer; it does not keep its own copy. This keeps 192's "only motion.ts
writes x / y" test valid and avoids two timers for one slow (user, Q1). The one link the other way is `iced`: a
status (user, Q2) that `motion.ts` only reads, to lower the friction of a monster that has it.

### Status rows (target table; the first three are moved, not changed)
| Key | Stacking | Tick | Changes | On death | Source |
|---|---|---|---|---|---|
| `burn` | strongest dps, longest time | dps | | | fire element |
| `poison` | refresh, never add | dps (strike-back line, siphon) | | jump once (flag) | Thorns - Venom |
| `mark` | refresh, never add | | damage taken +x, not from its own source | | Starfall - Highlight |
| `star` | refresh, never add | via an `enemy`-anchored area | | ends | Starfall - Prickly |
| `bleed` | `stack`, each hit refreshes all | dps × stacks, no element | | | Multi-shot - Needle |
| `scorch` | strongest, `until-death` | dps, element at thorns rates | | | Smite - Scorch |
| `iced` | refresh, never add | | low friction (read by motion); every projectile hit shoves along the hit's `direction` | ends | Frost nova - Iced (the pulse puts it on every monster in reach for 2 s) |

### Data shape
- `Enemy`: `status?: { [key]: { left, strength, stacks?, flags? } }` replaces `burn`, `burnDps`, `poison`,
  `poisonDps`, `jumped`, `mark`, `markBonus`, `star`, `starDps`, `starAt` and the `*At` tick timers.
- `Run`: `areas`, `units` replace `zones`, `imps`; the void holes stay where they are until a path needs them on units.
- Runs are not stored and not sent: no SavedVariables schema change, no migration, no protocol change.
- The Lua output keeps the same public `Survivor.*` API; tests that read `enemy.burn` etc. switch to `Status.Get`.

### Order of work
Every module is first built by moving existing code onto it, with the goldens as proof that nothing changed (R9).
Only then are the new pieces added (new statuses, shapes, movers, motion kinds), each with unit tests and no callers.
The 189 tasks then use them.

## Tasks
- [x] T1 (M): Hit context: `applyHit(run, enemy, damage, hit)` with `Hit = { source, rate, as, direction, followup }`;
  every caller switched; follow-up hits flagged (arcs, quakes, poison ticks, burn ticks). Verify: `luajit tests/run.lua`
  green with goldens unchanged, `npm test` in tolerance, a test that a follow-up hit never counts a kill toward a spawn.
- [x] T2 (M): `status.ts` with burn, poison (incl. the jump) and mark moved onto it; the `bleed`, `scorch` and `iced`
  rows added unused. Verify: goldens unchanged, `tests/test_survivor_status.lua` (each stacking rule: strongest, refresh, stack + refresh all, until-death; ends
  on death and undying; the jump happens once).
- [x] T3 (M): `areas.ts` with napalm, trail and the Prickly star moved onto it; `blast`/nova onto `Pulse`. Verify:
  goldens unchanged, `tests/test_survivor_areas.lua` (each shape's inside test incl. `segment` and `band8`, the per-monster
  tick, cap drops the oldest, cleared on undying, element on the thorns line).
- [x] T4 (S): `chain.ts` with storm arc and poison jump moved onto it. Verify: goldens unchanged,
  `tests/test_survivor_chain.lua` (each monster once, depth and branches, total cap, edge gap vs centre gap, nothing in
  range ends the chain).
- [x] T5 (M): `units.ts` with imps moved onto it; the `orbit`, `path` and `fixed` movers and the `hit`/`knock` contact
  rules added unused. Verify: goldens unchanged, `tests/test_survivor_units.lua` (caps, once per monster per lap,
  cleared at run end and on undying, a unit's kill is a follow-up).
- [x] T6 (S): `target.ts` with the existing aims moved onto it; `farthest`, `toughest`, `prefer-without`,
  `nearest-unhit` added. Verify: goldens unchanged, target tests (ties break by id, dead monsters skipped).
- [x] T7 (L): `motion.ts`: impulse direction, `toward` with stop, per-preset friction, low friction while `iced`, `wall`,
  `vortex`, `gradient`, hold `stun`. Verify: `tests/test_survivor_motion.lua` per kind, every existing preset unchanged
  (goldens), SLOW_FLOOR holds with `gradient` + chill + nova.
- [ ] T8 (M): Play tab cue table keyed by status / area / unit / chain kind; existing cues (burn tint, poison drop,
  napalm, imps, prick sparks, marks) drawn from it. Verify: browser check that every existing cue still shows,
  `npm test`.
- [x] T9 (S): Update the 189 spec: each planned path names the blocks it uses (e.g. Needle = `bleed` status, Tesla =
  `tower` circle area + `Chain.Walk` depth 2), and the new-path skill gets a "use the shared blocks" row. Docs: `docs/survivor-motion.md`
  and a short `docs/survivor-blocks.md`. **STOP: user review before the 189 builds start.**

## Review Focus (failure modes a happy-path test would miss)
1. RF1: A refactor changes the order of hits inside one step (e.g. burn ticks before poison, an area before thorns),
   so a kill, its experience or a random draw moves. Expected: goldens byte-identical. Pinned by T1-T6.
2. RF2: Lua and TS differ on table iteration order over `enemy.status` / `run.areas` (Lua `pairs` has no order).
   Expected: statuses and areas are iterated in a fixed key order (`STATUS_ORDER`), never with `pairs`. Pinned by T2, T3
   and `npm test`.
3. RF3: A follow-up hit still spawns something (a volcano kill count, an arc that chains, an imp from an imp).
   Expected: the `followup` flag stops it in one place. Pinned by T1, T5.
4. RF4: An area, unit or status survives undying or the run end. Expected: one reset clears all three. Pinned by
   T2, T3, T5.
5. RF5: A new motion kind breaks an existing slide or SLOW_FLOOR (e.g. per-preset friction applied to a slide started
   by another preset). Expected: a slide keeps the friction of the preset that started it; `iced` lowers it only while
   the status lasts, and a monster whose `iced` ends mid-slide slows at the normal friction from then on. Pinned by T7.

## Cross-cutting checklist (answer every line; "n/a" with a reason is fine)
- [x] Protocol: unchanged. Survivor runs are local.
- [x] Stored data: none. Statuses, areas and units live in the run only.
- [x] Trust model: n/a, no peer data.
- [x] Localization: n/a, no new display strings (cues are shapes and particles).
- [ ] Load order: none expected. The new TS modules are bundled into `Core/Minigames/Survivor.lua` like `motion.ts`. Check the TS build output in T1.
- [x] Packaging: n/a. `survivor/` and `features/` stay out of the zip.
- [x] UI layout: n/a until 189 T11 (WoW cues).
- [x] 3D models: n/a.
- [x] Tests: one `tests/test_survivor_blocks.lua` for status, areas, chain, target and units (instead of four files), extended `test_survivor_motion.lua` (guard, vortex guard, toward, steadiness); goldens moved only from the first path menu (tower level 9) on.
- [x] Docs: `docs/survivor-blocks.md`, `docs/survivor-motion.md`, the new-path skill (T9).

## Decisions (user answers and design choices, newest last)
- 2026-12-21 (user): Before the remaining 189 paths are built, find what they share (physics, how jumps apply,
  friendly units, constant damage, status tracking like an "applyStatus" for venom, ice and fire) and plan reusable
  parts. Plan only.
- 2026-12-21 (Claude): Refactor first, with the goldens as the proof that nothing changed; new pieces come after,
  unused until 189 calls them.
- 2026-12-21 (user, Q1): Slows, roots and stun stay in `motion.ts`; `status.ts` holds damage over time, marks and flags.
- 2026-12-21 (user, Q2): Ice from Frost nova - Iced is a status on each monster (`iced`, 2 s, refreshed by the next
  pulse), not ground. A monster stays iced when it slides or walks out of the nova radius, until the status runs out.
  `motion.ts` reads it for the low friction. The 189 T4 design is updated to match (no `ice` field kind).
- 2026-12-21 (user, Q3): 193 is built first (T1-T9), then the 189 abilities that use it. Plan only for now: no code
  until the user says to build.

## Open questions
- None.
