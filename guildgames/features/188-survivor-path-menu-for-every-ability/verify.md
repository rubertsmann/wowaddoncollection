# 188 Survivor path menu for every ability: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 807 passed, 0 failed (after the browser phase)
Result after work:    `luajit tests/run.lua` -> 809 passed, 0 failed

Note: R10 and R12 are marked IN-GAME only in the sense of "checked by the user outside the offline suite" (browser and
chat); no WoW client was involved.

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | paths data, PATHS/PATH_BY_KEY, PATH_TEXT for every path | tests/test_survivor_paths.lua (all), generator check in `npm test` | OFFLINE | `luajit tests/run.lua` -> 809 passed, 0 failed | pass | 2026-12-20 |
| R2 | run.paths, one path per ability | tests/test_survivor_paths.lua "one path per ability..." | OFFLINE | same run | pass | 2026-12-20 |
| R3 | prompt every 4 levels, element/path take turns | tests/test_survivor_paths.lua "element menus at 5, 13, 21, 29 and path menus at 9, 17, 25 take turns" | OFFLINE | same run | pass | 2026-12-20 |
| R4 | menu flow: title, ability tiles, path cards, Back, pick | tests/test_survivor_paths.lua "cards first, then the ability, then its paths..."; browser run (user confirmed 2026-12-20) | OFFLINE | same run; log 18:58 VERIFY | pass | 2026-12-20 |
| R5 | "Base - Path" after the pick | tests/test_games_ui.lua "survivor path menu: ability tiles, path cards named Base - Path..." (hover title, HUD slot, level-up card); browser `#play`/`#game` | OFFLINE | same run; WoW card face shows the path name only (DEVIATION, log 19:20) | pass | 2026-12-20 |
| R6 | no candidate: skipped with an X | tests/test_survivor_paths.lua "...skipped with an event and never kept"; tests/test_games_ui.lua (skip X lines drawn, then hidden) | OFFLINE | same run; browser X 105 frames ~1 s (log 16:33) | pass | 2026-12-20 |
| R7 | level-ups first, never two menus | tests/test_survivor_paths.lua "a step past an element and a path level..." | OFFLINE | same run | pass | 2026-12-20 |
| R8 | migration of heartwood/colossus/phoenix/eternal | tests/test_survivor_paths.lua, tests/test_survivor.lua, goldens re-recorded | OFFLINE | same run | pass | 2026-12-20 |
| R9 | Lua and JS identical | `npm test` (golden.mjs + build --check) | OFFLINE | "the web build stays within tolerance of the addon build" | pass | 2026-12-20 |
| R10 | browser first: Play tab + skills page | user ran the browser flow | IN-GAME | user answer "Works, confirmed" (log 18:58); browser, not WoW | pass | 2026-12-20 |
| R11 | WoW arena: same flow, no overlap | tests/test_games_ui.lua "survivor path menu: path cards and Back keep apart..." + flow test; in-game checklist below | OFFLINE | same run; in WoW NOT-VERIFIED until the checklist | open | 2026-12-20 |
| R12 | skill guildgames-survivor-new-path | dry run with the user on the 189 dialogs | IN-GAME | 189 log DECISION entries (chat dialog, not WoW) | pass | 2026-12-20 |
| RF1 | xp burst over a path and an element level | tests/test_survivor_paths.lua "a step past an element and a path level..." | OFFLINE | same run | pass | 2026-12-20 |
| RF2 | no path candidate | tests/test_survivor_paths.lua skip test; tests/test_games_ui.lua skip X | OFFLINE | same run | pass | 2026-12-20 |
| RF3 | Back then another ability | tests/test_survivor_paths.lua flow test; tests/test_games_ui.lua Back in the arena | OFFLINE | same run | pass | 2026-12-20 |
| RF4 | Lua/JS drift | golden re-record + `npm test` | OFFLINE | same as R9 | pass | 2026-12-20 |
| RF5 | pathed ability at max level | tests/test_survivor_paths.lua "...a maxed ability can still take one"; tests/test_games_ui.lua hover names | OFFLINE | same run | pass | 2026-12-20 |
| RF6 | eternal after undying fired | tests/test_survivor_paths.lua / test_survivor.lua eternal case | OFFLINE | same run | pass | 2026-12-20 |

## In-game checklist (things only the user can do)
Deployed to the dev copy (`/ggd`); `/reload` is enough (no TOC change). `/console scriptErrors 1` first.
- [ ] Q1 Open `/ggd` -> Games -> Survivor, stake 0, Start. Take Vitality (or Undying) on an early level-up. Expected:
  the element orbs at level 5 as before.
- [ ] Q2 At level 9 (after its level-up card): title "Choose a path", one gold-framed tile per owned ability with
  paths (Vitality, Undying), no Back button, nothing overlaps the HUD icons. Hover a tile: ability name, group and
  level, then the two path names in gold.
- [ ] Q3 Click the Vitality tile: title "Vitality: choose its path", two cards (Vitality icon, names "Heartwood" and
  "Colossus", gold rim) and Back under them, above the HUD rows. Hover a card: "Vitality - Heartwood" and its text.
- [ ] Q4 Back: the tiles again. Pick Vitality again, then Heartwood: a gold ring and sparks over the tower, the run
  goes on.
- [ ] Q5 Later level-up card for Vitality: card says "Heartwood", hover says "Vitality - Heartwood". Hover the HUD slot
  of Vitality: "Vitality - Heartwood".
- [ ] Q6 Skip: a run without Vitality and Undying -> at level 9 no menu, a red X grows over the tower and fades
  (about 1 s), the run does not pause.
- [ ] Q7 Give up while the path menu is open: the menu goes away, no Lua error.
- [ ] Q8 German client (optional): titles "Wähle einen Pfad" and "Vitalität: wähle den Pfad".

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
