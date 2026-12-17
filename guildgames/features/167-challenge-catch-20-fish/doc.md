# Challenge catch 20 fish

Status: draft (built, not released) | Since version: not released | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A weekly goal task, **Catch 20 fish**: every fishing catch you loot counts once, junk and an empty catch too. Corpse,
chest and herb loot do not count. At 20 it pays 40 AzeCoin once (no spellbook), then keeps counting for the top 3.
Only while you are not in a group.

## How to use
- UI: the task row on the Challenges panel in the week it is in the rotation.
- Dev: `/ggd ch add fish20` puts it into this week (dev database).

## How it works
- `Core/Game/Api.lua`: `Api.IsFishingLoot()` (a missing, secret or failing `IsFishingLoot` is no).
- `Core/Game/ChallengeTracker.lua`: `LOOT_OPENED` -> `Tracker.OnLoot()` notes metric `fish`.
- `Core/Data/Challenges.lua`: metric `fish`; a loot window within `FISH_GAP` (3 s) of the last counted catch counts
  nothing (a reopened window of one catch). Entry `fish20` at the end of WEEKLY, `from = Challenges.UNSCHEDULED`
  until 149 T12.
- Data (SavedVariables): none new (the gap clock is session-only).
- Messages: no change (the record carries `fish20 = value`).

## Localization
deDE "Fange 20 Fische" / "Jeder Fang beim Angeln, den du plünderst."

## Limits and known issues
- Not in any week until 149 T12 sets its release Monday.
- Built before probe P1: if this client has no working `IsFishingLoot`, the task never counts (it never counts wrong
  loot) and is dropped before release.
- Two real catches looted within 3 s count once (a fishing cast takes longer than that).

## Changelog line
- New: weekly task **Catch 20 fish**: 40 AzeCoin.
