# 072 Guild profession levels table: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 503 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 510 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | rows per member and profession, rank/max/recipes/level | test_profession_levels "one row per member and profession ..." | OFFLINE | suite 510 passed | pass | 2026-12-04 |
| R1 | the mode shows in the dropdown and draws its rows | in-game checklist 1 | IN-GAME | user: "looks good and works fine" (2026-12-04) | pass | 2026-12-04 |
| R2 | every header sorts; default Skill descending; per-mode settings | test_profession_levels "the Misc mode, its columns and default sort" | OFFLINE | suite 510 passed | pass | 2026-12-04 |
| R3 | player + profession multiselect, AND, empty = all | test_profession_levels "player and profession filters combine ..." (logic); menus in-game checklist 2 | OFFLINE (logic) / IN-GAME (menus) | suite 510 passed; user: "works fine" | pass | 2026-12-04 |
| R4 | search over player and profession | test_profession_levels "search words match player and profession" | OFFLINE | suite 510 passed | pass | 2026-12-04 |
| R5 | names escaped, profession names in viewer's language | test_profession_levels "peer names are escaped ..." and "one row per member ..." (Kochkunst -> Cooking) | OFFLINE | suite 510 passed | pass | 2026-12-04 |
| R6 | own rows marked, count text | in-game checklist 1 | IN-GAME | user: "looks good and works fine" | pass | 2026-12-04 |
| R7 | cycle-button fallback without menus | read from code (same pattern as the faction filter) | READ-ONLY | UI/Window.lua createLevelFilter | | 2026-12-04 |
| RF1 | escaped peer name | test "peer names are escaped ..." | OFFLINE | suite 510 passed | pass | 2026-12-04 |
| RF2 | stale filter keys ignored | test "a filter on a player or profession nobody has any more ..." | OFFLINE | suite 510 passed | pass | 2026-12-04 |
| RF3 | one profession under two names = one choice | test "filter choices list players and canonical professions once" | OFFLINE | suite 510 passed | pass | 2026-12-04 |
| RF4 | record without professions / ranks | test "peer names are escaped, a record without ranks ..." | OFFLINE | suite 510 passed | pass | 2026-12-04 |
| RF5 | other modes hide the two menus; layout fits the narrowest window | in-game checklist 3 | IN-GAME | user: "looks good and works fine" | pass | 2026-12-04 |

## In-game checklist (things only the user can do)
- [x] 1. `/ps` -> Misc Items -> mode "Professions": rows for guild members, my rows green with `*`, capped skills green,
      icons per profession, count "n professions" top right. Click Skill, Profession, Recipes headers: order flips.
- [x] 2. "Players" menu: check two members -> only their rows, button reads "Players (2)"; "Professions" menu: check one
      -> rows of those members with that profession only; "Show all" clears.
- [x] 3. Switch to Reputation / Keys / Cooldowns: the two menus are hidden. Shrink the window to its smallest width: the
      menus do not overlap the "Columns" button.

## Accepted gaps
- R7 (cycle-button fallback, READ-ONLY): the Forever client has menus, so the fallback cannot be reached there; accepted with the in-game check by the user on 2026-12-04 ("looks good and works fine").
