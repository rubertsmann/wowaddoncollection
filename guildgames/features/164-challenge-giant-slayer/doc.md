# Challenge giant slayer

Status: draft (built, not released) | Since version: not released | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A weekly goal task, **Giant slayer: 5 kills**: kills of enemies at least 3 levels above you that fought you; an enemy
showing a skull ("??") always counts. At 5 it pays 60 AzeCoin and the week's epic spellbook once, then keeps counting
for the top 3. Only while you are not in a group.

## How to use
- UI: the task row on the Challenges panel in the week it is in the rotation.
- Dev: `/ggd ch add upkill5` puts it into this week (dev database).

## How it works
- `Core/Game/Catcher.lua`: `Catcher.foughtLevel[guid] = { level }` or `{ hidden = true }`, the first level read while
  the enemy fought me (`NoteUnit`); cleared with `Catcher.fought`. `CheckKill` fires
  `ENEMY_KILLED(npcID, clock, level, hidden)`; older listeners ignore the extra arguments.
- `Core/Game/ChallengeTracker.lua`: `OnKill` adds `level`, `hidden` and `myLevel` (`Api.PlayerLevel()`, read at the
  kill) to the kill details.
- `Core/Data/Challenges.lua`: kill filter `levelAbove = N` in `Challenges.Matches` (enemy level - my level >= N, or
  hidden; an unknown level never counts); entry `upkill5` at the end of WEEKLY, `from = Challenges.UNSCHEDULED` until
  149 T12. 172 (level 1 kills) reuses these details.
- Data and messages: no change (`Catcher.foughtLevel` is session-only).

## Localization
deDE "Riesentöter: 5 Siege" / "Gegner, die mindestens 3 Stufen über dir sind und gegen dich gekämpft haben. Ein
Totenkopf (??) zählt."

## Limits and known issues
- Not in any week until 149 T12 sets its release Monday.
- A "??" world boss counts even when its real level is only +2 (intended: the skull is the point).
- An enemy whose level was never readable while it fought me (secret every time) counts nothing.

## Changelog line
- New: weekly task **Giant slayer: 5 kills** (enemies 3+ levels above you; a skull counts): 60 AzeCoin and an epic spellbook.
