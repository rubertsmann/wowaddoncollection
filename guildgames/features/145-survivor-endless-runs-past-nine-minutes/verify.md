# 145 Survivor endless runs past nine minutes: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 740 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 745 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | measure first | `luajit tools/survivor_sim.lua 8 1` before any change | OFFLINE | log.md T1: full build ends 9:15-9:54; minutes 9-10 all contact damage from monsters past the draw pool | pass | 2026-12-17 |
| R2 | at most 120 alive, backlog | test_survivor_cap "never more than MAXIMUM_ENEMIES alive ..." | OFFLINE | 745 passed; mutation (no cap check) -> 3 FAIL | pass | 2026-12-17 |
| R3 | every alive monster drawn | test_games_ui "survivor draws every alive monster; the draw pool is the alive cap" | OFFLINE | mutation (pool 100) -> 1 FAIL | pass | 2026-12-17 |
| R4 | strong 12-15 min, weak by 6-8 | test_survivor_cap "the best build lasts about 13 minutes ..."; sim table | OFFLINE | sim 10 seeds: full 12:21-13:34, half 12:28-14:10, no slow/knockback 5:26-5:37; mutation (1.25) -> 1 FAIL | pass | 2026-12-17 |
| R5 | run-end line has maxAlive, backlog | `UI/SurvivorArena.lua` finish(): Log.Debug fields | READ-ONLY | in-game checklist item 3 | open | 2026-12-17 |
| RF1 | backlog bounded | test_survivor_cap "the backlog is a capped counter" | OFFLINE | 745 passed | pass | 2026-12-17 |
| RF2 | same seed, same run | test_survivor_cap "the same seed plays the same with the cap engaged"; the UI calls the same Survivor.Advance | OFFLINE | 745 passed | pass | 2026-12-17 |
| RF3 | board fairness | CHANGELOG balance note; boards reset daily/weekly | READ-ONLY | CHANGELOG.md Unreleased | open | 2026-12-17 |
| RF4 | frame time with 120 monsters | in-game checklist item 2 (fewer monsters than before: was up to 421 alive) | NOT-VERIFIED | needs the user | open | |

## In-game checklist (things only the user can do)
- [ ] Survivor, endless, free play (stake 0) or a small stake, a strong build (nova, cleave, chain lightning, starfall):
  past about 7:00 the arena fills up; count roughly: no monster hits the tower that you cannot see (the tower only
  loses health while monsters touch it on screen).
- [ ] Same run, past 8:00: the frame rate stays as smooth as before at 120 monsters (before this change a run could
  hold 400 monsters, 120 of them drawn).
- [ ] After the run ends, `/reload`: the debug line "a survivor run ended" in the saved variables (where the
  `result=lost time=581.4` line of 2026-12-15 was found) shows `maxAlive=120` and a `backlog` value; the board shows the
  time survived (a strong run should now pass 10:00).

## Accepted gaps
- none yet
