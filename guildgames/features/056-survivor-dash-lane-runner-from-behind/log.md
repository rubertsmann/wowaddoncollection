# 056 Survivor Dash (lane runner from behind): log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-11-28 12:08 | PLAN | Feature created
- Did: scaffolded `features/056-survivor-dash-lane-runner-from-behind/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-11-28 12:10 | PLAN | Research, user answers, spec draft
- Did: researched UI limits (`evidence/research.md`); asked 10 questions; recorded the answers in spec.md Decisions;
  split the work in phases A (technical base) -> B (plan) -> C (build in a new session)
- Result: spec.md drafted; R*, Design and Tasks after A are drafts until the probe results are in
- Evidence: spec.md Decisions (11 entries), Open questions (3)
- Next: A2 probe

## 2026-11-28 12:10 | BUILD | A2 dev probe /ggd lane
- Did: `UI/DevProbe.lua` gets `DevProbe.LaneProbe` and the dev command `/ggd lane`: API inventory (texture, frame,
  ModelScene, actor, model methods), a 48-strip track with hills, curve, lanes and corner offsets, a ModelScene with
  three actors (player, active companion) walking toward the camera, a frozen-animation model, frame rates
- Result: offline suite and comment audit clean; not yet run in game
- Evidence: `luajit tests/run.lua` -> "237 passed, 0 failed"; comment audit -> "67 files, 4733 comments, 0 findings"
- Next: BLOCKED on the user (A3)

## 2026-11-28 12:10 | BLOCKED | A3 probe in game
- Needs from the user: no TOC change, so `/reload` in the dev client is enough; then `/ggd lane`, wait ~14 s, send every
  "lane L1..L5" chat line and one screenshot of the 520 x 300 window taken while it runs; answer the 3 open questions in spec.md
- Next: write `evidence/probe-results.md`, decide A4/A5, then phase B (rewrite R*, Design, Tasks)

## 2026-11-28 12:20 | VERIFY | A3 first look in game (user report, no chat lines yet)
- Did: user ran `/ggd lane`; changed the probe so every lane line is also stored in the debug lines (SavedVariables)
- Result: user saw "tauren walking to me" (ModelScene actors with the player model move toward the camera: 3D scene
  and depth work), "a bending waving road" (strip track with curve and hills works) and "a tauren facing me on the
  bottom left" (the frozen-animation model). Companion actor not reported: either no display id or the load failed (L3)
- Evidence: user message only (IN-GAME, visual); `luajit tests/run.lua` -> "237 passed, 0 failed"
- Next: BLOCKED on the user: `/reload`, `/ggd lane`, wait for "lane probe: done", `/reload`; then read the lane lines
  from `WTF/Account/<account>/SavedVariables/GuildGames-Dev.lua` (area devProbe.lane) into `evidence/probe-results.md`

## 2026-11-28 12:30 | VERIFY | A3 probe results read from disk
- Did: read the `devProbe.lane` lines from the dev SavedVariables file; wrote `evidence/probe-results.md`; added L6
  (companion model via its model file id) to the probe
- Result: every API present; strip track, ModelScene depth, FreezeAnimation and Screenshot work; 0.5 ms draw per frame,
  no frame rate loss. Gap: companions have no display id on Forever, so the companion was not shown as an actor
- Evidence: `evidence/probe-results.md`; user: "still standing", "multiple tauren no pet", "looks fine";
  `luajit tests/run.lua` -> "237 passed, 0 failed"
- Next: BLOCKED on the user: `/reload`, `/ggd lane`, wait for "done", `/reload`, report whether the middle walker is the
  companion with the right colours; answer the 3 open questions in spec.md. Then A4/A5 decisions and phase B

## 2026-11-28 12:40 | DEVIATION | Companion as a model frame over the scene, not an actor
- Did: L6 via model file id gave an untextured model (user: "unmeshed model walking towards me"): a bare model file has
  no creature skin. Replaced L6 with the Companion Dash path (`CompanionModel.Create/Load/Play`, `SetCreature(npc)`):
  a runner frame seen from behind in the middle lane, and a second frame walking toward the camera, both placed with
  `Project3DPointTo2D` and sized by depth
- Result: offline suite and comment audit clean; not yet run in game
- Evidence: `luajit tests/run.lua` -> "237 passed, 0 failed"; comment audit -> "0 findings"
- Next: BLOCKED on the user: `/reload`, `/ggd lane`; check the companion is textured, seen from behind, and the walker grows
  smoothly and stays on its lane; `/reload` so the lines are saved

## 2026-11-28 12:50 | VERIFY | A3/A4 closed: technical base confirmed
- Did: user ran the reworked L6; recorded the result in `evidence/probe-results.md`; rendering split in spec.md Decisions
- Result: companion via `CompanionModel` model frames is textured and scales by depth; model frames always draw over the
  scene (depth order by frame level). Phase A closed except A5 (sprite capture), moved to phase C if needed
- Evidence: user: "the model is visible textured and the hitbox scales ontop of most things"
- Next: open questions (money modes, name, own gold cap), then phase B: rewrite R*, Design, Tasks C* in spec.md

## 2026-11-28 13:00 | DECISION | Open questions answered
- Did: asked the 3 open questions
- Result: money: both modes (free play gold + optional stake); name: keep "Survivor Dash"; gold cap: its own
- Evidence: spec.md Decisions (last two entries)
- Next: phase B plan

## 2026-11-28 13:00 | PLAN | Phase B: plan written
- Did: rewrote spec.md: R1-R12, Design (rendering split, files, data, game key `lanes`), tasks C1-C14, Review Focus
  RF1-RF7, cross-cutting checklist answered (protocol 1.10 additive, schema stays 3)
- Result: plan ready for a fresh session; nothing of phase C is built
- Evidence: spec.md
- Next: user review of the plan; then a NEW session starts with C1 (read the actual code of Runner, RunnerView, Survivor,
  Games, Wallet, GamesTab, protocol.md and correct the Design), then C2 (prop models in game)

## 2026-11-28 14:00 | DEVIATION | Models through the shared model view (057)
- Did: spec.md Design, C2, C10, RF5 and Decisions: runner, creatures and model-frame props use `addon.ModelView` views
  (feature 057) instead of the probe's `CompanionModel` path, which no longer exists; anything missing (a model file id
  load for props) goes into `UI/ModelView.lua`
- Result: plan only, nothing built
- Evidence: spec.md; `UI/ModelView.lua`; `UI/RunnerView.lua` (runner and monster views)
- Next: C1 as planned; read `UI/ModelView.lua` and `features/057-shared-model-view/doc.md` with it

## 2026-11-28 14:26 | DEVIATION | C1 actual code read; Design corrected
- Did: read `Core/Minigames/Runner.lua`, `UI/RunnerView.lua`, `UI/ModelView.lua`, `Core/Minigames/Survivor.lua`
  (Begin/Settle/ResolvePending), `Core/Data/Games.lua` (KINDS, STORED, Sanitize, RecordPlay, SetSection),
  `Core/Data/Wallet.lua` (Earn, BookCasino, PendingStake), `UI/GamesTab.lua`, `Core/View/Model.lua` (StakeWarning),
  `tests/run.lua`, `tests/test_load.lua`. User goal (2026-11-28): "implement till every feature is ready and i can test
  it, do in another branch" -> branch `feature/survivor-dash` (from `feature/model-display`, it needs ModelView)
- Result: corrections in spec.md Design: (1) two record fields, `lanes` (distances) and `dash` (staked plays, casino
  section): one field cannot be both; (2) the pending stake counts in `Wallet.PendingStake` and so in
  `Games.RunRefusal`; (3) props drawn as textures in the first build, C2 (game models, needs the user) later
- Evidence: spec.md Design; baseline `luajit tests/run.lua` -> "255 passed, 0 failed"
- Next: C3-C9 in `Core/Minigames/LaneRunner.lua` with `tests/test_lanerunner.lua`

## 2026-11-28 14:45 | BUILD | C3-C9 core, C10 view, C11 Games tab, C12 locale
- Did: `Core/Minigames/LaneRunner.lua` (course rows from a seed, daily seed, lanes, jump/roll/fast fall, ramps and
  roofs, head-on crash vs side stumble, stumble window and chaser state, oncoming trains, coins and their own cap, stake
  Begin/Finish/ResolvePending, local state, guild section, SanitizePersisted, Project); wiring in `Core/Data/Games.lua`
  (KINDS/STORED `dash`, `lanes` sanitized alone, SetSection), `Core/Data/Wallet.lua` (CASINO_GAMES, PendingStake),
  `Core/Data/Store.lua`, `Core/Game/Events.lua` (login resolve, module check), `Core/View/Model.lua` (stake warning,
  "run" refusal text), `Core/Base/Init.lua` (protocol 1.10), `GuildGames.toc`, `tests/run.lua`;
  `UI/LaneRunnerView.lua` (strip track, textures by depth, runner and Hogger as ModelView views, HUD, target/stake,
  input); `UI/Helpers.lua` keyboard helpers now shared with `UI/RunnerView.lua`; `UI/GamesTab.lua` (switch entry,
  icon, busy lock, distance board and feed via `Runner.BoardRows/FeedRows(..., field)`); deDE strings;
  `tests/test_lanerunner.lua` (18 tests), `tests/test_games_ui.lua` (combat test), `tests/test_load.lua` (free and staked
  run through the whole TOC); README, CHANGELOG (Unreleased), `docs/protocol.md` (also its stale 1.5 header);
  `tools/deploy.ps1` run (dev TOC regenerated)
- Result: every C3-C12 behaviour is covered offline; the test pilot survives 1500 m on 6 daily courses (it reaches
  about 4100 m on day 0 before its own simple rules fail, not the course). Note: `docs/status.md` does not exist in
  guildgames, so nothing was written there
- Evidence: `luajit tests/run.lua` -> "274 passed, 0 failed" (comment audit included)
- Next: commit on `feature/survivor-dash`; BLOCKED on the user: restart the game, run the in-game checklist in
  verify.md; then C2 (prop models), C13 (second member), C14 (keep the probe?)

## 2026-11-28 17:53 | BUILD | C2 game models for trains, ramps and barriers
- Did: picked original-game doodads from the community listfile (wowdev/wow-listfile): Deeprun Tram car 197751, wooden
  stairs 198670, excavation barrier 197348, barrier plank 197337 + pole 197344 (more candidates in the probe);
  `UI/ModelView.lua` prop scene (`NewScene`, `FitProp`, `CalibrateScene`, `SceneReady`, `ScenePut`, `PropSize`);
  `Core/Minigames/LaneRunner.lua` `CameraPoint` (`Project` uses it); `UI/LaneRunnerView.lua` draws obstacles from the
  models (textures until drawn), hides coins behind train models, fog in the sky colour; `UI/DevProbe.lua`
  `/ggd lane props` (L7: every candidate fitted and turning, a placement check) and `/ggd lane flat`; model lint now
  also lists the actor methods; 4 new tests (FitProp, calibration and placement through a fake pinhole scene, no scene)
- Result: offline green; unknown until in game: are doodads textured on actors, does SetScale move the position
  (`ModelView.ACTOR_SCALES_POSITION`), which way the stairs rise
- Evidence: `luajit tests/run.lua` -> "278 passed, 0 failed"
- Next: BLOCKED on the user: `/reload`, `/ggd lane props` (screenshot, which models look right, the carts check), then a
  run (models in place, sizes, depth order); adjust PROPS / the flag from the answers

## 2026-11-28 18:20 | DEVIATION | C2 one shared scene does not sort its models
- Did: user report (in game): "props is really hard in sorting the layers zfighting constantly ... the switch when moving
  behind is not happening same as the layering when multiple models are next to each other and the orientation of the
  models is also broken"; flat textures fine. Journal: scene calibrated (field of view 2.51, +y left), boxes drawn,
  excavation barrier 197348 is a 2.6 x 12.3 x 29.6 wall (squeezed to 1 m: wrong pick). Changed `UI/LaneRunnerView.lua`:
  a loader scene (loads, never shows) plus a pool of 36 scenes, one per model piece (tram car, stairs, fence, plank,
  pole), each ordered by its near end through the frame level like the textures and coins; no actor fades any more
  (the fog fades distant pieces); coins on a roof sort above their train; low barrier now 190659 Westfall fence.
  `/ggd lane props` cells stand still (yaw 0, the game camera's view) and turn a quarter per click
- Result: offline green; sorting and orientation need the user's eyes again
- Evidence: `luajit tests/run.lua` -> "278 passed, 0 failed"
- Next: BLOCKED on the user: `/reload`, a run with models (sorting), `/ggd lane props` with a screenshot (Print Screen,
  read from the game's Screenshots folder); per wrong model: which yaw in the probe looks right

## 2026-11-28 18:45 | TEST | C2 dev scenes to see the sorting and the sizes
- Did: user report: "sorting still broken and the obstacles are scoped incorrectly"; asked for a test scene showing
  in front / behind / next to and elevations one after another. Added `/ggd lane scenes` (`UI/DevProbe.lua`): 14
  hand-made scenes (trains side by side and staggered, runner beside a train, on a roof, jumping, rolling, ramp into a
  train, barrier before a train, oncoming train, coins before/on/behind a train, far rows, a passed train, mixed
  barriers), each drawn frozen by the game's view (`LaneRunnerView.ShowScene`, `PreloadProps`) 3 s with models and 3 s
  flat, a `Screenshot()` each, and every model piece and coin journaled as "lane L8" (frame level, camera-space point,
  fitted size, field of view); `tests/test_load.lua` draws one scene through the whole TOC
- Result: offline green
- Evidence: `luajit tests/run.lua` -> "278 passed, 0 failed"
- Next: BLOCKED on the user: `/reload`, `/ggd lane scenes` (about 95 s), `/reload` again (saves the L8 lines); then
  read the screenshots in `_forever_/Screenshots` and the L8 lines in the dev SavedVariables

## 2026-11-28 19:05 | VERIFY | C2 dev scenes read: the client scales an actor's position
- Did: read the 28 screenshots of `/ggd lane scenes` (`_forever_/Screenshots/WoWScrnShot_112826_1808*` to `_1810*`,
  cropped to the play area, models next to flat) and the L8 lines. Every model stands about 1/scale (about 5x) too near
  and pulled into the middle: S1 a train at 8 m fills the lower screen, S2/S3 three lanes pile up in one, S4/S5/S9 the
  models cover the runner. The journaled camera-space points are right (fwd 21 m, scale 0.184), so the client
  multiplies `SetPosition` by the actor's scale. Order by frame level holds where the geometry is right (S11: the coin at
  4 m, level 71, lies over the train). Fix: `ModelView.ACTOR_SCALES_POSITION = true` (position divided by the scale);
  the test fake now scales positions like the client. S14 shots missed the play area (window moved)
- Result: offline green
- Evidence: `luajit tests/run.lua` -> "278 passed, 0 failed"
- Next: BLOCKED on the user: `/reload`, `/ggd lane scenes` again (do not move the window), `/reload`; read the new shots

## 2026-11-28 19:25 | VERIFY | C2 second scene run: placement and order right, quarter turns off
- Did: read `/ggd lane scenes` shots `WoWScrnShot_112826_181232` to `_181353` (models next to flat). Trains stand in
  their lanes at the right distance and size (S1, S3, S4), the runner is in front of a train beside it (S4) and of a
  barrier ahead (S7), the high barrier (plank on poles, no turn) matches the flat one. Off: the Westfall fence (box 4.3
  long along x, turned a quarter) stands about 0.7 m too far left (S6, journaled right 0.43; hidden behind the runner in
  S14), so the client turns the other way than the centring assumed: `ModelView.YAW_SIGN = -1`; the drawn journal now
  carries the whole box. Looks: the Deeprun Tram car is an open frame with a claw on top (reads as a machine, not a
  train car); the wooden stairs are a small pallet (2.7 x 3.6 x 2.5, capped by the width to about 3 m long, not 9)
- Result: offline green; placement/order fixed except quarter-turned models (fix unverified)
- Evidence: `luajit tests/run.lua` -> "278 passed, 0 failed"
- Next: BLOCKED on the user: rerun the scenes (fence centred?) and pick the train and ramp models (`/ggd lane props`)

## 2026-11-28 19:40 | DECISION | C2 a bench to jump, a raised gate to duck under
- Did: user, after a run with models: "looks better and works better", but "the ducking one ... needs to be a gate or
  something" and "the fence is only half rendered use a bench or something like that". Low barrier now the inn bench
  198012; high barrier a Duskwood iron gate segment 189492 hanging from 1.0 to 3.0 m between two gateposts 189491.
  `/ggd lane props` candidates now: benches (inn, Ironforge, Duskwood), gate segment, gatepost, Duskwood gate, centaur
  arch, Elwynn log, Westfall wagon and gypsy wagon (train candidates), gnome rocket cart
- Result: offline green
- Evidence: `luajit tests/run.lua` -> "278 passed, 0 failed"
- Next: BLOCKED on the user: `/reload`, a run (bench, gate), optionally `/ggd lane props` for the train pick

## 2026-11-28 19:55 | DECISION | C2 the duck barrier becomes a laser gate
- Did: user: "looks way better maybe you find anything else for ducking more like a laser gate or effect?". High barrier
  now the Zul'Gurub force field 190680 (1.0 to 3.0 m between the two gateposts), with the iron gate 189492 as the
  fallback when the force field is not drawn within 5 s (`files` list per part, `PROP_LOAD_SECONDS`). Probe candidates
  added: the force field, arcane lightning 165586/165587/165588, goblin weather machine lightning 166248, Zul'Gurub
  lightning 190694 (spell effects: may report no box)
- Result: offline green
- Evidence: `luajit tests/run.lua` -> "278 passed, 0 failed"
- Next: BLOCKED on the user: `/reload`, a run (laser gate), `/ggd lane props` for the beams


## 2026-11-28 19:38 | BUILD | C2 models follow the bend
- Did: in game the stairs (one long ramp model) turned against the curve: every model was put unturned while the lane
  bends in camera space. `LaneRunner.CameraHeading(distance, depth)` (Core/Minigames/LaneRunner.lua) gives the lane's
  slope (right per meter ahead, the derivative of CameraPoint); `ModelView.ScenePut` takes it as `heading` and adds
  YAW_SIGN * atan(lateral * (heading + shift x)) to the yaw; LaneRunnerView passes it for every piece (train cars too)
- Result: offline green; tests: heading equals the numeric slope of CameraPoint, a put on a bend turns +x along the lane
  and keeps the bottom middle on the point
- Evidence: `luajit tests/run.lua` -> "279 passed, 0 failed"
- Next: BLOCKED on the user: `/reload`, a run with a ramp on a bend; if it now turns twice as far the wrong way,
  YAW_SIGN is the sign to flip

## 2026-11-28 19:41 | DEVIATION | C2 the bend turning taken out again
- Did: reverted the 19:38 build (`LaneRunner.CameraHeading`, the `heading` argument of `ModelView.ScenePut` and their
  two tests); models are put unturned again, as in a9e51a5. The ramp on a bend is still open
- Result: offline green
- Evidence: `luajit tests/run.lua` -> "278 passed, 0 failed"
- Next: BLOCKED on the user: `/reload`, a run (laser gate, bench); model swaps and reviews via the
  `guildgames-prop-models` skill

## 2026-11-28 19:44 | VERIFY | C2 models accepted
- Did: user: "the train and ramp models look fine" (Deeprun Tram car 197751, wooden stairs 198670); bench and gate
  accepted earlier ("looks way better"). C2 ticked; verify.md C2 look IN-GAME; doc.md names the models
- Result: C2 done; the force field look (laser gate) not confirmed separately
- Evidence: user messages in this session
- Next: merge feature/survivor-dash into master (user asked); open: C13 (a second guild member), C14 (probe), the
  pool tooltip text

## 2026-12-03 18:15 | DOC | status after release
- Did: doc.md, spec.md and INDEX say released in 0.17.0 (commit 4630a85); the branch note is gone (the branch is merged)
- Result: status stays verifying until the in-game check
- Evidence: CHANGELOG "## 0.17.0 (2026-11-29, ...)"
- Next: the in-game checklist in verify.md
