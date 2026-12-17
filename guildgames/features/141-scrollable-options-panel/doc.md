# Scrollable options panel

Status: verifying | Since version: unreleased (1.14.0 planned) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The GuildGames options page (Options > AddOns > GuildGames AZEcaught) scrolls: a scroll bar on the right and the mouse
wheel reach every section (rope icon, minimal view, challenges, companion duels) at any UI scale.

## How to use
- Open the page and scroll. Opening it starts at the top; while it is open the place stays when you click a toggle.

## How it works
- Data: none stored. Messages: none.
- `UI/AzeCaughtOptions.lua`: the registered page holds a ScrollFrame (`UIPanelScrollFrameTemplate`; a plain one with
  its own wheel handler where the template is missing) whose child is as high as the sections.
- `Options.SECTIONS` lists the sections from the top (`key`, `height`, `build(frame, y)`); `Options.Layout()` gives
  each top and the page height. A new option goes into a section (raise its height); the page grows with it.
- `tests/test_options_layout.lua` builds the page with recording widgets and fails when a control leaves its section
  or the 600 px page width.

## Limits and known issues
- The controls keep fixed places: a wider Settings window widens the scroll area, it does not reflow the buttons.
- Relatively anchored parts (stepper value and + button) are not measured by the layout test.

## Localization
No new text.

## Verification
See [verify](verify.md): offline rows pass (739); the scroll in the real Settings window is open for the QA run.

## Changelog line
Options page scrolls (bar and mouse wheel), so every section can be reached at any UI scale.
