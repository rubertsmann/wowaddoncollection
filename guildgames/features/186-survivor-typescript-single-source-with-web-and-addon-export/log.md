# 186 Survivor TypeScript single source with web and addon export: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-20 09:59 | PLAN | Feature created
- Did: scaffolded `features/186-survivor-typescript-single-source-with-web-and-addon-export/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-20 10:05 | PLAN | Migration plan written
- Did: filled spec.md (R1-R10, RF1-RF6, T1-T22, decisions D1-D11 from the user's 10 answers); verify.md rows created
- Result: plan ready for review; no code touched
- Evidence: spec.md
- Next: user reviews the plan and answers how to group the open work into the baseline commit (T1); then T1, T2 spike

## 2026-12-20 10:09 | DECISION | Baseline is the 1.16.0 release
- Did: the Survivor session committed and released the open work (features 181-185) as GuildGames 1.16.0
- Result: T1 baseline = 9e598cc (tag guildgames/v1.16.0, on origin/master); the open question about grouping is gone
- Evidence: `git log --oneline -1 9e598cc` -> "release(guildgames): 1.16.0 (...)"
- Next: on the user's go: tag guildgames-survivor-pre-ts on 9e598cc, branch survivor-ts, commit the plan there, then T2 spike

## 2026-12-20 10:25 | BUILD | T1 baseline tag and branch
- Did: local tag guildgames-survivor-pre-ts on 9e598cc; branch survivor-ts from it; status in-progress
- Result: rollback point set; master untouched
- Evidence: `luajit tests/run.lua` -> "797 passed, 0 failed"
- Next: T2 TSTL spike in guildgames/survivor/

## 2026-12-20 10:47 | DECISION | T2 toolchain settled (TSTL 1.37.5, TypeScript 6.0.2, lua-types 5.1, esbuild 0.28.2)
- Did: spike in survivor/spike (deleted after this step): luaBundle with luaLibImport "require-minimal" (only the used
  helpers, ~200 lines instead of ~3000), moduleResolution "bundler" (TS 6 rejects "node"), noHeader
- Result: one bundled file; the header line `local addonName, addon = ...` before it gives every module `addon` as an
  upvalue. Arrays index 1-based in Lua, `%` stays raw Lua `%` (mathx.mod where an operand can be negative), `??` ->
  `or`, sort comparators get a nil self from __TS__ArraySort (works)
- Evidence: spike/out.lua loaded in luajit with a fake addon table
- Next: port the rules

## 2026-12-20 10:47 | DEVIATION | function types need an explicit `this: void`
- Did: TSTL ignored both noImplicitSelf and `/** @noSelfInFile */` for the function-typed members of the module
  interface (cause not confirmed; likely the JSDoc parsing of TS 6); every Survivor.X became `Survivor:X(...)`.
  Every function member in src/rules/types.ts now declares `this: void`
- Result: generated calls are dot calls; the only `____` self left is the sort comparator (lualib passes nil)
- Evidence: `grep "Survivor:" Core/Minigames/Survivor.lua` -> none
- Next: -

## 2026-12-20 10:47 | DEVIATION | betting stays hand-written Lua in Core/Minigames/SurvivorBetting.lua
- Did: WinNet, percentOfOldFactor, Percent, Net, Begin, Settle, ResolvePending moved verbatim from Survivor.lua into
  Core/Minigames/SurvivorBetting.lua (both TOCs right after Survivor.lua, tests/run.lua PURE_FILES, the survivor_*
  tools). The one Store call inside the step (raising the pending mark on a new percent) became the hook
  Survivor.OnPercent(run, pct), set by SurvivorBetting.lua. The spec said the betting moves "unchanged": it did, the hook
  is the only new line. Web has no betting (decision of the planning round), so no TS port of it is needed
- Result: the rules are host-free TypeScript; the addon's betting code is untouched
- Evidence: tests below
- Next: -

## 2026-12-20 10:47 | BUILD | T5-T9 rules ported, generated Survivor.lua swapped in
- Did: survivor/src/rules/{types,mathx,data,rules}.ts (line-for-line port, Lua expression order kept, public functions
  called through the Survivor table), src/host/lua-entry.ts, tsconfig.json, scripts/build.mjs (TSTL, header with
  checksums, global `require` read removed: the game has none), Core/Minigames/Survivor.lua now GENERATED
- Result: the golden bot runs (5 bots x 8 seeds x 600 s) replay exactly through the generated Lua; tools/survivor_sim.lua
  prints byte-identical output to the tag (4 runs per build, seed 1: diff empty)
- Evidence: `luajit tests/run.lua` -> "798 passed, 0 failed"; `diff sim_tag.txt sim_ts.txt` -> identical
- Next: T10 freshness test

## 2026-12-20 10:47 | BUILD | T10 generated-file checks
- Did: header line 2 carries `checksum <FNV-1a of the body> source <FNV-1a of src/rules/*.ts + host/lua-entry.ts>`;
  tests/test_survivor_generated.lua recomputes both in Lua; `node scripts/build.mjs --check` compares the committed file
  with a fresh build. Comment audit: the generated file passes it as is (TSTL keeps the source comments, which follow
  the comment policy), so it is neither skipped nor stripped
- Result: a hand edit of the Lua and a source edit without a rebuild both fail (checked by hand: appended a line to
  mathx.ts -> "src changed since the Lua was built"; changed STEP in the Lua -> "edited by hand"; both restored)
- Evidence: `luajit tests/run.lua` -> "800 passed, 0 failed"
- Next: T11

## 2026-12-20 10:47 | TEST | T11 run time and memory, tag vs branch (luajit, 40 golden runs of 600 s)
- Did: scratch bench loading either the tag's Survivor.lua or the generated one
- Result: 3 rounds: 9.83 s (tag) vs 11.15 s (generated); 1 round: 3.16 s vs 2.99 s, so within noise (about +-13%).
  Memory after a full collect: loaded 385 KB vs 388 KB, after the runs 906 KB vs 857 KB
- Evidence: scratch bench output above
- Next: web bundle (T14) and the Play tab (T15-T18) first, so the browser check can start; T12 (view logic) after it

## 2026-12-20 10:50 | TEST | emulator: the generated rules run inside the game UI
- Did: evidence/sim-survivor-run.lua through `tools/wow-sim.ps1 -Addon guildgames -Mode shot -Lua ...`: opens the
  Survivor panel, SurvivorArena.Start() with the default stake, takes card 1 at every pick, drives
  SurvivorArena.Update(1/30) until the tower falls, then checks the run was settled
- Result: 0 Lua errors in GuildGames. Run: 61.0 s, level 7, 67 kills, 9 picks, finished lost, settled through
  SurvivorBetting.lua (Settle -> Games.RecordPlay), panel state cleared. First try hit "invalid play for survivor: net
  10000": the simulator's GetServerTime returns 1797760224.381034 (a fraction; the client's is whole seconds), which
  the record check refuses. Not a port problem: the scenario now floors the simulator clock
- Evidence: SIMRUN lines in %LOCALAPPDATA%/wow-ui-sim/last-guildgames-errors.json; evidence/sim-survivor-after-run.png
- Next: deploy for the in-game smoke (T13), then the web bundle (T14)

## 2026-12-20 10:50 | BUILD | T13 deployed for the in-game smoke
- Did: `python tools/pipeline/deploy.py guildgames`
- Result: GuildGames-Dev: 124 files, 3 written, 0 removed. New TOC line (SurvivorBetting.lua): a game restart is needed
- Evidence: deploy output above
- Next: user plays one free and one staked run in game (verify.md "In game"); meanwhile T14 web bundle

## 2026-12-20 10:56 | BUILD | T14 web bundle and JS-vs-Lua golden check
- Did: survivor/src/host/web-entry.ts (Survivor + Bots + Golden), src/web/bots.ts (Lua-exact LCG, the five bots),
  src/web/golden.ts (mirror of tests/survivor_golden_run.lua), scripts/golden.mjs (runs the bundle in node:vm against
  tests/fixtures/survivor_golden.lua); build.mjs lints a raw `%` in src/rules (two lines marked non-negative);
  `npm test` = freshness check + golden check
- Result: 0 samples out of tolerance, end times identical for all five bots; exact samples with the position
  fingerprint first 122/140, last 167/173, second 198/216, weapon-first 1217/1838, passive-first 102/102; without the
  fingerprint 2469/2469 exact; largest relative drift 9.1e-13 (last-bit float rounding, no count differs)
- Evidence: `npm test` -> "the web build stays within tolerance of the addon build"; `luajit tests/run.lua` -> 800 passed, 0 failed;
  lint probe in data.ts rejected, then removed
- Next: T15/T16 Play tab (web/play.ts) inlined into the skills page (T18), verified in Chrome

## 2026-12-20 11:06 | DEVIATION | T16/T17 layout
- Did: the bench (seed, speeds, pause/step, bots, log, per-minute table) is part of `survivor/src/web/play.ts` instead
  of a separate bench.ts; the live map lives in the skills-page script as a copy of the Relations svg fed by
  `Play.mount` hooks (`onState`, `onEvent`) instead of `web/livemap.ts` + `view/relations.ts`. Speeds are x1/x4/x16/x64.
- Result: spec.md T15-T18 rewritten to match.
- Evidence: spec.md Phase 4.
- Next: build and verify.

## 2026-12-20 11:06 | BUILD | T15-T18 Play tab
- Did: `survivor/src/web/play.ts` (arena canvas, card/element/target menus with Back, HUD, Bomb, Give up, end screen,
  bench, event log, per-minute rows); `src/host/web-entry.ts` exports `Play`; `tsconfig.web.json` + `scripts/build.mjs`
  typecheck the web code and stamp the source checksum into the bundle banner; `tools/survivor_skills_page.html` has
  the Play tab, its CSS and the live map; `tools/survivor_skills_page.lua` inlines the bundle and refuses one whose
  checksum differs from Survivor.lua; `tools/survivor_skills_page_check.js` plays a run per bot plus "you" (card 1 of
  every menu, element menus included).
- Result: page check OK; Survivor.lua unchanged by the web code (no diff after rebuild).
- Evidence: `node tools/survivor_skills_page_check.js` -> "play: first 14 s lv 1, last 58 s lv 7, second 56 s lv 6,
  weapon-first 114 s lv 12, passive-first 67 s lv 8, you 18 s lv 3"; `npm test` -> "the web build stays within
  tolerance of the addon build"; `luajit tests/run.lua` -> 800 passed, 0 failed
- Next: look at it in Chrome.

## 2026-12-20 11:06 | VERIFY | Play tab in Chrome
- Did: served docs/ locally, opened #play in Chrome: picked cards by click, x4/x16/x64, bot "weapon-first" switched in
  mid-menu, pause, Bomb, Give up, end screen, Same seed again twice, element menu -> Back -> Earth on Fireball, live map.
- Result: two bugs found and fixed: (1) switching to a bot while a menu was open left the stale menu on screen (the
  "nothing shown" marker equalled "no choices"; now null); (2) Back after an element pick left a duplicate "Element"
  log line (the element is now logged once its ability is chosen). After the fixes everything worked: Same seed again
  ends identically (11:12, level 68, 3347 kills, twice), Bomb goes to 0 and disables, the live map lit 17 nodes with
  10 moving dots and the element ring, no console errors.
- Evidence: Chrome console errors: none; screenshot of the run with Earth on Fireball (session only, not saved to the repo).
- Next: artifact updated (version 1797761186-c5de); commit; then T19 staleness guard in build.py/deploy.py.

## 2026-12-20 11:07 | TEST | emulator rerun on the current build + deploy
- Did: same scenario (evidence/sim-survivor-run.lua, `tools/wow-sim.ps1 -Addon guildgames -Mode shot`) after the Play tab commit; `python tools/pipeline/deploy.py guildgames`
- Result: 0 Lua errors in GuildGames; the run is identical to the 10:50 one (61.0 s, level 7, 67 kills, 9 picks, lost, settled, state cleared). Deploy: 1 file written (/reload is enough after the earlier restart)
- Evidence: SIMRUN lines in %LOCALAPPDATA%/wow-ui-sim/last-guildgames-errors.json; deploy "GuildGames-Dev: 124 files, 1 written, 0 removed"
- Next: user in-game smoke (T13); then T19 staleness guard in build.py/deploy.py, T20 skills, T21 docs, T22 merge after approval

## 2026-12-20 14:33 | DECISION | merge into master for 1.17.0
- Did: user ran Survivor in game up to the element menu (with the generated rules) and asked to commit, push and release; T13 smoke and T22 merge approval taken from that
- Result: `survivor-ts` merges into master and ships in GuildGames 1.17.0; the tag before the branch stays the rollback point
- Evidence: user message 2026-12-20; suite and emulator lines in earlier entries
- Next: open tasks stay on master: T12 view in TS, T19 staleness guard in build.py/deploy.py, T20 skill, T21 docs

## 2026-12-20 14:42 | BUILD | skills page #game: game-only mobile view
- Did: tools/survivor_skills_page.html: new route #game (nav link "Game only"). It shows only the arena, with a small time/level/health bar, and the live relation map as a card that slides up from a bottom header. Tapping the header or the backdrop, or pressing Escape, closes it. The run pauses while the card is open, unless it is already waiting for a pick. Picks are made by the player at x1 speed, each visit uses a fresh random seed, and the end screen offers only New run. Bench controls, the Tower/Per minute panel, the event log and the seed are hidden. On touch screens, element orb names always show (there is no hover). tools/survivor_skills_page_check.js: the stub DOM has a working classList; #game routes to play and toggles game mode on and off.
- Result: in Chrome at 375 px wide: the arena fills the width, cards wrap two per row, the card slides up with the map, the clock holds while it is open, and the #play tab is unchanged. Artifact updated to 1797774137-4959.
- Evidence: node tools/survivor_skills_page_check.js -> "survivor-skills.html OK: 39 abilities, 6 elements, 2 split paths, ..."
- Next: the user checks https://claude.ai/artifact/S5gsFmuyUR4o4neShUAzx5#game on a phone; T12, T19-T21 stay open.

## 2026-12-20 14:51 | BUILD | #game cards as pictures, text on hover or hold
- Did: tools/survivor_skills_page.html: in #game every level-up and element-target card shows only the ability glyph (the page's SVG badge; Heal uses the heart) and level pips. On the element-target step the ring takes the element colour. The card text moves into one box under the cards. It shows on mouse hover or keyboard focus, and on touch after a 350 ms hold; the click that ends a hold does not pick. Element orbs use the same box. The long-press menu and text selection are off on the cards. The Play tab keeps its text cards.
- Result: Chrome, 375 px frame: hovering Fireball shows its text; a simulated touch hold on Ice lance showed its text without picking; a tap picked. Frost orb text and the Frost target cards (frost ring, "Hits slow the monster for 1 s.") show correctly.
- Evidence: node tools/survivor_skills_page_check.js -> "survivor-skills.html OK: ..."
- Next: the user holds cards on a real phone; T12, T19-T21 stay open.

## 2026-12-20 14:57 | BUILD | #game cards: name on top, no hint line
- Did: tools/survivor_skills_page.html: each #game card shows the ability name centred above its glyph. The name row is two lines high so the icons line up. A long single word gets a smaller font until it fits; it never breaks inside the word. The "Hover/Hold a card to read it" line is gone: the text box stays hidden until a card is hovered or held.
- Result: Chrome, 375 px frame: Regeneration, Overgrowth, Penetration and Retribution each fit whole (7.9-9.4 px). The icons line up in one row.
- Evidence: node tools/survivor_skills_page_check.js -> "survivor-skills.html OK: ..."
- Next: the user checks the cards on a phone.

## 2026-12-20 14:57 | BUILD | #game card text above the cards
- Did: tools/survivor_skills_page.html: the card text box now sits at the top of the pick menu, above the title and cards, so a finger holding a card does not cover it. Its space is kept while it is empty, so nothing moves when it appears.
- Result: Chrome, 375 px frame: hovering Cleave shows the box at 125-254 px and the cards start at 297 px.
- Evidence: node tools/survivor_skills_page_check.js -> "survivor-skills.html OK: ..."
- Next: the user checks the cards on a phone.

## 2026-12-26 17:18 | BUILD | T12 part: HUD numbers in TypeScript
- Did: new survivor/src/view/hud.ts (Clock, Hud: bars, clock, owned abilities by row, defenses). UI/SurvivorArena.lua drawHud and the web Play tab draw from it; the parity walk covers it, so its recorded hashes were re-recorded.
- Result: built, not deployed, not seen in game.
- Evidence: npm test in survivor/, tests/test_survivor_menus.lua, tests/test_games_ui.lua (last run in this session).
- Next: T12 rest (orb layout, hint and end texts), then T19 (check npm run build against R7), T20 skill, T21 docs.

## 2026-12-26 18:48 | BUILD | T12, T19, T20, T21 finished
- Did: view/orbs.ts (orb row and flight) and view/hud.ts; survivor/scripts/all.mjs (`npm run all`); skill guildgames-survivor-ts, other skills, README, coding-conventions, CHANGELOG, doc.md, verify rows.
- Result: npm test agrees on 100 menu walks; test_games_ui 33 passed, test_survivor_menus 8 passed, skills page check OK. The public page was not republished.
- Evidence: see verify.md
- Next: deploy, in-game smoke run (command list).
