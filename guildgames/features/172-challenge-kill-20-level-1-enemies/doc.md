# Challenge kill 20 level 1 enemies

Status: draft (built, not released) | Since version: not released | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A weekly goal task, **Kill 20 level 1 enemies** ("Back to the cradle"): kills of enemies that are exactly level 1 and
fought you. A "??" enemy never counts. At 20 it pays 30 AzeCoin once (no spellbook), then keeps counting for the top
3. There is no minimum character level: a new character can finish it. Only while you are not in a group.

## How to use
- UI: the task row on the Challenges panel in the week it is in the rotation.
- Dev: `/ggd ch add lvl1kill20` puts it into this week (dev database).

## How it works
- The kill details carry the level the enemy showed while it fought me (`Catcher.foughtLevel`, from 164).
- `Core/Data/Challenges.lua`: kill filter `level = N` in `Challenges.Matches` (exactly N, never hidden, never
  unknown). Entry `lvl1kill20` at the end of WEEKLY, `from = Challenges.UNSCHEDULED` until 149 T12.
- Data (SavedVariables): none new.
- Messages: no change (the record carries `lvl1kill20 = value`).

## Localization
deDE "Besiege 20 Gegner der Stufe 1" / "Zurück zur Wiege: Gegner der Stufe 1, die gegen dich gekämpft haben."

## Limits and known issues
- Not in any week until 149 T12 sets its release Monday.
- Level 1 enemies live in the starting zones. Whether critters count (they rarely "fight" you) and whether a one-hit
  kill by a high-level character reaches the kill list is open (149 probe P5 / in-game check).

## Changelog line
- New: weekly task **Kill 20 level 1 enemies**: 30 AzeCoin.
