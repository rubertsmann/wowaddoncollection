---
name: guildgames-survivor-new-path
description: Use when designing, adding, changing, balancing or removing a GuildGames (AzeCaught) Companion Survivor split path (an ability variant picked in the path menu, shown as "Ability - Path", such as "Vitality - Heartwood" or "Thorns - Despair"), when going through abilities one by one to give them paths, or when a path needs a new on-screen cue in the Play tab or the WoW arena.
---

# A new Survivor split path

A split path changes how one Survivor ability plays. Every few tower levels the path menu opens (`PromptKind`, element
and path menus take turns). The player picks an ability they own, then one of its two paths. From then on the ability
shows as "Ability - Path" (`pathName` in `survivor/src/web/play.ts`, the arena cards in WoW). It keeps its icon, level
and slot, and its numbers follow its level (`Survivor.PathLevel(run, key)`, 0 when not taken).

Rules of a path (user decisions, features 188 and 189):
- Only a **skill** gets paths: an attack or a passive, and the path changes that skill directly. General upgrades that
  act on many skills (volley, penetration, reach, haste, might) stay general and never get paths. An idea that fits a
  general upgrade moves onto one specific skill (the "splitter bombs" idea became Arrows - Splinter).
- A path is a **sidegrade**: not stronger, but different and interesting. It gives something and takes something.
- The two paths of one ability differ in kind (shape, target choice, timing or trade-off), never "+X%" of each other.
- A path may be taken on a level-1 ability. No path icon: the name "Base - Path" is enough.
- When no owned ability has a path left, the menu shows "Choose a path" with a red X and a short notice, then the run goes on.
- Testing is in the **browser first** (Play tab of `docs/survivor-skills.html`); WoW comes after the browser is
  confirmed, for a whole batch at once.

## 1. The design dialog (no code before the user agrees)
One ability per dialog. If a feature folder already holds a written design for it (e.g.
`guildgames/features/189-survivor-paths-for-ten-abilities/spec.md` "Designs"), start from that; otherwise write one.
Show the user, in one message:
1. **The plain ability**: its numbers from `survivor/src/rules/data.ts` (`Survivor.RANGED` stats, constants) and
   `rules.ts`, at level 1 and at its maximum, and which upgrades and elements touch it.
2. **Two paths**, each with: name (one English word that reads well after "Ability - "), the mechanic in one sentence,
   the numbers per level, what it gives and what it takes, the cue (a shape or particle, no text: `docs/ui-rules.md`),
   and the parity target (damage or survival within ±15% of plain over the seeded bot runs).
3. **Risks**: anything that spawns more things (shards, bounces, forks, zones) carries a flag and never spawns again;
   slows and roots respect `SLOW_FLOOR`; zones and orbits end with the run and on undying.
4. Two or three questions at most, each with your recommendation (name, feel, one number).

Write the agreed version into the feature spec (design table + a line under Decisions) before step 2. A design the user
has not answered is a proposal, not a design. Then go on to the build steps for that ability only.

## 2. Build (fixed steps, run from `guildgames/`)
| Step | Where | What |
|---|---|---|
| Data | `survivor/src/rules/data.ts` | `paths: ["a", "b"]` on the item; new constants next to the item's own, upper case, one comment line saying what the path trades |
| Rules | `survivor/src/rules/rules.ts` | the effect behind `Survivor.PathLevel(run, "a") > 0`, inside the function that already runs the ability (WeaponStats, fireRanged, DefenseStats, ...); events for the cue go through the existing event list |
| Physics | `survivor/src/rules/data.ts` `FORCES` + `FORCE_KEYS` (applied only by `survivor/src/rules/motion.ts`; guide `docs/survivor-motion.md`) | anything that moves, roots or slows monsters names a preset: `Motion.Apply("key", enemy, scale)` per monster (impulse, hold, slow) or `Motion.Open(run, "key", x, y, scale)` for a field (pull, push, ring); pick an existing preset or add one row; never write `enemy.x`/`enemy.y` in rules.ts (`tests/test_survivor_motion.lua` fails); a new kind is a change to motion.ts with its own tests |
| Types | `survivor/src/rules/types.ts` | only when a new field, event kind or flag is needed |
| Text | `UI/SurvivorArena.lua` `PATH_TEXT` | `a = { name = Text["A"], description = Text["..."] },` on ONE line (the page generator parses it) |
| German | `Locales/deDE.lua` | the name and the description |
| Page line | `tools/survivor_skills_page.lua` `PATH_SUMMARY` | `a = function(l) ... end`: the path's numbers at level l, computed from Survivor (never typed) |
| Map links | `survivor/src/view/relations.ts` `PATH_LINKS` (drawn in the WoW map and on the page; `adds` run into the bubble, `drops` show red) | which upgrades the path drops (no longer act on it), adds (act on it in a new way) and what it boosts, read off the rules by hand; `{}` when none; an assert for any link the numbers can show (skill `guildgames-survivor-skills-page`, "Path trees") |
| Web cue | `survivor/src/web/play.ts` | the effect for the new event kind in `drainEvents` and `draw` |
| Tests | `tests/test_survivor_paths.lua` | per path: the effect happens, the trade-off holds (what it takes), every level 1..max, the spawn cap; one sidegrade test with both numbers |

Then:
```
cd survivor && npm run build && cd ..          # TS -> Core/Minigames/Survivor.lua + web bundle
luajit tests/run.lua                            # offline suite first: see which golden runs moved
luajit tools/survivor_golden.lua                # then re-record the goldens (intended rules change)
cd survivor && npm test && cd ..                # web build within tolerance of the addon build
luajit tests/run.lua                            # green again: paste the summary line into the log
luajit tools/survivor_skills_page.lua && node tools/survivor_skills_page_check.js
```
The golden bots (`tests/survivor_golden_run.lua`) answer path menus like any menu, so a new path on an ability they
own changes their runs. Before re-recording, check in the failing runs that every line before the first path menu
(tower level 9) is unchanged: a change there means the plain game moved, and that is a bug to find first. Say in the
log which runs moved and why.

## 3. Browser check, then the user
Serve a copy of `docs/survivor-skills.html` (`python -m http.server` in a scratch folder; Chrome cannot open
`file://`). In the Play tab, run a seed to the path menu (level 9, 17, ...) with the ability owned, take the path,
and watch the cue. Check that the name reads "Ability - Path" in the cards, the tower list and the log, and in
`#game` (phone view). Log what you saw, then **stop for the user's browser QA** before the next ability.

## 4. WoW (once per batch, after the browser is confirmed)
`UI/SurvivorArena.lua`: the cue for each new event kind (particles, icons; `docs/ui-rules.md`, no overlap), checked by
the layout tests. Deploy with `python tools/pipeline/deploy.py guildgames` and write the `/qa` steps in the feature's
verify.md. Stop for the user in game.

## 5. Afterwards
- The skills page artifact is **public**: republish only with the user's explicit yes (`guildgames-survivor-skills-page`).
- README Survivor section, CHANGELOG, and a player line for `guildgames/Core/Data/ChangeLog.lua` at release time (`release` skill).

## Removing or changing a path
Change the numbers in data.ts only (never in the text: descriptions that state numbers are updated in PATH_TEXT and
deDE in the same step). Removing a path: drop it from `paths`, its rules, PATH_TEXT, deDE, PATH_SUMMARY, PATH_LINKS and its tests;
an ability left with one path loses the `paths` field, because a path menu with one choice is no choice.
