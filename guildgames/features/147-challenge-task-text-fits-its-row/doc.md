# Challenge task text fits its row

Status: draft (built, not released) | Since version: not released | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
On the Challenges panel every text keeps to its own box: a task name, a reward, the progress text in the bar, the time
left, and the active card's name, status line and rewards are one line each; a long text shrinks to 80% and then ends
in "...". The card's description has at most two lines. Hovering a task row or the active card shows every text in full.
The check mark, the spellbook icon and the circle's Start button each have their own slot next to the progress bar.

## How to use
Nothing new: open the Challenges panel. Hover a row or the card for the full text.

## How it works
- `UI/ChallengesView.lua`: `ChallengesView.Layout(rows)` returns named rects in panel pixels with layers (view, row,
  bar, card); `Build` places every widget from them (a local `place`), `Refresh` sets texts through
  `Widgets.FitText(..., 0.8)`. Row: name 188 px | reward 86 px on top; bar 170 px | check 14 | book 16 | Start 66 below.
  `LayoutBottom()` comes from the layout.
- Tests: `tests/test_challenges_ui.lua` (overlap test over 1 to every row; fitted texts; tooltips in full).
- Data and messages: no change.

## Localization
No new text. The German names are the long case; their look is an in-game check.

## Limits and known issues
- The overlap test checks the boxes; whether a German text needs "..." is only visible in game.
- The progress overlay (every member's progress) keeps its own layout (not part of this feature).

## Changelog line
- Challenges panel: every text keeps to its own box; long names shrink, then end in "...", the full text is in the tooltip.
