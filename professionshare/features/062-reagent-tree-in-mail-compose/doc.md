# Reagent tree in mail compose

Status: built, in-game check open | Since version: 1.10.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
In the mail compose window a reagent you do not have can be broken down into what it is made from: Bolt of Mageweave
into Mageweave Cloth, Steel Bar into Iron Bar and Coal, Iron Bar again into Iron Ore. Each click goes one level deeper,
as long as a known recipe makes the item. The broken-down lines are indented under the line they come from.

## How to use
- UI: mailbox panel > **Create mail** > a reagent line with **+** (in Mats or Items to send). **+** shows its reagents
  under it, **-** folds them away again (and takes them out of the mail).
- The new lines cover what you are missing of the parent (you have 4 of 10 Steel Bars: 6 Iron Bars and 6 Coal); when
  you have all of the parent, they cover its full need. In a reagent mail the ones your bags hold go straight into
  Items to send.

## How it works
- Data (SavedVariables): none; which lines are open lives in the open window only.
- Messages: no change.
- Modules: `Core/View/Model.lua` `RecipeForItem` (reverse lookup in the guild catalog: the recipe the order's crafter
  knows, else the lowest id), `ComposeExpand` / `ComposeCollapse` (child lines, keys `mats:<parent>><item>`),
  `ComposeView` caps the mail per item by the bags over all lines. `UI/MailCompose.lua`
  draws the +/- button and the indent; the hover shows the normal item tooltip.
- Loop guard: an item already on a line's path is never offered below it; at most 6 levels.

## Localization
New strings in `Locales/deDE.lua` (button tooltips, "Used for:", "Recipes: {list}"). Item and recipe names come from
the client and the catalog, escaped before display.

## Limits and known issues
- One item per craft is assumed: recipes that make several (arrows, some potions, transmutes) ask for too many mats.
  Needs the yield from the client (spec V1).
- Only recipes in the guild catalog (scanned by someone who synced with you) are known; raw materials and unknown
  recipes have no "+".
- Only the first item of a reagent slot is known (the scan keeps one).
- The crafter is not told that you sent cloth instead of bolts.

## Changelog line
- Reagent tree: + on a reagent in the compose window shows what it is made from, one level per click.
