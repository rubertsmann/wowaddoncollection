# Profession buttons below the recipe table

Status: verifying | Since version: unreleased (2.11.0) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The window has a footer strip along its bottom edge. The sync status light sits at its left end on every tab. On the
Recipes tab your profession buttons (now 20 px) sit right of the light, below the recipe table, and while every
profession is still at 0 a pulsing "<- CLICK HERE" points at them. The filter row above the table no longer shares its
space with the buttons.

## How to use
- UI: Recipes tab, bottom left: click a profession icon once to open that profession so its recipes are read.
- The light: hover for the sync state, click for the network trace, shift-click for `/ps comm`; hide it on the
  settings page (Sync), the buttons then start at the bottom-left corner.

## How it works
- Data (SavedVariables): unchanged (`ui.hideSyncButton` reused).
- Messages: no change.
- Modules: `Core/View/RecipeTable.lua` (`FOOTER`, `PROFESSION_ICONS`, `TabBottomInset`, `FooterLayout`),
  `UI/Window.lua` (footer frame, `professionSlot`, `UI.LayoutFooter`, profession buttons through `SecureDock`),
  `UI/SyncStatusButton.lua` (`Attach(parent)`; `SetShown` re-lays the footer).

## Localization
"<- CLICK HERE" replaces "CLICK HERE ->" (deDE "<- HIER KLICKEN"); the empty-table hint now says "at the bottom left".

## Limits and known issues
- Every tab ends 22 px higher than before to make room for the footer.
- Moving the light's place never moves a secure button: the buttons hang off a plain slot frame.

## Verification
See [verify.md](verify.md): layout rows offline, look and clicks open for the in-game check.
