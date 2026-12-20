# 188 Survivor path menu for every ability: spec

- Status: verifying
- Created: 2026-12-20
- Target version: 1.18.0 (GuildGames)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Split paths become a property of an ability (any attack, passive or upgrade can have them), picked in a path menu that
alternates with the element menu every 3 levels; once a path is taken, that ability's level-up cards show only the path
version (e.g. Thorns -> "Thorns of Despair"). The existing pairs (vitality: heartwood|colossus, undying: phoenix|eternal)
are migrated first, so the menu is tested with them before new paths are designed.

## Background (how it works today)
- A split path is two **upgrade items** that `excludes` each other and `requires` the base: `heartwood`/`colossus`
  (require `vitality`), `phoenix`/`eternal` (require `undying`), `survivor/src/rules/data.ts:96-104`. They are ordinary
  level-up cards (own levels 1-3, take an upgrade slot); `Survivor.Unlocked` hides the other side
  (`survivor/src/rules/rules.ts:245`). There is no menu: the player just picks a card, the description says
  "Rules out X".
- The element menu is the model to copy: `Survivor.ElementDue` (level 5, then every 8), `run.elementPrompt`,
  `Choice.pick = "element" | "target"`, `Survivor.ElementBack`, a bank when nothing is free (`openElementMenu`,
  `rules.ts:328`). UI: orbs + tiles + Back in `UI/SurvivorArena.lua` (`showOrbs`, `showTiles`), and the Play tab in
  `survivor/src/web/play.ts:124-186`.
- Since 186 the rules are TypeScript (`survivor/src/rules/*.ts`); `Core/Minigames/Survivor.lua` is generated
  (`npm run build` in `survivor/`). Texts live in `UI/SurvivorArena.lua` (`ITEM_TEXT`, `ELEMENT_TEXT`), which the skills
  page generator parses, so the Play tab (inside `docs/survivor-skills.html`) shows the same texts.

## Requirements
- R1: Data: an ability may list paths; each path has a key, the base ability and its own effect (no icon of its own:
  the base icon is kept, D5).
  `Survivor.PATHS` (array, item order) + `Survivor.PATH_BY_KEY` + `Item.paths?: string[]`. A path key is never an
  `ITEMS` key. The generator and a test assert every path has a `PATH_TEXT` entry (name and short description, like
  `ITEM_TEXT`; the level lines of the card come from the base ability).
- R2: State: `run.paths: { [abilityKey]: pathKey }`. A path, once taken, stays for the rest of the run; at most one path
  per ability.
- R3: Schedule: a **prompt every 4 levels** that alternates element / path (`Survivor.PromptKind(level)` returns
  `"element" | "path" | undefined`; constants `PROMPT_FIRST`, `PROMPT_EVERY`, `PROMPT_ORDER`). Replaces
  `ELEMENT_FIRST` / `ELEMENT_EVERY`. Default proposal in D2.
- R4: Path menu flow (same order as the user described):
  1. a short title "Choose a path" (no extra screen, the title of step 2),
  2. tiles of the owned abilities that have paths and none taken yet (`Survivor.PathAbilities(run)`),
  3. after a tile: one card per path of that ability (base icon, "Base - Path" name, description), plus **Back** to
     step 2,
  4. picking a card sets `run.paths[ability]`, emits `{ kind: "path", weapon: ability, path }`, closes the menu.
  `Choice.pick` gains `"pathAbility"` (step 2) and `"path"` (step 3); `Survivor.PathBack(run)` mirrors `ElementBack`.
- R5: After a path is taken, every level-up card, tooltip and owned list for that ability shows the path version: the
  name becomes "<base name> - <path name>" (e.g. "Thorns - Despair") and the description is the path's; icon, group
  corner, level number and maximum stay the base ability's (one item, one slot). The plain base card is never shown
  again in the run. In the WoW arena the 54 px card face shows only the path name ("Heartwood") under the base
  icon; the hover title, the menu title and the HUD slot carry the whole "Base - Path".
- R6: No candidate: a path prompt with no ability to path is **skipped**: an X animation plays over the tower (a
  `{ kind: "pathSkip" }` event; particles, no menu, no pause) and that prompt is gone (never banked). Elements keep
  their bank.
- R7: Order with level-ups: the level-up cards of a prompt level come first, then its prompt (same as elements today);
  several pending levels never open two menus at once.
- R8: Migration: `heartwood` and `colossus` become paths of `vitality`; `phoenix` and `eternal` paths of `undying`.
  They leave `Survivor.ITEMS`, stop taking an upgrade slot, and `excludes` plus its code in `Survivor.Unlocked` is
  removed. A path is a **sidegrade, not a power step** (D1): it changes how the ability plays in a distinct way; where
  it has a number, that number follows the base ability's level, tuned so a pathed ability is about as strong as the
  plain one in the simulator (`tools/survivor_sim.lua`), not stronger.
- R9: Lua and JavaScript stay identical: the golden runs (`tests/test_survivor_golden.lua`, `survivor/scripts/golden.mjs`)
  and the bots (`survivor/src/web/bots.ts`, `tests/survivor_bots.lua`) gain a path pick rule; the goldens are
  re-recorded once, on purpose, and logged.
- R10: **Browser first**: the Play tab (`#play` and the phone `#game` view) runs the whole flow, and the skills page
  shows paths from `Survivor.PATHS` (Paths & elements tab, ability details). The WoW arena (`UI/SurvivorArena.lua`)
  is changed only after the browser run is confirmed by the user.
- R11: WoW arena: same flow and display as R4/R5 with the existing tile/card widgets; no overlap in any menu state
  (`docs/ui-rules.md`, layout test).
- R12: A new skill `guildgames-survivor-new-path` that walks through the abilities one by one in a dialog with the user
  (proposes 2 paths per ability, numbers from the code, asks, then writes data + rules + texts + tests + page) - used
  for every later path; the paths themselves are later features, not this one.

## Non-goals
- No new paths besides the four migrated ones (they come later through the R12 skill, e.g. Volley -> "Splitter
  bombs": projectiles burst into new projectiles on impact).
- No change to elements themselves (only their schedule moves to the shared prompt rhythm).
- No respec / undo of a taken path after the menu closes.
- No change to stakes, payouts or the betting protocol.

## Design
- `survivor/src/rules/types.ts` (changed): `Item.paths?`, `Path { key, of }`, `Run.paths`,
  `Run.pathDue`, `Run.pathPrompt?: { abilities: string[]; ability?: string }`,
  `Choice.pick` += `"pathAbility" | "path"`, `Choice.path?`, `SurvivorEvent.path?`; module: `PATHS`, `PATH_BY_KEY`,
  `PromptKind`, `PathAbilities`, `PathBack`, `PathOf(run, key)`, `PROMPT_*`.
- `survivor/src/rules/data.ts` (changed): remove the 4 upgrade items and their `excludes`; `vitality.paths =
  ["heartwood", "colossus"]`, `undying.paths = ["phoenix", "eternal"]`; `Survivor.PATHS`;
  re-tuned constants (`HEARTWOOD_SHARE`, colossus factor, `PHOENIX_*`, `ETERNAL_SECONDS` now per base level, 5 / 3
  entries).
- `survivor/src/rules/rules.ts` (changed): `ElementDue` -> `PromptKind`; level-up bookkeeping counts due element and
  path prompts separately; `openPathMenu` next to `openElementMenu` (one helper `openPrompt` picks whichever is due;
  a path prompt without candidates emits `pathSkip` and is dropped); `Choose` handles the two new picks; `Unlocked` loses `excludes`; every
  `items.heartwood` style read becomes `pathLevel(run, "heartwood")` = base level when that path is taken, else 0
  (`might`, `MaxHealth`, `DefenseStats`, the eternal recharge in `Choose`/`moveEnemies`).
- `survivor/src/web/play.ts` (changed): path menu (title, ability tiles, path cards, Back, Backspace), "Base - Path"
  names on cards and the owned list, the X animation on `pathSkip`, log group "Paths".
- `survivor/src/web/bots.ts` + `tests/survivor_bots.lua` (changed): a path rule (first listed path, else first offered).
- `UI/SurvivorArena.lua` (changed): `PATH_TEXT` table (one line per entry, so the page generator can parse it); the old
  `ITEM_TEXT` lines of the 4 migrated items move there; later (T9) the arena menu and card display.
- `tools/survivor_skills_page.lua` + `tools/survivor_skills_page.html` + `tools/survivor_skills_page_check.js`
  (changed): read `Survivor.PATHS` / `PATH_TEXT` instead of `excludes`; family "Life upgrades" goes away; summaries per
  path level; the check counts paths.
- `Locales/*`: new strings ("Choose a path", "Path", path names / lines) through `Text[...]`.
- `.claude/skills/guildgames-survivor-new-path/SKILL.md` (new, T11) and `.claude/skills/guildgames-survivor-skills-page/SKILL.md`
  (changed: "Split paths come from `Survivor.PATHS`").
- Data shape: run state only (in memory, never saved: checked in T1). Message shape: none.

## Tasks
Browser phase (stop for the user's browser QA after T7):
- [x] T1 (S): confirm runs are never stored or sent (grep `SurvivorBetting.lua`, SavedVariables) and record it in the
  checklist. Verify: READ-ONLY note in log.
- [x] T2 (M): types + data: `Path`, `PATHS`, `Item.paths`, `run.paths`, migrate the 4 items out of `ITEMS`, `PATH_TEXT`
  in `UI/SurvivorArena.lua`. Verify: `npm run build` in `survivor/`; `test_survivor_generated.lua`.
- [x] T3 (M): schedule: `PromptKind` (D2 levels), due counters for both kinds, one prompt at a time, path skip event.
  Verify: `tests/test_survivor_paths.lua` (new): levels 1..30 give the expected kinds; a path prompt with no candidate
  emits `pathSkip`, opens no menu and is not kept; element + path due in the same level-up chain never overlap.
- [x] T4 (M): menu rules: `PathAbilities`, `Choose` for `pathAbility` / `path`, `PathBack`, event. Verify: same test:
  full flow, Back, a second path on the same ability impossible, maxed base still pathable, bad index -> false.
- [x] T5 (M): migrated effects via `pathLevel`, remove `excludes`; re-tune with `tools/survivor_sim.lua` (before/after
  table into `evidence/`). Verify: `test_survivor_abilities.lua` / `test_survivor_balance.lua` updated; sim output.
- [x] T6 (S): bots + goldens: path pick rule in both languages; re-record goldens once. Verify: `npm test` in
  `survivor/` and `luajit tests/run.lua` summary lines.
- [x] T7 (M): Play tab + skills page: path menu in `play.ts` (desktop and `#game`), path display on cards / owned list /
  log; page generator + template + check from `PATHS`. Verify: `luajit tools/survivor_skills_page.lua`,
  `node tools/survivor_skills_page_check.js`, a look in Chrome; artifact updated. **STOP: user QA in the browser.**

WoW phase (only after the browser run is confirmed):
- [x] T8 (S): fixes from the browser QA (none needed) (each logged; bugs via `bug-workflow` if they are bugs of shipped code).
- [x] T9 (L): `UI/SurvivorArena.lua`: path title, ability tiles (reuse `widgets.tiles`), path cards (reuse cards),
  Back; "Base - Path" names on level-up cards and `CardTooltip`; `path` and `pathSkip` (X) event effects (particles,
  `docs/ui-rules.md`). Layout through `SurvivorArena.ElementLayout` style pure rects. Verify: layout/overlap test
  (`tests/test_survivor*.lua`), offline suite.
- [x] T10 (S): deploy (`python tools/pipeline/deploy.py guildgames`) + `verify.md` in-game steps for `/qa`. **STOP: user
  QA in WoW.**
- [x] T11 (M): skill `guildgames-survivor-new-path` (the dialog: list abilities without paths, one at a time propose 2
  paths with mechanics and numbers, the user picks/edits, then the fixed steps: data, rule hook, `PATH_TEXT`, test,
  page rebuild, a feature folder per batch). Verify: dry run on one ability with the user (no code written).
- [x] T12 (S): docs: README Survivor section, CHANGELOG, `docs/status.md`, `ChangeLog.lua` line suggestion in doc.md,
  skills-page skill text.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: several level-ups at once (big xp burst) crossing a path level and an element level -> both menus come, one
   after the other, after all level-up cards; nothing lost. Pinned by: T3
2. RF2: path prompt when no owned ability has open paths (early run, or all pathed) -> X animation, skipped, not an
   empty menu, not a frozen run, not kept for later. Pinned by: T3
3. RF3: Back on the path cards, then a different ability -> the first ability gets no path; Back on the ability tiles
   does nothing. Pinned by: T4
4. RF4: Lua and JS diverge (draw order of `run.random` in the new menu, `pathLevel` rounding) -> golden test fails.
   Pinned by: T6
5. RF5: a pathed ability at its maximum level -> no level-up card for it, its tooltip still says "Base - Path"; the
   heal card still appears when nothing can level. Pinned by: T4, T9
6. RF6: eternal picked after undying already fired (today's special case in `Choose`) -> recharge starts at the pick.
   Pinned by: T5

## Cross-cutting checklist (answer every line; "n/a" with a reason is fine)
- [x] Protocol: unchanged (T1: survivor runs are local, only the stake/result is booked).
- [x] Stored data: none (T1: only `survivorPending = { name, c, t }` and `pct` are saved; the run is in memory).
- [x] Trust model: n/a, no peer data.
- [ ] Localization: path keys only in state; all texts via `Text[...]` in `PATH_TEXT`; new Locales lines.
- [x] Load order: no new Lua file (generated Survivor.lua and SurvivorArena.lua already in the TOC).
- [x] Packaging: unchanged; `survivor/`, `tools/`, `docs/` stay out of `ship`.
- [ ] UI layout: path tiles/cards/Back in every state through pure layout rects + overlap test (T9); icons first,
  tooltips for text; particles on a path pick.
- [x] 3D models: n/a.
- [ ] Tests: `tests/test_survivor_paths.lua` (new) + golden re-record; adversarial: RF1-RF6.
- [ ] Docs: README, CHANGELOG, docs/status.md, doc.md, both skills.

## Dependencies
- 186 is still `in-progress` (T12: card/layout view in TS, T19-T21). This feature changes the Lua arena cards (T9); if
  186 T12 lands first, T9 is done in its TS view instead. Do not run both at once.

## Decisions (user answers and design choices, newest last)
- 2026-12-20: testing is done in the browser (Play tab) first; only after the user confirms it there is the WoW arena
  changed and tested in game (user). Tasks are split into a browser phase (T1-T7) and a WoW phase (T8-T10).
- 2026-12-20: new paths are designed later, ability by ability in a dialog, through a new skill (user); this feature
  ships the engine, the menu, the 4 migrated paths and the skill.
- 2026-12-20: element and path prompts alternate every 3 levels (user: "every other 3 levels in switch with the
  elements pick"). Exact levels: see D2.

- 2026-12-20: D1 a path is not inherently stronger; it modifies the ability in an interesting, distinct way (user).
  The migrated four are tuned as sidegrades; the new-path skill (T11) states this as its first rule.
- 2026-12-20: D2 levels: element at 5, path at 8, then alternating every 3 (element 11, path 14, element 17 ...)
  (user: "you decide"; why: the first element stays where players know it, and by level 8 the tower owns enough
  abilities for a path menu to have candidates).
- 2026-12-20: D2 changed to every 4 levels: element 5, path 9, element 13, path 17 ... (my choice, D2 was left to
  me). Why: elements keep their old levels 5, 13, 21, 29, so element balance does not move; with every 3 levels and
  the reshuffled card pool, seeded bot runs never ended (evidence/run-lengths.md).
- 2026-12-20: `SLOW_FLOOR = 0.4`: the nova slow / chill times the frost aura never leaves a monster below 40% of its
  speed (a root still stops it). Why: slow stacking plus earth pushes made endless runs (evidence/run-lengths.md).
- 2026-12-20: migrated numbers (sidegrades, D1): Heartwood: vitality gives 0 + 1.5 per tower level instead of 25 + 1
  (even at level 50). Colossus: vitality gives half its health; +10% damage per 100 maximum health. Phoenix: rising
  bursts for 40% of maximum health per undying level and pushes 40 px, but no safe seconds. Eternal: undying ready
  again 180 / 150 / 120 s after rising, but rises with half the health. A path has its ability's level.
- 2026-12-20: D3 a path may be taken on an ability at level 1 (user).
- 2026-12-20: D4 a path prompt with no candidate shows an X animation and is skipped, never banked (user).
- 2026-12-20: D5 no path icon: the card keeps the base icon and its name becomes "<base> - <path>", e.g.
  "Thorns - Despair" (user).

## Open questions
- none
