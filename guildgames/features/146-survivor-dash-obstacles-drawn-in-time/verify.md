# 146 Survivor Dash obstacles drawn in time: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 769 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 770 passed, 0 failed (pool 64, real tram car box)

Offline test: `test_games_ui.lua` "games ui: Survivor Dash loads obstacle models ahead of view; an undrawn piece is never
shown" (mock ModelScene, actors drawn 3 frames after they are made, the tram car box the client reported (3.4 m cars), top speed, from 0 / 3000 / 12000 m).

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | counters + `/ggd lane stats`, journal at run end | user ran `/ggd lane stats`; run-end journal line in SavedVariables | IN-GAME | GuildGames-Dev.lua 22:09:39 `a run's obstacle models :: late=0 lateFrames=0 meters=478 peak=32 poolEmpty=0 prefetched=8 scenes=48` | pass | 2026-12-17 |
| R2 | prefetch band, alpha 0, <= 4 new loads a frame | offline test: pieces beyond view hold a scene; free scenes warmed | OFFLINE | 770 passed, 0 failed | pass | 2026-12-17 |
| R3 | pool from the worst case; empty pool journaled once | offline test with the real car box: poolEmpty 0, peak 47 of 64 | OFFLINE | `lane prefetch: peak 47 scenes` | pass | 2026-12-17 |
| R4 | nothing in view blank: texture until drawn | offline test: no actor shown before drawn (shownUndrawn 0), late 0 | OFFLINE | 770 passed, 0 failed | pass | 2026-12-17 |
| R5 | frame rate not lower in a busy stretch | in-game only | NOT-VERIFIED | | open | |
| RF1 | passed before loaded: texture, scene freed | offline test: all scenes free after each stretch | OFFLINE | 770 passed | pass | 2026-12-17 |
| RF2 | a model that never loads: no endless reload | code: partFile keeps the 5 s rule; a piece actor is made once, never remade | READ-ONLY | `UI/LaneRunnerView.lua` drawProps | reasoned | 2026-12-17 |
| RF3 | run end / restart frees prefetched scenes | offline test: `#free == scenes` after the run | OFFLINE | 770 passed | pass | 2026-12-17 |
| H-hidden | a hidden ModelScene loads its actors (warmPool relies on it) | in-game run started ~25 s after the models were first drawn: late 0 | IN-GAME | same journal line (first model drawn 22:09:12) | pass (one run) | 2026-12-17 |

## In-game checklist (things only the user can do)
- [x] `/ggd lane stats` after a run: 478 m, late 0, pool empty 0, peak 32 of 48 (2026-12-17)
- [ ] (after the pool went to 64) a run past 1000 m, then `/ggd lane stats`: late 0, pool empty 0, peak below 64
- [ ] During the run: no obstacle pops in late or is missing a car/gatepost; frame rate as before (watch a busy stretch).
- [ ] Right after `/reload`, start a run at once: the first rows show as models (or briefly as textures, never blank).

## Accepted gaps
- none
