# Perfect circle weekly task

Status: verifying | Since version: next minor (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A best-of weekly task: mark a spot, walk out, then walk a loop around it on foot. A live display shows the radius, how
far off the line you are now, the average deviation and the loop so far. The roundest circle of the week wins the
podium (60 / 40 / 25 AzeCoin); a roundness tie goes to the bigger circle. Attempts are unlimited; only the best counts.

## How to use
- UI: Challenges panel, the "Perfect circle" row, **Start** (only in a week that has the task). "3, 2, 1, Go!", then the
  spot you stand on is the centre. Walk out past 25 yards (the title turns green), turn and walk around. **Stop** on the
  live display (or 60 s after Go) ends and scores it.
- Dev: `/ggd ch circle` makes the circle this week's last task (dev database only).

## How it works
- Scoring (`Core/Data/Circle.lua`, pure): samples every 0.1 s. Phase 2 begins at the first moving step (>= 0.1 yd)
  past 25 yd that goes more sideways than outwards. Segment i has length L_i and midpoint distance m_i:
  R = Σ L·m / Σ L, D = Σ L·|m − R| / R / Σ L, roundness = max(0, 1 − D). Needs |net turn| >= 360° and R >= 25 yd.
- Value: `floor(roundness·10000)·1000 + min(999, floor(R·10))`, maximum 10000999; shown as "99.37% (6.1 yd)"
  (`Challenges.ValueText`).
- Recording: `Challenges.Note(me, "circle", value, ...)`: the solo and readonly gates apply; the week's value only rises.
- Client side (`Core/Game/ChallengeTracker.lua`): `BeginCircle` / `StopCircle` / `CircleTick` with its own 0.1 s ticker
  (cancelled at every end), aborts on group, loading screen, map change, no position, leaving foot, a jump > 15 yd.
  The live display is `UI/ChallengeBanner.lua` (`CIRCLE_CHANGED`), the Start button `UI/ChallengesView.lua`.
- Data (SavedVariables): `week.progress.circle`, an integer like every best-of task; the attempt itself is memory only.
- Messages: no change; the challenges section carries `circle = <value>` (old clients drop the unknown id).

## Localization
All texts through `Text[...]` with deDE entries (yards shown as "m" in German). Only the id and a number are stored
and sent.

## Limits and known issues
- A /reload ends an attempt without a score (memory only).
- Outdoors only: no position in instances.
- The minimum radius is 25 yd: a small circle was too easy in game. The keyboard turn circle (~2.2 yd) cannot score;
  a circle is steered with the mouse.
- The rotation shift: appending moves every week from 2026-W53 on; ship it in a release before 2026-12-28.

## Changelog line
- New: weekly task Perfect circle (best-of): walk a loop around a marked spot, the roundest circle wins.
