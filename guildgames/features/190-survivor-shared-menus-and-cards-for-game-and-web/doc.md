# Survivor shared menus and cards for game and web

Status: verifying | Since version: unreleased | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Every Survivor menu (first pick, level-up, heal, element, path) looks the same in WoW, in the skills page's Play tab
and in its `#game` phone view: picture cards with the name, the icon in a ring of the group's colour (or the element
or path colour) and level pips, under the addon's titles. The card text sits in one box above the cards and fills on
hover or focus (a 350 ms touch hold on the page). The game pauses only in WoW; the browser keeps running.

## How to use
- WoW: `/gg` -> Survivor; the menus open on their own. The timer and the bomb hide while a menu is open; 6 or more
  cards take two rows and hide the HUD rows under them.
- Web: the skills page's Play tab (bench controls around it) or `#game` (the arena only, by CSS).

## How it works
- Data (SavedVariables): no change. Messages: no change.
- `survivor/src/view/menus.ts`: `BuildMenu(run)` -> `MenuView {kind, title, back, cards[]}` (cards carry locale keys
  and parts, never finished text), `MenuLayout(view, 290, 200, 141)` -> title/text/card rects, rows, `hideHud`;
  `MENU_KEYS` lists the locale keys the model can carry. `view/icons.ts`: one table, a WoW texture and an SVG glyph
  per item and element. Both builds export them as `Survivor.View` / `SurvivorGame.View`.
- `UI/SurvivorArena.lua` and `survivor/src/web/play.ts` only draw the view; texts are looked up per host
  (`ITEM_TEXT`, `ELEMENT_TEXT`, `PATH_TEXT` stay in Lua; the page carries them in its data).
- Parity: `scripts/golden.mjs` walks 20 seeds x 5 bots in both builds and compares the menu lines
  (`tools/survivor_menus.lua` records the Lua side). The page check compares `#play` and `#game` HTML.
- Release gate: `tools/pipeline.json` `prebuild` runs `npm test` in `survivor/`; `build.py` and `deploy.py` stop on a
  failure (a stale generated `Survivor.lua` included).

## Localization
Titles and labels are existing keys (`MENU_KEYS`, all with a deDE line; the locale-usage test reads `MENU_KEYS`).
The web page is English only.

## Limits and known issues
- The text box slot is 150 px high on the page; a longer text would be clipped (the longest seen is 127 px).
- The live relation map is not shared yet: feature 191.

## Changelog line
- Survivor: the same picture-card menus in the game and on the skills page, text in one box above the cards.
