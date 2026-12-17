# Challenge close call kills

Status: draft (built, not released) | Since version: not released | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A weekly goal task, **Close call: 5 kills**: a kill of an enemy that fought you counts when your own health is below
25% at that moment. At 5 it pays 50 AzeCoin and a rare spellbook once, then keeps counting for the top 3. Only while
you are not in a group.

## How to use
- UI: the task row on the Challenges panel in the week it is in the rotation.
- Dev: `/ggd ch add closecall5` puts it into this week (dev database).

## How it works
- `Core/Game/Api.lua`: `Api.HealthPercent(unit)` (UnitHealth / UnitHealthMax; nil when either is hidden or missing,
  or the maximum is 0).
- `Core/Game/ChallengeTracker.lua`: `OnKill` adds `healthPct` (mine, read when the kill is noted) to the kill details.
- `Core/Data/Challenges.lua`: kill filter `lowHealth = N` counts below N and above 0. Entry `closecall5` at the end of
  WEEKLY, `from = Challenges.UNSCHEDULED` until 149 T12.
- Data (SavedVariables): none new. Messages: no change (the record carries `closecall5 = value`).

## Localization
deDE "Knapp: 5 Siege" / "Besiege einen Gegner, der gegen dich gekämpft hat, während deine Gesundheit unter 25 % ist."

## Limits and known issues
- Not in any week until 149 T12 sets its release Monday.
- Built before probe P2: if this client hides the player's health in combat, the task never counts and is dropped
  before release.
- The health counts at the moment the kill is noted, a moment after the death: a heal in between can lift you above 25%.
- Dead (0%) never counts, so a DoT that kills after your own death does not count.

## Changelog line
- New: weekly task **Close call: 5 kills**: 50 AzeCoin and a rare spellbook.
