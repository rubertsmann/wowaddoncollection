# Challenge big game kills

Status: draft (built, not released) | Since version: not released | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A weekly goal task, **Big game: kill 15**: kills of dragonkin, giants and elementals that fought you. At 15 it pays
50 AzeCoin once (no spellbook) and keeps counting for the top 3 after the week. Only while you are not in a group.

## How to use
- UI: the task row on the Challenges panel in the week it is in the rotation.
- Dev: `/ggd ch add biggame15` puts it into this week (dev database).

## How it works
- Pool entry `biggame15` at the end of `Challenges.WEEKLY` (`Core/Data/Challenges.lua`) with the existing kill filter
  `types = { 2, 4, 5 }` (creature type ids: dragonkin, elemental, giant); `from = Challenges.UNSCHEDULED` until 149 T12
  sets the release Monday.
- The type comes from the NPC's collection entry (`st.type`) in `ChallengeTracker.OnKill`; a kill whose type was never
  read counts nothing.
- Data and messages: no change (a task value per id; older peers drop the unknown id).

## Localization
deDE "Großwild: 15 Siege" / "Drachkin, Riesen und Elementare, die gegen dich gekämpft haben."

## Limits and known issues
- Not in any week until 149 T12 sets its release Monday.

## Changelog line
- New: weekly task **Big game: kill 15** (dragonkin, giants and elementals that fought you): 50 AzeCoin.
