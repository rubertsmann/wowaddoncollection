# Survivor paths for ten abilities

Status: verifying | Since version: unreleased | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Every Survivor attack and the thorns, barrier and revenge passives get two paths: sidegrades that change how the
ability plays (shape, target choice, timing), picked in the path menu at tower levels 9, 17, 25, ... The ability then
shows as "Ability - Path" and keeps its level, slot and upgrades.

## How to use
- UI: Survivor arena: path menu -> pick an owned ability -> pick one of its two paths; the path's hover text gives its
  numbers. The skills page (`docs/survivor-skills.html`) lists every path per level and draws it in the Play tab.
- Commands: none new (`/gg` opens the games).

## How it works
- Data (SavedVariables): no change; a run's paths live in `run.paths` and are never stored.
- Messages: no change.
- Modules: `survivor/src/rules/data.ts` (paths, constants, `FORCES`), `rules.ts` (effects behind
  `Survivor.PathLevel`), the shared blocks of feature 193 (`status.ts`, `areas.ts`, `chain.ts`, `target.ts`,
  `units.ts`, guide `docs/survivor-blocks.md`) and `motion.ts` (guide `docs/survivor-motion.md`);
  `survivor/src/web/play.ts` and `UI/SurvivorArena.lua` draw the cues; `survivor/src/view/relations.ts` holds the map
  links (`PATH_LINKS`).

| Ability | Paths |
|---|---|
| Fire bolt | Volcano (bolt kills raise volcanoes) / Ring (bolts circle the tower) |
| Cleave | Infinite (a blade on a lying 8) / Knockout (blocks sweep and knock far back, once every 2 s) |
| Frost nova | Zero (a cold disc, slower nearer the tower) / Iced (iced monsters slide along hits, once every 2 s) |
| Arcane missiles | Blast (a ring of force) / Beam (beams to the farthest monsters) |
| Shadow bolt | Imps / Void |
| Multi-shot | Rapid (twice the volleys at half damage) / Needle (stacking bleed) |
| Chain lightning | Tesla (a charge field that jumps on) / Surge (three times slower, hits every monster once) |
| Fireball | Napalm / Flamesnake |
| Ice lance | Glacier (an ice block that keeps monsters out) / Bite (frost runs through touching monsters) |
| Smite | Banish (kills the toughest outright) / Scorch (burns until death) |
| Throwing knives | Big (one big knife that stuns, once every 8 s) / Wind (whirlwinds, at most 3) |
| Throwing axe | Dog (a dog runs the axe's flight and shoves) / Bouncy (bounces, then drags to the last hit) |
| Starfall | Prickly / Highlight |
| Thorns, barrier, revenge | Venom / Bramble, Bulwark / Retribution, Wrath / Retaliate |

Balance rules that came with it: a `guard` on stun, iced slip, knockout and whirlwind presets (the same monster is
taken again only after a few seconds), and steadiness (monsters spawned after `STEADY_FROM` = 720 s take less force,
shorter holds and smaller walls), so no build holds the pack off for good.

## Localization
Names and descriptions are `Text[...]` in `UI/SurvivorArena.lua` `PATH_TEXT`, German in `Locales/deDE.lua`. Nothing is
sent on the wire.

## Limits and known issues
- Balance: measured as whole-build run times over seeded bot runs (log.md), not per path against the plain ability; some paths swing a lot between seeds.
- The WoW cues are built but not yet checked in game (verify.md).
- The public skills page artifact is not republished.

## Changelog line
- Survivor: every attack now has two paths (see CHANGELOG "Unreleased").
- Player line (GuildGames in-game change log, English, <= 90 characters, no `|` codes): Survivor: every attack now has two paths to choose from.
