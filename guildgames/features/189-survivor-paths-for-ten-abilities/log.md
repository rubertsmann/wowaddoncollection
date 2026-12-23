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

## 2026-12-21 10:13 | BUILD | T13 Shadow bolt paths Imps / Void
- Did: survivor/src/rules/data.ts (shadow paths, IMP_ and VOID_ constants), types.ts (Imp, run.imps, run.voidKills, field damage/core/tickIn), rules.ts (WeaponStats: Imps pierce 0, Void cooldown x1.25 and pierce -1; shadowKill, moveImps, voidCores; imps and holes end on undying and run end; the hole opens through Motion.Open(run, "void", ...)); view/relations.ts (path links and cues); web/play.ts (imp mote with trail and purple burst; black hole: dark core with purple rim, particles spiralling inward over the pull area, collapse ring; fill arc inside the tower toward the next hole); UI/SurvivorArena.lua (drawShadow: imp motes, black hole disk + rim + two inward spirals, 10 count pips inside the tower; imp blast purple; collapse ring); path texts in SurvivorArena.lua, deDE.lua, tools/survivor_skills_page.lua; tests in test_survivor_paths.lua, test_survivor_relations.lua, test_games_ui.lua; goldens and menu fixtures re-recorded; tools/survivor_skills_page_check.js stub style gained setProperty (the menu walk now reaches a path menu)
- Result: offline green, parity green, page regenerated and checked; Play tab checked in the browser (black hole, spiral, tower count, imp mote)
- Evidence: `luajit tests/run.lua` -> 849 passed, 0 failed; `npm test` -> "the web build stays within tolerance of the addon build", "the web build shows the same menus as the addon build (100 walks)"; `node tools/survivor_skills_page_check.js` -> survivor-skills.html OK: 35 abilities, 6 elements, 4 split paths; sidegrade over 20 s at level 3 (plain/imps/void): swarm 580/420/766, line 1092/286/702, pack 824/1418/516
- Next: user QA in the browser and in game (verify.md D1-D7); then T8 Thorns (Venom / Bramble)

## 2026-12-21 10:13 | DEVIATION | Void kill count capped
- Did: kills while a hole is open still count, but the count stops at 10, so a second hole never queues behind the first; spec Decisions updated
- Result: one hole at a time and never two in a row from banked kills
- Evidence: test "void: the 10th kill opens one hole ..." (voidKills = 1 after a second kill in the same volley)
- Next: as above

## 2026-12-21 10:13 | NOTE | deployed
- Did: `python tools/pipeline/deploy.py guildgames` (the watcher had stopped copying at 09:50 while fixtures were being re-recorded; this run found the copy current)
- Result: prebuild ok: npm test (survivor); GuildGames-Dev: 125 files, 0 written, 0 removed; /reload is enough (no TOC change)
- Evidence: deploy output above
- Next: user QA (verify.md D1-D7)

## 2026-12-21 10:23 | VERIFY | T13 Shadow bolt paths in game
- Did: user ran the in-game checklist D1-D7 (Imps motes, Void pips, black hole pull and collapse, no overlap).
- Result: user: "works as expected". verify.md D1-D7 ticked.
- Evidence: user message in chat, 2026-12-21.
- Next: T8 Thorns: Venom / Bramble (design confirmed 2026-12-20).

## 2026-12-21 10:42 | BUILD | T8 Thorns paths Venom / Bramble, with the WoW cue; deployed
- Did: survivor/src/rules/data.ts (venom and bramble upgrades removed, thorns `paths: ["venom", "bramble"]`, VENOM_THORNS 0.4, VENOM_POISON 3, VENOM_JUMP 40, BRAMBLE_THORNS 0.6); types.ts; rules.ts (DefenseStats by path level; only thorns contact poisons, refreshed never added; poisonJump on a poisoned kill, once, `jumped` flag; the bramble root through Motion.Apply("bramble", ...)); view/icons.ts, view/relations.ts (Thorn upgrade family is siphon only, PATH_LINKS venom: might, siphon; bramble: reach; Life family reordered so the map stays under 560 px); bots (both lists); web/play.ts (vine ring with thorns, vines on rooted monsters, green drop for the jump); UI/SurvivorArena.lua (PATH_TEXT, thorns ring coloured by path, vines pool on rooted monsters, poisonjump zap + green puff); deDE.lua; tools/survivor_skills_page.lua; tests in test_survivor_paths.lua (4 new), test_games_ui.lua (1 new), and the tests that used the removed upgrades
- Result: offline green, parity green, page regenerated and checked; goldens and menu fixtures re-recorded (intended: two fewer upgrades in the level-up pool moves every run from its first level-up); Play tab checked in the browser: Bramble vine ring and vines on rooted monsters seen, Venom 42 poison jumps in 20 s
- Evidence: `luajit tests/run.lua` -> 853 passed, 0 failed; `npm test` -> "the web build stays within tolerance of the addon build", "the web build shows the same menus as the addon build (100 walks)"; `node tools/survivor_skills_page_check.js` -> OK: 33 abilities, 6 elements, 5 split paths; sidegrade over 30 s at thorns 5, 36 walkers (plain/venom/bramble): 150 hp dealt 5400 each, taken 652/651/508; 400 hp dealt 14354/14354/13520, taken 1726/1726/2131; deploy -> GuildGames-Dev: 125 files, 0 written (the watcher had copied it), /reload is enough
- Next: user QA in game (verify.md V1-V6); then T9 Barrier (Bulwark / Retribution); watch the map height (560 px) when barrier and revenge paths add links

## 2026-12-21 10:45 | VERIFY | T8 Thorns paths in game
- Did: user ran the in-game checklist V1-V6 (Venom ring, poison and leap; Bramble ring, vines; no overlap).
- Result: user: "looks good". verify.md V1-V6 ticked.
- Evidence: user message in chat, 2026-12-21.
- Next: T9 Barrier: Bulwark / Retribution (design confirmed 2026-12-20).

## 2026-12-21 11:07 | BUILD | T9 Barrier paths Bulwark / Retribution, with the WoW cue; deployed
- Did: survivor/src/rules/data.ts (bulwark and retribution upgrades removed, barrier `paths: ["bulwark", "retribution"]`, BULWARK_SHIELD 10, BULWARK_PAUSE 1.5, BULWARK_REFILL 40, RETRIBUTION_REFLECT 0.25, RETRIBUTION_PAUSE 4.5, RETRIBUTION_SPARK 0.25); types.ts; rules.ts (fillShield on the path pick and the barrier pick; DefenseStats by path; whole-hit block once per fill, `shieldfull`/`shieldblock` events; reflect of the absorbed damage by share with throttled `shieldspark`; 4.5 s wait after a break, kept through continuous contact; the break blast is the whole shield); view/icons.ts, view/relations.ts (Barrier upgrades family gone; colossus boosts barrier; PATH_LINKS retribution: might, reach; "Shield" and "Strike back" merged into "Shield and strike back" so the WoW map stays under 560 px); bots (both lists); web/play.ts (gold sparks, blue pulse, white ring, gold blast); UI/SurvivorArena.lua (PATH_TEXT, HOLY colour, spark zap, full and block rings, gold blast); deDE.lua; tools/survivor_skills_page.lua; tests in test_survivor_paths.lua (4 new), test_games_ui.lua (1 new), and the tests that used the removed upgrades
- Result: offline green, parity green, page regenerated and checked; goldens and menu fixtures re-recorded (intended: two fewer upgrades in the level-up pool move every run from its first level-up). Play tab: the scripted runs did not reach a path menu with Barrier owned in 19 seeds, so the web cues are NOT seen in the browser; no console errors.
- Evidence: `luajit tests/run.lua` -> 857 passed, 0 failed; `npm test` -> "the web build stays within tolerance of the addon build", "the web build shows the same menus as the addon build (100 walks)"; `node tools/survivor_skills_page_check.js` -> OK: 31 abilities, 6 elements, 6 split paths; bouts at barrier 5 over 60 s, taken plain/bulwark/retribution (retribution sent back): steady 287/0/287 (244), paced 824/150/824 (319), heavy 2058/2128/2268 (2472), burst 1064/1000/1334 (791), swarm 1427/1452/1427 (469), lone 300/400/300 (375); bot runs over 40 seeds: no survival change (barrier rarely owned at the path menu); deploy -> GuildGames-Dev: 125 files, 0 written (the watcher had copied it), /reload is enough
- Note: monster damage is continuous (per step), so the "whole hit" Bulwark blocks is one step of contact (about 1/30 s of damage), not a big hit.
- Next: user QA in the browser and in game (verify.md B1-B6); then T10 Revenge (Wrath / Retaliate)

## 2026-12-21 15:33 | NOTE | checkpoint commit before the break
- Did: committed the 193 plan, the 189 plan updates and the unfinished Starfall paths (prickly, highlight) as they are; tagged guildgames/plan-193 and pushed
- Result: offline suite 859 passed, 5 failed (golden runs, recorded menus, 3 Starfall path tests); all from the unfinished Starfall work
- Evidence: luajit tests/run.lua
- Next: when the user says build: finish or revert Starfall, then 193 T1-T9 (stop after T9), then the 189 paths on top

## 2026-12-21 15:39 | BUILD | T14 Starfall finished
- Did: tests/test_survivor_paths.lua: two expectations count the one step a star/burn ticks in its own step; the Highlight sidegrade build widened (bolt, knives, arrows, lightning 3); goldens and menu fixtures re-recorded (tools/survivor_golden.lua, tools/survivor_menus.lua)
- Result: survivor_paths 33 passed, 0 failed; golden diff only from tower level 9 on (path menu now offers Starfall) in two runs
- Evidence: GG_TEST=survivor_paths luajit tests/run.lua -> 33 passed, 0 failed; build 4716 / 4810 / 4056 (plain / prickly / highlight)
- Next: full suite, npm test, skills page check deferred to the end (user: skip testing until the end); 193 T1

## 2026-12-21 18:57 | BUILD | all planned paths
- Did: Volcano/Ring, Infinite/Knockout, Zero/Iced, Blast/Beam, Rapid/Needle, Tesla/Surge, Glacier/Bite, Banish/Scorch, Big/Wind, Dog/Bouncy, Wrath/Retaliate on the 193 blocks; PATH_TEXT, deDE, PATH_SUMMARY, PATH_LINKS, web and WoW cues
- Result: every attack has two paths
- Evidence: npm run build -> wrote Core/Minigames/Survivor.lua
- Next: balance and tests

## 2026-12-21 18:57 | DEVIATION | balance numbers
- Did: knockout guard 2 s, push 40; infinite share 1.6, push 10; iced friction 9, guard 2 s; big stun 0.25 s, guard 8 s, share 1.2; wind spin 2.5, guard 2 s; steadiness from 900 s over 240 s (193 log); crowd-control bot widened to every holding path (tests/survivor_bots.lua CROWD_CONTROL); the crowd-control test counts any holding path; relations overlay bound raised to 700 px (the UI is at least 768 px; scaling down made nodes too small); Infinite text corrected to 160% (was 80%, INFINITE_SHARE is 1.6)
- Result: weapon-first holds and frenzy/cap holds no longer last forever; texts match the constants
- Evidence: test_survivor_motion crowd-control: 11 of 20 runs took a holding path, longest 149 s
- Next: goldens

## 2026-12-21 18:57 | TEST | goldens, menus, full suite
- Did: goldens and menu fixtures re-recorded (first difference at sample 39, tower level 9: the plain game did not move); general path tests (every attack path at every level; undying clears); the path test compares the end state (damage, places, weighted timers, events), since Iced and Rapid deal the same damage as plain against monsters that never die
- Result: green
- Evidence: luajit tests/run.lua -> 880 passed, 0 failed; survivor_paths 35 passed; npm test within tolerance, same menus (100 walks); skills page OK, 18 split paths, 27 menus
- Next: browser check, deploy

## 2026-12-21 18:57 | VERIFY | Play tab in Chrome
- Did: local copy of docs/survivor-skills.html; weapon-first bot reached level 9 and took Frost nova - Zero
- Result: tower list and log read "Frost nova - Zero", the zero disc is drawn, no console errors (READ-ONLY: seen by Claude, not the user)
- Evidence: verify.md R-play
- Next: deploy, in-game checklist P1-P10

## 2026-12-21 18:57 | DOC | doc.md, README, CHANGELOG
- Did: doc.md written; README paths paragraph and steadiness line; CHANGELOG "Unreleased"; verify.md P1-P10
- Result: T12 done; public skills page artifact not republished (needs the user's yes)
- Evidence: files
- Next: user in game with verify.md P1-P10

## 2026-12-21 18:57 | BUILD | T11 deployed
- Did: python tools/pipeline/deploy.py guildgames (from the repo root)
- Result: deployed; no TOC change, /reload is enough
- Evidence: "prebuild ok: npm test (survivor)"; "GuildGames-Dev: 125 files, 4 written, 0 removed"
- Next: user runs verify.md P1-P10 in game (and the open G1-G8, B1-B6)

## 2026-12-23 23:45 | BUILD | paths 10% stronger, displacement stronger, Ring faster
- Did: user request after playing. `PATH_DAMAGE` 1.1 on every path's damage (colossus 0.11, highlight mark 0.088); pushes, pulls, drags and throws up about 30% (`FORCES`: cleave 13, quake 8, phoenix 52, knockout 52, dog 52, infinite 13, slip 20, shockwave 26, void 80 px/s, wind 52 px/s and throw 65, drag friction 5.2); Fire bolt - Ring filled on the pick, `RING_COOLDOWN` 0.5; path texts EN/DE, page summaries
- Result: the best build then lasted 979-1079 s (limit 16 min), so `STEADY_FROM` went from 900 to 720 s: 809-915 s over seeds 1-5
- Evidence: 1 new test for the bonus, 1 for the ring; goldens and menus re-recorded (plain cleave and quake pushes changed, so the plain game moved on purpose); 83 test files, one process each: 881 passed, 0 failed; npm test within tolerance, same menus
- Next: user in game, verify.md P1-P10

## 2026-12-23 23:45 | DEVIATION | cap test without knockback
- Did: `test_survivor_cap.lua` sets the dog's push to 0 for its "no slow, no knockback" build: that build takes the axe's dog path, which pushes
- Result: 408-426 s over seeds 1-3 without the push (limit 480 s); with it 549-615 s, before today's change 472-547 s
- Evidence: seeded runs of the same build
- Next: none

## 2026-12-24 00:10 | NOTE | released in GuildGames 1.22.0
- Did: release on the user's request; status verifying
- Result: in-game checks still open
- Evidence: tag guildgames/v1.22.0
- Next: user runs 189 verify.md P1-P10 in game
