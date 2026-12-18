# Quest places on the map and manual done tick

Status: verifying | Since version: 2.15.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
In a quest line's window every place where a quest starts or is turned in has a map icon: a click opens the world map
there with the game's map pin. The quest row's own map icon points at the next place to go. A tick box on every quest
row lets you mark a quest done or not done by hand when the game gets it wrong; the tick ends by itself once the game's
answer changes.

## How to use
- UI: `/ps` > Quests > a line. Map icon at the right of "Starts at" / "Turn in at", and on the quest row left of the
  rewards ("Next: get the quest" / "Next: turn it in"). Tick box at the far left of a quest row (orange = set by hand;
  click again to undo).
- Commands: none.

## How it works
- Data (SavedVariables): `qdone[characterName][questID] = { d = done by hand, g = the game called it done then, t }`,
  this client only, at most 1000 per character; schema 14.
- Messages: no change.
- Modules: `Core/Data/QuestProgress.lua` (overrides), `Core/View/QuestLineView.lua` (`QuestState`, `Pin`, `PickMap`,
  pins on rows), `Core/Game/Api.lua` (`MapForArea`: the zone's map by its name; `ShowOnMap`: map pin and world map, as
  GuildGames), `UI/QuestLineWindow.lua` (tick box, map buttons).
- The pin uses the data's zone and position, or what the game showed when the NPC stood elsewhere (quest data check).

## Localization
New UI strings in deDE. Zone names come from this client on both sides of the match, so any language works.

## Limits and known issues
- One map pin at a time (the game's limit); each click moves it.
- Places without coordinates in the data get no pin until the game has shown them (quest data check).
- A zone whose name has no world map (some instances) prints a chat line instead of a pin.
- Dungeon and raid access does not use the tick.

## Changelog line
- **Quest places on the map**: map icons on quest places and on the quest row (next place) open the world map with
  the game's map pin; a tick box marks a quest done or not done by hand (per character, this client only; ends when
  the game's answer changes). Schema 14 adds `qdone` (additive) (feature 177).
- Player line (ProfessionShare in-game change log, English, <= 90 characters, no `|` codes):
  Quests: click the map icon of a quest place to put a pin on the world map.
  Quests: tick a quest done or not done by hand when the game gets it wrong.
