# Catch chance by kill speed

Status: draft | Since version: Unreleased | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The catch chance depends on how fast the enemy dies after you throw the rope: 90% within 1 second, falling evenly to 20%
at the end of the 3 seconds (rarer enemies lower, never under 5%). The health no longer counts: the game hides it, which
made every throw a flat 20% before. Burst and crit builds that finish quickly catch more often.

## How to use
- Throw the rope at a weakened enemy (icon, key binding or `/gg catch`), then finish it fast. The ring is plain until
  the throw, then green, turning red as the chance falls. Hover the icon for the best chance (before) or the chance now.
- Steady Hand (charm): the best moment lasts 1.5 seconds instead of 1.
- Commands: `/gg caught chance` (time breakdown on the target), `/gg caught log 5 roll` (the last rolls with `elapsed`).

## How it works
- Data (SavedVariables): no change.
- Messages: no change.
- Modules: `Core/Minigames/AzeCaught.lua` (`Chance(elapsed, classification)`, `BestTime`, `ThrowQuality`, `OnDeath`),
  `Core/Game/Catcher.lua` (`ColorRing`, `StyleIcon`, chat lines, `KnownName`), `Core/Minigames/Items.lua` (Steady Hand).

## Localization
Escape line (with seconds), the pre-throw tooltip and Steady Hand's effect have deDE translations; creature names come
from the client or the collection.

## Limits and known issues
- The death is seen by events or a 0.2 s poll: the measured time can be up to about 0.2 s late.
- Before the throw nothing tells how close the enemy is to dying (hidden health): timing the throw before the finishing
  burst is the player's skill.

## Changelog line
- Changed: the catch chance depends on how fast the enemy dies after the throw (90% within 1 s, 20% at 3 s), not its health.
