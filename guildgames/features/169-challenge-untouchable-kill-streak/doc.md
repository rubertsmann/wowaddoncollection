# Challenge untouchable kill streak

Status: draft (built, not released) | Since version: not released | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A weekly best-of task, **Longest kill streak**: every kill of an enemy that fought you raises your current streak by 1;
dying or joining a group starts it again at 0. The task value is your best streak of the week; the week's top 3 win
90 / 60 / 40 AzeCoin. Only kills while you are not in a group count.

## How to use
- UI: the task row on the Challenges panel in the week it is in the rotation.
- Dev: `/ggd ch add untouch` puts it into this week (dev database).

## How it works
- `Core/Data/Challenges.lua`: metric `streak` (an entry metric only: no event of its own). The `kills` step of a week
  raises `week.streakNow` (one kill, one `Note` call; a run's own scope does not touch it) and an `untouch` entry
  takes it when above its best. `Challenges.EndStreak(now)` sets the current week's `streakNow` to 0. Entry `untouch`
  at the end of WEEKLY, `from = Challenges.UNSCHEDULED` until 149 T12.
- `Core/Game/ChallengeTracker.lua`: `PLAYER_DEAD` -> `Tracker.OnDeath` -> `EndStreak`; `OnGroupChanged` (grouped)
  -> `EndStreak`.
- Data (SavedVariables): additive `streakNow` per week (integer 0..10000, a bad value is dropped on load; no schema
  bump). Messages: no change (the record carries `untouch = value`).

## Localization
deDE "Längste Siegesserie" / "Siege in Folge, ohne zu sterben. Eine Gruppe beendet die Serie."

## Limits and known issues
- Not in any week until 149 T12 sets its release Monday.
- Built before probe P3: if this client fires no `PLAYER_DEAD`, a death does not end the streak; if it fires one on
  feign death, a hunter's feign death ends it. Either result is written here or drops the task before release.
- The streak counts in every week, also one without the task; only a week with `untouch` shows and ranks it.
- A streak over the Monday reset starts at 0 in the new week; the old week's best is final.

## Changelog line
- New: best-of task **Longest kill streak**: kills in a row without dying; top 3 win 90 / 60 / 40 AzeCoin.
