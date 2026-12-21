# Survivor live relation map in game and web

Status: done | Since version: 1.20.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
While a Survivor pick menu is open (level-up, element, path), a map button at the top right opens "Who affects what":
every ability and path bubble, grouped by family, with the run's owned abilities lit (level badge, element ring) and
the links between them drawn in the source's colour. Dots run along lit links and a node flashes when its ability
strikes. A path's own upgrade links run into its bubble; an upgrade the path drops shows a red dashed link. The skills
page's Relations tab and its live map draw the same graph from the same model.

## How to use
- WoW: in any pick menu, click the map icon (top right). Close with its X, Escape, the icon again or by picking a card.
  Hover a node for its name and text.
- Web (docs/survivor-skills.html): Relations tab (hover/click to filter) and the Play tab's live map (no pause).

## How it works
- Data (SavedVariables): none.
- Messages: no change.
- Modules: `survivor/src/view/relations.ts` (FAMILIES, SYNERGIES, PATH_LINKS, BuildGraph, LiveState, PingKey,
  EdgeColor; compiled into `Core/Minigames/Survivor.lua` as `Survivor.View.Relations` and into the web bundle);
  `UI/SurvivorMap.lua` (WoW overlay: nodes, badges, lines, pooled dots, pings); `survivor/src/web/relmap.ts` (the one
  web map component). Path links (`adds`, `drops`, `boosts`) are typed in `PATH_LINKS`; a new path adds its entry there.
- Parity: `View.ParityLines` includes the LiveState at every step, so the menu walk hashes prove Lua and JS agree.

## Localization
"Who affects what" (deDE "Wer beeinflusst was"). Names and texts come from the existing ability/path text keys.

## Limits and known issues
- No still-map option in WoW; not shown outside pick menus. Load with 120 monsters not measured in game (RF3).

## Changelog line
- Survivor: a "Who affects what" map in every pick menu (and on the skills page) shows which of your abilities boost
  which, lit and animated as they strike; path bubbles show the upgrades they add (and drop, in red).
