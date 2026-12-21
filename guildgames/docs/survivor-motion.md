# Survivor monster motion

Everything that moves a Survivor monster goes through one module, `survivor/src/rules/motion.ts` (`Survivor.Motion`
in both builds). It is the only code that writes a monster's `x` / `y`; `tests/test_survivor_motion.lua` fails when
another rules file does.

## How a skill moves monsters
A skill never moves a monster itself. It names a preset of `Survivor.FORCES` (`survivor/src/rules/data.ts`, listed in
`FORCE_KEYS`) and calls Motion:

```ts
Motion.Apply("cleave", enemy);              // one monster: impulse, hold or slow; optional scale x pixels / seconds
Motion.Open(run, "void", x, y, scale);      // a field at a point: pull, push or ring; scale x the radius
```

| Kind | Preset numbers | What it does |
|---|---|---|
| `impulse` | `pixels` | a kick away from the tower (towards it when negative): the monster slides about `pixels` x its response and slows down (friction, about 0.2 s) |
| `hold` | `seconds`, `timer`, `once` | no walking while the timer runs (a root); forces still move it; `once`: once per monster and run |
| `slow` | `seconds`, `factor`, `timer` | a share of walking speed; the strongest running slow wins; inside the frost aura slows multiply, never below `SLOW_FLOOR` |
| `pull` / `push` | `speed`, `radius`, `seconds` | a field: every monster inside moves `speed` px/s towards the centre (never past it) or away |
| `ring` | `pixels`, `radius`, `seconds` | a field whose edge runs out to `radius` over `seconds` and kicks each monster it passes once |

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
- Monsters do not collide with each other.
- Damage is not motion: a field's damaging core (Void) is the skill's own hit code, reading its field from
  `run.fields`.

## Adding a new kind
A new kind is a change to `motion.ts`: add it to the `Force` comment in `rules/types.ts`, to `KINDS` in
`tests/test_survivor_motion.lua`, and give it its own tests (clamps included). Movement changes the golden runs:
re-record `tests/fixtures/survivor_golden.lua` with `luajit tools/survivor_golden.lua` and say so in the commit.
