# 203 Shop at the innkeeper: spec

- Status: verifying
- Created: 2026-12-26
- Target version: next GuildGames minor (unreleased)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
The Shop leaves the AzeCaught panel and opens from a third flap at an innkeeper's dialog, under the rest and box flaps.

## Requirements
- R1: The AzeCaught panel has five tabs: Companion, Abilities, Collection, Arena, Inventory. The Shop tab, its icon and
  its star are gone; the five tabs fill the row evenly. A saved Shop tab (`caughtView = "shop"`) opens Inventory.
- R2: An innkeeper's dialog shows a third flap (coin icon) under the box flap, same size and gap, under the same
  conditions as the other two (an innkeeper, at least one companion caught). Its tooltip: "Shop" and my AzeCoin.
- R3: The flap opens a window of its own with the whole Shop: Items and Spellbooks sections, AzeCoin, status line,
  title and close button. Catalog, prices, daily limits, offers and purchase effects do not change.
- R4: The Shop opens only from the flap. It is refused in a duel or in combat, and closes on combat, when a duel starts
  (a stranger's invite alone does not close it), when the dialog closes or I walk away, with Escape and with its button.
- R5: Only one of the healing talk, the companion box and the Shop is open: opening one closes the others.
- R6: On a day with a legendary spellbook the gold star shows on the flap until the Shop is opened that day. The star on
  the Spellbooks switch stays.
- R7: Inventory stays in the panel and works everywhere, unchanged (use, equip, trophies).
- R8: Every text that sends the player to the Shop names the innkeeper (table below), in English and German.
- R9: First steps tour: the Shop step is removed (its button is gone). A one-time tip explains the flap the first time it
  shows, after the rest and box tips.
- R10: Dev: `/ggd shop` opens the window without an innkeeper; `/ggd setup` ends on Inventory; `/ggd books` still redraws.

### Texts (R8)
| Where | Now | New |
|---|---|---|
| Inventory, empty | Nothing here yet. Buy items in the Shop. | Nothing here yet. Buy items at an innkeeper. |
| Abilities, Items tab | You have none. The Shop sells it. | You have none. An innkeeper sells it. |
| Companion Dash item button | Click: use it in the next run (buy it in the AzeCaught shop). | Click: use it in the next run (buy it at an innkeeper). |
| Tour tip `shop` | (new) | The shop: catch items, care items and spellbooks for your AzeCoin. |

The AzeCoin history keeps "Shop: {name}". The old entries of the in-game change log are history and stay.

## Non-goals
- No change to items, prices, stock or the spellbook roll. No selling. No restriction to certain innkeepers.
- No Shop at innkeepers whose click opens the vendor window directly: that dialog fires no `GOSSIP_SHOW`, so it has no
  flaps today either (known limit of the rest and box flaps).
- The Items tab of the Abilities view (healing items) is not a shop and stays.

## Design
- `UI/ShopWindow.lua` (new): the window (strata DIALOG, centred like the box, in `UISpecialFrames`), title, close,
  `Open`, `Close(reason)`, `IsOpen`; hosts the Shop view; twice a second refreshes the spellbook countdown (today the
  panel's OnUpdate does that); marks the legendary day as seen on open.
- `UI/ShopView.lua` (changed): `BuildShop` builds into the window. `ShopView.Layout` loses the `tabs` strip and gets
  `icon`, `title`, `gold`, `close` in a 36 px header, then the switches, the list or offers and the status line.
  Inventory keeps its own build. `UI/BookShopView.lua` only changes its header comment: it is placed by the layout.
- `UI/InnkeeperTab.lua` (changed): `Layout` returns `shop` (below `box`), build and show loop get the third flap and the
  star; closing the dialog closes the Shop. Flap column: 64 + 3 x 36 + 2 x 4 = 180 px down, checked against the dialog height.
- `UI/CompanionBox.lua`, `UI/NpcDialogueView.lua` (changed): R5. The combat/duel refusal is one shared helper, not a copy.
- `UI/Window.lua` (changed): icon button kind `shop` (`INV_Misc_Coin_02`, already used by the tab).
- `UI/AzeCaughtPanel.lua` (changed): `VIEWS`, icons, labels, `NEEDS_COMPANION`, `RestorableView`, `SelectView`, the star,
  the countdown tick; `TAB_WIDTH, TAB_STEP = 56, 59` (4 + 4 x 59 + 56 = 296).
- `Core/View/Tour.lua`, `UI/TourArrow.lua` (changed): step out, tip `shop` in with its target.
- `Core/Game/Catcher.lua`, `UI/DuelDev.lua` (changed): R10. `UI/AbilitiesView.lua`, `UI/RunnerView.lua`,
  `Locales/deDE.lua` (changed): R8.
- Data shape change: none. Message shape change: none.

## Tasks
- [x] T1 (M): Shop window with the new layout, open/close rules, countdown, `/ggd shop`. Verify: overlap test extended to the header; open/close test.
- [x] T2 (S): third flap, star, one window at a time. Verify: flap layout test (three flaps, close button, dialog height); exclusivity test.
- [x] T3 (S): remove the tab, five-tab row, saved tab, setup command. Verify: tab fit test, `RestorableView("shop")` = "inventory".
- [x] T4 (S): tour step out, tip in. Verify: tour walk test (its step 9 checks use the Shop today and move to Inventory).
- [x] T5 (S): texts EN + DE. Verify: locale test; no visible text names the Shop as a tab.
- [x] T6 (S): README, CHANGELOG, doc.md, skill `guildgames-new-item`; deploy, then the user's in-game check.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: the dialog closes while the Shop is open (walk away, another NPC) -> the Shop closes, no purchase after it. Pinned by: T1
2. RF2: the spellbook day changes while the window is open -> new offers; the old offer is refused as today. Pinned by: T1
3. RF3: `ITEMS_CHANGED` or `/ggd books` before the window was ever built -> no error. Pinned by: T1
4. RF4: Shop open, then the box or rest flap is clicked, and the other way round -> never two windows. Pinned by: T2
5. RF5: party empty but companions in the box -> the Shop opens and "None of your companions can learn it" does not error. Pinned by: T2

## Cross-cutting checklist
- [x] Protocol: unchanged, nothing is sent.
- [x] Stored data: no schema change; a saved `caughtView = "shop"` is mapped on load; `BookShop` state unchanged.
- [x] Trust model: n/a, no peer data. The innkeeper rule is a UI rule, like the companion box.
- [x] Localization: new and changed texts through `addon.Text`, German in `deDE.lua`, unused keys removed.
- [x] Load order: `UI\ShopWindow.lua` after `BookShopView.lua` in both TOC files (needs a game restart).
- [x] Packaging: no change, `UI/` ships already.
- [x] UI layout: everything from `ShopView.Layout` and `InnkeeperTab.Layout`; overlap tests for all states.
- [x] 3D models: n/a, none.
- [x] Tests: extend the Shop, innkeeper, tab and tour cases in `tests/test_load.lua`; RF1-RF5.
- [x] Docs: README (tabs, spellbook shop, innkeeper sections), CHANGELOG, doc.md.

## Decisions
- 2026-12-26: the Shop is removed from the panel and becomes a flap beside healing and the box (user).
- 2026-12-26: the whole Shop moves, Items and Spellbooks (user confirmed the books); Inventory stays in the panel.
- 2026-12-26: no Shop access away from an innkeeper, as with the box (follows from the request, told to the user).

## Open questions
- none
