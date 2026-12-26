---
name: guildgames-survivor-skills-page
description: Use when adding to, changing, rebuilding or upgrading the GuildGames (AzeCaught) Companion Survivor skills helper page (docs/survivor-skills.html, the relation map of every tower ability with animations, families and the Paths & elements tab), when a Survivor ability, split path or element ships into Core/Minigames/Survivor.lua, or after any Survivor ability change so the page and its artifact show current numbers.
---

# The Survivor skills page

One generated HTML page shows every Survivor ability (attacks, upgrades, passive effects), how they link, numbers per
level, an animated preview per ability, the split paths and the elemental afflictions as the game has them. It shows
only what is in the game: the Proposed tab was removed on 2026-12-20 (user request). It is a dev tool: `docs/` and
`tools/` are not in the addon zip (`tools/pipeline.json` `ship`).

| File | Role | Edit it? |
|---|---|---|
| `guildgames/tools/survivor_skills_page.lua` | generator: loads Survivor.lua (families, synergies and path links come from `Survivor.View.Relations`), level lines, checks, writes the page | yes |
| `guildgames/tools/survivor_skills_page.html` | template (CSS + JS); `__SURVIVOR_DATA__` is replaced by the data JSON | yes |
| (removed) `guildgames/tools/survivor_proposed_items.lua` | old store of ideas, deleted after c49fb0a; `git show c49fb0a:guildgames/tools/survivor_proposed_items.lua` | - |
| `guildgames/tools/survivor_skills_page_check.js` | browser-free check of the generated page | yes, when a view is added |
| `guildgames/docs/survivor-skills.html` | output | never by hand: rebuild |
| `guildgames/features/181-survivor-life-paths-and-proposed-items/` | the plan behind the page (its Proposed tab is gone) | log page changes |

Where the data comes from: numbers from `Survivor.ITEMS`, `Survivor.RANGED`, `Survivor.WeaponStats`,
`Survivor.DefenseStats` (never typed by hand); names and descriptions from `ITEM_TEXT` in `UI/SurvivorArena.lua`,
parsed by a pattern that needs each entry on ONE line: `key = { name = Text["..."], description = Text["..."] },`.
Elements: `Survivor.ELEMENTS` / `ELEMENT_FIRST` / `ELEMENT_EVERY` / `ELEMENT_OFFER` / `ELEMENT_BANK` / `ELEMENT_PASSIVES`,
texts from `ELEMENT_TEXT` in `UI/SurvivorArena.lua` (name, description, one line per target type; the generator asserts
every line). Split paths come from `Survivor.PATHS` (the `paths` field of `Survivor.ITEMS`), texts from `PATH_TEXT` in `UI/SurvivorArena.lua`, per-level lines from `PATH_SUMMARY` in the generator; how to add one: skill `guildgames-survivor-new-path`.

### Path trees (`pathTree` in the template)
An ability with paths shows as a tree: the ability on top, a fork drawn down out of it, and one card per path dealt in
one after another (the look of the Play tab's path menu). The tree is at the bottom of the Relations detail panel and,
one per ability, in the Paths & elements tab. A path can change which upgrades act on its ability (Fireball -
Flamesnake is no projectile any more, so Penetration does nothing), so every card lists its own links from
`PATH_LINKS` in `survivor/src/view/relations.ts` (shipped in the addon and the web bundle, drawn by the WoW map and both page maps), one entry per path (an empty table when it changes no link):
| Field | Meaning | Shown as |
|---|---|---|
| `drops = {{key, text}}` | an upgrade that boosts the plain ability but does nothing on this path | "No longer boosted by", struck through, red note |
| `adds = {{key, text}}` | an upgrade that acts on this path in a new way (also when it already boosted the plain ability) | green-rimmed chip in "Boosted by", green note |
| `boosts = {attacks, keys, text}` | what only this path makes stronger (`attacks = true`: every attack) | "Boosts" chips, green note |
"Boosted by" on a card is the plain ability's "Boosted by" minus `drops`, plus `adds`. Every entry is read off the
code by hand (rules.ts: WeaponStats, launch, the projectile loop, DefenseStats), like `SYNERGIES`. tests/test_survivor_relations.lua
refuses a path without an entry, a drop the plain ability is not boosted by, and an unknown key; where the numbers can
show a link (might on the phoenix burst, maximum health on colossus damage, volley on flamesnake) it asserts it too, so
add such an assert with each new entry. The check counts one card per path and each `drops` note.

The TypeScript behind the Play tab and the rules: skill `guildgames-survivor-ts`.

## Rebuild (after every change to Survivor, the store, the generator or the template)
Run from `guildgames/`:
```
luajit tools/survivor_skills_page.lua          -> "docs/survivor-skills.html: N abilities, N families, N elements, N prompts at most"
node tools/survivor_skills_page_check.js       -> "survivor-skills.html OK: ..."   (exit 1 + FAIL lines otherwise)
```
The generator stops with an assert naming what is wrong; fix the cause, never loosen the assert. The check runs the page
on a stub DOM: every ability selected with 300 preview frames, every view, every hash route; it fails on a script
error, `undefined`, `NaN`, or a view showing fewer entries than the data. It does not prove the looks: when the Chrome
extension is connected, also open the page (serve a copy from the scratchpad with `python -m http.server`; `file://`
is refused) and look at all three tabs. Say so when you could not. Pick a fresh port each time: an old server left on
a port serves an old copy and looks like a broken build.
After a change to `survivor/src/web/*.ts` run `npm run build` in `guildgames/survivor` first: the bundle's source checksum
covers only rules and view, so the generator does not notice a stale Play tab. A failed `npm test` (or the release
pipeline's prebuild) also rewrites `build/web/survivor.js`; rebuild before generating the page.

## Update the artifact
The page is a **public** artifact (anyone with the link), slug `cb1c0299-cabd-420d-8b07-decbe608d256`
(https://claude.ai/artifact/S5gsFmuyUR4o4neShUAzx5). Republish only after the user says yes for this update (a yes
is for one update, not the next). After a rebuild, a passing check and that yes:
1. `list_files` on the slug (gives the live version; required before `publish_files`).
2. `publish_files` with `slug`, `base_version` = that version, `files` = `[{as: "index.html", path: <absolute path of docs/survivor-skills.html>}]`, a short `label`.
   Pass `shared_live: "public"` and `artifact_title: "Survivor skills"` (the call is refused without them).
3. Tell the user it was **updated** (never "published").
On a conflict, someone changed it: `read_artifact`, then ask before overwriting.

## A Survivor change ships
1. A new ability: put it in exactly one of `FAMILIES` in `survivor/src/view/relations.ts` (tests/test_survivor_relations.lua fails otherwise); a non-attack needs a `SUMMARY[key]` line built
   from `DefenseStats` / `WeaponStats`, never a typed number; give it a glyph in `ICON` (names in `GLYPH`).
2. If the template has no preview for it, add a case in `specOf` (attacks map to a projectile / chain / strike /
   cleave / nova mode; passives and upgrades set an `fx` flag drawn in `step`/`draw`).
3. A link the `requires` lists do not show goes into `SYNERGIES` (`survivor/src/view/relations.ts`) only when the code really does it (check by reading).
4. A new element or target type: nothing to type here; `ELEMENT_TEXT` must have every line.
5. Rebuild, check, update the artifact; log it in the feature folder of the change.

## Upgrade the page (new view, section, control)
- `#game` is the game-only phone view of the Play tab: body class `gm` hides everything but the arena and turns `.plive` into a bottom card (`setSheet`). It has no tab section of its own; keep the bench controls out of it.
  The pick menus in the Play tab and `#game` are the same nodes: `src/web/play.ts` draws `View.BuildMenu(run)` (the model the WoW arena draws too) as picture cards (name, glyph from `View.GLYPH_SHAPES`/`ITEM_GLYPHS`, pips) laid out by `View.MenuLayout`, with one `.tipbox` in a fixed `.tipslot` above them (hover/focus, or a 350 ms touch hold whose click is swallowed). `#game` only hides things by CSS: the play area itself (`.arena`: HUD of time, level and health, the `.overlay` over the whole area, the empty `.tipbox` hidden) has one set of rules for both, so the Play tab's arena looks like `#game`; only its size and the `.gm .overlay` (fixed, full screen) differ. Never style the arena under `.gm` alone. A menu change goes in `src/view/menus.ts`, never in the template. The page check asserts WoW titles, one card per choice and Play = `#game`.
- Template rules: dark arena look, Cinzel headings, Inter body; group colours attack `#ff7340`, upgrade `#ffd133`,
  passive `#59e673`, synergy `#6fd3ff`, gold `#e8b04a`. No remote images (the artifact CSP blocks them): icons are SVG
  glyphs. Motion stops under `prefers-reduced-motion`. Targets at least 44 px; interactive cards are
  `div role=button tabindex=0` with Enter/Space, never a button inside a button (chips inside cards use `span`).
- A new tab: a `nav a href="#name" id="t-name"`, a `section id="v-name" hidden`, the name in `route()`'s list, and a
  route case in the check script.
- New data for the page: add it to the store or the generator's `data` table, assert its keys in the generator, render
  it in the template, count it in the check.
- Keep the `<meta name="claude:search">` description true when the page gains a section; keep `claude:export` rows in
  step with the All skills view.

## Rules
- Code comments carry no feature ids, dates or "user said" notes (docs/comment-policy.md); history goes in the feature log.
- The page shows only what the code does; no ideas or plans on it.
- Nothing is committed unless the user asks (then use the `commit` skill).
