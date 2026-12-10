# 094 Companion duels: battle view: spec

- Status: done
- Created: 2026-12-09
- Target version: 1.5.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)
- Depends on: 090, 091 T1-T4 (session core and test modes), 093.

## Goal
The duel scene: my companion from behind, the opponent's from the front, whose turn it is, and a menu with Attack,
Items, Switch and End fight; a short victory or defeat message at the end.

## Requirements
- R1: A movable frame (about 560 x 400, centre of the screen, own frame, independent of the main window) in the
  addon's dark panel style (the arena and team dialog frames and fonts, no platforms) with a scene: the opponent's
  active companion top right facing the camera, mine bottom left seen from behind (`ModelView` views with the `actor` preset, facing `ModelView.FACING.camera` /
  `ModelView.FACING.behind`, journal area `duel`).
- R2: Intro (about 2 s): both models slide in from their side, then "<name> sends out <nick>!" / "Go, <nick>!".
- R3: Each side shows name (nickname, species on hover), arena level (fighter `al`), a health bar with numbers, stage arrows for
  attack/defense (+1..+3 / -1..-3) and a shield mark while blocked.
- R4: A turn banner: "Your turn" / "<name>'s turn" with a countdown ring (60 s) that turns red and ticks once a second in
  the last 10 s (`Api.PlaySoundNamed({ "UI_BATTLEGROUND_COUNTDOWN_TIMER", "IG_MINIMAP_ZOOM_IN" })`, silent if neither exists), "Choose a companion" after a faint.
- R5: The action menu (only on my turn): Attack (opens the move list of the active duelist: `Duel.Active(state, side).moves`,
  icon, name, tooltip from the `DuelMoves.MOVES` entry; a move `Duel.Refusal` refuses is greyed with the reason), Items (095; greyed with "No battle items" until then), Switch (the team list: health,
  fainted ones greyed, the active one disabled), End fight (confirm -> forfeit).
- R6: Events from `Duel.Apply` play in order, one handler per event kind (`k`):
  `move`/`item` banner line "<nick> uses <move>" + the user's `attack` pose (`cast` for non-damage moves); `hit` the
  target's `hurt` pose and a floating red number (`critical` pose when the hit takes 30%+ of its maximum); `block`
  a shield glow; `boost` an up/down arrow glow and the stage arrows; `heal` a floating green number; `revive` a green
  number on the team list; `faint` `ModelView.Die`; `switch` slide out, slide in (+ "<name> sends out <nick>!" for
  the opponent); `win` starts R7. An unknown kind (newer effects, 096) shows its `Model.DuelEventText` line only. Animations always play in full (no skip; about
  1.2 s per hit). The next input waits until the playback is over; the opponent's turn plays the same way when their action arrives.
- R7: End: "Victory!" or "Defeat" (or "Draw" / "Duel cancelled: <reason>" with one text per 091 `why` and the engine's
  `turns`: "turn limit reached") for 5 s over the scene, the winner's model plays `ModelView.Emote(view, "pet")` (68 EmoteCheer first), then the frame closes. Only the two players see it. No board,
  no stored result (journal line only).
- R8: Closing the frame mid-duel asks "Forfeit the duel?"; Escape does not forfeit by accident.
- R9: Every 3D model through `UI/ModelView.lua` (tests/test_model_view.lua guard). Before the first duel view, the
  model views are normalized (T0), so 094, 095 and 097 use the same building blocks and add no setup of their own:
  - a second preset `actor` for creatures inside a game scene (pad 1.8, no turn, no zoom, `quietPoses`); the
    Runner, Lane Runner and Survivor Arena views use it (Survivor keeps its own pad only if a test shows 1.8 cuts it).
  - `ModelView.FACING = { camera = 0, behind = math.pi, right = math.pi / 2, left = -math.pi / 2 }`; the callers'
    own facing constants go (`RUNNER_FACING`, `MONSTER_FACING`, `BEHIND_FACING`, the Survivor offsets build on it).
  - every view names a journal `area` (`caught.model.<area>`); outside `UI/DevProbe.lua` a view without one is a
    test failure. New areas: `runner`, `runnerMonster`, `laneChaser`, `survivor`, `duel`, `abilities`.
  - the `portrait` preset gets a default fallback icon (the creature's type icon when known, else a paw), so a model
    that never renders still shows something in every portrait view.
  - one round portrait helper `PetView.Portrait(parent, size, options)` -> `{ frame, disc, ring, view }` (disc,
    ring and a `portrait` view, as the team dialog card builds it today); `UI/TeamDialog.lua` uses it, 095's
    target pick and 097's Abilities view use it.
- R10: The view only draws the session (`Observe`) and submits for the `local` seat (091 R11); it never knows whether
  the other side is a player, a bot or me. In `both` mode side A stays at the bottom, the menu acts for the side whose
  turn it is and the banner reads "Side B: choose" (no countdown sound for a bot's turn in `watch`).

- R11: Clean UI (`docs/ui-rules.md`). `DuelView.Layout(state)` returns the rects of four layers:
  - scene: the two model areas and the effects area; the HUD never covers a model area.
  - HUD: per side a plate beside its model (name in a fixed one-line box, truncated; level badge; health bar with the
    numbers inside the bar; stage arrows and status icons in one icon row of fixed slots; shield icon).
  - menu: four 36 px icon buttons (sword Attack, bag Items, arrows Switch, white flag End fight; names in tooltips)
    and the move list as 4 cards (2 x 2: ability icon, name truncated, element icon, cooldown clock badge).
  - modal: the result (one big icon: trophy, broken shield, two crossed flags for a draw, grey ✗ for cancelled, with
    one word) and the forfeit confirm (stays text, R8).
  Turn: an arrow and glow on the plate of the side to act plus the countdown ring; no "Your turn" text (`both`
  mode: an A/B badge on the ring). "<nick> uses <move>" becomes the move's icon popping above the user (Pulse); the
  sentence goes to the journal. The overlap test covers 1 vs 1, 6 vs 6, 0-4 moves, the longest nickname, all status
  icons at once.
- R12: Every move, ability and battle item animates, with particles, from a pure plan:
  `Model.DuelEffectPlan(event, entry)` -> timed steps `{ at, kind, target, ... }` built from the move's element and
  effect list (no per-ability code), played with `UI/Animate.lua` helpers and `ModelView` poses:
  - cast (0-0.3 s): the user's `attack` pose for physical damage, `cast` otherwise, and a Burst in the element colour
    at the user.
  - travel (0.3-0.6 s): non-physical damage sends a 16 px projectile in the element colour from user to target with a
    trail of small bursts; physical damage lunges the user's model 20 px toward the target and back.
  - impact: Burst (14-20 particles) + Ring at the target, `hurt` pose, a 3 px Shake of the target area, the floating
    number; a hit that takes 30%+ of its maximum: `critical` pose, double burst and a scene Flash. Block: Clash and a
    shield ring. Miss: `dodge` pose, a grey puff, a miss icon.
  - stages: rising gold (up) or sinking blue (down) arrow particles; heal: green sparks rising + green number;
    revive: a gold ring and `ModelView.Revive`; faint: `ModelView.Die` and a grey dust burst.
  - statuses (096): burn embers, poison green bubbles, bleed red drops, decay grey motes (ticking at turn start);
    sleep: rising "z" FloatText; stun: circling stars; shield: a ring around the model while it lasts; field: an edge
    glow of the scene in the element colour while it lasts.
  - legendary abilities: the signature variant: double particles, a scene Flash, the travel 0.2 s slower.
  - colours: physical white-grey, fire orange, frost light blue, nature green, arcane purple, shadow dark violet,
    holy gold, storm cyan-white.
  - limits: a plan lasts at most 1.2 s per hit (+0.35 s per extra hit of a multi hit); all effects stay in the scene
    layer, clipped to it (R11); at most 80 live particles in the frame (pool). Option "Battle effects: full / reduced"
    (local `caught.duelEffects`, absent = full; reduced = poses, numbers and icons, no particles).
## Non-goals
- Battle backgrounds per zone, sounds beyond existing UI sounds, a visible duel board.

## Design
- Files touched (T0): `UI/ModelView.lua` (`actor` preset, `FACING`, portrait fallback), `UI/PetView.lua`
  (`Portrait`), `UI/TeamDialog.lua`, `UI/RunnerView.lua`, `UI/LaneRunnerView.lua`, `UI/SurvivorArena.lua` (presets,
  facings, areas), `tests/test_model_view.lua`, `docs/coding-conventions.md` ("3D models": presets, facings, area,
  portrait helper).
- Files touched: `UI/DuelView.lua` (new: `DuelView.Layout`, frame, scene, plates, ring, menu, cards, switch slots,
  forfeit confirm, result, event playback queue with the particle budget); `Core/View/DuelModel.lua` (new, pure, adds
  to `addon.Model`: `DuelSideRow`, `DuelIconText`, `DuelTurn`, `DuelRingState`, `DuelRefusalText`, `DuelEventText`,
  `DuelEnd`, `DuelEffectPlan`, `DuelPlanContexts`, `DuelBottomSide`; escaped names); `UI/Animate.lua` reused as it
  is; `UI/AzeCaughtOptions.lua` ("Battle effects: full / reduced"); `UI/DuelDev.lua` (header); TOCs;
  `Locales/deDE.lua`; `tests/test_duel_view_model.lua`, `tests/test_load.lua` (layout over every state, the flow),
  `tests/run.lua` (pure file list); README and CHANGELOG (the duels, 090-094).
- Playback: `DUEL_ACTION` queues `{ events, state after }`; `DuelView.Update(now)` (the frame's OnUpdate) plays each
  event's plan step by step (`DuelView.RunStep`), then the shown state becomes the queued state; input
  (`DuelView.CanAct`) only when the queue is empty, no plan plays and no dialog is open. The intro is two `enter`
  events at the queue's front. The end waits for the queue.
- Data shape change: none. Message shape change: none.

## Tasks
- [x] T0 (M, before T2): model view normalization (R9). Verify: test_model_view "every preset is complete",
  "facings are named", "every view outside the dev probe names an area", "portrait views fall back to an icon",
  "PetView.Portrait builds disc, ring and view"; the guard test still passes; in-game Runner, Lane Runner, Survivor,
  arena team dialog and AZEcaught views look as before (screenshots before/after).
- [ ] T10 (S, optional cleanup): `RUNNER_ICON` and `DISC_TEXTURE` shared instead of defined per file; the `/gg model`
  dev view moves from `Core/Game/Catcher.lua` to `UI/DevProbe.lua`. Verify: test_load, test_model_view.
- [x] T1 (S): pure rows/texts in Model (health text, stage arrows, banner text, event texts). Verify: test_duel_view_model.
- [x] T2 (M): frame + two ModelViews (`actor` preset, `FACING.behind` / `FACING.camera`, area `duel`), bars, banner. Verify: `/ggd duel bot` screenshot.
- [x] T3 (M): intro animation. Verify: in-game step 1.
- [x] T4 (M): action menu + move list + switch list + end-fight confirm. Verify: in-game steps 2-4.
- [x] T5 (L): event playback queue (input locked during playback, the opponent's turn too). Verify: in-game step 5, a full `/ggd duel watch` duel and a `/ggd duel both` duel.
- [x] T6 (S): end message and close; forfeit on close. Verify: in-game steps 6-7.
- [x] T7 (M, do before T2: every widget is placed from it): `DuelView.Layout` + overlap test for every state (R11). Verify: test_load "duel view does not overlap".
- [x] T8 (M): `Model.DuelEffectPlan` (pure) for every engine event kind, base move, battle item and catalog effect type. Verify: test_duel_view_model "every event and effect has a plan", "plans stay within 1.2 s per hit", "legendary plans are the signature variant".
- [x] T9 (L): playback of the plans with particles, the pool and the reduced option. Verify: in-game `/ggd duel watch` screenshots/GIF per element; frame rate stays steady with 80 particles.

## Review Focus
1. RF1: a model that never renders (display id unknown) -> the fallback icon, the fight goes on. Pinned by: T0 (fallback), T2
2. RF2: two events arrive while an animation plays (fast opponent) -> queued, played in order, none dropped. Pinned by: T5
3. RF3: UI scale / window scale change mid-duel -> `ModelView.RefreshAll` frames both again. Pinned by: T2
4. RF4: a long nickname / species name -> truncated, not overflowing the bar. Pinned by: T1
5. RF5: `/reload` mid-duel -> no orphan frame, the duel ends as `left` on the other side (091). Pinned by: T6

## Cross-cutting checklist
- [ ] UI layout: `docs/ui-rules.md` (no overlap: layout rects + overlap test per state; icons first, text in tooltips).
- [x] Protocol: none. - [x] Stored data: none (the frame opens centred for every duel; a moved position is not saved).
- [ ] Trust model: peer names and nicknames escaped in Model.
- [ ] Localization: all texts via Text, deDE.
- [ ] 3D models: through `UI/ModelView.lua`, presets and facings from T0, area `duel`; guard test passes.
- [ ] Load order: DuelView after ModelView, Animate.
- [x] Packaging: n/a (textures: reuse existing `UI/Textures`).
- [ ] Tests: test_duel_view_model, test_model_view guard.
- [ ] Docs: README section with a screenshot, CHANGELOG, doc.md.

## Decisions
- 2026-12-09: own frame rather than a tab of the main window (the fight is started in the world, not from the window).

- 2026-12-09: user (UI questions): own movable frame.
- 2026-12-09: user (UI questions): the addon's dark panel style, not a classic monster-battle look.
- 2026-12-09: user (UI questions): Attack opens the four moves (with Back); main menu Attack / Items / Switch / End fight.
- 2026-12-09: user (UI questions): turn timer: ring, red with a tick sound in the last 10 s.
- 2026-12-09: user (UI questions): animations at normal pace, no skip.
- 2026-12-09: user (UI questions): the result shows only to the two players.
- 2026-12-10: move list from `Duel.Active(...).moves` (there is no `Duel.Moveset`); one handler per event kind with an
  unknown-kind fallback; poses from `ModelView.ANIMATION`; winner pose `pet`; tick sound named; position not saved.
- 2026-12-10: user: clean UI is a priority: nothing may overlap, not even a little; icons first, text in tooltips (`docs/ui-rules.md`). Battle view: four layers with an overlap test, icon menu and turn marker (R11); every move animates with particles from a pure plan by element and effect (R12); user: "add particle effect and animations when abilities are used".

- 2026-12-10: user: normalize the model views before the duel views are built: `actor` preset, named facings,
  an area on every view, a portrait fallback, one round portrait helper (R9, T0); small duplicates as optional T10.

- 2026-12-10: the pure part lives in a new `Core/View/DuelModel.lua` (adds to `addon.Model`) instead of the 1090-line
  `Model.lua`; the "Your turn" title is the ring's tooltip (R11: no turn text); the intro and switch lines ("sends
  out", "Go") show in a one-line caption right of the menu, the move sentence goes to the journal only (R11).
- 2026-12-10: T10 (shared `RUNNER_ICON`/`DISC_TEXTURE`, `/gg model` into DevProbe) left out: optional, no behaviour.
- 2026-12-10: Survivor keeps `pad = 2` (its top-down camera math is tuned to it; no in-game evidence that 1.8 fits).

## Open questions
- none
