# Survivor compact level-up cards

Status: final | Since version: 1.14.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Every Survivor level-up offers up to five abilities instead of three. A card shows only the ability's icon, its
name (one line, cut with "..." when too long) and its group's icon in a frame of the group colour. Hovering a card
shows the full name, the group with "New! 3/5" (the group slot a new ability fills) or "Lv n", and the description.
When fewer than five abilities can still level, fewer cards show; when none can, a single Heal card (no group icon).

## How to use
- UI: Games tab -> Survivor; on a level-up, hover a card to read it, click to take it.
- Commands: none.

## How it works
- Data (SavedVariables): no change.
- Messages: no change.
- Modules: `Core/Minigames/Survivor.lua` `OFFER_SIZE` (5) and `GROUP_ICONS` (also in `ICONS` for the dev probe);
  `UI/SurvivorArena.lua` `CardLayout(count)` (title, cards and card face as rectangles) and `CardTooltip(run, choice)`
  (the hover lines); the tooltip re-renders when a new offer appears under the mouse.

## Localization
No new strings: the tooltip reuses "New!", "Lv {n}", the group names and the ability texts (deDE present).

## Limits and known issues
- Cards are 54 px wide: longer names ("Chain lightning", "Throwing knives", "Regeneration", most German names) are cut
  with "..."; the tooltip has the full name.
- Balance: five choices make runs stronger; the best bot (weapon-first) returns 1.061 per stake on 200 seeds (was
  0.947). Accepted by the user for now, to revisit.

## Changelog line
- Survivor level-up: five compact cards (icon, name, group icon), details on hover.
