# 188 Survivor path menu for every ability: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-20 15:40 | PLAN | Feature created
- Did: scaffolded `features/188-survivor-path-menu-for-every-ability/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-20 15:40 | PLAN | Spec written (plan only)
- Did: read the split-path code (`survivor/src/rules/data.ts` excludes pairs, `rules.ts` Unlocked/Offer/element menu), the
  Play tab (`survivor/src/web/play.ts`) and the arena (`UI/SurvivorArena.lua`); filled spec.md: R1-R12, T1-T12 in a browser
  phase (T1-T7) and a WoW phase (T8-T10), skill T11, docs T12, RF1-RF6, open questions D1-D5
- Result: plan ready; no code changed
- Evidence: spec.md
- Next: user answers D1-D5 (or accepts the proposals), then T1

## 2026-12-20 15:52 | DECISION | D1-D5 answered
- Did: recorded the user's answers in spec.md "Decisions" and rewrote R1, R4-R6, R8, Design, T3, T9, RF2, RF5 to match
  (sidegrade paths; element 5, path 8, then alternating every 3; level 1 allowed; no candidate -> X animation + skip;
  "Base - Path" name, base icon)
- Result: plan has no open questions
- Evidence: spec.md
- Next: T1 (confirm runs are never stored or sent), then T2

## 2026-12-20 16:15 | BUILD | T1 runs are never stored or sent
- Did: read `Core/Minigames/SurvivorBetting.lua` and the SavedVariables (`GuildGamesDB` / `GuildGamesDevDB`).
- Result: only `settings().survivorPending = { name, c = stake, t = now }` and `pct` are saved; the run lives in memory.
  No protocol or stored data change (READ-ONLY).
- Evidence: SurvivorBetting.lua read in full.
- Next: T2-T5 rules.

## 2026-12-20 16:15 | DEVIATION | menus every 4 levels, slow floor, path texts without level lines, new numbers
- Did: spec R1, R3 and Decisions updated: `PATH_TEXT` has name + description only (levels come from the base);
  `PROMPT_EVERY = 4` (element 5, 13, 21, 29 as before; path 9, 17, 25); new `SLOW_FLOOR = 0.4`; Heartwood retuned
  to 0 + 1.5 per tower level.
- Result: with every 3 levels one seeded bot run never ended; with every 4 two others never ended (stacked slows +
  earth pushes, possible before, found because the card pool changed). Floor + every 4: longest run 369 s (old 390 s).
- Evidence: evidence/run-lengths.md.
- Next: tests.

## 2026-12-20 16:15 | BUILD | T2-T6 rules, texts, tests, goldens
- Did: `survivor/src/rules/{types,data,rules}.ts` (Path, PATHS, PATH_BY_KEY, Item.paths, run.paths / pathDue /
  pathPrompt, PromptKind, PathLevel, PathAbilities, PathBack, openPrompt, Choose for pathAbility / path, resetHealth,
  the four effects via PathLevel, excludes removed); `UI/SurvivorArena.lua` `PATH_TEXT` (4 entries out of ITEM_TEXT);
  `Locales/deDE.lua` new path texts; tests: new `tests/test_survivor_paths.lua` (6 tests), `test_survivor_elements.lua`,
  `test_survivor.lua` (11 upgrades), `test_survivor_abilities.lua` (floor); goldens re-recorded once
  (`luajit tools/survivor_golden.lua`). Bots needed no change (index / priority rules pick path cards).
- Result: green.
- Evidence: `luajit tests/run.lua` -> "807 passed, 0 failed"; `npm test` -> "the web build stays within tolerance
  of the addon build".
- Next: T7 Play tab + skills page.

## 2026-12-20 16:23 | BUILD | T7 Play tab + skills page
- Did: `survivor/src/web/play.ts`: "Choose a path" ability tiles, "<Ability>: choose its path" cards ("Base - Path",
  path description, path level line), Back button + Backspace (`PathBack`), "Base - Path" name on level-up cards, tower
  list and log once a path is taken, red X effect + log line on `pathSkip`, "Paths" log group.
  `tools/survivor_skills_page.lua`: page data `paths` (PATH_TEXT + PATH_SUMMARY per level) and `pathLevels` from
  PROMPT_*; the 4 removed items dropped from families, synergies and SUMMARY. Template: forks from `item.paths` with
  both path texts, schedule line; check counts forks from `paths`. `#game` mounts the same Play module.
- Result: browser run (local copy, seed 68208): level 9 skipped with "Path menu skipped" (no pathable ability),
  level 17 "Choose a path" -> Undying -> "Undying: choose its path" (Phoenix / Eternal) -> Backspace back -> Phoenix;
  tower list "Undying - Phoenix"; level 19 card "Undying - Phoenix, Level 2 of 3" with the path description. One fix
  during the run: the card's level line showed the base numbers ("2.5 s safe"); it now shows the path's line.
- Evidence: `luajit tests/run.lua` -> "807 passed, 0 failed"; `npm test` -> "the web build stays within tolerance of
  the addon build"; `node tools/survivor_skills_page_check.js` -> "survivor-skills.html OK: 35 abilities, 6 elements,
  2 split paths, ...". Public artifact not republished (needs the user's OK).
- Next: user's browser QA of docs/survivor-skills.html (Play tab and #game); then T8 fixes, then the WoW phase T9-T10.

## 2026-12-20 16:33 | TEST | Browser self-check: skip X and #game phone view
- Did: Play tab run (seed 1, weapon-first bot): hooked the canvas stroke to confirm the skip X draws. #game run (seed 68208) to the level 17 path menu. Fixed the #game picture cards in tools/survivor_skills_page.html: a path card used the path key as an ability key and fell back to the "Heal" heart card; cards now show the changed ability's picture and the name "Ability - Path", also on later level-ups once a path is taken. Rebuilt docs/survivor-skills.html.
- Result: the X draws for about 1 s (105 frames, opacity 0.99 to 0) when "Path menu skipped" is logged. #game shows "Choose a path" with the Vitality tile, then "Vitality: choose its path" with "Vitality - Heartwood" / "Vitality - Colossus" plus Back; after the pick a level-up card reads "Vitality - Heartwood".
- Evidence: `luajit tests/run.lua` -> 807 passed, 0 failed; `npm test` -> the web build stays within tolerance of the addon build; survivor_skills_page_check.js -> OK, 2 split paths.
- Next: user's browser QA of the path menu (Play tab and #game); then T8 fixes, then WoW phase T9-T10.

## 2026-12-20 18:59 | VERIFY | User confirmed the browser run
- Did: asked the user after the self-check (Play tab and #game, path menu, Back, skip X).
- Result: user answer "Works, confirmed". No T8 fixes needed from the QA. The public skills page stays as it is for now (user: "Not yet").
- Evidence: user answer in chat.
- Next: T11 skill written now (user chose "write the skill first"); its dry run is the first 189 design dialog. WoW phase T9-T10 after that.

## 2026-12-20 19:07 | BUILD | T11 skill guildgames-survivor-new-path
- Did: wrote .claude/skills/guildgames-survivor-new-path/SKILL.md; dry run with the user on the first 189 dialog.
- Result: the dry run changed the skill: a skills-only rule (no paths on general upgrades). Goldens rule corrected: the golden bots answer path menus, so a path on an owned ability moves their runs.
- Evidence: 189 log entry of the same time.
- Next: WoW phase T9-T10 (arena path menu, deploy, /qa steps).

## 2026-12-20 19:20 | BUILD | T9 WoW arena path menu
- Did: `UI/SurvivorArena.lua`: path menu step 1 on the element tiles (gold rim, no Back, title "Choose a path", tile
  hover lists the paths), step 2 on the level-up cards through the new pure `SurvivorArena.PathLayout` (cards and Back
  above the HUD rows, title "{ability}: choose its path"), `SurvivorArena.Back` (element or path Back),
  `AbilityName` ("Base - Path") in `CardTooltip` and the HUD slot hover, `path` event (gold ring + sparks),
  `pathSkip` event (a red X of two Line regions that grows and fades over 0.9 s; a ring without Line support). Tile
  pool raised to active + passive (10) so every owned skill fits. `Locales/deDE.lua` two titles.
  `tests/test_games_ui.lua` two tests (layout/overlap for 1-3 path cards and 10 tiles; the whole flow incl. Back, the
  pick, the names afterwards, the skip X).
- Result: green.
- Evidence: `luajit tests/run.lua` -> 809 passed, 0 failed
- Next: T10 deploy and in-game steps.

## 2026-12-20 19:20 | DEVIATION | WoW card face shows the path name only
- Did: the 54 px card name line cannot hold "Vitality - Heartwood"; the card face shows "Heartwood" under the
  Vitality icon, the hover title/menu title/HUD slot show the whole "Base - Path". R5 in spec.md says so now.
- Result: no text cut on the card.
- Evidence: spec.md R5.
- Next: user judges it in Q3/Q5.

## 2026-12-20 19:20 | BUILD | T10 deploy + in-game checklist
- Did: `python tools/pipeline/deploy.py guildgames`; verify.md matrix (R1-R12, RF1-RF6) and in-game steps Q1-Q8.
  T8 closed: the browser QA needed no fixes. Status verifying.
- Result: deployed; `/reload` is enough (no TOC change).
- Evidence: "GuildGames-Dev: 124 files, 3 written, 0 removed"
- Next: STOP for the user's WoW QA (verify.md Q1-Q8). Then T12 docs and done. Public skills page republish only with
  the user's yes.

## 2026-12-20 19:31 | DOC | T12 docs
- Did: README Survivor section ("Elements and paths": path menu, the four paths, the skip X; old split-path
  sentence removed), CHANGELOG "Unreleased" entry, doc.md filled (player line for `Core/Data/ChangeLog.lua` at
  release). `docs/status.md` does not exist in GuildGames: n/a. Skills-page skill text was updated with T11.
- Result: docs match the code; doc.md stays draft until the WoW check.
- Evidence: `luajit tests/run.lua` -> 809 passed, 0 failed
- Next: user's WoW QA (verify.md Q1-Q8); then fixes if any, R11 to IN-GAME, status done.

## 2026-12-20 19:34 | DOC | public skills page republished
- Did: user said "Yes, republish"; rebuilt docs/survivor-skills.html and published it to the public "Survivor skills" artifact.
- Result: the public page has the path menu (Play tab, #game, Paths & elements).
- Evidence: page check "OK: 35 abilities, 6 elements, 2 split paths"; artifact version 1797791680-7d2e.
- Next: user's WoW QA (verify.md Q1-Q8).
