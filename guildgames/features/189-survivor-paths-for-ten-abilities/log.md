# 189 Survivor paths for ten abilities: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-20 16:25 | PLAN | Feature created
- Did: scaffolded `features/189-survivor-paths-for-ten-abilities/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-20 16:25 | PLAN | Spec: ten abilities, one task each
- Did: filled spec.md: goal, R1-R6, a four-step loop per ability (design dialog, rules + tests, browser, user QA),
  a proposal table of two sidegrade paths for each ability (volley, bolt, cleave, nova, lightning, fireball, axe,
  thorns, barrier, revenge), T1-T12, RF1-RF5 and the checklist.
- Result: planned. No code yet; it depends on 188 passing the browser QA.
- Evidence: spec.md
- Next: after the user confirms 188 in the browser, start the T1 design dialog (or whichever ability the user picks).

## 2026-12-20 16:33 | PLAN | Ten abilities designed, waiting for the design dialog
- Did: spec.md "Designs" holds full mechanics, numbers, parity, cues and tests for both paths of Volley, Fire bolt, Cleave, Frost nova, Chain lightning, Fireball, Throwing axe, Thorns, Barrier, Revenge.
- Result: designs ready to confirm one by one with the user (spec step 1).
- Evidence: features/189-survivor-paths-for-ten-abilities/spec.md
- Next: user confirms 188 in the browser and picks the first ability; start its design dialog.

## 2026-12-20 18:59 | DECISION | Skill first, then the dialogs
- Did: user chose to write the new-path skill before the first dialog; wrote .claude/skills/guildgames-survivor-new-path/SKILL.md (dialog, build steps, golden rule, browser check, WoW batch). The skills-page skill now points to it.
- Result: the dialogs follow the skill. The public page is not republished (user: "Not yet").
- Evidence: user answers in chat.
- Next: design dialog for T1 Volley (the skill's dry run, no code).

## 2026-12-20 19:07 | DECISION | T1 design dialog: Volley out, Arrows confirmed
- Did: ran the first dialog by the new skill (dry run, no code). Proposed Volley - Splinter / Focus.
- Result: user: paths only change one skill directly; general upgrades (volley, pierce, ...) stay general. Volley leaves the ten, Arrows replaces it. Arrows - Splinter and Arrows - Longshot confirmed as written (shards carry the element; Longshot's brief stop kept). spec.md T1, design rows, Decisions and RF1 updated; the skill states the skills-only rule.
- Evidence: user answers in chat.
- Next: T2 Fire bolt dialog (Ricochet / Overcharge), then T3..T10 in order.

## 2026-12-20 19:12 | DECISION | Dialogs T2-T3 confirmed, then on hold
- Did: T2 Fire bolt (Ricochet 65% + one bounce 70 px; Overcharge cooldown x1.2, every 4th volley a 2.5x big bolt with a 24 px explosion) and T3 Cleave (Whirlwind two 55% hits; Shockwave 70%, push 20, push-only ring 1.6x) confirmed by the user and written into spec.md.
- Result: user: "stop designing new split path abilities we will concentrate on finishing the feature". 189 is on hold with T1-T3 confirmed and T4-T10 as proposals.
- Evidence: user answers in chat.
- Next: when 188 is done and the user resumes 189: T4 Frost nova dialog, or start building T1 Arrows.

## 2026-12-20 19:34 | DECISION | designs stay on hold
- Did: asked about T4 Frost nova after the goal was set again; user answered "no new abilities".
- Result: no design dialogs; T4-T10 stay proposals.
- Evidence: user answer in chat.
- Next: resume only when the user asks.

## 2026-12-20 19:46 | DECISION | T6 Fireball design confirmed
- Did: design dialog for Fireball (user asked for it, outside the hold). Napalm accepted as written; the user proposed Flamesnake for path B, I gave it numbers and they accepted them. spec.md design table, T6 line and Decisions updated.
- Result: T6 is a confirmed design (Napalm / Flamesnake); Meteor dropped.
- Evidence: user answers in chat.
- Next: build T6 in the TS rules (new-path skill step 2), browser check, stop for the user's browser QA.

## 2026-12-20 20:03 | BUILD | T6 Fireball - Napalm / Flamesnake (browser)
- Did: survivor/src/rules/data.ts (fireball paths, NAPALM_*, FLAMESNAKE_*, GROUND_TICK), types.ts (Zone, run.zones, Projectile.snake, Enemy.groundAt), rules.ts (WeaponStats splash/cooldown, launch of a snake, moveSnake, addZone with caps, burnGround once per monster per tick, napalm patch on the explosion, ground goes out on undying); UI/SurvivorArena.lua PATH_TEXT; Locales/deDE.lua; tools/survivor_skills_page.lua PATH_SUMMARY; survivor/src/web/play.ts draws burning ground (flickering discs, ember trail); tests/test_survivor_paths.lua +5 tests.
- Result: sidegrade at fireball level 3 over 20 s (plain / napalm / flamesnake): standing pack 1619 / 2714 / 1632, line 845 / 802 / 1597.
- Golden: only "second" moved, first at sample 38 (tower level 9: its bot now takes a fireball path instead of a skipped menu); every line before is unchanged. Re-recorded.
- Evidence: luajit tests/run.lua -> "814 passed, 0 failed"; npm test -> "the web build stays within tolerance of the addon build"; page check "OK: 35 abilities, 6 elements, 3 split paths, ...".
- Browser (local copy): seed 7 bot second shows "Fireball - Flamesnake" in the tower list with wavy ember trails to the edge; own picks: "Fireball: choose its path" with both cards (texts and numbers), Napalm taken, orange ground glows under the monsters, list reads "Fireball - Napalm".
- Next: the user's browser QA of the Fireball paths; the public page is not republished (needs the user's yes). WoW arena cue for burning ground comes with T11.

## 2026-12-20 20:40 | BUILD | T6 Fireball paths: richer fire look in the Play tab
- Did: survivor/src/web/play.ts only (drawing, never read by the rules): ember particles (spark, cap 500), flame tongues (flame); napalm = scorched ground, glow, flame tongues round the rim and inside, a burst of embers when a patch lights, rising embers; flamesnake = a tapered solid body through the head's last places (dark red tail to yellow head), small glowing head, sparks shed backwards; trail pieces = one flame each that shrinks as it burns out. Asked for by the user ("the animation should be a little more in depth").
- Result: rules, goldens and tests untouched.
- Evidence: npm test -> "the web build stays within tolerance of the addon build"; page check OK; browser (local copy): seed 7 bot second Flamesnake mid-flight, own run Napalm patch with flame ring; no console errors.
- Next: the user's browser QA of the new fire look; public page republish only with the user's yes.

## 2026-12-20 20:47 | BUILD | Skipped path menu as a notice; public page republished
- Did: survivor/src/web/play.ts: a path menu with no ability left now opens as "Choose a path" with a red X drawn in two strokes and "No abilities with a path left", closes by itself after 1.8 s; while you pick, the run waits for it (bots go on). The canvas X over the tower is gone. tools/survivor_skills_page.html: .pskip styles (reduced motion: no animation). Asked for by the user.
- Result: rules, goldens and tests untouched.
- Evidence: npm test -> "the web build stays within tolerance of the addon build"; page check OK; browser seed 20 (own picks, no fireball/vitality/undying): notice at 1:12, clock still 1:12 after 0.9 s at x16, then the run went on by itself; log line "Path menu skipped: no ability with a path left". Public skills page republished with the user's yes: version 1797796062-262d (Fireball paths, fire look, skip notice).
- Next: the user's browser QA on the public page; WoW: the same skip notice and the fire cues come with the WoW batch (T11).

## 2026-12-20 21:02 | BUILD | Path menu entrance and transition (browser)
- Did: `survivor/src/web/play.ts` `stagePathMenu`: step 1 draws a fork glyph and the title slides in, then the ability cards deal in one after another (0.3 s, then every 0.16 s); a pick remembers the card's place, and in step 2 a node in the ability's colour flies from it to the top of a fork, the fork branches draw to each path card (measured a frame later, so the #game picture cards line up), then the path cards deal in one after another (from 0.8 s) and Back fades in last. `tools/survivor_skills_page.html`: `.pmenu`, `.pglyph`, `.pstem`, `.pfork` styles, keyframes `pdeal`, `prise`, `pfly`; reduced motion shows everything at once. Titles unchanged (same as WoW).
- Result: local copy, seed 20 own picks: node from 168 px below to the fork in 0.5 s, fork drawn by 0.8 s, path cards visible one after the other at 0.9 and 1.05 s; Back replays step 1; #game fork ends at the two picture card centres (584/692 px). No console errors.
- Evidence: `npm test` "the web build stays within tolerance of the addon build"; page check OK (35 abilities, 6 elements, 3 split paths); `luajit tests/run.lua` 814 passed, 0 failed; screenshots claude-chrome-screenshots-CvHRDe/screenshot-1797796759222-9.png (desktop), screenshot-1797796798018-10.jpg (#game).
- Next: the user's browser QA of the path menu animation; the public skills page is NOT republished (needs a yes); WoW gets the same staging in the WoW batch (T11).

## 2026-12-20 21:16 | BUILD | Skills page: path trees with their own links
- Did: tools/survivor_skills_page.lua gets PATH_LINKS (per path: drops, adds, boosts, read off rules.ts by hand) with asserts (an entry for every path, drops must boost the plain ability, phoenix burst grows with might and max health, colossus damage grows with max health, napalm keeps might, volley adds a flamesnake); tools/survivor_skills_page.html: pathTree (ability on top, fork drawn down, path cards dealt in one after another) at the bottom of the Relations panel and in Paths & elements (old left-right fork removed); check counts one card per path and each drop note; skills guildgames-survivor-skills-page ("Path trees", artifact is public) and guildgames-survivor-new-path (Page links step) updated
- Result: Fireball - Flamesnake shows Penetration struck through ("not a projectile any more"), reach and volley as new links; Napalm keeps every Fireball upgrade; Colossus lists what it boosts; Phoenix gains might, reach and vitality
- Evidence: node tools/survivor_skills_page_check.js "OK: 35 abilities, 6 elements, 3 split paths, ..."; luajit tests/run.lua "814 passed, 0 failed"; browser on the local copy, Relations (Fireball) and Paths & elements, no overlap
- Next: the user's browser QA; public page NOT republished (needs a yes); WoW staging in T11

## 2026-12-20 21:23 | BUILD | Live sheet: split path trees
- Did: tools/survivor_skills_page.html: "Who affects what, live" gets a "Split paths" subsection under the relation map, one icon-only tree per ability with paths (pathTreeSimple: ↑ boosted by, ✕ no longer, → boosts; names and notes in tooltips); liveState lights an owned ability's tree, the taken path glows and the other dims; liveState's third parameter renamed (it hid the edge path list, so the live map's moving dots had no path)
- Result: seed 21 in #play, Fireball - Flamesnake taken: fireball tree on, flamesnake taken, napalm dimmed; vitality and undying trees stay dim
- Evidence: node tools/survivor_skills_page_check.js OK (same line as before); screenshot-1797798175435-14.jpg
- Next: the user's browser QA; public page NOT republished (needs a yes); WoW staging in T11

## 2026-12-20 21:26 | DEVIATION | Live map: path bubbles under their ability (replaces the "Split paths" subsection)
- Did: tools/survivor_skills_page.html: map layout is a function (layout(withPaths)); the live map uses its own layout with a row under every ability with paths, path bubbles (r 16) joined to their ability by fork lines; path-only links from PATH_LINKS become lines (adds to the path bubble, boosts from it); a dropped upgrade's line to the ability goes dark once that path is taken; strikes of a taken path flash its bubble; the bottom "Split paths" subsection and pathTreeSimple are removed
- Result: seed 21, Fireball - Flamesnake taken: flamesnake bubble and its fork lit, napalm dimmed; before the pick both path bubbles half lit; Vitality and Undying path bubbles inside the Life box, no overlap
- Evidence: node tools/survivor_skills_page_check.js OK (same line as before); screenshot-1797798382769-15.jpg, screenshot-1797798389383-16.jpg
- Next: the user's browser QA; public page NOT republished (needs a yes); WoW staging in T11

## 2026-12-20 21:42 | BUILD | WoW arena: Fireball path cues, skip notice, path menu deal-in; deployed
- Did: UI/SurvivorArena.lua: drawZones (napalm patch = flickering glow + turning flame, trail = small flames that shrink as they burn out, sparks when ground lights), drawSnake (bright head + tapering tail through its last places); skipNotice replaces the bare X ("Choose a path", the X drawing itself, "No abilities with a path left", the run holds SKIP_SECONDS 1.8 then goes on); dealIn (path tiles rise out of the tower one after another, path cards fly out of the picked tile) and drawFork (golden lines from the tile to each card, then fade); Locales/deDE.lua: the notice line; tests/test_games_ui.lua: notice + hold + resume asserts, new test "survivor fireball paths: napalm ground and the flamesnake are drawn, then go out"; verify.md in-game checklist G1-G8
- Result: offline green; deployed (4 files written), `/reload` is enough (no TOC change)
- Evidence: `luajit tests/run.lua` -> 815 passed, 0 failed; `python tools/pipeline/deploy.py guildgames` -> GuildGames-Dev: 124 files, 4 written, 0 removed
- Next: the user's in-game run of verify.md G1-G8; T11 stays open for the other abilities' paths (only Fireball, Vitality and Undying have paths so far)
