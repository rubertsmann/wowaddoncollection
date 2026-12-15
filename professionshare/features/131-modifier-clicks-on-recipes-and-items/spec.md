# 131 Modifier clicks on recipes and items: spec

- Status: verifying
- Created: 2026-12-15
- Target version: 2.10.0 (UI only; protocol and schema unchanged)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Every recipe and item ProfessionShare shows answers Shift-click and Ctrl-click like the client's own windows: link into the
open chat box, else paste the name into the Auction House search, and Ctrl previews equippable items in the Dressing Room.

## Background: what the pasted list asks for, and what is ours
The list (user, 2026-12-15) is the client's default modifier behaviour. Most of it lives in Blizzard frames the addon does
not draw and must not change: bag stack split, mail inbox shift-loot, vendor bulk buy, trade/mail/vendor right-click,
chat player-name /who. Those stay as the client does them (non-goals). What the addon owns is its own recipe and item
displays, which today ignore modifiers (a click on a recipe icon always whispers a crafter). This feature makes those
displays follow the "Profession / Recipe Window" rows of the list plus the shared Chat / AH / Dressing Room rows:

| Click on an addon recipe/item display | Result |
|---|---|
| Shift + Left, chat input active | insert the link (recipe link for a recipe name, item link for an item/reagent/crafted icon) |
| Shift + Left, no active chat, AH Browse tab shown | put the plain item/recipe name into the AH search box |
| Ctrl + Left/Right, item is equippable | open the Dressing Room with it |
| plain click | unchanged (select row, whisper crafter, toggle tree, ...) |

## Where recipes and items are displayed (survey)
| # | Surface | File | Thing clicked | Link to use |
|---|---|---|---|---|
| S1 | Recipes tab rows: icon and name | `UI/Window.lua:1643` (`recipeList` fill), `UI/Table.lua` icon button | recipe | `Api.RecipeLink` (recipe, falls back to crafted item) |
| S2 | Detail panel: big icon + title | `UI/Window.lua` `detailPanel.icon/title` | recipe / crafted item | name: recipe link; icon: crafted item link |
| S3 | Detail panel: reagent tree lines | `UI/Window.lua:1722` `createReagentLine` | reagent item | `Api.ItemLink(treeLine.itemID)` |
| S4 | Orders tab rows: icon | `UI/Window.lua:2201` | recipe of the order | recipe link |
| S5 | Available tab: offers, keys, found recipes (trainers are NPCs: no item) | `UI/Window.lua:2400-2600` fill*Row | item / recipe | item link / recipe link |
| S6 | Order window: icon (reagents are one text block there, not clickable) | `UI/OrderWindow.lua:210` | recipe | recipe link |
| S7 | Mail compose tree lines | `UI/MailCompose.lua:104` | item | item link |
| S8 | Lockbox panel item buttons | `UI/LockboxPanel.lua:257`, `:330` | item | item link |
| S9 | Cooldown grid tiles | `UI/CooldownGrid.lua:133` | recipe (cooldown craft) | recipe link |

S1-S4 are "where most of the recipes are displayed" and are the first batch; S5-S9 follow with the same helper.

## Requirements
- R1: One helper `UI.ModifiedClick(link, plainName)` (new `UI/ItemClicks.lua`) decides the action; it returns true when
  it handled the click so the caller skips its plain-click action.
- R2: Shift + Left on any surface S1-S9 with an active chat edit box inserts the link (recipe link for recipes, item link
  for items) into it; nothing else happens (no whisper, no row select).
- R3: Shift + Left without an active chat box and with the AH Browse search box shown fills it with the plain name (no
  link codes) and does not start a search by itself (client behaviour).
- R4: Ctrl + Left or Right on an equippable item (or a recipe whose crafted item is equippable) opens the Dressing Room;
  on anything else Ctrl-click falls through to the plain action.
- R5: Without a modifier every surface behaves exactly as before (whisper, select, toggle, lockbox send, cooldown click).
- R6: A missing link (item not cached yet) never errors: shift-click requests the item data and inserts the plain name
  instead; a second click after the load inserts the link.
- R7: Clicks from our own frames never trigger the Mail compose "add from bags" hook (`UI/MailCompose.lua:310`).
- R8: Tooltips of the surfaces name the new clicks in one short grey line ("Shift-click: link", plus "Ctrl-click:
  preview" for things one can wear).
- R9: Shift + Left on a player name that whispers on click puts the name into the open chat box, else runs /who for it.

## Non-goals
- Bag, mailbox, vendor, trade and AH sell behaviour from the list: client frames, unchanged by the addon.
- No new AH search automation (the box is filled, the player presses Search).

## Design
- Files touched:
  - `UI/ItemClicks.lua` (new): `ModifiedClick(link, plainName, itemIDForPreview)`; order: Ctrl -> DressUp, Shift -> chat
    insert, else AH box, else nothing. Thin wrapper; the decision table is pure (`Core/View/ClickAction.lua`, new) so it is
    testable offline: `ClickAction.Decide({ shift, ctrl, button, chatActive, ahBrowseShown, hasLink, equippable })` ->
    `"chat" | "ahSearch" | "dressup" | nil`.
  - `Core/Game/Api.lua` (changed): `Api.ChatInsertLink(text)` (`ChatEdit_InsertLink`/`ChatEdit_GetActiveWindow`),
    `Api.AuctionSearchBox()` (Browse name box when shown), `Api.DressUp(link)` (`DressUpItemLink`), `Api.IsEquippable(itemID)`
    (`C_Item.IsEquippableItem` / `GetItemInfoInstant` equipLoc), `Api.ModifierState()`.
  - `UI/Table.lua` (changed): icon button and row pass the mouse button to `onIconClick`/OnClick and register RightButton
    for Ctrl+Right; `SetCellClick` same.
  - `UI/Window.lua`, `UI/OrderWindow.lua`, `UI/MailCompose.lua`, `UI/LockboxPanel.lua`, `UI/CooldownGrid.lua` (changed):
    each click handler starts with `if addon.ItemClicks.Item(target, button) then return end`; table rows set
    `row.clickTarget` and use `Table.EnableModifiedClicks` / `Table.ModifiedRowClick`.
  - Player names: `whisper()` in `UI/Window.lua` (every "click to whisper" goes through it, also `UI.Whisper` from the
    order window and the cooldown grid) starts with `addon.ItemClicks.Player(name)`.
  - `ProfessionShare.toc` + `ProfessionShare-Dev.toc`: the two new files (ClickAction with Core/View, ItemClicks before Window).
  - `Locales/*`: the tooltip hint line.
- Data shape change: none. Message shape change: none.
- Pure logic lives in `Core/View/ClickAction.lua`; WoW calls only in `Core/Game/Api.lua`.
- Why not call `HandleModifiedItemClick(link)` directly: it covers chat + AH + DressUp for items in one call, but
  (a) it does not handle recipe (enchant/spell) links for the AH box, (b) it fires our own MailCompose hook (R7), and
  (c) its AH branch differs by client build. Decision pending the probe in T1; if the probe shows it does everything
  right on 16001, the helper may use it for item links with a guard flag for R7.

## Tasks
- [ ] T1 (S): in-game check of the client calls (no separate probe: the code supports both the classic `BrowseName` and the
  modern `AuctionHouseFrame.SearchBar`, and every call is guarded). Write what the check shows to `docs/api-findings.md`.
  Verify: verify.md in-game rows.
- [x] T2 (S): `Core/View/ClickAction.lua` + `tests/test_click_action.lua` (all modifier x context x link combos, R6 nil
  link, Ctrl on non-equippable). Verify: `luajit tests/run.lua`.
- [x] T3 (M): Api wrappers + `UI/ItemClicks.lua`, guard flag so MailCompose ignores our own calls (R7). Verify: offline
  stub test that MailCompose hook is not hit; in-game step.
- [x] T4 (M): `UI/Table.lua` button/modifier plumbing; S1 recipe rows (icon + name), S4 order rows. Verify: in-game steps 1-4.
- [x] T5 (M): S2 detail icon/title, S3 reagent tree lines (line is a Frame: OnMouseUp). Verify: in-game steps 5-6.
- [x] T6 (M): S5-S9 remaining surfaces. Verify: in-game steps 7-10.
- [x] T7 (S): tooltip hint line S1-S4, locales. Verify: test_locales.
- [x] T8 (S): README, CHANGELOG, docs/status.md, doc.md, verify.md.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: item never seen this session (`GetItemInfo` nil) -> plain name inserted, load requested, no Lua error. Pinned by: T2, T3.
2. RF2: MailCompose open while shift-clicking a reagent in our window -> chat link only, not added to "Items to send". Pinned by: T3.
3. RF3: peer-supplied recipe name with `|` codes put into the AH box -> only the escaped/plain local name is used
   (names come from `Names.Recipe`/client item names, never raw peer text). Pinned by: T2/T3.
4. RF4: Shift-click on the recipe icon used to whisper -> now links; the plain click still whispers (no lost function). Pinned by: T4.
5. RF5: Ctrl+Right on a Table row that previously only registered LeftButtonUp -> registered, but plain right-click does
   nothing new (no accidental select). Pinned by: T4.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged, nothing sent.
- [x] Stored data: unchanged, nothing stored.
- [x] Trust model: links come from the local client (`Api.RecipeLink`/`ItemLink` by id); the plain name for the AH box
  comes from local names; peer text is never inserted into chat or the AH box (RF3).
- [x] Localization: one new hint line through `ns.L`; links are client-language by construction.
- [x] Load order: `Core/View/ClickAction.lua` with the other View modules, `UI/ItemClicks.lua` before `UI/Window.lua`, in both TOCs.
- [x] Packaging: new files under shipped folders; no `.pkgmeta`/pipeline change.
- [x] UI layout: no new frames on screen, only a tooltip line; n/a for overlap.
- [x] 3D models: n/a (Dressing Room is the client's own frame).
- [x] Tests: `tests/test_click_action.lua` (decision table, nil link, non-equippable, both modifiers held -> Ctrl wins).
- [x] Docs: README (clicks section), CHANGELOG, docs/status.md, docs/api-findings.md (T1), doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-15: client-frame rows of the pasted list (bags, mail, vendor, trade) are non-goals: the client already does them
  and the addon does not draw those frames. (scope of "add these default behaviours" to our displays)
- 2026-12-15: Shift-click takes precedence over the plain icon action (whisper) on our surfaces, as in the client's
  profession window. (consistency with the list)
- 2026-12-15: Ctrl wins when Shift and Ctrl are both held (client order in `HandleModifiedItemClick`).
- 2026-12-15: user: "you decide on the behaviour use the default". Q1: all surfaces S1-S9. Q2: Shift on a player name
  does what chat does: the name into the open chat box, else /who (exact name, no realm).
- 2026-12-15: a Shift click that nothing receives (no chat box, no AH) is swallowed: it neither links nor runs the plain
  action (no whisper, no row select), as the client's profession list does not select on a chat-link click.
- 2026-12-15: modifiers are read through `IsModifiedClick("CHATLINK"/"DRESSUP")`, so a player's own modifier settings apply.
- 2026-12-15: the addon calls `ChatEdit_InsertLink` / the AH box / `DressUpItemLink` itself, never `HandleModifiedItemClick`,
  so the Mail compose bag hook cannot fire from our windows (R7 by construction).

## Open questions
- Q3: exact AH search box on 16001 (classic `BrowseName` vs modern `AuctionHouseFrame.SearchBar`); both are handled. (needs: game, T1)
