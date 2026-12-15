# Modifier clicks on recipes and items

Status: built, in-game checks open | Since version: 2.10.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Every recipe, item and player name ProfessionShare shows answers Shift-click and Ctrl-click like the game's own windows:
Shift-click links it into the open chat box (or puts the plain name into the Auction House search box when no chat box
is open), Ctrl-click previews wearable items in the Dressing Room. Plain clicks do what they did before.

## How to use
- UI: Recipes tab rows (icon and name), detail panel (icon, title, reagent lines, crafter lines), Orders tab rows,
  Misc Items (offers, keys, found recipes), the order window icon, order mail compose lines, lockbox panel buttons,
  cooldown grid tiles.
  - **Shift + click**: link into the open chat box; no chat box but the Auction House search box shown: the plain name
    goes into it (press Search yourself). On a player name: name into chat, else `/who` for it.
  - **Ctrl + click** (left or right) on something wearable (or a recipe that makes it): Dressing Room. Anything else:
    the normal click.
  - Tooltips end with a grey hint line ("Shift-click: link", plus "Ctrl-click: preview" for wearables).
- Commands: none.

## How it works
- Data (SavedVariables): none.
- Messages: no change; nothing is sent.
- Modules: `Core/View/ClickAction.lua` (pure decision: chat / AH box / Dressing Room / nothing, search text without link
  codes, `/who` query), `UI/ItemClicks.lua` (calls the decision and the client), client calls in `Core/Game/Api.lua`
  (active chat box, insert link, AH search box for the classic and modern auction house, equippable check, Dressing
  Room, `/who`), `UI/Table.lua` (rows and icons pass the mouse button and modifiers).
- Modifiers are read through `IsModifiedClick("CHATLINK"/"DRESSUP")`, so the player's own key settings apply. Ctrl wins
  when both are held. A Shift click nothing receives is swallowed (no whisper, no row select).
- The addon never calls `HandleModifiedItemClick`, so its own mail compose hook (`UI/MailCompose.lua`) is not fired by
  clicks in its windows.

## Localization
One hint line through `Text` (German in `Locales/deDE.lua`). Links and names come from the client in the viewer's
language; peer text never goes into chat or the AH box.

## Limits and known issues
- Not checked in the game yet (verify.md in-game checklist); the AH box path supports both auction house frames, which
  one 16001 uses is open (T1).
- Bags, mailbox, vendor and trade frames are the client's and unchanged.

## Changelog line
- Shift-click links recipes, items and player names from every ProfessionShare list into chat (or the AH search box),
  Ctrl-click previews wearables in the Dressing Room (feature 131).
