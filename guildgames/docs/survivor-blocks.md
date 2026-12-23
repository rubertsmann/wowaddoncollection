# Survivor building blocks

Paths share a few small modules in `survivor/src/rules/` instead of each writing its own version. They are pure (no
WoW, no DOM), compile into `Core/Minigames/Survivor.lua` and the web bundle like the rules, and are reachable from the
offline tests as `Survivor.Blocks` (`tests/test_survivor_blocks.lua`). Monster movement has its own guide:
[survivor-motion.md](survivor-motion.md).

| Module | What it keeps | Used by |
|---|---|---|
| `status.ts` (`Status`) | statuses on a monster: how a new one meets a running one, how it runs out, which end on undying | burn, poison (venom), star (prickly), mark (highlight), bleed (needle), scorch, iced |
| `areas.ts` (`Areas`) | shapes that hurt: circle, segment, the lying 8, and the pulse that makes a steady area tick at a fixed rate | infinite (the 8), beam (segments), void core and units (circles); the zero, tesla and beam pulses |
| `chain.ts` (`Chain`) | a chain from monster to monster: breadth first, nearest first, each monster once | tesla sub-jumps, bite |
| `target.ts` (`Target`) | which monster an ability aims at: nearest, farthest, toughest, by id | banish (toughest), beam (farthest), bouncy (nearest, by id) |
| `units.ts` (`Units`) | friendly units in the arena: one list, one id counter, one reset | volcano, ring bolts, knockout blocks |

## Statuses
A status is one row of `Survivor.STATUSES` (`data.ts`): the monster fields it uses (`time`, `power`, `stacks`), its
`rule` and whether it ends when the tower rises again (`undying`). Every row is also in `STATUS_ORDER`.

| Rule | A new one on a running one |
|---|---|
| `strongest` | the stronger power and the longer time win; never added |
| `replace` | both are set anew |
| `refresh` | the longer time wins (no power) |
| `stack` | one more stack, the time starts again for all, the power is the newest; all stacks go when it runs out |

`Status.Apply(enemy, key, seconds, power)`, `Status.Get` (power x stacks while it runs), `Status.Left`, `Status.Tick`,
`Status.Undying(enemies)`. The damage a status deals stays in `rules.ts`.

## Fixed order
Lua and JavaScript must pick the same monsters, or the web build drifts from the addon (`npm test` checks both). Every
list a block returns is sorted with ties by id; never rely on table order or on `Array.sort` stability.

## Adding a block
A new block is its own file with a header comment, exported as one object, added to `Survivor.Blocks` in `rules.ts`
and to its type in `types.ts`, with tests in `tests/test_survivor_blocks.lua`. A path that needs a shape, a status or
a chain uses the block; it never copies it.
