# 190 Survivor shared menus and cards for game and web: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-20 21:41 | PLAN | Feature created
- Did: scaffolded `features/190-survivor-shared-menus-and-cards-for-game-and-web/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-20 21:41 | PLAN | Spec written from the 2026-12-20 view review
- Did: filled spec.md (goal, requirements, design, tasks, review focus, checklist, decisions) and the verify.md rows from the review of game vs web views and the user's ten answers
- Result: spec planned, no code changed
- Evidence: spec.md Decisions list the user answers
- Next: user answers the open questions (texts to TS or not; commit 188/189 first), then T0

## 2026-12-20 22:11 | DECISION | Open questions settled by defaults ("go ahead implement it")
- Did: 188/189 were committed and released as 1.18.0 (5dfcafa) before this build, so T0 needs no commit; ITEM_TEXT, ELEMENT_TEXT and PATH_TEXT stay in Lua (the MenuView carries locale keys and the hosts look them up)
- Result: no open question blocks the build
- Evidence: git log 5dfcafa
- Next: T0 baseline

## 2026-12-20 22:11 | TEST | T0 baseline
- Did: luajit tests/run.lua, npm test in survivor/
- Result: all green before any change
- Evidence: "815 passed, 0 failed"; "Survivor.lua is fresh"; golden bots first/last/second/weapon-first 0 out of tolerance
- Next: T1 view/icons.ts

## 2026-12-20 22:25 | DECISION | Layout and model choices
- Did: settled the arena layout before T4: Back moves into the title row (left), the text box sits under the title
  (top 20, height 52), cards start at 75; up to 5 cards in one 54x66 row ending at the HUD rows (141); 6-10 cards wrap
  to two smaller rows down to 182 and the HUD ability rows hide while that menu is open. The timer (top centre) hides
  while a menu is open (the run is paused, and the title row needs the space).
- Did: the model carries a "levels" text part (numbers per level) that only the web resolves; WoW skips it (its text
  tables have no per-level numbers). Element step 1 keeps its orbs: MenuView has the element cards, the orb layout
  stays in the arena code. Icons: `view/icons.ts` pairs the WoW texture from the rules data with a web glyph (one
  lookup, two images); the rules data keeps its icon paths because the dev probe lists them.
- Did: parity is checked on a menu walk that never advances the clock (picks, forced element/path prompts, Back):
  played runs drift between the hosts (sin/cos rounding), the menu walk uses only the seeded draws, so the hashes must
  be equal, not near.
- Next: T1-T3 build entry.

## 2026-12-20 22:25 | BUILD | T1 icons, T2 BuildMenu, T3 MenuLayout, T7 parity
- Did: `survivor/src/view/icons.ts`, `menus.ts`, `parity.ts`; exported as `Survivor.View` (lua-entry) and
  `SurvivorGame.View` (web-entry); the checksum covers `src/view/` (build.mjs, tests/test_survivor_generated.lua).
  `tools/survivor_menus.lua` records `tests/fixtures/survivor_menus.lua` (50 walks x 40 steps);
  `tests/test_survivor_menus.lua` (icons, every menu kind, deDE keys, layout 1..10 cards x 4 kinds, Lua parity);
  `scripts/golden.mjs` holds the web build to the same hashes.
- Result: Lua and JS walks equal on all 50 walks.
- Evidence: `luajit tests/run.lua` -> "822 passed, 0 failed"; `npm test` -> "the web build shows the same menus as the
  addon build (50 walks)".
- Next: T4 SurvivorArena.lua draws from Survivor.View (cards on every step, text box, no tiles, no card tooltip).

## 2026-12-20 22:59 | BUILD | T4 WoW arena draws from Survivor.View; T7 parity at 20 seeds
- Did: `UI/SurvivorArena.lua` builds every pick step from `Survivor.View.BuildMenu` + `MenuLayout`: picture cards on every step (name, icon, pips, element/path ring, group rim), a text box above the cards in place of the card tooltip, no ability tiles; the timer and the bomb hide while a menu is open, the HUD rows hide under two rows of cards. `View.MENU_KEYS` lists the locale keys the model carries (the locale-usage check in `tests/test_store_and_locale.lua` reads it; `test_survivor_menus` checks every used key is listed). `tests/test_games_ui.lua`: old CardLayout/ElementLayout/PathLayout cases removed (MenuLayout is covered in `test_survivor_menus`), element and path menu cases converted to cards + text box, a new 10-card two-row case; the widget stub got `IsMouseOver`. `tools/survivor_menus.lua` records 20 seeds x 5 bots.
- Result: offline suite and npm test green.
- Evidence: `luajit tests/run.lua` -> `820 passed, 0 failed`; `npm test` -> "the web build shows the same menus as the addon build (100 walks)".
- Next: T5 `src/web/play.ts` draws from MenuView (picture cards, text box, hover/focus/hold, rows from MenuLayout).

## 2026-12-20 23:14 | BUILD | T5 Play tab draws from MenuView; T6 template without pictureCards
- Did: `survivor/src/web/play.ts` renders `BuildMenu(run)` laid out by `MenuLayout`: picture cards (name, glyph, pips, group rim, element/path ring), WoW titles, the text box in a fixed `.tipslot` above the cards (grows upward, title and cards never move), hover/focus/350 ms hold/swallowed click moved here from the template; element orbs and the path fork kept. `tools/survivor_skills_page.html`: `pictureCards`, its MutationObserver, the hold code and the local glyph/icon maps removed (reads `SurvivorGame.View`); `#game` only hides by CSS. `tools/survivor_skills_page_check.js`: every "you" menu must have a WoW title, the text box and one card or orb per choice; one seed's menus are the same HTML in `#play` and `#game`; stub DOM got `getBoundingClientRect`/`getComputedStyle`.
- Result: page check green; browser look on `#game` (served copy): "Pick your first item", five picture cards, the text box fills on focus and the other cards and the title stay at the same y.
- Evidence: `node tools/survivor_skills_page_check.js` -> "... 27 menus checked, Play = #game"; browser: h3 307 -> 307, card 499 -> 499 with the box filled.
- Next: T8 build gate.

## 2026-12-20 23:14 | BUILD | T8 prebuild gate; T9 deploy
- Did: `tools/pipeline/wowpipe.py` `run_prebuild` (pipeline.json `prebuild`: commands that must pass), called by `build.py` and `deploy.py`; `guildgames/tools/pipeline.json` runs `npm test` in `survivor/`; pipeline test `test_failing_prebuild_stops_build_and_deploy`. Docs: README Survivor menu text, CHANGELOG Unreleased, skill `guildgames-survivor-skills-page`.
- Result: a hand-edited `src/view/menus.ts` (restored after) makes `build.py guildgames --allow-dirty --out <scratch>` exit 1 with "Core/Minigames/Survivor.lua is stale"; fresh source builds. Deployed the dev copy.
- Evidence: `python -m unittest discover -s tools/pipeline/tests` -> "Ran 19 tests ... OK"; `luajit tests/run.lua` -> "820 passed, 0 failed"; `deploy.py guildgames` -> "prebuild ok: npm test (survivor)", "GuildGames-Dev: 124 files, 3 written, 0 removed" (no TOC change: /reload is enough).
- Next: BLOCKED on the user: yes for updating the public skills page artifact; in-game checklist in verify.md (RF2 deDE path name, R4/R5 look, RF4 phone touch). Then 191.

## 2026-12-20 23:29 | DEVIATION | Play tab arena styled like #game
- Did: user QA: the Play tab's arena still looked different from `#game` (frame, HUD with killed/alive, empty text box shown, menu over the canvas only). The `#game` arena rules became the shared rules in `tools/survivor_skills_page.html` (no frame, HUD time/level/health centred, empty `.tipbox` hidden, end screen without "Same seed again"); `src/web/play.ts` moves `#p-overlay` out of `.stage` so the menu covers the whole play area (HUD included) in both views. Skill note updated.
- Result: Play tab and `#game` show the same play area; only the size differs (Play keeps its side panel and bench).
- Evidence: `npm test` -> "the web build shows the same menus as the addon build (100 walks)"; `node tools/survivor_skills_page_check.js` -> "... 27 menus checked, Play = #game"; browser screenshots of `#play` and `#game` at 1232x973.
- Next: BLOCKED on the user: QA of the page (served at 127.0.0.1:8931) and the in-game checklist in verify.md; yes for the public artifact. Then 191.

## 2026-12-20 23:40 | NOTE | released as 1.19.0
- Did: user asked to commit, push and release. Version 1.19.0 in the TOC, Init.lua, CHANGELOG, RELEASE_NOTES, ChangeLog.lua; INDEX version column.
- Result: tests green; dev copy deployed as 1.19.0-dev.
- Evidence: `luajit tests/run.lua` -> "820 passed, 0 failed"; `deploy.py guildgames` -> "prebuild ok: npm test (survivor)", "GuildGames-Dev: 124 files, 4 written, 0 removed".
- Next: BLOCKED on the user: in-game checklist in verify.md (RF2 deDE path name, R4/R5 look, RF4 phone touch); yes for the public artifact. Then 191.
