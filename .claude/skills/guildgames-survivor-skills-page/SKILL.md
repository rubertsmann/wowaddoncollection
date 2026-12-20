---
name: guildgames-survivor-skills-page
description: Use when adding to, changing, rebuilding or upgrading the GuildGames Survivor skills helper page (docs/survivor-skills.html, the relation map of every tower ability with animations, families and the Paths & elements tab), when a Survivor ability, split path or element ships into Core/Minigames/Survivor.lua, or after any Survivor ability change so the page and its artifact show current numbers.
---

# The Survivor skills page

One generated HTML page shows every Survivor ability (attacks, upgrades, passive effects), how they link, numbers per
level, an animated preview per ability, the split paths and the elemental afflictions as the game has them. It shows
only what is in the game: the Proposed tab was removed on 2026-12-20 (user request). It is a dev tool: `docs/` and
`tools/` are not in the addon zip (`tools/pipeline.json` `ship`).

| File | Role | Edit it? |
|---|---|---|
| `guildgames/tools/survivor_skills_page.lua` | generator: loads Survivor.lua, families, synergies, level lines, checks, writes the page | yes |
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
every line). Split paths come from the `excludes` of `Survivor.ITEMS`.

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
is refused) and look at all three tabs. Say so when you could not.

## Update the artifact
The page is a private artifact, slug `cb1c0299-cabd-420d-8b07-decbe608d256`
(https://claude.ai/artifact/S5gsFmuyUR4o4neShUAzx5). After a rebuild and a passing check:
1. `list_files` on the slug (gives the live version; required before `publish_files`).
2. `publish_files` with `slug`, `base_version` = that version, `files` = `[{as: "index.html", path: <absolute path of docs/survivor-skills.html>}]`, a short `label`.
3. Tell the user it was **updated** (never "published"). If `read` is not `owner`, pass `shared_live`.
On a conflict, someone changed it: `read_artifact`, then ask before overwriting.

## A Survivor change ships
1. A new ability: put it in exactly one of `FAMILIES` in the generator; a non-attack needs a `SUMMARY[key]` line built
   from `DefenseStats` / `WeaponStats`, never a typed number; give it a glyph in `ICON` (names in `GLYPH`).
2. If the template has no preview for it, add a case in `specOf` (attacks map to a projectile / chain / strike /
   cleave / nova mode; passives and upgrades set an `fx` flag drawn in `step`/`draw`).
3. A link the `requires` lists do not show goes into `SYNERGIES` only when the code really does it (check by reading).
4. A new element or target type: nothing to type here; `ELEMENT_TEXT` must have every line.
5. Rebuild, check, update the artifact; log it in the feature folder of the change.

## Upgrade the page (new view, section, control)
- `#game` is the game-only phone view of the Play tab: body class `gm` hides everything but the arena and turns `.plive` into a bottom card (`setSheet`). It has no tab section of its own; keep the bench controls out of it.
  Its pick cards are pictures (`pictureCards`, run by a MutationObserver on `#p-overlay`): name on top, glyph, level pips; the text moves into one `.tipbox` above the cards, shown on hover/focus or a 350 ms touch hold (the click ending a hold is swallowed). The Play tab keeps text cards.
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
