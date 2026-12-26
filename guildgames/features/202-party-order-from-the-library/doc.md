# Party order from the library

Status: verifying | Since version: 1.23.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The Collection tab has a box icon where the "Caught" list was. It opens your party anywhere: drag one companion onto
another and the two swap places. A spyglass shows the companions in the box. Swapping them with the party and releasing
them still needs an innkeeper.

## How to use
- UI: AzeCaught > Collection > box icon. Drag to swap places, right-click for Rename and Details, spyglass for the box.
- Commands: none.

## How it works
- Data (SavedVariables): no change; the party order is `caught.activeIDs`. The view setting `caughtSection` only knows
  "seen" and "duels"; an older "caught" opens Seen.
- Messages: no change.
- Modules: `Core/View/Model.lua` (layout, drop and action per mode), `Core/Minigames/AzeCaught.lua` (`ReorderParty`),
  `UI/CompanionBox.lua` (one window, modes "box", "party", "look"), `UI/AzeCaughtPanel.lua` (`CollectionBarLayout`).

## Localization
All new texts go through `Text`, with German. Nothing is sent.

## Limits and known issues
- Not in combat and not during a duel.
- The lead fighter (place 1) can now be changed anywhere, also between two dungeon bosses.

## Changelog line
- See `CHANGELOG.md`, Unreleased.
