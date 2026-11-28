# 056 Survivor Dash (lane runner from behind): verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 255 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 274 passed, 0 failed (branch `feature/survivor-dash`)

Test file `tests/test_lanerunner.lua` unless named otherwise; test names start with "lanes: ".

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | WASD while a run is open, never a keyboard call in combat | "A/D switch one lane ...", test_games_ui "Survivor Dash makes no protected keyboard call in combat ..." | OFFLINE | suite 274 passed | pass offline; feel and focus in game open | 2026-11-28 |
| R2 | active companion seen from behind; locked without one | test_load (Survivor Dash run builds the panel, `Start` needs a companion) | OFFLINE (logic) / NOT-VERIFIED (look) | suite 274 passed | needs in-game check: model faces away | 2026-11-28 |
| R3 | strip track, three lanes, hills/curve visual only | "the projection: nearer is larger, lanes are symmetric ..."; collisions never read `Project` | OFFLINE (math) / NOT-VERIFIED (look) | suite 274 passed | needs in-game screenshot | 2026-11-28 |
| R4 | ground, ramp, roof; fall off roof end; land on a roof from a jump | "a ramp lifts the runner onto the roof ...", "from a roof a jump and a lane switch land on the next train's roof" | OFFLINE | suite 274 passed | pass | 2026-11-28 |
| R5 | standing/oncoming trains, low/high barriers; one passable lane per row | "a jump clears a low barrier ...", "an oncoming train starts moving ...", "10 000 generated rows each leave a passable lane ..." | OFFLINE | suite 274 passed | pass | 2026-11-28 |
| R6 | head-on ends; side hit stumbles, second within 8 s is caught; chaser | "a train front ends the run; a side hit stumbles back ..." | OFFLINE (rules) / NOT-VERIFIED (chaser look) | suite 274 passed | pass offline | 2026-11-28 |
| R7 | speed rises to a cap; fixed tick; long frames cut | "a long frame is cut and stepped in ticks ..." | OFFLINE | suite 274 passed | pass | 2026-11-28 |
| R8 | gold through its own daily cap; stripped coins; unfinished run pays nothing | "coins pay up to the daily cap, later ones are stripped ..." | OFFLINE | suite 274 passed | pass | 2026-11-28 |
| R9 | optional stake on a target, pending, lost on reload, casino win limit | "a stake is pending during the run ...", "a /reload mid-run loses the stake exactly once ...", "a staked win goes through the casino daily win limit"; test_load (staked run given up) | OFFLINE | suite 274 passed | pass | 2026-11-28 |
| R10 | daily seeded course, same on every client | "the same seed gives the same course; the daily seed changes with the server day" | OFFLINE | suite 274 passed | pass (same code on every client; cross-client NOT-VERIFIED) | 2026-11-28 |
| R11 | guild section, distance board, feed in the Games tab | "the guild section is sanitized ...", "Finish books best ..."; test_load (board refreshes) | OFFLINE / MULTI-CLIENT NOT-VERIFIED | suite 274 passed | needs a second member | 2026-11-28 |
| R12 | name and texts in enUS/deDE | test_store_and_locale (every key translated) | OFFLINE | suite 274 passed | pass | 2026-11-28 |
| RF1 | combat mid-run: no blocked keyboard calls, run keeps its keys | test_games_ui "Survivor Dash makes no protected keyboard call in combat ..." | OFFLINE | suite 274 passed | pass offline; IN-GAME open | 2026-11-28 |
| RF2 | cap reached mid-run: later coins pay 0, stripped; day total never above cap | "coins pay up to the daily cap ..." (incl. a stale run cut at the end) | OFFLINE | suite 274 passed | pass | 2026-11-28 |
| RF3 | /reload during a staked run: lost once at next login | "a /reload mid-run loses the stake exactly once ..." | OFFLINE | suite 274 passed | pass; login hook IN-GAME open | 2026-11-28 |
| RF4 | low frame rate: no passing through | "a long frame is cut ..." (10 fps at top speed hits the barrier) | OFFLINE | suite 274 passed | pass | 2026-11-28 |
| RF5 | model not loaded / very large: fallback icon; hitboxes independent | ModelView `fallback` option; hitboxes are pure constants in LaneRunner | READ-ONLY | `UI/LaneRunnerView.lua` buildActors | needs in-game check | 2026-11-28 |
| C2 | obstacle game models fitted to the hitboxes, placed where the projection draws them; textures until drawn | test_model_view "a prop is fitted ...", "a prop scene corrects its field of view and puts a drawn prop ...", "no ModelScene ..."; test_lanerunner "a camera-space point projects ..." | OFFLINE (math) / IN-GAME (look) | suite 278 passed; user after runs and `/ggd lane scenes`: "looks better and works better", "looks way better", "the train and ramp models look fine" | force field look not confirmed | 2026-11-28 |
| RF6 | bad peer `lanes` section dropped alone | "the guild section is sanitized; a bad one is dropped alone ..." | OFFLINE | suite 274 passed | pass | 2026-11-28 |
| RF7 | no row blocks every lane | "10 000 generated rows ..."; "a careful player survives 1500 m on several daily courses" | OFFLINE | suite 274 passed | pass | 2026-11-28 |

## In-game checklist (things only the user can do)
- [ ] Restart the game (the TOC gained two files; `/reload` is not enough). Dev build: `/ggd`, Games, the last switch icon (Survivor Dash).
- [ ] Idle panel: the track scrolls, your companion stands in the middle lane seen from behind (not from the front or the side).
- [ ] Free run (target "Free run (no bet)"), Start: A/D switch lanes, W jumps, S rolls; trains, ramps, barriers and coins look right and are drawn in depth order (nothing in front of the runner); a ramp carries you onto a roof.
- [ ] Hit a train from the side: "Stumble!", the runner bounces back, Hogger shows behind it for 8 s; a second side hit ends the run.
- [ ] Coins: gold top left rises; the result line pays it; the stats show "Gold today".
- [ ] Bet: click the target button to 500 m, enter a stake, Start; the pool tooltip shows the stake in play; give up -> lost; `/reload` mid-run -> lost at login (once).
- [ ] Get attacked during a run: no "blocked" line in `/ggd debug`, the keys go back to the game.
- [ ] `/ggd lane props`: which models are textured and look right (screenshot); the two carts in the last cell stand at
  the same distance left and right of the white line. Then a run: tram cars, stairs and barriers stand in their lanes,
  roofs at the runner's feet when on top, nothing floats or sinks; `/ggd lane flat` switches back to compare.
- [ ] `/ggd debug 30` and the journal (`/ggd caught log 20 model`, area `lanes`) after a run: no errors.

## Accepted gaps
- none yet
