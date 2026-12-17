# Special quests (pre-BiS quest lines)

Status: released as beta | Since version: 2.12.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The Quests flap lists pre-BiS quest lines (first: Dungeon Set 1 -> 2, "Tier 0.5") for a class and faction the player
picks. A line opens a popup that walks its quests in order: state (done, in log, open), where each quest starts and
ends, the items it needs and rewards, the player's own count, which guild members can craft an item and who holds it.

## How to use
- UI: Quests flap (right edge of the main window) -> pick class/faction -> click a line. In the popup click a quest
  header to open it. Item rows: left-click opens the recipe in the Recipes tab, Shift/Ctrl-click link or preview,
  right-click: Create order (missing count) and, with Auctionator, Add to buy list: crafted item / reagents.
- Privacy: Options -> "Share how many quest line items I hold" (off by default).
- Commands: `/ps qitems` (my record), `/ps qitems scan` (scan now).
- Data refresh: the `update-quest-lines` skill runs `tools/questlines/scrape.py` (visible Chrome; the bot check is
  solved by hand) and regenerates `Core/Data/QuestLineDataset.lua`. Guide URLs live in `tools/questlines/sources.json`.

## How it works
- Data (SavedVariables): `qitems[name] = { name, rev, items = { [itemID] = { bag, bank } } }`, schema 11.
- Messages: HELLO `qrev`, WANTQ / QITEMS (protocol 3.4 additive), see `docs/protocol.md` section 25.
- Modules: `Core/Data/QuestLineDataset.lua` (generated: ids, coords, needs, rewards, line titles),
  `Core/Data/QuestLines.lua` (lookups, allow-list, recipe join), `Core/Data/QuestItems.lua` (ownership record),
  `Core/View/QuestLineView.lua` (pure view: rows, place/source text, item menu), `UI/QuestLineWindow.lua` (popup),
  `UI/Window.lua` (Quests tab, `UI.CreateOrder`), `Core/Game/Api.lua` (scan, quest state, client names).

## Localization
Quest, item, NPC and zone names come from the game client (ids only in the data; missing names fall back to
"Quest <id>", "item:<id>", "Zone <id>"). Line titles come from `sources.json` per locale. UI strings: enUS + deDE.
Nothing display-related is sent on the wire.

## Limits and known issues
- One quest line so far; R10 (a second guide through the same scraper) is not proven yet.
- Recipes carry no yield data: the order / buy quantity counts one craft as one item.
- Holders show only members who turned sharing on and run 2.12.0 or newer.
- Not checked in game yet: the bag/bank scan with real line items, the right-click menu, two-member sync.

## Changelog line
- See CHANGELOG.md 2.12.0.
- Player line: New Quests flap (beta): walk pre-BiS quest lines like the Dungeon Set 1 to 2 quests.
