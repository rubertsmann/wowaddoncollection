# Request icon in the recipe detail panel

Status: verifying | Since version: unreleased (2.11.0 planned) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The **Request** text button at the bottom of the Recipes tab detail panel is now a crate icon (the Orders flap's
picture). It sits at the right edge of the panel, before the two Auctionator buy icons, so the note box gets the
room the button took and nothing in the row touches.

## How to use
- UI: Recipes tab -> select a recipe -> set quantity and note -> click the crate. Hover for "Request" and how many
  will be ordered; a grey crate says why it is off (nobody in the guild knows the recipe).
- Commands: none.

## How it works
- Data (SavedVariables): no change.
- Messages: no change (the click creates the order exactly as before).
- Modules: `Core/View/Model.lua` `RequestRowLayout(withBuyButtons)` places the icons from the right edge (22 px,
  6 px apart, 4 px margin) and gives the note box the rest (222 px, or 166 px with the buy icons);
  `UI/Window.lua` builds the icon and `refreshDetail` places it from that layout.

## Localization
New: "Post an order for {qty}x this recipe to the guild" (deDE). The tooltip title reuses "Request" / "Anfragen".

## Limits and known issues
- The tooltip shows the quantity at the moment of hovering; changing the box while the tooltip is open does not
  redraw it.

## Changelog line
- **Request icon**: the Request button of the recipe detail panel is a crate icon next to the buy icons; the note box
  gets the freed width, and a greyed icon says why in its tooltip (feature 137; UI only).
