# Window side flaps with icons

Status: draft (in-game check open) | Since version: 2.11.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The main window's tabs and the Options button are square icon flaps on the window's right edge, like the spellbook's
side tabs. Hovering a flap shows its name and what it holds; the open tab's flap glows; the Orders flap shows the
number of unseen orders as a red badge. The old row of text tab buttons is gone, so every tab has a little more room.
The minimap button shows a hammer.

## How to use
- UI: click a flap to open its tab; the gear (below a gap) opens the options.
- Commands: unchanged (`/ps`, `/ps debug` shows the Debug flap).

## How it works
- Data (SavedVariables): no change.
- Messages: no change.
- Modules: `UI/SideTabs.lua` (flap widget: icon, skill-line frame, checked glow, badge, tooltip; also used by
  `UI/MailTabs.lua`), `Core/View/RecipeTable.lua` `SideTabLayout` (pure positions: tabs, gap, actions),
  `UI/Window.lua` (`tabDefinitions` icons + tooltip lines, `layoutTabButtons`, `SetNotice` badge, `TAB_CONTENT_TOP`).

## Localization
Tooltip titles are the existing tab names; the tooltip lines are new strings, translated in deDE.

## Limits and known issues
- The flaps sit outside the window; the screen clamp includes them (`SetClampRectInsets`), to be checked in game.
- Icons are client textures chosen at planning; swap them in `tabDefinitions()` if one reads badly.

## Verification
See [verify.md](verify.md).
