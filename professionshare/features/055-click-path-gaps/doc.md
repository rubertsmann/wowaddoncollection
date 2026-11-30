# Click path gaps

Status: draft (in-game check open) | Since version: next | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Every notification leads to a place in the window where you can act on it. Recipe drops you can learn stay listed
until you clear them, unread order chat always has a row, the minimap button opens on the Orders tab when something
there is new, and the order window can do everything an order row can (except Craft).

## How to use
- Main window, top left: **Recipe drops (n)** (only while there are drops). Hover: the list. Click: whisper a looter
  with the item link, or **Clear**.
- Orders tab: an order with chat you have not read is listed whatever the filter; it leaves once the chat is read.
- Minimap button: opens on the Orders tab while the badge counts something new.
- Order window (chat icon of an order row): icons right of the tabs: I'll craft it, Withdraw, Mark done, Cancel order,
  Mail the reagents, Mail the item, Whisper. Overview: click a name under "Who knows the recipe" to whisper them.

## How it works
- Data (SavedVariables): no change. Drop alerts stay session memory (`RecipeDrops.alerts`), now cleared only by
  `Drops.ClearAlerts` (the Clear entry), no longer on `WINDOW_OPENED`.
- Messages: no change.
- Modules: `Core/View/Model.lua` `Model.OrderRow` (one row, shared by the Orders tab and the order window) and
  `BuildOrderRows` (keeps rows with `unreadChat > 0`); `Core/Game/Drops.lua` `Drops.ClearAlerts`; `UI/Window.lua`
  drops button, `UI.Toggle`, exports `UI.RunOrderAction` / `UI.Whisper` / `UI.RecipeChatText`; `UI/OrderWindow.lua`
  action row and crafter buttons.

## Localization
New strings in deDE: "Recipe drops ({n})", "Whisper {name}: {item}", "Click: whisper a looter or clear the list.",
and the two reworded hints. Item names come from the client; looter names are escaped before display.

## Limits and known issues
- Drop alerts are lost on /reload (as before).
- No Craft in the order window: casting needs the secure button in the Orders top bar.

## Changelog line
- See CHANGELOG.md "Unreleased", Click paths (feature 055).
