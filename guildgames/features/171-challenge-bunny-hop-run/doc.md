# Challenge bunny hop run

Status: draft (built, not released) | Since version: not released | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
An active 5-minute run, **Bunny hop**: every jump counts 1 when you are on foot and moved at least 3 yards on foot
since the last counted jump. Jumping in place, mounted, swimming or outside the run counts nothing. The week's top 3
win 225 / 150 / 90 AzeCoin, like the other runs. Only while you are not in a group (a group ends the run).

## How to use
- UI: the run row on the Challenges panel in the week it is the active run; Start, "3, 2, 1, Go!", then hop forward.
- Dev: `/ggd ch add rush_hop` makes it this week's run (dev database; the week's used run is cleared);
  `/ggd ch run short 60` shortens it.

## How it works
- `Core/Game/Api.lua`: `Api.HookJump(callback)` (hooksecurefunc on `JumpOrAscendStart`; false when either is missing
  or the hook is refused).
- `Core/Game/ChallengeTracker.lua`: the hook (set at login) -> `Tracker.OnJump` -> `Note("jumps", 1, { onFoot })`.
- `Core/Data/Challenges.lua`: metric `jumps`; `session.sinceJump[scope]` adds the yards of every `footDistance` note
  (the 0.5 s sampler, on foot only) and a jump on foot at `HOP_YARDS` (3) or more counts and sets it to 0. It is session
  state: cleared when a run starts, lost on a /reload. Entry `rush_hop` at the end of ACTIVE,
  `from = Challenges.UNSCHEDULED` until 149 T12.
- Data (SavedVariables): none new (the run's score is saved as for every run). Messages: no change.

## Localization
deDE "Hasenhüpfer" / "Springe in 5 Minuten so oft du kannst und bewege dich zwischen den Sprüngen mindestens 3 Meter."

## Limits and known issues
- Not in any week until 149 T12 sets its release Monday.
- Built before probe P4: if this client never calls the hook, nothing counts and the run is dropped before release.
- The yards come from the 0.5 s sampler, so the yards of the last half second before a jump may count only for the
  next one.
- Holding forward and space gives a near-maximum score; accepted (it is a fun run).
- A /reload during the run loses the yards since the last counted jump (at most 3).

## Changelog line
- New: active run **Bunny hop**: jumps in 5 minutes, each after 3 yards on foot; top 3 win 225 / 150 / 90 AzeCoin.
