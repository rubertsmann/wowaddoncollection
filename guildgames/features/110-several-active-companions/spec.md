# 110 Several active companions: spec

- Status: planned
- Created: 2026-12-11
- Target version: 1.6.0 or later (unreleased)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
The player can have several companions active at the same time. Each one's needs run, it can be cared for and it
can be trained. The minimal view shows them as one circle per companion, or as one circle with a carousel. The big
view always shows them as a carousel.

## Requirements
- R1: Up to `AzeCaught.MAXIMUM_ACTIVE` = 6 roster companions can be active at the same time (one duel team). At the
  limit, Activate is disabled and its tooltip says to rest one first; nothing is swapped on its own. An active companion can be made to rest on its own; the others stay active.
- R2: Every active companion lives: needs decay, sleep, hearts, streaks, starving and death. Each one runs on its own,
  as the single companion does today, at the same speed however many are active. A resting companion stays frozen (no change to the 037 rest rules).
- R3: One death removes only the companion that died. The other active companions are not affected.
- R4: Care actions (feed, water, pet, sleep) and care items always act on one named companion (its uid). This is the
  one whose circle or carousel page was used, never "the active one".
- R5: Every active companion can train at the same time: one training per companion, each with its own stat, cost,
  energy and timer. A training is cancelled (not refunded) only when its companion rests, is released or dies.
  Activating or resting another companion does not touch it. Finishing trainings are reported one by one.
- R6: Minimal view, option "one circle each": every active companion gets its own pet circle, with gauges, hearts and
  a training button. Each circle can be moved on its own and remembers its position. Only the first circle has the
  switch to the full window.
- R7: Minimal view, option "carousel" (the default for new and existing players): one circle. With more than one active companion it has a
  previous/next control (icons, tooltips) that switches which companion the circle shows. With one active companion
  the control is hidden.
- R8: The big view (the AzeCaught Companion view of the full window) always shows the active companions as a
  carousel: previous/next and one dot per companion. The page shown in the big view is the "shown companion"
  (`caught.shownID`). The minimal carousel and the big view always show the same companion: one shared `shownID`.
- R9: The games that play with one companion (arena, Companion Dash, Lane Runner, Survivor) use the shown companion
  (R8). The duel team pick opens with the active companions already picked (in carousel order); the player can still
  change the team.
- R10: A new catch becomes active at once only when no companion is active (as today). It does not fill free slots
  on its own.
- R11: The guild sees one companion per member, as today: my record's `c` is the active companion with the highest
  TLevel (`AzeCaught.CompanionLevel`; a tie goes to the earlier activated one). It does not follow the carousel.
  No new field, no protocol change.
- R12: Old saved data (one `activeID`) loads as a list of one. Damaged lists are cleaned: unknown uids, duplicates,
  entries past the limit and non-strings are dropped.
- R13: The weekly peak (`NotePeak`) counts the highest level among the active companions, not their sum.
- R14: The carousel lists the active companions in activation order (the order of `activeIDs`), in both views.
- R15: When a companion that is not shown has a critical or empty need, the carousel's previous/next control and its
  dot in the big view show a small pulsing red badge. The tooltip names the companion and the need. The carousel
  does not switch on its own.
- R16: "One circle each": each circle is moved on its own and keeps its own position. A newly activated companion's
  circle first appears to the right of the last circle (wrapping down at the screen edge, clamped to the screen).

## Non-goals
- No change to how one companion's needs, hearts, levels or the duel engine work.
- No "care for all" action: care stays one companion at a time.
- No reordering of the carousel by the player.
- No "follow me in the world" pet or nameplate changes.
- 111 (window stays open on map or death) is a separate feature.

## Design
- Data shape (character state, `Store.Character().caught`):
  - new `activeIDs: string[]` (ordered, at most MAXIMUM_ACTIVE), new `shownID: string|nil` (always one of activeIDs).
  - `active` / `activeID` stay, as a mirror of the shown companion, so `AzeCaught.Active()` callers and a downgrade to
    1.5.x still find a sensible single companion.
  - `Store.Character().caught.arena`: new `trainings: table<uid, { stat, done }>` replaces the single `training`.
    On load an old `training` moves into `trainings[training.uid]`. `training` stays written as a mirror of the
    shown companion's training, so a 1.5.x client still sees one valid training.
  - the pet view option `db.ui.petView.layout = "carousel"|"circles"`, and `db.ui.petView.circles[uid] = { left, top }`.
- `Core/Minigames/AzeCaught.lua` (changed):
  - `AzeCaught.ActiveList()` (ordered companions), `AzeCaught.Shown()` (the shown one = today's `Active()`, which
    stays as an alias), `AzeCaught.IsActive(uid)`.
  - `Select(id, now)` becomes `Activate(uid, now)` (refused "full" at the limit) plus `Rest(uid, now)`. `Select` stays
    as "make this the only active one" for the restore code and the dev commands.
  - `SetShown(uid)`, `CycleShown(step)` (wraps around).
  - `Tick` loops over `ActiveList()`. `die(companion)` takes the companion out of activeIDs only. If it was shown,
    the next one becomes shown.
  - `Care(action, myName, now)` gets `uid` (default: shown).
  - `Reconcile` and sanitize: the clean-up for R12.
  - `BuildSection`: `c` from the active companion with the highest TLevel (R11). The section shape is unchanged.
  - `NotePeak`: R13.
- `Core/Minigames/Arena.lua` (changed): `Train(companion, stat, ...)`, `TrainingOf(uid)`, `TrainingLeft(uid)`,
  `FinishTrainings()` (returns every finished one), `CancelTraining(uid)`, called from Rest/Release/death of that uid
  (R5). Sanitize: `trainings` checked per uid against the roster and the stat list, at most MAXIMUM_ACTIVE, plus the
  migration from `training`. Arena fights use `Shown()`.
- `Core/View/Model.lua` (changed): PetViewSettings learns `layout` and `circles`; the carousel badge state (which
  non-shown companions have a critical need) as a pure function for both views.
- `UI/PetView.lua` (changed): split today's single frame into a `PetCircle.New(uid)` factory (frame, gauges, hearts,
  training, tooltips; care via the circle's uid). The "carousel" layout = one circle plus the previous/next control.
  The "circles" layout = one circle per active uid, created on demand and hidden when the uid is no longer active.
  `CareTarget` per circle.
- `UI/AzeCaughtPanel.lua` (changed): the companion view gets the carousel (arrows next to the model, dots under it),
  and an "Activate" / "Rest" toggle in the roster instead of "Make companion". The roster rows mark every active one.
- `UI/AzeCaughtOptions.lua` (changed): the layout choice for the minimal view (two icon toggles with tooltips).
- `UI/RunnerView.lua`, `UI/LaneRunnerView.lua`, `UI/SurvivorArena.lua`, `UI/ArenaView.lua`, `UI/TeamDialog.lua`,
  `Core/Game/Catcher.lua` (changed): read `Shown()` / `ActiveList()` as R9 says. Most of them only need the rename.
- `Locales/deDE.lua`: new strings (Activate, Rest, "{n} of {max} active", carousel tooltips, layout option).
- Message shape: none (R11 keeps one `c`).
- Pure logic lives in `AzeCaught`, `Arena` and `Model`; no new WoW calls.

## Tasks
- [ ] T1 (M): data model: activeIDs/shownID, ActiveList/Shown/IsActive, Activate/Rest/SetShown/CycleShown,
  load/migrate/sanitize (R1, R12). Verify: test_azecaught_multi "migrates one activeID", "limit", "damaged list".
- [ ] T2 (M): Tick, death, starving and the peak over every active companion (R2, R3, R13). Verify: test "two decay
  in parallel", "one dies, the other lives", "peak = highest".
- [ ] T3 (M): care and care items by uid; one training per companion, migration from the single `training`, the
  1.5.x mirror (R4, R5). Verify: test "care hits the named one", "two trainings run and finish separately", "resting
  another keeps the training", "old training migrates", "damaged trainings dropped". Training button and ring per
  circle and per carousel page.
- [ ] T4 (S): guild section `c` = highest TLevel active (R11), carousel order and badge state in Model (R14, R15).
  Verify: test "c is the highest TLevel, not the shown one", "tie goes to the earlier activated", "badge for a
  non-shown critical companion, none for the shown one".
- [ ] T5 (M): big view carousel + Activate/Rest in the roster (R8, R1). Verify: test_load panel states; layout rects
  without overlap at 1, 2 and MAXIMUM_ACTIVE companions; in-game screenshot.
- [ ] T6 (L): pet view split into PetCircle + both layouts + options (R6, R7). Verify: test_load both layouts, overlap
  test per circle; in-game: move each circle, /reload keeps the positions.
- [ ] T7 (S): games and duel pick use Shown/ActiveList (R9); new catch rule (R10). Verify: tests for the game
  entry points, catch with 0 and 1 active.
- [ ] T8 (S): docs: README, CHANGELOG, doc.md, verify.md rows, skills that mention "the active companion".

## Review Focus (failure modes a happy-path test would miss)
1. RF1: the shown companion dies while the big view or the carousel shows it -> the next active one becomes shown, no
   nil index, and the views redraw. Pinned by: T2, T5.
2. RF2: a 1.5.x client reads saved data written by 1.6 (downgrade) -> `active`/`activeID` still name one valid
   companion. Pinned by: T1.
3. RF3: the highest-TLevel companion dies or rests -> my record's `c` moves to the next highest at the next publish,
   and with no active companion `c` is absent (as today). Pinned by: T4.
4. RF4: trainings run on A and B, the player rests B and activates C -> A continues, B's is cancelled with the
   existing message, and C can start its own. Two trainings finishing in the same tick are both paid out and shown.
   Pinned by: T3.
5. RF5: "circles" layout, a companion is rested while its circle has the training menu or a tooltip open -> the circle
   hides cleanly and no stray menu or tooltip stays. Pinned by: T6.
6. RF6: offline time across a /reload with three active companions -> every one gets the same elapsed time once
   (no double tick of the shown one). Pinned by: T2.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [ ] Protocol: unchanged. `c` only names a different companion (the highest TLevel active one).
- [ ] Stored data: no `Store.SCHEMA` bump. The new optional fields are filled on load: `activeIDs` from `activeID`
  (AzeCaught sanitize) and `trainings` from `training` (Arena sanitize). `active`/`activeID` and `training` are kept as
  mirrors of the shown companion for downgrades.
- [ ] Trust model: unchanged; peer `c` is sanitized and escaped as today.
- [ ] Localization: only uids and ids stored and sent; new UI strings through `addon.Text` + deDE.
- [ ] Load order: no new file planned (PetCircle stays inside UI/PetView.lua unless it grows past one helper per job;
  if split, `UI/PetCircle.lua` loads before `UI/PetView.lua`).
- [ ] Packaging: n/a, no new folder or library.
- [ ] UI layout: carousel arrows and dots, and up to MAXIMUM_ACTIVE circles: pure layout rects + overlap tests per
  state (docs/ui-rules.md); icons with tooltips, no text buttons for the arrows.
- [ ] 3D models: every circle via `PetView.Portrait` / ModelView presets, a journal `area` per circle
  (`petCircle`); the big view keeps its `companion` model view and swaps the creature.
- [ ] Tests: new `tests/test_azecaught_multi.lua`. Adversarial: damaged activeIDs, limit 6, death of the shown one,
  highest-TLevel `c`, badge state, downgrade mirrors, double tick, damaged trainings, two trainings finishing together.
- [ ] Docs: README (companions), CHANGELOG, doc.md; skills guildgames-new-item (care items
  target a uid).

## Decisions (user answers and design choices, newest last)
- 2026-12-11 user: several companions can be active at the same time. The minimal view offers one circle per
  companion, or a carousel button to switch between them. The big view is always a carousel.
- 2026-12-11 user: plan only for now, no code.
- 2026-12-11 claude: the games use the companion shown in the big view.

- 2026-12-11 user: at most 6 active (MAXIMUM_ACTIVE = 6); one training per companion; the minimal view starts as
  the carousel; the minimal carousel and the big view share one shown companion.
- 2026-12-11 user (10 questions): needs decay at the same speed however many are active; at the limit Activate is
  refused with a tip; the weekly peak is the highest level; no care-all; a badge on the carousel arrow for a
  non-shown companion in need; activation order; each circle moved on its own; the guild sees only the active
  companion with the highest TLevel (so no `cs` field and no protocol change); the duel team pick preselects the
  active companions.

## Open questions
- none (2026-12-11)
