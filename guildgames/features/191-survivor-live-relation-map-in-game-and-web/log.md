# 191 Survivor live relation map in game and web: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-20 21:41 | PLAN | Feature created
- Did: scaffolded `features/191-survivor-live-relation-map-in-game-and-web/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-20 21:41 | PLAN | Spec written from the 2026-12-20 view review
- Did: filled spec.md (goal, requirements, design, tasks, review focus, checklist, decisions) and the verify.md rows from the review of game vs web views and the user's ten answers
- Result: spec planned, no code changed
- Evidence: spec.md Decisions list the user answers
- Next: wait for 190 to be done, then T1

## 2026-12-21 07:08 | BUILD | T1-T4 shared model and one web map component
- Did: new `survivor/src/view/relations.ts` (FAMILIES, SYNERGIES, PATH_LINKS moved from the generator; BuildGraph,
  LiveState, PingKey, CurvePoint, LinksOf, EdgeColor), exported as `Survivor.View.Relations` in both entries; new
  `survivor/src/web/relmap.ts` (mountMap, options paths/interactive/live); `tools/survivor_skills_page.html` mounts it
  for the Relations tab (interactive) and the live map (live), own layout/live code removed, setSheet no longer pauses;
  `tools/survivor_skills_page.lua` reads the data from the bundle; its asserts moved to `tests/test_survivor_relations.lua`.
- Result: both maps draw the same 90 links; Relations tab now shows path bubbles; live map lights owned nodes, pings
  throttled, run time advances with the map open.
- Evidence: generator "docs/survivor-skills.html: 35 abilities, 11 families, 6 elements, 8 prompts at most" (unchanged);
  `luajit tests/run.lua` -> 825 passed, 0 failed; `npm test` -> "the web build shows the same menus as the addon build
  (100 walks)"; browser (localhost:8765): click on napalm -> panel "Fireball", live map knives "level 1", 6 pings in 2 s,
  clock 0:08 -> 0:09 with the map open; no console errors.
- Next: T5 WoW overlay (new `UI/SurvivorMap.lua`, TOC change -> game restart), then T6 dots/flash, T7 parity in golden.mjs.

## 2026-12-21 07:37 | BUILD | T5 T6 WoW overlay, path-bubble links
- Did: UI/SurvivorMap.lua (overlay: nodes, level badges, links, dots, pings, close by button/Escape/pick), map
  button in every pick menu (MenuLayout `map` rect, UI/SurvivorArena.lua, "map" icon kind in UI/Window.lua), both
  TOCs, deDE "Who affects what"; relations.ts `adds` always drawn + new `drop` edge kind (red dashed on the page);
  tests: overlay layout test, adds/drop live-state checks, test_load opens the map in a run; menu hashes re-recorded.
- Result: suite green, page shows 95 links with the pierce -> flamesnake drop lit red when flamesnake is taken.
- Evidence: `luajit tests/run.lua` -> "826 passed, 0 failed"; `npm test` ok; deploy "GuildGames-Dev: 125 files".
- Next: user's in-game QA (game restart: TOC change), then T7 parity, verify.md, doc.md.

## 2026-12-21 07:52 | VERIFY | In-game check passed
- Did: user ran the in-game checklist (map button, overlay, dots, path-bubble links, red drop link, close paths, tooltips)
- Result: "works ingame as expected"; RF3 (late-run load) not run, accepted open with the release request
- Evidence: user message 2026-12-21
- Next: T7 parity

## 2026-12-21 07:52 | BUILD | T7 T8 parity of the map state, docs
- Did: survivor/src/view/parity.ts adds Canonical(LiveState(...)) to every walk step; fixtures re-recorded
  (luajit tools/survivor_menus.lua); verify.md, doc.md, spec checklist; skills guildgames-survivor-skills-page and
  guildgames-survivor-new-path point at relations.ts; page regenerated; deployed
- Result: Lua and JS give equal map states on 100 walks; the walks take all six paths (flamesnake 259 steps)
- Evidence: npm test -> "the web build shows the same menus as the addon build (100 walks)"; luajit tests/run.lua ->
  "826 passed, 0 failed"
- Next: release 1.20.0

## 2026-12-21 07:52 | DONE | Feature done
- Did: status done in spec.md and INDEX.md
- Result: ready for release 1.20.0
- Evidence: verify.md
- Next: release, then the darkness physics plan
