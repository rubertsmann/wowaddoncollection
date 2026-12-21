# 191 Survivor live relation map in game and web: spec

- Status: done
- Created: 2026-12-20
- Target version: next GuildGames minor after 190
- Owner: claude (build), user (decisions, in-game checks)
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | needs [190](../190-survivor-shared-menus-and-cards-for-game-and-web/spec.md) | extends [186](../186-survivor-typescript-single-source-with-web-and-addon-export/spec.md) R5

## Goal
The "Who affects what, live" map (which abilities of this run boost which, lit and animated as they strike) is built
from one TypeScript model and shown in WoW as well as on the web, with the same nodes, links, layout and animation.

## Why (the review, 2026-12-20)
The live map exists only on the web (`tools/survivor_skills_page.html`: `layout(true)`, `ledges`, `liveState`,
`liveEvent`). Its data is typed into the page generator, which never ships: `FAMILIES`, `SYNERGIES`, path
`adds`/`drops`/`boosts` in `tools/survivor_skills_page.lua`. In WoW the player only sees the HUD row of owned icons.

## Requirements
- R1 Map data in the source: `FAMILIES`, `SYNERGIES` and the path links (`adds`, `drops`, `boosts`) move from
  `tools/survivor_skills_page.lua` to `survivor/src/view/relations.ts`, compiled into the addon and the web bundle.
  The page generator reads them from there; its asserts (every ability in exactly one family) move to tests.
- R2 One map model: `relations.ts` gives the static graph (nodes for abilities and path bubbles, edges of kind
  `req` / `syn` / `fork`, the node positions and family boxes for a width) and `LiveState(run)`: per node on / open /
  level / element colour, per edge lit or not (dropped upgrades stay dark once their path is taken). Pure, no host calls.
- R3 WoW: when a pick menu is open (level-up, element, path), a button at the bottom of the menu opens the map as an
  overlay over the arena; it closes with the same button, Escape or a pick. The run is already paused by the menu;
  the map never pauses or unpauses anything itself.
- R4 Web: the map keeps its place (Play tab panel, `#game` bottom card) and draws from the same model and layout;
  opening it no longer pauses the run (`setSheet` pause logic removed).
- R5 Same animation in both: lit links carry moving dots in the source ability's colour (synergies `#6fd3ff`), at most
  60 at once; an ability node flashes when one of its events fires (at most once per 300 ms per node). In WoW the dots
  run only while the map is shown and are pooled (no new textures per frame). Reduced motion (web) / a still map
  option is not added in WoW (non-goal).
- R6 Fit and overlap: the WoW overlay shows the whole graph scaled to the arena overlay; node labels and level text
  never overlap other nodes or the close button at the smallest scale (pure layout test). Names come from the text
  keys (`ITEM_TEXT`, `PATH_TEXT`), German included.
- R7 Parity: `LiveState` from the generated Lua equals the JS one for the same seeds and bot picks at every pick
  (on/open/level/element per node, lit per edge).

## Non-goals
- Showing the map in WoW outside a pick menu (decided: only while the cards are open).
- Clicking nodes for details in WoW (the web Relations tab keeps that).
- Changing which abilities boost which (the rules' `requires` stay the source; `SYNERGIES` must stay true to the code).
- Sharing the drawing code between WoW and the web: WoW draws with lines/textures, the web with SVG; both use the same
  positions. On the web itself there is one drawing component (`survivor/src/web/relmap.ts`) for both maps.

## Design
- Files touched:
  - `survivor/src/view/relations.ts` (new): data (R1), `Graph(width)`, `LiveState(run)`, `PingKey(run, event)`.
  - `survivor/src/host/*-entry.ts`, `scripts/build.mjs` (changed): export and checksum it.
  - `Core/Minigames/Survivor.lua` (generated): gains `Survivor.Relations`.
  - `UI/SurvivorArena.lua` (changed) or a new `UI/SurvivorMap.lua` (new; TOC after SurvivorArena): the menu button,
    the overlay frame, node textures/labels, edge lines (`CreateLine`), the dot pool and the ping on events.
  - `tools/survivor_skills_page.lua` (changed): `FAMILIES`/`SYNERGIES`/path links removed, read from the bundle.
  - `survivor/src/web/relmap.ts` (new): `mountMap(svg, { paths, interactive, live, ... })`, the one web component the
    Relations tab (interactive: hover/click/filter/link toggles) and the live map (live: setState/ping) both mount.
  - `tools/survivor_skills_page.html` (changed): both maps mount `SurvivorGame.Play.mountMap`; its own `layout`,
    `pathOf`, `liveState`, `liveEvent` are gone; no pause in `setSheet`.
  - `tests/test_survivor_relations.lua` (new): family coverage, synergy keys exist, layout no-overlap, live state cases.
  - `survivor/scripts/golden.mjs` (changed): R7 parity.
  - `Locales/deDE.lua` (changed): the button's tooltip and the overlay title.
- Data shape change: none. Message shape change: none.
- Pure logic lives in: `survivor/src/view/relations.ts`; WoW drawing in the UI file only.

## Tasks
- [x] T1 (M): move families, synergies, path links to `relations.ts`; generator reads them. Verify: generator output
  unchanged (same ability/family counts line), page check green.
- [x] T2 (M): `Graph(width)` = today's `layout(true)` positions; web live map uses it. Verify: page check + browser look.
- [x] T3 (M): `LiveState` + `PingKey`; web `liveState`/`liveEvent` use them. Verify: `test_survivor_relations`.
- [x] T4 (S): web: opening the sheet no longer pauses. Verify: page check (run time advances while open).
- [x] T5 (L): WoW overlay: button in the menu, nodes, edges, labels, close by button/Escape/pick. Verify: offline
  layout test + in-game checklist.
- [x] T6 (M): WoW animation: pooled dots on lit links, node flash on events, stopped while hidden. Verify: in game.
- [x] T7 (M): R7 parity Lua vs JS. Verify: `npm test`.
- [x] T8 (S): rebuild page, update artifact, deploy, in-game list. Verify: log lines.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: map open, then the player picks a card (menu closes, run resumes) -> map closes with it, no OnUpdate left
   running. Pinned by: T5.
2. RF2: a path taken that drops an upgrade (flamesnake drops pierce) -> that link goes dark in both hosts. Pinned by: T3, T7.
3. RF3: 120 monsters and many strikes per second -> pings throttled to one per node per 300 ms, dots capped at 60;
   no frame drop in WoW. Pinned by: T6 + in-game check.
4. RF4: an ability added later without a family -> a test fails (was a generator assert). Pinned by: T1.
5. RF5: German names, smallest overlay scale -> labels shrink or cut, no overlap. Pinned by: T5 layout test.

## Cross-cutting checklist
- [x] Protocol: n/a, no addon messages.
- [x] Stored data: n/a (the map state is not saved).
- [x] Trust model: n/a, no peer data.
- [x] Localization: one new string ("Who affects what", deDE; tooltip and title share it) (button tooltip, overlay title) with deDE lines; family names stay page-only
  unless shown in WoW (then they get keys too).
- [x] Load order: if `UI/SurvivorMap.lua` is added, it goes after `UI/SurvivorArena.lua` in both TOCs (needs a game
  restart, not /reload).
- [x] Packaging: no change to `ship`.
- [x] UI layout: pure graph layout with an overlap test at the WoW overlay size; the button sits in the menu without
  overlapping cards, text box or Back (190's `MenuLayout` gains a `map` rect).
- [x] 3D models: n/a.
- [x] Tests: `tests/test_survivor_relations.lua`, parity in `golden.mjs`, page check.
- [x] Docs: README, CHANGELOG, doc.md, skill `guildgames-survivor-skills-page` (data no longer in the generator),
  skill `guildgames-survivor-new-path` (path links now in `relations.ts`).

## Decisions (user answers and design choices, newest last)
- 2026-12-20: Separate feature after 190 (user).
- 2026-12-20: WoW: a button at the bottom of the card menu opens the map as an overlay, only while the cards are open
  (user).
- 2026-12-20: Pause: WoW is already paused by the card menu; the browser does not pause when the map opens (user).
- 2026-12-20: Animation the same as the web: moving dots on lit links and a flash per strike (user).
- 2026-12-20: Families, synergies and path links move into the TypeScript source and ship with the addon (user).

- 2026-12-21: One web component for the Relations tab and the live map, differing only by options; click/hover
  highlighting is on only for the Relations tab (user).
- 2026-12-21: The Relations tab shows the path bubbles too (same graph as the live map); clicking a path bubble opens
  its ability's panel (design, follows from one component).
- 2026-12-21: Exported names: `BuildGraph(withPaths)` (not `Graph(width)`: the graph has fixed map units, `SIZE`;
  hosts scale it), `LiveState(graph, items, paths, elements)`, `PingKey(event, paths)`, `CurvePoint`, `LinksOf`,
  `EdgeColor`, `Dropped` (design).

## Open questions
- New file `UI/SurvivorMap.lua` (TOC change, game restart) or inside `UI/SurvivorArena.lua`? (design; default new file)
- 2026-12-21: WoW map draws no name labels; names and descriptions show in the hover tooltip (no overlap at 480 wide).
  Levels are small badges at a node's lower right.
- 2026-12-21: a path's own upgrade links (`adds`) are always drawn into the path bubble, even when the upgrade
  already boosts the base ability; a dropped upgrade gets its own red dashed `drop` link into the bubble, lit while
  the upgrade is owned.
