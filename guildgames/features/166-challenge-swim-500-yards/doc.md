# Challenge swim 500 yards

Status: draft (built, not released) | Since version: not released | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A weekly goal task, **Swim 500 yards**: the yards you swim this week (not mounted, not dead). At 500 it pays 30
AzeCoin once, then keeps counting for the top 3. Walking does not count, and swimming does not count for the walking
tasks. Only while you are not in a group.

## How to use
- UI: the task row on the Challenges panel in the week it is in the rotation.
- Dev: `/ggd ch add swim500` puts it into this week (dev database).

## How it works
- `Core/Game/Api.lua`: `Api.MovementState()` returns `{ onFoot, swimming }`; swimming = `IsSwimming()` and not
  mounted, on a taxi, in a vehicle, flying, dead or a ghost. A secret answer is neither.
- `Core/Game/ChallengeTracker.lua`: `Tracker.Sample` (every 0.5 s) runs a second `Challenges.FootStep` state
  (`Tracker.swim`) with the swimming flag and notes `swimDistance` with its yards.
- `Core/Data/Challenges.lua`: metric `swimDistance`, whole yards from its own carry (`<scope>:swim`). Entry `swim500`
  at the end of WEEKLY, `from = Challenges.UNSCHEDULED` until 149 T12.
- Data (SavedVariables): none new (task value only; the sampler is session state).
- Messages: no change (the record carries `swim500 = value`).

## Localization
deDE "Schwimme 500 Meter" / "Meter beim Schwimmen: nicht beritten, nicht tot."

## Limits and known issues
- Not in any week until 149 T12 sets its release Monday.
- The same sampler rules as on foot: samples over 15 yards are dropped, nothing counts right after a loading screen;
  the step that enters the water counts.
- Water walking and levitation rely on the client reporting `IsSwimming()` false (in-game check).

## Changelog line
- New: weekly task **Swim 500 yards** (not mounted): 30 AzeCoin.
