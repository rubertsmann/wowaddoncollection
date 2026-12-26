# Shop at the innkeeper

Status: final | Since version: 1.23.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The Shop (items and spellbooks) is bought from an innkeeper. A coin flap at the right edge of the innkeeper's dialog,
under the heal and companion box flaps, opens it in its own window. What you own stays in the Inventory tab.

## How to use
- UI: talk to an innkeeper (with at least one companion), click the coin flap. Its tooltip shows your AzeCoin. A gold
  star marks a day with a legendary boss book until you opened the Shop.
- It closes with the dialog, in combat, when a duel starts, with Escape or its button. Only one of the innkeeper's talk,
  the companion box and the Shop is open at a time.
- Dev: `/ggd shop [books]` opens it anywhere, `/ggd books legendary` previews a star day.

## How it works
- Data: no change. A saved Shop tab opens the Inventory.
- Messages: no change.
- Modules: `UI/ShopWindow.lua` (window, open and close rules), `UI/ShopView.lua` (layout and content of Shop and
  Inventory), `UI/InnkeeperTab.lua` (the flaps, `CloseOthers`, the star), `UI/Helpers.lua` (`WindowRefusal`,
  `IsDuelStarted`, shared with the companion box).

## Localization
All texts through `addon.Text` with German. Nothing is sent.

## Limits and known issues
- The innkeeper rule is a UI rule, like the companion box: it protects nothing.

## Changelog line
- The Shop moved to the innkeeper: a coin flap opens it in its own window.
