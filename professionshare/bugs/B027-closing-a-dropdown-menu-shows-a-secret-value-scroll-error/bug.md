# B027 Closing a dropdown menu shows a secret value scroll error

- Status: reported
- Severity: S2
- Reported: 2026-12-25
- Found in: live 2.16.4
- Fixed in: -
- Links: [log](log.md)

## Report
- Who saw it: the user
- Build / version: live 2.16.4
- Where: 2026-12-25 23:40:53, auction house open, about 13 minutes after the last fight in a dungeon
- What happened (their words): "we get an error on the table scrolling resizing"
- Expected: a dropdown menu closes without an error
- How often: 3 times in that session (error count)

## Reproduction
- Steps: not reproduced yet
- Offline repro: none yet

## What is shown
- The failing call is a mouse press on a dropdown button whose menu is open: `DropdownButton.lua` CloseMenu ->
  `Menu.lua` Close -> `ScrollBox:RemoveDataProvider()` -> `Round(height)`. It is not a table of ours: `UI/Table.lua` does
  not use Blizzard's ScrollBox.
- `Menu.lua` Close does this for every menu, scrolling or not, so `SetScrollMode(420)` alone is not shown to be the cause.
- The height was a secret value. Per the API documentation `GetHeight` is `SecretWhenAnchoringSecret`.
- The stack names no addon, so it does not say whose dropdown it was. The live journal has no line about the error; it shows
  the Recipes list working at 23:40:11, 42 s earlier.

## Hypotheses (not shown yet)
- H1: a dropdown of ours (Recipes filters, `UI/Window.lua`) hangs on a frame with secret anchors. Reading the anchors in
  `UI/Window.lua` found no source for one.
- H2: a menu frame is reused after a menu with hidden dungeon data (e.g. a unit menu) and its ScrollBox stays secret:
  `ResetMenu` resets the menu frame, but not the ScrollBox or its points.
- H3: the dropdown belongs to another addon (Auctionator, Questie, DBM and others here also use these menus).

## Root cause
not found yet

## Fix
- Change: none yet
- Regression test: none yet
- Protocol / schema: unchanged

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| reported symptom gone | after a dungeon, open and close each dropdown of the window | NOT-VERIFIED | needs a fix first | open | |

## Open questions
- Which dropdown was clicked? (needs: user)
- When it fails again: which frame reports secret anchors? Hover the dropdown and run the command in the log. (needs: user)

## Accepted gaps
- none yet
