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
