# 190 Survivor shared menus and cards for game and web: spec

- Status: verifying
- Created: 2026-12-20
- Target version: next GuildGames minor (after 188/189 are committed)
- Owner: claude (build), user (decisions, in-game checks)
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | follows [186](../186-survivor-typescript-single-source-with-web-and-addon-export/spec.md) R1 | next: [191](../191-survivor-live-relation-map-in-game-and-web/spec.md)

## Goal
The Survivor pick menus (level-up, element, path) are described once in TypeScript and drawn from that one
description by the WoW addon and by the web artifact, so the game, the Play tab and the `#game` phone view show the
same cards, titles, texts and steps; the web only adds (Play tab) or hides (`#game`) its bench controls.

## Why (the review, 2026-12-20)
Feature 186 moved the rules to TypeScript but not the view logic. Today there are three hand-written menus:

| | WoW (`UI/SurvivorArena.lua`) | Play tab (`survivor/src/web/play.ts` `cardHtml`) | `#game` (`tools/survivor_skills_page.html` `pictureCards`) |
|---|---|---|---|
| Level-up card | icon, one name line, group icon; text in GameTooltip | text card: key number, group dot, name, "Level n of 5", description, level line | picture card: name, glyph, level pips; text box above |
| Element step 2 / path step 1 | icon tiles | text cards | picture cards |
| Titles | "Level up! Pick an item", "Pick your first item", "Pick an element", "Pick an ability for {element}" | "Level n: pick a card", "Element received: pick one", "{element}: choose an ability" | as Play tab |
| Level | "New! 3/5" / "Lv n" in the tooltip | "New of 5" / "Level n of 5" | pips |
| Built by | WoW frames | HTML string | MutationObserver rewriting the Play tab's HTML |

Any change lands in one of the three and silently drifts from the others.

## Requirements
- R1 One menu model: a pure TypeScript module `survivor/src/view/menus.ts` turns a run into a `MenuView`: title
  (English locale key + parameters), the card list (kind, ability key, path key, element key, icon key, name key,
  group, level, maximum, "new" slot text, rim colour, text lines for the text box), the Back button (shown or not),
  and the layout rects (title, text box, cards, back) for a given width/height. It compiles to Lua with the rules
  (TSTL) and to JS with the web bundle. No host calls, no drawing, no locale lookups inside.
- R2 Same card face everywhere: name on top, the ability icon, level pips (filled = level), the group colour on the
  rim; an element-target card adds the element colour as a ring; a path card is named "Ability - Path"; the heal
  card has a heart and no pips.
- R3 Same titles everywhere, WoW's wording (already in `Locales/deDE.lua`): "Pick your first item", "Level up! Pick an
  item", "Pick an element", "Pick an ability for {element}", "Choose a path", "{ability}: choose its path".
- R4 Cards on every step: the element menu's ability step and the path menu's ability step use the same cards as the
  level-up menu (no tiles). Up to 8 cards (5 attacks + 3 element passives; 5 attacks + 5 passives for paths) wrap to
  two centred rows when one row does not fit; the element step 1 keeps its orbs (feature 187).
- R5 One text box above the cards: hover (mouse), keyboard focus (web) or a 350 ms touch hold (web) fills it with the
  card's lines (name, group + "New! 3/5" or "Lv n", description, level line). WoW draws the same box in the arena
  instead of GameTooltip for cards and orbs. The box never overlaps a card, the title or the HUD rows.
- R6 Web views: the Play tab shows exactly the game view (the same menu DOM) plus its bench panels around the arena;
  `#game` is the same view with the bench hidden by CSS only. `pictureCards`, its MutationObserver and the text-card
  branches of `cardHtml` are removed.
- R7 One icon table: `survivor/src/view/icons.ts` maps every ability, path, element and the heal card to a WoW icon
  path and a web glyph name. A test fails when an entry lacks either; WoW and the page read only this table
  (the page's `ICON` map and the addon's `item.icon` fields go away or are generated from it).
- R8 Parity test: the same seeds and bot picks, run through the generated Lua and through the JS bundle, give equal
  `MenuView`s (titles, card keys, levels, lines) at every pick. Plus the existing layout tests move to the model:
  no overlap and inside the arena for every card count 1..8, every menu kind, with and without Back.
- R9 Freshness gate: `tools/pipeline/build.py guildgames` (and `deploy.py`) refuses when `npm test` in
  `guildgames/survivor` fails or the generated Lua / web bundle is stale.

## Non-goals
- Sharing the arena drawing (monsters, projectiles, effects): WoW textures and the browser canvas stay separate.
- Same pictures: WoW keeps its icon textures, the web keeps SVG glyphs (the artifact CSP blocks images); R7 keeps
  them paired, not identical.
- Moving `ITEM_TEXT` / `ELEMENT_TEXT` / `PATH_TEXT` out of `UI/SurvivorArena.lua` (see Open questions).
- The live relation map: feature 191.
- Balance or rule changes.

## Design
- Files touched:
  - `survivor/src/view/menus.ts` (new): `MenuView`, `BuildMenu(run)`, `MenuLayout(view, width, height)`.
  - `survivor/src/view/icons.ts` (new): the icon table (R7).
  - `survivor/src/host/lua-entry.ts`, `web-entry.ts` (changed): export the view module next to the rules.
  - `survivor/scripts/build.mjs` (changed): the Lua bundle also contains `view/`; the checksum covers it.
  - `Core/Minigames/Survivor.lua` (generated): gains `Survivor.View`.
  - `UI/SurvivorArena.lua` (changed): `showCards` / `showTiles` / `CardTooltip` / `CardLayout` / `PathLayout` / titles
    replaced by one `drawMenu(view)`; keeps frames, textures, text lookup (`Text[...]`, `ITEM_TEXT`), sound, effects.
    Tiles and GameTooltip for cards removed; a text box frame added.
  - `survivor/src/web/play.ts` (changed): `cardHtml` / `renderOverlay` draw from `MenuView` (picture cards, text box,
    hold/hover handling moved here from the template).
  - `tools/survivor_skills_page.html` (changed): `pictureCards`, its observer and the hold code removed; `#game` CSS
    only hides bench parts. `ICON` read from the bundle.
  - `tools/survivor_skills_page.lua`, `tools/survivor_skills_page_check.js` (changed): icons from the table; check
    that Play and `#game` render the same menu nodes.
  - `tests/test_games_ui.lua` (changed): layout tests call `Survivor.View.MenuLayout`.
  - `tests/test_survivor_menus.lua` (new) + `survivor/scripts/golden.mjs` (changed): R8 parity on menu views.
  - `tools/pipeline/build.py`, `deploy.py` (changed): R9 gate (GuildGames only, via `pipeline.json` `prebuild`).
- Text: the model carries keys, the host translates. Titles are English locale keys with `{params}` (Lua:
  `Format(Text[key], params)`; web: the key itself); names and descriptions by ability/path/element key
  (Lua: `ITEM_TEXT` etc.; web: the page data, which the generator already reads from the same tables).
- Data shape change: none (no SavedVariables). Message shape change: none.
- Pure logic lives in: `survivor/src/view/menus.ts` (generated into `Core/Minigames/Survivor.lua`); WoW calls stay in
  `UI/SurvivorArena.lua` and `Core/Game/Api.lua`.

## Tasks
- [x] T0 (S): 188/189 committed (or explicitly built on); baseline `luajit tests/run.lua` and `npm test` recorded.
  Verify: log lines.
- [x] T1 (M): `view/icons.ts` with every key; generator and addon read it. Verify: `test_survivor_menus` icon case.
- [x] T2 (L): `view/menus.ts` `BuildMenu` for first pick, level-up, heal, element steps 1-2, path steps 1-2, with
  title keys and text lines. Verify: TS unit run in `golden.mjs` + `test_survivor_menus`.
- [x] T3 (M): `MenuLayout` incl. two-row wrap and the text box; move the overlap tests. Verify: `test_games_ui`.
- [x] T4 (L): `SurvivorArena.lua` draws from `MenuView` (cards on every step, text box, no tiles, no card tooltip).
  Verify: offline suite + in-game checklist.
- [x] T5 (M): `play.ts` draws from `MenuView` (picture cards, text box, hover/focus/hold). Verify: page check.
- [x] T6 (S): template: drop `pictureCards` and the observer; `#game` = CSS hiding only. Verify: page check + browser look.
- [x] T7 (M): R8 parity test Lua vs JS on 20 seeds x bots. Verify: `npm test`, `test_survivor_menus`.
- [x] T8 (S): R9 gate in build/deploy. Verify: a stale Lua makes `build.py` exit 1.
- [ ] T9 (S): rebuild page, update artifact `cb1c0299-cabd-420d-8b07-decbe608d256`, deploy, hand over the in-game list.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: 8 cards in the 290x200 arena (element step with 5 attacks + 3 passives) -> two rows, no overlap with title,
   text box or HUD rows. Pinned by: T3.
2. RF2: German client, a long path name ("Ability - Path") on a 54 px card -> shrinks then cuts, never overlaps the
   pips. Pinned by: T4 (fitText) + in-game check.
3. RF3: an offer changes while the text box shows a card (pick, Back, new offer) -> box clears, never shows the old
   card. Pinned by: T4/T5.
4. RF4: touch hold then release on web -> the card is read, not picked; a short tap picks. Pinned by: T5 (moved from
   the template, keep its swallow logic).
5. RF5: a key missing in the icon table or in the page data (new ability from 189) -> build/test fails, no blank card.
   Pinned by: T1, T7.

## Cross-cutting checklist
- [x] Protocol: n/a, no addon messages.
- [x] Stored data: n/a, no SavedVariables change.
- [x] Trust model: n/a, no peer data.
- [x] Localization: titles reuse existing keys in `Locales/deDE.lua`; no new strings expected (the web
  "New of 5" wording goes away). Any new key gets a deDE line.
- [x] Load order: no new addon file (the view is inside the generated `Survivor.lua`).
- [x] Packaging: `survivor/` stays out of `ship`; R9 adds a prebuild check only.
- [x] UI layout: pure `MenuLayout` rects with the overlap test for every count and menu kind (R8, RF1).
- [x] 3D models: n/a.
- [x] Tests: `tests/test_survivor_menus.lua` (new), `test_games_ui.lua` (changed), `golden.mjs` parity, page check.
- [x] Docs: README (Survivor menu text), CHANGELOG, doc.md, skill `guildgames-survivor-skills-page` (no more
  `pictureCards`), memory `survivor-typescript-plan`.

## Decisions (user answers and design choices, newest last)
- 2026-12-20: Two features: 190 cards/menus, 191 live map (user).
- 2026-12-20: Card face = name, icon, pips, group colour rim (the phone view's card) everywhere (user).
- 2026-12-20: Titles = WoW's wording, already translated (user).
- 2026-12-20: Cards on every step, no tiles (user).
- 2026-12-20: One text box above the cards, in WoW too instead of GameTooltip (user).
- 2026-12-20: Icons: one table, two images (WoW texture + web glyph) (user).
- 2026-12-20: Arena drawing stays per host (design: WoW frames vs canvas share nothing useful).
- 2026-12-20: The model carries text keys, hosts translate (design: keeps deDE in Lua, no strings in the rules build).

## Open questions
- Move `ITEM_TEXT` / `ELEMENT_TEXT` / `PATH_TEXT` into TypeScript too (ends the generator's one-line pattern parse),
  or keep them in Lua for now? (needs: user; default keep)
- Start only after 188/189 are committed? (needs: user; T0)
