# 186 Survivor TypeScript single source with web and addon export: spec

- Status: verifying
- Created: 2026-12-20
- Target version: next GuildGames minor after the migration lands (no player-visible change intended)
- Owner: claude (build), user (decisions, in-game checks)
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Survivor's rules and view logic are written once in TypeScript and exported automatically to (a) the WoW addon
as Lua 5.1 and (b) a standalone browser game + test bench in the Survivor skills artifact. Neither output is ever
edited by hand, and both behave the same.

## Requirements
- R1 One source: all Survivor rules (today `Core/Minigames/Survivor.lua`) and all non-drawing view logic (today inside
  `UI/SurvivorArena.lua`) live only in `guildgames/survivor/src/**/*.ts`. Generated files carry a `GENERATED` header
  with a source checksum. A test fails when a generated file is stale or was hand-edited.
- R2 The port changes nothing in game: the same seeded bot runs give exactly the same per-second snapshots (time, hp,
  level, kills, alive, items) from the generated Lua as from today's Lua (golden fixtures). Every existing luajit
  test passes. Only file paths may change, never assertions.
- R3 Web Play tab: the skills artifact (`S5gsFmuyUR4o4neShUAzx5`) gets a `Play` tab. It plays a free run: first pick,
  level-up cards, element menu, Bomb, Give up, HUD, and the end screen. Plain HTML/canvas shapes, no 3D, no betting.
- R4 Test bench in the Play tab: seed input + "same seed again", speed x1/x4/x16, pause + single step, bot autopilot
  (the builds of `tests/survivor_bots.lua`), a live event log, and a per-minute stats table (alive, kills, hp, level).
- R5 Live relation map: during a run the "who affects what" graph (the top of the Relations tab) shows the run's
  owned abilities with their levels. It lights the links that are active and pulses an ability when its events fire
  (shot/hit/kill/nova/...).
- R6 Web = addon behaviour: the JS build and the generated Lua, on the same seeds and bot picks, stay within an agreed
  tolerance per minute (kills, hp, level, alive) for 10-minute runs. "Close enough", not bit-exact (Decision 5).
- R7 One command (`npm run all` in `guildgames/survivor/`) writes the Lua, the web bundle and the skills page, then
  runs both test suites. Every Survivor change ends with an artifact update (the skills-page skill flow).
- R8 Rollback: work starts from a baseline commit with a local tag. The migration runs on a branch, so going back is
  one `git switch master` (or a reset to the tag) and nothing on master changes until the user approves the merge.
- R9 Packaging: `survivor/` (TS, `node_modules`, the web bundle) never ships. The addon zip and dev copy run without
  node; `build.py` / `deploy.py` refuse a stale generated Lua.
- R10 WoW limits: the generated Lua loads in WoW's Lua 5.1 (no 5.2+ syntax, no `goto`, under 200 locals and 60
  upvalues per function). It costs no more CPU or garbage per frame than today: the 30-minute sim is not slower by
  more than 20% under luajit, and in game the frame time with 120 monsters is not visibly worse.

## Non-goals
- Betting, AzeCoin, pending stakes, payouts in the web (the web has no effect on the real game, Decision 9).
- Any link between a web run and the game (no replay codes, no seed import; the web is standalone, Decision 8).
- Bit-identical JS vs Lua results (Decision 5).
- 3D models, the pet or the WoW look in the web.
- Porting other games (LaneRunner, duels, ...) or the rest of GuildGames to TypeScript. This plan keeps that option
  open but does not do it.
- Changing balance or behaviour during the port. Balance changes come after R2 is green, as separate features.

## Design

### Repository layout
```
guildgames/
  survivor/                         NEW, dev only, never shipped
    package.json, package-lock.json typescript, typescript-to-lua, lua-types (5.1), esbuild, tsx (versions pinned)
    tsconfig.json                   shared strict settings
    tsconfig.lua.json               TSTL: luaTarget "5.1", luaLibImport "inline", noImplicitSelf, the two bundle entries
    src/
      rules/                        pure game rules: no host, no text, no drawing
        constants.ts  items.ts  enemies.ts  elements.ts
        stats.ts      (might, haste, area, WeaponStats, DefenseStats, MaxHealth, HealthFactor, Difficulty, Frenzy)
        offer.ts      (Offer, Unlocked, Choose, ElementOffer/Targets/Back, the heal fallback)
        combat.ts     (hurtEnemy, applyHit, arc, quake, blast, burn, chill, push, strikeBack)
        step.ts       (spawn, fire, steer, moveProjectiles, moveEnemies, step, Advance, TakeEvents, Bomb)
        run.ts        (NewRun, types SurvivorRun/Enemy/Projectile/Event/Choice, PercentAt, WinNet)
        mathx.ts      (the only place that calls Math/math: floor, clamp, luaMod, atan2, sqrt, random passthrough)
      view/                         presentation logic, no drawing
        cards.ts      (card model: key, level, text keys, level lines, tooltip lines)
        hud.ts        (hp/xp/time/level/kill numbers and bars as fractions)
        layout.ts     (CardLayout, ElementLayout: pure rects, today in SurvivorArena.lua)
        relations.ts  (owned abilities, active links, per-event pulses, for R5)
      host/
        lua-entry.ts  binds the addon table from `...` and exposes `addon.Survivor` / `addon.SurvivorView`
                      with today's exact names and 1-based indexes
        web-entry.ts  exports the same API to the browser bundle
      bots.ts         bot pick orders (today in tests/survivor_bots.lua and tools/survivor_sim.lua)
    web/
      play.ts         Play tab: canvas arena, cards, HUD, controls
      bench.ts        seed/speed/pause/step/bots/log/stats
      livemap.ts      drives the relation graph from relations.ts
    test/
      *.test.ts       node:test (via tsx): rules unit tests + JS side of the golden/parity runs
    scripts/
      build.mjs       tstl -> Lua, esbuild -> web bundle, header + checksum, then runs the page generator
      golden.mjs      runs the golden seeds in JS and compares with the Lua golden files (R6)
  Core/Minigames/Survivor.lua       GENERATED (committed; Decision 7), same public API as today
  Core/View/SurvivorView.lua        GENERATED (committed), view logic for UI/SurvivorArena.lua
  Core/Minigames/SurvivorBetting.lua  hand-written addon-only host: Begin/Settle/ResolvePending/Percent/Net
                                      (moved out of Survivor.lua unchanged; Store/Games/Wallet stay Lua)
  UI/SurvivorArena.lua              draw-only: frames, textures, pools, particles, 3D, input -> SurvivorView/Survivor
  tests/fixtures/survivor_golden.lua  recorded from today's Lua before the port (R2)
  tests/test_survivor_generated.lua   freshness + hand-edit check (checksum of survivor/src vs the header)
  tests/test_survivor_golden.lua      generated Lua reproduces the golden fixtures exactly
  tools/survivor_skills_page.*        stays; gets __SURVIVOR_GAME__ (the web bundle) and the Play tab markup
```

### How the two exports work
- Lua: TypeScriptToLua with `luaTarget: "5.1"` writes one file per entry (rules, view). `lua-entry.ts` reads WoW's
  file varargs with TSTL's `$vararg`, so the file starts like every addon file (`local addonName, addon = ...`).
  Lualib helpers are inlined into each file, so there is no `lualib_bundle.lua` and no `require` in WoW. If inline
  helpers prove too heavy (R10), the fallback is one shared `Core/Minigames/SurvivorLualib.lua` loaded first in the
  TOC. The T2 spike decides.
- Web: esbuild bundles `web-entry.ts` + `web/*.ts` into one IIFE. The skills-page generator inlines it (the artifact
  CSP blocks remote scripts). No Lua engine runs in the browser: the browser runs the same TS compiled to JS.
- API contract: `lua-entry.ts` keeps every public name the rest of the addon uses (`Survivor.NewRun/Advance/
  TakeEvents/Choose/ElementBack/Bomb/Offer/WeaponStats/DefenseStats/MaxHealth/PercentAt/WinNet/ITEMS/ITEM_BY_KEY/
  ELEMENTS/STEP/...`), with Lua-side 1-based indexes and the same event table shapes. Consumers that must keep
  working unchanged: `Core/Data/Boards.lua`, `Core/Data/Wallet.lua`, `Core/Game/Events.lua`, `Core/Minigames/Items.lua`,
  `Core/Minigames/LaneRunner.lua`, `Core/View/Model.lua`, `UI/SurvivorArena.lua`, and every `tests/test_survivor*.lua`,
  `tools/survivor_*.lua`.
- Text: rules and view emit text keys (the English strings, as `Text["..."]` does today). WoW resolves them through
  `addon.Text` / `Locales/*.lua`. The web gets an English table that the generator extracts from the same keys
  (German later if wanted). No display strings live in `survivor/src` besides the keys.
- Randomness: unchanged. `NewRun(name, stake, randomFunction)` takes the generator. Web and bots use the same
  LCG as `tools/survivor_sim.lua`, ported to `bots.ts`.

### Data / messages
- Data shape change: none. `survivorPending` and the run table fields stay as they are.
- Message shape change: none (Survivor sends nothing itself; boards keep their fields).

### Safety net: rollback
1. Baseline: commit the open Survivor work (features 182-185, now uncommitted), grouped as the user wants. Then a
   local tag `guildgames-survivor-pre-ts` (not pushed).
2. Branch `survivor-ts` from the tag. All tasks below are committed there, one commit per task.
3. Rollback at any point: `git switch master` (master untouched), or `git reset --hard guildgames-survivor-pre-ts`
   on the branch. The golden fixtures are recorded at the tag, so they always describe "the old behaviour".

## Tasks
Phase 0, safety
- [x] T1 (S): baseline = release commit `9e598cc` (GuildGames 1.16.0, tag `guildgames/v1.16.0`); add local tag
  `guildgames-survivor-pre-ts` on it, branch `survivor-ts`. Verify:
  `git status` clean, `luajit tests/run.lua` green at the tag (line into verify.md "Baseline").

Phase 1, toolchain + golden truth (nothing ported yet)
- [x] T2 (M): spike `survivor/` project: TSTL 5.1 build of a tiny module that uses `$vararg`, arrays, classes, maps,
  `%` on negatives, optional fields. Load it in luajit with a fake addon table. Settle: inline vs shared lualib, local
  and upvalue counts, the `pairs` order rule. Verify: `node scripts/build.mjs --spike` + `luajit` load ok; findings
  logged as DECISION.
- [x] T3 (M): `tools/survivor_golden.lua` records today's Lua: 3 bot builds x 8 seeds x 600 s, a snapshot every
  second plus event counts per kind, into `tests/fixtures/survivor_golden.lua`. Verify: re-recording gives the same file
  twice.
- [x] T4 (S): `tests/test_survivor_golden.lua` replays the fixtures against `addon.Survivor` (passes on today's Lua).

Phase 2, port the rules 1:1 (behaviour frozen)
- [x] T5 (M): data tables: constants, ITEMS, ENEMIES, ELEMENTS, ranged specs, as typed `const` data.
- [x] T6 (M): stats: might/haste/area, WeaponStats, DefenseStats, MaxHealth, HealthFactor, Difficulty, Frenzy,
  PercentAt, WinNet.
- [x] T7 (M): offer/choose/element menus, heal fallback, Unlocked, GroupCounts.
- [x] T8 (L): step: spawn, nearest, fire/fireRanged/launch, steer, moveProjectiles, moveEnemies, combat helpers,
  Advance, TakeEvents, Bomb.
- [x] T9 (M): `lua-entry.ts` API shim. Betting functions move unchanged to the hand-written
  `Core/Minigames/SurvivorBetting.lua` (both TOCs, right after Survivor.lua). Swap `Core/Minigames/Survivor.lua` for the
  generated file. Verify: `luajit tests/run.lua` all green, `test_survivor_golden` exact, `tools/survivor_sim.lua` same
  output as at the tag.
- [x] T10 (S): `tests/test_survivor_generated.lua` (checksum header vs `survivor/src`, the same FNV-1a in Lua and in
  build.mjs). The comment audit ignores GENERATED files or the build strips comments; decide which, then log it.
- [x] T11 (S): R10 measurement: sim run time and `collectgarbage("count")` growth, tag vs branch, into log.md.

Phase 3, view logic out of the arena
- [x] T12 (L): `view/cards.ts`, `hud.ts`, `layout.ts` (CardLayout, ElementLayout, CardTooltip lines, ElementTileTooltip
  lines, clock, hint and end texts as keys). `UI/SurvivorArena.lua` calls `addon.SurvivorView` and only draws.
  Verify: `test_games_ui`, the overlap tests and `test_survivor*` green without assertion changes.
- [x] T13 (S): deploy the dev copy; in-game smoke run (user): start, pick, level, element menu, Bomb, give up, payout.

Phase 4, the web game
- [x] T14 (M): esbuild web bundle + `scripts/golden.mjs`: JS runs the golden seeds; tolerance check vs the Lua
  fixtures (R6). Tolerance proposal: per minute, kills and alive within 5%, level within 1, hp within 10% of max, for
  10 minutes. Verify: `npm test` prints the per-build table and passes.
- [x] T15 (L): `web/play.ts`: canvas arena in the skills-page style (wolf wedge, bear square, spider circle with
  legs; status rings, hp bars, tower defense rings, projectiles by weapon and element), cards and element menu with
  Back as HTML, HUD, Bomb, Give up, end screen; keys 1-9, Backspace, p.
- [x] T16 (M): the bench lives in the same `web/play.ts` (one module owns the run): seed + same seed again, speed
  x1/x4/x16/x64, pause/step, bot autopilot per build ("Picks"), event log filterable by picks/elements/tower/
  kills/minutes, per-minute stats table.
- [x] T17 (M): live map in the skills-page script, fed by `Play.mount` hooks (`onState`, `onEvent`): owned abilities
  with levels and element rings, links between owned abilities lit with moving dots, a ping per strike. It is a copy
  of the Relations svg under the Play tab (the two tabs never show at once), so no `view/relations.ts`.
- [x] T18 (M): skills-page generator inlines the bundle (`__SURVIVOR_GAME__`) and refuses a bundle whose source
  checksum differs from Survivor.lua. `survivor_skills_page_check.js` plays a run per bot build plus one taking the
  first card of every menu (no script error, no NaN/undefined, menus show cards, end screen, per-minute rows).
  Looked at in Chrome. Artifact updated.

Phase 5, workflow and skills
- [x] T19 (S): `npm run all` does everything of R7 (`npm run build` stays the quick step). `tools/pipeline/build.py` and `deploy.py` refuse a stale
  generated Lua (the same checksum).
- [x] T20 (M): new skill `guildgames-survivor-ts` (where each kind of change goes, the build/test commands, the TS ->
  Lua pitfalls list below, web check, artifact update, deploy and in-game check). Update the skills
  `guildgames-survivor-skills-page` (Play tab, build via npm), `addon-pipeline` (node step, freshness), `release`
  (run `npm run build` + tests before a GuildGames release), and `feature-workflow` quick reference (GuildGames
  Survivor changes go to `survivor/src`).
- [x] T21 (S): docs: README dev section, `docs/coding-conventions.md` (generated files), CHANGELOG line, doc.md.
- [x] T22 (S): user approves; merge `survivor-ts` into master. The tag stays as the rollback point.

## Review Focus (failure modes a happy-path test would miss)
1. RF1 Array base: TS arrays are 0-based, Lua callers pass 1-based indexes (`Choose(run, index)`, `run.choices[i]`,
   event `points`). Every index at the API boundary is converted once in `lua-entry.ts`. Pinned by: T9 (existing
   tests), T4.
2. RF2 `%` and integer math: Lua `%` floors (`-1 % 5 == 4`), JS keeps the sign (`-1`). Same for `math.floor` vs
   truncation and `//`. Rules use only `mathx.luaMod/floor`. A lint grep in `npm test` fails on a raw `%`. Pinned by:
   T2, T14.
3. RF3 Holes and nil: `undefined` in a TS array becomes a hole in Lua, so `#` and `ipairs` stop early. Removals
   from enemies/projectiles must splice, never set undefined. Optional fields compare with `=== undefined`, never
   truthiness on numbers (0 is truthy in Lua, falsy in JS!). Pinned by: T8 golden, T14 parity.
4. RF4 Iteration order: Lua `pairs` order is unspecified, JS objects keep insertion order. Any rule that iterates a
   keyed table (items, cooldowns, elements) iterates a fixed key array instead. Otherwise web and game pick
   different targets. Pinned by: T2 rule, T14.
5. RF5 WoW Lua 5.1 limits and cost: too many locals/upvalues in a generated chunk, 5.2+ output, lualib helpers
   allocating per frame (array spread, `__TS__ArrayPush`, closures in hot loops). Pinned by: T2, T11, T13.
6. RF6 Drift of the outputs: someone edits generated Lua, or src changes without a rebuild before a deploy or
   release. Pinned by: T10, T19, T20.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged; Survivor sends no messages, and board fields stay the same.
- [x] Stored data: `Store.SCHEMA` unchanged; `survivorPending` still read and written by the (moved) betting code.
- [x] Trust model: n/a, no peer data enters the rules; web is offline and standalone.
- [x] Localization: rules/view emit text keys only; WoW resolves via Locales; web uses an English table extracted
  from the same keys.
- [x] Load order: both TOCs gain `Core/Minigames/SurvivorBetting.lua` after `Survivor.lua` and
  `Core/View/SurvivorView.lua` before `UI/SurvivorArena.lua` (+ maybe a lualib file first, T2). A game restart is
  needed once.
- [x] Packaging: `survivor/` is not in `ship` of `tools/pipeline.json` (stays out); check `.pkgmeta` ignore and
  `.gitignore` for `survivor/node_modules` and the web bundle output.
- [x] UI layout: in game unchanged (layout rects move to TS unchanged; the overlap tests guard them). Web Play tab
  follows the skills-page template rules (dark arena look, no overlap).
- [x] 3D models: unchanged in game; none in the web.
- [x] Tests: `test_survivor_golden.lua`, `test_survivor_generated.lua`, `survivor/test/*.test.ts`, extended
  `survivor_skills_page_check.js`; adversarial cases = RF1-RF6.
- [x] Docs: README (dev), coding-conventions (generated files), CHANGELOG, doc.md, skills (T20).

## Decisions (user answers and design choices, newest last)
- 2026-12-20: D1 Source of truth is TypeScript, exported to Lua 5.1 (TypeScriptToLua) for WoW and to JS for the
  web (user). No Lua engine runs in the browser.
- 2026-12-20: D2 The browser is game + test bench. It also uses the top "who affects what" relation animation to
  show which abilities the run owns and uses (user).
- 2026-12-20: D3 The web game lives in a new Play tab of the existing Survivor skills artifact (user). That
  artifact is updated after every change (user rule).
- 2026-12-20: D4 TypeScript covers the rules and the non-drawing view logic; drawing stays per platform (user).
- 2026-12-20: D5 Web vs game must be "close enough": tolerance checks per minute, not bit-exact (user).
  Lua-before vs Lua-after the port is still exact (same runtime, so a difference there is a porting bug).
- 2026-12-20: D6 Looks may differ: plain HTML/canvas shapes in the web, like the current previews (user).
- 2026-12-20: D7 Generated Lua is committed with a freshness test, so luajit tests and tools run without node (user).
- 2026-12-20: D8 No link between web and game: the web is a standalone game / test bench (user).
- 2026-12-20: D9 No betting in the web: it has no effect on the real game (user). The betting code stays
  hand-written Lua in the addon.
- 2026-12-20: D10 Start from a commit to roll back to; write the full migration plan first (user). Work on a branch
  from a tagged baseline (design choice).
- 2026-12-20: D11 Check behaviour in the browser first, then in game (user). Order per change: `npm test` -> web
  Play/bench -> artifact update -> deploy -> in-game check.
- 2026-12-26: DEVIATION T12: the files are `view/menus.ts`, `relations.ts`, `icons.ts`, `hud.ts`, `orbs.ts`, reached as
  `Survivor.View`. Hint and end texts stay in Lua: they show stake and payout, which the web does not have (D9).
- 2026-12-26: DEVIATION R7: the one command is `npm run all`; `npm run build` stays quick for every edit.
- 2026-12-26: DEVIATION tests: no `survivor/test/*.test.ts`; the Lua suite and `npm test` cover the same code on both sides.

## Open questions
- Tolerance numbers of R6 (proposal in T14) (needs: user, after the first parity table).
- German text in the web, or English only (default: English only) (needs: user, low priority).
