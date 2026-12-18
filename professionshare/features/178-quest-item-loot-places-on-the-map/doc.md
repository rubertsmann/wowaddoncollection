# Quest item loot places on the map

Status: verifying | Since version: 2.16.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Every item a quest line asks for is counted where you loot it, like the rare drops of the Misc "Drops" table, whatever
its quality. In a quest line's window the item row gets a map icon that pins the place where the item was looted last
(by you or a guild member who shares loot places). The More info panel of the item lists every loot place as
"Zone x, y" (plus the creature when known), each with its own map icon.

## How to use
- Quest line window: the map icon under an item's source icon. Hover: "Last looted here", the place, when. Click: the
  world map opens with the game's map pin there and a chat line says so. Greyed out (drop items only) when nobody has
  looted it outside an instance yet; hidden for crafted, sold and quest-reward items without a loot place.
- More info (right-click an item > More info): the "Drops" lines with badge F or D+F have a map icon left of the count.
- `/ps lootp` shows your record, now with quest items.

## How it works
- Data (SavedVariables): unchanged; the same `lootp[character].items[itemID][placeKey] = { n, t }` record. A place key is
  `m<uiMap>:<x>:<y>` (whole percent) outside, `i<instanceID>` inside, `:c<npcID>` when the loot window names the
  creature. 8 places per item and 250 items per record (newest kept).
- Messages: no change (HELLO `lrev`, WANTL/LOOTP). Older peers accept and show the quest item entries.
- Modules: `ItemSources.Counted` (rare or better, or `QuestLines.IsTracked`), `PlacePin`, `LatestPin`, drop lines carry
  `pin`; `Drops.RecordLoot` asks `Counted`; `QuestLineView` item rows carry `lootPin` and a `map` cell;
  `ItemInfoView.Cells` has a `map` cell; `QuestLineWindow.NewMapButton` / `FillMapButton` are shared with
  `ItemInfoWindow`.

## Localization
New strings: "Last looted here", "Looted here", "Last loot: {time}", "Nobody in the guild has looted it outside an
instance yet." (deDE). Map and creature names come from the viewer's client; only ids are stored and sent.

## Limits and known issues
- The privacy switch is still called "Share where I loot rare items"; it now also covers quest items.
- Places inside an instance have no map position and get no icon.
- The quest item rows' button uses the newest loot place only; a place looted once recently beats one looted often.
- Quest items from objects count only if the client writes a loot chat line for them (expected, not yet seen).

## Changelog line
- See CHANGELOG.md "Unreleased".
- Player line: Quests: an item's map icon shows where it was looted last; More info lists every place.
