# Item sources: drops, trainers and vendors

Status: in-progress (built, in-game checks open) | Since version: 2.13.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Every rare (blue) or better item you loot is counted with where it dropped, and the guild shares these places. A plain
right-click on any item or recipe row opens one menu; "More info" shows where the item comes from: drops, vendors,
trainers and recipe items, quest rewards and the guild members who craft it. Each line says whether it comes from the
Classic data (D), was seen on Forever (F) or both (D+F), and the panel lists where the two disagree. Below the sources
it shows what the guild's data already holds (R10): the item line (item level, required level, sell price), "Who has
it" (members and locations from the recipe item and quest item records, with the record's age), "Looted by" (count,
places, last loot), "Orders" (who ordered, who crafted, status, time; crafted count in the header) and "Last updated".
No other item history is tracked; a craft outside an order is not recorded. Item tooltips get
one short line ("Drops in: ...", "World drop" or "Sold by: ...").

## How to use
- UI:
  - right-click (no modifier) a recipe row, a Misc table row, the recipe title or a reagent line in the detail pane, an
    order row (its own menu, "More info" on top), the order window icon, a quest line item row or a quest reward icon;
    choose "More info";
  - Misc Items > "Drops": every rare item the guild looted, with place, count and looters;
  - Options > Privacy "Share where I loot rare items" (on by default); Options > Recipe drops "Item tooltips show where
    the guild looted rare items" (on by default).
- Commands: `/ps lootp` (what the client tells about the loot place and source, and my record); `/ps drops sources
  on|off` (the tooltip line).
- Data refresh (developer, see the `update-quest-lines` skill "Item sources"): `luajit tools/item-sources.lua --list`,
  `python scrape.py items --browser`, `luajit tools/item-sources.lua --classic ...`, `luajit tools/item-sources.lua
  <SavedVariables>` (fold).

## How it works
- Data (SavedVariables, schema 12): `lootp[name] = { name, rev, items = { [itemID] = { [placeKey] = { n, t } } } }`.
  Place keys: `i<instanceID>`, `m<uiMap>:<x>:<y>` (whole percent), each with an optional `:c<npcID>`, or `u` (unknown).
  Caps: 250 items, 8 places per item, count 9999. `lootNames` keeps instance names this client saw (never sent).
- Shipped data: `Core/Data/ItemSourceDataset.lua` (generated): `items[itemID] = { d = {{npc, zone, chance}}, w, v =
  {{npc, zone}}, q = {quest}, c = {spell}, f = {placeKey} }`, `recipes[spellID] = { t = {{npc, zone}}, i = {item} }`.
  Ids and numbers only.
- Messages: record kind `lootp` (protocol 3.5 additive): HELLO `lrev`, WANTL / LOOTP; see `docs/protocol.md` §26.
- Modules:
  - `Core/Data/ItemSources.lua`: record, sanitize, places, Drops rows, `Merge` (groups, badges, mismatches), tooltip line;
  - `Core/Game/Drops.lua`: the loot hook (LOOT_OPENED slots, CHAT_MSG_LOOT self lines) and the tooltip hook;
  - `Core/View/ItemInfoView.lua`: menu entries, panel rows, cells (pure);
  - `UI/ItemMenu.lua`: the shared right-click menu; `UI/ItemInfoWindow.lua`: the panel;
  - `tools/item-sources.lua` and `tools/questlines/items.py` + `scrape.py items`: the dataset.
- Matching: a Classic drop and a Forever place are one line when the creature id matches, else when the zone name
  matches (Wowhead area ids against loot instance ids). Mismatch flags appear only when both sides know the item.

## Localization
All UI text goes through `Text` (German in `Locales/deDE.lua`). Instance, zone, quest, recipe and item names come from
the viewer's client; npc names from the recipe dataset or this client's creature cache, else "npc <id>". Only ids and
counts travel on the wire.

## Limits and known issues
- The shipped dataset is empty until the first real scrape; until then the panel shows Forever data only (F).
- Wowhead item pages carry no coordinates: vendors, trainers and Classic drops are shown with zone, not coords.
- The buy list is Auctionator's and has no item menu.
- Whether the client reveals the creature at loot time is open (T1 probe); without it places are instance or map cell
  only.
- Without MenuUtil (older clients) a plain right-click does nothing new.

## Changelog line
- See CHANGELOG.md "Unreleased (2.13.0)": Observed drops, Misc Items "Drops", tooltip line, More info, item sources dataset.
- Player line (ProfessionShare in-game change log, English, <= 90 characters, no `|` codes): Right-click any item: More info shows where it drops, who sells it and who crafts it
