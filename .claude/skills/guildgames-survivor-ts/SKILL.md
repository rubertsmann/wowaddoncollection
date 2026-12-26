---
name: guildgames-survivor-ts
description: Use when changing anything of GuildGames (AzeCaught) Companion Survivor that is not only drawing - rules, numbers, abilities, enemies, elements, menus, orbs, HUD values, the web Play tab - or when Core/Minigames/Survivor.lua is "stale", npm test in guildgames/survivor fails, the web build and the addon differ, or generated Lua behaves differently from the TypeScript.
---

# Companion Survivor: one TypeScript source, two outputs

`guildgames/survivor/src` is the source. The build turns it into `Core/Minigames/Survivor.lua` (committed, loaded by
the addon) and `survivor/build/web/survivor.js` (the skills page's Play tab). Never edit the generated Lua.

## Where a change goes
| Change | File |
|---|---|
| Numbers, abilities, paths, elements | `src/rules/data.ts` (a path: skill `guildgames-survivor-new-path`) |
| What happens in a run | `src/rules/*.ts` (`rules.ts` holds the public functions) |
| Which cards a menu shows and where | `src/view/menus.ts` |
| Element orbs (row, flight) | `src/view/orbs.ts` |
| Clock, bars, owned abilities, defense values around the arena | `src/view/hud.ts` |
| Icons, relation map | `src/view/icons.ts`, `src/view/relations.ts` |
| What the addon gets as `Survivor.View` | `src/host/lua-entry.ts` (web: `web-entry.ts`) |
| Web Play tab, bots | `src/web/*.ts` |
| Drawing in game, all texts | `UI/SurvivorArena.lua` + `Locales/deDE.lua` (hand-written) |
| Stake, payout, end texts | `Core/Minigames/SurvivorBetting.lua`, `UI/SurvivorArena.lua` (hand-written; the web has no stakes) |

## Commands (in `guildgames/survivor`)
| Command | Does |
|---|---|
| `npm run build` | Lua + web bundle |
| `npm test` | is the committed Lua fresh; does the web play and show the same as the addon |
| `npm run all` | build, `npm test`'s comparison, skills page + its check, the addon's whole test suite |
| `npm run watch` | rebuild on save |

Deploy and release build run `npm test` first (`prebuild` in `tools/pipeline.json`) and stop when it fails.
After an intended change of play: `luajit tools/survivor_golden.lua`; of menus or HUD values:
`luajit tools/survivor_menus.lua` (both from `guildgames/`). Re-record only after `npm test` agrees or shows nothing but
"differ" lines from the old recording, and look at why first.

## Pitfalls TypeScript -> Lua 5.1
1. **Index base**: arrays start at 0 in TS and at 1 in Lua. An index that crosses the border (`Choose(run, index)`,
   `OrbPose(index, ...)`) is 1-based and named so in its comment.
2. **`%`**: Lua floors, JS keeps the sign. Use `mod` from `rules/mathx.ts`; the build refuses a raw `%` in the rules.
3. **`undefined` in an array** is a hole: `#` and `ipairs` stop there. Splice, never assign undefined. Leave an optional
   key out instead of setting it to undefined: `Canonical` lists it on one side only.
4. **Truthiness**: `0` and `""` are true in Lua. Compare with `=== undefined`, `> 0`.
5. **Order**: `for (const key in table)` has no fixed order in Lua. Go through a fixed array (`Survivor.ITEMS`).
6. **Cost**: no spreads, closures or new tables per monster per frame. Functions called from Lua need `this: void`.

## A change, start to end
1. Edit `src/`, `npm run build`, `npm test`.
2. `luajit tests/run.lua` in `guildgames/` (balance: `tools/survivor_balance.lua` for new numbers).
3. Look at it in the web Play tab, rebuild the skills page (skill `guildgames-survivor-skills-page`; its public artifact
   is updated only after the user's yes).
4. `python tools/pipeline/deploy.py guildgames` from the repo root, `/reload`, in-game check by the user.
