# 088 Perfect circle weekly task: spec

- Status: verifying
- Created: 2026-12-08
- Target version: next GuildGames minor (first rotation week 2026-W53)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | builds on [078](../078-world-event-challenges-weekly-tasks-and-active-challenge/spec.md)

## Goal
A funny side action among the weekly challenges: mark a spot, walk out, walk a circle around it on foot while a live
display shows your deviation from the line; the roundest circle of the week wins the podium.

## Requirements
- R1: A new weekly task `circle` (kind `best`, metric `circle`, `rewards = BEST_REWARDS`) is appended at the END of
  `Challenges.WEEKLY`; W50-W52 keep their sets, `circle` first appears in 2026-W53 (with bugs20, beasts50, multikill).
- R2: **Start circle** (on the task's card, only in a week that has `circle`) runs the "3, 2, 1" countdown, then the
  current position is the fixed center. Refused while grouped, without a position (indoors/instance), not on foot,
  during the active run or its countdown, or during another circle attempt.
- R3: Phase 1: walking out is not scored; the display shows distance / `CIRCLE_MIN_RADIUS` (25 yd) and turns green
  when reached ("walk out, turn when ready").
- R4: Phase 2 (scored) begins at the first moving step (>= `FOOT_STILL`) past the minimum radius whose tangential
  component around the center is larger than its radial one, so walking further out to a bigger circle is not scored.
- R5: Score: segments between consecutive phase-2 samples, weighted by length L_i, midpoint distance m_i.
  R = Σ(L_i·m_i)/ΣL_i; D = Σ(L_i·|m_i − R|/R)/ΣL_i; roundness = max(0, 1 − D). Standing still changes nothing.
- R6: An attempt scores only with |net signed angle around the center| >= 360° and R >= `CIRCLE_MIN_RADIUS`; one loop
  is enough, more laps all count; back-and-forth cancels out. Otherwise "no circle", nothing stored.
- R7: The attempt ends on **Stop** (button on the live display) or after `CIRCLE_TIME` (60 s).
- R8: Aborted without score on: joining a group, leaving foot (mount, taxi, vehicle, flying, swimming, death), a loading
  screen, another map id, a jump over `FOOT_JUMP_CAP` between two samples, a /reload.
- R9: Stored value `roundness_bp * 1000 + radius_tenths` (`roundness_bp` = floor(roundness·10000), `radius_tenths` =
  min(999, floor(R·10))), `maximum = 10000999`: higher wins, a roundness tie goes to the bigger circle. Every display
  decodes it ("99.37% (6.1 yd)").
- R10: Unlimited attempts per week; `week.progress.circle` only rises; published and ranked like `longwalk`; readonly
  store stores nothing.
- R11: Sampling every `CIRCLE_SAMPLE` (0.1 s) runs only during an attempt (own ticker, cancelled at the end); the
  0.5 s foot ticker is unchanged.
- R12: Live display (phase 2): radius so far, off now (signed %), average deviation %, loop degrees bar, time left,
  Stop; at the end a result line ("99.37%, 6.1 yd: new best" / "no circle: loop not closed").

## Non-goals
- No guild board or games-tab minigame of its own; no drawing on the world or minimap.
- No protocol bump and no record format change (one number per task id, like every task).
- No size bonus for big circles (decided, see Decisions).

## Design
- Files touched:
  - `Core/Data/Circle.lua` (new, pure): `New(center, clock)`, `Step(attempt, sample)` -> abort reason|nil,
    `Live(attempt)`, `Finish(attempt)` -> value|nil, reason, `Encode`/`Decode`.
  - `Core/Data/Challenges.lua` (changed): `METRICS.circle`, the pool entry, record an attempt's value (best only
    rises, solo + readonly gates); decoded display of `circle` values.
  - `Core/Game/ChallengeTracker.lua` (changed): `BeginCircle`/`StopCircle`, countdown, own 0.1 s ticker, aborts on
    group / loading screen.
  - `UI/ChallengeBanner.lua` (changed): live display with a clickable Stop, result line.
  - `UI/ChallengesView.lua` (changed): Start button on the circle's task row.
  - `Core/View/Model.lua` (changed): decoded best in the row and the progress overlay (`Challenges.ValueText`).
  - `UI/ChallengeDev.lua` (changed): dev `/ggd ch circle` puts the task into this week (dev database only).
  - `Locales/deDE.lua`, `GuildGames.toc` + `GuildGames-Dev.toc`, `README.md`, `CHANGELOG.md`, tests.
- Data shape change: none (`week.progress.circle` is an integer like other best tasks; attempts are memory only).
- Message shape change: none (challenges section carries one number per id; old clients drop the unknown id in
  `SanitizeSection`).
- Pure logic lives in: `Core/Data/Circle.lua` and `Core/Data/Challenges.lua`; WoW calls only in `Core/Game/Api.lua`
  (existing `PlayerPosition`, `MovementState`, `IsGrouped`, `Clock`).

### Constants (tune after the in-game check)
| Name | Value | Why |
|---|---|---|
| `CIRCLE_MIN_RADIUS` | 25 yd | in game a small circle was too easy; about 25 yd is a proper challenge (user); rules out the keyboard turn circle |
| `CIRCLE_SAMPLE` | 0.1 s | ~0.7 yd between points at run speed; a 25 yd circle gets ~220 points |
| `CIRCLE_TIME` | 60 s | walk out plus one 25 yd loop (~157 yd) at run speed is about 26 s |

### Approaches
- A (picked): separate pure module plus the weekly task; testable, 0.1 s timer only during an attempt, reuses
  ranking and payout.
- B (rejected): score inside `FootStep`; needs 5x sampling for everyone all the time, start/stop does not fit.
- C (rejected): own minigame and board; permanent game instead of a side action, two payout paths.

## Tasks
- [x] T1 (M): `Core/Data/Circle.lua` + `tests/test_circle.lua` (perfect circle -> ~100%, ellipse lower, standing still
  unchanged, walk-out not scored, arc / back-and-forth -> no circle, R below minimum, tie-break, encode/decode, aborts).
  Verify: `luajit tests/run.lua`
- [x] T2 (S): pool entry + metric + record value in `Challenges.lua`; rotation test updated per
  `guildgames-new-challenge` (W53 line). Verify: `test_challenges`
- [x] T3 (M): tracker start/stop, countdown, 0.1 s ticker, aborts. Verify: tracker tests + in-game
- [x] T4 (M): live display + Stop in `ChallengeBanner.lua`; Start button and decoded best in `ChallengesView.lua`.
  Verify: in-game
- [x] T5 (S): deDE strings, TOC (both), README, CHANGELOG, doc.md. Verify: `test_load`, read-through
- [ ] T6 (S): deploy and in-game checklist (verify.md). Verify: user

## Review Focus (failure modes a happy-path test would miss)
1. RF1: standing still at the right distance for 50 s -> score unchanged. Pinned by: T1
2. RF2: walking straight out to 15 yd then circling -> the walk-out is not scored. Pinned by: T1
3. RF3: a half circle, or back and forth over 180° twice -> "no circle". Pinned by: T1
4. RF4: teleport / mount / group join mid-attempt -> aborted, nothing stored, ticker cancelled. Pinned by: T3
5. RF5: keyboard turn circle (walk out ~2.2 yd, turn 90°, forward + turn) vs a mouse-steered ~10 yd circle -> the
   keyboard circle does not dominate. Settled by the 25 yd minimum: the ~2.2 yd keyboard circle cannot score.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (challenges section from 078, protocol 2.2): one more task id, number value; old clients drop it.
- [x] Stored data: no schema change; `week.progress.circle` validated by `cleanWeek` via `BY_ID` and `maximum`.
- [x] Trust model: peer values checked by `SanitizeSection` (`SafeInteger(value, 1, 10000999)`); no peer strings.
- [x] Localization: only the id and a number are stored/sent; new UI strings through `Text` with deDE entries.
- [x] Load order: `Core\Data\Circle.lua` before `Core\Data\Challenges.lua` in both TOCs (Challenges and the tracker use it).
- [x] Packaging: n/a: new file under `Core/`, already shipped; `features/` stays ignored.
- [x] Tests: new `tests/test_circle.lua`; adversarial cases = RF1-RF4.
- [x] Docs: README, CHANGELOG, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-08: weekly task, kind `best`, highest roundness wins (user).
- 2026-12-08: a funny side action; live display of the deviation (user).
- 2026-12-08: default keyboard turn radius allowed; one loop is enough; ends by Stop or time limit (user).
- 2026-12-08: two phases: start point, walk out until the minimum radius is shown as reached, then the circle (user).
- 2026-12-08: reference radius = average distance from the center (user approved Claude's pick).
- 2026-12-08: approach A, separate pure module (user).
- 2026-12-08: scoring begins at the first sideways step past the minimum radius (Claude, from the design review: else
  every circle bigger than ~3 yd is punished by its own walk-out).
- 2026-12-08: ties go to the bigger circle, encoded in the value (Claude).
- 2026-12-08: no size bonus, minimum stays 2.0 yd: the user expects the keyboard circle (fixed ~2.2 yd, centre beside
  the turn point) to rarely land centred; 0.3 yd off scores about 91%. RF5 checks it in game; revisit before release
  if it dominates (the value format is fixed after release).

- 2026-12-08: minimum radius 2.0 -> 25 yd after the in-game check: "the min radius of 2 is way too small, only at about
  25 meters it looked like a proper challenge" (user). The keyboard turn circle can no longer score (RF5 settled).

## Open questions
- none
