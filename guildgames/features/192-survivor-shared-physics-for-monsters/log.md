# 192 Survivor shared physics for monsters: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-21 08:05 | PLAN | Feature created
- Did: scaffolded `features/192-survivor-shared-physics-for-monsters/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-21 08:06 | PLAN | Shared motion layer planned
- Did: spec.md: motion.ts API (Apply/Step/SpeedFactor/Clear), FORCES presets (impulse, pull, push, ring, hold,
  slow), mass from radius, step order and clamps, tasks T1-T7, three open questions (separation, slide, mass)
- Result: planned, no code changed
- Evidence: spec.md
- Next: user answers Q1-Q3, then T1 (same-behaviour seam, goldens unchanged)

## 2026-12-21 08:39 | DECISION | Q1-Q3 answered
- Did: spec.md updated: no collisions (T4 dropped), knockback slides, response from speed (speed/24, 0.5..1.5)
- Result: plan final
- Evidence: user answers 2026-12-21
- Next: T1 same-behaviour seam

## 2026-12-21 08:51 | BUILD | T1 Motion seam, same behaviour
- Did: new `survivor/src/rules/motion.ts` (`Motion.Apply(key, enemy, scale)`, `Tick`, `SpeedFactor`, `Walk`), the
  only code that writes a monster's x / y; `Survivor.FORCES` + `FORCE_KEYS` presets and the `Force` type
  (`rules/data.ts`, `rules/types.ts`); `rules/rules.ts` drops `push()` and `chill()` and calls Motion for cleave,
  quake, phoenix, bramble, nova, ice lance, chill, the timers and the walk; `Survivor.Motion` exported to both builds;
  `tests/test_survivor_motion.lua` (presets, impulse, hold once, strongest slow + floor, contact ring, and no other
  rules file writes `enemy.x`/`enemy.y`).
- Result: same behaviour, no fixture re-recorded.
- Evidence: `npm test`: "the web build stays within tolerance of the addon build", "the web build shows the same menus
  as the addon build (100 walks)"; `luajit tests/run.lua`: "832 passed, 0 failed".
- Next: T2 knockback slides (enemy vx/vy, friction, response clamp(speed/24, 0.5, 1.5)), `Motion.Step`, re-record goldens.

## 2026-12-21 09:09 | DEVIATION | response capped at 1
- Did: `FORCE_RESPONSE_MAX` 1.5 -> 1 (`survivor/src/rules/data.ts`); spec response numbers and the decision updated.
- Result: with 1.5 (and with 1.2) the full-build bot runs never ended: wolves knocked further were held off the tower,
  filled the 120 cap and nothing new spawned. Slow monsters still take weaker knockback (the user's choice); nothing
  takes more than the preset.
- Evidence: scratch probe (full build, seeds 1 / 2): max 1.5 -> 1800.2 s / 1800.1 s, not finished; max 1 -> 935.2 s /
  923.5 s, lost.
- Next: finish T2.

## 2026-12-21 09:09 | BUILD | T2 knockback slides
- Did: `Motion.Apply` impulses now set a slide velocity (enemy `vx`/`vy`) that sums to pixels x response;
  `Motion.Slide` runs in `moveEnemies` before the walk (friction 15/s, rest below 1 px/s, cap 600 px/s, never into
  the contact ring, never further out past the arena edge); `Motion.Response` = clamp(speed / 24, 0.5, 1);
  constants in `rules/data.ts`; motion tests for the slide, response, ring and arena; the phoenix and earth push
  checks in `tests/test_survivor_elements.lua` let the slide finish; golden fixture re-recorded (intended), menu
  fixture unchanged.
- Result: balance moved: weapon-first bot runs end sooner (mean 242.0 s, was 454.9 s), since bears take weaker
  knockback and a monster walks back while it slides. Every bound test still passes (full build 11-16 min, all bot
  runs end before 30:00).
- Evidence: `luajit tests/run.lua`: "834 passed, 0 failed"; `npm test`: "the web build stays within tolerance of the
  addon build", "the web build shows the same menus as the addon build (100 walks)".
- Next: T3 fields (pull / push / ring), `MAXIMUM_FIELDS`, `Motion.Clear` on undying and run end, field events.

## 2026-12-21 09:30 | DEVIATION | field API and core damage
- Did: fields open with `Motion.Open(run, key, x, y, scale)` (returns the field), per-monster forces stay
  `Motion.Apply(key, enemy, scale)`: two plain calls instead of one call with an options table. The damaging core is
  not in Motion (it only moves monsters): the Void skill hits from its field in `run.fields`. Spec updated.
- Result: spec matches the code.
- Evidence: `survivor/src/rules/motion.ts`.
- Next: T3 build entry.

## 2026-12-21 09:30 | BUILD | T3 fields
- Did: `Field` type and `run.fields` / `run.nextFieldID` (`rules/types.ts`); `Motion.Open`, `Age`, `Reach`, `Fields`,
  `Clear` (`rules/motion.ts`); presets `void` (pull 60 px/s, 90 px, 2 s) and `shockwave` (ring 20 px, radius x scale,
  0.3 s) and `MAXIMUM_FIELDS` 8 (`rules/data.ts`); `step` ages fields before monsters move, `moveEnemies` applies
  fields after the slide, undying and the run end call `Motion.Clear`; "field" / "fieldend" events (with the preset
  key in `field`); every force placement shares one clamp (contact ring, arena edge: a slide now stops exactly on the
  edge instead of one step short). Tests: pull (full speed, bear slower, outside untouched, never past the centre),
  pull at the tower stops on the contact ring (RF1), push field held at the arena edge, ring kicks each monster once
  in edge order, at most 8 fields with oldest closed, fields close after their seconds, on undying and at run end.
  Golden fixture re-recorded (the edge stop; no field opens in any bot run yet).
- Result: fields work offline; no skill opens one yet (Darkness will).
- Evidence: `luajit tests/run.lua`: "839 passed, 0 failed"; `npm test`: "the web build stays within tolerance of the
  addon build", "the web build shows the same menus as the addon build (100 walks)".
- Next: T5 (presets done for current movers: add the "every preset is used" test once Void and Shockwave use theirs;
  docs page + the skill's "Physics" row), then T6 field cue in Play tab and WoW, T7 crowd-control bot.

## 2026-12-21 09:34 | BUILD | T5 presets, docs, skill row
- Did: `docs/survivor-motion.md` (how a skill moves monsters, kinds, step order, clamps, adding a kind); the
  "Physics" row in `.claude/skills/guildgames-survivor-new-path/SKILL.md`; test: every preset rules.ts names exists
  and every per-monster preset is applied (field presets get used by Void / Shockwave).
- Result: done.
- Evidence: `luajit tests/run.lua`: "840 passed, 0 failed".
- Next: T6 (field cue) and T7 (crowd-control bot) need a skill that opens fields, so they are built with 189 T13
  Darkness (Void opens `void`), then 192 and the Void path go to the user's QA together.

## 2026-12-21 10:13 | BUILD | T6 field cue and T7 crowd-control bound
- Did: T6: the void field is drawn in the Play tab (survivor/src/web/play.ts: pull edge, inward particle spiral, core, collapse ring on fieldend) and in the WoW arena (UI/SurvivorArena.lua drawShadow: two inward sparkle spirals sized to the pull radius, rim glow, dark core disk; collapse ring + puff). The cue is per field key (only "void" opens a field so far); the next field user adds its own look in the same place. T7: tests/survivor_bots.lua gains a "crowd-control" bot (shadow and the Void path first, then cleave, nova, the other attacks, then frost aura, thorns, bramble, venom); not in ORDER, so the balance baseline is untouched; test "survivor motion: a crowd-control bot never holds the monsters off for good" plays 20 seeds
- Result: crowd-control longest run 539 s against the 1800 s limit; Void taken in 2 of 20 runs (shockwave, bramble and frost nova pushes do not exist yet: re-run when they land)
- Evidence: `luajit tests/run.lua` -> "crowd-control bot: longest run 539 s, void path in 2 of 20 runs", 849 passed, 0 failed
- Next: QA together with 189 T13 (189 verify.md D1-D7); 192 goes to verifying with it

## 2026-12-21 10:23 | VERIFY | black hole field in game
- Did: user ran 189 D4-D6 in WoW (pull by speed, never through the tower, frame rate).
- Result: R7 and the T6 in-game look pass (IN-GAME, user). Still open before done: doc.md.
- Evidence: user message in chat, 2026-12-21: "works as expected".
- Next: doc.md with 189 T12; Bramble (189 T8) uses a hold preset next.
