# 059 TLevel in team setup and caught list

## What it does
- Team setup: the list of your companions shows the arena level, the TLevel and the four stats (the ability name is gone from the list; the fight cards still show it).
- Companion view, caught section: each row shows the arena level (`A<n>`) and the TLevel behind the training icon, instead of the NPC level.

TLevel = NPC level + rarity bonus + hearts (`AzeCaught.CompanionLevel`), the same value as the weekly ranking.

## How it works
- `Model.BuildRosterRows` adds `tlevel` to each caught row; `UI/AzeCaughtPanel.lua` fillCollectionRow shows it.
- `UI/TeamDialog.lua` fillRosterRow uses the fighter's `tl` (set by `Arena.Fighter`), fitted with `Widgets.FitText`.
- No protocol or schema change.

## Verification
See [verify.md](verify.md).
