# 187 Skills page vortex icons: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-20 13:54 | PLAN | Feature created
- Did: scaffolded `features/187-skills-page-vortex-icons/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-20 13:56 | BUILD | T1 vortex, swing, glow, hover lift, hover-only names
- Did: `tools/survivor_skills_page.html`: node markup `.in > .lift > .sw`, per-node `--vx/--vy/--c`; keyframes vortex (spiral about the map centre), swing (damped pendulum, pivot 34 px above), sway, glow; hover/focus lift; names and level lines hidden until hover/focus; reduced motion turns it all off. Play map's level line now goes into `.sw`. Rebuilt `docs/survivor-skills.html`.
- Result: page check green
- Evidence: `node tools/survivor_skills_page_check.js` -> "survivor-skills.html OK: 39 abilities, 6 elements, 2 split paths, 11700 preview frames; play: ..."
- Next: look at it in Chrome

## 2026-12-20 13:56 | VERIFY | T2 Chrome
- Did: served a scratch copy on localhost, opened All skills and Play
- Result: all 39 icons land on their place (largest offset 1.06 px on All skills, 1.39 px on Play: the ±2° sway); names hidden (opacity 0) and Fireball lifted with its name shown on hover; switching to Play restarts the vortex (running at 261 ms); after landing swing is finished and sway running; no script error
- Evidence: javascript checks in the tab (node centre vs `pos`, `getAnimations()`), zoomed screenshots before/after hover
- Next: update the artifact

## 2026-12-20 13:56 | DOC | T3 artifact updated
- Did: `publish_files` docs/survivor-skills.html onto the Survivor skills artifact
- Result: version 1797771375-1972 (over 1797770922-3fd9)
- Evidence: publish result
- Next: user looks at the animation in the artifact; tune timings on feedback; commit when asked

## 2026-12-20 14:20 | DEVIATION | the request meant the in-game element menu
- Did: user: "i didnt see a animation for the ingame elements"; spec.md gains R7-R10 and T4-T7, title now "Vortex element orbs (game + skills page)"
- Result: scope covers the in-game element pick menu and the web Play tab's element menu; page map work kept
- Evidence: spec.md Decisions
- Next: T4

## 2026-12-20 14:20 | BUILD | T4-T5 game and web element orbs
- Did: `UI/SurvivorArena.lua` OrbLayout/OrbPose/buildOrb/showOrbs/updateOrbs/hideOrbs, element choices routed to orbs; `tests/test_games_ui.lua` element menu test on orbs + new layout/pose test; `survivor/src/web/play.ts` orbs + `placeOrbs`; orb CSS in `tools/survivor_skills_page.html`
- Result: first run failed "lands on its place" (the sway had a phase offset at landing); sway now starts from rest
- Evidence: `luajit tests/run.lua` -> 801 passed, 0 failed; `npm run build` ok; page check "survivor-skills.html OK: 39 abilities, 6 elements, 2 split paths, 11700 preview frames; ..."
- Next: Chrome, deploy, emulator

## 2026-12-20 14:20 | VERIFY | T5-T6 Chrome and emulator
- Did: Chrome (scratch copy on localhost, Play tab played to level 5); deployed; wow-ui-sim with evidence/sim-element-orbs.lua
- Result: web: 3 orbs, mid-vortex shot shows them spinning out of the centre, landed row E F A, hover on Earth lifts it and shows "Earth" + its modifier, click opens "Earth: choose an ability". Emulator: 0 Lua errors; orbs shown, cards hidden, orb 1 spirals (x 101 -> 216 -> 79) and grows 16 -> 40 px, lands, swings; hover shows only that orb's name
- Evidence: deploy "GuildGames-Dev: 124 files, 1 written, 0 removed"; evidence/sim-element-orbs.txt
- Next: T7 artifact, then the user looks at it in game (`/reload`)

## 2026-12-20 14:21 | DOC | T7 artifact updated
- Did: `publish_files` docs/survivor-skills.html onto the Survivor skills artifact
- Result: version 1797772882-1fde (over 1797771375-1972)
- Evidence: publish result
- Next: user checks the element orbs in game (`/reload`, play to the element menu at level 5) and on the artifact Play tab; tune timings on feedback; commit when asked

## 2026-12-20 14:33 | DONE | in-game confirmed, released
- Did: user played to the element menu in game: "the game works ingame the animation plays"; asked to commit, push and release
- Result: R7-R9 IN-GAME (user report); remaining READ-ONLY rows (reduced motion, keyboard focus) accepted with the release request; status done
- Evidence: verify.md
- Next: ships in GuildGames 1.17.0 (release skill); tune orb timings only on new feedback
