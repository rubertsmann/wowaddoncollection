# Companion duels: team pick of up to six

Status: verifying | Since version: 1.5.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
After a duel invite is accepted, both players pick 1 to 6 of their companions in fighting order in a window in the
middle of the screen. The opponent's team stays hidden: six dots fill as they pick, an hourglass waits, a green tick
shows they confirmed. A ring counts down the 90 seconds. The fight starts when both confirmed.

## How to use
- UI: the window opens by itself after ✓ on the invite prompt (or for your own invite once it is accepted). Click a
  roster row to put the companion in the next free slot (its number is its place in the fight), click a slot to take
  it out. ✓ confirms (at least one companion), ✗ or Escape ends the duel without a winner.
- Commands (dev build): `/ggd duel bot` (against a bot), `/ggd duel both` (side A, then side B in the same window),
  `/ggd duel loop in`.

## How it works
- Data (SavedVariables): no change.
- Messages: no change; every pick change sends the 091 `count` action, ✓ sends `team` (fighter snapshots).
- Modules:
  - `UI/TeamDialog.lua`: the one team picker; `request.mode = "duel"` with `slots`, `minimum`, `stayOpen`,
    `opponentStatus`, `secondsLeft`; `TeamDialog.Layout(request)` gives every part's rectangle in both modes.
  - `UI/DuelPick.lua`: its window, the "pick" prompt handler of my seat, follows the session (closes on fight or end).
  - `Duel.Team(uids)` (1..6) and `Arena.Team(uids)` (exactly 3) both build on `Arena.TeamOf(uids, minimum, maximum)`.

## Localization
New deDE strings: the title, side labels, the ring and status tooltips, the refusal line. Nothing localized is sent.

## Limits and known issues
- Until 094 the fight after the pick is only visible in the dev build's chat lines.
- A duel's pick closes an open arena request dialog; an arena request does not open while a duel pick shows.
- When one player plays both sides (dev), the sides are asked one after the other.
