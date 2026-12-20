# 187 Vortex element orbs (game + skills page): spec

- Status: done
- Created: 2026-12-20
- Target version: n/a (dev page, not shipped in the addon zip)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
The element pick menu of Survivor (in game and on the web Play tab) shows round element orbs that spin out of the tower in a vortex, swing and glow when they land, lift on hover and show their names only on hover. The round ability icons of the Survivor skills page spin into place out of a vortex, then swing and glow, lift on hover, and show their names only on hover.

## Requirements
- R1: When the relation map (All skills tab) or the live map (Play tab) is shown, every round icon starts at the map's centre and spirals out to its place (a rotation of at least one turn while its radius and size grow), staggered per icon.
- R2: After an icon lands it swings like a pendulum (a damped swing) and glows once in its own colour, then keeps a slight sway.
- R3: On hover (and on keyboard focus) an icon lifts up, grows a little and casts a shadow, and smoothly settles back on leave.
- R4: The name under an icon (and on the Play tab its "level n" line) is hidden and fades in only on hover or keyboard focus.
- R5: Under `prefers-reduced-motion` icons stand in place at once with no vortex, swing, sway or glow; the names still show on hover.
- R6: Clicks, keyboard selection, the focus dimming, the selection halo and the Play tab ping keep working.
- R7 (game): the element pick menu shows one round orb per offered element (icon in a ring of its colour) instead of the square cards; the ability tiles and Back that follow are unchanged.
- R8 (game): each orb starts small at the arena centre (the tower), spirals out to its place (1.5 turns, the icon spinning, staggered 0.12 s), swings as a damped pendulum and glows once when it lands, then keeps a slight sway.
- R9 (game): on hover an orb lifts and grows a little with a shadow; its name shows only on hover (the tooltip with the element text as before); orbs, title and names stay apart, inside the arena and above the HUD rows.
- R10 (web Play tab): the same element orbs: vortex from the arena centre, swing, glow, hover lift, name and modifier only on hover; motion off under `prefers-reduced-motion`.

## Non-goals
- The small badges in chips, cards and the Paths & elements sketch (they keep their labels and stay still).
- The level-up cards and the ability tiles (they keep their look).

## Design
- Files touched: `tools/survivor_skills_page.html` (changed): node markup and CSS; `docs/survivor-skills.html` (rebuilt).
- Node markup: `g.node[translate(x,y)] > g.in (vortex) > g.lift (hover) > g.sw (swing, glow) > halo, glyph, text`.
  Each node carries `--vx/--vy` (map centre minus its place) and `--c` (its colour).
- Vortex: CSS keyframes `translate(C-P) rotate(-540deg) scale(.05) translate(P-C)` to the same list with `rotate(0) scale(1)`,
  i.e. a spiral around the map centre that ends at the identity. Transform box: view box, origin `0 0` (the icon centre).
- Swing: rotation about a pivot above the icon (`0 -34px`), damped keyframes, then an endless ±2° sway with a per-icon phase.
- Glow: a `drop-shadow` in `--c` on `.sw`, peak after landing.
- Hover: `.lift` transition `translateY(-6px) scale(1.12)` plus a dark drop shadow.
- Scoped to `#g` and `#lg` so badges are untouched. Hidden sections restart the vortex each time a tab is shown (CSS animations restart on display).
- Game: `UI/SurvivorArena.lua`: `OrbLayout(count)` (rects), `OrbPose(index, count, age, hover)` (pure pose: x, y, size, rotation, alpha, glow, label), `buildOrb`, `showOrbs`/`updateOrbs`/`hideOrbs` on an `orbLayer` OnUpdate; `showCards` routes element choices to the orbs. Tests in `tests/test_games_ui.lua`.
- Web: `survivor/src/web/play.ts` renders `.porbs > button.porb` for element choices and sets `--vx/--vy` per orb after insert (`placeOrbs`); CSS in the page template.
- Data shape change: none. Message shape change: none.

## Tasks
- [x] T1 (M): markup + CSS for vortex, swing/glow, hover lift, hover-only text, reduced motion. Verify: rebuild + page check.
- [x] T2 (S): look at both maps in Chrome (landing, hover, tab switch). Verify: screenshots/DOM checks.
- [x] T3 (S): update the artifact. Verify: publish result.
- [x] T4 (M): game element orbs (layout, pose, widgets) + tests. Verify: `luajit tests/run.lua`.
- [x] T5 (M): web Play tab element orbs. Verify: build, page check, Chrome.
- [x] T6 (S): deploy + emulator run of the element menu. Verify: sim output in evidence/.
- [x] T7 (S): update the artifact again.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: icon transform after the vortex not exactly identity -> icons off their edges. Pinned by: T2 (bounding box of node centres equals `pos`).
2. RF2: hover filter on `.sw`/`.lift` fights the `brightness` hover/ping filter on `circle.body` -> ping no longer flashes. Pinned by: T2.
3. RF3: Play tab map built while hidden -> vortex already over when first opened. Pinned by: T2 (switch tabs).
4. RF4: hidden names leave the map unreadable for keyboard users -> focus shows the name. Pinned by: T2.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: n/a, dev page only
- [x] Stored data: n/a
- [x] Trust model: n/a, no peer data
- [x] Localization: n/a, dev page in English
- [x] Load order: no new file (SurvivorArena.lua changed only), `/reload` is enough
- [x] Packaging: `tools/` and `docs/` are not shipped; `UI/SurvivorArena.lua` ships (unchanged list)
- [x] UI layout: lift stays inside the map (6 px), names unchanged in place
- [x] 3D models: n/a
- [x] Tests: `tools/survivor_skills_page_check.js` (stub DOM) still passes; looks checked in Chrome
- [x] Docs: doc.md; no README/CHANGELOG line (dev tool)

## Decisions (user answers and design choices, newest last)
- 2026-12-20: "round elements icons" read as the round ability icons of the relation map; applied to the All skills map and the Play tab's live map, which is a copy of it (the user asked to plan and implement directly).
- 2026-12-20: names hidden on both maps, shown on hover and on keyboard focus (focus added for accessibility).

- 2026-12-20: the user said "i didnt see a animation for the ingame elements": the request meant the in-game element pick menu. Its square cards became round orbs with the animation (R7-R9), and the web Play tab got the same (R10) so both builds match; the page map work stays.

## Open questions
- none
