# 056 Survivor Dash (lane runner from behind): spec

- Status: verifying (built on branch feature/survivor-dash; in-game check by the user next)
- Created: 2026-11-28
- Target version: next GuildGames release after 0.16.1 (protocol 1.10, schema 3)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | [research](evidence/research.md) | [probe results](evidence/probe-results.md)

Phases (user decision 2026-11-28): **A** technical base confirmed (done) -> **B** this plan -> **C** a fresh session reads
this spec, the log and the actual code (task C1) and builds task by task. Numbers marked *(tune)* are starting values
for balancing, not requirements.

## Goal
A third-person endless runner for the active companion on a three-lane track seen from behind: switch lanes, jump, roll,
run up ramps onto train roofs, collect gold into the money pool under its own daily cap, optionally stake on a target
distance, with guild records and one seeded course per server day.

## Requirements
- R1 Controls: A/D switch one lane left/right, W jumps, S rolls (in the air: fast fall, then roll on landing). Keys are
  only taken while a run is open and the panel is shown (focus), never in combat: no `EnableKeyboard` /
  `SetPropagateKeyboardInput` calls in combat (same rules as Companion Dash, B003). Other keys pass through.
- R2 Runner: the active companion, seen from behind, running at a fixed depth near the camera; without an active
  companion the game is locked (as Companion Dash).
- R3 Track: pseudo-3D strips with perspective, three lanes, hills/dips and gentle curves; the horizon is hidden (steep
  camera, the track bending down). Hills and curves are visual only: they never change collisions.
- R4 Heights: the runner stands on ground (0), a ramp (rising 0 -> roof height along its length) or a train roof;
  it follows the surface under it, falls when it runs off a roof end, and lands on a roof from a jump.
- R5 Obstacles: standing trains (block a lane; run up a ramp in front of one, or switch lane), oncoming moving trains
  (from a set distance *(tune: 500 m)*), low barriers (jump), high barriers (roll under). Each course row leaves at least one
  lane passable for a player who reacts in time (generator rule, tested).
- R6 Crash and stumble: a head-on hit (train front, barrier) ends the run. A side hit (switching into an occupied lane, or
  clipping an edge) is a stumble: the runner bounces back to its lane and slows; a second stumble within
  *(tune: 8 s)* ends the run. After a stumble a chaser is shown behind the runner until the window ends.
- R7 Speed rises over time to a cap *(tune)*; fixed simulation tick, long frames cut (no tunnelling, as `Runner.TICK`).
- R8 Gold: the only pickup; rows of coins in lanes, arcs over barriers, on roofs. The run's collected gold is paid at the
  end through **its own daily cap** *(tune: 50 g)*; once the cap is reached, coins are still collected but shown stripped
  (grey) and pay nothing. A run cut short (/reload, logout) pays no gold.
- R9 Stake (optional, user: both modes): before a run the player may stake on a target distance *(tune: e.g. 500 / 1000 /
  2000 m)* with a percent payout like Survivor. The stake is booked PENDING at start; reaching the target pays when the
  run ends; failing, giving up or a /reload loses it (resolved at login). Wins go through the casino daily win limit
  (`Wallet.BookCasino` via `Games.RecordPlay`). Stake 0 = free play.
- R10 Daily course: the course is generated from a seed derived from the server day, so every member runs the same
  course that day; the same seed gives the same course on every client (pure, tested).
- R11 Guild: a new optional record section with best distance, runs, weekly bests and recent runs (like the runner
  section), shown as a distance board and feed in the Games tab under "Survivor Dash".
- R12 Name and text: "Survivor Dash" in enUS and deDE through the locale; no names, characters or art of the commercial
  game that inspired the rules.

## Non-goals
- No power-ups (magnet, jetpack, multiplier, board), no pickups besides gold, no shop items in the first version.
- No custom model files (the client cannot load them). Sprite sheets only if a needed visual has no usable game model.
- Hills and curves do not affect gameplay.

## Design
Rendering (from `evidence/probe-results.md`):
- Track: textures in strips, near to far, corner offsets (`SetVertexOffset`) for trapezoids, crest occlusion, lane lines
  and rails; the same strip code as the probe (`UI/DevProbe.lua` `buildTrack`) moved into the view.
- Runner and creature visuals: views of the shared model view (`UI/ModelView.lua`, feature 057), one
  `addon.ModelView.New(parent, options)` per slot, made once and reused (as `UI/RunnerView.lua` does for the runner and
  its monster pool): `view.Show(creature)` loads (display id, else `SetCreature(npc)`), `idle = "run"`, `Play("jump")`,
  `Die()`, `Face(math.pi)` for seen from behind, the `fallback` icon until drawn (RF5). `view.frame` is only anchored,
  sized and given a frame level by the view file; it never calls model methods itself (057 rule: no other file does).
  The probe path (`CompanionModel`) is gone. Actors cannot show creature skins (no display id on Forever).
- Props (trains, ramps, barriers, coins): game models by model file id. Decided in C2: ModelScene actors if props are
  textured there; otherwise model frames, loaded through ModelView (a model file id load added there, with a test, not
  a raw `SetModel` call in the view file); coins may be plain textures (an icon scaled by depth).
- Depth order: every model frame gets a frame level by depth (far = low); ModelScene actors are always behind every
  model frame, so nothing is drawn in front of the runner; a prop nearer than a creature frame must not be an actor.
- One projection (pure Lua, `LaneRunner.Project(depth, lane, height)` -> x, y, scale) is used for strips, frames and,
  when actors are used, the scene camera is set to match it (check with `Project3DPointTo2D`).

Files:
- `Core/Minigames/LaneRunner.lua` (new, pure): constants, `New(seed, options)`, `Step(run, dt, input)`, course generator,
  collisions, gold, stake begin/settle/resolve, local state, payout with own cap, guild section build/sanitize,
  board/feed rows, `Project`. Patterned on `Core/Minigames/Runner.lua` and `Core/Minigames/Survivor.lua`.
- `UI/LaneRunnerView.lua` (new): panel, strip track, HUD, input (pattern: `UI/RunnerView.lua`); models only through
  `addon.ModelView` views.
- Changed: `GuildGames.toc` (after `Runner.lua` / `RunnerView.lua`), `Core/Data/Games.lua` (section allow-list,
  `NON_PLAY_SECTIONS`, stake game key), `UI/GamesTab.lua` (entry, icon, board, busy lock), `Core/Base/Init.lua`
  (protocol minor 10), `Core/Game/Events.lua` (resolve the pending stake at login, as Survivor), `Locales/enUS.lua`,
  `Locales/deDE.lua`, `docs/protocol.md`, README, CHANGELOG, `docs/status.md`.
- Data: local `db.lanes = { day, paid, b, n, weeks, recent }` (pattern `Runner.State`, `paid` in copper), pending
  stake mark `db.ui.dashPending = { name, c, t, ti }` (pattern `survivorPending`).
- Two record fields (C1): `lanes` = `{ b, n, weeks, recent = { d, g, t } }` (distances, a non-play section like
  `runner`, `g` in copper) and `dash` = a casino section `{ total, weeks, recent }` for the staked plays (game key
  `dash` in `Games.KINDS` with `maximumWinFactor = 1, minimumWinNet = 1`, in `Games.STORED`, not in `Games.ORDER`: no
  casino board). A play section and a distance section cannot share one field.
- Money pool (C1): `Wallet.CASINO_GAMES` gets `dash`; `Wallet.PendingStake` counts `dashPending` too, so
  `Games.RunRefusal` blocks the coin flip and slots during a staked run as it does for Survivor; the stake warning
  (`Model.StakeWarning`) treats `dash` like `survivor` (percent payouts, `Survivor.WinNet`).
- Props (C1 deviation): the first build draws trains, ramps, barriers and coins as textures (boxes and trapezoids by
  depth, the coin icon) so the game is playable without C2; C2 replaces them with game models later.
- Props (C2): trains, ramps and barriers are game models (world doodads by model file id), each piece (tram car, stairs,
  fence, plank, pole) in a ModelScene of its own ordered by depth through its frame level, like the textures and coins
  (one shared scene did not sort its models in game); scenes made by `ModelView.NewScene` (new in `UI/ModelView.lua`: `FitProp`, `CalibrateScene`, `SceneReady`,
  `ScenePut`, `PropSize`). Its camera sits at the origin looking ahead; the field of view is corrected with
  `Project3DPointTo2D` until one meter at 10 m is `FOCAL`/10 pixels, and straight ahead is shifted onto
  (`AREA_WIDTH`/2, `HORIZON_Y`), so `LaneRunner.CameraPoint` (new, pure; `Project` now uses it) places a model exactly
  where the strip track draws that point, hills and curve included. Each model is fitted into the obstacle's hitbox by
  its bounding box; a train is a row of tram cars. Until a model is drawn (or on a client without it) the obstacle is
  drawn from textures. Coins stay icons, sorted with the pieces; a coin on a roof lies above its train.
  Picks (listfile, original-game doodads): train 197751 `subwaycar.m2` (Deeprun Tram), ramp 198670 `woodenstairs01.m2`,
  low barrier 198012 `innbench.m2` (the fence showed half, 197348 is a 30-unit wall), high barrier the
  Zul'Gurub force field 190680 `zulgurubforcefield.m2` (else the iron gate 189492 `gatesegment01.m2`) from 1 to 3 m
  between two 189491 `gatepost.m2` (a laser gate to duck under). `/ggd lane props` shows them and other candidates; `/ggd lane flat` toggles textures.

## Tasks
- [x] C1 (S): read the actual code: `Core/Minigames/Runner.lua`, `UI/RunnerView.lua`, `UI/ModelView.lua`, `Core/Minigames/Survivor.lua`
  (Begin/Settle/ResolvePending), `Core/Data/Games.lua`, `Core/Data/Wallet.lua` (Earn, BookCasino), `UI/GamesTab.lua`,
  `docs/protocol.md`; correct this Design where it is wrong (DEVIATION entry). Verify: log entry lists the corrections.
- [x] C2 (S): prop models: find game model file ids for a train/tram car, a ramp-like prop, a barrier, a mine cart (listfile
  search); extend `/ggd lane` to show them as actors and as model frames; user checks textures. Verify: IN-GAME, log.
  Built (one scene per piece, see Design); the user accepted train, ramp, bench and gate in game; the force field look
  is not confirmed yet.
- [x] C3 (M): `LaneRunner` core: lanes and lane switch, jump/roll/fast fall, surfaces (ground, ramp, roof), falling off,
  fixed tick, speed curve. Verify: `tests/test_lanerunner.lua` (switch timing, jump onto a roof, ramp follow, roof end fall).
- [x] C4 (M): course generator: seeded chunks (trains with ramps, barrier rows, coin rows/arcs), daily seed, passability
  rule. Verify: tests: same seed = same course; 10 000 generated rows all passable; different days differ.
- [x] C5 (M): collisions: head-on crash, side stumble with bounce, stumble window, chaser state. Verify: tests per case.
- [x] C6 (S): gold and payout: coin pickup, own daily cap, stripped coins after the cap, nothing on an unfinished run.
  Verify: tests (cap reached mid-run, cap already reached at start, next server day resets).
- [x] C7 (M): stake: targets and percents, pending mark at start, settle, resolve at login, casino win limit, stake 0.
  Verify: tests (reload mid-run loses, target reached pays, daily win limit applies).
- [x] C8 (S): local state, `SanitizePersisted`, guild section build/sanitize, protocol 1.10, `docs/protocol.md`.
  Verify: tests with garbage sections (wrong types, huge numbers, extra keys) and an old peer dropping the key.
- [x] C9 (S): `LaneRunner.Project` and the strip math as pure functions. Verify: tests (nearer = larger, lanes symmetric).
- [x] C10 (L): `UI/LaneRunnerView.lua`: track, runner model from behind (a ModelView view), obstacles and coins by depth with frame levels,
  chaser, HUD (distance, gold, cap state, stake target), start/stake controls, result line; input per R1; pauses while
  hidden. Verify: IN-GAME screenshots by the user; no blocked-action lines in the debug log.
- [x] C11 (S): Games tab: entry with icon, distance board, feed, busy lock while running. Verify: IN-GAME.
- [x] C12 (S): locale strings enUS/deDE; comment audit clean. Verify: `luajit tests/run.lua` incl. locale tests.
- [ ] C13 (M): verify.md rows, doc.md, README, CHANGELOG, `docs/status.md`; second member for the guild board.
  Verify: MULTI-CLIENT evidence from the user.
- [ ] C14 (S): remove or keep `/ggd lane` (dev-only, never in the live build); decide with the user.

## Review Focus
1. RF1: combat starts mid-run -> no blocked keyboard calls; the run keeps the keys it already has or pauses. Pinned by: C10
2. RF2: daily cap reached mid-run -> later coins pay 0 and are shown stripped; the day's total never exceeds the cap. Pinned by: C6
3. RF3: /reload or logout during a staked run -> the stake is booked lost at the next login, exactly once. Pinned by: C7
4. RF4: low frame rate or a hitch -> fixed tick and the frame cut; no passing through a train or barrier. Pinned by: C3, C5
5. RF5: companion model not loaded or very large -> the ModelView `fallback` icon; hitboxes never depend on the model size. Pinned by: C10
6. RF6: a peer sends a bad `lanes` section -> dropped alone, the rest of the record stays. Pinned by: C8
7. RF7: an unfair course (all three lanes blocked with no ramp) -> impossible by construction. Pinned by: C4

## Cross-cutting checklist
- [x] Protocol: additive minor bump 1.9 -> 1.10 (new optional sections `lanes` and `dash`); older peers drop the unknown keys (allow-list copy).
- [x] Stored data: `Store.SCHEMA` stays 3: new `db.lanes` and a `db.ui` pending mark are created on demand (like `db.runner`); `SanitizePersisted` cleans them.
- [x] Trust model: the peer section is copied through an allow-list with integer ranges (as `Runner.SanitizeSection`); no peer strings displayed besides member names (escaped as today).
- [x] Localization: game name and UI text through the locale (enUS, deDE); only numbers stored and sent.
- [x] Load order: `Core\Minigames\LaneRunner.lua` after `Runner.lua`; `UI\LaneRunnerView.lua` after `RunnerView.lua`; re-run `tools/deploy.ps1` and restart the client.
- [x] Packaging: no new textures planned (game models and existing textures); if a texture is added it goes to `UI/Textures` (power of two); `features/` stays excluded.
- [x] Tests: `tests/test_lanerunner.lua` (C3-C9 cases); the comment audit; `tests/test_load.lua` with the new TOC.
- [x] Docs: README, CHANGELOG, `docs/status.md`, `docs/protocol.md`, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-11-28: Name "Survivor Dash" (user; kept next to Survivor and Companion Dash, confirmed). WoW theme; no names or art of the original game.
- 2026-11-28: Runner is the active companion (user).
- 2026-11-28: Rendering A + B: strip track plus 3D objects (user), refined by the probe below.
- 2026-11-28: Art: mostly in-game models; sprite sheets made automatically if needed; the user can give Blender access (user).
- 2026-11-28: Heights: jump vertically onto trains and run up ramps (user). Jump/roll are vertical moves at the runner's depth, not zoom.
- 2026-11-28: Rules: 3 lanes, blocking trains, low/high barriers, ramps to roofs, stumble/chaser (user: "all").
- 2026-11-28: Pickups: gold only, as the reward through the daily cap; gold above the cap is collected but stripped (user).
- 2026-11-28: Controls: WASD while the window has focus (user).
- 2026-11-28: Guild: best distance in the guild section and a daily seeded course (user).
- 2026-11-28: Process: technical base confirmed -> plan -> new session builds from the actual implementation (user).
- 2026-11-28: Rendering split from the probe: strip track; companion and creatures as Companion Dash model frames placed
  by projection and sized by depth; props as actors or model frames (C2); depth order by frame level; actors always behind.
- 2026-11-28: Props are in-game models only, picked from the community listfile (user: "only ingame models", "check
  online for fitting models"); probe first, then the game (user). Choice: one ModelScene (true depth among props, cheap)
  rather than a model frame per prop; the runner and Hogger stay model frames above it.
- 2026-11-28: Models through the shared model view (057, `UI/ModelView.lua`) instead of `CompanionModel`: Survivor
  Dash reuses its load, pose, fallback and journal logic; a missing piece (e.g. a file id load for props) is added to
  ModelView, not to the view file (user).
- 2026-11-28: Money: both modes: free play gold (own cap) plus an optional stake on a target distance (user).
- 2026-11-28: Gold cap: its own daily cap, independent of Companion Dash; stake wins still go through the casino daily win limit (user).

## Open questions
- none for phase C start; C2 (prop models) and C14 (keep the probe) need the user later.
