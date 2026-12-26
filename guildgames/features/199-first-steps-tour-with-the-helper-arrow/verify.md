# 199 First steps tour with the helper arrow: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: not recorded (built right after 198, whose full run was still open)
Result after work: `luajit tests/run.lua` -> 924 passed, 0 failed (2026-12-26 14:11, one process per test file)

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | see spec | `tour: a step for every tab of AZEcaught and every game...` | OFFLINE | full suite line above | pass | 2026-12-26 |
| R2 | see spec | `load: the tour leads a new player...` (counter, note); layout: `tour: the note's parts never touch...` | OFFLINE | full suite line above | pass | 2026-12-26 |
| R3 | see spec | `load: the tour leads a new player...` | OFFLINE | full suite line above | pass | 2026-12-26 |
| R4 | see spec | `tour: new players get it...`; load test (`HasPlayed`, `/gg tour`, `off`) | OFFLINE | full suite line above | pass | 2026-12-26 |
| R5 | see spec | load test: care and training tips; the other seven targets only by their names in the code | OFFLINE | full suite line above | pass | 2026-12-26 |
| R6 | see spec | `test_load.lua` runs both arrows with their labels; the look is open | OFFLINE | full suite line above | pass | 2026-12-26 |
| R7 | see spec | load test: combat, instance, coin flip; duels and the question by reading | OFFLINE | full suite line above | pass | 2026-12-26 |
| R8 | see spec | `tour: a step for every tab...` (German for each step and tip) | OFFLINE | full suite line above | pass | 2026-12-26 |
| RF1 | see spec | `tour: arrow and note stay on the screen...` (3 screens, 3 sizes, 4 sides, 49 places) | OFFLINE | full suite line above | pass | 2026-12-26 |
| RF2 | see spec | load test | OFFLINE | full suite line above | pass | 2026-12-26 |
| RF3 | see spec | load test | OFFLINE | full suite line above | pass | 2026-12-26 |
| RF4 | see spec | load test | OFFLINE | full suite line above | pass | 2026-12-26 |
| RF5 | see spec | `tour: broken saved values are repaired...` | OFFLINE | full suite line above | pass | 2026-12-26 |
| LOOK | arrow, note and labels look right, texts fit | in-game checklist | IN-GAME | user, 2026-12-26 14:23, on the fixed build: "tour works as expected" (before: texts were cut with "...") | pass; the other checklist lines are open | 2026-12-26 |

## In-game checklist (things only the user can do)
Restart the game first (new files in the TOC).
- [x] (2026-12-26 14:14: 22 of 22 steps) `/ggd testtour`: goes through all 22 steps by itself and prints PASS or FAIL for each (target there, arrow and note
  shown, note on the screen and beside its target); the tour's own progress is restored. How it looks is the next line.
- [ ] `/gg tour`: the red arrow points at the companion's portrait, the note next to it is readable and covers nothing it
  points at. Press Next through all 22 steps: each opens its place and points at the right thing.
- [ ] Resize the window or move it to a screen edge during the tour: arrow and note follow and stay on the screen.
- [ ] Open another game in the middle: the arrow points at the way back; Next goes on.
- [ ] Enter combat: the tour goes away and comes back afterwards.
- [ ] After the last step: one-time tips at the care rings, training, inn, bag, dungeon bubble and duel buttons.
- [ ] Options > AddOns > GuildGames AZEcaught: "Show the tour" sits next to "Show minimal view" without overlap.
- [ ] A new account (or `GuildGamesDB` moved away): the tour starts by itself a few seconds after the login.

## Accepted gaps
- none
