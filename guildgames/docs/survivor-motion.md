# Survivor monster motion

Everything that moves a Survivor monster goes through one module, `survivor/src/rules/motion.ts` (`Survivor.Motion`
in both builds). It is the only code that writes a monster's `x` / `y`; `tests/test_survivor_motion.lua` fails when
another rules file does.

## How a skill moves monsters
A skill never moves a monster itself. It names a preset of `Survivor.FORCES` (`survivor/src/rules/data.ts`, listed in
`FORCE_KEYS`) and calls Motion:

```ts
Motion.Apply("cleave", enemy);              // one monster: impulse, hold or slow; optional scale x pixels / seconds
Motion.Open(run, "void", x, y, scale);      // a field at a point: pull, push, ring, wall, vortex or gradient; scale x the radius
Motion.Toward("drag", enemy, x, y);         // one monster slides to a point and stops there
```

| Kind | Preset numbers | What it does |
|---|---|---|
| `impulse` | `pixels` | a kick away from the tower (towards it when negative): the monster slides about `pixels` x its response and slows down (friction, about 0.2 s) |
| `hold` | `seconds`, `timer`, `once` | no walking while the timer runs (a root); forces still move it; `once`: once per monster and run |
| `slow` | `seconds`, `factor`, `timer` | a share of walking speed; the strongest running slow wins; inside the frost aura slows multiply, never below `SLOW_FLOOR` |
| `pull` / `push` | `speed`, `radius`, `seconds` | a field: every monster inside moves `speed` px/s towards the centre (never past it) or away |
| `ring` | `pixels`, `radius`, `seconds` | a field whose edge runs out to `radius` over `seconds` and kicks each monster it passes once |
| `toward` | `friction` | a slide to a point (`Motion.Toward`) that stops on it |
| `wall` | `radius`, `seconds` | a field no monster stands in: `Motion.Fence` puts one inside on its edge after the walk (shots pass) |
| `vortex` | `radius`, `speed`, `spin`, `throw`, `seconds` | catches what enters, swirls it round the centre and draws it in; at its end it throws the caught ones out |
| `gradient` | `radius`, `edge` | a slow that is strongest at the centre (`SLOW_FLOOR`) and `edge` at the rim |

Any preset may carry `guard` (seconds): after it took a monster it takes the same monster again only when the guard
ran out (`enemy.guards[key]`, counted down in `Motion.Tick`). A vortex's guard starts when it catches a monster. Use a
guard for anything a fast attack would otherwise repeat on every hit (stuns, iced slips, vortex catches): without one a
pack can be held off for good.

## Rules every step keeps
- Response: forces move a monster `speed / FORCE_RESPONSE_BASE` times their size, between `FORCE_RESPONSE_MIN` and
  `FORCE_RESPONSE_MAX` (1): bears take weaker knockback and weaker pulls, nothing takes more than the preset. A
  response above 1 let wolves be held off for good and runs never ended.
- Order in a step: fields age; per monster: timers, slide, fields, then the walk at the speed factor.
- Clamps: never inside the tower's contact ring, never further out past the arena edge (monsters come in from
  outside), never past a pull's centre, slides never faster than `MAX_FORCE_SPEED`.
- At most `MAXIMUM_FIELDS` fields; a new one closes the oldest. Fields close after their seconds, when the tower rises
  (undying) and at the run end. Each field emits `field` when it opens and `fieldend` when it closes (the preset key
  in `event.field`), so the Play tab and the WoW arena can draw it.
- Steadiness: a monster that spawns after `STEADY_FROM` seconds gets `enemy.steady = Survivor.Steadiness(time)`
  (1 / (1 + (time - STEADY_FROM) / STEADY_SPAN)): its response, its hold seconds and the walls it meets shrink by that
  share. However many holds a build stacks, late monsters reach the tower in the end and the run ends;
  `tests/test_survivor_balance.lua` and the crowd-control bot in `tests/test_survivor_motion.lua` hold every bot run
  under the run cap.
- Monsters do not collide with each other.
- Damage is not motion: a field's damaging core (Void) is the skill's own hit code, reading its field from
  `run.fields`.

## Adding a new kind
A new kind is a change to `motion.ts`: add it to the `Force` comment in `rules/types.ts`, to `KINDS` in
`tests/test_survivor_motion.lua`, and give it its own tests (clamps included). Movement changes the golden runs:
re-record `tests/fixtures/survivor_golden.lua` with `luajit tools/survivor_golden.lua` and say so in the commit.
