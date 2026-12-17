# Guild companions page text fits

Status: draft (built, not released) | Since version: not released | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The Arena's Guild page shows no overlapping text. Each list row has fixed columns: rank, owner name, the TLevel icon
with its number and the hearts icon with its number (large numbers short: "1.2k", "1M"). Names shrink to 80% and then
end in "..."; hovering a row shows the companion's info panel with everything in full. The winner line runs across
the page above the list, the selected companion's name sits above its model, and the eight stat badges below it.

## How to use
Nothing new: AZEcaught > Arena > Guild. Hover a row for the full info.

## How it works
- `UI/AzeCaughtPanel.lua`: `Panel.GuildLayout()` returns named rects in page pixels with layers (chrome, view, list,
  row); `buildGuildView`, `createGuildRow` and `Panel.BuildStatBadges(panel, rects)` place every part from them (a
  local `placeGuild`). Row (168 px): rank 14 | owner 70 | icon 12 + TLevel 20 | icon 12 + hearts 24; the slider keeps
  its 12 px column. Model 104 x 116 at the page's right, badges 2 px below it.
- `Core/View/Model.lua`: `Model.CompactCount(value)` ("12", "-12", "1.2k", "12k", "1.2M").
- Tests: test_load "guild companions page does not overlap ...", test_azecaught "compact counts fit four characters".
- Data and messages: no change.

## Localization
The words "TLevel" and the hearts left the row; the info panel (row hover) and the badge tooltips carry them.

## Limits and known issues
- The overlap test checks the boxes; whether a long German name needs "..." is only visible in game.
- The list is 6 px narrower than before (184 px), so a long owner name ends in "..." sooner; the row hover has it in full.

## Changelog line
- Arena > Guild: TLevel and hearts as icons with numbers; every text keeps to its box.
